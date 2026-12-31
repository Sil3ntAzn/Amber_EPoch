class_name ApexObservatory
extends BuildingInterior

## Gen 5 Paleo-Tech Apex Observatory Summit & Champion Rory Twist Sequence.
## 1. Panoramic storm-glass overlook + smoking battle-scarred arena floor.
## 2. Stepping onto the observatory trigger locks movement, pans Camera2D to
##    Grand Warden Ernest (3-line reveal: Rival Rory claimed the Epoch Champion throne),
##    steps Rival Rory forward from the overlook, and fires the Champion VS flash banner.
## 3. Dynamically builds Champion Rory's 6-creature roster around his evolved
##    GameState.rival_starter_id (holding amber_heart Primal Awakening catalyst)
##    + a high-level revived Fossil counterpart, passing hazard_preset_id = "tri_era_conduit_shift".
## 4. On defeating Rory, calls GameState.complete_champion_run() and opens HallOfEpochsPopup.

signal twist_cutscene_started
signal twist_beat_shown(speaker: String, line: String)
signal champion_battle_launched(battle_context: Dictionary)
signal champion_ceremony_opened(popup: HallOfEpochsPopup, completion_result: Dictionary)

const AURELIUS_REVEAL_LINES: Array[String] = [
	"See the scorch mark at your feet? That's where my last attack landed.",
	"Your rival Rory saw it coming. By the time I turned around, he'd beaten me.",
	"Our new Epoch Champion had one request. A phone. He wanted to call his sister.",
]

const VEX_FINAL_LINES: Array[String] = [
	"Took you long enough. I beat Ernest, took the title and still had time to call home.",
	"Kaia held the phone to the window. Three taps. First time I've heard that sound at home since March took our partner.",
	"I used to look back to see how far behind you were. Lately I look because I need you there. Now get over here and try to take my title!",
]

@export_group("Observatory Flow")
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var auto_save_on_victory: bool = true
@export var cutscene_auto_advance: bool = false
@export var cutscene_step_delay: float = 0.25
@export var vs_banner_duration: float = 0.90

var observatory_trigger: Area2D = null
var aurelius_actor: _ObservatoryActor = null
var champion_vex_actor: _ObservatoryActor = null
var active_hall_popup: HallOfEpochsPopup = null

var _cutscene_running: bool = false
var _cutscene_triggered: bool = false
var _waiting_for_advance: bool = false
var _dialogue_layer: CanvasLayer = null
var _dialogue_panel: PanelContainer = null
var _portrait_frame: PanelContainer = null
var _portrait_rect: TextureRect = null
var _speaker_label: Label = null
var _dialogue_label: Label = null
var _vs_flash: EpochCouncilChamber._DiagonalVSBanner = null


func _ready() -> void:
	interior_preset = "custom"
	hd2d_room_kind_override = "apex_observatory"
	if room_size.x <= 16.0 or room_size.y <= 16.0:
		room_size = Vector2(368.0, 272.0)
	if accent_color.a <= 0.01:
		accent_color = Color(1.0, 0.82, 0.26)
	if secondary_accent.a <= 0.01:
		secondary_accent = Color(0.20, 0.94, 1.0)
	override_follower_policy = true
	allow_follower = true
	_title_text = "APEX OBSERVATORY SUMMIT"
	if GameState != null and (
		GameState.pending_completed_trial_id.strip_edges().to_lower() == "champion_vex"
		or (bool(GameState.get_flag(GameState.StoryFlags.CHAMPION_VEX_DEFEATED, false)) and not GameState.all_councilors_cleared())
	):
		_cutscene_triggered = true

	super._ready()
	_build_dialogue_hud()
	call_deferred("check_pending_champion_victory")


func _exit_tree() -> void:
	_waiting_for_advance = false
	_cutscene_running = false
	if is_instance_valid(_vs_flash):
		_vs_flash.queue_free()
		_vs_flash = null
	if is_instance_valid(player):
		player.set_movement_locked(false)


func _get_extra_diorama_refs() -> Dictionary:
	var npcs: Array[Node] = []
	if is_instance_valid(aurelius_actor):
		aurelius_actor.set_meta("character_role", "grand_warden_aurelius")
		aurelius_actor.set_meta("base_facing", Vector2.DOWN)
		npcs.append(aurelius_actor)
	if is_instance_valid(champion_vex_actor):
		champion_vex_actor.set_meta("character_role", "rival")
		champion_vex_actor.set_meta("base_facing", Vector2.DOWN)
		champion_vex_actor.set_meta("hd2d_y_offset", 0.08)
		npcs.append(champion_vex_actor)
	return { "assistants": npcs }


