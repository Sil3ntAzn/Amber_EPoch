class_name RimwatchAscent
extends LandmarkStageBase

## Act 3 — Rimwatch Ascent (res://scenes/landmarks/RimwatchAscent.tscn).
## Jagged volcanic-rim trainer gauntlet leading into the open-air Circuit Amphitheater
## overlooking the Kindle Isles archipelago, plus the Whitecap Village–Rimwatch DormantAmberLift!

signal gauntlet_trainer_challenged(trainer_index: int, battle_context: Dictionary)
signal amphitheater_gate_entered(scene_path: String)
signal paradox_apex_encounter_started(species_id: String, battle_context: Dictionary)

const AMPHITHEATER_SCENE: String = "res://scenes/landmarks/CircuitAmphitheater.tscn"
const PARADOX_WILD_POOL: Array[Dictionary] = [
	{ "species_id": "scream_tail",  "weight": 35, "min_lv": 62, "max_lv": 66, "location": "Rimwatch Ascent" },
	{ "species_id": "slither_wing", "weight": 33, "min_lv": 63, "max_lv": 67, "location": "Rimwatch Ascent" },
	{ "species_id": "sandy_shocks", "weight": 32, "min_lv": 63, "max_lv": 67, "location": "Rimwatch Ascent" },
]

var amber_lift: DormantAmberLift = null
var cleared_gauntlet_count: int = 0
var _walking_wake_apex_sprite: Sprite3D = null
var _walking_wake_light: OmniLight3D = null
var _raging_bolt_apex_sprite: Sprite3D = null
var _raging_bolt_light: OmniLight3D = null


func _ready() -> void:
	landmark_id = "rimwatch_ascent"
	landmark_title = "RIMWATCH ASCENT"
	landmark_subtitle = "VOLCANIC RIM GAUNTLET"
	super._ready()
	if QuestManager != null:
		cleared_gauntlet_count = int(QuestManager.get_poi_flag("rimwatch_gauntlet_cleared", 0))
		if not QuestManager.is_quest_completed("msq_act3_circuit_amphitheater"):
			if not QuestManager.is_quest_active("msq_act3_circuit_amphitheater"):
				QuestManager.start_quest("msq_act3_circuit_amphitheater", false)
	_refresh_rimwatch_hint_bar()


func _refresh_rimwatch_hint_bar() -> void:
	var nxt := "[E] GAUNTLET %d/3" % (cleared_gauntlet_count + 1) if cleared_gauntlet_count < 3 else "[E] ENTER AMPHITHEATER"
	add_action_hint_bar("%s  ·  [W] WALKING WAKE  ·  [R] RAGING BOLT  ·  [T] TREASURE  ·  [L] LIFT  ·  [ESC] EXIT" % nxt)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 6.8, 11.0), "rot": Vector3(-26.0, 0.0, 0.0), "fov": 36.0 }


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#22141C"),
		"ambient": Color("#64424A"),
		"ambient_energy": 0.90,
		"sun_color": Color("#FFC484"),
		"sun_energy": 1.45,
		"sun_rot": Vector3(-28.0, -36.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#2E1A22"),
		"fog_density": 0.011,
		"glow_intensity": 0.62,
	}


