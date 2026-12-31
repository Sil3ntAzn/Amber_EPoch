class_name EpochCouncilChamber
extends BuildingInterior

## Reusable Gen 5 Paleo-Tech Epoch Council Chamber for all 4 Councilors
## (Magnus, Pearl, Hugo, Dolores).
## - Locks southern exit behind the player on arrival until the Councilor is defeated.
## - Interacting with the Councilor plays a diagonal Gen 5 VS banner, sets
##   GameState.active_trial_id = "council_" + councilor_id, and launches BattleArena
##   with hazard_preset_id and ai_profile.
## - On victory: marks councilor cleared in GameState, unlocks glowing return pad back
##   to EpochCitadelHub, and preserves classic Elite 4 tension (zero auto-HP heal).

signal vs_banner_shown(councilor_id: String, councilor_name: String)
signal councilor_battle_started(councilor_id: String, battle_context: Dictionary)
signal councilor_defeated(councilor_id: String)
signal return_pad_unlocked(councilor_id: String)
signal exit_blocked_locked(message: String)

const League := preload("res://scripts/hd2d/league_stages.gd")
const DEFAULT_COUNCIL_CONFIGS: Dictionary = {
	"kaelen": {
		"name": "Councilor Magnus Booker",
		"era_title": "TRIASSIC VANGUARD",
		"hazard_preset_id": "caldera_vents",
		"ai_profile": "kaelen_rush_multihit",
		"accent": Color(1.0, 0.44, 0.16),
		"coat": Color(0.76, 0.24, 0.14),
		"victory_line": "I heard him purr. You can go.",
		"species": ["pyrobreon", "volcarona", "fusion", "ashenmaw"],
		"items": ["heat_rock", "focus_sash", "scope_lens", "primal_fang"],
	},
	"lyra": {
		"name": "Councilor Pearl Okafor",
		"era_title": "JURASSIC SYLVAN",
		"hazard_preset_id": "canopy_spores",
		"ai_profile": "lyra_decoy_perish",
		"accent": Color(0.26, 0.92, 0.48),
		"coat": Color(0.18, 0.56, 0.34),
		"victory_line": "Take a seed. Bring it back when it blooms.",
		"species": ["cradily", "archaoplume", "fusion", "amberglow"],
		"items": ["leftovers", "sitrus_berry", "lum_amber_berry", "resonance_amp"],
	},
	"vance": {
		"name": "Councilor Hugo Bellamy",
		"era_title": "CRETACEOUS TEMPEST",
		"hazard_preset_id": "storm_conduits",
		"ai_profile": "vance_pivot_sound",
		"accent": Color(0.18, 0.90, 1.0),
		"coat": Color(0.14, 0.38, 0.62),
		"victory_line": "Quiet again. I can hear the sea.",
		"species": ["jolteon", "fulgurops", "fusion", "monsoodon"],
		"items": ["chrono_capacitor", "heavy_duty_boots", "resonance_amp", "damp_rock"],
	},
	"petra": {
		"name": "Councilor Dolores",
		"era_title": "TECTONIC ARCHON",
		"hazard_preset_id": "tectonic_pulses",
		"ai_profile": "petra_haze_baton",
		"accent": Color(0.96, 0.72, 0.24),
		"coat": Color(0.56, 0.42, 0.20),
		"victory_line": "Rock gives way. Good foundations hold.",
		"species": ["tyranitar", "torterra", "fusion", "ankylith"],
		"items": ["focus_sash", "assault_vest", "leftovers", "weakness_policy"],
	},
}

@export_group("Epoch Councilor Configuration")
@export_enum("kaelen", "lyra", "vance", "petra") var councilor_id: String = "kaelen"
@export var councilor_name: String = ""
@export var era_title: String = ""
@export var hazard_preset_id: String = ""
@export var ai_profile: String = ""
@export var councilor_roster: Array[Dictionary] = []

@export_group("Flow & Transitions")
@export_file("*.tscn") var hub_scene_path: String = "res://overworld/epoch_citadel_hub.tscn"
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var perform_scene_change: bool = true
@export var vs_banner_duration: float = 0.85

