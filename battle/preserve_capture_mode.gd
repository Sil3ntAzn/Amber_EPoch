class_name PreserveCaptureMode
extends Node2D

## Real-Time "Lure & Orb" Capture Mode for The Amber Preserve (Safari Zone).
## Player's party remains benched while the player directly controls a nimble Field Ranger
## inside the arena using three cooldown-based capture tools:
##   [1] Amber Bait   (3.0s CD): Lures creature, slows speed by 45%, calms & boosts catch rate
##   [2] Sonic Pulse  (5.0s CD): Expanding cyan sonic ring; interrupts telegraphs, stuns 1.8s,
##                               then raises agitation afterward (risk-reward timing)
##   [3] Preserve Orb (1.5s CD): Consumes 1 Preserve Orb via GameState.consume_preserve_orb();
##                               catch rate scales with Calmness, Bait, Stun & Rarity.

signal bait_deployed(pos: Vector2)
signal sonic_pulse_fired(interrupted_attack: bool, stunned_target: bool)
signal orb_thrown(orbs_left: int, catch_chance: float, caught: bool)
signal ranger_knocked_back(new_flee_meter: float)
signal capture_resolved(outcome: String, payload: Dictionary)

const ARENA_RECT: Rect2 = Rect2(26.0, 50.0, 332.0, 118.0)
const RANGER_SPEED: float = 108.0
const WILD_BASE_SPEED: float = 54.0
const BAIT_SLOW_MULT: float = 0.55 # 45% speed reduction while investigating Amber Bait
const BAIT_DURATION: float = 4.0
const SONIC_STUN_DURATION: float = 1.8
const SONIC_RING_MAX_RADIUS: float = 148.0

const CD_BAIT: float = 3.0
const CD_SONIC: float = 5.0
const CD_ORB: float = 1.5

@export_file("*.tscn") var dome_scene_path: String = "res://overworld/amber_preserve_dome.tscn"
@export_file("*.tscn") var lobby_scene_path: String = "res://overworld/amber_preserve_lobby.tscn"
@export var perform_scene_change: bool = true
@export var force_catch_roll: float = -1.0 # Set 0.0..1.0 in automated tests for deterministic rolls
@export var pixel_font: Font

# Encounter Data
var encounter_data: Dictionary = {}
var wild_species_id: String = "kindlony"
var wild_display_name: String = "Wild Kindlony"
var wild_level: int = 12
var wild_rarity: float = 0.45
var wild_is_shiny: bool = false

# Real-Time Actors & State
var ranger_pos: Vector2 = Vector2(92.0, 118.0)
var _ranger_knockback: Vector2 = Vector2.ZERO
var _ranger_invuln: float = 0.0

var wild_pos: Vector2 = Vector2(276.0, 106.0)
var _wild_wander_target: Vector2 = Vector2(240.0, 104.0)
var _wild_tex: Texture2D = null

# Calmness (0.0 Agitated .. 1.0 Calm) & Flee Meter (0.0 Safe .. 1.0 Flees)
var calmness: float = 0.55
var flee_meter: float = 0.0
var _bait_active: bool = false
var _bait_pos: Vector2 = Vector2.ZERO
var _bait_timer: float = 0.0
var _stun_timer: float = 0.0
var _post_stun_agitation_pending: bool = false

# Wild Telegraph / Attack State
var _attack_cooldown: float = 2.4
var _telegraph_active: bool = false
var _telegraph_kind: String = "ring" # "ring" | "charge"
var _telegraph_pos: Vector2 = Vector2.ZERO
var _telegraph_timer: float = 0.0
var _telegraph_duration: float = 1.15
var _projectiles: Array[Dictionary] = []

# Ranger Tool Cooldowns & VFX
var cd_bait_left: float = 0.0
var cd_sonic_left: float = 0.0
var cd_orb_left: float = 0.0
var _sonic_rings: Array[Dictionary] = [] # { "origin", "radius", "elapsed", "dur" }
var _active_orb_flight: Dictionary = {}  # { "from", "to", "t", "dur", "caught" }

