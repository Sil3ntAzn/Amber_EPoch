class_name HD2DGymArenas
extends RefCounted

## Grand 3-Zone Pokémon-Inspired HD-2D Gym Interiors for all 8 Amber Epoch Apex Trials!
## - Trial #1 (Warden Taro): Uses ApexTrial1Interior's 3-tier Tectonic Quarry boulder puzzle (360x448).
## - Trials #2-#8 (Mirei, Garrick, Soren, Yara, Cael, Orin, Draka): Spacious 3-Zone 384x448 (12.0m x 14.0m)
##   Pokémon Gym halls with smooth scrolling chase camera:
##     Zone 1 (Entrance Lobby, Z: +3.5..+7.0m): Welcome Mat, Twin Trial Statues, Trial Guide Clyde, [R] Reset Pedestal.
##     Zone 2 (Elemental Puzzle Hall, Z: -2.9..+3.5m): Spacious themed arena, 2 staggered Gym Trainers,
##             3 glowing interactive puzzle pedestals & sleek dual-rail Elemental Energy Gate (Z = -2.875m).
##     Zone 3 (Warden's Elevated Sanctum, Z: -7.0..-3.2m): Ceremonial stairs climbing (+0.56m) to the
##             grand elemental Warden Dais at Z = -5.25m beneath monumental north windows/crests!

const PX_TO_M: float = 1.0 / 32.0
const SANCTUM_H: float = 0.56

const TRIAL_PROFILES: Dictionary = {
	"trial_01_taro": {
		"trial_id": "trial_01_taro",
		"title": "TECTONIC QUARRY GYM",
		"subtitle": "WARDEN TARO · ROCK / GROUND",
		"element": "rock",
		"warden_role": "warden_taro",
		"env_preset": "trial_arena",
		"dais_y": 0.74,
		"accent": Color("#E89238"),
	},
	"trial_02_mirei": {
		"trial_id": "trial_02_mirei",
		"title": "SPARKCRAG VOLT CIRCUIT GYM",
		"subtitle": "WARDEN MIREI · ELECTRIC / STEEL",
		"element": "electric",
		"warden_role": "marla",
		"env_preset": "trial_volt",
		"dais_y": SANCTUM_H,
		"accent": Color("#F4C438"),
	},
	"trial_03_garrick": {
		"trial_id": "trial_03_garrick",
		"title": "ASHCRADLE CALDERA FORGE GYM",
		"subtitle": "WARDEN GARRICK · GROUND / FIRE",
		"element": "fire",
		"warden_role": "flint",
		"env_preset": "trial_caldera",
		"dais_y": SANCTUM_H,
		"accent": Color("#F06824"),
	},
	"trial_04_soren": {
		"trial_id": "trial_04_soren",
		"title": "BOGSTILT MIRE BAYOU GYM",
		"subtitle": "WARDEN SOREN · WATER / POISON",
		"element": "poison",
		"warden_role": "rowan",
		"env_preset": "trial_mire",
		"dais_y": SANCTUM_H,
		"accent": Color("#5EE07A"),
	},
	"trial_05_yara": {
		"trial_id": "trial_05_yara",
		"title": "TIDEGLASS LAGOON GYM",
		"subtitle": "WARDEN YARA · WATER / MARINE",
		"element": "water",
		"warden_role": "reef_diver",
		"env_preset": "trial_reef",
		"dais_y": SANCTUM_H,
		"accent": Color("#2CC8F4"),
	},
	"trial_06_cael": {
		"trial_id": "trial_06_cael",
		"title": "FROSTHEARTH GLACIER GYM",
		"subtitle": "WARDEN CAEL · ICE / FROST",
		"element": "ice",
		"warden_role": "ranger",
		"env_preset": "trial_glacier",
		"dais_y": SANCTUM_H,
		"accent": Color("#58D8FF"),
	},
	"trial_07_orin": {
		"trial_id": "trial_07_orin",
		"title": "CYCAD CONSERVATORY GYM",
		"subtitle": "WARDEN ORIN · GRASS / VERDANT",
		"element": "grass",
		"warden_role": "fernhollow_warden",
		"env_preset": "trial_canopy",
		"dais_y": SANCTUM_H,
		"accent": Color("#52D868"),
	},
	"trial_08_draka": {
		"trial_id": "trial_08_draka",
		"title": "DRAKEPERCH APEX VAULT GYM",
		"subtitle": "WARDEN DRAKA · DRAGON / STEEL",
		"element": "dragon",
		"warden_role": "aurora",
		"env_preset": "trial_dragon",
		"dais_y": SANCTUM_H,
		"accent": Color("#F0A82C"),
	},
}


static func get_trial_profile(raw_trial_id: String) -> Dictionary:
	var key := raw_trial_id.strip_edges().to_lower()
	if TRIAL_PROFILES.has(key):
		return (TRIAL_PROFILES[key] as Dictionary).duplicate(true)
	if key.contains("mirei") or key.contains("sparkcrag") or key.contains("02"):
		return (TRIAL_PROFILES["trial_02_mirei"] as Dictionary).duplicate(true)
	if key.contains("garrick") or key.contains("ashcradle") or key.contains("03"):
		return (TRIAL_PROFILES["trial_03_garrick"] as Dictionary).duplicate(true)
	if key.contains("soren") or key.contains("bogstilt") or key.contains("04"):
		return (TRIAL_PROFILES["trial_04_soren"] as Dictionary).duplicate(true)
	if key.contains("yara") or key.contains("tideglass") or key.contains("05"):
		return (TRIAL_PROFILES["trial_05_yara"] as Dictionary).duplicate(true)
	if key.contains("cael") or key.contains("frosthearth") or key.contains("06"):
		return (TRIAL_PROFILES["trial_06_cael"] as Dictionary).duplicate(true)
	if key.contains("orin") or key.contains("cycad") or key.contains("07"):
		return (TRIAL_PROFILES["trial_07_orin"] as Dictionary).duplicate(true)
	if key.contains("draka") or key.contains("drakeperch") or key.contains("08"):
		return (TRIAL_PROFILES["trial_08_draka"] as Dictionary).duplicate(true)
	return (TRIAL_PROFILES["trial_01_taro"] as Dictionary).duplicate(true)


static func is_custom_elemental_gym(raw_trial_id: String) -> bool:
	var prof := get_trial_profile(raw_trial_id)
	return str(prof.get("trial_id", "trial_01_taro")) != "trial_01_taro"


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, segs: int, pos: Vector3, mat: Material, cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _make_brass_mat() -> StandardMaterial3D:
	var m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.82, 0.64, 0.30), Vector3(2.0, 2.0, 1.0), 0.42, true, Color.BLACK, 0.0, false)
	m.metallic = 0.40
	return m


static func _make_copper_mat() -> StandardMaterial3D:
	var m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.80, 0.44, 0.24), Vector3(2.0, 2.0, 1.0), 0.38, true, Color.BLACK, 0.0, false)
	m.metallic = 0.48
	return m


static func _make_window_panel_mat(tex_path: String, glow_col: Color, energy: float = 0.56) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := HD2DEnvironment.load_pixel_tex(tex_path)
	if tex != null:
		mat.albedo_texture = tex
		mat.emission_texture = tex
	mat.albedo_color = Color(0.98, 0.98, 1.0)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.emission_enabled = true
	mat.emission = glow_col
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.22
	return mat


