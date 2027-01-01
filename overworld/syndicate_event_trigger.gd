class_name SyndicateEventTrigger
extends Area2D

## Reusable Gen 5 Paleo-Tech Overworld Story Event & Society Boss Trigger.
## Auto-frees on _ready() if event_flag_to_set is already cleared in GameState.
## Plays a storm-glass comms/dialogue sequence when OverworldPlayer enters, then
## optionally launches BattleArena against Foreman Angus, Dr. Webb, or Dr. March
## with their signature tactical AI archetype and arena hazard preset.

signal event_started(event_flag: String)
signal dialogue_completed(event_flag: String)
signal boss_battle_launched(boss_id: String, battle_context: Dictionary)
signal event_completed(event_flag: String)

const BOSS_ARCHETYPES: Dictionary = {
	"admin_korr": {
		"display_name": "Foreman Angus",
		"ai_archetype": "substitute_protect_wall",
		"accent": Color(0.96, 0.62, 0.22),
		"default_hazard": "tectonic_pulses",
		"prize_money": 1800,
	},
	"admin_sera": {
		"display_name": "Dr. Webb",
		"ai_archetype": "taunt_trap_perish_sound",
		"accent": Color(0.84, 0.40, 1.0),
		"default_hazard": "storm_conduits",
		"prize_money": 2200,
	},
	"director_vespera": {
		"display_name": "Dr. March",
		"ai_archetype": "haze_baton_overclock",
		"accent": Color(1.0, 0.30, 0.34),
		"default_hazard": "storm_conduits",
		"prize_money": 5000,
	},
}

@export_group("Story Flag & Gating")
@export var cutscene_id: String = ""
@export var allowed_zones: PackedStringArray = PackedStringArray()
@export var is_syndicate_villain_event: bool = true
@export var event_flag_to_set: String = ""
@export var extra_flags_to_set: PackedStringArray = PackedStringArray()
@export var required_flags: PackedStringArray = PackedStringArray()
@export var required_flags_or_min_trials: int = 0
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
@export var auto_advance_dialogue_sec: float = 0.0 # Deprecated: story dialogue always waits for manual player input
@export var pixel_font: Font

const INPUT_LOCKOUT_SEC: float = 0.25

var _is_running: bool = false
var _comms_layer: CanvasLayer = null
var _comms_panel: PanelContainer = null
var _portrait_frame: PanelContainer = null
var _portrait_rect: TextureRect = null
var _speaker_lbl: Label = null
var _body_lbl: Label = null
var _chevron_lbl: Label = null
var _line_index: int = 0
var _active_player: OverworldPlayer = null
var _is_typing: bool = false
var _visible_chars: float = 0.0
var _input_lockout: float = 0.0
var _chevron_bob_t: float = 0.0


func get_effective_cutscene_id() -> String:
	if not cutscene_id.strip_edges().is_empty():
		return cutscene_id.strip_edges().to_lower()
	if not event_flag_to_set.strip_edges().is_empty():
		return event_flag_to_set.strip_edges().to_lower()
	return name.to_lower()


func _resolve_parent_zone_id() -> String:
	var p: Node = get_parent()
	while p != null:
		if p is OverworldZone2D:
			return (p as OverworldZone2D).zone_id.strip_edges().to_lower()
		if p is ValenciusLabInterior:
			return "valencius_lab_interior"
		p = p.get_parent()
	return GameState.current_zone_id.strip_edges().to_lower() if GameState != null else ""


