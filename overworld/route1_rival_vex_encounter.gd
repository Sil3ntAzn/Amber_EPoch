class_name Route1RivalVexEncounter
extends StaticBody2D

## One-time Rival Rory Northern Exit Encounter on Route 1 — Cycad Trail
## (res://overworld/route1_rival_vex_encounter.gd).
##
## Strictly gated:
##  - ONLY active on Route 1 (`route_1`) when StoryFlags.HAS_STARTER == true
##    AND StoryFlags.ACT1_VEX_ROUTE1_EXIT == false AND not trainer defeated.
##  - Dynamically brings Rory's type-advantaged starter against the player's starter
##    (Kindlony -> Finnyx, Finnyx -> Cycylo, Cycylo -> Kindlony) at Lv. 7.
##  - Triggered via sightline Area2D across the northern exit road OR `[E]` interact.
##  - Uses manual-advance Obsidian/Amber dialogue (zero auto-skip!) -> 1v1 natural-arena
##    PB Ranked battle (show_spectators = false) -> post-battle heal & banter beat
##    restoring party HP and unlocking the road north to Ochre Town!

signal encounter_started
signal battle_launched(battle_context: Dictionary)
signal encounter_completed

const TRAINER_ID: String = "rival_vex_route1_exit"
const INPUT_LOCKOUT_SEC: float = 0.25

@export var allowed_zone_id: String = "route_1"
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

var sight_area: Area2D = null
var vex_sprite: BW2CharacterSprite = null
var actor_facing: Vector2 = Vector2.DOWN
var actor_is_walking: bool = false

var _is_active_encounter: bool = false
var _is_running: bool = false
var _active_player: OverworldPlayer = null
var _dlg_layer: CanvasLayer = null
var _speaker_lbl: Label = null
var _body_lbl: Label = null
var _chevron_lbl: Control = null
var _lines: Array[Dictionary] = []
var _line_idx: int = 0
var _is_typing: bool = false
var _visible_chars: float = 0.0
var _input_lockout: float = 0.0
var _chevron_bob_t: float = 0.0


func _resolve_parent_zone_id() -> String:
	var p: Node = get_parent()
	while p != null:
		if p is OverworldZone2D:
			return (p as OverworldZone2D).zone_id.strip_edges().to_lower()
		p = p.get_parent()
	return GameState.current_zone_id.strip_edges().to_lower() if GameState != null else ""


static func resolve_vex_counter_starter() -> String:
	## Always sends out the starter with a strict type advantage over the player's chosen starter:
	##   Kindlony (Fire)  -> Finnyx (Water)
	##   Finnyx   (Water) -> Cycylo (Grass)
	##   Cycylo   (Grass) -> Kindlony (Fire)
	if GameState != null:
		return GameState.resolve_rival_counter_starter()
	return "finnyx"


func are_requirements_met() -> bool:
	if GameState == null:
		return false
	var z_id := _resolve_parent_zone_id()
	if z_id != allowed_zone_id.strip_edges().to_lower():
		return false
	if not bool(GameState.get_flag(StoryFlags.HAS_STARTER, false)):
		return false
	if bool(GameState.get_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, false)):
		return false
	if GameState.is_trainer_defeated(TRAINER_ID):
		return false
	return true


func is_encounter_active() -> bool:
	return _is_active_encounter and visible


func get_interact_prompt() -> String:
	var rname := GameState.get_rival_name() if GameState != null else "Rory"
	return "Talk to Rival %s" % rname


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("route1_rival_vex"):
		add_to_group("route1_rival_vex")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(18.0, 14.0)
		col.shape = sh
		add_child(col)

	vex_sprite = BW2CharacterSprite.new()
	vex_sprite.name = "RivalVexSprite"
	vex_sprite.target_height_px = 28.0
	add_child(vex_sprite)
	vex_sprite.set_character_role("rival")
	vex_sprite.set_facing_dir(Vector2.DOWN)

	# Full-width sightline Area2D spanning wall-to-wall across Route 1's northern exit approach
	sight_area = Area2D.new()
	sight_area.name = "VexExitSightlineArea"
	sight_area.collision_layer = 0
	sight_area.collision_mask = 1 | 2 | 4
	sight_area.position = Vector2(0.0, 14.0)
	var scol := CollisionShape2D.new()
	var ssh := RectangleShape2D.new()
	ssh.size = Vector2(720.0, 72.0)
	scol.shape = ssh
	sight_area.add_child(scol)
	add_child(sight_area)
	sight_area.body_entered.connect(_on_sight_body_entered)
	if GameState != null and GameState.has_signal("story_flag_changed") and not GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.connect(_on_story_flag_changed)

	refresh_spawn_state()


