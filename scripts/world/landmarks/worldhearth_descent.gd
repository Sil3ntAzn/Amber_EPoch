class_name WorldhearthDescent
extends LandmarkStageBase

## Act 3 — The Worldhearth Caldera Descent (res://scenes/landmarks/WorldhearthDescent.tscn).
## Multi-strata descent into the central volcano transitioning cleanly through 3 prehistoric
## biome layers with dynamic WorldEnvironment atmospheric shifts (zero DOF blur), feral Primal
## encounters, and the final portal directly into Groudon's Worldhearth Shrine!

signal stratum_changed(stratum_index: int, stratum_name: String)
signal feral_primal_encounter_started(battle_context: Dictionary)
signal final_shrine_threshold_reached(shrine_scene_path: String)
signal paradox_apex_encounter_started(species_id: String, battle_context: Dictionary)

const PARADOX_WILD_POOL: Array[Dictionary] = [
	{ "species_id": "great_tusk",   "weight": 32, "min_lv": 62, "max_lv": 66, "location": "Worldhearth Descent" },
	{ "species_id": "brute_bonnet", "weight": 32, "min_lv": 62, "max_lv": 66, "location": "Worldhearth Descent" },
	{ "species_id": "flutter_mane", "weight": 31, "min_lv": 63, "max_lv": 67, "location": "Worldhearth Descent" },
	{ "species_id": "roaring_moon", "weight": 5,  "min_lv": 66, "max_lv": 68, "location": "Cavern Alcove (5% Rare)", "is_rare_alcove": true },
]

const STRATA_CONFIGS: Array[Dictionary] = [
	{
		"name": "STRATUM I · TRIASSIC CANOPY RIM",
		"bg": Color("#18241C"),
		"ambient": Color("#466C48"),
		"sun": Color("#FFD694"),
		"fog": Color("#1E3224"),
		"floor_tint": Color("#567048"),
		"feral_species": "verdalo",
		"feral_level": 58,
	},
	{
		"name": "STRATUM II · JURASSIC OBSIDIAN CAVERNS",
		"bg": Color("#141222"),
		"ambient": Color("#4C3C6A"),
		"sun": Color("#C2A6FF"),
		"fog": Color("#1E1834"),
		"floor_tint": Color("#4A445C"),
		"feral_species": "fulgurops",
		"feral_level": 64,
	},
	{
		"name": "STRATUM III · PRIMORDIAL MAGMA CORE",
		"bg": Color("#240906"),
		"ambient": Color("#7A2812"),
		"sun": Color("#FF7828"),
		"fog": Color("#38100A"),
		"floor_tint": Color("#5E382C"),
		"feral_species": "ashenmaw",
		"feral_level": 70,
	},
]

const FINAL_SHRINE_SCENE: String = "res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn"

var current_stratum: int = 0
var _stratum_floor_mat: StandardMaterial3D = null
var _shrine_gate_glow_mat: StandardMaterial3D = null
var _feral_sprite: Sprite3D = null
var _gouging_fire_apex_sprite: Sprite3D = null
var _gouging_fire_light: OmniLight3D = null
var _voss_sprite: Sprite3D = null
var _vex_sprite: Sprite3D = null
var _descent_grunts: Array[Sprite3D] = []
var _assist_wardens: Array[Sprite3D] = []
var _caldera_lift_gate: Node3D = null
var _caldera_lift_unlocked: bool = false


class CalderaLiftGateController extends Node3D:
	var glow_mat: StandardMaterial3D = null
	var gate_light: OmniLight3D = null
	var is_unlocked: bool = false

	func set_unlocked(unlocked: bool) -> void:
		is_unlocked = unlocked
		if glow_mat != null:
			glow_mat.albedo_color = Color("#63E2FF") if unlocked else Color("#FF5228")
			glow_mat.emission = Color("#48D8FF") if unlocked else Color("#FF3B1A")
			glow_mat.emission_energy_multiplier = 2.8 if unlocked else 1.8
		if is_instance_valid(gate_light):
			gate_light.light_color = Color("#63E2FF") if unlocked else Color("#FF5228")
			gate_light.light_energy = 3.2 if unlocked else 1.8


func _ready() -> void:
	landmark_id = "worldhearth_descent"
	landmark_title = "WORLDHEARTH CALDERA DESCENT"
	landmark_subtitle = "ACT 3 · STRATUM I · TRIASSIC CANOPY RIM"
	super._ready()
	if QuestManager != null:
		current_stratum = clampi(int(QuestManager.get_poi_flag("worldhearth_descent_stratum", 0)), 0, 2)
		if not QuestManager.is_quest_completed("msq_act3_worldhearth_descent"):
			if not QuestManager.is_quest_active("msq_act3_worldhearth_descent"):
				QuestManager.start_quest("msq_act3_worldhearth_descent", false)
	set_stratum(current_stratum, true)


