class_name ApexWardenNPC
extends CharacterBody2D

## Interactable Warden boss placed at the northern pedestal of each Warden Trial Arena.
## Supports progression gating (required_previous_trial_id), Gen 5 challenge title banner,
## BattleArena launch with trial hazard preset, automatic first-clear EmblemRewardPopup on
## victory return, and scaled REMATCH? YES/NO prompts after clearing.

signal challenge_started(trial_id: String, battle_context: Dictionary)
signal rematch_prompt_opened(trial_id: String)
signal locked_hint_shown(message: String)
signal emblem_ceremony_opened(reward_payload: Dictionary)

@export var trial_id: String = "trial_01_taro"
@export var required_previous_trial_id: String = ""
@export var warden_roster: Array[Dictionary] = []
@export var pre_battle_lines: PackedStringArray = PackedStringArray([
	"Welcome to my Warden Trial! Show me the bond between you and your partner!",
])
@export var victory_lines: PackedStringArray = PackedStringArray([
	"Magnificent battle! You have proven yourself worthy of this Apex Emblem!",
])
@export var can_rematch: bool = true
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var pixel_font: Font

var active_emblem_popup: EmblemRewardPopup = null
var active_warden_reward_modal: WardenRewardModal = null
var active_rematch_layer: CanvasLayer = null

var _banner_layer: CanvasLayer = null
var _interacting_player: OverworldPlayer = null
var _is_busy: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("apex_wardens"):
		add_to_group("apex_wardens")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(20.0, 16.0)
		col.shape = shape
		add_child(col)

	call_deferred("check_pending_trial_victory")


func check_pending_trial_victory() -> Dictionary:
	var canon_self := GameState._resolve_canonical_trial_id(trial_id)
	var pending := GameState._resolve_canonical_trial_id(GameState.pending_completed_trial_id)
	if pending.is_empty() or pending != canon_self:
		return {}

	GameState.pending_completed_trial_id = ""
	if GameState.is_trial_cleared(canon_self):
		return {}

	var reward := GameState.complete_apex_trial(canon_self, true, true)
	var modal_scene := load("res://ui/WardenRewardModal.tscn") as PackedScene
	var modal := modal_scene.instantiate() as WardenRewardModal if modal_scene != null else WardenRewardModal.new()
	active_warden_reward_modal = modal
	modal.dismissed.connect(func() -> void:
		active_warden_reward_modal = null
		if is_instance_valid(_interacting_player):
			_interacting_player.set_movement_locked(false)
	)
	add_child(modal)
	modal.show_trial_victory(reward)
	emblem_ceremony_opened.emit(reward)
	return reward


func interact(player: OverworldPlayer = null) -> void:
	if _is_busy or is_instance_valid(active_emblem_popup) or is_instance_valid(active_warden_reward_modal) or is_instance_valid(active_rematch_layer):
		return
	_interacting_player = player

	# 1. Check previous trial prerequisite
	if not required_previous_trial_id.strip_edges().is_empty() and not GameState.is_trial_cleared(required_previous_trial_id):
		var prev_meta := GameState.get_trial_data(required_previous_trial_id)
		var prev_name := str(prev_meta.get("warden_name", required_previous_trial_id))
		var msg := "Clear %s's Warden Trial first before challenging this Arena!" % prev_name
		BattleSFX.play_cue("cancel", self)
		_show_brief_banner("TRIAL LOCKED", msg, Color(1.0, 0.44, 0.34))
		locked_hint_shown.emit(msg)
		return

	var gym := get_parent()
	while gym != null and not gym.has_method("enter_chamber"):
		gym = gym.get_parent()
	if gym != null and not gym.chamber_complete():
		if gym.get("is_puzzle_solved"):
			gym.enter_chamber()
		else:
			_show_brief_banner("TRIAL LOCKED", "Open the hall gate, then cross the inner chamber.", Color.GOLD)
		return

	# 2. If already cleared -> offer scaled REMATCH? YES / NO prompt
	if GameState.is_trial_cleared(trial_id):
		if can_rematch:
			_open_rematch_prompt()
		else:
			var v_line := victory_lines[0] if not victory_lines.is_empty() else "You have already conquered this Warden Trial!"
			_show_brief_banner(_get_warden_name().to_upper(), v_line, Color(0.32, 0.94, 0.88))
		return

	# 3. Launch first-time Warden Trial Challenge
	await _start_trial_challenge(false)