static func _build_spacious_gym_shell(stage: Node3D, wall_mat: Material, dado_mat: Material, trim_mat: Material, fill_col: Color) -> void:
	## 12.0m x 14.0m (X: -6..+6m, Z: -7..+7m) 3-Zone Pokémon Gym outer cathedral walls + crown trim!
	var wall_h := 4.80
	HD2DEnvironment.add_box(stage, Vector3(12.6, wall_h, 0.38), Vector3(0.0, wall_h * 0.5, -7.12), wall_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.38, wall_h, 14.6), Vector3(-6.12, wall_h * 0.5, 0.0), wall_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.38, wall_h, 14.6), Vector3(6.12, wall_h * 0.5, 0.0), wall_mat)
	# Dado + belt molding
	HD2DEnvironment.add_box(stage, Vector3(12.2, 1.06, 0.42), Vector3(0.0, 0.53, -7.06), dado_mat)
	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.14, 0.46), Vector3(0.0, 1.08, -7.04), trim_mat)
	for sx: float in [-6.06, 6.06]:
		HD2DEnvironment.add_box(stage, Vector3(0.42, 1.06, 14.4), Vector3(sx, 0.53, 0.0), dado_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.46, 0.14, 14.4), Vector3(sx, 1.08, 0.0), trim_mat)
	# Balanced overhead fills along Lobby, Puzzle Hall & Sanctum!
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 4.30, 4.60), fill_col, 0.85, 11.5)
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 4.30, 0.20), fill_col, 0.92, 12.0)
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 4.45, -4.80), fill_col, 0.98, 11.5)
	# Illuminated Side-Wall Brass & Elemental Sconces + Cozy Carved Lobby Spectator Benches!
	var sconce_glow := HD2DEnvironment.make_emissive_mat(fill_col, 0.68)
	for side: float in [-1.0, 1.0]:
		for sz_s: float in [-2.60, 0.90, 4.30]:
			HD2DEnvironment.add_box(stage, Vector3(0.14, 0.44, 0.22), Vector3(side * 5.88, 2.38, sz_s), trim_mat, false)
			HD2DEnvironment.add_box(stage, Vector3(0.18, 0.24, 0.16), Vector3(side * 5.78, 2.48, sz_s), sconce_glow, false)
		# Carved stone spectator bench tucked neatly against East & West Lobby walls
		HD2DEnvironment.add_box(stage, Vector3(0.48, 0.36, 1.38), Vector3(side * 5.42, 0.18, 5.65), dado_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.56, 0.08, 1.46), Vector3(side * 5.42, 0.40, 5.65), trim_mat)


static func _build_sanctum_terrace_and_stairs(stage: Node3D, deck_mat: Material, step_mat: Material, trim_mat: Material, ring_mat: Material, glow_col: Color) -> void:
	## Zone 3 Grand Elevated Warden Sanctum (Z: -7.0..-3.55m, Y = +0.56m) + ceremonial steps!
	HD2DEnvironment.add_box(stage, Vector3(11.9, SANCTUM_H + 0.24, 3.60), Vector3(0.0, (SANCTUM_H - 0.24) * 0.5, -5.25), deck_mat)
	HD2DEnvironment.add_box(stage, Vector3(11.9, 0.10, 0.20), Vector3(0.0, SANCTUM_H - 0.03, -3.48), trim_mat)
	# Ceremonial 4-step wide staircase (Z: -3.25m up to -4.05m)
	for si in range(4):
		var sh := SANCTUM_H * (float(si + 1) / 4.0)
		var sz := -3.12 - float(si) * 0.24
		HD2DEnvironment.add_box(stage, Vector3(2.90, sh, 0.28), Vector3(0.0, sh * 0.5, sz), step_mat)
	# Raised Centerpiece Battle Medallion right beneath the Warden at Z = -5.25m (Y = -168px)
	var wp := Vector3(0.0, SANCTUM_H, -5.25)
	_add_cyl(stage, 1.72, 1.84, 0.04, 24, wp + Vector3(0.0, 0.02, 0.0), trim_mat, false)
	_add_cyl(stage, 1.50, 1.50, 0.05, 24, wp + Vector3(0.0, 0.025, 0.0), ring_mat, false)
	_add_cyl(stage, 1.28, 1.28, 0.056, 24, wp + Vector3(0.0, 0.028, 0.0), deck_mat, false)
	HD2DEnvironment.add_omni_glow(stage, wp + Vector3(0.0, 1.65, 0.20), glow_col, 1.40, 6.8)


static func _add_gym_welcome_mat(stage: Node3D, z_pos: float, border_mat: Material, core_mat: Material) -> void:
	HD2DEnvironment.add_box(stage, Vector3(1.80, 0.018, 0.88), Vector3(0.0, 0.009, z_pos), border_mat, false)
	HD2DEnvironment.add_box(stage, Vector3(1.62, 0.024, 0.72), Vector3(0.0, 0.012, z_pos), core_mat, false)


static func _add_entry_statues(stage: Node3D, base_mat: Material, trim_mat: Material, glow_mat: Material, z_pos: float = 5.25) -> void:
	## Classic Pokémon Gym Twin Entrance Statues synced 1:1 with TrialStatueWest/East (±74, +168 -> ±2.3125m, +5.25m)!
	for sx: float in [-2.3125, 2.3125]:
		HD2DEnvironment.add_box(stage, Vector3(0.76, 0.22, 0.76), Vector3(sx, 0.11, z_pos), trim_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.56, 0.66, 0.56), Vector3(sx, 0.54, z_pos), base_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.64, 0.10, 0.64), Vector3(sx, 0.90, z_pos), trim_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.36, 0.44, 0.36), Vector3(sx, 1.16, z_pos), base_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.24, 0.14, 0.06), Vector3(sx, 0.56, z_pos + 0.30), glow_mat, false)


static func _add_framed_banner(stage: Node3D, pos: Vector3, sz: Vector2, tex_path: String, frame_mat: Material, trim_mat: Material, rot_y: float = 0.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y, 0.0)
	stage.add_child(root)
	HD2DEnvironment.add_box(root, Vector3(sz.x + 0.16, sz.y + 0.16, 0.08), Vector3.ZERO, frame_mat)
	HD2DEnvironment.add_box(root, Vector3(sz.x + 0.06, sz.y + 0.06, 0.09), Vector3(0.0, 0.0, 0.005), trim_mat, false)
	HD2DEnvironment.add_quad_screen(root, sz, Vector3(0.0, 0.0, 0.054), HD2DEnvironment.make_framed_poster_mat(tex_path))


static func _add_cutout(stage: Node3D, tex_path: String, pos: Vector3, height_m: float, flip_h: bool = false, shadow_r: float = 0.42) -> Sprite3D:
	var tex := HD2DEnvironment.load_pixel_tex(tex_path)
	if tex == null:
		return null
	var sp := HD2DEnvironment.make_cutout_sprite(tex, height_m, pos, flip_h, true, shadow_r > 0.0, shadow_r)
	stage.add_child(sp)
	return sp