func _get_default_camera_pose() -> Dictionary:
	return { "pos": Vector3(0.0, 6.8, 10.6), "rot": Vector3(-28.0, 0.0, 0.0), "fov": 36.0 }


func _build_landmark_geometry() -> void:
	_stratum_floor_mat = make_px_mat("res://assets/tiles/bw2/ancient_basalt_arena.png", Color("#567048"), Vector3(6.0, 6.0, 1.0), 0.84).duplicate() as StandardMaterial3D
	var cliff_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#342A2C"), Vector3(2.0, 2.5, 1.0), 0.88)
	var magma_mat := make_px_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#FF6A1A"), Vector3(6.0, 6.0, 1.0), 0.25, Color("#FF4610"), 1.75)

	# Stepped Descending Volcanic Strata Ramp & Surrounding Magma Abyss
	add_plane(stage_root, Vector2(36.0, 36.0), Vector3(0.0, -1.8, -4.0), magma_mat)
	for step_i in range(4):
		var sy := 0.8 - float(step_i) * 0.42
		var sz := 4.4 - float(step_i) * 3.1
		add_box(stage_root, Vector3(8.2, 0.65, 3.2), Vector3(0.0, sy, sz), _stratum_floor_mat)

	# Fluted Prehistoric Caldera Ribs & Final Shrine Archway
	for side: float in [-1.0, 1.0]:
		for i in range(4):
			add_cyl(stage_root, 0.55, 1.35, 6.4, 7, Vector3(side * 5.8, 2.2, 3.5 - float(i) * 3.2), cliff_mat)
		add_brazier(stage_root, Vector3(side * 2.8, -0.46, -5.6), Color("#FF7018"), 1.6)

	_shrine_gate_glow_mat = make_px_mat("", Color("#FF5228"), Vector3.ONE, 0.2, Color("#FF3B1A"), 1.8).duplicate() as StandardMaterial3D
	_shrine_gate_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_box(stage_root, Vector3(4.2, 3.4, 0.26), Vector3(0.0, 1.2, -7.2), _shrine_gate_glow_mat, Vector3.ZERO, false)
	var gate_l := add_omni(stage_root, Vector3(0.0, 1.8, -6.4), Color("#FF5228"), 2.2, 9.5)
	var lift_ctrl := CalderaLiftGateController.new()
	lift_ctrl.name = "CalderaLiftGate"
	lift_ctrl.position = Vector3(0.0, 1.2, -7.2)
	lift_ctrl.glow_mat = _shrine_gate_glow_mat
	lift_ctrl.gate_light = gate_l
	lift_ctrl.set_unlocked(GameState != null and bool(GameState.get_flag("worldhearth_caldera_lift_unlocked", false)))
	stage_root.add_child(lift_ctrl)
	_caldera_lift_gate = lift_ctrl

	# Overworld TM Capsule: TM23 Earth Power nestled on the upper caldera stratum terrace!
	spawn_tm_capsule("tm_earth_power", "worldhearth_descent_tm23", Vector3(2.6, 1.12, 4.2))

	# Overworld Relic Chest: Primal Fang on the west upper caldera terrace!
	spawn_relic_chest("primal_fang", "chest_worldhearth_primal_fang", Vector3(-2.6, 1.12, 4.2))

	spawn_player_at(Vector3(0.0, 0.92, 2.2), 3)
	_feral_sprite = spawn_creature_3d("ashenmaw", Vector3(-4.2, 0.0, -2.0), 1.85, false, false, 0.06)

	# Act 3 Descent Push & Warden Assist Staging (visible while syndicate_story_step <= 3):
	# Admin Voss + 6 Syndicate Grunts locking the Caldera Lift + Rival Vex + 3 arriving Wardens!
	_descent_grunts.clear()
	_assist_wardens.clear()
	if SyndicateStoryDirector == null or SyndicateStoryDirector.get_step() <= 3:
		_voss_sprite = spawn_character_3d("admin_voss", Vector3(0.0, 0.25, -4.1), 0, 1.58)
		var grunt_positions: Array[Vector3] = [
			Vector3(-2.35, 0.25, -3.55),
			Vector3(2.35, 0.25, -3.55),
			Vector3(-1.45, 0.48, -2.15),
			Vector3(1.45, 0.48, -2.15),
			Vector3(-2.45, 0.56, -0.75),
			Vector3(2.45, 0.56, -0.75),
		]
		for gp in grunt_positions:
			_descent_grunts.append(spawn_character_3d("syndicate_grunt", gp, 0, 1.44))
		_vex_sprite = spawn_character_3d("vex", Vector3(1.45, 0.92, 2.35), 3, 1.50)

		# Index 0 = Warden Taro, Index 1 = Ashcradle Warden, Index 2 = Fernhollow Warden
		var w_specs := [
			{ "role": "warden_taro", "pos": Vector3(0.0, 1.04, 3.65) },
			{ "role": "ashcradle_warden", "pos": Vector3(-1.75, 1.04, 3.85) },
			{ "role": "fernhollow_warden", "pos": Vector3(1.75, 1.04, 3.85) },
		]
		for ws in w_specs:
			var wsp := spawn_character_3d(str(ws["role"]), ws["pos"] as Vector3, 3, 1.54)
			wsp.visible = false
			_assist_wardens.append(wsp)

	# Static Lv. 74 Ancient Paradox Apex: Gouging Fire on the Worldhearth Magma Ridge!
	add_box(stage_root, Vector3(2.2, 0.45, 2.0), Vector3(3.15, 0.16, -2.55), cliff_mat)
	_gouging_fire_apex_sprite = spawn_creature_3d("gouging_fire", Vector3(3.15, 0.40, -2.55), 2.45, false, true, 0.07)
	_gouging_fire_apex_sprite.name = "StaticApex_GougingFire"
	_gouging_fire_light = add_omni(stage_root, Vector3(3.15, 1.55, -2.35), Color("#FF7424"), 2.3, 6.8)
	refresh_static_apex_spawns()