func _populate_preset_contents() -> void:
	if entities_layer.get_node_or_null("ObservatorySummit") != null:
		return
	var summit := Node2D.new()
	summit.name = "ObservatorySummit"
	summit.y_sort_enabled = true
	summit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	entities_layer.add_child(summit)

	# 1. Smoking scorched arena floor + panoramic storm-glass overlook backdrop
	var scorched := _SmokingArenaFloor.new()
	scorched.name = "SmokingArenaFloor"
	scorched.position = Vector2(0.0, -18.0)
	scorched.z_index = -2
	summit.add_child(scorched)

	# 2. Grand Warden Ernest beside the smoking arena
	aurelius_actor = _ObservatoryActor.new()
	aurelius_actor.name = "GrandWardenAurelius"
	aurelius_actor.role_id = "aurelius"
	aurelius_actor.coat_color = Color(0.92, 0.88, 0.78)
	aurelius_actor.trim_color = Color(1.0, 0.78, 0.24)
	aurelius_actor.tag_text = "ERNEST"
	aurelius_actor.position = Vector2(-56.0, -44.0)
	summit.add_child(aurelius_actor)

	# 3. Champion Rival Rory standing at the panoramic northern overlook
	champion_vex_actor = _ObservatoryActor.new()
	champion_vex_actor.name = "ChampionRivalVex"
	champion_vex_actor.role_id = "vex"
	champion_vex_actor.coat_color = Color(0.14, 0.18, 0.28)
	champion_vex_actor.trim_color = Color(1.0, 0.42, 0.20)
	champion_vex_actor.tag_text = (GameState.get_rival_name() if GameState != null else "Rory").to_upper()
	champion_vex_actor.position = Vector2(0.0, -96.0)
	summit.add_child(champion_vex_actor)

	# 4. Observatory Twist Trigger Area2D
	observatory_trigger = Area2D.new()
	observatory_trigger.name = "ObservatoryTwistTrigger"
	observatory_trigger.monitoring = not _cutscene_triggered
	observatory_trigger.monitorable = not _cutscene_triggered
	observatory_trigger.position = Vector2(0.0, 44.0)
	var col := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(room_size.x - 40.0, 26.0)
	col.shape = shape
	observatory_trigger.add_child(col)
	observatory_trigger.body_entered.connect(_on_observatory_trigger_entered)
	summit.add_child(observatory_trigger)


func _build_dialogue_hud() -> void:
	_dialogue_layer = CanvasLayer.new()
	_dialogue_layer.name = "ObservatoryDialogueLayer"
	_dialogue_layer.layer = 70
	_dialogue_layer.visible = false
	add_child(_dialogue_layer)

	_dialogue_panel = PanelContainer.new()
	_dialogue_panel.visible = false
	_dialogue_panel.position = Vector2(12.0, 174.0)
	_dialogue_panel.size = Vector2(360.0, 56.0)
	_dialogue_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dialogue_panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
	_dialogue_layer.add_child(_dialogue_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	_dialogue_panel.add_child(hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_frame.custom_minimum_size = Vector2(44.0, 44.0)
	MesozoicUIStyle.apply_carved_basalt_portrait_frame(_portrait_frame, 3.0)
	hbox.add_child(_portrait_frame)

	_portrait_rect = TextureRect.new()
	_portrait_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_rect.custom_minimum_size = Vector2(40.0, 40.0)
	_portrait_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_frame.add_child(_portrait_rect)
	_portrait_frame.visible = false

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 2)
	hbox.add_child(vbox)

	_speaker_label = Label.new()
	if pixel_font != null:
		_speaker_label.add_theme_font_override("font", pixel_font)
	_speaker_label.add_theme_font_size_override("font_size", 8)
	_speaker_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	vbox.add_child(_speaker_label)

	_dialogue_label = Label.new()
	_dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if pixel_font != null:
		_dialogue_label.add_theme_font_override("font", pixel_font)
	_dialogue_label.add_theme_font_size_override("font_size", 7)
	_dialogue_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	vbox.add_child(_dialogue_label)


func _on_observatory_trigger_entered(body: Node) -> void:
	if _cutscene_triggered or _cutscene_running:
		return
	if GameState != null and (
		GameState.pending_completed_trial_id.strip_edges().to_lower() == "champion_vex"
		or (bool(GameState.get_flag(GameState.StoryFlags.CHAMPION_VEX_DEFEATED, false)) and not GameState.all_councilors_cleared())
	):
		_cutscene_triggered = true
		if is_instance_valid(observatory_trigger):
			observatory_trigger.set_deferred("monitoring", false)
		return
	if body is Node2D and body.is_in_group("player"):
		start_twist_cutscene()


func _input(event: InputEvent) -> void:
	if not _waiting_for_advance:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var adv := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not adv and event is InputEventKey:
		var k := event as InputEventKey
		adv = k.pressed and not k.echo and k.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]
	if not adv and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		adv = mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	if adv:
		get_viewport().set_input_as_handled()
		advance_cutscene_line()