var _hud_layer: CanvasLayer = null
var _status_label: Label = null
var _orbs_label: Label = null
var _bait_btn: Button = null
var _sonic_btn: Button = null
var _orb_btn: Button = null
var _flash_rect: ColorRect = null
var _resolved: bool = false
var _anim_time: float = 0.0


func setup(battle_context: Dictionary) -> void:
	var enc: Variant = battle_context.get("encounter", {})
	if enc is Dictionary and not (enc as Dictionary).is_empty():
		encounter_data = (enc as Dictionary).duplicate(true)
	else:
		encounter_data = GameState.roll_preserve_encounter(false)

	wild_species_id = str(encounter_data.get("species_id", "kindlony")).strip_edges().to_lower()
	var base_nm := str(encounter_data.get("display_name", wild_species_id.capitalize()))
	wild_display_name = base_nm if base_nm.begins_with("Wild ") else ("Wild " + base_nm)
	wild_level = clampi(int(encounter_data.get("level", 12)), 1, GameState.MAX_LEVEL)
	wild_rarity = clampf(float(encounter_data.get("rarity", 0.45)), 0.10, 0.90)
	wild_is_shiny = bool(encounter_data.get("is_shiny", false))
	if not str(battle_context.get("return_dome_scene", "")).is_empty():
		dome_scene_path = str(battle_context["return_dome_scene"])
	_wild_tex = BW2SpriteAtlas.get_species_texture(wild_species_id)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if encounter_data.is_empty():
		setup({})
	GameState.set_preserve_capture_in_progress(true)
	GameState.mark_species_seen(wild_species_id, wild_is_shiny, false)
	_build_hud()
	_refresh_hud()


func _exit_tree() -> void:
	GameState.set_preserve_capture_in_progress(false)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "PreserveCaptureHUD"
	_hud_layer.layer = 40
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_layer.add_child(root)

	# Top Header Telemetry Strip
	var top_bar := PanelContainer.new()
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 8
	top_bar.offset_right = -8
	top_bar.offset_top = 4
	top_bar.offset_bottom = 26
	top_bar.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.14, 0.94), Color(1.0, 0.76, 0.24), 1, 4))
	root.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_bar.add_child(top_hbox)

	var title_lbl := Label.new()
	var star := "★ " if wild_is_shiny else ""
	title_lbl.text = "AMBER PRESERVE CAPTURE: %s%s LV.%d" % [star, wild_display_name.to_upper(), wild_level]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(title_lbl, 7, Color(1.0, 0.92, 0.44) if wild_is_shiny else Color(0.95, 0.98, 1.0))
	top_hbox.add_child(title_lbl)

	_orbs_label = Label.new()
	_style_lbl(_orbs_label, 7, Color(0.32, 0.96, 1.0))
	top_hbox.add_child(_orbs_label)

	# Bottom Status + 3 Ranger Tool Buttons
	var bottom := VBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_left = 8
	bottom.offset_right = -8
	bottom.offset_top = -54
	bottom.offset_bottom = -4
	bottom.add_theme_constant_override("separation", 3)
	root.add_child(bottom)

	_status_label = Label.new()
	_status_label.text = "Move with WASD/Arrows! [1] Bait  [2] Sonic Pulse  [3] Preserve Ball"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_lbl(_status_label, 7, Color(1.0, 0.94, 0.72))
	bottom.add_child(_status_label)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 5)
	bottom.add_child(btn_row)

	_bait_btn = _make_tool_btn("[1] AMBER BAIT", Color(0.28, 0.18, 0.08), Color(1.0, 0.76, 0.24))
	_bait_btn.pressed.connect(use_amber_bait)
	btn_row.add_child(_bait_btn)

	_sonic_btn = _make_tool_btn("[2] SONIC PULSE", Color(0.08, 0.22, 0.30), Color(0.20, 0.94, 1.0))
	_sonic_btn.pressed.connect(use_sonic_pulse)
	btn_row.add_child(_sonic_btn)

	_orb_btn = _make_tool_btn("[3] PRESERVE BALL", Color(0.26, 0.12, 0.18), Color(1.0, 0.56, 0.26))
	_orb_btn.pressed.connect(use_preserve_orb)
	btn_row.add_child(_orb_btn)

	var flee_btn := _make_tool_btn("RETREAT", Color(0.18, 0.11, 0.14), Color(0.84, 0.38, 0.40))
	flee_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	flee_btn.pressed.connect(_resolve_capture.bind("retreated"))
	btn_row.add_child(flee_btn)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_rect.color = Color(1.0, 1.0, 1.0, 0.0)
	root.add_child(_flash_rect)