func _late_visit_lines() -> Array[Dictionary]:
	# Optional relays still protect their fossils after the Caldera has settled.
	# Keep the original challenge and rewards, but acknowledge the shutdown.
	if not (GameState.is_prime_sovereign or bool(GameState.get_flag("act3_worldhearth_stabilized", false))):
		return dialogue_lines
	match event_flag_to_set:
		"act1_korr_relay_cleared":
			return [
				{"speaker": "Foreman Angus", "text": "Briggs shut down the pumps. This relay keeps drawing power. I pulled the fuse twice."},
				{"speaker": "Foreman Angus", "text": "Hear that knocking under the basalt? Before I let you near the Ignition Fossil, show me you can get past my wall."},
			]
		"act2_hub_lockdown_cleared":
			return [
				{"speaker": "Dr. Webb", "text": "The last train left hours ago. The Conduit Fossil still hums the departure chime."},
				{"speaker": "Dr. Webb", "text": "I've kept this section locked since the shutdown. If your team can stand up to my Perish Song, I'll let you through."},
			]
		"act3_spire_breached":
			return [{"speaker": "Rival Rory", "text": "I watched the grid go dark myself. So why is the Spire still lit? Last one to the top gets to explain it to Briggs."}]
		"project_kpg_stopped":
			return [
				{"speaker": "Dr. March", "text": "You saved the Caldera. They gave you a medal. Did anyone count the heartbeats in the Spire?"},
				{"speaker": "Dr. March", "text": "Three. Ignition, Conduit and Extinction. My first splice still lives. Come meet Specimen Zero."},
			]
	return dialogue_lines


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var eff_id := get_effective_cutscene_id()
	if (not event_flag_to_set.is_empty() and bool(GameState.get_flag(event_flag_to_set, false))) or GameState.has_cutscene_played(eff_id):
		queue_free()
		return
	monitoring = true
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)


func are_requirements_met() -> bool:
	var eff_id := get_effective_cutscene_id()
	if GameState.has_cutscene_played(eff_id):
		return false
	if not event_flag_to_set.is_empty() and bool(GameState.get_flag(event_flag_to_set, false)):
		return false

	var z_id := _resolve_parent_zone_id()
	if is_syndicate_villain_event:
		# Strict zone + StoryFlag gate: Preservation Society cutscenes NEVER fire in starter town/lab
		# and require HAS_STARTER, DEFEATED_VEX_R1, and REACHED_SYNDICATE_ZONE!
		if GameState.is_safe_starter_zone(z_id):
			return false
		if not allowed_zones.is_empty() and not allowed_zones.has(z_id):
			return false
		if not GameState.can_trigger_syndicate_cutscene(z_id, eff_id):
			return false
	elif not allowed_zones.is_empty() and not allowed_zones.has(z_id):
		return false

	if GameState.get_cleared_trials_count() < required_trials_count:
		return false
	var flags_satisfied := true
	for req in required_flags:
		var key := str(req).strip_edges()
		if not key.is_empty() and not bool(GameState.get_flag(key, false)):
			flags_satisfied = false
			break
	if not flags_satisfied:
		if not (required_flags_or_min_trials > 0 and GameState.get_cleared_trials_count() >= required_flags_or_min_trials):
			return false
	return true


func _physics_process(_delta: float) -> void:
	if _is_running or not monitoring:
		return
	for body in get_overlapping_bodies():
		if body is OverworldPlayer and not (body as OverworldPlayer).movement_locked and are_requirements_met():
			trigger_event(body as OverworldPlayer)
			return


func _on_body_entered(body: Node) -> void:
	if _is_running:
		return
	if body is OverworldPlayer and not (body as OverworldPlayer).movement_locked and are_requirements_met():
		trigger_event(body as OverworldPlayer)


func trigger_event(player_node: OverworldPlayer = null) -> void:
	if _is_running or not are_requirements_met():
		return
	var eff_id := get_effective_cutscene_id()
	if (not event_flag_to_set.is_empty() and bool(GameState.get_flag(event_flag_to_set, false))) or GameState.has_cutscene_played(eff_id):
		queue_free()
		return

	_is_running = true
	_active_player = player_node
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(true)
		_active_player.velocity = Vector2.ZERO

	GameState.record_story_event(eff_id)
	if launch_boss_battle and AudioManager != null:
		AudioManager.trigger_trainer_sight()
	else:
		BattleSFX.play_cue("glitch", self)
	dialogue_lines = _late_visit_lines()
	event_started.emit(event_flag_to_set)

	if not dialogue_lines.is_empty():
		_show_comms_overlay()
		_line_index = 0
		_display_current_line()
		# Never auto-advance story dialogue on a timer — wait indefinitely for manual player confirm!
	else:
		_finish_dialogue_and_proceed()


