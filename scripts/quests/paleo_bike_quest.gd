class_name PaleoBikeQuest
extends StaticBody2D

## Galvona City — Preservation Society Bike Heist Showdown & Quest Coordinator (PaleoBikeQuest.gd).
## Orchestrates the 4-step Relocated Basalt Wheelworks quest in Town #2 (sparkcrag_city.tscn):
##  1. 1,000,000G Pitch: Master Cog shows Buy: 1,000,000G / Too Rich For Me! with top-right YOUR GOLD pill (999,999G cap).
##  2. AmberSyndicateHeist: Two Society Grunts dash in (!), snatch the Amber-Drive Paleo-Bike off the stand,
##     boast about hauling stolen fossils faster than the Wardens, and sprint east (BIKE_HEIST_ACTIVE = true).
##  3. Society Showdown (this node at Galvona's east plaza): Cornering the Grunts launches a 1v1 or 2v2
##     Preservation Society Battle with the diagonal-slash VS Portrait Banner & Society BGM. On victory they drop
##     the stolen Paleo-Bike, deliver their classic retreat line, and dash off-screen (BIKE_RECOVERED = true).
##  4. Reward: Returning to Master Cog restores the shop, sets BIKE_HEIST_CLEARED = true & OWN_PALEO_BIKE = true,
##     plays the Key Item Fanfare, and gifts the Paleo-Bike ([B] quick-mount, Bike BGM, mud slopes & jump ramps!).

signal showdown_started
signal battle_launched(battle_context: Dictionary)
signal showdown_cleared

const TRAINER_ID: String = "fernhollow_syndicate_bike_heist"
const INPUT_LOCKOUT_SEC: float = 0.25

const SHOWDOWN_LINES: Array[Dictionary] = [
	{
		"speaker": "Preservation Society Grunt A",
		"accent": Color("#FF8E3C"),
		"text": "Whoa—how'd this kid catch up to us on foot?! Grab the PALEO-BIKE handlebars, we're moving the fossils NOW!",
	},
	{
		"speaker": "Preservation Society Grunt B",
		"accent": Color("#FFB84D"),
		"text": "Forget running! One quick thrashing and this ₽1,000,000 ride is Preservation Society property for good!",
	},
]

const RETREAT_LINE: String = "Tch—fine, keep the scrap heap! You haven't seen the last of the Preservation Society!"

@export var allowed_zone_id: String = "fernhollow"
@export var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true

var sight_area: Area2D = null
var grunt_a_sprite: BW2CharacterSprite = null
var grunt_b_sprite: BW2CharacterSprite = null
var stolen_bike_sprite: Sprite2D = null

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


static func is_display_bike_stolen() -> bool:
	if GameState == null:
		return false
	return (
		bool(GameState.get_flag(GameState.StoryFlags.BIKE_HEIST_ACTIVE, false))
		and not bool(GameState.get_flag(GameState.StoryFlags.BIKE_HEIST_CLEARED, false))
		and not bool(GameState.get_flag(GameState.StoryFlags.OWN_PALEO_BIKE, false))
	)


static func is_bike_recovered_ready_for_turn_in() -> bool:
	if GameState == null:
		return false
	if bool(GameState.get_flag(GameState.StoryFlags.OWN_PALEO_BIKE, false)):
		return false
	return (
		bool(GameState.get_flag(GameState.StoryFlags.BIKE_RECOVERED, false))
		or bool(GameState.get_flag(GameState.StoryFlags.SYNDICATE_SPROCKET_RECOVERED, false))
	)


static func format_wallet_pill_text() -> String:
	var g := GameState.gold if GameState != null else 0
	return "YOUR FUNDS: %s" % GameState.format_pokedollars(g)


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
	# Strictly place the Paleo-Bike Society Heist in Fernhollow (Trial #2 hub) — NEVER in Ochre Town (Trial #1) or starter zones!
	if z_id == "ochrebasin" or GameState.is_safe_starter_zone(z_id):
		return false
	if z_id != allowed_zone_id.strip_edges().to_lower():
		return false
	if not bool(GameState.get_flag(GameState.StoryFlags.BIKE_HEIST_ACTIVE, false)):
		return false
	if bool(GameState.get_flag(GameState.StoryFlags.BIKE_RECOVERED, false)):
		return false
	if bool(GameState.get_flag(GameState.StoryFlags.BIKE_HEIST_CLEARED, false)):
		return false
	if bool(GameState.get_flag(GameState.StoryFlags.OWN_PALEO_BIKE, false)):
		return false
	return true


func is_showdown_visible() -> bool:
	return _is_active_encounter and visible


