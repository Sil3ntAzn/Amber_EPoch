class_name SparkcragCaverns
extends LandmarkStageBase

## Act 1 — Galvona Storm-Glass Caverns (res://scenes/landmarks/SparkcragCaverns.tscn).
## Glowing crystal dungeon with 3 MagnetBoulder chasm-bridging puzzles along glowing magnetic
## rails leading to Preservation Society's illegal excavation rig + Foreman Angus boss battle, plus the
## Basalt–Galvona DormantAmberLift shortcut!
## Target Capture: _visual_check/80a_sparkcrag_magnet_puzzle.png

signal bridge_completed
signal excavation_rig_battle_started(battle_context: Dictionary)
signal crystal_onix_encounter_started(battle_context: Dictionary)

var magnet_boulders: Array[MagnetBoulder] = []
var amber_lift: DormantAmberLift = null
var is_chasm_bridged: bool = false
@export var auto_trigger_roamer_cutscene: bool = true

var _drill_rig_bit: MeshInstance3D = null
var _admin_korr_sprite: Sprite3D = null
var _grunt_sprite: Sprite3D = null
var _crystal_onix_sprite: Sprite3D = null
var _crystal_onix_light: OmniLight3D = null


func _ready() -> void:
	landmark_id = "sparkcrag_caverns"
	landmark_title = "GALVONA STORM-GLASS CAVERNS"
	landmark_subtitle = "MAGNETIC CRYSTAL CHASM"
	super._ready()
	if QuestManager != null:
		if GameState != null and bool(GameState.get_flag("sparkcrag_caverns_korr_defeated", false)) and not QuestManager.is_quest_completed("msq_act1_sparkcrag_caverns"):
			QuestManager.set_poi_flag("sparkcrag_rig_shutdown", true)
			QuestManager.complete_quest("msq_act1_sparkcrag_caverns", false)
		elif not QuestManager.is_quest_completed("msq_act1_sparkcrag_caverns") and not QuestManager.is_quest_active("msq_act1_sparkcrag_caverns"):
			QuestManager.start_quest("msq_act1_sparkcrag_caverns", false)
	_refresh_caverns_hint_bar()
	if auto_trigger_roamer_cutscene:
		call_deferred("_try_auto_roamer_cutscene")


func _refresh_caverns_hint_bar() -> void:
	if GameState != null and bool(GameState.get_flag("sparkcrag_caverns_korr_defeated", false)):
		for raider in [_admin_korr_sprite, _grunt_sprite]:
			if is_instance_valid(raider):
				raider.visible = false
	var bridged := get_bridged_boulder_count()
	if bridged < magnet_boulders.size():
		add_action_hint_bar("[E] PUSH MAGNET BOULDER (%d/3)  ·  [X] CRYSTAL ONIX  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT" % bridged)
	elif not get_undefeated_raid_grunt_ids().is_empty():
		add_action_hint_bar("[E] BATTLE RIG GUARD  ·  [X] CRYSTAL ONIX  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT")
	elif GameState != null and bool(GameState.get_flag("sparkcrag_caverns_korr_defeated", false)):
		add_action_hint_bar("[E] INSPECT RIG  ·  [X] CRYSTAL ONIX  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT")
	else:
		add_action_hint_bar("[E] CONFRONT FOREMAN ANGUS  ·  [X] CRYSTAL ONIX  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT")


func _try_auto_roamer_cutscene() -> void:
	if RoamingCutsceneDirector != null and bool(RoamingCutsceneDirector.can_trigger_cutscene("event_fulguiraptor_squall").get("ok", false)):
		await trigger_roamer_cutscene()


func trigger_roamer_cutscene(options: Dictionary = {}) -> Dictionary:
	if RoamingCutsceneDirector == null:
		return { "ok": false, "reason": "no_director" }
	return await RoamingCutsceneDirector.play_cutscene("event_fulguiraptor_squall", self, options)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 7.2, 11.4), "rot": Vector3(-29.0, 0.0, 0.0), "fov": 36.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#091120"),
		"ambient": Color("#2E5074"),
		"ambient_energy": 0.92,
		"sun_color": Color("#B8E6FF"),
		"sun_energy": 1.15,
		"sun_rot": Vector3(-44.0, -24.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#0E1D34"),
		"fog_density": 0.012,
		"glow_intensity": 0.68,
	}