# ==============================================================================
# Three Cooldown-Based Ranger Tools: [1] Bait, [2] Sonic Pulse, [3] Preserve Orb
# ==============================================================================

func get_wild_effective_speed() -> float:
	if _stun_timer > 0.0:
		return 0.0
	var base := WILD_BASE_SPEED * (1.28 if calmness < 0.35 else 1.0)
	return base * BAIT_SLOW_MULT if _bait_active else base


func is_wild_stunned() -> bool:
	return _stun_timer > 0.0


func is_bait_active() -> bool:
	return _bait_active


func compute_catch_probability() -> float:
	var base: float = lerpf(0.26, 0.68, clampf(calmness, 0.0, 1.0))
	var rarity_penalty: float = wild_rarity * 0.24
	var bait_bonus: float = 0.20 if _bait_active else 0.0
	var stun_bonus: float = 0.25 if _stun_timer > 0.0 else 0.0
	return clampf(base - rarity_penalty + bait_bonus + stun_bonus, 0.08, 0.96)


func use_amber_bait(target_pos: Vector2 = Vector2.INF) -> bool:
	if _resolved or cd_bait_left > 0.0:
		return false
	cd_bait_left = CD_BAIT
	var drop_pos := target_pos
	if not is_finite(drop_pos.x) or not is_finite(drop_pos.y):
		var dir := ranger_pos.direction_to(wild_pos)
		if dir.length_squared() <= 0.01:
			dir = Vector2.RIGHT
		drop_pos = ranger_pos + dir * minf(76.0, ranger_pos.distance_to(wild_pos) * 0.65)
	_bait_pos = Vector2(
		clampf(drop_pos.x, ARENA_RECT.position.x + 16.0, ARENA_RECT.end.x - 16.0),
		clampf(drop_pos.y, ARENA_RECT.position.y + 14.0, ARENA_RECT.end.y - 14.0)
	)
	_bait_active = true
	_bait_timer = BAIT_DURATION
	calmness = clampf(calmness + 0.26, 0.0, 1.0)
	flee_meter = maxf(0.0, flee_meter - 0.14)

	BattleSFX.play_cue("orb_toss", self)
	_set_status("AMBER BAIT DEPLOYED! %s slowed (-45%%) & calmer!" % wild_display_name)
	bait_deployed.emit(_bait_pos)
	_refresh_hud()
	return true


func use_sonic_pulse() -> bool:
	if _resolved or cd_sonic_left > 0.0:
		return false
	cd_sonic_left = CD_SONIC
	_sonic_rings.append({
		"origin": ranger_pos,
		"radius": 10.0,
		"elapsed": 0.0,
		"dur": 0.42,
	})
	BattleSFX.play_cue("parry", self)

	var in_range := ranger_pos.distance_to(wild_pos) <= SONIC_RING_MAX_RADIUS
	var interrupted := false
	var stunned := false
	if in_range:
		if _telegraph_active:
			_telegraph_active = false
			interrupted = true
		_stun_timer = SONIC_STUN_DURATION
		_post_stun_agitation_pending = true
		stunned = true
		_set_status(
			"SONIC PULSE INTERRUPTED ATTACK! %s STUNNED (1.8s)!" % wild_display_name
			if interrupted else "SONIC PULSE HIT! %s STUNNED FOR 1.8s!" % wild_display_name
		)
	else:
		_set_status("SONIC PULSE MISSED! Move closer to stun %s!" % wild_display_name)

	sonic_pulse_fired.emit(interrupted, stunned)
	_refresh_hud()
	return true


