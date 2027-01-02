class_name AshcradleFoundry
extends LandmarkStageBase

## Act 2 — Kilnwick Geothermal Foundry (res://scenes/landmarks/AshcradleFoundry.tscn).
## Preservation Society's fortified magma-vent stronghold combining 3 PressureValve steam vents and
## 2 AmberLaserBarrier security switches leading to a mid-story Dr. Webb raid to rescue
## captured Kindle Isles Apexes!

signal foundry_security_breached
signal apex_rescue_battle_started(battle_context: Dictionary)

var pressure_valves: Array[PressureValve] = []
var laser_barriers: Array[AmberLaserBarrier] = []
var amber_lift: DormantAmberLift = null
var valve_state_map: Dictionary = {}
var apexes_rescued: bool = false

var _captured_apex_sprites: Array[Sprite3D] = []
var _admin_sera_sprite: Sprite3D = null


func _ready() -> void:
	landmark_id = "ashcradle_foundry"
	landmark_title = "KILNWICK GEOTHERMAL FOUNDRY"
	landmark_subtitle = "PRESERVATION SOCIETY MAGMA STRONGHOLD"
	super._ready()
	if QuestManager != null:
		apexes_rescued = bool(QuestManager.get_poi_flag("ashcradle_apexes_rescued", false))
		if not apexes_rescued and GameState != null and bool(GameState.get_flag("ashcradle_admin_sera_defeated", false)):
			complete_apex_rescue()
		if not apexes_rescued and not QuestManager.is_quest_completed("msq_act2_ashcradle_foundry"):
			if not QuestManager.is_quest_active("msq_act2_ashcradle_foundry"):
				QuestManager.start_quest("msq_act2_ashcradle_foundry", false)
	_sync_cells()
	_refresh_foundry_hint_bar()


func _sync_cells() -> void:
	if is_instance_valid(_admin_sera_sprite):
		_admin_sera_sprite.visible = not apexes_rescued
	for captive in _captured_apex_sprites:
		if is_instance_valid(captive):
			captive.visible = not apexes_rescued


func _refresh_foundry_hint_bar() -> void:
	var open_b := get_disabled_barrier_count()
	if not get_undefeated_raid_grunt_ids().is_empty():
		add_action_hint_bar("[E] BATTLE FOUNDRY GRUNTS  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT")
	elif open_b < laser_barriers.size():
		add_action_hint_bar("[E] VENT PRESSURE VALVE (%d/2 GRIDS)  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT" % open_b)
	elif SyndicateStoryDirector != null and SyndicateStoryDirector.get_step() < 2:
		add_action_hint_bar("[E] CONFRONT BRIGGS & EXCAVATOR DOT  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT")
	elif not apexes_rescued:
		add_action_hint_bar("[E] RESCUE CAPTURED APEXES  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT")
	else:
		add_action_hint_bar("[E] INSPECT CONTAINMENT BAY  ·  [T] LOOT  ·  [L] LIFT  ·  [ESC] EXIT")


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 7.0, 10.8), "rot": Vector3(-28.0, 0.0, 0.0), "fov": 36.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#1C0B0A"),
		"ambient": Color("#5C281E"),
		"ambient_energy": 0.90,
		"sun_color": Color("#FFA054"),
		"sun_energy": 1.35,
		"sun_rot": Vector3(-42.0, -26.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#2A110E"),
		"fog_density": 0.014,
		"glow_intensity": 0.64,
	}


