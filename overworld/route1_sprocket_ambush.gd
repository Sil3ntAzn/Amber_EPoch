class_name Route1SprocketAmbush
extends StaticBody2D

## Route 1 Preservation Society Sprocket Ambush (MISSION_PALEO_BIKE).
## Strictly gated:
##   - ONLY spawns/activates in route_1.tscn (NEVER in basalt_haven.tscn!)
##   - ONLY active when MET_WHEELWRIGHT == true AND SYNDICATE_SPROCKET_RECOVERED == false
##     AND OWN_PALEO_BIKE == false.
##   - Triggered by interacting ([E]) OR stepping into the grunts' sightline Area2D.
##   - Plays manual-advance dialogue (zero auto-skip!) -> launches Route 1 Trainer Battle (Lv. 6–7) ->
##     on victory, grunts drop the Amber-Drive Sprocket Key Item, flee, and despawn permanently.

signal ambush_started
signal battle_launched(battle_context: Dictionary)
signal ambush_cleared

const TRAINER_ID: String = "route1_syndicate_sprocket_grunts"
const INPUT_LOCKOUT_SEC: float = 0.25

@export var allowed_zone_id: String = "route_1"
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

var sight_area: Area2D = null
var grunt_a_sprite: BW2CharacterSprite = null
var grunt_b_sprite: BW2CharacterSprite = null
var crate_sprite: Sprite2D = null

var _is_active_encounter: bool = false
var _is_running: bool = false
var _active_player: OverworldPlayer = null
var _dlg_layer: CanvasLayer = null
var _speaker_lbl: Label = null
var _body_lbl: Label = null
var _chevron_lbl: Control = null
var _line_idx: int = 0
var _is_typing: bool = false
var _visible_chars: float = 0.0
var _input_lockout: float = 0.0
var _chevron_bob_t: float = 0.0

const AMBUSH_LINES: Array[Dictionary] = [
	{
		"speaker": "Society Grunt A",
		"accent": Color("#FF8E3C"),
		"text": "Heh, easy score! Master Cog's AMBER-DRIVE SPROCKET is ours—Foreman Angus's gonna love this.",
	},
	{
		"speaker": "Society Grunt B",
		"accent": Color("#FFB84D"),
		"text": "Wait—who's the kid?! You didn't see anything! Let's shut 'em up before they run back to Basalt Haven!",
	},
]


func _resolve_parent_zone_id() -> String:
	var p: Node = get_parent()
	while p != null:
		if p is OverworldZone2D:
			return (p as OverworldZone2D).zone_id.strip_edges().to_lower()
		p = p.get_parent()
	return GameState.current_zone_id.strip_edges().to_lower() if GameState != null else ""


func are_requirements_met() -> bool:
	if GameState == null:
		return false
	var z_id := _resolve_parent_zone_id()
	if z_id != allowed_zone_id.strip_edges().to_lower():
		return false
	if GameState.is_safe_starter_zone(z_id):
		return false
	if not bool(GameState.get_flag(GameState.StoryFlags.MET_WHEELWRIGHT, false)):
		return false
	if bool(GameState.get_flag(GameState.StoryFlags.SYNDICATE_SPROCKET_RECOVERED, false)):
		return false
	if bool(GameState.get_flag(GameState.StoryFlags.OWN_PALEO_BIKE, false)):
		return false
	return true