func advance_cutscene_line() -> void:
	_waiting_for_advance = false


func is_blocking_pause_menu() -> bool:
	if _cutscene_running or _waiting_for_advance:
		return true
	return super.is_blocking_pause_menu()


func is_cutscene_running() -> bool:
	return _cutscene_running


func check_pending_champion_victory() -> Dictionary:
	if GameState.pending_completed_trial_id == "resume_champion_ceremony":
		GameState.pending_completed_trial_id = ""
		return on_champion_vex_defeated(true, true)
	if GameState.pending_completed_trial_id.strip_edges().to_lower() == "champion_vex":
		GameState.pending_completed_trial_id = ""
		return on_champion_vex_defeated()
	return {}


func start_twist_cutscene() -> Dictionary:
	if _cutscene_running or _cutscene_triggered:
		return {}
	_cutscene_triggered = true
	_cutscene_running = true
	twist_cutscene_started.emit()

	if is_instance_valid(player):
		player.set_movement_locked(true)

	# 1. Pan Camera2D smoothly toward Grand Warden Ernest beside the smoking arena
	var orig_cam_offset := active_camera.offset if is_instance_valid(active_camera) else Vector2.ZERO
	if is_instance_valid(active_camera) and is_instance_valid(aurelius_actor) and is_instance_valid(player):
		var target_offset := (aurelius_actor.global_position - player.global_position) * 0.55
		var pan_tw := create_tween()
		pan_tw.tween_property(active_camera, "offset", target_offset, maxf(0.10, cutscene_step_delay)).set_trans(Tween.TRANS_SINE)
		await pan_tw.finished

	# 2. Grand Warden Ernest delivers the 3-line twist reveal
	if is_instance_valid(_dialogue_layer):
		_dialogue_layer.visible = true
	_dialogue_panel.visible = true
	for line_txt in AURELIUS_REVEAL_LINES:
		await _show_cutscene_line("GRAND WARDEN ERNEST", line_txt, Color(1.0, 0.82, 0.26))

	# 3. Rival Rory steps forward dramatically from the panoramic overlook
	BattleSFX.play_cue("glitch", self)
	if is_instance_valid(champion_vex_actor):
		var step_tw := create_tween()
		step_tw.tween_property(champion_vex_actor, "position", Vector2(0.0, -48.0), maxf(0.14, cutscene_step_delay)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if is_instance_valid(active_camera) and is_instance_valid(player):
			step_tw.parallel().tween_property(active_camera, "offset", Vector2(0.0, -42.0), maxf(0.14, cutscene_step_delay))
		await step_tw.finished

	for line_txt in VEX_FINAL_LINES:
		await _show_cutscene_line("CHAMPION RORY", line_txt, Color(1.0, 0.44, 0.22))

	_dialogue_panel.visible = false
	if is_instance_valid(_dialogue_layer):
		_dialogue_layer.visible = false
	if MesozoicUIStyle != null:
		MesozoicUIStyle.mark_dialogue_just_closed()
	if is_instance_valid(active_camera):
		active_camera.offset = orig_cam_offset

	# 4. Champion VS Flash Banner
	BattleSFX.play_cue("evolve", self)
	_vs_flash = EpochCouncilChamber._DiagonalVSBanner.new()
	_vs_flash.setup("VS  EPOCH CHAMPION %s" % (GameState.get_rival_name() if GameState != null else "Rory").to_upper(), "TRI-ERA CONDUIT SHIFT", Color(1.0, 0.46, 0.18), pixel_font)
	add_child(_vs_flash)
	if is_inside_tree() and get_tree() != null:
		await get_tree().create_timer(maxf(0.12, vs_banner_duration)).timeout
	if is_instance_valid(_vs_flash):
		_vs_flash.queue_free()
		_vs_flash = null

	# 5. Build Champion Rory 6-creature dynamic roster & launch BattleArena
	GameState.active_trial_id = "champion_vex"
	var ctx: Dictionary = {
		"mode": "trainer",
		"is_champion_battle": true,
		"trainer_id": "champion_vex",
		"trainer_name": "Champion %s" % (GameState.get_rival_name() if GameState != null else "Rory"),
		"party_roster": build_champion_vex_roster(),
		"hazard_preset_id": "tri_era_conduit_shift",
		"ai_profile": "kaelen_rush_multihit",
		"habitat_id": "obsidian_peak",
		"prize_money": 12000,
	}
	preload("res://scripts/hd2d/league_stages.gd").set_stage(ctx, "champion")
	champion_battle_launched.emit(ctx)

	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, player, battle_scene_path)
	else:
		GameState.pending_battle_context = ctx.duplicate(true)
		_cutscene_running = false
		if is_instance_valid(player):
			player.set_movement_locked(false)
	return ctx