func _build_landmark_geometry() -> void:
	var floor_mat := make_px_mat("res://assets/tiles/bw2/ancient_basalt_arena.png", Color("#4B444A"), Vector3(8.0, 8.0, 1.0), 0.78)
	var lava_mat := make_px_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#FF7424"), Vector3(6.0, 6.0, 1.0), 0.25, Color("#FF4A14"), 1.65)
	var wall_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#342C30"), Vector3(2.0, 2.0, 1.0), 0.88)
	var bronze_mat := make_px_mat("", Color("#986A3C"), Vector3.ONE, 0.42, Color(0, 0, 0, 0), 0.0, 0.56)

	# Glowing Molten Foundry Channels beneath Industrial Basalt Catwalks + Perimeter Guardrails & Furnace Pilasters!
	add_plane(stage_root, Vector2(30.0, 26.0), Vector3(0.0, -0.75, -2.0), lava_mat)
	add_box(stage_root, Vector3(14.0, 0.75, 14.0), Vector3(0.0, -0.38, -0.5), floor_mat)
	add_box(stage_root, Vector3(15.0, 4.6, 0.65), Vector3(0.0, 2.3, -7.4), wall_mat)
	add_box(stage_root, Vector3(15.2, 0.24, 0.78), Vector3(0.0, 4.55, -7.36), bronze_mat)
	for side: float in [-1.0, 1.0]:
		# Catwalk riveted-bronze guardrails & structural forge columns
		add_box(stage_root, Vector3(0.28, 0.88, 13.6), Vector3(side * 6.85, 0.44, -0.5), bronze_mat)
		for pz: float in [-6.8, -2.2, 2.4, 6.0]:
			add_cyl(stage_root, 0.34, 0.42, 4.4, 8, Vector3(side * 7.1, 2.2, pz), wall_mat)
			add_box(stage_root, Vector3(0.86, 0.22, 0.86), Vector3(side * 7.1, 0.11, pz), bronze_mat)
		add_brazier(stage_root, Vector3(side * 5.6, 0.0, -5.8), Color("#FF7C24"), 1.50)
		add_brazier(stage_root, Vector3(side * 5.6, 0.0, 1.4), Color("#FF9432"), 1.38)
	# Overhead geothermal conduit pipe running across the back furnace wall
	add_cyl(stage_root, 0.26, 0.26, 14.2, 10, Vector3(0.0, 3.65, -6.92), bronze_mat, Vector3(0.0, 0.0, 90.0))

	# 3 Interactive Geothermal PressureValves
	var valve_specs: Array[Dictionary] = [
		{ "id": "foundry_valve_west", "pos": Vector3(-4.2, 0.0, 2.2), "barriers": PackedStringArray(["foundry_barrier_outer"]) },
		{ "id": "foundry_valve_east", "pos": Vector3(4.2, 0.0, 2.2), "barriers": PackedStringArray(["foundry_barrier_outer"]) },
		{ "id": "foundry_valve_core", "pos": Vector3(-4.2, 0.0, -2.0), "barriers": PackedStringArray(["foundry_barrier_cells"]) },
	]
	for vs in valve_specs:
		var pv := PressureValve.new()
		pv.name = str(vs["id"])
		pv.valve_id = str(vs["id"])
		pv.linked_barrier_ids = vs["barriers"] as PackedStringArray
		pv.position = vs["pos"] as Vector3
		pv.valve_toggled.connect(_on_valve_toggled)
		stage_root.add_child(pv)
		pressure_valves.append(pv)
		valve_state_map[pv.valve_id] = pv.is_depressurized

	# 2 Linked AmberLaserBarriers guarding the Apex Containment Cells
	var b1 := AmberLaserBarrier.new()
	b1.name = "FoundryBarrierOuter"
	b1.barrier_id = "foundry_barrier_outer"
	b1.span_width = 4.2
	b1.required_valve_ids = PackedStringArray(["foundry_valve_west", "foundry_valve_east"])
	b1.position = Vector3(0.0, 0.0, 0.4)
	stage_root.add_child(b1)
	laser_barriers.append(b1)

	var b2 := AmberLaserBarrier.new()
	b2.name = "FoundryBarrierCells"
	b2.barrier_id = "foundry_barrier_cells"
	b2.span_width = 4.6
	b2.required_valve_ids = PackedStringArray(["foundry_valve_west", "foundry_valve_east", "foundry_valve_core"])
	b2.position = Vector3(0.0, 0.0, -3.2)
	stage_root.add_child(b2)
	laser_barriers.append(b2)

	# Captured Apex Containment Cells in Rear Bay
	for cx: float in [-2.6, 2.6]:
		add_cyl(stage_root, 1.05, 1.15, 0.28, 12, Vector3(cx, 0.14, -5.6), bronze_mat)
		add_omni(stage_root, Vector3(cx, 2.0, -5.2), Color("#FF8A28"), 1.6, 6.5)
	_captured_apex_sprites.append(spawn_creature_3d("ashenmaw", Vector3(-2.6, 0.28, -5.6), 1.85, false, false, 0.04))
	_captured_apex_sprites.append(spawn_creature_3d("pyrodon", Vector3(2.6, 0.28, -5.6), 1.85, false, true, 0.04))

	# Dormant Amber-Lift #2 (Ochre Town <-> Kilnwick shortcut)
	amber_lift = DormantAmberLift.new()
	amber_lift.name = "LiftOchreAshcradle"
	amber_lift.lift_id = "lift_ochre_ashcradle"
	amber_lift.display_name = "Ochre–Kilnwick Magma Lift"
	amber_lift.destination_zone_id = "ochrebasin"
	amber_lift.position = Vector3(5.6, 0.0, 4.0)
	stage_root.add_child(amber_lift)

	# Overworld TM Capsule: TM22 Heat Wave stored on the west geothermal catwalk!
	spawn_tm_capsule("tm_heat_wave", "ashcradle_foundry_tm22", Vector3(-4.8, 0.0, 3.6))

	# Overworld Relic Chest: Charred Relic on the east geothermal catwalk terrace!
	spawn_relic_chest("charred_relic", "chest_ashcradle_charred_relic", Vector3(3.4, 0.0, 4.2))

	# Actors: Player + Preservation Society Act 2 Staging (Chief Engineer Briggs beside Grand Synchronizer Hologram + Excavator Dot + 2 Foundry Grunts!)
	spawn_player_at(Vector3(0.0, 0.0, 4.4), 3)
	_admin_sera_sprite = spawn_character_3d("admin_petra", Vector3(0.0, 0.0, -4.2), 0, 1.54)
	if SyndicateStoryDirector == null or SyndicateStoryDirector.get_step() <= 1:
		spawn_character_3d("director_kael", Vector3(-1.65, 0.0, -4.65), 0, 1.60)
		var g_west := spawn_character_3d("syndicate_grunt", Vector3(-2.6, 0.0, 1.4), 0, 1.46)
		var g_east := spawn_character_3d("syndicate_grunt", Vector3(2.6, 0.0, 1.4), 0, 1.46)
		register_battleable_raid_grunt("grunt_foundry_boiler_a", g_west)
		register_battleable_raid_grunt("grunt_foundry_boiler_b", g_east)
		var holo_scene := load("res://scenes/world/props/RiftCapacitorProp.tscn") as PackedScene
		if holo_scene != null:
			var holo := holo_scene.instantiate() as RiftCapacitorProp
			holo.name = "RiftCapacitorHologram"
			holo.is_hologram = true
			holo.position = Vector3(1.75, 0.45, -4.55)
			holo.scale = Vector3(0.42, 0.42, 0.42)
			stage_root.add_child(holo)