func is_ambush_visible() -> bool:
	return _is_active_encounter and visible


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("route1_sprocket_ambush"):
		add_to_group("route1_sprocket_ambush")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(36.0, 14.0)
		col.shape = sh
		add_child(col)

	# 2D fallback visuals (hidden automatically when HD2DOverworldStage is active)
	grunt_a_sprite = BW2CharacterSprite.new()
	grunt_a_sprite.name = "GruntASprite"
	grunt_a_sprite.position = Vector2(-14.0, 2.0)
	grunt_a_sprite.target_height_px = 28.0
	add_child(grunt_a_sprite)
	grunt_a_sprite.set_character_role("grunt", "ambush_a")
	grunt_a_sprite.set_facing_dir(Vector2.RIGHT)

	grunt_b_sprite = BW2CharacterSprite.new()
	grunt_b_sprite.name = "GruntBSprite"
	grunt_b_sprite.position = Vector2(14.0, 2.0)
	grunt_b_sprite.target_height_px = 28.0
	add_child(grunt_b_sprite)
	grunt_b_sprite.set_character_role("grunt", "ambush_b")
	grunt_b_sprite.set_facing_dir(Vector2.DOWN)

	crate_sprite = Sprite2D.new()
	crate_sprite.name = "SprocketCrateSprite"
	crate_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/props/syndicate_sprocket_crate.png"):
		crate_sprite.texture = ResourceLoader.load("res://assets/props/syndicate_sprocket_crate.png") as Texture2D
	crate_sprite.scale = Vector2(0.42, 0.42)
	add_child(crate_sprite)

	# Full-trail sightline Area2D spanning the Route 1 southern clearing entrance in front of the grunts
	sight_area = Area2D.new()
	sight_area.name = "AmbushSightlineArea"
	sight_area.collision_layer = 0
	sight_area.collision_mask = 1 | 2 | 4
	sight_area.position = Vector2(28.0, -6.0)
	var scol := CollisionShape2D.new()
	var ssh := RectangleShape2D.new()
	ssh.size = Vector2(240.0, 72.0)
	scol.shape = ssh
	sight_area.add_child(scol)
	add_child(sight_area)
	sight_area.body_entered.connect(_on_sight_body_entered)

	refresh_spawn_state()


func _exit_tree() -> void:
	_close_dialogue_ui(true)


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
	if not _is_active_encounter or _is_running or not is_instance_valid(sight_area) or not sight_area.monitoring:
		return
	for body in sight_area.get_overlapping_bodies():
		if body is OverworldPlayer:
			var pl := body as OverworldPlayer
			if not pl.movement_locked:
				trigger_ambush(pl)
				return


func _on_sight_body_entered(body: Node) -> void:
	if not _is_active_encounter or _is_running:
		return
	if body is OverworldPlayer:
		var pl := body as OverworldPlayer
		if not pl.movement_locked:
			trigger_ambush(pl)


func interact(player: OverworldPlayer = null) -> Dictionary:
	refresh_spawn_state()
	if not _is_active_encounter:
		return { "ok": false, "reason": "requirements_not_met" }
	if _is_running:
		return { "ok": false, "reason": "busy" }
	return trigger_ambush(player)


func trigger_ambush(player: OverworldPlayer = null) -> Dictionary:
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
	ambush_started.emit()

	if DisplayServer.get_name() == "headless":
		var ctx := build_battle_context()
		battle_launched.emit(ctx)
		_is_running = false
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		return { "ok": true, "battle_context": ctx }

	_open_dialogue_ui()
	return { "ok": true, "dialogue_open": true }