static func build_elemental_gym(stage: Node3D, raw_trial_id: String) -> Array[Dictionary]:
	## Dispatches Trials #2-#8 into 7 spacious 3-Zone (12m x 14m) Pokémon-inspired elemental HD-2D Gyms!
	var anims: Array[Dictionary] = []
	var prof := get_trial_profile(raw_trial_id)
	var tid := str(prof.get("trial_id", "trial_02_mirei"))
	match tid:
		"trial_02_mirei":
			_build_gym_02_volt_circuit(stage, anims)
		"trial_03_garrick":
			_build_gym_03_caldera_forge(stage, anims)
		"trial_04_soren":
			_build_gym_04_mire_bayou(stage, anims)
		"trial_05_yara":
			_build_gym_05_tideglass_lagoon(stage, anims)
		"trial_06_cael":
			_build_gym_06_frosthearth_glacier(stage, anims)
		"trial_07_orin":
			_build_gym_07_cycad_conservatory(stage, anims)
		"trial_08_draka":
			_build_gym_08_apex_dragon_vault(stage, anims)
		_:
			_build_gym_02_volt_circuit(stage, anims)
	_build_interactive_puzzle_props(stage, anims, prof)
	return anims


static func _build_interactive_puzzle_props(stage: Node3D, anims: Array[Dictionary], prof: Dictionary) -> void:
	## 1:1 3D visual bindings for ElementalTrialGym's 3 Spacious Puzzle Switches, Lobby [R] Reset Pedestal,
	## and Sleek Dual-Rail Animated Elemental Energy Gate separating Zone 2 Puzzle Hall from Zone 3 Sanctum!
	var accent: Color = prof.get("accent", Color("#F4B236")) as Color
	var brass := _make_brass_mat()
	var base_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4E5466"), Vector3(2.0, 2.0, 1.0), 0.70, true)

	# 1. Three Spacious Interactive Elemental Puzzle Switch Pedestals (exact 1:1 with SWITCH_POSITIONS!)
	var sw_specs: Array[Array] = [
		["sw_west",   Vector2(-96.0, -4.0)],  # (-3.00m, -0.125m)
		["sw_center", Vector2(0.0, 56.0)],    # ( 0.00m, +1.750m)
		["sw_east",   Vector2(96.0, -4.0)],   # (+3.00m, -0.125m)
	]
	for si in range(sw_specs.size()):
		var sid := str(sw_specs[si][0])
		var p2 := sw_specs[si][1] as Vector2
		var p3 := Vector3(p2.x * PX_TO_M, 0.0, p2.y * PX_TO_M)
		_add_cyl(stage, 0.38, 0.48, 0.22, 8, p3 + Vector3(0.0, 0.11, 0.0), base_stone)
		_add_cyl(stage, 0.30, 0.34, 0.46, 8, p3 + Vector3(0.0, 0.44, 0.0), base_stone)
		_add_cyl(stage, 0.38, 0.34, 0.08, 8, p3 + Vector3(0.0, 0.70, 0.0), brass)
		var orb_mat := StandardMaterial3D.new()
		orb_mat.albedo_color = accent.darkened(0.42)
		orb_mat.emission_enabled = true
		orb_mat.emission = accent
		orb_mat.emission_energy_multiplier = 0.28
		orb_mat.roughness = 0.22
		var orb := _add_cyl(stage, 0.16, 0.22, 0.30, 6, p3 + Vector3(0.0, 0.95, 0.0), orb_mat, false)
		var ol := HD2DEnvironment.add_omni_glow(stage, p3 + Vector3(0.0, 1.08, 0.0), accent, 0.42, 3.0)
		anims.append({ "kind": "bob_node", "node": orb, "base_y": 0.95, "amp": 0.04, "speed": 3.0, "phase": float(si) * 1.1 })
		if stage.has_method("register_elemental_switch_3d"):
			stage.call("register_elemental_switch_3d", sid, orb_mat, ol, accent)

	# 2. Sculpted [R] Reset Puzzle Pedestal in Zone 1 East Lobby (Vector2(128, 160) -> X=+4.00m, Z=+5.00m)
	var rp := Vector3(128.0 * PX_TO_M, 0.0, 160.0 * PX_TO_M)
	HD2DEnvironment.add_box(stage, Vector3(0.62, 0.20, 0.62), rp + Vector3(0.0, 0.10, 0.0), base_stone)
	HD2DEnvironment.add_box(stage, Vector3(0.44, 0.46, 0.44), rp + Vector3(0.0, 0.42, 0.0), base_stone)
	HD2DEnvironment.add_box(stage, Vector3(0.50, 0.08, 0.50), rp + Vector3(0.0, 0.68, 0.0), brass)
	HD2DEnvironment.add_box(stage, Vector3(0.30, 0.10, 0.30), rp + Vector3(0.0, 0.76, 0.0), HD2DEnvironment.make_emissive_mat(Color("#F0B034"), 0.55), false)

	# 3. Sleek Dual-Rail Animated Elemental Energy Gate separating Zone 2 & Zone 3 (Vector2(0, -92) -> Z=-2.875m)
	var bz := -92.0 * PX_TO_M
	for sx: float in [-1.72, 1.72]:
		_add_cyl(stage, 0.20, 0.26, 0.96, 8, Vector3(sx, 0.48, bz), base_stone)
		_add_cyl(stage, 0.25, 0.22, 0.10, 8, Vector3(sx, 0.98, bz), brass)
		_add_cyl(stage, 0.12, 0.12, 0.16, 8, Vector3(sx, 1.10, bz), HD2DEnvironment.make_emissive_mat(accent, 0.64), false)
	var beam_root := Node3D.new()
	beam_root.name = "ElementalBarrierBeam3D"
	beam_root.position = Vector3(0.0, 0.0, bz)
	stage.add_child(beam_root)
	var rail_mat := HD2DEnvironment.make_emissive_mat(accent, 0.66)
	var veil_mat := StandardMaterial3D.new()
	veil_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.24)
	veil_mat.emission_enabled = true
	veil_mat.emission = accent
	veil_mat.emission_energy_multiplier = 0.36
	veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil_mat.roughness = 0.16
	# Two sleek horizontal glowing rails + sheer translucent energy shimmer between them!
	HD2DEnvironment.add_box(beam_root, Vector3(3.26, 0.09, 0.10), Vector3(0.0, 0.34, 0.0), rail_mat, false)
	HD2DEnvironment.add_box(beam_root, Vector3(3.26, 0.09, 0.10), Vector3(0.0, 0.72, 0.0), rail_mat, false)
	HD2DEnvironment.add_box(beam_root, Vector3(3.20, 0.34, 0.05), Vector3(0.0, 0.53, 0.0), veil_mat, false)
	if stage.has_method("register_elemental_barrier_3d"):
		stage.call("register_elemental_barrier_3d", beam_root)


# ==============================================================================
# GYM #2: SPARKCRAG VOLT CIRCUIT GYM (12m x 14m — Warden Mirei · Electric / Steel)
# Inspired by Vermilion / Mauville / Sunyshore Electric Circuit Gyms!
# ==============================================================================