func refresh_static_apex_spawns() -> void:
	var has_sprite: bool = ChronoRiftManager == null or not ChronoRiftManager.filter_paradox_encounters([{ "species_id": "gouging_fire" }]).is_empty()
	var caught: bool = (GameState != null and GameState.is_static_apex_caught("gouging_fire"))
	var show_apex: bool = has_sprite and not caught
	if is_instance_valid(_gouging_fire_apex_sprite):
		_gouging_fire_apex_sprite.visible = show_apex
	if is_instance_valid(_gouging_fire_light):
		_gouging_fire_light.visible = show_apex


func get_paradox_wild_table() -> Array[Dictionary]:
	var raw_pool: Array[Dictionary] = []
	for e in PARADOX_WILD_POOL:
		raw_pool.append(e.duplicate(true))
	if ChronoRiftManager != null:
		return ChronoRiftManager.filter_paradox_encounters(raw_pool)
	return raw_pool


func roll_paradox_wild_encounter(roll_override: float = -1.0) -> Dictionary:
	## Act 3 / Post-Game Ancient Paradox wild table: Great Tusk, Brute Bonnet, Flutter Mane, & 5% Roaring Moon alcove!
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
		"is_rare_alcove": bool(chosen.get("is_rare_alcove", false)),
		"enemy_species_id": sp,
		"enemy_level": lv,
		"encounter": mon,
		"habitat_id": "basalt_caldera",
		"arena_theme": "basalt_caldera",
		"battle_bgm": "battle_wild",
		"landmark_id": landmark_id,
	}