func trigger_syndicate_foundry_encounter(options: Dictionary = {}) -> Dictionary:
	if SyndicateStoryDirector == null:
		return { "ok": false, "reason": "no_syndicate_director" }
	return await SyndicateStoryDirector.play_act2_ashcradle_foundry(self, options)


func _on_valve_toggled(vid: String, is_depressurized: bool) -> void:
	valve_state_map[vid] = is_depressurized
	for lb in laser_barriers:
		if is_instance_valid(lb):
			lb.evaluate_linked_valves(valve_state_map)
	var open_cnt := get_disabled_barrier_count()
	if QuestManager != null:
		if open_cnt >= laser_barriers.size():
			QuestManager.set_poi_flag("ashcradle_security_disabled", true)
			QuestManager.set_quest_progress("msq_act2_ashcradle_foundry", 2, 2, true)
			foundry_security_breached.emit()
		elif open_cnt >= 1:
			QuestManager.set_quest_progress("msq_act2_ashcradle_foundry", 1, 1, true)


func toggle_valve_by_index(idx: int, instant: bool = false) -> bool:
	if idx < 0 or idx >= pressure_valves.size():
		return false
	return pressure_valves[idx].toggle_valve(instant)


func get_disabled_barrier_count() -> int:
	var n := 0
	for lb in laser_barriers:
		if is_instance_valid(lb) and not lb.is_active:
			n += 1
	return n