var councilor_npc: _CouncilorBossActor = null

var _door_locked: bool = true
var _lock_seal_visual: _DoorLockSealVisual = null
var _chamber_hud: CanvasLayer = null
var _header_label: Label = null
var _notice_label: Label = null
var _vs_overlay: _DiagonalVSBanner = null
var _is_busy: bool = false


func _ready() -> void:
	_apply_councilor_defaults()
	interior_preset = "custom"
	hd2d_room_kind_override = "epoch_council_chamber"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(336.0, 240.0)
	override_follower_policy = true
	allow_follower = true
	_title_text = councilor_name.to_upper()

	super._ready()
	if is_instance_valid(_lock_seal_visual):
		_lock_seal_visual.visible = false
	_build_chamber_hud()
	_sync_door_lock_state()
	call_deferred("check_pending_chamber_victory")


func _process(delta: float) -> void:
	super._process(delta)
	if is_instance_valid(_notice_label) and is_instance_valid(player):
		_notice_label.get_parent().visible = player.position.y < 62.0 and not _is_busy


func _get_extra_diorama_refs() -> Dictionary:
	var npcs: Array[Node] = []
	if is_instance_valid(councilor_npc):
		var role_map := League.ROLES
		councilor_npc.set_meta("character_role", str(role_map.get(councilor_id.to_lower(), "ace_trainer")))
		councilor_npc.set_meta("base_facing", Vector2.DOWN)
		councilor_npc.set_meta("hd2d_y_offset", 0.34)
		npcs.append(councilor_npc)
	return {
		"assistants": npcs,
		"councilor_id": councilor_id,
		"accent_color": accent_color,
	}


func _apply_councilor_defaults() -> void:
	var key := councilor_id.strip_edges().to_lower()
	var cfg: Dictionary = DEFAULT_COUNCIL_CONFIGS.get(key, DEFAULT_COUNCIL_CONFIGS["kaelen"]) as Dictionary
	if councilor_name.strip_edges().is_empty():
		councilor_name = str(cfg["name"])
	if era_title.strip_edges().is_empty():
		era_title = str(cfg["era_title"])
	if hazard_preset_id.strip_edges().is_empty():
		hazard_preset_id = str(cfg["hazard_preset_id"])
	if ai_profile.strip_edges().is_empty():
		ai_profile = str(cfg["ai_profile"])
	if accent_color.a <= 0.01:
		accent_color = cfg["accent"] as Color
	if secondary_accent.a <= 0.01:
		secondary_accent = Color(1.0, 0.82, 0.28)


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("ChamberProps") != null:
		return
	var props := Node2D.new()
	props.name = "ChamberProps"
	props.y_sort_enabled = true
	props.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(props)

	var cfg: Dictionary = DEFAULT_COUNCIL_CONFIGS.get(councilor_id.to_lower(), DEFAULT_COUNCIL_CONFIGS["kaelen"]) as Dictionary
	councilor_npc = _CouncilorBossActor.new()
	councilor_npc.name = "Councilor_%s" % councilor_id.capitalize()
	councilor_npc.owner_chamber = self
	councilor_npc.coat_color = cfg["coat"] as Color
	councilor_npc.trim_color = accent_color
	councilor_npc.position = Vector2(0.0, -56.0)
	props.add_child(councilor_npc)

	var banks := StaticBody2D.new()
	banks.name = "HallFootprint"
	banks.collision_layer = 2
	banks.collision_mask = 0
	props.add_child(banks)
	for side: float in [-1,1]:
		match councilor_id:
			"lyra":
				_add_wall_segment(banks,Rect2(74 if side>0 else -168,-42,94,102))
				_add_wall_segment(banks,Rect2(side*139-16,60,32,34))
			"vance":
				for i in 3:
					var x := side * (81 if i==1 else 120)
					_add_wall_segment(banks,Rect2(x-15,-74+i*62,30,30))
			"petra":
				_add_wall_segment(banks,Rect2(side*107-14,-67,28,28))
				_add_wall_segment(banks,Rect2(side*60-14,32,28,28))
			_:
				_add_wall_segment(banks,Rect2(50 if side>0 else -168,-42,118,102))
				_add_wall_segment(banks,Rect2(side*72-10,61,20,20))
	if councilor_id == "lyra":
		_add_wall_segment(banks,Rect2(-16,-28,32,88))

	_lock_seal_visual = _DoorLockSealVisual.new()
	_lock_seal_visual.name = "EntryDoorLockSeal"
	_lock_seal_visual.position = Vector2(0.0, get_room_rect().end.y - 6.0)
	_lock_seal_visual.width = exit_pad_width + 6.0
	add_child(_lock_seal_visual)