func _exit_tree() -> void:
	_close_dialogue_ui(true)
	if GameState != null and GameState.has_signal("story_flag_changed") and GameState.story_flag_changed.is_connected(_on_story_flag_changed):
		GameState.story_flag_changed.disconnect(_on_story_flag_changed)


func _on_story_flag_changed(_f: String = "", _v: Variant = null) -> void:
	refresh_spawn_state()


func refresh_spawn_state() -> void:
	_is_active_encounter = are_requirements_met()
	visible = _is_active_encounter
	collision_layer = 4 if _is_active_encounter else 0
	collision_mask = 0
	if is_instance_valid(sight_area):
		sight_area.set_deferred("monitoring", _is_active_encounter)
		sight_area.set_deferred("monitorable", false)
	if not _is_active_encounter and _is_running:
		_close_dialogue_ui(true)


func _physics_process(_delta: float) -> void:
	if not _is_active_encounter or _is_running:
		return
	if is_instance_valid(sight_area) and sight_area.monitoring:
		for body in sight_area.get_overlapping_bodies():
			if body is OverworldPlayer:
				var pl := body as OverworldPlayer
				if not pl.movement_locked:
					trigger_encounter(pl)
					return
	# Wall-to-wall northern exit horizon check so players cannot skirt the cliff trees past Rory
	if is_inside_tree() and get_tree() != null:
		for node in get_tree().get_nodes_in_group("player"):
			if node is OverworldPlayer:
				var p := node as OverworldPlayer
				if not p.movement_locked and p.global_position.y <= global_position.y + 48.0:
					trigger_encounter(p)
					return


func _on_sight_body_entered(body: Node) -> void:
	if not _is_active_encounter or _is_running:
		return
	if body is OverworldPlayer:
		var pl := body as OverworldPlayer
		if not pl.movement_locked:
			trigger_encounter(pl)


func interact(player: OverworldPlayer = null) -> Dictionary:
	refresh_spawn_state()
	if not _is_active_encounter:
		return { "ok": false, "reason": "already_cleared_or_inactive" }
	if _is_running:
		return { "ok": false, "reason": "busy" }
	return trigger_encounter(player)


func trigger_encounter(player: OverworldPlayer = null) -> Dictionary:
	refresh_spawn_state()
	if not _is_active_encounter or _is_running:
		return { "ok": false, "reason": "inactive" }
	_is_running = true
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
		_active_player.velocity = Vector2.ZERO
	if AudioManager != null:
		AudioManager.trigger_trainer_sight()
	encounter_started.emit()

	if DisplayServer.get_name() == "headless":
		var ctx := build_battle_context()
		battle_launched.emit(ctx)
		_is_running = false
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		return { "ok": true, "battle_context": ctx }

	_build_dialogue_lines()
	_walk_up_to_player_then_open_dialogue()
	return { "ok": true, "dialogue_open": true }


func _walk_up_to_player_then_open_dialogue() -> void:
	# Pop classic '!' emote over the player & smoothly walk Rival Rory up to face them!
	if is_instance_valid(_active_player) and is_inside_tree():
		var z: Node = get_parent()
		while z != null and not (z is OverworldZone2D):
			z = z.get_parent()
		if z is OverworldZone2D:
			var stage := (z as OverworldZone2D).hd2d_stage
			if is_instance_valid(stage) and is_instance_valid(stage.player_billboard):
				var cd := (z as Node).get_node_or_null("CutsceneDirector") as CutsceneDirector
				if cd == null:
					cd = CutsceneDirector.new()
					cd.name = "CutsceneDirector"
					z.add_child(cd)
				cd.spawn_emote_above_3d(stage.player_billboard, "!", 0.95, 1.88)

		var target_delta := _active_player.global_position - global_position
		if target_delta.length() > 26.0:
			var face_dir := Vector2.DOWN if absf(target_delta.y) >= absf(target_delta.x) else (Vector2.RIGHT if target_delta.x > 0.0 else Vector2.LEFT)
			if target_delta.y < 0.0 and absf(target_delta.y) >= absf(target_delta.x):
				face_dir = Vector2.UP
			_active_player.set_facing(-face_dir)
			var stop_pos := _active_player.global_position - face_dir * 22.0
			await get_tree().create_timer(0.28).timeout
			if not is_inside_tree() or not is_instance_valid(_active_player):
				actor_is_walking = false
				return
			actor_is_walking = true
			while is_inside_tree() and is_instance_valid(_active_player):
				var diff := stop_pos - global_position
				var dist := diff.length()
				if dist <= 2.5:
					global_position = stop_pos
					break
				var dir := diff / dist
				actor_facing = Vector2.RIGHT if absf(dir.x) > absf(dir.y) and dir.x > 0.0 else (Vector2.LEFT if absf(dir.x) > absf(dir.y) else (Vector2.DOWN if dir.y >= 0.0 else Vector2.UP))
				if is_instance_valid(vex_sprite):
					vex_sprite.set_facing_dir(actor_facing)
				var dt := get_process_delta_time()
				if dt <= 0.0:
					dt = 1.0 / 60.0
				global_position += dir * minf(dist, 104.0 * dt)
				await get_tree().process_frame
			actor_is_walking = false
		if not is_inside_tree() or not is_instance_valid(_active_player):
			return
		var final_dir := _active_player.global_position - global_position
		if final_dir.length() > 1.0:
			actor_facing = Vector2.RIGHT if absf(final_dir.x) > absf(final_dir.y) and final_dir.x > 0.0 else (Vector2.LEFT if absf(final_dir.x) > absf(final_dir.y) else (Vector2.DOWN if final_dir.y >= 0.0 else Vector2.UP))
			if is_instance_valid(vex_sprite):
				vex_sprite.set_facing_dir(actor_facing)
			_active_player.set_facing(-actor_facing)
	_open_dialogue_ui()