static func _build_gym_02_volt_circuit(stage: Node3D, anims: Array[Dictionary]) -> void:
	var deck_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4E5E7C"), Vector3(6.0, 7.0, 1.0), 0.56, true)
	var steel_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4A5872"), Vector3(5.0, 2.4, 1.0), 0.66, true)
	var dark_steel := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#344058"), Vector3(3.6, 4.0, 1.0), 0.52, true)
	var copper := _make_copper_mat()
	var brass := _make_brass_mat()
	var volt_gold := HD2DEnvironment.make_emissive_mat(Color("#F4B828"), 0.56)
	var volt_cyan := HD2DEnvironment.make_emissive_mat(Color("#22B8E8"), 0.52)
	var warn_amber := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#D89E28"), Vector3(4.0, 1.0, 1.0), 0.60, false)

	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.28, 14.4), Vector3(0.0, -0.14, 0.0), deck_floor)
	_build_spacious_gym_shell(stage, steel_wall, dark_steel, warn_amber, Color("#BCE8FF"))

	# Glowing Sunyshore Circuit Busbars connecting Lobby -> 3 Puzzle Pedestals -> Sanctum Gate!
	HD2DEnvironment.add_box(stage, Vector3(2.60, 0.024, 9.6), Vector3(0.0, 0.012, 1.80), dark_steel, false)
	for bx: float in [-1.18, 1.18]:
		HD2DEnvironment.add_box(stage, Vector3(0.11, 0.032, 9.4), Vector3(bx, 0.016, 1.80), volt_gold, false)
	for bz: float in [-2.40, -0.125, 1.75, 4.20]:
		HD2DEnvironment.add_box(stage, Vector3(9.2, 0.028, 0.10), Vector3(0.0, 0.014, bz), volt_cyan, false)
	for rx: float in [-3.00, 3.00]:
		HD2DEnvironment.add_box(stage, Vector3(0.10, 0.028, 4.2), Vector3(rx, 0.014, -0.30), volt_cyan, false)
	anims.append({ "kind": "pulse_emissive", "mat": volt_gold, "base": 0.52, "amp": 0.16, "speed": 4.2, "phase": 0.0 })
	anims.append({ "kind": "pulse_emissive", "mat": volt_cyan, "base": 0.48, "amp": 0.16, "speed": 3.6, "phase": 1.2 })

	# Zone 3 Elevated Conductor Sanctum & Stairs (Z: -7.0..-3.2m)
	_build_sanctum_terrace_and_stairs(stage, dark_steel, copper, brass, volt_gold, Color("#FFE055"))

	# 6 Towering Copper Tesla Coils lining the spacious outer bays (X = ±5.05m — 100% clear of trainers & switches!)
	for side: float in [-1.0, 1.0]:
		for ci in range(3):
			var cz := -4.65 + float(ci) * 3.85
			var cp := Vector3(side * 5.05, SANCTUM_H if ci == 0 else 0.0, cz)
			HD2DEnvironment.add_box(stage, Vector3(1.06, 0.28, 1.06), cp + Vector3(0.0, 0.14, 0.0), dark_steel)
			_add_cyl(stage, 0.26, 0.34, 1.95, 10, cp + Vector3(0.0, 1.22, 0.0), copper)
			for ry: float in [0.76, 1.24, 1.72]:
				_add_cyl(stage, 0.44, 0.44, 0.09, 12, cp + Vector3(0.0, ry, 0.0), brass)
			var orb := _add_cyl(stage, 0.22, 0.22, 0.32, 10, cp + Vector3(0.0, 2.42, 0.0), volt_cyan if ci % 2 == 0 else volt_gold, false)
			anims.append({ "kind": "bob_node", "node": orb, "base_y": cp.y + 2.42, "amp": 0.06, "speed": 4.4, "phase": float(ci) + side })
			HD2DEnvironment.add_omni_glow(stage, cp + Vector3(0.0, 2.42, 0.0), Color("#46ECFF") if ci % 2 == 0 else Color("#FFD844"), 0.95, 4.4)

	# North Sanctum Wall Reactor & Aurora Storm-Glass Windows (Z = -6.95m)
	var storm_win := _make_window_panel_mat("res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png", Color("#58D8FF"), 0.56)
	for wx: float in [-3.35, 3.35]:
		HD2DEnvironment.add_box(stage, Vector3(2.05, 2.15, 0.16), Vector3(wx, 2.75, -6.96), dark_steel)
		HD2DEnvironment.add_box(stage, Vector3(2.15, 0.12, 0.24), Vector3(wx, 1.66, -6.92), brass)
		HD2DEnvironment.add_quad_screen(stage, Vector2(1.82, 1.88), Vector3(wx, 2.75, -6.86), storm_win)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.65, -5.65), 1.40, 4.2, Vector3(22.0, -8.0 if wx < 0.0 else 8.0, 10.0), Color("#7CE8FF"), 0.10))
	HD2DEnvironment.add_box(stage, Vector3(2.40, 2.25, 0.20), Vector3(0.0, 2.75, -6.95), dark_steel)
	HD2DEnvironment.add_box(stage, Vector3(2.52, 0.12, 0.26), Vector3(0.0, 3.90, -6.92), brass)
	HD2DEnvironment.add_box(stage, Vector3(0.72, 0.72, 0.14), Vector3(0.0, 2.78, -6.82), volt_gold, false, Vector3(0.0, 0.0, 45.0))
	HD2DEnvironment.add_box(stage, Vector3(0.38, 0.38, 0.16), Vector3(0.0, 2.78, -6.79), volt_cyan, false, Vector3(0.0, 0.0, 45.0))
	_add_framed_banner(stage, Vector3(-5.88, 2.45, 0.20), Vector2(1.24, 0.88), "res://assets/interiors/posters/poster_cretaceous_citadel.png", dark_steel, brass, 90.0)
	_add_framed_banner(stage, Vector3(5.88, 2.45, 0.20), Vector2(1.24, 0.88), "res://assets/interiors/guild_arena_plaque.png", dark_steel, brass, -90.0)
	_add_entry_statues(stage, dark_steel, copper, volt_gold, 5.25)
	_add_gym_welcome_mat(stage, 6.45, brass, dark_steel)


# ==============================================================================
# GYM #3: ASHCRADLE CALDERA FORGE GYM (12m x 14m — Warden Garrick · Ground / Fire)
# Inspired by Lavaridge / Cinnabar Volcanic Caldera Forge Gyms!
# ==============================================================================

