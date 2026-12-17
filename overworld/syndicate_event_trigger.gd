class_name SyndicateEventTrigger
extends Area2D

## Reusable Gen 5 Paleo-Tech Overworld Story Event & Syndicate Boss Trigger.
## Auto-frees on _ready() if event_flag_to_set is already cleared in GameState.
## Plays a storm-glass comms/dialogue sequence when OverworldPlayer enters, then
## optionally launches BattleArena against Admin Korr, Admin Sera, or Director Vespera
## with their signature tactical AI archetype and arena hazard preset.

signal event_started(event_flag: String)
signal dialogue_completed(event_flag: String)
signal boss_battle_launched(boss_id: String, battle_context: Dictionary)
signal event_completed(event_flag: String)

const BOSS_ARCHETYPES: Dictionary = {
	"admin_korr": {
		"display_name": "Admin Korr",
		"ai_archetype": "substitute_protect_wall",
		"accent": Color(0.96, 0.62, 0.22),
		"default_hazard": "tectonic_pulses",
		"prize_money": 1800,
	},
	"admin_sera": {
		"display_name": "Admin Sera",
		"ai_archetype": "taunt_trap_perish_sound",
		"accent": Color(0.84, 0.40, 1.0),
		"default_hazard": "storm_conduits",
		"prize_money": 2200,
	},
	"director_vespera": {
		"display_name": "Director Vespera",
		"ai_archetype": "haze_baton_overclock",
		"accent": Color(1.0, 0.30, 0.34),
		"default_hazard": "storm_conduits",
		"prize_money": 5000,
	},
}

@export_group("Story Flag & Gating")
@export var event_flag_to_set: String = ""
@export var required_flags: PackedStringArray = PackedStringArray()
@export var required_trials_count: int = 0

@export_group("Comms Dialogue & Boss Battle")
@export var dialogue_lines: Array[Dictionary] = []
@export var launch_boss_battle: bool = false
@export var is_doubles_battle: bool = false
@export_enum("none", "admin_korr", "admin_sera", "director_vespera") var boss_id: String = "none"
@export var boss_roster: Array[Dictionary] = []
@export var arena_hazard_preset: String = ""
@export var alternating_hazards: PackedStringArray = PackedStringArray()
@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var auto_advance_dialogue_sec: float = 0.0 # 0 = player confirms, >0 = timed beat
@export var pixel_font: Font

var _is_running: bool = false
var _comms_layer: CanvasLayer = null
var _comms_panel: PanelContainer = null
var _speaker_lbl: Label = null
var _body_lbl: Label = null
var _line_index: int = 0
var _active_player: OverworldPlayer = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if not event_flag_to_set.is_empty() and bool(GameState.get_flag(event_flag_to_set, false)):
		queue_free()
		return
	monitoring = true
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func are_requirements_met() -> bool:
	if GameState.get_cleared_trials_count() < required_trials_count:
		return false
	for req in required_flags:
		var key := str(req).strip_edges()
		if not key.is_empty() and not bool(GameState.get_flag(key, false)):
			return false
	return true


func _on_body_entered(body: Node) -> void:
	if _is_running:
		return
	if body is OverworldPlayer and are_requirements_met():
		trigger_event(body as OverworldPlayer)


func trigger_event(player_node: OverworldPlayer = null) -> void:
	if _is_running or not are_requirements_met():
		return
	if not event_flag_to_set.is_empty() and bool(GameState.get_flag(event_flag_to_set, false)):
		queue_free()
		return

	_is_running = true
	_active_player = player_node
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)

	BattleSFX.play_cue("glitch", self)
	event_started.emit(event_flag_to_set)

	if not dialogue_lines.is_empty():
		_show_comms_overlay()
		_line_index = 0
		_display_current_line()
		if auto_advance_dialogue_sec > 0.0:
			await _run_timed_dialogue()
			_finish_dialogue_and_proceed()
	else:
		_finish_dialogue_and_proceed()


func advance_dialogue() -> void:
	if not _is_running or not is_instance_valid(_comms_layer):
		return
	BattleSFX.play_cue("confirm", self)
	_line_index += 1
	if _line_index < dialogue_lines.size():
		_display_current_line()
	else:
		_finish_dialogue_and_proceed()


func _unhandled_input(event: InputEvent) -> void:
	if not _is_running or not is_instance_valid(_comms_layer):
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		advance_dialogue()


func _run_timed_dialogue() -> void:
	while _line_index < dialogue_lines.size() - 1:
		await get_tree().create_timer(auto_advance_dialogue_sec).timeout
		_line_index += 1
		_display_current_line()
	await get_tree().create_timer(auto_advance_dialogue_sec).timeout


func _finish_dialogue_and_proceed() -> void:
	_close_comms_overlay()
	dialogue_completed.emit(event_flag_to_set)

	if launch_boss_battle:
		var ctx := build_boss_battle_context()
		boss_battle_launched.emit(boss_id, ctx)
		if auto_launch_battle and not battle_scene_path.is_empty():
			await GameState.launch_battle(ctx, _active_player, battle_scene_path)
		else:
			if is_instance_valid(_active_player):
				_active_player.set_movement_locked(false)
			_is_running = false
		return

	# Non-combat cutscene beat completes immediately
	if not event_flag_to_set.is_empty():
		GameState.set_flag(event_flag_to_set, true, true)
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	_is_running = false
	event_completed.emit(event_flag_to_set)
	queue_free()