func trigger_static_apex_encounter(species_id: String = "gouging_fire", do_scene_change: bool = false) -> Dictionary:
	var sp := species_id.strip_edges().to_lower()
	if sp != "gouging_fire":
		return { "ok": false, "reason": "unknown_apex" }
	if ChronoRiftManager != null and ChronoRiftManager.filter_paradox_encounters([{ "species_id": sp }]).is_empty():
		return { "ok": false, "reason": "missing_ported_sprite", "species_id": sp }
	if GameState != null and GameState.is_static_apex_caught(sp):
		return { "ok": false, "reason": "already_caught", "species_id": sp }
	var mon := GameState.create_creature("gouging_fire", 74)
	mon["ability"] = "protosynthesis"
	mon["ability_id"] = "protosynthesis"
	mon["is_ancient_paradox"] = true
	mon["is_alpha"] = true
	mon["moves"] = ["burning_bulwark", "flare_blitz", "dragon_claw", "earthquake"]
	var bctx := {
		"ok": true,
		"mode": "wild",
		"is_legendary": true,
		"is_static_apex": true,
		"is_ancient_paradox": true,
		"can_catch": true,
		"enemy_species_id": "gouging_fire",
		"enemy_level": 74,
		"encounter": mon,
		"habitat_id": "basalt_caldera",
		"arena_theme": "basalt_caldera",
		"battle_bgm": "bgm_battle_legendary_primal",
		"landmark_id": landmark_id,
		"static_location": "Worldhearth Magma Ridge",
	}
	paradox_apex_encounter_started.emit("gouging_fire", bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func set_stratum(stratum_idx: int, instant: bool = false) -> Dictionary:
	## Dynamically shifts WorldEnvironment atmosphere & biome strata lighting with ZERO DOF blur!
	current_stratum = clampi(stratum_idx, 0, STRATA_CONFIGS.size() - 1)
	var cfg: Dictionary = STRATA_CONFIGS[current_stratum]
	if is_instance_valid(world_env) and world_env.environment != null:
		var env := world_env.environment
		if instant or not is_inside_tree():
			env.background_color = cfg["bg"] as Color
			env.ambient_light_color = cfg["ambient"] as Color
			env.fog_light_color = cfg["fog"] as Color
			if is_instance_valid(sun_light):
				sun_light.light_color = cfg["sun"] as Color
		else:
			var tw := create_tween()
			tw.tween_property(env, "background_color", cfg["bg"] as Color, 0.45)
			tw.parallel().tween_property(env, "ambient_light_color", cfg["ambient"] as Color, 0.45)
			tw.parallel().tween_property(env, "fog_light_color", cfg["fog"] as Color, 0.45)
			if is_instance_valid(sun_light):
				tw.parallel().tween_property(sun_light, "light_color", cfg["sun"] as Color, 0.45)
	if _stratum_floor_mat != null:
		_stratum_floor_mat.albedo_color = cfg["floor_tint"] as Color
	landmark_subtitle = "ACT 3 · " + str(cfg["name"])
	var sub_lbl := _hud_layer.find_child("LandmarkHeaderSubtitle", true, false) as Label if is_instance_valid(_hud_layer) else null
	if sub_lbl != null:
		sub_lbl.text = landmark_subtitle
	enforce_zero_dof()
	if QuestManager != null:
		QuestManager.set_poi_flag("worldhearth_descent_stratum", current_stratum)
		QuestManager.set_quest_progress("msq_act3_worldhearth_descent", current_stratum, current_stratum, not instant)
	stratum_changed.emit(current_stratum, str(cfg["name"]))
	return cfg.duplicate(true)


func trigger_feral_primal_encounter() -> Dictionary:
	var cfg: Dictionary = STRATA_CONFIGS[current_stratum]
	var sp := str(cfg["feral_species"])
	var lv := int(cfg["feral_level"])
	var mon := GameState.create_creature(sp, lv)
	mon["is_alpha"] = true
	mon["display_name"] = "Feral Primal " + sp.capitalize()
	var bctx := {
		"mode": "wild",
		"is_legendary": false,
		"is_anomaly_boss": true,
		"can_catch": true,
		"arena_theme": "volcanic_cavern" if current_stratum == 2 else "jurassic_canopy",
		"arena_hazard_preset": "caldera_vents",
		"battle_bgm": "battle_apex_warden",
		"enemy_creature": mon,
		"landmark_id": landmark_id,
		"stratum": current_stratum,
	}
	feral_primal_encounter_started.emit(bctx.duplicate(true))
	return launch_landmark_battle(bctx, false)


func trigger_syndicate_descent_push(options: Dictionary = {}) -> Dictionary:
	if SyndicateStoryDirector == null:
		return { "ok": false, "reason": "no_syndicate_director" }
	return await SyndicateStoryDirector.play_act3_descent_push(self, options)


func trigger_warden_descent_assist(options: Dictionary = {}) -> Dictionary:
	if SyndicateStoryDirector == null:
		return { "ok": false, "reason": "no_syndicate_director" }
	var merged := options.duplicate(true)
	merged["scene_node"] = self
	return await SyndicateStoryDirector.play_warden_descent_assist(
		self,
		_vex_sprite,
		_voss_sprite,
		_descent_grunts,
		_assist_wardens,
		_caldera_lift_gate,
		camera,
		merged
	)


func enter_worldhearth_caldera(do_scene_change: bool = false) -> String:
	var caldera_path := "res://scenes/landmarks/WorldhearthCaldera.tscn"
	if (do_scene_change or perform_scene_change) and is_inside_tree():
		get_tree().change_scene_to_file(caldera_path)
	return caldera_path


func enter_final_legendary_shrine(do_scene_change: bool = false) -> String:
	if QuestManager != null:
		QuestManager.set_poi_flag("worldhearth_shrine_threshold_reached", true)
		QuestManager.complete_quest("msq_act3_worldhearth_descent", true)
	final_shrine_threshold_reached.emit(FINAL_SHRINE_SCENE)
	if (do_scene_change or perform_scene_change) and is_inside_tree():
		get_tree().change_scene_to_file(FINAL_SHRINE_SCENE)
	return FINAL_SHRINE_SCENE