static func _build_gym_03_caldera_forge(stage: Node3D, anims: Array[Dictionary]) -> void:
	var magma_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#6A524C"), Vector3(5.5, 6.5, 1.0), 0.84, true)
	var basalt_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#5A423E"), Vector3(5.0, 2.4, 1.0), 0.88, true)
	var pillar_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#86685E"), Vector3(2.0, 2.4, 1.0), 0.82, true)
	var lava_lake := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#FF6A20"), Vector3(4.5, 6.8, 1.0), 0.35, false, Color("#E84A12"), 0.78, false)
	var lava_fall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/lava_cascade_flow.png", Color("#FF7824"), Vector3(1.2, 2.4, 1.0), 0.32, false, Color("#E85414"), 0.74, false)
	var brass := _make_brass_mat()
	var ember_glow := HD2DEnvironment.make_emissive_mat(Color("#F0681E"), 0.62)

	# Deep sunken glowing Magma Basin beneath spacious Basalt Lobby, Grand Causeway & Side Forge Terraces!
	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.24, 14.4), Vector3(0.0, -0.44, 0.0), lava_lake, false)
	_build_spacious_gym_shell(stage, basalt_wall, pillar_mat, brass, Color("#FFB87C"))

	HD2DEnvironment.add_box(stage, Vector3(12.0, 0.46, 3.80), Vector3(0.0, -0.23, 5.20), magma_floor)   # Zone 1 Lobby Deck
	HD2DEnvironment.add_box(stage, Vector3(3.40, 0.46, 7.60), Vector3(0.0, -0.23, 0.20), magma_floor)   # Central Basalt Causeway
	HD2DEnvironment.add_box(stage, Vector3(12.0, 0.46, 2.60), Vector3(0.0, -0.23, -0.10), magma_floor)  # Wide Cross-Bridge to West/East Valves & Trainers
	HD2DEnvironment.add_box(stage, Vector3(2.60, 0.46, 6.20), Vector3(-4.60, -0.23, 0.30), magma_floor) # West Forge Gallery
	HD2DEnvironment.add_box(stage, Vector3(2.60, 0.46, 6.20), Vector3(4.60, -0.23, 0.30), magma_floor)  # East Forge Gallery
	for sx: float in [-1.74, 1.74]:
		HD2DEnvironment.add_box(stage, Vector3(0.14, 0.12, 6.40), Vector3(sx, 0.06, 0.20), brass)
	anims.append({ "kind": "pulse_emissive", "mat": lava_lake, "base": 0.72, "amp": 0.18, "speed": 2.4, "phase": 0.0 })

	_build_sanctum_terrace_and_stairs(stage, magma_floor, pillar_mat, brass, ember_glow, Color("#FF8832"))

	# Twin Cascading Lava Falls on North Sanctum Wall + Smoking Crucibles + Roaring Braziers!
	for side: float in [-1.0, 1.0]:
		HD2DEnvironment.add_box(stage, Vector3(1.56, 3.85, 0.24), Vector3(side * 3.30, 2.35, -6.96), pillar_mat)
		HD2DEnvironment.add_quad_screen(stage, Vector2(1.02, 3.60), Vector3(side * 3.30, 2.32, -6.82), lava_fall)
		HD2DEnvironment.add_omni_glow(stage, Vector3(side * 3.30, 2.15, -6.00), Color("#FF7424"), 1.15, 5.2)
		# Smoking Molten Forge Crucibles tucked along outer East/West Forge Balconies
		for cz: float in [-1.95, 2.65]:
			_add_cyl(stage, 0.56, 0.68, 0.82, 12, Vector3(side * 5.15, 0.41, cz), pillar_mat)
			_add_cyl(stage, 0.62, 0.58, 0.10, 12, Vector3(side * 5.15, 0.84, cz), brass)
			_add_cyl(stage, 0.48, 0.48, 0.05, 12, Vector3(side * 5.15, 0.88, cz), lava_lake, false)
			stage.add_child(HD2DEnvironment.build_chimney_smoke_gpu(Vector3(side * 5.15, 1.02, cz), 0.65, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.55, SANCTUM_H, -5.35), 1.02, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.35, 0.0, 3.35), 0.96, true))
		_add_cyl(stage, 0.30, 0.36, 4.10, 8, Vector3(side * 5.10, 2.05 + SANCTUM_H * 0.5, -5.80), pillar_mat)
	_add_framed_banner(stage, Vector3(0.0, 2.85, -6.92), Vector2(1.64, 1.06), "res://assets/interiors/posters/poster_triassic_volcano.png", basalt_wall, brass)
	_add_entry_statues(stage, pillar_mat, brass, ember_glow, 5.25)
	_add_gym_welcome_mat(stage, 6.45, brass, pillar_mat)


# ==============================================================================
# GYM #4: BOGSTILT MIRE BAYOU GYM (12m x 14m — Warden Soren · Water / Poison)
# Inspired by Fuchsia / Pastoria / Virbank Bioluminescent Bayou Boardwalk Gyms!
# ==============================================================================

static func _build_gym_04_mire_bayou(stage: Node3D, anims: Array[Dictionary]) -> void:
	var mire_water := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", Color("#225648"), Vector3(7.5, 8.0, 1.0), 0.24, false, Color("#247458"), 0.50, false)
	var boardwalk := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color("#8C7258"), Vector3(3.2, 6.8, 1.0), 0.88, true)
	var dock_rail := HD2DEnvironment.make_interior_wood_mat(Color("#4E3A28"), Vector3(2.4, 1.6, 1.0))
	var bayou_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#40564D"), Vector3(5.0, 2.4, 1.0), 0.90, true)
	var spore_emerald := HD2DEnvironment.make_emissive_mat(Color("#48E47C"), 0.58)
	var venom_violet := HD2DEnvironment.make_emissive_mat(Color("#A854EE"), 0.58)
	var brass := _make_brass_mat()

	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.24, 14.4), Vector3(0.0, -0.34, 0.0), mire_water, false)
	_build_spacious_gym_shell(stage, bayou_wall, dock_rail, brass, Color("#96F8B8"))
	anims.append({ "kind": "pulse_emissive", "mat": mire_water, "base": 0.46, "amp": 0.14, "speed": 2.2, "phase": 0.0 })

	# Spacious Cypress-Timber Boardwalk Network over the Bioluminescent Marsh!
	HD2DEnvironment.add_box(stage, Vector3(11.8, 0.34, 3.70), Vector3(0.0, -0.17, 5.20), boardwalk)   # Zone 1 Entry Pier
	HD2DEnvironment.add_box(stage, Vector3(3.10, 0.34, 7.60), Vector3(0.0, -0.17, 0.20), boardwalk)   # Center Pier
	HD2DEnvironment.add_box(stage, Vector3(10.6, 0.34, 2.80), Vector3(0.0, -0.17, -0.10), boardwalk)  # Cross-Dock for Switches & Trainers
	HD2DEnvironment.add_box(stage, Vector3(2.40, 0.34, 5.80), Vector3(-4.10, -0.17, 0.40), boardwalk) # West Pier Wing
	HD2DEnvironment.add_box(stage, Vector3(2.40, 0.34, 5.80), Vector3(4.10, -0.17, 0.40), boardwalk)  # East Pier Wing
	# Bioluminescent Spore Lantern Pilings along central pier!
	for pz: float in [-2.20, 0.85, 3.10]:
		for sx: float in [-1.62, 1.62]:
			_add_cyl(stage, 0.11, 0.13, 1.05, 8, Vector3(sx, 0.34, pz), dock_rail)
			var lp := _add_cyl(stage, 0.14, 0.10, 0.22, 8, Vector3(sx, 0.96, pz), spore_emerald if int(absf(pz * 10.0)) % 2 == 0 else venom_violet, false)
			anims.append({ "kind": "bob_node", "node": lp, "base_y": 0.96, "amp": 0.03, "speed": 3.0, "phase": pz + sx })

	_build_sanctum_terrace_and_stairs(stage, boardwalk, dock_rail, brass, venom_violet, Color("#7CF89A"))

	# Bubbling Bayou Alchemy Cauldrons & Marsh Cycad Trees along spacious outer islets!
	for side: float in [-1.0, 1.0]:
		_add_cyl(stage, 0.56, 0.66, 0.64, 12, Vector3(side * 5.15, 0.22, -2.05), dock_rail)
		_add_cyl(stage, 0.60, 0.56, 0.09, 12, Vector3(side * 5.15, 0.56, -2.05), brass)
		_add_cyl(stage, 0.48, 0.48, 0.04, 12, Vector3(side * 5.15, 0.60, -2.05), venom_violet if side < 0.0 else spore_emerald, false)
		HD2DEnvironment.add_omni_glow(stage, Vector3(side * 5.15, 1.02, -2.05), Color("#BA66FF") if side < 0.0 else Color("#58F48C"), 0.95, 4.4)
		stage.add_child(HD2DEnvironment.build_hd2d_tree("cycad", Vector3(side * 5.05, SANCTUM_H, -5.65), 0.94, 1 if side < 0.0 else 2))
		stage.add_child(HD2DEnvironment.build_hd2d_tree("cycad", Vector3(side * 5.20, 0.0, 2.75), 0.86, 3 if side < 0.0 else 4))
		_add_cutout(stage, "res://assets/props/mesozoic_fern.png", Vector3(side * 2.55, SANCTUM_H, -5.25), 0.78, side > 0.0, 0.36)

	var bog_win := _make_window_panel_mat("res://assets/interiors/posters/poster_jurassic_canopy.png", Color("#4CE48A"), 0.50)
	for wx: float in [-3.15, 3.15]:
		HD2DEnvironment.add_box(stage, Vector3(1.96, 2.05, 0.16), Vector3(wx, 2.75, -6.96), dock_rail)
		HD2DEnvironment.add_quad_screen(stage, Vector2(1.74, 1.80), Vector3(wx, 2.75, -6.86), bog_win)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.65, -5.65), 1.40, 4.1, Vector3(22.0, -8.0 if wx < 0.0 else 8.0, 10.0), Color("#6AF0A8"), 0.10))
	_add_framed_banner(stage, Vector3(0.0, 2.85, -6.92), Vector2(1.46, 0.96), "res://assets/interiors/dojo_wall_emblem.png", dock_rail, brass)
	_add_entry_statues(stage, dock_rail, brass, spore_emerald, 5.25)
	_add_gym_welcome_mat(stage, 6.45, brass, dock_rail)


