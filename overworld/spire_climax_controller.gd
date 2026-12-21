class_name SpireClimaxController
extends Node2D

## Act 3 Storm-Glass Spire Summit Controller (Project K-Pg Climax).
## Coordinates:
##  1. Back-to-back Admin Korr (Wave 1) + Admin Sera (Wave 2) tactical defense gauntlet
##  2. Brief Professor Von Valencius comms full party heal between gauntlet and Director Vespera
##  3. Director Vespera final battle with alternating storm_conduits + tectonic_pulses hazards
##  4. Resolution: sets project_kpg_stopped = true, shuts down spire red/amber overload particles,
##     plays Von Valencius debrief + Rival Vex Epoch Council Citadel teaser, and unlocks Citadel gate.

signal gauntlet_wave_started(wave_index: int, boss_id: String, battle_context: Dictionary)
signal comms_heal_performed
signal vespera_climax_started(battle_context: Dictionary)
signal project_kpg_resolved

@export_file("*.tscn") var battle_scene_path: String = "res://scenes/arena_battle.tscn"
@export var auto_launch_battle: bool = true
@export var citadel_gate_path: NodePath
@export var pixel_font: Font

var overload_particles: CPUParticles2D = null
var citadel_gate: ProgressionGate = null

var _climax_stage: int = 0 # 0=idle, 1=Korr, 2=Sera, 3=Vespera, 4=Resolved
var _comms_layer: CanvasLayer = null
var _comms_speaker: Label = null
var _comms_body: Label = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_overload_particles()
	_resolve_citadel_gate()
	_sync_spire_state()


func _ensure_overload_particles() -> void:
	overload_particles = get_node_or_null("OverloadParticles") as CPUParticles2D
	if overload_particles == null:
		overload_particles = CPUParticles2D.new()
		overload_particles.name = "OverloadParticles"
		add_child(overload_particles)
	overload_particles.amount = 36
	overload_particles.lifetime = 2.0
	overload_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	overload_particles.emission_rect_extents = Vector2(180.0, 24.0)
	overload_particles.direction = Vector2(0.0, -1.0)
	overload_particles.spread = 35.0
	overload_particles.initial_velocity_min = 24.0
	overload_particles.initial_velocity_max = 68.0
	overload_particles.scale_amount_min = 2.0
	overload_particles.scale_amount_max = 3.5
	overload_particles.color = Color(1.0, 0.28, 0.16, 0.90)


func _resolve_citadel_gate() -> void:
	if not citadel_gate_path.is_empty():
		citadel_gate = get_node_or_null(citadel_gate_path) as ProgressionGate
	if citadel_gate == null:
		citadel_gate = get_node_or_null("EpochCouncilCitadelGate") as ProgressionGate
	if citadel_gate == null:
		citadel_gate = ProgressionGate.new()
		citadel_gate.name = "EpochCouncilCitadelGate"
		citadel_gate.gate_id = "epoch_council_citadel"
		citadel_gate.required_flag = GameState.StoryFlags.PROJECT_KPG_STOPPED
		citadel_gate.blocked_message = "Stop Director Vespera's Project K-Pg to unlock the Epoch Council Citadel!"
		var col := CollisionShape2D.new()
		col.shape = RectangleShape2D.new()
		citadel_gate.add_child(col)
		add_child(citadel_gate)
	else:
		citadel_gate.required_flag = GameState.StoryFlags.PROJECT_KPG_STOPPED
		citadel_gate.refresh_gate_state()


func _sync_spire_state() -> void:
	var stopped := bool(GameState.get_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, false))
	if is_instance_valid(overload_particles):
		overload_particles.emitting = not stopped
	if stopped:
		_climax_stage = 4
	elif bool(GameState.get_flag(GameState.StoryFlags.ACT3_GAUNTLET_CLEARED, false)):
		_climax_stage = 2
	else:
		_climax_stage = 0


func is_overload_active() -> bool:
	return is_instance_valid(overload_particles) and overload_particles.emitting


func start_summit_gauntlet(player_node: OverworldPlayer = null) -> void:
	if bool(GameState.get_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, false)):
		return
	if not bool(GameState.get_flag(GameState.StoryFlags.ACT3_KORR_SERA_DOUBLES_CLEARED, false)) and not bool(GameState.get_flag(GameState.StoryFlags.ACT3_GAUNTLET_CLEARED, false)):
		await start_korr_sera_doubles_battle(player_node)
	else:
		await start_vespera_final_battle(player_node)