func advance_dialogue() -> void:
	## Programmatic direct line advance (used by automated QA sequences).
	if not _is_running or not is_instance_valid(_comms_layer):
		return
	BattleSFX.play_cue("confirm", self)
	_line_index += 1
	if _line_index < dialogue_lines.size():
		_display_current_line()
	else:
		_finish_dialogue_and_proceed()


func handle_confirm_input() -> String:
	## Player confirm input: honors 0.25s input-bleed lockout, completes typing on first press,
	## and advances to the next line on the second press.
	if not _is_running or not is_instance_valid(_comms_layer):
		return "inactive"
	if _input_lockout > 0.0:
		return "ignored_lockout"
	if _is_typing:
		_finish_current_line_instantly()
		return "completed_line"
	advance_dialogue()
	return "advanced" if _is_running else "closed"


func _process(delta: float) -> void:
	if not _is_running or not is_instance_valid(_comms_layer):
		return
	if _input_lockout > 0.0:
		_input_lockout = maxf(0.0, _input_lockout - delta)
	if _is_typing and is_instance_valid(_body_lbl):
		var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
		_visible_chars += cps * delta
		if int(_visible_chars) >= _body_lbl.text.length():
			_finish_current_line_instantly()
		else:
			_body_lbl.visible_characters = int(_visible_chars)
	elif is_instance_valid(_chevron_lbl) and _chevron_lbl.visible:
		_chevron_bob_t += delta
		_chevron_lbl.modulate.a = 0.72 + 0.28 * sin(_chevron_bob_t * 5.2)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_running or not is_instance_valid(_comms_layer):
		return
	var is_ack: bool = event.is_action_pressed("ui_accept")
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
	if is_ack:
		get_viewport().set_input_as_handled()
		handle_confirm_input()


func _finish_current_line_instantly() -> void:
	_is_typing = false
	_input_lockout = INPUT_LOCKOUT_SEC
	if is_instance_valid(_body_lbl):
		_body_lbl.visible_characters = -1
	if is_instance_valid(_chevron_lbl):
		_chevron_lbl.visible = true


func _finish_dialogue_and_proceed() -> void:
	_close_comms_overlay()
	dialogue_completed.emit(event_flag_to_set)
	var eff_id := get_effective_cutscene_id()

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

	# Non-combat cutscene beat completes immediately & permanently marks once-only guard
	GameState.mark_cutscene_played(eff_id, false)
	if not event_flag_to_set.is_empty():
		GameState.set_flag(event_flag_to_set, true, true)
	for extra_f in extra_flags_to_set:
		var fk := str(extra_f).strip_edges()
		if not fk.is_empty():
			GameState.set_flag(fk, true, false)
	if is_instance_valid(_active_player):
		_active_player.set_movement_locked(false)
	_is_running = false
	event_completed.emit(event_flag_to_set)
	queue_free()