func _build_chamber_hud() -> void:
	_chamber_hud = CanvasLayer.new()
	_chamber_hud.name = "CouncilChamberHUD"
	_chamber_hud.layer = 62
	add_child(_chamber_hud)

	var top := MarginContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top.offset_left = -210.0
	top.offset_right = -8.0
	top.offset_top = 8.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chamber_hud.add_child(top)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_theme_constant_override("separation", 2)
	top.add_child(vbox)

	var panel := PanelContainer.new()
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 5.0, 10.0, 5.0))
	vbox.add_child(panel)

	_header_label = Label.new()
	_header_label.text = "SEALED · CHALLENGE COUNCILOR"
	_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if pixel_font != null:
		_header_label.add_theme_font_override("font", pixel_font)
	_header_label.add_theme_font_size_override("font_size", 7)
	_header_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	panel.add_child(_header_label)

	_notice_label = Label.new()
	_notice_label.visible = false
	_notice_label.custom_minimum_size.x = 305.0
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if pixel_font != null:
		_notice_label.add_theme_font_override("font", pixel_font)
	_notice_label.add_theme_font_size_override("font_size", 7)
	_notice_label.add_theme_color_override("font_color", Color(1.0, 0.46, 0.36))
	var caption := PanelContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9, 5, 9, 5))
	_chamber_hud.add_child(caption)
	caption.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	caption.grow_vertical = Control.GROW_DIRECTION_BEGIN
	caption.offset_left = -164
	caption.offset_right = 164
	caption.offset_top = -54
	caption.offset_bottom = -22
	caption.add_child(_notice_label)


func _sync_door_lock_state() -> void:
	_door_locked = not GameState.is_councilor_cleared(councilor_id)
	if is_instance_valid(_lock_seal_visual):
		_lock_seal_visual.set_locked(_door_locked, accent_color)
	if is_instance_valid(_header_label):
		if _door_locked:
			var seat: Dictionary = League.SEATS.get(councilor_id, League.SEATS.kaelen)
			_header_label.text = str(seat.hall).to_upper() + "   /   COUNCIL"
			_show_notice(str(seat.line), Color("#FFF2CE"))
			_header_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
		else:
			_header_label.text = "CLEARED · RETURN CONDUIT OPEN"
			_header_label.add_theme_color_override("font_color", Color(0.45, 0.98, 0.88))


func is_door_locked() -> bool:
	return _door_locked


func check_pending_chamber_victory() -> bool:
	var expected := "council_" + councilor_id.strip_edges().to_lower()
	if GameState.pending_completed_trial_id.strip_edges().to_lower() == expected:
		GameState.pending_completed_trial_id = ""
		on_councilor_defeated()
		return true
	_sync_door_lock_state()
	return false