func _open_rematch_prompt() -> void:
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(true)

	active_rematch_layer = CanvasLayer.new()
	active_rematch_layer.layer = 86
	add_child(active_rematch_layer)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	active_rematch_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(248.0, 0.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 8.0, 10.0, 8.0))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var lbl := Label.new()
	lbl.text = "REMATCH %s (LV.%d)? " % [_get_warden_name().to_upper(), GameState.get_current_level_cap()]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font(pixel_font))
	lbl.add_theme_font_size_override("font_size", 7)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	vbox.add_child(lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)

	var yes_btn := Button.new()
	yes_btn.text = "YES — REMATCH!"
	yes_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MesozoicUIStyle.style_bronze_button(yes_btn, pixel_font, 6, true, false)
	yes_btn.pressed.connect(confirm_rematch)
	row.add_child(yes_btn)

	var no_btn := Button.new()
	no_btn.text = "NO"
	no_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MesozoicUIStyle.style_bronze_button(no_btn, pixel_font, 6, false, true)
	no_btn.pressed.connect(cancel_rematch)
	row.add_child(no_btn)

	yes_btn.grab_focus()
	rematch_prompt_opened.emit(trial_id)


func confirm_rematch() -> void:
	if is_instance_valid(active_rematch_layer):
		active_rematch_layer.queue_free()
	active_rematch_layer = null
	await _start_trial_challenge(true)


func cancel_rematch() -> void:
	if is_instance_valid(active_rematch_layer):
		active_rematch_layer.queue_free()
	active_rematch_layer = null
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(false)


func _start_trial_challenge(is_rematch: bool) -> void:
	if _is_busy:
		return
	_is_busy = true
	if is_instance_valid(_interacting_player):
		_interacting_player.set_movement_locked(true)

	var meta := GameState.get_trial_data(trial_id)
	var warden_name := _get_warden_name()
	var banner_col: Color = meta.get("emblem_color", Color(1.0, 0.72, 0.22)) as Color
	BattleSFX.play_cue("evolve", self)
	if DisplayServer.get_name() != "headless" and not pre_battle_lines.is_empty() and is_inside_tree():
		var typed_lines: Array[String] = []
		for ln in pre_battle_lines:
			typed_lines.append(str(ln))
		await _show_warden_dialogue_and_wait("APEX %s" % warden_name.to_upper(), typed_lines, banner_col)
	else:
		_show_brief_banner("APEX %s CHALLENGES YOU!" % warden_name.to_upper(), pre_battle_lines[0] if not pre_battle_lines.is_empty() else "", banner_col, 0.45)
		await get_tree().create_timer(0.32).timeout

	var canon_id := GameState._resolve_canonical_trial_id(trial_id)
	GameState.current_gym_trial_id = canon_id
	GameState.active_trial_id = canon_id
	if DisplayServer.get_name() != "headless" and is_inside_tree():
		var cutin := WardenIntroDirector.new()
		add_child(cutin)
		cutin.play_cutin(canon_id, false, 1.05)
		await cutin.cutin_finished
	var ctx := build_warden_battle_context(is_rematch)
	challenge_started.emit(canon_id, ctx)

	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, _interacting_player, battle_scene_path)
	else:
		if is_instance_valid(_interacting_player):
			_interacting_player.set_movement_locked(false)
	_is_busy = false


const CANONICAL_WARDEN_ROSTERS: Dictionary = {
	"trial_01_taro": [
		{ "species_id": "geodude",    "level": 12, "nature": "impish" },
		{ "species_id": "trilobug",   "level": 13, "nature": "adamant" },
		{ "species_id": "tricerock",  "level": 14, "nature": "adamant", "held_item": "oran_sap_berry", "is_boss_ace": true },
	],
	"trial_02_mirei": [
		{ "species_id": "pteravolt",  "level": 19, "nature": "timid" },
		{ "species_id": "ankylith",   "level": 20, "nature": "impish" },
		{ "species_id": "fulgurops",  "level": 22, "nature": "modest", "held_item": "sitrus_berry", "is_boss_ace": true },
	],
	"trial_03_garrick": [
		{ "species_id": "velorix",    "level": 27, "nature": "jolly" },
		{ "species_id": "tricerock",  "level": 28, "nature": "impish" },
		{ "species_id": "ashenmaw",   "level": 30, "nature": "adamant", "held_item": "sitrus_berry", "is_boss_ace": true },
	],
	"trial_04_soren": [
		{ "species_id": "sapshell",   "level": 34, "nature": "calm" },
		{ "species_id": "muk",        "level": 35, "nature": "adamant" },
		{ "species_id": "tentacruel", "level": 36, "nature": "timid" },
		{ "species_id": "resinmaw",   "level": 38, "nature": "adamant", "held_item": "sitrus_berry", "is_boss_ace": true },
	],
	"trial_05_yara": [
		{ "species_id": "lutrickle",  "level": 42, "nature": "calm" },
		{ "species_id": "nautilore",  "level": 43, "nature": "modest" },
		{ "species_id": "spinosurge", "level": 44, "nature": "jolly" },
		{ "species_id": "monsoodon",  "level": 46, "nature": "modest", "held_item": "sitrus_berry", "is_boss_ace": true },
	],
	"trial_06_cael": [
		{ "species_id": "lapras",     "level": 50, "nature": "calm" },
		{ "species_id": "cryobreon",  "level": 51, "nature": "modest" },
		{ "species_id": "weavile",    "level": 52, "nature": "jolly" },
		{ "species_id": "cryodon",    "level": 54, "nature": "adamant", "held_item": "sitrus_berry", "is_boss_ace": true },
	],
	"trial_07_orin": [
		{ "species_id": "amberglow",  "level": 58, "nature": "modest" },
		{ "species_id": "cradily",    "level": 59, "nature": "calm" },
		{ "species_id": "verdalo",    "level": 60, "nature": "adamant" },
		{ "species_id": "cycadwing",  "level": 62, "nature": "jolly", "held_item": "sitrus_berry", "is_boss_ace": true },
	],
	"trial_08_draka": [
		{ "species_id": "skarmory",   "level": 65, "nature": "impish" },
		{ "species_id": "aggron",     "level": 66, "nature": "impish" },
		{ "species_id": "haxorus",    "level": 67, "nature": "jolly" },
		{ "species_id": "dragonite",  "level": 68, "nature": "adamant" },
		{ "species_id": "spinosurge", "level": 70, "nature": "adamant", "held_item": "sitrus_berry", "is_boss_ace": true },
	],
}