func use_preserve_orb() -> Dictionary:
	if _resolved or cd_orb_left > 0.0 or not _active_orb_flight.is_empty():
		return { "ok": false, "reason": "cooldown" }
	if GameState.preserve_orbs_left <= 0:
		_resolve_capture("out_of_orbs")
		return { "ok": false, "reason": "no_orbs" }

	cd_orb_left = CD_ORB
	var chance := compute_catch_probability()
	var remaining := GameState.consume_preserve_orb()
	var roll := force_catch_roll if (force_catch_roll >= 0.0 and force_catch_roll <= 1.0) else randf()
	var caught := roll <= chance

	BattleSFX.play_cue("orb_toss", self)
	_active_orb_flight = {
		"from": ranger_pos,
		"to": wild_pos,
		"t": 0.0,
		"dur": 0.24,
		"caught": caught,
		"chance": chance,
		"orbs_left": remaining,
	}
	_set_status("THREW PRESERVE BALL! (Catch odds: %d%% | Balls left: x%d)" % [int(round(chance * 100.0)), remaining])
	_refresh_hud()
	return {
		"ok": true,
		"caught": caught,
		"chance": chance,
		"orbs_left": remaining,
	}


func _finish_orb_impact(caught: bool, chance: float, orbs_left: int) -> void:
	orb_thrown.emit(orbs_left, chance, caught)
	if caught:
		BattleSFX.play_cue("orb_pop", self)
		BattleSFX.play_cue("level_up", self)
		_play_flash(Color(0.32, 0.96, 1.0, 0.72))
		var mon: Dictionary = encounter_data.duplicate(true)
		var clean_name := wild_display_name.replace("Wild ", "")
		mon["display_name"] = clean_name
		var add_res: Dictionary = GameState.add_caught_creature(mon, false)
		var dest := str(add_res.get("destination", "party"))
		GameState.record_preserve_catch(mon, dest)
		_set_status("CAUGHT %s! Registered in Paleodex -> %s!" % [clean_name.to_upper(), dest.to_upper()])
		_resolve_capture("caught", { "creature": add_res.get("member",mon), "destination": dest })
		return

	# Escaped the Preserve Orb -> slightly agitates creature & checks Out of Orbs
	BattleSFX.play_cue("cancel", self)
	calmness = clampf(calmness - 0.14, 0.0, 1.0)
	flee_meter = clampf(flee_meter + 0.18, 0.0, 1.0)
	_set_status("%s broke free! (Flee risk: %d%%)" % [wild_display_name, int(round(flee_meter * 100.0))])
	if orbs_left <= 0:
		_resolve_capture("out_of_orbs")
	elif flee_meter >= 1.0:
		_resolve_capture("fled")
	_refresh_hud()


func trigger_wild_telegraph(kind: String = "ring") -> void:
	if _resolved or _stun_timer > 0.0:
		return
	_telegraph_active = true
	_telegraph_kind = kind
	_telegraph_pos = ranger_pos
	_telegraph_timer = 0.0
	_telegraph_duration = 0.95 if calmness < 0.35 else 1.20


func apply_ranger_hit(push_from: Vector2) -> void:
	if _resolved or _ranger_invuln > 0.0:
		return
	_ranger_invuln = 0.75
	var push_dir := push_from.direction_to(ranger_pos)
	if push_dir.length_squared() <= 0.01:
		push_dir = Vector2.LEFT
	_ranger_knockback = push_dir * 165.0
	flee_meter = clampf(flee_meter + 0.22, 0.0, 1.0)
	calmness = clampf(calmness - 0.12, 0.0, 1.0)
	BattleSFX.play_cue("glitch", self)
	_set_status("KNOCKED BACK! %s grew agitated (Flee: %d%%)" % [wild_display_name, int(round(flee_meter * 100.0))])
	ranger_knocked_back.emit(flee_meter)
	if flee_meter >= 1.0:
		_resolve_capture("fled")


# ==============================================================================
# Real-Time Simulation Loop & Input
# ==============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if _resolved:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_1:
				get_viewport().set_input_as_handled()
				use_amber_bait()
			elif k.keycode == KEY_2:
				get_viewport().set_input_as_handled()
				use_sonic_pulse()
			elif k.keycode == KEY_3:
				get_viewport().set_input_as_handled()
				use_preserve_orb()
			elif k.keycode == KEY_ESCAPE:
				get_viewport().set_input_as_handled()
				_resolve_capture("retreated")
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_Y:
					get_viewport().set_input_as_handled()
					use_amber_bait()
				JOY_BUTTON_X:
					get_viewport().set_input_as_handled()
					use_sonic_pulse()
				JOY_BUTTON_A:
					get_viewport().set_input_as_handled()
					use_preserve_orb()
				JOY_BUTTON_B:
					get_viewport().set_input_as_handled()
					_resolve_capture("retreated")