func start_korr_sera_doubles_battle(player_node: OverworldPlayer = null) -> Dictionary:
	_climax_stage = 1
	PortedDexLoader.ensure_loaded()
	var cap := maxi(58, GameState.get_current_level_cap())
	var korr_lead := GameState.create_creature("aggron", cap, "adamant")
	korr_lead["moves"] = ["substitute", "protect", "iron_head", "earthquake"]
	korr_lead["held_item"] = "leftovers"
	var sera_lead := GameState.create_creature("mismagius", cap, "timid")
	sera_lead["moves"] = ["mean_look", "taunt", "hyper_voice", "shadow_ball"]
	sera_lead["held_item"] = "focus_sash"
	var korr_ace := GameState.create_creature("rhyperior", cap + 2, "impish")
	korr_ace["moves"] = ["rock_slide", "earthquake", "protect", "megahorn"]
	korr_ace["held_item"] = "sitrus_berry"
	var sera_ace := GameState.create_creature("pteravolt", cap + 2, "modest")
	sera_ace["moves"] = ["volt_switch", "discharge", "taunt", "bug_buzz"]
	sera_ace["held_item"] = "life_orb"

	var ctx: Dictionary = {
		"mode": "trainer",
		"trainer_id": "act3_korr_sera_doubles",
		"trainer_name": "Admins Korr & Sera",
		"boss_id": "admin_korr_sera_duo",
		"ai_archetype": "taunt_trap_perish_sound",
		"ally_partner_name": "Rival Vex",
		"ally_partner_id": "vex",
		"is_doubles": true,
		"battle_format": "doubles_2v2",
		"party_roster": [korr_lead, sera_lead, korr_ace, sera_ace],
		"prize_money": 4800,
		"event_flag_to_set": GameState.StoryFlags.ACT3_KORR_SERA_DOUBLES_CLEARED,
		"secondary_event_flag": GameState.StoryFlags.ACT3_GAUNTLET_CLEARED,
		"hazard_preset_id": "storm_conduits",
		"alternating_hazards": PackedStringArray(["tectonic_pulses", "storm_conduits"]),
		"habitat_id": GameState.current_habitat_id,
		"weather": GameState.current_overworld_weather,
	}

	_show_comms_toast(
		"RIVAL VEX",
		"Don't hold back—I've got your flank! Korr holds the line while Sera locks our cooldowns. Break them together!",
		Color(1.0, 0.56, 0.22),
		"vex"
	)
	gauntlet_wave_started.emit(1, "admin_korr_sera_duo", ctx)
	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, player_node, battle_scene_path)
	return ctx


func start_gauntlet_wave_1_korr(player_node: OverworldPlayer = null) -> Dictionary:
	_climax_stage = 1
	var trig := SyndicateEventTrigger.new()
	trig.boss_id = "admin_korr"
	trig.arena_hazard_preset = "tectonic_pulses"
	trig.event_flag_to_set = "act3_gauntlet_wave1_korr_cleared"
	var ctx := trig.build_boss_battle_context()
	trig.free()

	gauntlet_wave_started.emit(1, "admin_korr", ctx)
	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, player_node, battle_scene_path)
	return ctx


func start_gauntlet_wave_2_sera(player_node: OverworldPlayer = null) -> Dictionary:
	_climax_stage = 2
	var trig := SyndicateEventTrigger.new()
	trig.boss_id = "admin_sera"
	trig.arena_hazard_preset = "storm_conduits"
	trig.event_flag_to_set = GameState.StoryFlags.ACT3_GAUNTLET_CLEARED
	var ctx := trig.build_boss_battle_context()
	trig.free()

	gauntlet_wave_started.emit(2, "admin_sera", ctx)
	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, player_node, battle_scene_path)
	return ctx


func run_valencius_intermission_heal() -> void:
	GameState.heal_full_party(false)
	BattleSFX.play_heal_chime(self)
	_show_comms_toast(
		"PROF. VON VALENCIUS",
		"Korr wouldn't yield—Vespera pulled him out of the Caldera collapse years ago. And Sera's containment readings just flatlined. Remote heal sent. Brace yourself.",
		Color(0.20, 0.94, 0.98),
		"valencius"
	)
	comms_heal_performed.emit()