func is_dialogue_open() -> bool:
	return _is_running and is_instance_valid(_dlg_layer)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not is_in_group("interactables"):
		add_to_group("interactables")
	if not is_in_group("syndicate_bike_heist"):
		add_to_group("syndicate_bike_heist")

	if get_node_or_null("CollisionShape2D") == null:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = Vector2(36.0, 16.0)
		col.shape = sh
		add_child(col)

	# 2D fallback visuals (automatically mirrored by HD2DOverworldStage in 3D!)
	grunt_a_sprite = BW2CharacterSprite.new()
	grunt_a_sprite.name = "HeistGruntASprite"
	grunt_a_sprite.position = Vector2(-24.0, -2.0)
	grunt_a_sprite.target_height_px = 28.0
	add_child(grunt_a_sprite)
	grunt_a_sprite.set_character_role("grunt")
	grunt_a_sprite.set_facing_dir(Vector2.LEFT)

	grunt_b_sprite = BW2CharacterSprite.new()
	grunt_b_sprite.name = "HeistGruntBSprite"
	grunt_b_sprite.position = Vector2(24.0, -2.0)
	grunt_b_sprite.target_height_px = 28.0
	add_child(grunt_b_sprite)
	grunt_b_sprite.set_character_role("grunt")
	grunt_b_sprite.set_facing_dir(Vector2.LEFT)

	stolen_bike_sprite = Sprite2D.new()
	stolen_bike_sprite.name = "StolenPaleoBikeSprite"
	stolen_bike_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/props/paleo_bike_display.png"):
		stolen_bike_sprite.texture = ResourceLoader.load("res://assets/props/paleo_bike_display.png") as Texture2D
	stolen_bike_sprite.scale = Vector2(0.38, 0.38)
	stolen_bike_sprite.position = Vector2(0.0, 4.0)
	add_child(stolen_bike_sprite)

	sight_area = Area2D.new()
	sight_area.name = "HeistShowdownSightArea"
	sight_area.collision_layer = 0
	sight_area.collision_mask = 1 | 2 | 4
	sight_area.position = Vector2(-24.0, 0.0)
	var scol := CollisionShape2D.new()
	var ssh := RectangleShape2D.new()
	ssh.size = Vector2(64.0, 44.0)
	scol.shape = ssh
	sight_area.add_child(scol)
	add_child(sight_area)
	sight_area.body_entered.connect(_on_sight_body_entered)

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


func _on_sight_body_entered(body: Node) -> void:
	if not _is_active_encounter or _is_running:
		return
	if body is OverworldPlayer:
		var pl := body as OverworldPlayer
		if not pl.movement_locked:
			trigger_showdown(pl)


func interact(player: OverworldPlayer = null) -> Dictionary:
	refresh_spawn_state()
	if not _is_active_encounter:
		return { "ok": false, "reason": "requirements_not_met" }
	if _is_running:
		return { "ok": false, "reason": "busy" }
	return trigger_showdown(player)


func trigger_showdown(player: OverworldPlayer = null) -> Dictionary:
	refresh_spawn_state()
	if not _is_active_encounter or _is_running:
		return { "ok": false, "reason": "inactive" }
	_is_running = true
	_active_player = player
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
	if AudioManager != null:
		AudioManager.trigger_trainer_sight()
	showdown_started.emit()

	if DisplayServer.get_name() == "headless":
		var ctx := build_battle_context()
		battle_launched.emit(ctx)
		_is_running = false
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
		return { "ok": true, "battle_context": ctx }

	_open_dialogue_ui()
	return { "ok": true, "dialogue_open": true }


func _count_healthy_player_party() -> int:
	if GameState == null:
		return 1
	var cnt := 0
	for m in GameState.party:
		if m is Dictionary and not bool(m.get("is_egg", false)) and int(m.get("hp", 0)) > 0:
			cnt += 1
	return cnt


func build_battle_context() -> Dictionary:
	## Builds a 2v2 Doubles Preservation Society showdown if player has >=2 healthy fighters, else 1v1 Singles!
	## Uses diagonal-slash VS Portrait Banner ("PRESERVATION SOCIETY") and Society BGM.
	PortedDexLoader.ensure_loaded()
	var use_doubles: bool = _count_healthy_player_party() >= 2
	var m1 := GameState.create_creature("houndour", 10, "jolly")
	m1["moves"] = ["bite", "fire_fang", "taunt"]
	var m2 := GameState.create_creature("koffing", 11, "impish")
	m2["moves"] = ["sludge_bomb", "toxic", "tackle"]
	return {
		"mode": "trainer",
		"trainer_id": TRAINER_ID,
		"trainer_name": "Preservation Society Grunts",
		"boss_id": "syndicate_grunt",
		"is_syndicate_encounter": true,
		"ai_archetype": "aggressive",
		"party_roster": [m1, m2],
		"prize_money": 640,
		"is_doubles": use_doubles,
		"battle_format": "doubles_2v2" if use_doubles else "singles_1v1",
		"event_flag_to_set": GameState.StoryFlags.BIKE_RECOVERED,
		"secondary_event_flag": GameState.StoryFlags.SYNDICATE_SPROCKET_RECOVERED,
		"no_story_side_effects": false,
		"zone_id": "fernhollow",
		"habitat_id": "fernhollow_camp",
		"weather": GameState.current_overworld_weather if GameState != null else 0,
	}