func build_boss_roster() -> Array[Dictionary]:
	if not boss_roster.is_empty():
		var built: Array[Dictionary] = []
		for spec in boss_roster:
			var sp_id := str(spec.get("species_id", "velorix")).strip_edges().to_lower()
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

	# Signature default tactical villain rosters (ZERO player starters!)
	PortedDexLoader.ensure_loaded()
	var cap := maxi(18, GameState.get_current_level_cap())
	# Route encounters sit between two Wardens. Tie each team to its story
	# chapter so later emblems and the postgame never raise a missed boss.
	if required_trials_count > 0 and required_trials_count < GameState.LEVEL_CAP_BY_TRIALS.size():
		var entry: int = GameState.LEVEL_CAP_BY_TRIALS[required_trials_count - 1]
		var exit: int = GameState.LEVEL_CAP_BY_TRIALS[required_trials_count]
		var ace_offset := 4 if boss_id == "director_vespera" else (2 if boss_id == "admin_sera" else 1)
		var midpoint := roundi((entry + exit) * 0.5)
		cap = clampi(midpoint + DifficultyManager.get_warden_level_offset(), entry, exit - ace_offset)
	match boss_id:
		"admin_korr":
			var wall := GameState.create_creature("bastiodon", cap, "impish")
			wall["moves"] = ["substitute", "protect", "earthquake", "stone_edge"]
			wall["held_item"] = "leftovers"
			var breaker := GameState.create_creature("aggron", cap + 1, "adamant")
			breaker["moves"] = ["substitute", "protect", "iron_head", "rock_slide"]
			breaker["held_item"] = "sitrus_berry"
			return [wall, breaker]
		"admin_sera":
			var trapper := GameState.create_creature("mismagius", cap, "timid")
			trapper["moves"] = ["mean_look", "perish_song", "taunt", "hyper_voice"]
			trapper["held_item"] = "leftovers"
			var sonic := GameState.create_creature("pteravolt", cap + 2, "modest")
			sonic["moves"] = ["taunt", "bug_buzz", "discharge", "volt_switch"]
			sonic["held_item"] = "focus_sash"
			return [trapper, sonic]
		"director_vespera":
			var lead := GameState.create_creature("umbreon", cap, "calm")
			lead["moves"] = ["haze", "calm_mind", "baton_pass", "dark_pulse"]
			lead["held_item"] = "leftovers"
			var mid := GameState.create_creature("scizor", cap + 2, "adamant")
			mid["moves"] = ["swords_dance", "baton_pass", "x_scissor", "bullet_punch"]
			mid["held_item"] = "weakness_policy"
			var chimera := GameState.create_vespera_tricore_chimera(cap + 4)
			return [lead, mid, chimera]
		_:
			var cur_act: int = clampi(GameState.main_story_act, 1, 3) if GameState != null else 1
			if SyndicateStoryDirector != null and SyndicateStoryDirector.has_method("build_grunt_party"):
				return SyndicateStoryDirector.build_grunt_party(cur_act, maxi(10, cap - 2), 2, "syndicate_event_" + event_flag_to_set)
			var grunt_mon := GameState.create_creature("velorix", maxi(10, cap - 2), "jolly")
			grunt_mon["moves"] = GameState.get_default_moves_for_level("velorix", maxi(10, cap - 2))
			return [grunt_mon]