func _build_dialogue_lines() -> void:
	var p_name: String = GameState.get_player_display_name() if GameState != null else "Aurora"
	var vex_sp: String = resolve_vex_counter_starter()
	var vex_name: String = vex_sp.capitalize()
	_lines = [
		{
			"speaker": "Rival Rory",
			"accent": Color("#FFB84D"),
			"text": "Still crawling through Cycad Trail, %s? I've already charted the ridge into Ochre Town while you were busy chasing bugs." % p_name,
		},
		{
			"speaker": "Rival Rory",
			"accent": Color("#FF8E3C"),
			"text": "My %s just mastered its first elemental surge. Step up—let's see if you're actually Trial-worthy or just more Triassic fossil-bait!" % vex_name,
		},
	]


func build_battle_context() -> Dictionary:
	var vex_sp := resolve_vex_counter_starter()
	if GameState != null:
		GameState.rival_starter_id = vex_sp
		GameState.set_flag("rival_vex_starter", vex_sp, false)
	var ace := GameState.create_starter_instance(vex_sp, 7)
	ace["nature"] = "jolly"
	return {
		"mode": "trainer",
		"trainer_id": TRAINER_ID,
		"trainer_name": "Rival Rory",
		"boss_id": "rival_vex",
		"vex_counter_starter": vex_sp,
		"ai_archetype": "aggressive",
		"party_roster": [ace],
		"prize_money": 480,
		"is_doubles": false,
		"battle_format": "singles_1v1",
		"show_spectators": false,
		"arena_mode": "natural",
		"arena_theme": "forest",
		"event_flag_to_set": StoryFlags.ACT1_VEX_ROUTE1_EXIT,
		"no_story_side_effects": false,
		"zone_id": "route_1",
		"habitat_id": "cycad_trail",
		"weather": GameState.current_overworld_weather if GameState != null else 0,
	}


func complete_post_battle_heal_banter(auto_save: bool = false) -> Dictionary:
	## Helper invoked after Rory is defeated on Route 1 (also mirrored in GameState.record_battle_outcome).
	if GameState == null:
		return { "ok": false }
	GameState.mark_trainer_defeated(TRAINER_ID, false)
	GameState.set_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, true, false)
	if WorldProgression != null:
		WorldProgression.complete_story_beat("beat_02_vex_route1_exit")
	GameState.heal_full_party(auto_save)
	refresh_spawn_state()
	encounter_completed.emit()
	return {
		"ok": true,
		"flag_set": StoryFlags.ACT1_VEX_ROUTE1_EXIT,
		"healed": true,
		"vex_starter": resolve_vex_counter_starter(),
	}


func _finish_dialogue_and_launch_battle() -> void:
	_close_dialogue_ui(false)
	var ctx := build_battle_context()
	battle_launched.emit(ctx)
	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, _active_player, battle_scene_path)
	else:
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		_is_running = false


# ==============================================================================
# Manual-Advance Carved Basalt & Amber Pre-Battle Dialogue Box (Zero Auto-Skip!)
# ==============================================================================