func start_vespera_final_battle(player_node: OverworldPlayer = null) -> Dictionary:
	_climax_stage = 3
	run_valencius_intermission_heal()

	var trig := SyndicateEventTrigger.new()
	trig.boss_id = "director_vespera"
	trig.arena_hazard_preset = "caldera_vents"
	trig.alternating_hazards = PackedStringArray([])
	trig.event_flag_to_set = GameState.StoryFlags.PROJECT_KPG_STOPPED
	var ctx := trig.build_boss_battle_context()
	trig.free()
	ctx["is_tricore_chimera"] = true
	ctx["chimera_3phase_enabled"] = true
	ctx["secondary_event_flag"] = GameState.StoryFlags.ACT3_CHIMERA_DEFEATED

	vespera_climax_started.emit(ctx)
	if auto_launch_battle and not battle_scene_path.is_empty():
		await GameState.launch_battle(ctx, player_node, battle_scene_path)
	return ctx


func resolve_project_kpg_victory(auto_save: bool = true) -> void:
	_climax_stage = 4
	GameState.set_flag(GameState.StoryFlags.ACT3_CHIMERA_DEFEATED, true, false)
	GameState.set_flag(GameState.StoryFlags.ACT3_EXTINCTION_FOSSIL_RESOLVED, true, false)
	GameState.set_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, true, auto_save)
	if is_instance_valid(overload_particles):
		overload_particles.emitting = false
	if is_instance_valid(citadel_gate):
		citadel_gate.refresh_gate_state()

	BattleSFX.play_cue("level_up", self)
	_show_comms_toast(
		"DIRECTOR VESPERA",
		"The Tri-Splicer shattered... and the three Titans chose to separate on their own. Perhaps this fragile era truly does wish to endure. I won't run, Arthur.",
		Color(1.0, 0.76, 0.28),
		"vespera"
	)
	project_kpg_resolved.emit()


func _show_comms_toast(speaker: String, msg: String, accent: Color, portrait_hint: String = "") -> void:
	if not is_inside_tree():
		return
	if is_instance_valid(_comms_layer):
		_comms_layer.queue_free()
	_comms_layer = CanvasLayer.new()
	_comms_layer.layer = 84
	add_child(_comms_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(12.0, 174.0)
	panel.size = Vector2(360.0, 56.0)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.96)
	sb.border_color = accent
	sb.anti_aliasing = false
	sb.set_border_width_all(2)
	sb.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	_comms_layer.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 6)
	panel.add_child(hbox)

	var p_tex := BW2CharacterSprite.load_portrait(portrait_hint if not portrait_hint.is_empty() else speaker)
	if p_tex != null:
		var pframe := PanelContainer.new()
		pframe.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pframe.custom_minimum_size = Vector2(44.0, 44.0)
		var psb := StyleBoxFlat.new()
		psb.bg_color = Color(0.08, 0.11, 0.19, 0.98)
		psb.border_color = accent
		psb.anti_aliasing = false
		psb.set_border_width_all(1)
		psb.set_content_margin_all(2)
		pframe.add_theme_stylebox_override("panel", psb)
		hbox.add_child(pframe)
		var prect := TextureRect.new()
		prect.texture = p_tex
		prect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		prect.custom_minimum_size = Vector2(40.0, 40.0)
		prect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		prect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pframe.add_child(prect)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(vbox)

	_comms_speaker = Label.new()
	_comms_speaker.text = speaker
	_comms_speaker.add_theme_font_size_override("font_size", 8)
	_comms_speaker.add_theme_color_override("font_color", accent)
	if pixel_font != null:
		_comms_speaker.add_theme_font_override("font", pixel_font)
	vbox.add_child(_comms_speaker)

	_comms_body = Label.new()
	_comms_body.text = msg
	_comms_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_comms_body.add_theme_font_size_override("font_size", 7)
	_comms_body.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	if pixel_font != null:
		_comms_body.add_theme_font_override("font", pixel_font)
	vbox.add_child(_comms_body)

	var comms_ref := _comms_layer
	var tw := create_tween()
	tw.tween_interval(3.0)
	tw.tween_property(panel, "modulate:a", 0.0, 0.30)
	tw.tween_callback(func() -> void:
		if is_instance_valid(comms_ref):
			comms_ref.queue_free()
	)
	HD2DDialogueBox.attach_dismiss_on_confirm(comms_ref, tw)