# First clears introduce awakening gradually. Returning champions and Hard
# challengers always face the full opening burst.
static func ace_entry_charge(trial: String, rematch: bool, hard: bool) -> float:
	if not rematch and not hard:
		match trial:
			"trial_01_taro", "trial_02_mirei": return 0.0
			"trial_03_garrick", "trial_04_soren": return 50.0
	return 100.0


func build_warden_battle_context(is_rematch: bool = false) -> Dictionary:
	var meta := GameState.get_trial_data(trial_id)
	var canon_id := GameState._resolve_canonical_trial_id(trial_id)
	var scale_lv := GameState.get_current_level_cap() if is_rematch else maxi(14, int(meta.get("level_cap_after", 22)) - 6)
	var roster: Array[Dictionary] = []

	var diff_lv_offset: int = 0 if is_rematch else DifficultyManager.get_warden_level_offset()
	var effective_specs: Array = warden_roster
	if effective_specs.is_empty():
		effective_specs = CANONICAL_WARDEN_ROSTERS.get(canon_id, CANONICAL_WARDEN_ROSTERS["trial_01_taro"]) as Array
	for spec in effective_specs:
		var sp_id := str(spec.get("species_id", "tricerock")).to_lower()
		var base_lv := scale_lv if is_rematch else int(spec.get("level", scale_lv))
		var lv := clampi(base_lv + diff_lv_offset, 5, GameState.MAX_LEVEL)
		var mon := GameState.create_creature(sp_id, lv, str(spec.get("nature", "adamant")))
		var mlist: Array[String] = GameState.get_default_moves_for_level(sp_id, lv)
		# On Standard/Story first-time Gym clears, replace raw 110-120 BP instant-OHKO nukes on Aces
		# with crisp 80-90 BP STAB moves so on-level starters never get unfairly 1-shotted (Hard/Rematch keep full kit!)
		if (not is_rematch) and (not DifficultyManager.is_hard_mode()) and bool(spec.get("is_boss_ace", false)):
			var swap_map: Dictionary = {
				"fossil_clamp": "rock_slide",
				"hydro_pump": "surf",
				"outrage": "dragon_claw",
			}
			for mi in range(mlist.size()):
				var old_m := str(mlist[mi])
				if swap_map.has(old_m):
					var rep_m := str(swap_map[old_m])
					if MoveDatabase.has_move(rep_m) and not mlist.has(rep_m):
						mlist[mi] = rep_m
		mon["moves"] = mlist
		if spec.has("held_item"):
			mon["held_item"] = str(spec["held_item"])
		if DifficultyManager.is_hard_mode():
			DifficultyManager.apply_hard_mode_ev_spread(mon, "physical" if bool(spec.get("is_boss_ace", false)) else "balanced")
		roster.append(mon)

	var is_taro_trial := (canon_id == "trial_01_taro")
	var ctx: Dictionary = {
		"mode": "trainer",
		"trainer_id": "warden_" + canon_id,
		"trainer_name": _get_warden_name(),
		"trainer_role": str(preload("res://scripts/hd2d/hd2d_gym_arenas.gd").get_trial_profile(canon_id).warden_role),
		"is_apex_trial": true,
		"ace_entry_charge": ace_entry_charge(canon_id, is_rematch, DifficultyManager.is_hard_mode()),
		"trial_id": canon_id,
		"is_rematch": is_rematch,
		"party_roster": roster,
		"prize_money": int(meta.get("reward_currency", 1200)),
		"hazard_preset_id": str(meta.get("hazard_preset_id", "canopy_spores")),
		"habitat_id": "triassic_stadium" if is_taro_trial else GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
		"show_spectators": true,
		"arena_mode": "stadium",
	}
	FieldEffectManager.configure_gym(ctx, canon_id)
	if is_taro_trial:
		ctx["arena_theme"] = "triassic_stadium"
		ctx["field_effect_id"] = FieldEffectManager.FIELD_BASALT_STADIUM
		ctx["dialogue_encounter_id"] = "warden_taro_trial_01"
		ctx["enables_phase_shift"] = true
	return WardenIntroDirector.enrich_trial_battle_context(ctx)


