class_name WorldhearthDescent
extends LandmarkStageBase

## Act 3 — The Great Caldera Descent (res://scenes/landmarks/WorldhearthDescent.tscn).
## Multi-strata descent into the central volcano transitioning cleanly through 3 prehistoric
## biome layers with dynamic WorldEnvironment atmospheric shifts (zero DOF blur), feral Primal
## encounters, and the final portal directly into Groudon's Caldera Shrine!

signal stratum_changed(stratum_index: int, stratum_name: String)
signal feral_primal_encounter_started(battle_context: Dictionary)
signal final_shrine_threshold_reached(shrine_scene_path: String)
signal paradox_apex_encounter_started(species_id: String, battle_context: Dictionary)

const PARADOX_WILD_POOL: Array[Dictionary] = [
	{ "species_id": "great_tusk",   "weight": 32, "min_lv": 62, "max_lv": 66, "location": "Caldera Descent" },
	{ "species_id": "brute_bonnet", "weight": 32, "min_lv": 62, "max_lv": 66, "location": "Caldera Descent" },
	{ "species_id": "flutter_mane", "weight": 31, "min_lv": 63, "max_lv": 67, "location": "Caldera Descent" },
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
	var rim_mat: StandardMaterial3D = null
	var locked_tex: Texture2D = null
	var unlocked_tex: Texture2D = null
	var gate_light: OmniLight3D = null
	var is_unlocked: bool = false

	func set_unlocked(unlocked: bool) -> void:
		is_unlocked = unlocked
		if glow_mat != null:
			var tex := unlocked_tex if unlocked else locked_tex
			if tex != null:
				glow_mat.albedo_texture = tex
				glow_mat.albedo_color = Color.WHITE
				glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				glow_mat.emission_enabled = false
			else:
				glow_mat.albedo_color = Color("#63E2FF") if unlocked else Color("#C83B18")
				glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if rim_mat != null:
			rim_mat.albedo_color = Color("#7AEFFF") if unlocked else Color("#E87432")
			rim_mat.emission = Color("#48D8FF") if unlocked else Color("#FF6420")
			rim_mat.emission_energy_multiplier = 2.0 if unlocked else 1.25
		if is_instance_valid(gate_light):
			gate_light.light_color = Color("#63E2FF") if unlocked else Color("#FF6424")
			gate_light.light_energy = 2.8 if unlocked else 1.55


func _ready() -> void:
	landmark_id = "worldhearth_descent"
	landmark_title = "GREAT CALDERA DESCENT"
	landmark_subtitle = "STRATUM I · TRIASSIC CANOPY RIM"
	super._ready()
	if QuestManager != null:
		current_stratum = clampi(int(QuestManager.get_poi_flag("worldhearth_descent_stratum", 0)), 0, 2)
		if not QuestManager.is_quest_completed("msq_act3_worldhearth_descent"):
			if not QuestManager.is_quest_active("msq_act3_worldhearth_descent"):
				QuestManager.start_quest("msq_act3_worldhearth_descent", false)
	set_stratum(current_stratum, true)
	_refresh_descent_hint_bar()


func _refresh_descent_hint_bar() -> void:
	var lift_open := GameState != null and bool(GameState.get_flag("worldhearth_caldera_lift_unlocked", false))
	if lift_open:
		add_action_hint_bar("[E] RIDE CALDERA LIFT  ·  [G] GROUDON SHRINE  ·  [F] GOUGING FIRE  ·  [T] LOOT  ·  [ESC] EXIT")
	elif current_stratum < 2:
		add_action_hint_bar("[E] DESCEND STRATUM (%d/3)  ·  [F] GOUGING FIRE  ·  [T] LOOT  ·  [ESC] EXIT" % (current_stratum + 1))
	elif not get_undefeated_raid_grunt_ids().is_empty():
		add_action_hint_bar("[E] BATTLE VANGUARD GRUNTS  ·  [F] GOUGING FIRE  ·  [T] LOOT  ·  [ESC] EXIT")
	else:
		add_action_hint_bar("[E] BREAK WATTS BLOCKADE  ·  [G] GROUDON SHRINE  ·  [F] GOUGING FIRE  ·  [ESC] EXIT")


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

	# Carved Dark-Basalt Caldera Lift Archway + Vertical Magma-Gradient Portal Field
	var arch_stone_mat := make_px_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#262028"), Vector3(1.5, 2.2, 1.0), 0.90)
	var arch_lintel_mat := make_px_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#2E2630"), Vector3(3.0, 1.0, 1.0), 0.88)
	var arch_bronze_mat := make_pixel_preset_mat("bronze_riveted_band", Color("#9E744A"), Vector3(2.0, 1.0, 1.0), true)
	var arch_rim_mat := make_px_mat("", Color("#E87432"), Vector3.ONE, 0.4, Color("#FF6420"), 1.25).duplicate() as StandardMaterial3D
	arch_rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Flanking dark basalt archway jambs, plinths, and stepped lintel cap
	for side: float in [-1.0, 1.0]:
		add_box(stage_root, Vector3(0.92, 0.42, 0.96), Vector3(side * 2.18, -0.34, -7.2), arch_stone_mat)
		add_box(stage_root, Vector3(0.72, 3.25, 0.78), Vector3(side * 2.18, 1.38, -7.2), arch_stone_mat)
		add_box(stage_root, Vector3(0.84, 0.24, 0.88), Vector3(side * 2.18, 2.74, -7.2), arch_bronze_mat)
		# Subtle warm inner rim-lighting strips framing the recessed lift opening
		add_box(stage_root, Vector3(0.10, 3.05, 0.14), Vector3(side * 1.78, 1.32, -7.08), arch_rim_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(5.35, 0.62, 0.96), Vector3(0.0, 3.16, -7.2), arch_lintel_mat)
	add_box(stage_root, Vector3(3.60, 0.34, 0.78), Vector3(0.0, 3.60, -7.2), arch_stone_mat)
	add_box(stage_root, Vector3(3.66, 0.10, 0.14), Vector3(0.0, 2.82, -7.08), arch_rim_mat, Vector3.ZERO, false)
	add_box(stage_root, Vector3(0.78, 0.46, 0.22), Vector3(0.0, 3.16, -6.70), arch_bronze_mat)

	var locked_portal_tex := _build_caldera_portal_gradient_texture(false)
	var unlocked_portal_tex := _build_caldera_portal_gradient_texture(true)
	_shrine_gate_glow_mat = StandardMaterial3D.new()
	_shrine_gate_glow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_shrine_gate_glow_mat.albedo_texture = locked_portal_tex
	_shrine_gate_glow_mat.albedo_color = Color.WHITE
	_shrine_gate_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shrine_gate_glow_mat.emission_enabled = false
	add_box(stage_root, Vector3(3.54, 3.06, 0.22), Vector3(0.0, 1.32, -7.26), _shrine_gate_glow_mat, Vector3.ZERO, false)
	var gate_l := add_omni(stage_root, Vector3(0.0, 1.55, -6.4), Color("#FF6424"), 1.55, 8.8)
	var lift_ctrl := CalderaLiftGateController.new()
	lift_ctrl.name = "CalderaLiftGate"
	lift_ctrl.position = Vector3(0.0, 1.32, -7.26)
	lift_ctrl.glow_mat = _shrine_gate_glow_mat
	lift_ctrl.rim_mat = arch_rim_mat
	lift_ctrl.locked_tex = locked_portal_tex
	lift_ctrl.unlocked_tex = unlocked_portal_tex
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
	# Engineer Watts + 6 Society Grunts locking the Caldera Lift + Rival Rory + 3 arriving Wardens!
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
		if _descent_grunts.size() >= 6:
			register_battleable_raid_grunt("grunt_descent_vanguard_a", _descent_grunts[4])
			register_battleable_raid_grunt("grunt_descent_vanguard_b", _descent_grunts[5])
			register_battleable_raid_grunt("grunt_descent_perimeter", _descent_grunts[2])
		_vex_sprite = spawn_character_3d("vex", Vector3(1.45, 0.92, 2.35), 3, 1.50)

		# Index 0 = Warden Monty, Index 1 = Kilnwick Warden, Index 2 = Fernhollow Warden
		var w_specs := [
			{ "role": "warden_taro", "pos": Vector3(0.0, 1.04, 3.65) },
			{ "role": "ashcradle_warden", "pos": Vector3(-1.75, 1.04, 3.85) },
			{ "role": "fernhollow_warden", "pos": Vector3(1.75, 1.04, 3.85) },
		]
		for ws in w_specs:
			var wsp := spawn_character_3d(str(ws["role"]), ws["pos"] as Vector3, 3, 1.54)
			wsp.visible = false
			_assist_wardens.append(wsp)

	# Static Lv. 74 Ancient Paradox Apex: Gouging Fire on the Caldera Magma Ridge!
	add_box(stage_root, Vector3(2.2, 0.45, 2.0), Vector3(3.80, 0.16, -2.55), cliff_mat)
	_gouging_fire_apex_sprite = spawn_creature_3d("gouging_fire", Vector3(3.80, 0.40, -2.55), 2.45, false, true, 0.07)
	_gouging_fire_apex_sprite.name = "StaticApex_GougingFire"
	_gouging_fire_light = add_omni(stage_root, Vector3(3.80, 1.55, -2.35), Color("#FF7424"), 2.3, 6.8)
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
		"static_location": "Caldera Magma Ridge",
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
	landmark_subtitle = sanitize_diegetic_subtitle(str(cfg["name"]))
	var sub_lbl := _hud_layer.find_child("LandmarkHeaderSubtitle", true, false) as Label if is_instance_valid(_hud_layer) else null
	if sub_lbl != null:
		sub_lbl.text = landmark_subtitle
	enforce_zero_dof()
	if QuestManager != null:
		QuestManager.set_poi_flag("worldhearth_descent_stratum", current_stratum)
		QuestManager.set_quest_progress("msq_act3_worldhearth_descent", current_stratum, current_stratum, not instant)
	stratum_changed.emit(current_stratum, str(cfg["name"]))
	return cfg.duplicate(true)


func trigger_feral_primal_encounter(do_scene_change: bool = false) -> Dictionary:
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
	return launch_landmark_battle(bctx, do_scene_change)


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
	if QuestManager != null and GameState.get_flag("worldhearth_caldera_lift_unlocked", false):
		QuestManager.complete_quest("msq_act3_worldhearth_descent", true)
	var caldera_path := "res://scenes/landmarks/WorldhearthCaldera.tscn"
	if (do_scene_change or perform_scene_change) and is_inside_tree():
		get_tree().change_scene_to_file(caldera_path)
	return caldera_path


func enter_final_legendary_shrine(do_scene_change: bool = false) -> String:
	if QuestManager != null:
		QuestManager.set_poi_flag("worldhearth_shrine_threshold_reached", true)
	final_shrine_threshold_reached.emit(FINAL_SHRINE_SCENE)
	if (do_scene_change or perform_scene_change) and is_inside_tree():
		get_tree().change_scene_to_file(FINAL_SHRINE_SCENE)
	return FINAL_SHRINE_SCENE


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		super._unhandled_input(event)
		return
	if input_locked or is_instance_valid(_modal_layer):
		return
	if SyndicateStoryDirector != null and SyndicateStoryDirector.is_playing():
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		return_to_overworld_zone("res://scenes/overworld/geyserwind_hall.tscn")
		return
	var live_sc := perform_scene_change or is_live_standalone_scene()
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_G:
			get_viewport().set_input_as_handled()
			if not bool(GameState.get_flag("worldhearth_caldera_lift_unlocked", false)) and (current_stratum < 2 or not get_undefeated_raid_grunt_ids().is_empty()):
				show_bronze_dialogue("CALDERA DESCENT", "SHRINE SEALED", "Reach the third stratum and clear the vanguard to open the shrine path.")
				return
			enter_final_legendary_shrine(live_sc)
			return
		elif kc == KEY_F:
			get_viewport().set_input_as_handled()
			var gfres := trigger_static_apex_encounter("gouging_fire", live_sc)
			if not bool(gfres.get("ok", false)):
				show_bronze_dialogue("MAGMA RIDGE", "[QUIET CRATER]", "The Ancient Paradox Gouging Fire has already been registered in your Paleodex.")
			return
		elif kc == KEY_T:
			get_viewport().set_input_as_handled()
			if is_instance_valid(tm_capsule) and not tm_capsule.is_collected:
				tm_capsule.collect(true)
			elif is_instance_valid(relic_chest) and not relic_chest.is_collected:
				relic_chest.collect(true)
			else:
				show_bronze_dialogue("CALDERA DESCENT", "[TREASURE CLEARED]", "Both TM23 Earth Power and the Primal Fang Relic Chest have been collected.")
			return
	var is_interact := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact")) or (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_E)
	if is_interact:
		get_viewport().set_input_as_handled()
		var lift_open := GameState != null and bool(GameState.get_flag("worldhearth_caldera_lift_unlocked", false))
		if lift_open:
			enter_worldhearth_caldera(live_sc)
			return
		if current_stratum < 2:
			set_stratum(current_stratum + 1, DisplayServer.get_name() == "headless")
			_refresh_descent_hint_bar()
			return
		if not get_undefeated_raid_grunt_ids().is_empty():
			challenge_raid_grunt("", live_sc)
			_refresh_descent_hint_bar()
			return
		await trigger_warden_descent_assist({ "fast_mode": DisplayServer.get_name() == "headless" })
		_refresh_descent_hint_bar()


static func _build_caldera_portal_gradient_texture(unlocked: bool) -> ImageTexture:
	## Generates a crisp 32x32 Bayer-dithered vertical magma (locked) or rift-cyan (unlocked)
	## pixel-art gradient with subtle dark basalt inner vignette and warm edge rim-lighting.
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var bands: Array[Color] = []
	if unlocked:
		bands = [
			Color("#0C1628"),
			Color("#132D52"),
			Color("#1D5A8A"),
			Color("#3298C8"),
			Color("#68E0FF"),
			Color("#C6FAFF"),
		]
	else:
		bands = [
			Color("#14070B"),
			Color("#2B0D11"),
			Color("#521712"),
			Color("#8E2A14"),
			Color("#D45218"),
			Color("#FF8E28"),
		]
	var rim_col := Color("#74EEFF") if unlocked else Color("#E8742E")
	var bayer: Array[int] = [0, 2, 3, 1]
	var max_idx := bands.size() - 1
	for y in range(32):
		# Vertical gradient: dark crimson-obsidian at top (y=0) fading to molten magma at floor (y=31)
		var t := pow(float(y) / 31.0, 1.12) * float(max_idx)
		var base_i := clampi(int(floor(t)), 0, max_idx - 1)
		var frac := t - float(base_i)
		for x in range(32):
			var d_thresh := (float(bayer[(y & 1) * 2 + (x & 1)]) + 0.5) / 4.0
			var idx := mini(max_idx, base_i + (1 if frac > d_thresh else 0))
			var col := bands[idx]
			# Subtle recessed archway shadow at extreme outer border + warm inner rim edge
			if x == 0 or x == 31 or y == 0:
				col = col.darkened(0.45)
			elif x == 1 or x == 30 or y == 1:
				col = col.lerp(rim_col, 0.34)
			elif ((x + y) % 8 == 0) and y > 6 and y < 28:
				col = col.lightened(0.06)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