func build_battle_context() -> Dictionary:
	PortedDexLoader.ensure_loaded()
	var m1 := GameState.create_creature("velorix", 6, "jolly")
	m1["moves"] = GameState.get_default_moves_for_level("velorix", 6)
	var m2 := GameState.create_creature("zubat", 7, "jolly")
	m2["moves"] = ["bite", "quick_attack", "air_slash"]
	return {
		"mode": "trainer",
		"trainer_id": TRAINER_ID,
		"trainer_name": "Preservation Society Grunts",
		"boss_id": "syndicate_grunt",
		"ai_archetype": "aggressive",
		"party_roster": [m1, m2],
		"prize_money": 420,
		"is_doubles": false,
		"battle_format": "singles_1v1",
		"event_flag_to_set": GameState.StoryFlags.SYNDICATE_SPROCKET_RECOVERED,
		"no_story_side_effects": false,
		"zone_id": "route_1",
		"habitat_id": "cycad_trail",
		"weather": GameState.current_overworld_weather if GameState != null else 0,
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
# Manual-Advance BW2 × Octopath HD-2D Ambush Dialogue Box (Zero Auto-Skip!)
# ==============================================================================

func _open_dialogue_ui() -> void:
	_close_dialogue_ui(false)
	_line_idx = 0
	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "SprocketAmbushDialogueLayer"
	_dlg_layer.layer = 76
	add_child(_dlg_layer)
	MesozoicUIStyle.register_active_dialogue(_dlg_layer)

	var title_f: Font = ZoneBannerRibbon.get_title_font()
	var body_f: Font = ZoneBannerRibbon.get_subtitle_font()

	var panel := PanelContainer.new()
	panel.position = Vector2(10.0, 164.0)
	panel.size = Vector2(364.0, 66.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 9.0, 7.0)
	_dlg_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)

	_speaker_lbl = Label.new()
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_font_override("font", title_f)
	_speaker_lbl.add_theme_font_size_override("font_size", 10)
	hdr.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_override("font", body_f)
	_body_lbl.add_theme_font_size_override("font_size", 10)
	_body_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	vb.add_child(_body_lbl)

	_chevron_lbl = MesozoicUIStyle.attach_pulsing_continue_caret(panel, title_f, "[E]", 8, 11.0, 6.0)
	_chevron_lbl.visible = false

	_display_current_line()


func _display_current_line() -> void:
	if _line_idx < 0 or _line_idx >= AMBUSH_LINES.size() or not is_instance_valid(_body_lbl):
		return
	var entry: Dictionary = AMBUSH_LINES[_line_idx]
	_speaker_lbl.text = str(entry.get("speaker", "SOCIETY GRUNT")).to_upper()
	_speaker_lbl.add_theme_color_override("font_color", entry.get("accent", Color("#FF8E3C")) as Color)
	var txt := str(entry.get("text", ""))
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
	if _input_lockout > 0.0:
		_input_lockout = maxf(0.0, _input_lockout - delta)
	if not _is_running or not is_instance_valid(_dlg_layer):
		return
	if _is_typing and is_instance_valid(_body_lbl):
		var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
		_visible_chars += cps * delta
		if int(_visible_chars) >= _body_lbl.text.length():
			_finish_line_instantly()
		else:
			_body_lbl.visible_characters = int(_visible_chars)
	elif is_instance_valid(_chevron_lbl) and _chevron_lbl.visible:
		_chevron_bob_t += delta
		_chevron_lbl.modulate.a = 0.72 + 0.28 * sin(_chevron_bob_t * 5.2)


func _input(event: InputEvent) -> void:
	if not _is_running or not is_instance_valid(_dlg_layer):
		return
	var is_ack := event.is_action_pressed("ui_accept")
	if not is_ack and InputMap.has_action("interact") and event.is_action_pressed("interact"):
		is_ack = true
	if not is_ack and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_Z]:
			is_ack = true
	if not is_ack and event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			is_ack = true
	if not is_ack:
		return
	get_viewport().set_input_as_handled()
	if _input_lockout > 0.0:
		return
	if _is_typing:
		_finish_line_instantly()
		return
	_line_idx += 1
	if _line_idx < AMBUSH_LINES.size():
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		_display_current_line()
	else:
		_finish_dialogue_and_launch_battle()


func _close_dialogue_ui(unlock_player: bool) -> void:
	_is_typing = false
	if is_instance_valid(_dlg_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_dlg_layer)
			MesozoicUIStyle.mark_dialogue_just_closed()
		_dlg_layer.queue_free()
		_dlg_layer = null
	_speaker_lbl = null
	_body_lbl = null
	_chevron_lbl = null
	if unlock_player:
		_is_running = false
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
			_active_player = null