func _build_landmark_geometry() -> void:
	var stone_mat := make_pixel_preset_mat("slate_cracked_tiles", Color("#A4B8D8"), Vector3(1.0, 1.0, 1.0), false, Color(0, 0, 0, 0), 0.0, true)
	var cliff_mat := make_pixel_preset_mat("boulder_magnetic_basalt", Color("#7686A8"), Vector3(0.85, 0.85, 0.85), false, Color(0, 0, 0, 0), 0.0, true)
	var crystal_cyan := make_pixel_preset_mat("crystal_faceted_cyan", Color("#A6F6FF"), Vector3(1.5, 2.0, 1.0), false, Color("#24C6FF"), 0.72)
	var crystal_amber := make_pixel_preset_mat("crystal_faceted_amber", Color("#FFDC82"), Vector3(1.5, 2.0, 1.0), false, Color("#F4A236"), 0.78)
	var bronze_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#DFB880"), Vector3(1.4, 1.4, 1.0), true, Color(0, 0, 0, 0), 0.0, true)
	var chasm_mat := make_pixel_preset_mat("obsidian_chasm_tiles", Color("#80C4FF"), Vector3(12.0, 10.0, 1.0), false, Color("#1484D4"), 0.50)

	# Deep Illuminated Storm-Glass Chasm Abyss + Enclosing Dark Basalt Cavern Walls!
	add_plane(stage_root, Vector2(44.0, 36.0), Vector3(0.0, -2.6, -2.0), chasm_mat)
	add_box(stage_root, Vector3(36.0, 12.0, 1.0), Vector3(0.0, 3.2, -11.5), cliff_mat)
	add_box(stage_root, Vector3(1.0, 12.0, 26.0), Vector3(-11.2, 3.2, -1.0), cliff_mat)
	add_box(stage_root, Vector3(1.0, 12.0, 26.0), Vector3(11.2, 3.2, -1.0), cliff_mat)

	# South Ledge (Player side) & North Ledge (Preservation Society Excavation Rig side)
	add_box(stage_root, Vector3(16.0, 2.6, 7.2), Vector3(0.0, -1.3, 4.6), stone_mat)
	add_box(stage_root, Vector3(16.0, 2.6, 7.8), Vector3(0.0, -1.3, -6.4), stone_mat)
	# Carved bronze chasm lip railings
	add_box(stage_root, Vector3(16.0, 0.22, 0.32), Vector3(0.0, 0.06, 1.05), bronze_mat)
	add_box(stage_root, Vector3(16.0, 0.22, 0.32), Vector3(0.0, 0.06, -2.55), bronze_mat)

	# Towering Faceted Storm-Glass Crystal Spires & Cavern Walls framing the chasm
	for side: float in [-1.0, 1.0]:
		for i in range(4):
			var cz := 3.6 - float(i) * 3.1
			var cx := side * (6.6 + (0.9 if i % 2 == 1 else 0.0))
			var h := 4.4 + float(i % 2) * 1.8
			add_cyl(stage_root, 0.35, 1.25, h, 6, Vector3(cx, h * 0.5 - 0.8, cz), cliff_mat, Vector3(4.0, float(i) * 30.0, side * -5.0))
			var sh_h := 2.4 + float((i + 1) % 3) * 0.9
			var cmat := crystal_amber if (i == 1 and side > 0) or (i == 2 and side < 0) else crystal_cyan
			add_cyl(stage_root, 0.12, 0.52, sh_h, 6, Vector3(cx - side * 1.15, sh_h * 0.45 - 0.2, cz + 0.4), cmat, Vector3(8.0, float(i) * 44.0, side * 14.0), false)
		add_omni(stage_root, Vector3(side * 5.2, 2.4, -0.8), Color("#3EE8FF"), 1.9, 9.5)

	# 3 Floating MagnetBoulder Chasm-Bridging Puzzles along glowing magnetic crystal rails!
	var boulder_specs: Array[Dictionary] = [
		{
			"id": "sparkcrag_boulder_west",
			"pts": PackedVector3Array([Vector3(-3.0, 0.0, 2.4), Vector3(-2.6, 0.0, -0.75)]),
		},
		{
			"id": "sparkcrag_boulder_center",
			"pts": PackedVector3Array([Vector3(0.0, 0.0, 2.6), Vector3(0.0, 0.0, -0.75)]),
		},
		{
			"id": "sparkcrag_boulder_east",
			"pts": PackedVector3Array([Vector3(3.0, 0.0, 2.4), Vector3(2.6, 0.0, -0.75)]),
		},
	]
	for spec in boulder_specs:
		var mb := MagnetBoulder.new()
		mb.name = str(spec["id"])
		mb.boulder_id = str(spec["id"])
		mb.rail_points = spec["pts"] as PackedVector3Array
		mb.start_rail_index = 0
		mb.socket_rail_index = 1
		mb.boulder_scale = 1.05
		mb.boulder_locked_into_socket.connect(_on_boulder_locked)
		stage_root.add_child(mb)
		magnet_boulders.append(mb)

	# Preservation Society Illegal Bronze-and-Iron Excavation Drill Rig across the north chasm!
	var rig_root := Node3D.new()
	rig_root.name = "TeamTalonExcavationRig"
	rig_root.position = Vector3(0.0, 0.0, -5.6)
	stage_root.add_child(rig_root)
	var iron_mat := make_pixel_preset_mat("iron_riveted_plate", Color("#AAB6CE"), Vector3(1.2, 1.2, 1.0), true, Color(0, 0, 0, 0), 0.0, true)
	var warn_mat := make_pixel_preset_mat("crystal_faceted_amber", Color("#FF5A42"), Vector3.ONE, false, Color("#FF341A"), 1.65)
	warn_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_box(rig_root, Vector3(4.6, 0.55, 2.4), Vector3(0.0, 0.28, 0.0), iron_mat)
	for lx: float in [-1.9, 1.9]:
		add_box(rig_root, Vector3(0.38, 3.4, 0.38), Vector3(lx, 1.7, -0.4), bronze_mat)
		add_box(rig_root, Vector3(0.32, 0.32, 0.32), Vector3(lx, 3.55, -0.4), warn_mat, Vector3.ZERO, false)
	add_box(rig_root, Vector3(4.5, 0.48, 0.9), Vector3(0.0, 3.3, -0.4), iron_mat)
	_drill_rig_bit = add_cyl(rig_root, 0.68, 0.14, 2.3, 8, Vector3(0.0, 1.75, -0.4), crystal_amber)
	add_omni(rig_root, Vector3(0.0, 2.2, 0.8), Color("#FF7424"), 2.2, 8.5)

	# Dormant Amber-Lift #1 (Basalt <-> Galvona shortcut) on the east platform!
	amber_lift = DormantAmberLift.new()
	amber_lift.name = "LiftBasaltSparkcrag"
	amber_lift.lift_id = "lift_basalt_sparkcrag"
	amber_lift.display_name = "Basalt–Galvona Thermal Lift"
	amber_lift.destination_zone_id = "basalt_haven"
	amber_lift.position = Vector3(5.6, 0.0, 3.6)
	stage_root.add_child(amber_lift)

	# Overworld TM Capsule: TM20 Flash Cannon perched on the southwest storm-glass overlook!
	spawn_tm_capsule("tm_flash_cannon", "sparkcrag_caverns_tm20", Vector3(-4.4, 0.0, 3.6))

	# Overworld Relic Chest: Conductive Core on the southeast storm-glass ledge!
	spawn_relic_chest("conductive_core", "chest_sparkcrag_conductive_core", Vector3(3.4, 0.0, 4.1))

	# Actors: Player + Follower Kindlony on south ledge, Foreman Angus + Talon Grunt guarding the Rig!
	spawn_player_at(Vector3(-0.9, 0.0, 4.4), 3)
	follower_sprite = spawn_creature_3d("kindlony", Vector3(-2.4, 0.0, 4.8), 1.35, false, false, 0.04)
	_admin_korr_sprite = spawn_character_3d("team_talon_admin", Vector3(0.0, 0.0, -3.4), 0, 1.56)
	_grunt_sprite = spawn_character_3d("team_talon_grunt", Vector3(2.4, 0.0, -3.7), 0, 1.48)
	register_battleable_raid_grunt("grunt_caverns_rig_guard", _grunt_sprite)

	# Static Rare Exclusive Anomaly: Crystal Onix (Ice/Rock · Water Absorb) in the NW Crystal Alcove!
	add_cyl(stage_root, 1.25, 1.48, 0.34, 8, Vector3(-4.55, 0.17, -4.55), crystal_cyan)
	_crystal_onix_sprite = spawn_creature_3d("crystal_onix", Vector3(-4.55, 0.36, -4.55), 2.35, false, false, 0.06)
	_crystal_onix_sprite.name = "StaticAnomaly_CrystalOnix"
	_crystal_onix_light = add_omni(stage_root, Vector3(-4.55, 1.65, -4.25), Color("#74EEFF"), 2.3, 6.8)
	refresh_crystal_onix_spawn()

	# Ambient Storm-Glass Sparkle Particles drifting out of the chasm
	var gp := GPUParticles3D.new()
	gp.position = Vector3(0.0, 0.6, -0.6)
	gp.amount = 42
	gp.lifetime = 2.8
	gp.preprocess = 1.4
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(6.8, 1.8, 4.2)
	pm.gravity = Vector3(0.0, 0.65, 0.0)
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.7
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = Color("#74F6FF")
	qmat.emission_enabled = true
	qmat.emission = Color("#3EE8FF")
	qmat.emission_energy_multiplier = 2.0
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	gp.draw_pass_1 = qm
	stage_root.add_child(gp)


