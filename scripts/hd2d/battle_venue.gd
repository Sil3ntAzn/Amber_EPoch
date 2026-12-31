extends RefCounted

# Pick the physical venue before falling back to the route's biome.
const League := preload("res://scripts/hd2d/league_stages.gd")
const GYMS := [
	[],
	["quarry", "triassic_stadium", "AFTERNOON_GOLDEN"],
	["substation", "storm_glass_deck", "EVENING_STORM"],
	["foundry", "volcanic_cavern", "CAVERN_VOLCANIC"],
	["bog", "jurassic_canopy", "NIGHT_CITADEL"],
	["reef", "waterfront_shoreline", "DAYLIGHT_MORNING"],
	["glacier", "storm_glass_deck", "DAYLIGHT_MORNING"],
	["grove", "jurassic_canopy", "CANOPY_DAPPLED"],
	["summit", "epoch_observatory", "AFTERNOON_GOLDEN"],
]

static func choose(ctx: Dictionary, zone: String) -> Array:
	var key := str(ctx.get("league_seat", ""))
	if League.SEATS.has(key):
		var seat: Dictionary = League.SEATS[key]
		return ["league_" + key, seat.theme, seat.light]
	if zone == "basalt_chasm_chrono_rift" or str(ctx.get("return_scene_path", "")).ends_with("/BasaltChasmChronoRift.tscn"):
		return ["rift_heart", "kpg_crater", "NIGHT_ECLIPSE"]
	# Trail fights inherit a museum practice context. Use the actual landmark.
	match str(ctx.get("guardian_trail", "")):
		"mewlebichi": return GYMS[7]
		"tri_epoch_sovereign": return ["grove", "jurassic_canopy", "AFTERNOON_GOLDEN"]
		"fossil_tricore_sovereign": return GYMS[1]
		"regiregi": return ["quarry", "triassic_stadium", "NIGHT_CITADEL"]
		"enraicune": return GYMS[3]
		"zapmolcuno": return GYMS[2]
		"kyodonquaza": return ["caldera", "volcanic_cavern", "EVENING_STORM"]
		"mewdeosect": return ["skyrail", "epoch_observatory", "NIGHT_CITADEL"]
		"paldiatina": return ["summit", "epoch_observatory", "NIGHT_ECLIPSE"]
		"zekyushiram": return GYMS[6]
	if ctx.get("legendary_species_id") == "quetzalquaza":
		return GYMS[8]
	var id := str(ctx.get("trainer_id", ""))
	if ctx.get("is_dojo_training", false) or ctx.get("is_dojo_rematch", false):
		return ["dojo", "triassic_stadium", "AFTERNOON_GOLDEN"]
	var trial := str(ctx.get("trial_id", ""))
	var gym := int(trial.get_slice("_", 1)) if trial.begins_with("trial_") else 0
	if id.begins_with("gym"):
		gym = int(id.substr(3, 1))
	if gym > 0 and gym < GYMS.size():
		return GYMS[gym]
	# A legendary lair or special event can provide its own environment.
	if ctx.has("arena_environment_id") or (ctx.has("arena_theme") and not ctx.get("_inherited_arena_theme",false)) or ctx.get("is_legendary", false):
		return []
	var phase := str(ctx.get("time_phase", TimeOfDayManager.current_phase))
	var light := "NIGHT_CITADEL" if phase == "night" else ("AFTERNOON_GOLDEN" if phase in ["dusk", "evening"] else "DAYLIGHT_MORNING")
	match zone:
		"sparkcrag_city", "amberlink_hub", "splice_port": return ["skyrail", "storm_glass_deck", light]
		"fernhollow", "route_1", "fernwood_canopy", "canopy_basin": return ["grove", "jurassic_canopy", light]
		"tideglass_cove", "tideglass_seaboard", "coral_atoll": return ["reef", "waterfront_shoreline", light]
		"caldera_flats", "ashcradle": return ["caldera", "volcanic_cavern", "CAVERN_VOLCANIC"]
		"frosthearth", "glacial_ridge": return ["glacier", "storm_glass_deck", light]
		"kpg_central_spire", "drakeperch_summit", "drakeperch": return ["summit", "epoch_observatory", light]
		"bogstilt", "siltwater_marshway": return ["bog", "jurassic_canopy", light]
		"basalt_haven", "ochrebasin", "basalt_valley": return ["quarry", "triassic_stadium", light]
	return []


