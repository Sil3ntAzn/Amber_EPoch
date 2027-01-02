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

const Trail := preload("res://scripts/world/legendary_trail.gd")


static func domain_field(trail: String) -> String:
	match trail:
		"ice": return FieldEffectManager.FIELD_GLACIAL
		"foundry", "crater": return FieldEffectManager.FIELD_VOLCANIC
		"lagoon", "mire": return FieldEffectManager.FIELD_WATER_SURFACE
		"grove": return FieldEffectManager.FIELD_GRASSY
		"turbine", "lab", "rift": return FieldEffectManager.FIELD_GLITCH_LAB
		"ruins", "tower": return FieldEffectManager.FIELD_BASALT_STADIUM
	return FieldEffectManager.FIELD_AMBER_CAVERN


static func observatory_trail(species: String, fallback := "vault") -> String:
	# The dome's receiver can reach Ultra Space without a walking trail.
	match species:
		"nihilego": return "lagoon"
		"buzzwole", "kartana", "jirachi": return "grove"
		"xurkitree": return "turbine"
		"pheromosa", "celesteela", "blacephalon": return "crater"
		"guzzlord", "stakataka": return "ruins"
		"poipole", "naganadel": return "tower"
	return fallback


static func choose(ctx: Dictionary, zone: String) -> Array:
	if ctx.get("is_battle_tower", false) and ctx.get("tower_venue") is Array and ctx.tower_venue.size() == 3:
		return ctx.tower_venue
	var echo_venue := str(ctx.get("echo_id", ""))
	if ctx.has("hive_guard_for"):
		echo_venue = "echo_" + str(ctx.hive_guard_for)
	match echo_venue:
		"echo_old_one_eye": return GYMS[1]
		"echo_norn_emissary": return ["rift_heart", "kpg_crater", "NIGHT_ECLIPSE"]
		"echo_norn_assimilator": return GYMS[2]
		"echo_hierotitan": return ["caldera", "volcanic_cavern", "CAVERN_VOLCANIC"]
		"echo_harridan": return GYMS[8]
	var trip := str(ctx.get("far_key", ""))
	if trip.begins_with("treaty") or trip.begins_with("defence"):
		return ["league_champion", "epoch_observatory", "AFTERNOON_GOLDEN"]
	match trip:
		"knit2": return GYMS[6]
		"stampede2": return GYMS[7]
		"back2": return ["skyrail", "epoch_observatory", "EVENING_STORM"]
	var key := str(ctx.get("league_seat", ""))
	if League.SEATS.has(key):
		var seat: Dictionary = League.SEATS[key]
		return ["league_" + key, seat.theme, seat.light]
	if zone == "obsidian_syndicate_hq" or str(ctx.get("return_scene_path", "")).ends_with("/ObsidianSyndicateHQ.tscn"):
		return ["society_hq", "storm_glass_deck", "NIGHT_CITADEL"]
	if ctx.get("rift_source") == "ultra_rift" or ctx.get("landmark_id") == "worldhearth_observatory":
		var visitor := str(ctx.get("enemy_species_id", ctx.get("legendary_species_id", "")))
		if visitor.is_empty() and ctx.get("enemy_creature") is Dictionary:
			visitor = str(ctx.enemy_creature.get("species_id", ""))
		if visitor == "jirachi" or ChronoRiftManager.is_ultra_beast(visitor):
			return ["domain_" + visitor, "epoch_observatory", "NIGHT_ECLIPSE"]
	var trail := str(ctx.get("domain_trail", ""))
	if Trail.PATHS.has(trail):
		var site := "domain_" + str(ctx.get("canon_domain_species", ""))
		if site == "domain_shadow_lugia":
			return [site, "waterfront_shoreline", "NIGHT_ECLIPSE"]
		if site == "domain_primal_dialga":
			return [site, "epoch_observatory", "EVENING_STORM"]
		if ctx.get("is_ultra_necrozma_boss", false):
			return ["ultra_megalo", "epoch_observatory", "NIGHT_ECLIPSE"]
		match trail:
			"ice", "turbine", "lab": return [site, "storm_glass_deck", "NIGHT_CITADEL"]
			"foundry", "crater": return [site, "volcanic_cavern", "CAVERN_VOLCANIC"]
			"lagoon": return [site, "waterfront_shoreline", "DAYLIGHT_MORNING"]
			"grove", "mire": return [site, "jurassic_canopy", "CANOPY_DAPPLED"]
			_: return [site, "epoch_observatory", "NIGHT_ECLIPSE"]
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
	if ctx.get("legendary_species_id") == "aetherwing":
		return ["summit", "epoch_observatory", "EVENING_STORM"]
	if ctx.get("legendary_species_id") == "quetzalquaza":
		return GYMS[8]
	var id := str(ctx.get("trainer_id", ""))
	if ctx.get("is_dojo_training", false) or ctx.get("is_dojo_rematch", false):
		return ["dojo", "triassic_stadium", "AFTERNOON_GOLDEN"]
	var trial := str(ctx.get("gym_trial_id", ctx.get("trial_id", "")))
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