func build_boss_roster() -> Array[Dictionary]:
	if not boss_roster.is_empty():
		var built: Array[Dictionary] = []
		for spec in boss_roster:
			var sp_id := str(spec.get("species_id", "pyrodon")).strip_edges().to_lower()
			var lv := clampi(int(spec.get("level", GameState.get_current_level_cap())), 1, GameState.MAX_LEVEL)
			var nat := str(spec.get("nature", "hardy"))
			var mon := GameState.create_creature(sp_id, lv, nat)
			if spec.has("moves") and spec["moves"] is Array and not (spec["moves"] as Array).is_empty():
				mon["moves"] = (spec["moves"] as Array).duplicate()
			else:
				mon["moves"] = GameState.get_default_moves_for_level(sp_id, lv)
			if spec.has("held_item"):
				mon["held_item"] = str(spec["held_item"])
			if spec.has("ability"):
				mon["ability"] = str(spec["ability"])
			built.append(mon)
		return built

	# Signature default tactical boss rosters if boss_roster export left empty
	var cap := maxi(18, GameState.get_current_level_cap())
	match boss_id:
		"admin_korr":
			var wall := GameState.create_creature("verdalo", cap, "impish")
			wall["moves"] = ["substitute", "protect", "earthquake", "synthesis"]
			wall["held_item"] = "leftovers"
			var breaker := GameState.create_creature("pyrodon", cap + 1, "adamant")
			breaker["moves"] = ["substitute", "protect", "flare_blitz", "rock_slide"]
			breaker["held_item"] = "sitrus_berry"
			return [wall, breaker]
		"admin_sera":
			var trapper := GameState.create_creature("tidalyx", cap, "timid")
			trapper["moves"] = ["mean_look", "perish_song", "taunt", "hyper_voice"]
			trapper["held_item"] = "leftovers"
			var sonic := GameState.create_creature("pyrodon", cap + 2, "modest")
			sonic["moves"] = ["taunt", "bug_buzz", "flamethrower", "volt_switch"]
			sonic["held_item"] = "focus_sash"
			return [trapper, sonic]
		"director_vespera":
			var lead := GameState.create_creature("tidalyx", cap, "calm")
			lead["moves"] = ["haze", "calm_mind", "baton_pass", "scald"]
			lead["held_item"] = "leftovers"
			var mid := GameState.create_creature("verdalo", cap + 2, "adamant")
			mid["moves"] = ["swords_dance", "baton_pass", "leaf_blade", "earthquake"]
			mid["held_item"] = "weakness_policy"
			var chimera := GameState.create_vespera_tricore_chimera(cap + 4)
			return [lead, mid, chimera]
		_:
			var grunt_mon := GameState.create_creature("kindlony", maxi(10, cap - 2), "jolly")
			grunt_mon["moves"] = GameState.get_default_moves_for_level("kindlony", maxi(10, cap - 2))
			return [grunt_mon]


func build_boss_battle_context() -> Dictionary:
	var meta: Dictionary = BOSS_ARCHETYPES.get(boss_id, {
		"display_name": "Amber Syndicate",
		"ai_archetype": "balanced",
		"default_hazard": "",
		"prize_money": 800,
	}) as Dictionary
	var hazard := arena_hazard_preset if not arena_hazard_preset.is_empty() else str(meta["default_hazard"])
	return {
		"mode": "trainer",
		"trainer_id": boss_id if not boss_id.is_empty() else ("syndicate_" + event_flag_to_set),
		"trainer_name": str(meta["display_name"]),
		"boss_id": boss_id,
		"ai_archetype": str(meta["ai_archetype"]),
		"party_roster": build_boss_roster(),
		"prize_money": int(meta["prize_money"]),
		"is_doubles": is_doubles_battle,
		"battle_format": "doubles_2v2" if is_doubles_battle else "singles_1v1",
		"event_flag_to_set": event_flag_to_set,
		"hazard_preset_id": hazard,
		"alternating_hazards": alternating_hazards,
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}


func _show_comms_overlay() -> void:
	_close_comms_overlay()
	_comms_layer = CanvasLayer.new()
	_comms_layer.layer = 82
	add_child(_comms_layer)

	_comms_panel = PanelContainer.new()
	_comms_panel.position = Vector2(12.0, 174.0)
	_comms_panel.size = Vector2(360.0, 56.0)
	_comms_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.14, 0.96)
	sb.border_color = Color(1.0, 0.56, 0.20)
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	_comms_panel.add_theme_stylebox_override("panel", sb)
	_comms_layer.add_child(_comms_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	_comms_panel.add_child(vbox)

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_size_override("font_size", 8)
	if pixel_font != null:
		_speaker_lbl.add_theme_font_override("font", pixel_font)
	vbox.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 8)
	_body_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	if pixel_font != null:
		_body_lbl.add_theme_font_override("font", pixel_font)
	vbox.add_child(_body_lbl)


func _display_current_line() -> void:
	if _line_index < 0 or _line_index >= dialogue_lines.size():
		return
	var entry: Dictionary = dialogue_lines[_line_index]
	var accent: Color = entry.get("accent_color", Color(0.18, 0.92, 0.98)) as Color
	var sb := _comms_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = accent
	_speaker_lbl.text = str(entry.get("speaker", "PALEO-COMMS")).to_upper()
	_speaker_lbl.add_theme_color_override("font_color", accent)
	_body_lbl.text = str(entry.get("text", ""))


func _close_comms_overlay() -> void:
	if is_instance_valid(_comms_layer):
		_comms_layer.queue_free()
	_comms_layer = null
	_comms_panel = null