static func dress(root: Node3D, venue: String) -> void:
	if venue.is_empty():
		return
	if venue == "rift_heart":
		_dress_rift(root)
		return
	if venue.begins_with("league_"):
		var key := venue.trim_prefix("league_")
		preload("res://scripts/hd2d/citadel_art.gd").arena(root, key)
		venue = League.SEATS[key].venue
	var bronze := HD2DEnvironment.make_pixel_mat("res://assets/battle/arena_stadium_brick_soft.png", Color("#AD805B"))
	var black := HD2DEnvironment.make_pixel_mat("res://assets/battle/arena_outdoor_cobble_soft.png", Color("#43435C"))
	var gold := HD2DEnvironment.make_emissive_mat(Color("#FFC176"), 1.15)
	var blue := HD2DEnvironment.make_emissive_mat(Color("#46CBED"), 1.1)
	# Dress the rear apron outside the playable ring. The center stays open
	# for multi-target attacks and the trainer behind the far mark.
	for side in [-1.0, 1.0]:
		var base := Vector3(6.1 * side, 0.0, -9.6)
		match venue:
			"substation", "foundry":
				var glow := blue if venue == "substation" else gold
				for i in 3:
					var p := base + Vector3(side * (i - 1) * 1.32, 0, abs(i - 1) * -0.65)
					var h := 2.9 if i == 1 else 2.0
					HD2DEnvironment.add_box(root, Vector3(0.8, h, 0.8), p + Vector3.UP * h * 0.5, black)
					if venue == "substation":
						for n in 4:
							HD2DEnvironment.add_box(root, Vector3(1.0, 0.09, 1.0), p + Vector3.UP * (h - n * 0.36), glow, false)
					else:
						HD2DEnvironment.add_box(root, Vector3(0.44, h * 0.8, 0.08), p + Vector3(0, h * 0.55, 0.41), glow, false)
						HD2DEnvironment.add_box(root, Vector3(1.0, 0.26, 1.0), p + Vector3.UP * h, bronze)
				if venue == "foundry":
					root.add_child(HD2DEnvironment.build_3d_stone_brazier(base * 0.88, 0.82, false))
			"skyrail", "dojo":
				HD2DEnvironment.add_box(root, Vector3(0.6, 3.8, 0.62), base + Vector3.UP * 1.9, bronze)
				HD2DEnvironment.add_box(root, Vector3(0.83, 0.17, 0.86), base + Vector3.UP * 2.6, gold, false)
				if venue == "skyrail":
					root.add_child(HD2DEnvironment.build_3d_streetlamp(base + Vector3(side * 2.1, 0, 1.2)))
				else:
					root.add_child(HD2DEnvironment.build_3d_potted_fern(base + Vector3(side * -1.35, 0, 0), 1.12))
			"glacier", "reef":
				for i in 5:
					var shard := MeshInstance3D.new()
					var prism := CylinderMesh.new()
					prism.radial_segments = 5
					prism.bottom_radius = 0.48
					prism.top_radius = 0.04
					prism.height = (3.25 - abs(i - 2) * 0.85) * (0.54 if venue == "reef" else 1.0)
					shard.mesh = prism
					shard.material_override = blue if venue == "glacier" else (gold if i % 2 else blue)
					shard.rotation.z = (i - 2) * -0.24
					shard.position = base + Vector3((i - 2) * 0.56, prism.height * 0.42, i % 2 * 0.62)
					root.add_child(shard)
			"grove", "bog":
				root.add_child(HD2DEnvironment.build_3d_fern_or_tree(base, true, 0.86))
				root.add_child(HD2DEnvironment.build_3d_fern_or_tree(base + Vector3(side * -2.0, 0, 0.3), false, 0.88))
				if venue == "bog":
					root.add_child(HD2DEnvironment.build_amber_crystal_cluster(base * 0.83, 0.64, false))
			"caldera", "quarry", "summit":
				root.add_child(HD2DEnvironment.build_amber_crystal_cluster(base, 1.02, false))
				if venue != "quarry":
					root.add_child(HD2DEnvironment.build_3d_stone_brazier(base + Vector3(side * 2.0, 0, 0), 1.05, false))
	if venue in ["skyrail", "dojo"]:
		HD2DEnvironment.add_box(root, Vector3(15, 0.48, 1.0), Vector3(0, 3.1, -9.6), black if venue == "skyrail" else bronze)
		HD2DEnvironment.add_box(root, Vector3(15, 0.085, 0.08), Vector3(0, 2.98, -9.08), blue if venue == "skyrail" else gold, false)
	elif venue in ["quarry", "summit", "caldera"]:
		root.add_child(HD2DEnvironment.build_fossil_ribcage_arch(Vector3(0, 0, -10.8), 5.6, 3.5))


static func _rift_material(path: String, tint := Color.WHITE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = HD2DEnvironment.load_pixel_tex(path)
	mat.albedo_color = tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.disable_fog = true
	return mat


static func _dress_rift(root: Node3D) -> void:
	# Continue the chamber's altar across the camera cut into combat.
	var sky := _rift_material(BasaltChasmChronoRift.BG_RIFT_PATH, Color("#ADA2CC"))
	var altar := _rift_material(BasaltChasmChronoRift.ALTAR_RIFT_PATH, Color("#9B90AB"))
	var spire := _rift_material(BasaltChasmChronoRift.MONOLITH_PROP_PATH)
	HD2DEnvironment.add_quad_screen(root, Vector2(28, 15.75), Vector3(0, -2.5, -9.4), sky)
	HD2DEnvironment.add_quad_screen(root, Vector2(14, 14), Vector3(0, 0.063, 0), altar, Vector3(-90, 0, 0))
	for side in [-1.0, 1.0]:
		for i in 3:
			var height := 2.5 + 0.85 * i
			var p := Vector3(side * (4.4 + 1.64 * i), height * 0.5, -7.5 + 0.52 * i)
			if spire.albedo_texture == null:
				break
			var ratio := spire.albedo_texture.get_size().aspect()
			HD2DEnvironment.add_quad_screen(root, Vector2(height * ratio, height), p, spire)
		HD2DEnvironment.add_omni_glow(root, Vector3(side * 4.8, 2.1, -5.8), Color("#B065FF"), 1.4, 5.6)