# ==============================================================================
# GYM #5: TIDEGLASS LAGOON GYM (12m x 14m — Warden Yara · Water / Marine)
# Inspired by Cerulean / Sootopolis / Humilau Crystal Lagoon Gyms!
# ==============================================================================

static func _build_gym_05_tideglass_lagoon(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pool_water := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", Color("#2698CC"), Vector3(7.5, 8.2, 1.0), 0.18, false, Color("#24AEE8"), 0.52, false)
	var pearl_marble := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_sky_pillar.png", Color("#D8ECF2"), Vector3(4.5, 5.5, 1.0), 0.62, true)
	var reef_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4C7892"), Vector3(5.0, 2.4, 1.0), 0.78, true)
	var fluted_col := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#C8DCE4"), Vector3(1.8, 2.6, 1.0), 0.68, true)
	var aqua_glow := HD2DEnvironment.make_emissive_mat(Color("#1CC4F4"), 0.48)
	var pearl_gold := _make_brass_mat()

	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.24, 14.4), Vector3(0.0, -0.34, 0.0), pool_water, false)
	_build_spacious_gym_shell(stage, reef_wall, fluted_col, pearl_gold, Color("#B6F6FF"))
	anims.append({ "kind": "pulse_emissive", "mat": pool_water, "base": 0.48, "amp": 0.14, "speed": 2.6, "phase": 0.0 })

	# Raised Coral-Marble Walkways & Sootopolis Stepping Platforms (100% clear of fountains!)
	HD2DEnvironment.add_box(stage, Vector3(11.8, 0.34, 3.70), Vector3(0.0, -0.17, 5.20), pearl_marble)
	HD2DEnvironment.add_box(stage, Vector3(3.20, 0.34, 7.60), Vector3(0.0, -0.17, 0.20), pearl_marble)
	HD2DEnvironment.add_box(stage, Vector3(10.8, 0.34, 2.80), Vector3(0.0, -0.17, -0.10), pearl_marble)
	HD2DEnvironment.add_box(stage, Vector3(2.40, 0.34, 5.40), Vector3(-4.00, -0.17, 0.50), pearl_marble)
	HD2DEnvironment.add_box(stage, Vector3(2.40, 0.34, 5.40), Vector3(4.00, -0.17, 0.50), pearl_marble)
	for sx: float in [-1.64, 1.64]:
		HD2DEnvironment.add_box(stage, Vector3(0.12, 0.08, 6.20), Vector3(sx, 0.04, 0.20), pearl_gold, false)
	_add_cyl(stage, 1.24, 1.30, 0.028, 24, Vector3(0.0, 0.014, 1.75), aqua_glow, false)
	_add_cyl(stage, 1.04, 1.04, 0.034, 24, Vector3(0.0, 0.017, 1.75), pearl_marble, false)

	_build_sanctum_terrace_and_stairs(stage, pearl_marble, fluted_col, pearl_gold, aqua_glow, Color("#6AF4FF"))

	# Twin Crystal Reef Fountains in Open Pool Bays (Z = +2.45m, X = ±2.55m -> Wait: put at X=±5.0m, Z=-2.05m & +2.65m completely clear!)
	for side: float in [-1.0, 1.0]:
		for fz: float in [-2.15, 2.65]:
			_add_cyl(stage, 0.72, 0.84, 0.50, 16, Vector3(side * 5.05, 0.02, fz), pearl_marble)
			_add_cyl(stage, 0.78, 0.74, 0.09, 16, Vector3(side * 5.05, 0.30, fz), pearl_gold)
			_add_cyl(stage, 0.60, 0.60, 0.04, 16, Vector3(side * 5.05, 0.34, fz), pool_water, false)
			var jet := _add_cyl(stage, 0.14, 0.22, 0.82, 10, Vector3(side * 5.05, 0.76, fz), aqua_glow, false)
			anims.append({ "kind": "bob_node", "node": jet, "base_y": 0.76, "amp": 0.05, "speed": 4.2, "phase": side + fz })
		for cz: float in [-5.65, 4.95]:
			_add_cyl(stage, 0.28, 0.34, 4.35, 12, Vector3(side * 5.15, 2.175, cz), fluted_col)
			HD2DEnvironment.add_box(stage, Vector3(0.80, 0.16, 0.80), Vector3(side * 5.15, SANCTUM_H if cz < 0.0 else 0.08, cz), pearl_gold)

	var ocean_win := _make_window_panel_mat("res://assets/interiors/lab_sunset_window.png", Color("#72EEFF"), 0.66)
	for wx: float in [-3.35, 0.0, 3.35]:
		var ww := 2.65 if wx == 0.0 else 2.05
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.22, 2.35, 0.16), Vector3(wx, 2.85, -6.96), fluted_col)
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.30, 0.12, 0.24), Vector3(wx, 1.66, -6.92), pearl_gold)
		HD2DEnvironment.add_quad_screen(stage, Vector2(ww, 2.10), Vector3(wx, 2.85, -6.86), ocean_win)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.75, -5.65), 1.50, 4.3, Vector3(22.0, -10.0 if wx < 0.0 else (10.0 if wx > 0.0 else 0.0), 10.0), Color("#A6F6FF"), 0.11))
	_add_entry_statues(stage, fluted_col, pearl_gold, aqua_glow, 5.25)
	_add_gym_welcome_mat(stage, 6.45, pearl_gold, reef_wall)


# ==============================================================================
# GYM #6: FROSTHEARTH GLACIER GYM (12m x 14m — Warden Cael · Ice / Frost)
# Inspired by Snowpoint / Mahogany / Icirrus Crystal Ice Rink Gyms!
# ==============================================================================