func _on_landmark_process(delta: float) -> void:
	if is_instance_valid(_drill_rig_bit):
		_drill_rig_bit.rotation.y += delta * 2.8


func refresh_crystal_onix_spawn() -> void:
	var has_sprite: bool = ChronoRiftManager == null or ChronoRiftManager.has_valid_ported_sprite("crystal_onix")
	var caught: bool = (GameState != null and GameState.is_static_apex_caught("crystal_onix"))
	var show_onix: bool = has_sprite and not caught
	if is_instance_valid(_crystal_onix_sprite):
		_crystal_onix_sprite.visible = show_onix
	if is_instance_valid(_crystal_onix_light):
		_crystal_onix_light.visible = show_onix


func trigger_crystal_onix_encounter(do_scene_change: bool = false) -> Dictionary:
	if ChronoRiftManager != null and not ChronoRiftManager.has_valid_ported_sprite("crystal_onix"):
		return { "ok": false, "reason": "missing_ported_sprite", "species_id": "crystal_onix" }
	if GameState != null and GameState.is_static_apex_caught("crystal_onix"):
		return { "ok": false, "reason": "already_caught", "species_id": "crystal_onix" }
	var mon := GameState.create_creature("crystal_onix", 32)
	mon["ability"] = "water_absorb"
	mon["ability_id"] = "water_absorb"
	mon["types"] = ["Ice", "Rock"]
	mon["moves"] = ["crystal_avalanche", "stone_edge", "ice_beam", "earthquake"]
	var bctx := {
		"ok": true,
		"mode": "wild",
		"is_legendary": false,
		"is_static_apex": true,
		"is_exclusive_anomaly": true,
		"can_catch": true,
		"enemy_species_id": "crystal_onix",
		"enemy_level": 32,
		"encounter": mon,
		"habitat_id": "storm_glass_deck",
		"arena_theme": "storm_glass_deck",
		"battle_bgm": "battle_apex_warden",
		"landmark_id": landmark_id,
		"static_location": "Galvona Crystal Alcove",
	}
	crystal_onix_encounter_started.emit(bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func _on_boulder_locked(_bid: String) -> void:
	var bridged_cnt := get_bridged_boulder_count()
	if bridged_cnt >= magnet_boulders.size() and not is_chasm_bridged:
		is_chasm_bridged = true
		if QuestManager != null:
			QuestManager.set_poi_flag("sparkcrag_chasm_bridged", true)
			QuestManager.set_quest_progress("msq_act1_sparkcrag_caverns", 1, 1, true)
		bridge_completed.emit()
	_refresh_caverns_hint_bar()


func get_bridged_boulder_count() -> int:
	var n := 0
	for mb in magnet_boulders:
		if is_instance_valid(mb) and mb.is_bridged:
			n += 1
	return n


func strike_boulder(index: int, instant: bool = false) -> bool:
	if index < 0 or index >= magnet_boulders.size():
		return false
	return magnet_boulders[index].strike_or_interact(instant)


func trigger_admin_korr_battle(do_scene_change: bool = false) -> Dictionary:
	show_bronze_dialogue(
		"FOREMAN ANGUS",
		"[PRESERVATION SOCIETY EXCAVATION RIG]",
		"You bridged the storm-glass chasm?! No matter—our rig's already tapped the amber vein! Prepare to get crushed!"
	)
	var bctx := {
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": "talon_admin_korr_sparkcrag",
		"trainer_name": "Preservation Society Foreman Angus",
		"arena_theme": "storm_glass_deck",
		"battle_bgm": "battle_syndicate",
		"party_roster": [
			GameState.create_creature("ankylith", 22),
			GameState.create_creature("fulgurops", 24),
		],
		"landmark_id": landmark_id,
		"flag_on_victory": "sparkcrag_caverns_korr_defeated",
	}
	excavation_rig_battle_started.emit(bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func _unhandled_input(event: InputEvent) -> void:
	if handle_lift_key(event, amber_lift):
		return
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/sparkcrag_city.tscn")
		return
	var live_sc := perform_scene_change or is_live_standalone_scene()
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_X:
			get_viewport().set_input_as_handled()
			var ores := trigger_crystal_onix_encounter(live_sc)
			if not bool(ores.get("ok", false)):
				show_bronze_dialogue("CRYSTAL ALCOVE", "[QUIET STORM-GLASS]", "The rare Crystal Onix has already been registered in your Paleodex.")
			return
		elif kc == KEY_T:
			get_viewport().set_input_as_handled()
			if is_instance_valid(tm_capsule) and not tm_capsule.is_collected:
				tm_capsule.collect(true)
			elif is_instance_valid(relic_chest) and not relic_chest.is_collected:
				relic_chest.collect(true)
			else:
				show_bronze_dialogue("STORM-GLASS CAVERNS", "[TREASURE CLEARED]", "Both TM20 Flash Cannon and the Conductive Core Relic Chest have been collected.")
			return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		for i in range(magnet_boulders.size()):
			if is_instance_valid(magnet_boulders[i]) and not magnet_boulders[i].is_bridged:
				if strike_boulder(i, DisplayServer.get_name() == "headless"):
					_refresh_caverns_hint_bar()
					return
		var any_unbridged := false
		for mb_rem in magnet_boulders:
			if is_instance_valid(mb_rem) and not mb_rem.is_bridged:
				any_unbridged = true
				break
		if any_unbridged:
			return
		if not get_undefeated_raid_grunt_ids().is_empty():
			challenge_raid_grunt("", live_sc)
			_refresh_caverns_hint_bar()
			return
		if GameState != null and bool(GameState.get_flag("sparkcrag_caverns_korr_defeated", false)):
			show_bronze_dialogue("EXCAVATION RIG", "[RIG SHUT DOWN]", "The Preservation Society's illegal amber drill stands silent. Galvona's crystal caverns hum peacefully once more.")
			return
		trigger_admin_korr_battle(live_sc)
		_refresh_caverns_hint_bar()


func stage_puzzle_showcase() -> void:
	## Deterministic framing for 80a_sparkcrag_magnet_puzzle.png:
	## West & Center boulders locked glowing cyan into chasm bridge sockets, East boulder mid-hover glowing amber,
	## plus top-right Carved Bronze Quest Tracker Toast!
	if magnet_boulders.size() >= 3:
		magnet_boulders[0].slide_to_rail_index(1, true)
		magnet_boulders[1].slide_to_rail_index(1, true)
		magnet_boulders[2].slide_to_rail_index(0, true)
	if QuestManager != null:
		QuestManager.show_quest_toast_pinned(
			"STORM-GLASS CAVERNS",
			"Magnet Boulders bridged (2/3) — lock East Boulder to cross!",
			"EXPLORE",
			false
		)