func _build_landmark_geometry() -> void:
	var road_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#645452"), Vector3(4.0, 12.0, 1.0), 0.86)
	var crag_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#342A2E"), Vector3(2.0, 2.5, 1.0), 0.90)
	var lava_mat := make_px_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#FF6A1A"), Vector3(8.0, 8.0, 1.0), 0.25, Color("#FF4612"), 1.60)
	var bronze_mat := make_px_mat("", Color("#986C3E"), Vector3.ONE, 0.42, Color(0, 0, 0, 0), 0.0, 0.56)

	add_plane(stage_root, Vector2(44.0, 40.0), Vector3(0.0, -2.4, -4.0), lava_mat)
	# Narrow Ascending Volcanic Ridge Trail with Bronze Gauntlet Archways
	for si in range(4):
		var sy := float(si) * 0.48
		var sz := 4.8 - float(si) * 3.4
		add_box(stage_root, Vector3(5.6, 1.2, 3.6), Vector3(0.0, sy - 0.6, sz), road_mat)
		for side: float in [-1.0, 1.0]:
			add_cyl(stage_root, 0.32, 1.15, 4.4 + float(si) * 0.5, 6, Vector3(side * 4.4, sy + 1.4, sz), crag_mat)
		if si == 3:
			add_box(stage_root, Vector3(6.2, 0.55, 0.6), Vector3(0.0, sy + 3.4, sz - 1.2), bronze_mat)
			for side: float in [-1.0, 1.0]:
				add_brazier(stage_root, Vector3(side * 2.9, sy, sz - 1.0), Color("#FF922C"), 1.5)

	# Dormant Amber-Lift #4 (Whitecap Village <-> Rimwatch shortcut)
	amber_lift = DormantAmberLift.new()
	amber_lift.name = "LiftFrostRimwatch"
	amber_lift.lift_id = "lift_frost_rimwatch"
	amber_lift.display_name = "Whitecap Village–Rimwatch Caldera Lift"
	amber_lift.destination_zone_id = "frosthearth"
	amber_lift.position = Vector3(-4.2, 0.0, 4.4)
	stage_root.add_child(amber_lift)

	# Overworld TM Capsule: TM24 Dragon Claw perched on the east volcanic-rim overlook!
	spawn_tm_capsule("tm_dragon_claw", "rimwatch_ascent_tm24", Vector3(2.1, 0.0, 4.4))

	# Overworld Relic Chest: Resonance Amp perched on the west volcanic-rim overlook!
	spawn_relic_chest("resonance_amp", "chest_rimwatch_resonance_amp", Vector3(-2.1, 0.0, 4.4))

	spawn_player_at(Vector3(0.0, 0.0, 4.8), 3)
	spawn_character_3d("trial_guide", Vector3(-1.8, 0.48, 1.4), 2, 1.50)
	spawn_character_3d("rival_vex", Vector3(1.8, 0.96, -2.0), 1, 1.50)

	# Static Lv. 74 Ancient Paradox Apex #1: Walking Wake at Rimwatch Geothermal Spring!
	var spring_mat := make_px_mat("", Color("#4AE6FF"), Vector3.ONE, 0.18, Color("#24B8E8"), 1.6)
	spring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_cyl(stage_root, 1.45, 1.65, 0.24, 16, Vector3(-3.45, 0.36, 0.85), crag_mat)
	add_cyl(stage_root, 1.18, 1.18, 0.08, 16, Vector3(-3.45, 0.50, 0.85), spring_mat, Vector3.ZERO, false)
	_walking_wake_apex_sprite = spawn_creature_3d("walking_wake", Vector3(-3.45, 0.56, 0.85), 2.45, false, false, 0.07)
	_walking_wake_apex_sprite.name = "StaticApex_WalkingWake"
	_walking_wake_light = add_omni(stage_root, Vector3(-3.45, 1.65, 1.0), Color("#4AE6FF"), 2.2, 6.8)

	# Static Lv. 74 Ancient Paradox Apex #2: Raging Bolt at Rimwatch Storm-Crest!
	add_box(stage_root, Vector3(2.2, 0.45, 2.0), Vector3(3.35, 1.24, -4.65), crag_mat)
	_raging_bolt_apex_sprite = spawn_creature_3d("raging_bolt", Vector3(3.35, 1.48, -4.65), 2.55, false, true, 0.07)
	_raging_bolt_apex_sprite.name = "StaticApex_RagingBolt"
	_raging_bolt_light = add_omni(stage_root, Vector3(3.35, 2.75, -4.45), Color("#FFE248"), 2.4, 7.2)
	refresh_static_apex_spawns()