func _process(delta: float) -> void:
	_anim_time += delta
	if _resolved:
		queue_redraw()
		return

	# Tool cooldowns
	cd_bait_left = maxf(0.0, cd_bait_left - delta)
	cd_sonic_left = maxf(0.0, cd_sonic_left - delta)
	cd_orb_left = maxf(0.0, cd_orb_left - delta)
	if _ranger_invuln > 0.0:
		_ranger_invuln = maxf(0.0, _ranger_invuln - delta)

	# 1. Field Ranger real-time steering + knockback decay
	var move_vec := _read_ranger_input()
	var total_vel := move_vec * RANGER_SPEED + _ranger_knockback
	_ranger_knockback = _ranger_knockback.move_toward(Vector2.ZERO, delta * 420.0)
	ranger_pos += total_vel * delta
	ranger_pos.x = clampf(ranger_pos.x, ARENA_RECT.position.x + 12.0, ARENA_RECT.end.x - 12.0)
	ranger_pos.y = clampf(ranger_pos.y, ARENA_RECT.position.y + 12.0, ARENA_RECT.end.y - 12.0)

	# 2. Active Orb flight resolution
	if not _active_orb_flight.is_empty():
		_active_orb_flight["t"] = float(_active_orb_flight["t"]) + delta
		if float(_active_orb_flight["t"]) >= float(_active_orb_flight["dur"]):
			var caught_ok := bool(_active_orb_flight["caught"])
			var chance_v := float(_active_orb_flight["chance"])
			var orbs_v := int(_active_orb_flight["orbs_left"])
			_active_orb_flight.clear()
			_finish_orb_impact(caught_ok, chance_v, orbs_v)
			if _resolved:
				queue_redraw()
				return

	# 3. Bait & Stun timers
	if _bait_active:
		_bait_timer -= delta
		if _bait_timer <= 0.0:
			_bait_active = false
	if _stun_timer > 0.0:
		_stun_timer = maxf(0.0, _stun_timer - delta)
		if _stun_timer == 0.0 and _post_stun_agitation_pending:
			_post_stun_agitation_pending = false
			calmness = clampf(calmness - 0.18, 0.0, 1.0)
			flee_meter = clampf(flee_meter + 0.10, 0.0, 1.0)

	# 4. Wild creature roaming & telegraphed attack cycle
	if _stun_timer <= 0.0:
		var spd := get_wild_effective_speed()
		if _bait_active:
			wild_pos = wild_pos.move_toward(_bait_pos, spd * delta)
		else:
			if wild_pos.distance_to(_wild_wander_target) < 10.0:
				_wild_wander_target = Vector2(
					randf_range(ARENA_RECT.position.x + 36.0, ARENA_RECT.end.x - 24.0),
					randf_range(ARENA_RECT.position.y + 18.0, ARENA_RECT.end.y - 18.0)
				)
			wild_pos = wild_pos.move_toward(_wild_wander_target, spd * delta)

		if _telegraph_active:
			_telegraph_timer += delta
			if _telegraph_timer >= _telegraph_duration:
				_execute_telegraphed_attack()
		else:
			var rate_mult := 1.45 if calmness < 0.35 else 1.0
			_attack_cooldown -= delta * rate_mult
			if _attack_cooldown <= 0.0:
				_attack_cooldown = randf_range(2.2, 3.2)
				trigger_wild_telegraph("ring" if randf() < 0.6 else "charge")

		# Agitated creatures gradually build flee tension
		if calmness < 0.30:
			flee_meter = clampf(flee_meter + delta * 0.045, 0.0, 1.0)
			if flee_meter >= 1.0:
				_resolve_capture("fled")

	# 5. Update sonic rings & projectiles
	var next_rings: Array[Dictionary] = []
	for ring in _sonic_rings:
		ring["elapsed"] = float(ring["elapsed"]) + delta
		var frac := clampf(float(ring["elapsed"]) / maxf(0.05, float(ring["dur"])), 0.0, 1.0)
		ring["radius"] = lerpf(10.0, SONIC_RING_MAX_RADIUS, 1.0 - pow(1.0 - frac, 2.0))
		if frac < 1.0:
			next_rings.append(ring)
	_sonic_rings = next_rings

	var next_proj: Array[Dictionary] = []
	for p in _projectiles:
		var pos: Vector2 = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["pos"] = pos
		p["life"] = float(p["life"]) - delta
		if pos.distance_to(ranger_pos) <= 14.0:
			apply_ranger_hit(pos)
			continue
		if float(p["life"]) > 0.0 and ARENA_RECT.grow(10.0).has_point(pos):
			next_proj.append(p)
	_projectiles = next_proj

	_refresh_hud()
	queue_redraw()