static func shelf(art: StandardMaterial3D, theme: String, venue: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/arena_shelf.gdshader")
	mat.set_shader_parameter("bed",art.albedo_texture)
	mat.set_shader_parameter("tint",art.albedo_color)
	var mode := 0
	match theme:
		"storm_glass_deck","turbine","lab","ice": mode = 1
		"epoch_observatory","tower","vault": mode = 2
		"volcanic_cavern","kpg_crater","foundry","crater": mode = 3
	var color := Color("6adedf") if mode == 1 else Color("ffbd55")
	if venue == "glacier":color = Color("aceaff")
	if mode == 3:color = Color("ff5021")
	if theme == "kpg_crater":color = Color("cf70ff")
	mat.set_shader_parameter("tracer",color)
	mat.set_shader_parameter("kind",mode)
	return mat


static func border_plants(root: Node3D, venue: String) -> void:
	var patch = preload("res://scripts/expedition/river_gardens.gd").new()
	patch.rng.seed = venue.hash() + 1309
	patch.name = "CycadVerge"
	root.add_child(patch)
	patch.begin()
	var c := Color("81a646") if venue != "bog" else Color("6e9968")
	for i in 245:
		var angle:float = patch.rng.randf_range(-2.84,-.29)
		var r:float = patch.rng.randf_range(.98,1.1)
		var at := Vector3(16.88*cos(angle),0.,9.49*sin(angle))*r
		if absf(at.x)<1.68:continue
		patch.tuft(at,28,c,.52,.41+.2*sin(angle*17.))
		if i%8 == 0:patch.bloom(at,.51,i)
		if i%12 == 0:patch.crown(at,Vector3(.84,.65,.86),c.darkened(.33),160)
	patch.flush()


static func dress(root: Node3D, venue: String) -> void:
	if venue.is_empty():
		return
	if has_own_floor(venue):
		_dress_domain(root, venue)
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


static func has_own_floor(venue: String) -> bool:
	return venue in ["society_hq", "ultra_megalo"] or venue.begins_with("domain_")


static func _dress_domain(root: Node3D, venue: String) -> void:
	var hq := venue == "society_hq"
	var ultra := venue == "ultra_megalo"
	var species := "necrozma" if ultra else venue.trim_prefix("domain_")
	var kind := "lab" if hq else str(Trail.blueprint(species).get("trail", "vault"))
	kind = observatory_trail(species, kind)
	var colors: Array = Trail.PATHS[kind]
	var props: Array = Trail.SCENERY[kind]
	var image := preload("res://scripts/world/legendary_backdrops.gd").for_species(species, ultra)
	var accent := Color("#FFB346") if hq or ultra else Color.from_string(colors[3], Color.WHITE)
	var source := str(image.get("file", "bg_" + str(props[0]) + ".png"))
	var tint: Color = Color("#AE6455") if hq else Color(image.get("tint",Color.WHITE)) * Color("#B2BACB")
	var sky := _rift_material(Trail.ART + source, tint)
	HD2DEnvironment.add_quad_screen(root, Vector2(43,15.5), Vector3(0, 2.55, -11.0), sky)
	var tile := "res://assets/tiles/bw2/" + str(colors[0]) + ".png"
	var ground := _rift_material(tile, Color.from_string(colors[2], Color.WHITE).lerp(Color("#7085A6"),0.52))
	ground.albedo_color = ground.albedo_color.darkened(0.26)
	ground.uv1_triplanar = true
	ground.uv1_scale = Vector3(0.30,0.30,0.30)
	HD2DEnvironment.add_box(root,Vector3(84,0.32,72),Vector3(0,-0.16,25.5),shelf(ground,kind,venue),false)
	var fallback := {
		"ice":"glacial_grotto", "turbine":"power_plant", "lab":"p2_lab", "foundry":"ancient_foundry",
		"grove":"ilex_forest", "mire":"scarlet_bog", "tower":"sky_pillar", "cave":"reflection_cave",
		"vault":"regi_steel", "caldera":"area_zero", "ruins":"burned_tower", "lagoon":"whirl_islands",
		"crater":"terra_cave", "rift":"distortion_world",
	}
	var disc := "altar_" + str(fallback[kind]) + ".png"
	if not hq:
		disc = preload("res://scripts/world/legendary_backdrops.gd").FLOOR_ART.get(species,disc)
	var form = null
	if not hq:
		form = preload("res://scripts/world/legendary_landform.gd").new(species, accent)
		form.battle_floor(root)
	var seal := _rift_material(Trail.ART + disc, Color("#777D95") if ultra else Color("#9194AB"))
	HD2DEnvironment.add_quad_screen(root, Vector2(17,17) if hq else Vector2(10,10),Vector3(0,0.03,0),seal,Vector3(-90,0,0))
	var rim := _rift_material("res://assets/tiles/bw2/stone_ruin_bw2.png",accent)
	var stone := _rift_material("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#685D77"))
	var built := kind in ["lab","turbine","foundry","tower","vault"]
	if built:
		for n in 3:
			HD2DEnvironment.add_box(root, Vector3(38,0.19,0.5), Vector3(0,0.09+n*0.18,-8-n*0.45), stone)
		HD2DEnvironment.add_box(root,Vector3(38,0.036,0.05),Vector3(0,0.41,-8.18),rim,false)
	for side: float in [-1.0,1.0]:
		for i in 3:
			var art := str(props[1+i%2])
			if species == "necrozma":
				art = "marble_pillar" if i != 1 else "prism_shard_beam"
			elif kind == "lagoon":
				art = "glacial_iceberg" if i != 1 else "psychic_rock_shard"
			elif kind == "tower":
				art = "sky_pillar_col" if i != 1 else "sky_dragon_balustrade"
			if form != null and i == 0 and side * (form.road[2].x+form.road[2].y) < 0:
				art = form.landmark
			var prop := _rift_material(Trail.ART + "prop_" + art + ".png", Color("#D1D2E0"))
			var height := (3.2 if built else 2.3) * (0.58 if i == 1 else 1.0)
			var pos := Vector3(side * (4.1+2.45*i), 0.0, -7.5+0.4*i)
			if form != null:
				var edge: Vector3 = form.road[2+i]
				pos.x += (edge.x + edge.y) * 0.42
				pos.z -= 0.42 * (edge.y-edge.x-3.0) * side
			if built:
				HD2DEnvironment.add_box(root, Vector3(1.48,0.36,1.5),pos+Vector3.UP*0.18,stone)
				HD2DEnvironment.add_box(root, Vector3(1.51,0.048,1.53),pos+Vector3.UP*0.23,rim,false)
				pos.y = 0.36
			var width := height * prop.albedo_texture.get_size().aspect()
			HD2DEnvironment.add_quad_screen(root,Vector2(width,height),pos+Vector3.UP*height*0.5,prop)
		if built:
			for i in 9:
				var line := Vector3(side*6.8,0.012,-5.6+i*1.42)
				HD2DEnvironment.add_box(root,Vector3(0.068,0.01,1.02),line,rim,false)