func refresh_static_apex_spawns() -> void:
	var wake_sprite_ok: bool = ChronoRiftManager == null or not ChronoRiftManager.filter_paradox_encounters([{ "species_id": "walking_wake" }]).is_empty()
	var bolt_sprite_ok: bool = ChronoRiftManager == null or not ChronoRiftManager.filter_paradox_encounters([{ "species_id": "raging_bolt" }]).is_empty()
	var wake_caught: bool = (GameState != null and GameState.is_static_apex_caught("walking_wake"))
	var bolt_caught: bool = (GameState != null and GameState.is_static_apex_caught("raging_bolt"))
	if is_instance_valid(_walking_wake_apex_sprite):
		_walking_wake_apex_sprite.visible = wake_sprite_ok and not wake_caught
	if is_instance_valid(_walking_wake_light):
		_walking_wake_light.visible = wake_sprite_ok and not wake_caught
	if is_instance_valid(_raging_bolt_apex_sprite):
		_raging_bolt_apex_sprite.visible = bolt_sprite_ok and not bolt_caught
	if is_instance_valid(_raging_bolt_light):
		_raging_bolt_light.visible = bolt_sprite_ok and not bolt_caught


func get_paradox_wild_table() -> Array[Dictionary]:
	var raw_pool: Array[Dictionary] = []
	for e in PARADOX_WILD_POOL:
		raw_pool.append(e.duplicate(true))
	if ChronoRiftManager != null:
		return ChronoRiftManager.filter_paradox_encounters(raw_pool)
	return raw_pool


func roll_paradox_wild_encounter(roll_override: float = -1.0) -> Dictionary:
	## Act 3 / Post-Game Ancient Paradox wild table: Scream Tail, Slither Wing, & Sandy Shocks!
	var valid_pool := get_paradox_wild_table()
	if valid_pool.is_empty():
		return { "ok": false, "reason": "no_ported_paradox_sprites" }
	var r: float = clampf(roll_override, 0.0, 0.9999) if roll_override >= 0.0 else randf()
	var total_w: float = 0.0
	for e in valid_pool:
		total_w += float(e["weight"])
	var pick_val: float = r * total_w
	var chosen: Dictionary = valid_pool[0]
	var acc: float = 0.0
	for e in valid_pool:
		acc += float(e["weight"])
		if pick_val < acc:
			chosen = e
			break
	var sp := str(chosen["species_id"])
	var lv: int = randi_range(int(chosen["min_lv"]), int(chosen["max_lv"]))
	var mon := GameState.create_creature(sp, lv)
	mon["ability"] = "protosynthesis"
	mon["ability_id"] = "protosynthesis"
	mon["is_ancient_paradox"] = true
	return {
		"mode": "wild",
		"is_ancient_paradox": true,
		"enemy_species_id": sp,
		"enemy_level": lv,
		"encounter": mon,
		"habitat_id": "obsidian_peak",
		"arena_theme": "obsidian_peak",
		"battle_bgm": "battle_wild",
		"landmark_id": landmark_id,
	}