func _open_dialogue_ui() -> void:
	_close_dialogue_ui(false)
	_line_idx = 0
	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "Route1VexDialogueLayer"
	_dlg_layer.layer = 76
	add_child(_dlg_layer)
	MesozoicUIStyle.register_active_dialogue(_dlg_layer)

	var title_f: Font = ZoneBannerRibbon.get_title_font()
	var body_f: Font = ZoneBannerRibbon.get_subtitle_font()

	var panel := PanelContainer.new()
	panel.name = "Route1VexDialoguePanel"
	panel.position = Vector2(10.0, 164.0)
	panel.size = Vector2(364.0, 66.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 10.0, 8.0)
	_dlg_layer.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var p_tex := BW2CharacterSprite.load_portrait("vex")
	if p_tex != null:
		var p_frame := PanelContainer.new()
		p_frame.name = "SpeakerPortraitFrame"
		p_frame.custom_minimum_size = Vector2(48.0, 48.0)
		p_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		MesozoicUIStyle.apply_carved_basalt_portrait_frame(p_frame, 3.0)
		hbox.add_child(p_frame)
		var ptr := TextureRect.new()
		ptr.texture = p_tex
		ptr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ptr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ptr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		p_frame.add_child(ptr)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 3)
	hbox.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	_speaker_lbl = Label.new()
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_font_override("font", title_f)
	_speaker_lbl.add_theme_font_size_override("font_size", 10)
	_speaker_lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.94))
	_speaker_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_speaker_lbl.add_theme_constant_override("shadow_offset_y", 1)
	hdr.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_override("font", body_f)
	_body_lbl.add_theme_font_size_override("font_size", 10)
	_body_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	_body_lbl.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.05, 0.90))
	_body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(_body_lbl)

	_chevron_lbl = MesozoicUIStyle.attach_pulsing_continue_caret(panel, title_f, "[E]", 8, 11.0, 6.0)
	_chevron_lbl.visible = false

	_display_current_line()


func _display_current_line() -> void:
	if _line_idx < 0 or _line_idx >= _lines.size() or not is_instance_valid(_body_lbl):
		return
	var entry: Dictionary = _lines[_line_idx]
	var raw_spk := str(entry.get("speaker", "RIVAL RORY"))
	_speaker_lbl.text = (GameState.format_story_text(raw_spk) if GameState != null else raw_spk).to_upper()
	_speaker_lbl.add_theme_color_override("font_color", entry.get("accent", Color("#FFB84D")) as Color)
	var raw_txt := str(entry.get("text", ""))
	var txt := GameState.format_story_text(raw_txt) if GameState != null else raw_txt
	_body_lbl.text = txt
	_input_lockout = INPUT_LOCKOUT_SEC
	var instant_mode := TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant_mode or cps <= 0.0 or cps >= 500.0 or txt.is_empty():
		_finish_line_instantly()
	else:
		_is_typing = true
		_visible_chars = 0.0
		_body_lbl.visible_characters = 0
		if is_instance_valid(_chevron_lbl):
			_chevron_lbl.visible = false


func _finish_line_instantly() -> void:
	_is_typing = false
	_input_lockout = INPUT_LOCKOUT_SEC
	if is_instance_valid(_body_lbl):
		_body_lbl.visible_characters = -1
	if is_instance_valid(_chevron_lbl):
		_chevron_lbl.visible = true


func _process(delta: float) -> void:
	if not is_instance_valid(_dlg_layer):
		return
	if _input_lockout > 0.0:
		_input_lockout = maxf(0.0, _input_lockout - delta)
	if _is_typing and is_instance_valid(_body_lbl):
		var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
		_visible_chars += delta * maxf(12.0, cps)
		var total_len := _body_lbl.text.length()
		if int(_visible_chars) >= total_len:
			_finish_line_instantly()
		else:
			_body_lbl.visible_characters = int(_visible_chars)


func _input(event: InputEvent) -> void:
	if not is_instance_valid(_dlg_layer):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return
	var advance := false
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		advance = true
	elif event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
			advance = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			advance = true
	if not advance:
		return
	get_viewport().set_input_as_handled()
	if _input_lockout > 0.0:
		return
	if _is_typing:
		_finish_line_instantly()
		return
	_line_idx += 1
	if _line_idx < _lines.size():
		if AudioManager != null:
			AudioManager.play_sfx("ui_confirm", 0.0, -5.0)
		_display_current_line()
	else:
		_finish_dialogue_and_launch_battle()


func _close_dialogue_ui(unlock_player: bool) -> void:
	if is_instance_valid(_dlg_layer):
		_dlg_layer.queue_free()
	_dlg_layer = null
	_speaker_lbl = null
	_body_lbl = null
	_chevron_lbl = null
	if unlock_player:
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		_is_running = false