func build_councilor_roster() -> Array[Dictionary]:
	if not councilor_roster.is_empty():
		var custom_out: Array[Dictionary] = []
		for entry in councilor_roster:
			if entry is Dictionary:
				custom_out.append((entry as Dictionary).duplicate(true))
		return custom_out

	var cfg: Dictionary = DEFAULT_COUNCIL_CONFIGS.get(councilor_id.to_lower(), DEFAULT_COUNCIL_CONFIGS["kaelen"]) as Dictionary
	var species_arr: Array = cfg.get("species", ["pyrodon", "tidalyx", "verdalo", "pyrodon"]) as Array
	var items_arr: Array = cfg.get("items", ["sitrus_berry", "leftovers", "focus_sash", "weakness_policy"]) as Array
	var diff_offset: int = DifficultyManager.get_warden_level_offset()
	var base_lv: int = clampi(maxi(74, GameState.get_current_level_cap() - 6) + diff_offset, 10, GameState.MAX_LEVEL)

	var out: Array[Dictionary] = []
	for i in range(species_arr.size()):
		var sp_id: String = str(species_arr[i])
		var slot_bonus: int = 2 if i == species_arr.size() - 1 else (1 if i == species_arr.size() - 2 else 0)
		var lv: int = clampi(base_lv + slot_bonus, 1, GameState.MAX_LEVEL)
		var role := "ace" if i == species_arr.size()-1 else ("fusion" if sp_id == "fusion" else "support")
		var seat := councilor_id.to_lower() if DEFAULT_COUNCIL_CONFIGS.has(councilor_id.to_lower()) else "kaelen"
		var mon := League.opponent(seat, sp_id, lv, str(items_arr[i % items_arr.size()]), role)
		if DifficultyManager.is_hard_mode():
			DifficultyManager.apply_hard_mode_ev_spread(mon, "physical" if i == species_arr.size() - 1 else "balanced")
		out.append(mon)
	return out


func challenge_councilor(interacting_player: OverworldPlayer = null) -> Dictionary:
	if _is_busy:
		return {}

	var key := councilor_id.strip_edges().to_lower()
	if GameState.is_councilor_cleared(key):
		var cfg: Dictionary = DEFAULT_COUNCIL_CONFIGS.get(key, DEFAULT_COUNCIL_CONFIGS["kaelen"]) as Dictionary
		_show_notice(str(cfg.get("victory_line", "The return conduit is open!")), Color(0.42, 0.96, 0.88))
		return {}

	_is_busy = true
	var actor := interacting_player if is_instance_valid(interacting_player) else player
	if is_instance_valid(actor):
		actor.set_movement_locked(true)

	GameState.start_citadel_run()
	GameState.active_trial_id = "council_" + key

	# Gen 5 Diagonal VS Banner
	BattleSFX.play_cue("parry", self)
	vs_banner_shown.emit(key, councilor_name)
	await _play_diagonal_vs_banner(councilor_name, era_title + "   /   " + str(League.SEATS[key].hall), accent_color)

	var ctx: Dictionary = {
		"mode": "trainer",
		"is_epoch_council": true,
		"is_epoch_councilor": true,
		"councilor_id": key,
		"trainer_id": "council_" + key,
		"trainer_name": councilor_name,
		"party_roster": build_councilor_roster(),
		"hazard_preset_id": hazard_preset_id,
		"ai_profile": ai_profile,
		"habitat_id": "obsidian_peak",
		"prize_money": 6400,
	}
	League.set_stage(ctx, key)
	councilor_battle_started.emit(key, ctx)

	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, actor, battle_scene_path)
	else:
		GameState.pending_battle_context = ctx.duplicate(true)
		_is_busy = false
		if is_instance_valid(actor):
			actor.set_movement_locked(false)
	return ctx


func on_councilor_defeated() -> void:
	# Preserves classic Elite 4 tension: NO automatic HP heal!
	var key := councilor_id.strip_edges().to_lower()
	GameState.mark_councilor_cleared(key)
	_sync_door_lock_state()
	BattleSFX.play_cue("level_up", self)
	_show_notice(str(DEFAULT_COUNCIL_CONFIGS[key].victory_line) + "   •   Heal via Bag.", Color(0.45, 0.98, 0.86))
	councilor_defeated.emit(key)
	return_pad_unlocked.emit(key)
	if is_instance_valid(player):
		player.set_movement_locked(false)
	_is_busy = false