func trigger_admin_sera_rescue_battle(do_scene_change: bool = false) -> Dictionary:
	show_bronze_dialogue(
		"DR. WEBB",
		"[APEX CONTAINMENT BAY]",
		"You vented the boilers AND killed the amber laser grid?! You're not freeing these Apexes while I'm standing!"
	)
	var bctx := {
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": "talon_admin_sera_foundry",
		"trainer_name": "Preservation Society Dr. Webb",
		"trainer_intro_shown": true,
		"in_battle_defeat_line": "Wait. The little one keeps nudging the latch on the next cage.",
		"post_battle_lines": ["Those two came in together. Open both gates and stand clear."],
		"arena_theme": "volcanic_cavern",
		"arena_hazard_preset": "caldera_vents",
		"battle_bgm": "battle_syndicate",
		"party_roster": [
			GameState.create_creature("ashenmaw", 38),
			GameState.create_creature("monsoodon", 39),
			GameState.create_creature("chandelure", 41),
		],
		"landmark_id": landmark_id,
		"flag_on_victory": "ashcradle_admin_sera_defeated",
	}
	apex_rescue_battle_started.emit(bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func complete_apex_rescue() -> Dictionary:
	apexes_rescued = true
	_sync_cells()
	if QuestManager != null:
		QuestManager.set_poi_flag("ashcradle_apexes_rescued", true)
		var res := QuestManager.complete_quest("msq_act2_ashcradle_foundry", true)
		QuestManager.set_main_story_act(3, false)
		_refresh_foundry_hint_bar()
		return res
	_refresh_foundry_hint_bar()
	return { "ok": true }


func _unhandled_input(event: InputEvent) -> void:
	if handle_lift_key(event, amber_lift):
		return
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if SyndicateStoryDirector != null and SyndicateStoryDirector.is_playing():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/ashcradle.tscn")
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_T:
		get_viewport().set_input_as_handled()
		if is_instance_valid(tm_capsule) and not tm_capsule.is_collected:
			tm_capsule.collect(true)
		elif is_instance_valid(relic_chest) and not relic_chest.is_collected:
			relic_chest.collect(true)
		else:
			show_bronze_dialogue("KILNWICK FOUNDRY", "[TREASURE CLEARED]", "Both TM22 Heat Wave and the Charred Relic Chest have been collected.")
		return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		var live_sc := perform_scene_change or is_live_standalone_scene()
		if not get_undefeated_raid_grunt_ids().is_empty():
			challenge_raid_grunt("", live_sc)
			_refresh_foundry_hint_bar()
			return
		for i in range(pressure_valves.size()):
			if is_instance_valid(pressure_valves[i]) and not pressure_valves[i].is_depressurized:
				toggle_valve_by_index(i, DisplayServer.get_name() == "headless")
				_refresh_foundry_hint_bar()
				return
		if SyndicateStoryDirector != null and SyndicateStoryDirector.get_step() < 2:
			var fres := await trigger_syndicate_foundry_encounter({ "fast_mode": DisplayServer.get_name() == "headless" })
			if bool(fres.get("ok", false)) and fres.get("battle_context") is Dictionary:
				launch_landmark_battle(fres["battle_context"] as Dictionary, live_sc)
			_refresh_foundry_hint_bar()
			return
		if not apexes_rescued:
			trigger_admin_sera_rescue_battle(live_sc)
			if not live_sc:
				complete_apex_rescue()
			return
		show_bronze_dialogue("APEX CONTAINMENT BAY", "[APEXES FREED]", "All captured Kindle Isles Apexes have been safely returned to the volcanic wilds.")