static func _build_gym_06_frosthearth_glacier(stage: Node3D, anims: Array[Dictionary]) -> void:
	var ice_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_permafrost_chasm.png", Color("#A4DCF4"), Vector3(5.5, 6.5, 1.0), 0.18, true)
	var snow_ledge := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_sky_pillar.png", Color("#D4ECF8"), Vector3(4.5, 6.0, 1.0), 0.74, true)
	var glacier_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#5A7A9A"), Vector3(5.0, 2.4, 1.0), 0.72, true)
	var ice_crystal := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/ice_monolith_faceted.png", Color("#98EEFF"), Vector3(1.6, 2.4, 1.0), 0.14, true, Color("#4CC8F4"), 0.38, false)
	var frost_bronze := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_frosted_bronze.png", Color("#A2C4D4"), Vector3(1.5, 2.0, 1.0), 0.42, true)
	var aurora_glow := HD2DEnvironment.make_emissive_mat(Color("#42CCF4"), 0.50)
	var amber_core := HD2DEnvironment.make_emissive_mat(Color("#FFB844"), 0.72)

	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.28, 14.4), Vector3(0.0, -0.14, 0.0), ice_floor)
	_build_spacious_gym_shell(stage, glacier_wall, frost_bronze, ice_crystal, Color("#C4F2FF"))

	# Snow-banked Outer Embankments & Etched Snowflake Skating Rink Floor!
	for sx: float in [-5.15, 5.15]:
		HD2DEnvironment.add_box(stage, Vector3(1.75, 0.20, 13.8), Vector3(sx, 0.10, 0.0), snow_ledge)
		HD2DEnvironment.add_box(stage, Vector3(0.14, 0.26, 13.8), Vector3(sx - signf(sx) * 0.84, 0.13, 0.0), frost_bronze)
	_add_cyl(stage, 1.56, 1.62, 0.026, 6, Vector3(0.0, 0.013, 1.75), aurora_glow, false)
	_add_cyl(stage, 1.34, 1.34, 0.032, 6, Vector3(0.0, 0.016, 1.75), ice_floor, false)
	for ax: float in [-1.18, 1.18]:
		HD2DEnvironment.add_box(stage, Vector3(0.08, 0.028, 9.2), Vector3(ax, 0.014, 1.75), aurora_glow, false)

	_build_sanctum_terrace_and_stairs(stage, snow_ledge, ice_crystal, frost_bronze, aurora_glow, Color("#86F4FF"))

	# 8 Faceted Glacier Monoliths along outer snow banks + Warm Hearth-Amber Lanterns flanking Sanctum!
	for side: float in [-1.0, 1.0]:
		for mi in range(4):
			var mz := -5.40 + float(mi) * 3.35
			var my := SANCTUM_H if mi == 0 else 0.20
			var mh := 2.75 if mi == 0 else (2.25 if mi < 3 else 1.75)
			_add_cyl(stage, 0.18, 0.44, mh, 6, Vector3(side * 5.05, my + mh * 0.5, mz), ice_crystal)
			_add_cyl(stage, 0.10, 0.24, mh * 0.60, 6, Vector3(side * 4.72, my + mh * 0.30, mz + 0.28), ice_crystal)
		_add_cyl(stage, 0.26, 0.34, 0.92, 8, Vector3(side * 2.65, SANCTUM_H + 0.46, -5.25), frost_bronze)
		var ac := _add_cyl(stage, 0.18, 0.22, 0.34, 6, Vector3(side * 2.65, SANCTUM_H + 1.12, -5.25), amber_core, false)
		anims.append({ "kind": "bob_node", "node": ac, "base_y": SANCTUM_H + 1.12, "amp": 0.04, "speed": 2.8, "phase": side })
		HD2DEnvironment.add_omni_glow(stage, Vector3(side * 2.65, SANCTUM_H + 1.25, -5.25), Color("#FFBC52"), 1.05, 4.6)

	var aurora_win := _make_window_panel_mat("res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png", Color("#76F2FF"), 0.72)
	for wx: float in [-3.35, 0.0, 3.35]:
		var ww := 2.75 if wx == 0.0 else 2.05
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.22, 2.40, 0.16), Vector3(wx, 2.85, -6.96), frost_bronze)
		HD2DEnvironment.add_quad_screen(stage, Vector2(ww, 2.15), Vector3(wx, 2.85, -6.86), aurora_win)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.75, -5.65), 1.55, 4.3, Vector3(22.0, -8.0 if wx < 0.0 else (8.0 if wx > 0.0 else 0.0), 10.0), Color("#9CF4FF"), 0.12))
	_add_entry_statues(stage, frost_bronze, ice_crystal, aurora_glow, 5.25)
	_add_gym_welcome_mat(stage, 6.45, frost_bronze, glacier_wall)


# ==============================================================================
# GYM #7: CYCAD CONSERVATORY GYM (12m x 14m — Warden Orin · Grass / Verdant)
# Inspired by Celadon / Fortree / Eterna Sunlit Botanical Conservatory Gyms!
# ==============================================================================

static func _build_gym_07_cycad_conservatory(stage: Node3D, anims: Array[Dictionary]) -> void:
	var garden_grass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color("#649E52"), Vector3(6.5, 7.5, 1.0), 0.90, true)
	var mossy_path := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#A49A82"), Vector3(3.2, 7.2, 1.0), 0.88, true)
	var stone_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#6C7A62"), Vector3(5.0, 2.4, 1.0), 0.88, true)
	var timber := HD2DEnvironment.make_interior_wood_mat(Color("#543A22"), Vector3(2.4, 1.8, 1.0))
	var brass := _make_brass_mat()
	var emerald_glow := HD2DEnvironment.make_emissive_mat(Color("#52E068"), 0.56)
	var sap_glow := HD2DEnvironment.make_emissive_mat(Color("#F4BA38"), 0.62)

	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.28, 14.4), Vector3(0.0, -0.14, 0.0), garden_grass)
	_build_spacious_gym_shell(stage, stone_wall, timber, brass, Color("#DCFFA8"))

	# Spacious Mossy Cobble Conservatory Pathways & Wildflower Garden Beds!
	HD2DEnvironment.add_box(stage, Vector3(2.90, 0.04, 10.6), Vector3(0.0, 0.02, 1.85), mossy_path, false)
	HD2DEnvironment.add_box(stage, Vector3(9.40, 0.04, 2.20), Vector3(0.0, 0.02, -0.10), mossy_path, false)
	HD2DEnvironment.add_box(stage, Vector3(10.8, 0.04, 2.40), Vector3(0.0, 0.02, 5.20), mossy_path, false)
	for side: float in [-1.0, 1.0]:
		stage.add_child(HD2DEnvironment.build_flower_bed(Vector3(side * 2.75, 0.03, 2.65), Vector2(1.90, 1.35)))
		stage.add_child(HD2DEnvironment.build_flower_bed(Vector3(side * 2.75, 0.03, -1.95), Vector2(1.90, 1.25)))

	_build_sanctum_terrace_and_stairs(stage, mossy_path, timber, brass, emerald_glow, Color("#B8FF96"))

	# Towering Prehistoric Cycad Grove along spacious outer perimeter (X = ±5.15m — 100% clear of both Botanist Trainers!)
	for side: float in [-1.0, 1.0]:
		for ti in range(4):
			var tz := -5.45 + float(ti) * 3.45
			var ty := SANCTUM_H if ti == 0 else 0.0
			stage.add_child(HD2DEnvironment.build_hd2d_tree("cycad", Vector3(side * 5.15, ty, tz), 0.90 + float(ti % 2) * 0.10, ti + (4 if side > 0.0 else 0)))
		# Flanking Botanical Sap-Lantern Trellis Posts at Sanctum Stairs & Dais
		for lp: Vector3 in [Vector3(side * 1.95, 0.0, 2.95), Vector3(side * 2.65, SANCTUM_H, -5.25)]:
			_add_cyl(stage, 0.14, 0.18, 1.05, 8, lp + Vector3(0.0, 0.525, 0.0), timber)
			HD2DEnvironment.add_box(stage, Vector3(0.34, 0.08, 0.34), lp + Vector3(0.0, 1.08, 0.0), brass)
			var g_lan := _add_cyl(stage, 0.18, 0.14, 0.26, 8, lp + Vector3(0.0, 1.28, 0.0), sap_glow, false)
			anims.append({ "kind": "bob_node", "node": g_lan, "base_y": lp.y + 1.28, "amp": 0.03, "speed": 2.8, "phase": lp.x + lp.z })

	var glass_mat := _make_window_panel_mat("res://assets/interiors/posters/poster_jurassic_canopy.png", Color("#B6F8A8"), 0.62)
	for wx: float in [-3.35, 0.0, 3.35]:
		var ww := 2.65 if wx == 0.0 else 2.05
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.22, 2.40, 0.16), Vector3(wx, 2.85, -6.96), brass)
		HD2DEnvironment.add_quad_screen(stage, Vector2(ww, 2.15), Vector3(wx, 2.85, -6.86), glass_mat)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.75, -5.65), 1.60, 4.4, Vector3(22.0, -8.0 if wx < 0.0 else (8.0 if wx > 0.0 else 0.0), 10.0), Color("#E4FFA8"), 0.12))
	_add_entry_statues(stage, stone_wall, brass, emerald_glow, 5.25)
	_add_gym_welcome_mat(stage, 6.45, brass, timber)