func _show_cutscene_line(speaker: String, line_text: String, border_col: Color) -> void:
	var sb := _dialogue_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = border_col
	if is_instance_valid(_portrait_frame) and is_instance_valid(_portrait_rect):
		var p_tex := BW2CharacterSprite.load_portrait(speaker)
		_portrait_rect.texture = p_tex
		_portrait_frame.visible = p_tex != null
		var psb := _portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat
		if psb != null:
			psb.border_color = border_col
	var disp_spk := GameState.format_story_text(speaker) if GameState != null else speaker
	var disp_line := GameState.format_story_text(line_text) if GameState != null else line_text
	_speaker_label.text = disp_spk
	_dialogue_label.text = disp_line
	BattleSFX.play_cue("confirm", self)
	twist_beat_shown.emit(disp_spk, disp_line)

	if cutscene_auto_advance:
		if is_inside_tree() and get_tree() != null:
			await get_tree().create_timer(maxf(0.04, cutscene_step_delay)).timeout
		return

	_waiting_for_advance = true
	while _waiting_for_advance and is_inside_tree():
		await get_tree().process_frame


func build_champion_vex_roster() -> Array[Dictionary]:
	# Evolved Rival Starter (holding Primal Awakening catalyst "amber_heart")
	var rival_base := GameState.rival_starter_id.strip_edges().to_lower()
	if rival_base.is_empty():
		rival_base = str(GameState.get_flag("rival_vex_starter", "")).strip_edges().to_lower()
	if rival_base.is_empty():
		var p_start := GameState.player_starter_id.strip_edges().to_lower()
		rival_base = GameState.get_rival_counter_starter(p_start if not p_start.is_empty() else "kindlony")

	var evo_map: Dictionary = {
		"kindlony": "pyrodon",
		"finnyx": "tidalyx",
		"cycylo": "verdalo",
	}
	var ace_species: String = str(evo_map.get(rival_base, "tidalyx"))

	var specs: Array[Dictionary] = [
		{ "species": "aerodactyl",  "level": 76, "item": "focus_sash" },
		{ "species": "cryodon",     "level": 76, "item": "assault_vest" },
		{ "species": "fulgurops",   "level": 77, "item": "scope_lens" },
		{ "species": "tyranitar",   "level": 77, "item": "leftovers" },
		{ "species": "fusion",      "level": 78, "item": "primal_fang" },
		{ "species": ace_species,   "level": 80, "item": "amber_heart" }, # Evolved Rival Counter-Starter w/ Primal Awakening catalyst
	]

	var diff_offset: int = DifficultyManager.get_warden_level_offset()
	var roster: Array[Dictionary] = []
	for idx in range(specs.size()):
		var s: Dictionary = specs[idx]
		var sp_id: String = str(s["species"])
		var lv: int = clampi(int(s["level"]) + diff_offset, 1, GameState.MAX_LEVEL)
		var role := "ace" if idx == specs.size()-1 else ("fusion" if idx == specs.size()-2 else "support")
		var mon := preload("res://scripts/hd2d/league_stages.gd").opponent("champion", sp_id, lv, str(s["item"]), role)
		if DifficultyManager.is_hard_mode():
			DifficultyManager.apply_hard_mode_ev_spread(mon, "physical" if idx == specs.size() - 1 else "balanced")
		roster.append(mon)
	return roster


func on_champion_vex_defeated(open_ceremony: bool = true, resume_record: bool = false) -> Dictionary:
	_cutscene_triggered = true
	_cutscene_running = false
	if is_instance_valid(observatory_trigger):
		observatory_trigger.set_deferred("monitoring", false)
	if is_instance_valid(player):
		player.set_movement_locked(true)

	GameState.set_flag(GameState.StoryFlags.CHAMPION_VEX_DEFEATED, true, false)
	var result: Dictionary = GameState.complete_champion_run(auto_save_on_victory, resume_record)
	if open_ceremony:
		var hall_rec: Dictionary = result.get("record", {}) as Dictionary
		active_hall_popup = HallOfEpochsPopup.new(hall_rec, pixel_font)
		active_hall_popup.auto_save_on_exit = auto_save_on_victory
		add_child(active_hall_popup)
		champion_ceremony_opened.emit(active_hall_popup, result)
	return result