func _get_warden_name() -> String:
	var meta := GameState.get_trial_data(trial_id)
	return str(meta.get("warden_name", "Warden Monty"))


func _show_brief_banner(title: String, body: String, accent: Color, duration: float = 2.0) -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_banner_layer):
		_banner_layer.queue_free()
	_banner_layer = CanvasLayer.new()
	_banner_layer.layer = 85
	add_child(_banner_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(20.0, 92.0)
	panel.size = Vector2(344.0, 48.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
	_banner_layer.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	var t_lbl := Label.new()
	t_lbl.text = title
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_size_override("font_size", 9)
	t_lbl.add_theme_color_override("font_color", accent)
	vbox.add_child(t_lbl)

	if not body.is_empty():
		var b_lbl := Label.new()
		b_lbl.text = body
		b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b_lbl.add_theme_font_size_override("font_size", 7)
		b_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
		vbox.add_child(b_lbl)

	var banner_ref := _banner_layer
	var close_banner := func() -> void:
		if is_instance_valid(banner_ref):
			banner_ref.queue_free()
		if _banner_layer == banner_ref:
			_banner_layer = null
	var tw := create_tween()
	tw.tween_interval(duration)
	tw.tween_property(panel, "modulate:a", 0.0, 0.22)
	tw.tween_callback(close_banner)
	HD2DDialogueBox.attach_dismiss_on_confirm(banner_ref, tw, close_banner)


func _show_warden_dialogue_and_wait(speaker: String, lines: Variant, accent: Color) -> void:
	var line_list: Array[String] = []
	if lines is PackedStringArray:
		for raw_s in (lines as PackedStringArray):
			line_list.append(str(raw_s))
	elif lines is Array:
		for raw_s in (lines as Array):
			line_list.append(str(raw_s))
	if line_list.is_empty() or not is_inside_tree() or get_tree() == null:
		return
	var layer := CanvasLayer.new()
	layer.name = "WardenChallengeDialogueLayer"
	layer.layer = 66
	add_child(layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(10.0, 157.0)
	panel.size = Vector2(364.0, 75.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
	layer.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var face := WardenIntroDirector.get_warden_portrait(trial_id)
	if face != null:
		var portrait := TextureRect.new()
		portrait.texture = face
		portrait.custom_minimum_size = Vector2(56,56)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(portrait)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 1)
	row.add_child(vb)

	var sp_lbl := Label.new()
	sp_lbl.text = speaker.to_upper()
	sp_lbl.add_theme_font_size_override("font_size", 8)
	sp_lbl.add_theme_color_override("font_color", accent)
	vb.add_child(sp_lbl)

	var txt_lbl := Label.new()
	txt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	txt_lbl.add_theme_font_size_override("font_size", 9)
	txt_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	vb.add_child(txt_lbl)

	var hint_lbl := Label.new()
	hint_lbl.text = "[E / ENTER] ▼"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_lbl.add_theme_font_size_override("font_size", 5)
	hint_lbl.add_theme_color_override("font_color", Color(0.96, 0.80, 0.34))
	vb.add_child(hint_lbl)

	for raw_ln in line_list:
		var msg := str(raw_ln).strip_edges()
		if msg.is_empty():
			continue
		txt_lbl.text = msg
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		var debounce := 0.22
		var waiting := true
		while waiting and is_inside_tree():
			await get_tree().process_frame
			debounce = maxf(0.0, debounce - get_process_delta_time())
			hint_lbl.modulate.a = 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.006)
			if debounce <= 0.0:
				var pressed := (
					Input.is_key_pressed(KEY_E)
					or Input.is_key_pressed(KEY_ENTER)
					or Input.is_key_pressed(KEY_KP_ENTER)
					or Input.is_key_pressed(KEY_SPACE)
					or Input.is_key_pressed(KEY_Z)
					or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
					or Input.is_action_pressed("ui_accept")
					or (InputMap.has_action("interact") and Input.is_action_pressed("interact"))
					or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
				)
				if pressed:
					waiting = false
					if AudioManager != null:
						AudioManager.play_ui_sfx("confirm")
					await get_tree().create_timer(0.18).timeout

	if is_instance_valid(layer):
		layer.queue_free()