# ==============================================================================
# GYM #8: DRAKEPERCH APEX VAULT GYM (12m x 14m — Warden Draka · Dragon / Steel)
# Inspired by Blackthorn / Opelucid Monumental Dragon Cathedral Gyms!
# ==============================================================================

static func _build_gym_08_apex_dragon_vault(stage: Node3D, anims: Array[Dictionary]) -> void:
	var vault_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#564E64"), Vector3(6.0, 7.0, 1.0), 0.56, true)
	var gold_inlay := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#D8AA4C"), Vector3(2.8, 6.4, 1.0), 0.44, true)
	var obsidian_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4A4258"), Vector3(5.0, 2.4, 1.0), 0.72, true)
	var basalt_col := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#726682"), Vector3(1.8, 2.6, 1.0), 0.66, true)
	var crimson_carpet := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#98222C"), Vector3(2.0, 6.5, 1.0), 0.86, false)
	var brass := _make_brass_mat()
	var dragon_gold := HD2DEnvironment.make_emissive_mat(Color("#F0A628"), 0.58)
	var dragon_crimson := HD2DEnvironment.make_emissive_mat(Color("#E63830"), 0.58)

	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.28, 14.4), Vector3(0.0, -0.14, 0.0), vault_floor)
	_build_spacious_gym_shell(stage, obsidian_wall, basalt_col, brass, Color("#FFE2A4"))

	# Imperial Crimson-and-Gold Dragon-Scale Promenade through the entire 3-Zone Cathedral!
	HD2DEnvironment.add_box(stage, Vector3(2.65, 0.022, 10.2), Vector3(0.0, 0.011, 1.85), gold_inlay, false)
	HD2DEnvironment.add_box(stage, Vector3(2.15, 0.030, 10.0), Vector3(0.0, 0.015, 1.85), crimson_carpet, false)
	for sx: float in [-1.36, 1.36]:
		HD2DEnvironment.add_box(stage, Vector3(0.08, 0.036, 9.8), Vector3(sx, 0.018, 1.85), dragon_gold, false)
	anims.append({ "kind": "pulse_emissive", "mat": dragon_gold, "base": 0.54, "amp": 0.16, "speed": 3.0, "phase": 0.0 })

	_build_sanctum_terrace_and_stairs(stage, vault_floor, gold_inlay, brass, dragon_gold, Color("#FFC044"))

	# 8 Towering Gilded Dragon-Rib Columns + Blazing Golden-Flame Dragon Braziers along outer Cathedral Aisles!
	for side: float in [-1.0, 1.0]:
		for ci in range(4):
			var cz := -5.45 + float(ci) * 3.45
			var base_y := SANCTUM_H if ci == 0 else 0.0
			_add_cyl(stage, 0.30, 0.36, 4.45, 8, Vector3(side * 5.05, 2.225, cz), basalt_col)
			HD2DEnvironment.add_box(stage, Vector3(0.88, 0.20, 0.88), Vector3(side * 5.05, base_y + 0.10, cz), brass)
			HD2DEnvironment.add_box(stage, Vector3(0.88, 0.20, 0.88), Vector3(side * 5.05, 4.42, cz), brass)
			HD2DEnvironment.add_box(stage, Vector3(0.18, 1.72, 0.24), Vector3(side * 4.35, 3.65, cz), brass, false, Vector3(0.0, 0.0, side * 32.0))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.75, SANCTUM_H, -5.35), 1.08, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.45, 0.0, 3.25), 1.00, true))

	# Monumental North Wall Apex Dragon Crest Relief + Flanking Crimson Banners & Golden Skylight Shafts!
	HD2DEnvironment.add_box(stage, Vector3(2.60, 2.60, 0.22), Vector3(0.0, 2.95, -6.95), basalt_col)
	HD2DEnvironment.add_box(stage, Vector3(2.74, 0.14, 0.28), Vector3(0.0, 4.28, -6.92), brass)
	var crest_ring := _add_cyl(stage, 0.76, 0.76, 0.14, 8, Vector3(0.0, 2.98, -6.82), brass, false)
	crest_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	HD2DEnvironment.add_box(stage, Vector3(0.76, 0.76, 0.16), Vector3(0.0, 2.98, -6.77), dragon_crimson, false, Vector3(0.0, 0.0, 45.0))
	HD2DEnvironment.add_box(stage, Vector3(0.40, 0.40, 0.18), Vector3(0.0, 2.98, -6.74), dragon_gold, false, Vector3(0.0, 0.0, 45.0))
	for side: float in [-1.0, 1.0]:
		HD2DEnvironment.add_box(stage, Vector3(0.92, 2.35, 0.08), Vector3(side * 2.85, 2.92, -6.90), crimson_carpet, false)
		HD2DEnvironment.add_box(stage, Vector3(1.02, 0.10, 0.12), Vector3(side * 2.85, 4.12, -6.88), brass, false)
		HD2DEnvironment.add_box(stage, Vector3(0.94, 0.10, 0.10), Vector3(side * 2.85, 1.74, -6.88), brass, false)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(side * 2.25, 2.95, -5.45), 1.55, 4.5, Vector3(22.0, -10.0 if side < 0.0 else 10.0, 10.0), Color("#FFD278"), 0.12))
	_add_entry_statues(stage, basalt_col, brass, dragon_gold, 5.25)
	_add_gym_welcome_mat(stage, 6.45, brass, crimson_carpet)