func _execute_telegraphed_attack() -> void:
	_telegraph_active = false
	if _telegraph_kind == "ring":
		if ranger_pos.distance_to(_telegraph_pos) <= 28.0:
			apply_ranger_hit(_telegraph_pos)
	else:
		var dir := wild_pos.direction_to(_telegraph_pos)
		if dir.length_squared() <= 0.01:
			dir = Vector2.LEFT
		_projectiles.append({
			"pos": wild_pos,
			"vel": dir * 135.0,
			"life": 2.0,
		})


func _read_ranger_input() -> Vector2:
	if InputMap.has_action("move_left") and InputMap.has_action("move_right") and InputMap.has_action("move_up") and InputMap.has_action("move_down"):
		var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if v.length_squared() > 0.01:
			return v
	var x := (1.0 if Input.is_action_pressed("ui_right") else 0.0) - (1.0 if Input.is_action_pressed("ui_left") else 0.0)
	var y := (1.0 if Input.is_action_pressed("ui_down") else 0.0) - (1.0 if Input.is_action_pressed("ui_up") else 0.0)
	return Vector2(x, y).normalized() if (x != 0.0 or y != 0.0) else Vector2.ZERO


func _resolve_capture(outcome: String, extra: Dictionary = {}) -> void:
	if _resolved:
		return
	_resolved = true
	if outcome == "caught" and DisplayServer.get_name() != "headless":
		var strip := SpriteGalleryStrip.offer_catch(self,extra.get("creature",{}))
		if strip:
			await strip.closed

	if outcome == "fled" or outcome == "out_of_orbs":
		_spawn_dust_burst(wild_pos)
		BattleSFX.play_cue("cancel", self)

	# Release capture lock so deferred out_of_orbs recall can fire cleanly
	var out_of_orbs := (GameState.preserve_orbs_left <= 0) or (outcome == "out_of_orbs")
	GameState.set_preserve_capture_in_progress(false)
	if out_of_orbs and GameState.preserve_active:
		GameState.end_preserve_expedition("out_of_orbs", true)

	var next_scene := lobby_scene_path if out_of_orbs else dome_scene_path
	var payload := extra.duplicate(true)
	payload["outcome"] = outcome
	payload["next_scene"] = next_scene
	payload["orbs_left"] = GameState.preserve_orbs_left
	capture_resolved.emit(outcome, payload)

	if perform_scene_change and not next_scene.is_empty():
		if is_inside_tree() and get_tree() != null:
			await get_tree().create_timer(0.65).timeout
		await GameState.transition_to_scene(next_scene, "", 0.24)