func trigger_exit(triggering_player: Node2D = null, do_scene_change: bool = true) -> void:
	if _is_exiting or _is_busy:
		return
	if _door_locked:
		var msg := "SEALED! DEFEAT %s TO UNLOCK THE RETURN CONDUIT." % councilor_name.to_upper()
		BattleSFX.play_cue("cancel", self)
		_show_notice(msg, Color(1.0, 0.44, 0.36))
		exit_blocked_locked.emit(msg)
		var actor := triggering_player if is_instance_valid(triggering_player) else player
		if is_instance_valid(actor):
			actor.global_position += Vector2(0.0, -16.0)
		_exit_grace_timer = 0.35
		return

	_is_exiting = true
	var actor := triggering_player if is_instance_valid(triggering_player) else player
	if is_instance_valid(actor) and actor.has_method("set_movement_locked"):
		actor.call("set_movement_locked", true)

	BattleSFX.play_cue("door_exit", self)
	exit_triggered.emit({ "scene_path": hub_scene_path, "councilor_id": councilor_id })
	if do_scene_change and perform_scene_change and not hub_scene_path.is_empty():
		await GameState.transition_to_scene(hub_scene_path, "", fade_duration)
	else:
		_is_exiting = false
		if is_instance_valid(actor) and actor.has_method("set_movement_locked"):
			actor.call("set_movement_locked", false)


func _show_notice(msg: String, col: Color) -> void:
	if not is_instance_valid(_notice_label):
		return
	_notice_label.text = msg
	_notice_label.add_theme_color_override("font_color", col)
	_notice_label.visible = true


func _play_diagonal_vs_banner(boss_name: String, subtitle: String, col: Color) -> void:
	if is_instance_valid(_vs_overlay):
		_vs_overlay.queue_free()
	_vs_overlay = _DiagonalVSBanner.new()
	_vs_overlay.setup("VS  %s" % boss_name.to_upper(), subtitle.to_upper(), col, pixel_font)
	add_child(_vs_overlay)
	if is_inside_tree() and get_tree() != null:
		await get_tree().create_timer(maxf(0.12, vs_banner_duration)).timeout
	if is_instance_valid(_vs_overlay):
		_vs_overlay.queue_free()
		_vs_overlay = null


# ==============================================================================
# Procedural Councilor Actor, Door Lock Seal & Diagonal Gen 5 VS Banner
# ==============================================================================

class _CouncilorBossActor extends StaticBody2D:
	var owner_chamber: EpochCouncilChamber = null
	var coat_color: Color = Color(0.76, 0.24, 0.14)
	var trim_color: Color = Color(1.0, 0.44, 0.16)
	var _t: float = 0.0

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_to_group("interactables")
		var col := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(22.0, 18.0)
		col.shape = shape
		add_child(col)

	func interact(player: OverworldPlayer = null) -> void:
		if is_instance_valid(owner_chamber):
			owner_chamber.challenge_councilor(player)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var bob := sin(_t * 3.0) * 1.0
		var pulse := 0.65 + 0.35 * sin(_t * 4.5)
		# Dais hologram halo beneath Councilor
		draw_arc(Vector2(0.0, 5.0), 16.0, 0.0, TAU, 28, Color(trim_color.r, trim_color.g, trim_color.b, 0.65 * pulse), 2.0)
		draw_circle(Vector2(0.0, 5.0), 8.0, Color(0.0, 0.0, 0.0, 0.35))
		draw_rect(Rect2(-7.0, -10.0 + bob, 14.0, 15.0), coat_color)
		draw_rect(Rect2(-6.0, -4.0 + bob, 12.0, 2.5), trim_color)
		draw_rect(Rect2(-5.0, -18.0 + bob, 10.0, 8.0), Color(0.94, 0.80, 0.66))
		draw_rect(Rect2(-6.0, -21.0 + bob, 12.0, 3.5), trim_color.lightened(0.15))