func build_boss_battle_context() -> Dictionary:
	var meta: Dictionary = BOSS_ARCHETYPES.get(boss_id, {
		"display_name": "Preservation Society",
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
		"opening_line": {"admin_korr": "Hear that hum? The relay is already drawing power.", "admin_sera": "Three more readings. That's all I need."}.get(boss_id, ""),
		"in_battle_defeat_line": {"admin_korr": "Cut the red wire. Quickly. That fossil's got a pulse.", "admin_sera": "It's been calling for help. I thought it was interference."}.get(boss_id, ""),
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
	MesozoicUIStyle.register_active_dialogue(_comms_layer)

	var title_f: Font = pixel_font if pixel_font != null else MesozoicUIStyle.get_title_font()
	var body_f: Font = pixel_font if pixel_font != null else ZoneBannerRibbon.get_dialogue_body_font()

	_comms_panel = PanelContainer.new()
	_comms_panel.position = Vector2(10.0, 168.0)
	_comms_panel.size = Vector2(364.0, 62.0)
	_comms_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	MesozoicUIStyle.apply_carved_basalt_dialogue_frame(_comms_panel, 9.0, 6.0, MesozoicUIStyle.COL_AMBER_GOLD)
	_comms_layer.add_child(_comms_panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 7)
	_comms_panel.add_child(hbox)

	_portrait_frame = PanelContainer.new()
	_portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_frame.custom_minimum_size = Vector2(44.0, 44.0)
	_portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MesozoicUIStyle.apply_carved_basalt_portrait_frame(_portrait_frame, 2.0, MesozoicUIStyle.COL_AMBER_GOLD)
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

	_speaker_lbl = Label.new()
	_speaker_lbl.add_theme_font_override("font", title_f)
	_speaker_lbl.add_theme_font_size_override("font_size", 7)
	_speaker_lbl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	_speaker_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_speaker_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_speaker_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_lbl.add_theme_font_override("font", body_f)
	_body_lbl.add_theme_font_size_override("font_size", 7)
	_body_lbl.add_theme_color_override("font_color", Color("#F6F0E2"))
	_body_lbl.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	_body_lbl.add_theme_constant_override("shadow_offset_x", 1)
	_body_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vbox.add_child(_body_lbl)

	_chevron_lbl = Label.new()
	_chevron_lbl.text = "[E] ▾"
	_chevron_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chevron_lbl.add_theme_font_override("font", title_f)
	_chevron_lbl.add_theme_font_size_override("font_size", 6)
	_chevron_lbl.add_theme_color_override("font_color", Color("#FFE47C"))
	_chevron_lbl.visible = false
	vbox.add_child(_chevron_lbl)


func _display_current_line() -> void:
	if _line_index < 0 or _line_index >= dialogue_lines.size():
		return
	var entry: Dictionary = dialogue_lines[_line_index]
	var accent: Color = entry.get("accent_color", Color(0.18, 0.92, 0.98)) as Color
	var sb := _comms_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = accent
	var raw_speaker_txt := str(entry.get("speaker", "PALEO-COMMS"))
	var speaker_txt := GameState.format_story_text(raw_speaker_txt) if GameState != null else raw_speaker_txt
	_speaker_lbl.text = speaker_txt.to_upper()
	_speaker_lbl.add_theme_color_override("font_color", accent)
	var raw_line_txt := str(entry.get("text", ""))
	var line_txt := GameState.format_story_text(raw_line_txt) if GameState != null else raw_line_txt
	_body_lbl.text = line_txt
	_input_lockout = INPUT_LOCKOUT_SEC
	var instant_mode: bool = TrainerSettings != null and TrainerSettings.is_instant_text_active()
	var cps: float = TrainerSettings.get_typewriter_cps() if TrainerSettings != null else 38.0
	if instant_mode or cps <= 0.0 or cps >= 500.0 or line_txt.is_empty():
		_is_typing = false
		_visible_chars = float(line_txt.length())
		_body_lbl.visible_characters = -1
		if is_instance_valid(_chevron_lbl):
			_chevron_lbl.visible = true
	else:
		_is_typing = true
		_visible_chars = 0.0
		_body_lbl.visible_characters = 0
		if is_instance_valid(_chevron_lbl):
			_chevron_lbl.visible = false
	if is_instance_valid(_portrait_frame) and is_instance_valid(_portrait_rect):
		var portrait_hint := str(entry.get("portrait_id", raw_speaker_txt))
		var p_tex := BW2CharacterSprite.load_portrait(portrait_hint)
		_portrait_rect.texture = p_tex
		_portrait_frame.visible = p_tex != null
		var psb := _portrait_frame.get_theme_stylebox("panel") as StyleBoxFlat
		if psb != null:
			psb.border_color = accent


func _close_comms_overlay() -> void:
	if is_instance_valid(_comms_layer):
		MesozoicUIStyle.unregister_active_dialogue(_comms_layer)
		_comms_layer.queue_free()
	_comms_layer = null
	_comms_panel = null