func trigger_static_apex_encounter(species_id: String, do_scene_change: bool = false) -> Dictionary:
	var sp := species_id.strip_edges().to_lower()
	if sp != "walking_wake" and sp != "raging_bolt":
		return { "ok": false, "reason": "unknown_apex" }
	if ChronoRiftManager != null and ChronoRiftManager.filter_paradox_encounters([{ "species_id": sp }]).is_empty():
		return { "ok": false, "reason": "missing_ported_sprite", "species_id": sp }
	if GameState != null and GameState.is_static_apex_caught(sp):
		return { "ok": false, "reason": "already_caught", "species_id": sp }
	var mon := GameState.create_creature(sp, 74)
	mon["ability"] = "protosynthesis"
	mon["ability_id"] = "protosynthesis"
	mon["is_ancient_paradox"] = true
	mon["is_alpha"] = true
	if sp == "walking_wake":
		mon["moves"] = ["hydro_steam", "dragon_pulse", "flamethrower", "sunny_day"]
	else:
		mon["moves"] = ["thunderclap", "dragon_pulse", "thunderbolt", "calm_mind"]
	var bctx := {
		"ok": true,
		"mode": "wild",
		"is_legendary": true,
		"is_static_apex": true,
		"is_ancient_paradox": true,
		"can_catch": true,
		"enemy_species_id": sp,
		"enemy_level": 74,
		"encounter": mon,
		"habitat_id": "obsidian_peak",
		"arena_theme": "obsidian_peak",
		"battle_bgm": "bgm_battle_legendary_abyssal" if sp == "walking_wake" else "bgm_battle_legendary_sky",
		"landmark_id": landmark_id,
		"static_location": "Rimwatch Geothermal Spring" if sp == "walking_wake" else "Rimwatch Storm-Crest",
	}
	paradox_apex_encounter_started.emit(sp, bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func challenge_gauntlet_trainer(trainer_idx: int, do_scene_change: bool = false) -> Dictionary:
	var roster_names := ["Circuit Ace Rafael", "Caldera Veteran Miri", "Apex Challenger Amos"]
	trainer_idx = clampi(trainer_idx, 0, roster_names.size() - 1)
	var tname: String = roster_names[trainer_idx]
	# Starting a bout must not unlock the next opponent. GameState commits
	# the highest completed step when this battle returns with a win.
	var lineups := [
		["pyrodon", "fulgurops", "tyrantrum"],
		["mamoswine", "glaceon", "cryodon"],
		["cycadwing", "gildodon", "spinosurge"],
	]
	var lineup: Array = lineups[trainer_idx]
	var bctx := {
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": "rimwatch_gauntlet_%d" % trainer_idx,
		"trainer_name": tname,
		"arena_theme": "volcanic_cavern",
		"battle_bgm": "battle_apex_warden",
		"party_roster": [
			GameState.create_creature(lineup[0], 66 + trainer_idx),
			GameState.create_creature(lineup[1], 67 + trainer_idx),
			GameState.create_creature(lineup[2], 69 + trainer_idx),
		],
		"landmark_id": landmark_id,
	}
	bctx["poi_flag_max_on_victory"] = { "rimwatch_gauntlet_cleared": trainer_idx + 1 }
	if trainer_idx == lineups.size() - 1:
		bctx["quest_progress_on_victory"] = { "quest_id": "msq_act3_circuit_amphitheater", "step": 1, "target": 1 }
	gauntlet_trainer_challenged.emit(trainer_idx, bctx.duplicate(true))
	_refresh_rimwatch_hint_bar()
	return launch_landmark_battle(bctx, do_scene_change)


func proceed_to_amphitheater(do_scene_change: bool = false) -> String:
	amphitheater_gate_entered.emit(AMPHITHEATER_SCENE)
	if (do_scene_change or perform_scene_change) and is_inside_tree():
		get_tree().change_scene_to_file(AMPHITHEATER_SCENE)
	return AMPHITHEATER_SCENE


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
		return_to_overworld_zone("res://scenes/overworld/rimwatch_camp.tscn")
		return
	var live_sc := perform_scene_change or is_live_standalone_scene()
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_W:
			get_viewport().set_input_as_handled()
			var wres := trigger_static_apex_encounter("walking_wake", live_sc)
			if not bool(wres.get("ok", false)):
				show_bronze_dialogue("GEOTHERMAL SPRING", "[QUIET WATERS]", "Walking Wake has already been registered in your Paleodex.")
			return
		elif kc == KEY_R:
			get_viewport().set_input_as_handled()
			var rres := trigger_static_apex_encounter("raging_bolt", live_sc)
			if not bool(rres.get("ok", false)):
				show_bronze_dialogue("STORM-CREST", "[CLEAR RIDGE]", "Raging Bolt has already been registered in your Paleodex.")
			return
		elif kc == KEY_T:
			get_viewport().set_input_as_handled()
			if is_instance_valid(tm_capsule) and not tm_capsule.is_collected:
				tm_capsule.collect(true)
			elif is_instance_valid(relic_chest) and not relic_chest.is_collected:
				relic_chest.collect(true)
			else:
				show_bronze_dialogue("RIMWATCH ASCENT", "[TREASURE CLEARED]", "Both TM24 Dragon Claw and the Resonance Amp Relic Chest have been collected.")
			return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		if cleared_gauntlet_count < 3:
			challenge_gauntlet_trainer(cleared_gauntlet_count, live_sc)
		else:
			proceed_to_amphitheater(live_sc)
		return
	super._unhandled_input(event)