func _open_dialogue_ui() -> void:
	_close_dialogue_ui(false)
	_line_idx = 0
	_set_overworld_hints_visible(false)

	_dlg_layer = CanvasLayer.new()
	_dlg_layer.name = "SyndicateBikeShowdownDialogueLayer"
	_dlg_layer.layer = 76
	add_child(_dlg_layer)
	MesozoicUIStyle.register_active_dialogue(_dlg_layer)

	var title_f: Font = ZoneBannerRibbon.get_title_font()
	var body_f: Font = ZoneBannerRibbon.get_dialogue_body_font()

	var panel := PanelContainer.new()
	panel.position = Vector2(10.0, 164.0)
	panel.size = Vector2(364.0, 66.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(panel, 9.0, 7.0)
	_dlg_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var top_row := HBoxContainer.new()
	vb.add_child(top_row)

	_speaker_lbl = Label.new()
	_speaker_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speaker_lbl.add_theme_font_override("font", title_f)
	_speaker_lbl.add_theme_font_size_override("font_size", 10)
	_speaker_lbl.add_theme_color_override("font_color", Color("#FF8E3C"))
	top_row.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_override("font", body_f)
	_body_lbl.add_theme_font_size_override("font_size", 10)
	_body_lbl.add_theme_color_override("font_color", Color("#F2EAD3"))
	vb.add_child(_body_lbl)

	_chevron_lbl = MesozoicUIStyle.attach_pulsing_continue_caret(panel, title_f, "[E]", 8, 4.0, 2.0)
	_chevron_lbl.visible = false

	_display_current_line()


func _display_current_line() -> void:
	if _line_idx < 0 or _line_idx >= SHOWDOWN_LINES.size() or not is_instance_valid(_body_lbl):
		return
	var entry: Dictionary = SHOWDOWN_LINES[_line_idx]
	if is_instance_valid(_speaker_lbl):
		_speaker_lbl.text = "%s  •  PRESERVATION SOCIETY" % str(entry.get("speaker", "Society Grunt")).to_upper()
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
	if not _is_running or not is_instance_valid(_dlg_layer):
		return
	_input_lockout = maxf(0.0, _input_lockout - delta)
	if _is_typing and is_instance_valid(_body_lbl):
		var cps := TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
		_visible_chars += delta * maxf(18.0, cps)
		var total := _body_lbl.text.length()
		if int(_visible_chars) >= total:
			_finish_line_instantly()
		else:
			_body_lbl.visible_characters = int(_visible_chars)
	# PulsingDialogueCaret drives its own smooth vertical bob & pulse animation!


func _input(event: InputEvent) -> void:
	if not _is_running or not is_instance_valid(_dlg_layer):
		return
	var is_adv := (
		event.is_action_pressed("interact")
		or event.is_action_pressed("ui_accept")
		or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z])
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	)
	if not is_adv:
		return
	get_viewport().set_input_as_handled()
	if _input_lockout > 0.0:
		return
	if _is_typing:
		_finish_line_instantly()
		return
	_line_idx += 1
	if _line_idx < SHOWDOWN_LINES.size():
		if AudioManager != null:
			AudioManager.play_ui_sfx("dialogue")
		_display_current_line()
	else:
		_finish_dialogue_and_launch_battle()


func _finish_dialogue_and_launch_battle() -> void:
	_close_dialogue_ui(false)
	var ctx := build_battle_context()
	if GameState != null:
		GameState.pending_battle_context = ctx.duplicate(true)
		if is_instance_valid(_active_player):
			GameState.snapshot_overworld_return_state("res://scenes/overworld/fernhollow.tscn", _active_player.global_position, Vector2.DOWN)
	battle_launched.emit(ctx)
	if auto_launch_battle and is_inside_tree() and get_tree() != null:
		var overlay := BattleTransitionOverlay.new()
		overlay.configure_from_context(ctx)
		get_tree().root.add_child(overlay)
		await overlay.play_intro_wipe(0.65)
		if is_instance_valid(overlay):
			overlay.queue_free()
		get_tree().change_scene_to_file(battle_scene_path)
	else:
		_is_running = false
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)


func _close_dialogue_ui(unlock_player: bool) -> void:
	if is_instance_valid(_dlg_layer):
		_dlg_layer.queue_free()
		_dlg_layer = null
	_set_overworld_hints_visible(true)
	if unlock_player:
		_is_running = false
		if is_instance_valid(_active_player):
			_active_player.set_movement_locked(false)
			_active_player = null


func _set_overworld_hints_visible(vis: bool) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for n in get_tree().get_nodes_in_group("overworld_hint_bar"):
		if n is CanvasItem:
			(n as CanvasItem).visible = vis