# ==============================================================================
# Procedural Panoramic Overlook, Smoking Scorched Arena & Summit Actors
# ==============================================================================

class _SmokingArenaFloor extends Node2D:
	var _t: float = 0.0
	var _smoke: CPUParticles2D = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_smoke = CPUParticles2D.new()
		_smoke.position = Vector2(0.0, -4.0)
		_smoke.amount = 22
		_smoke.lifetime = 2.0
		_smoke.preprocess = 0.8
		_smoke.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_smoke.emission_rect_extents = Vector2(44.0, 14.0)
		_smoke.direction = Vector2(0.15, -1.0)
		_smoke.spread = 22.0
		_smoke.gravity = Vector2(0.0, -10.0)
		_smoke.initial_velocity_min = 10.0
		_smoke.initial_velocity_max = 22.0
		_smoke.scale_amount_min = 2.0
		_smoke.scale_amount_max = 4.0
		_smoke.color = Color(0.75, 0.80, 0.90, 0.36)
		_smoke.emitting = true
		add_child(_smoke)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.62 + 0.38 * sin(_t * 3.5)
		# Panoramic storm-glass northern overlook skylight strip
		draw_rect(Rect2(-168.0, -118.0, 336.0, 32.0), Color(0.04, 0.08, 0.16))
		draw_rect(Rect2(-168.0, -118.0, 336.0, 32.0), Color(0.20, 0.94, 1.0, 0.72), false, 1.5)
		for sx: float in [-132.0, -78.0, -24.0, 30.0, 88.0, 136.0]:
			draw_circle(Vector2(sx, -104.0 + sin(sx) * 6.0), 1.5, Color(1.0, 0.92, 0.65, 0.80))

		# Scorched Tri-Era Champion Arena Ring
		draw_circle(Vector2.ZERO, 54.0, Color(0.09, 0.10, 0.14, 0.85))
		draw_arc(Vector2.ZERO, 54.0, 0.0, TAU, 40, Color(1.0, 0.76, 0.24, 0.78 * pulse), 2.5)
		draw_arc(Vector2.ZERO, 42.0, _t * 0.8, _t * 0.8 + TAU * 0.65, 32, Color(0.20, 0.94, 1.0, 0.65), 1.5)
		# Charred scorch fissures from Rory's battle with Ernest
		draw_line(Vector2(-26.0, -12.0), Vector2(18.0, 14.0), Color(0.03, 0.03, 0.05, 0.85), 3.0)
		draw_line(Vector2(22.0, -16.0), Vector2(-14.0, 16.0), Color(1.0, 0.44, 0.16, 0.45 * pulse), 1.5)


class _ObservatoryActor extends Node2D:
	var role_id: String = "aurelius"
	var coat_color: Color = Color(0.92, 0.88, 0.78)
	var trim_color: Color = Color(1.0, 0.78, 0.24)
	var tag_text: String = "NPC"
	var _t: float = 0.0
	var _char_sprite: BW2CharacterSprite = null

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_char_sprite = BW2CharacterSprite.new()
		_char_sprite.name = "ObservatoryCharSprite"
		_char_sprite.target_height_px = 30.0
		add_child(_char_sprite)
		_char_sprite.set_character_role(role_id)
		_char_sprite.set_facing_dir(Vector2.DOWN)

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if is_instance_valid(_char_sprite) and _char_sprite.has_valid_sheet():
			draw_string(ThemeDB.fallback_font, Vector2(-26.0, -28.0), tag_text, HORIZONTAL_ALIGNMENT_CENTER, 52, 6, trim_color.lightened(0.25))
			return
		var bob := sin(_t * 3.0) * 0.8
		draw_circle(Vector2(0.0, 5.0), 7.5, Color(0.0, 0.0, 0.0, 0.35))
		draw_rect(Rect2(-7.0, -10.0 + bob, 14.0, 15.0), coat_color)
		draw_rect(Rect2(-6.0, -4.0 + bob, 12.0, 2.5), trim_color)
		draw_rect(Rect2(-5.0, -18.0 + bob, 10.0, 8.0), Color(0.94, 0.80, 0.66))
		draw_rect(Rect2(-6.0, -21.0 + bob, 12.0, 3.5), trim_color)
		draw_string(ThemeDB.fallback_font, Vector2(-24.0, -24.0), tag_text, HORIZONTAL_ALIGNMENT_CENTER, 48, 6, trim_color.lightened(0.25))