func _spawn_dust_burst(at_pos: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.position = at_pos
	p.one_shot = true
	p.explosiveness = 0.90
	p.amount = 20
	p.lifetime = 0.45
	p.spread = 180.0
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 68.0
	p.scale_amount_min = 2.0
	p.scale_amount_max = 3.5
	p.color = Color(0.92, 0.86, 0.72, 0.85)
	add_child(p)
	p.emitting = true


func _play_flash(col: Color) -> void:
	if not is_instance_valid(_flash_rect):
		return
	_flash_rect.color = col
	var tw := create_tween()
	tw.tween_property(_flash_rect, "color:a", 0.0, 0.32)


func _refresh_hud() -> void:
	if is_instance_valid(_orbs_label):
		_orbs_label.text = "BALLS: x%d" % GameState.preserve_orbs_left
	if is_instance_valid(_bait_btn):
		_bait_btn.disabled = _resolved or cd_bait_left > 0.0
		_bait_btn.text = "[1] BAIT (%.1fs)" % cd_bait_left if cd_bait_left > 0.0 else "[1] AMBER BAIT"
	if is_instance_valid(_sonic_btn):
		_sonic_btn.disabled = _resolved or cd_sonic_left > 0.0
		_sonic_btn.text = "[2] SONIC (%.1fs)" % cd_sonic_left if cd_sonic_left > 0.0 else "[2] SONIC PULSE"
	if is_instance_valid(_orb_btn):
		_orb_btn.disabled = _resolved or cd_orb_left > 0.0 or GameState.preserve_orbs_left <= 0
		_orb_btn.text = "[3] BALL (%.1fs)" % cd_orb_left if cd_orb_left > 0.0 else "[3] PRESERVE BALL"


func _set_status(msg: String) -> void:
	if is_instance_valid(_status_label):
		_status_label.text = msg


# ==============================================================================
# Procedural Real-Time Arena Drawing (Telegraphs, Sonic Rings, Calm/Flee Bar)
# ==============================================================================

func _draw() -> void:
	# 1. Storm-Glass Preserve Capture Arena Floor
	draw_rect(Rect2(0.0, 0.0, 384.0, 240.0), Color(0.05, 0.07, 0.12))
	draw_rect(ARENA_RECT, Color(0.11, 0.16, 0.21))
	draw_rect(ARENA_RECT, Color(0.20, 0.90, 1.0, 0.72), false, 2.0)

	# 2. Active Amber Bait Lure on floor
	if _bait_active:
		var bp := 0.60 + 0.40 * sin(_anim_time * 6.0)
		draw_circle(_bait_pos, 10.0, Color(1.0, 0.72, 0.20, 0.26 * bp))
		draw_circle(_bait_pos, 4.5, Color(1.0, 0.80, 0.28))

	# 3. Red/Amber Wild Attack Telegraph Ground Shapes
	if _telegraph_active:
		var tp := 0.55 + 0.45 * sin(_anim_time * 12.0)
		if _telegraph_kind == "ring":
			draw_circle(_telegraph_pos, 28.0, Color(1.0, 0.28, 0.20, 0.24 * tp))
			draw_arc(_telegraph_pos, 28.0, 0.0, TAU, 28, Color(1.0, 0.52, 0.20, 0.92), 2.0)
		else:
			draw_line(wild_pos, _telegraph_pos, Color(1.0, 0.36, 0.20, 0.78 * tp), 5.0)
			draw_circle(_telegraph_pos, 10.0, Color(1.0, 0.62, 0.22, 0.50))

	# 4. Expanding Cyan Sonic Pulse Rings
	for ring in _sonic_rings:
		var frac := clampf(float(ring["elapsed"]) / maxf(0.05, float(ring["dur"])), 0.0, 1.0)
		var alpha := (1.0 - frac) * 0.92
		draw_arc(ring["origin"] as Vector2, float(ring["radius"]), 0.0, TAU, 36, Color(0.22, 0.96, 1.0, alpha), 2.5)
		draw_arc(ring["origin"] as Vector2, maxf(4.0, float(ring["radius"]) - 5.0), 0.0, TAU, 32, Color(0.85, 1.0, 1.0, alpha * 0.5), 1.0)

	# 5. Field Ranger Avatar
	draw_circle(ranger_pos + Vector2(0.0, 6.0), 7.0, Color(0.0, 0.0, 0.0, 0.35))
	draw_rect(Rect2(ranger_pos.x - 5.0, ranger_pos.y - 8.0, 10.0, 12.0), Color(0.18, 0.64, 0.88))
	draw_rect(Rect2(ranger_pos.x - 4.0, ranger_pos.y - 14.0, 8.0, 6.5), Color(0.95, 0.80, 0.66))
	draw_rect(Rect2(ranger_pos.x - 5.0, ranger_pos.y - 16.0, 10.0, 3.0), Color(1.0, 0.76, 0.22))

	# 6. Wild Creature + Live Calm / Flee Telemetry Bar Above Creature
	var bob := sin(_anim_time * 4.0) * 1.8 if _stun_timer <= 0.0 else 0.0
	draw_circle(wild_pos + Vector2(0.0, 10.0), 12.0, Color(0.0, 0.0, 0.0, 0.35))
	if _wild_tex != null:
		var tint := Color(0.65, 0.95, 1.0) if _stun_timer > 0.0 else Color.WHITE
		draw_texture_rect(_wild_tex, Rect2(wild_pos + Vector2(-20.0, -24.0 + bob), Vector2(40.0, 40.0)), false, tint)
	else:
		draw_circle(wild_pos + Vector2(0.0, bob), 14.0, Color(0.95, 0.56, 0.24))

	if _stun_timer > 0.0:
		draw_arc(wild_pos + Vector2(0.0, -18.0), 10.0, _anim_time * 6.0, _anim_time * 6.0 + TAU * 0.65, 16, Color(0.24, 0.96, 1.0), 2.0)

	# Calm / Flee dual bar directly above creature
	var bar_w := 48.0
	var bx := wild_pos.x - bar_w * 0.5
	var by := wild_pos.y - 34.0
	draw_rect(Rect2(bx - 1.0, by - 1.0, bar_w + 2.0, 10.0), Color(0.04, 0.06, 0.10, 0.92))
	var calm_col := Color(0.26, 0.92, 0.54) if calmness >= 0.45 else Color(1.0, 0.42, 0.24)
	draw_rect(Rect2(bx, by, bar_w * clampf(calmness, 0.0, 1.0), 4.0), calm_col)
	draw_rect(Rect2(bx, by + 5.0, bar_w * clampf(flee_meter, 0.0, 1.0), 3.0), Color(1.0, 0.28, 0.28))
	var state_tag := "STUNNED" if _stun_timer > 0.0 else ("CALM" if calmness >= 0.45 else "AGITATED")
	draw_string(ThemeDB.fallback_font, Vector2(bx, by - 3.0), state_tag, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 6, calm_col.lightened(0.2))

	# 7. Wild Projectiles & Active Preserve Orb Flight
	for p in _projectiles:
		draw_circle(p["pos"] as Vector2, 5.0, Color(1.0, 0.44, 0.18))
		draw_circle(p["pos"] as Vector2, 2.5, Color(1.0, 0.92, 0.65))

	if not _active_orb_flight.is_empty():
		var frac := clampf(float(_active_orb_flight["t"]) / maxf(0.05, float(_active_orb_flight["dur"])), 0.0, 1.0)
		var opos: Vector2 = (_active_orb_flight["from"] as Vector2).lerp(_active_orb_flight["to"] as Vector2, frac)
		opos.y -= sin(frac * PI) * 28.0
		# Classic Poké Ball flight sprite (red top, white bottom, dark band, white center button)
		draw_circle(opos, 6.2, Color(0.07, 0.08, 0.11))
		draw_circle(opos, 5.2, Color(0.96, 0.96, 0.95))
		var top_arc := PackedVector2Array()
		top_arc.append(opos + Vector2(-5.2, 0.0))
		for ai in range(9):
			var ang := PI + (float(ai) / 8.0) * PI
			top_arc.append(opos + Vector2(cos(ang) * 5.2, sin(ang) * 5.2))
		top_arc.append(opos + Vector2(5.2, 0.0))
		draw_colored_polygon(top_arc, Color(0.86, 0.14, 0.16))
		draw_rect(Rect2(opos.x - 5.4, opos.y - 0.9, 10.8, 1.8), Color(0.07, 0.08, 0.11))
		draw_circle(opos, 2.2, Color(0.07, 0.08, 0.11))
		draw_circle(opos, 1.3, Color(0.98, 0.98, 0.98))


func _make_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb


func _make_tool_btn(text: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 7)
	btn.add_theme_stylebox_override("normal", _make_style(bg, border.darkened(0.2), 1, 3))
	btn.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.14), border, 2, 3))
	btn.add_theme_stylebox_override("disabled", _make_style(Color(0.08, 0.09, 0.13), Color(0.28, 0.30, 0.36), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	return btn


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)