class _DoorLockSealVisual extends Node2D:
	var width: float = 42.0
	var _locked: bool = true
	var _accent: Color = Color(1.0, 0.44, 0.16)
	var _t: float = 0.0

	func set_locked(locked: bool, accent: Color) -> void:
		_locked = locked
		_accent = accent
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.55 + 0.45 * sin(_t * 5.0)
		var col := Color(1.0, 0.28, 0.28, 0.85 * pulse) if _locked else Color(0.24, 0.96, 0.86, 0.75 * pulse)
		draw_line(Vector2(-width * 0.5, 0.0), Vector2(width * 0.5, 0.0), col, 3.0 if _locked else 2.0)
		if _locked:
			draw_rect(Rect2(-12.0, -5.0, 24.0, 10.0), Color(0.18, 0.06, 0.08, 0.94))
			draw_rect(Rect2(-12.0, -5.0, 24.0, 10.0), Color(1.0, 0.34, 0.30), false, 1.0)
			draw_string(ThemeDB.fallback_font, Vector2(-12.0, 2.5), "LOCK", HORIZONTAL_ALIGNMENT_CENTER, 24, 6, Color(1.0, 0.72, 0.64))


class _DiagonalVSBanner extends CanvasLayer:
	var _title: String = ""
	var _subtitle: String = ""
	var _accent: Color = Color(1.0, 0.72, 0.22)
	var _font: Font = null
	var _draw_node: Control = null

	func setup(title_txt: String, sub_txt: String, col: Color, f: Font = null) -> void:
		_title = title_txt
		_subtitle = sub_txt
		_accent = col
		_font = f
		layer = 92
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _ready() -> void:
		_draw_node = _BannerCanvas.new()
		_draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
		_draw_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		(_draw_node as _BannerCanvas).title_text = _title
		(_draw_node as _BannerCanvas).sub_text = _subtitle
		(_draw_node as _BannerCanvas).accent = _accent
		(_draw_node as _BannerCanvas).pixel_font = _font
		add_child(_draw_node)


class _BannerCanvas extends Control:
	var title_text: String = ""
	var sub_text: String = ""
	var accent: Color = Color(1.0, 0.72, 0.22)
	var pixel_font: Font = null
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var sz := get_viewport_rect().size
		if sz.x <= 1.0:
			sz = Vector2(384.0, 240.0)
		var slide := clampf(_t / 0.16, 0.0, 1.0)
		var y_mid := sz.y * 0.5
		var band_h := 56.0
		var skew := 28.0
		var offset_x := lerpf(-sz.x, 0.0, slide)

		draw_rect(Rect2(Vector2.ZERO, sz), Color(0.01, 0.02, 0.05, 0.62 * slide))
		var poly := PackedVector2Array([
			Vector2(offset_x - skew, y_mid - band_h * 0.5),
			Vector2(offset_x + sz.x + skew, y_mid - band_h * 0.5 - 10.0),
			Vector2(offset_x + sz.x + skew, y_mid + band_h * 0.5 - 10.0),
			Vector2(offset_x - skew, y_mid + band_h * 0.5),
		])
		draw_colored_polygon(poly, Color(0.06, 0.09, 0.16, 0.96))
		draw_line(poly[0], poly[1], accent, 2.5)
		draw_line(poly[3], poly[2], Color(0.20, 0.94, 1.0), 2.5)

		# Kinetic Gen 5 speedlines
		for i in range(6):
			var ly := y_mid - 20.0 + float(i) * 8.0
			var lx := fmod(_t * 420.0 + float(i) * 67.0, sz.x)
			draw_line(Vector2(lx, ly), Vector2(lx + 42.0, ly - 1.5), Color(accent.r, accent.g, accent.b, 0.35), 1.5)

		var f := pixel_font if pixel_font != null else ThemeDB.fallback_font
		draw_string(f, Vector2(offset_x, y_mid - 4.0), title_text, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 12, Color(1.0, 0.94, 0.52))
		draw_string(f, Vector2(offset_x, y_mid + 14.0), sub_text, HORIZONTAL_ALIGNMENT_CENTER, sz.x, 8, accent.lightened(0.26))
