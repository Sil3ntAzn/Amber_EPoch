class_name HD2DGymArenas
extends RefCounted

## Grand 15m x 17m (480x544) Pokémon-Caliber Distinct HD-2D Gym Interiors for all 8 Amber Epoch Warden Trials!
## NO TWO GYMS SHARE THE SAME FLOORPLAN, ARCHITECTURE, OR PUZZLE MECHANIC:
##  - Gym #1 (Warden Monty · Rock/Ground): 3-Tier Tectonic Quarry push-boulder & rising bridge gym (apex_trial_1.gd).
##  - Gym #2 (Warden Winnie · Electric/Steel): Mauville/Sunyshore 3-Chamber Copper Laser-Gate Labyrinth!
##  - Gym #3 (Warden Hector · Ground/Fire): Lavaridge/Cinnabar Volcanic Magma-Sea Island & Iron Drawbridge Forge!
##  - Gym #4 (Warden Agatha · Water/Poison): Fuchsia/Virbank Asymmetrical Winding Cypress Stilt-Boardwalk Bayou!
##  - Gym #5 (Warden Marina · Water/Marine): Sootopolis/Humilau Crystal Turquoise Lagoon with Rising Pearl Bridges!
##  - Gym #6 (Warden Ingrid · Ice/Frost): Snowpoint/Mahogany TRUE Sliding-Ice Skating Rink with Snow-Boulder Bumpers!
##  - Gym #7 (Warden Basil · Grass/Verdant): Celadon/Eterna Sunlit Glasshouse Living Hedge Labyrinth!
##  - Gym #8 (Warden Ramona · Dragon/Steel): Blackthorn/Opelucid Split-Wing Obsidian Cathedral with Epoch Warp Pads!

const PX_TO_M: float = 1.0 / 32.0
const SANCTUM_H: float = 0.56
const GYM_W_M: float = 15.0  # X: -7.5 .. +7.5m (480px)
const GYM_H_M: float = 17.0  # Z: -8.5 .. +8.5m (544px)

const TRIAL_PROFILES: Dictionary = {
	"trial_01_taro": {
		"trial_id": "trial_01_taro",
		"title": "TECTONIC QUARRY GYM",
		"subtitle": "WARDEN MONTY · ROCK / GROUND",
		"element": "rock",
		"warden_role": "warden_taro",
		"env_preset": "trial_arena",
		"dais_y": 0.74,
		"accent": Color("#E89238"),
	},
	"trial_02_mirei": {
		"trial_id": "trial_02_mirei",
		"title": "FERNHOLLOW VOLT GYM",
		"subtitle": "WARDEN WINNIE · ELECTRIC / STEEL",
		"element": "electric",
		"warden_role": "warden_mirei",
		"env_preset": "trial_volt",
		"dais_y": SANCTUM_H,
		"accent": Color("#F4C438"),
	},
	"trial_03_garrick": {
		"trial_id": "trial_03_garrick",
		"title": "KILNWICK CALDERA FORGE GYM",
		"subtitle": "WARDEN HECTOR · GROUND / FIRE",
		"element": "fire",
		"warden_role": "warden_garrick",
		"env_preset": "trial_caldera",
		"dais_y": SANCTUM_H,
		"accent": Color("#F06824"),
	},
	"trial_04_soren": {
		"trial_id": "trial_04_soren",
		"title": "BOGSTILT MIRE BAYOU GYM",
		"subtitle": "WARDEN AGATHA · WATER / POISON",
		"element": "poison",
		"warden_role": "warden_soren",
		"env_preset": "trial_mire",
		"dais_y": SANCTUM_H,
		"accent": Color("#5EE07A"),
	},
	"trial_05_yara": {
		"trial_id": "trial_05_yara",
		"title": "NAUTILUS LAGOON GYM",
		"subtitle": "WARDEN MARINA · WATER / MARINE",
		"element": "water",
		"warden_role": "warden_yara",
		"env_preset": "trial_reef",
		"dais_y": SANCTUM_H,
		"accent": Color("#2CC8F4"),
	},
	"trial_06_cael": {
		"trial_id": "trial_06_cael",
		"title": "WHITECAP VILLAGE GLACIER GYM",
		"subtitle": "WARDEN INGRID · ICE / FROST",
		"element": "ice",
		"warden_role": "warden_cael",
		"env_preset": "trial_glacier",
		"dais_y": SANCTUM_H,
		"accent": Color("#58D8FF"),
	},
	"trial_07_orin": {
		"trial_id": "trial_07_orin",
		"title": "CYCAD CONSERVATORY GYM",
		"subtitle": "WARDEN BASIL · GRASS / VERDANT",
		"element": "grass",
		"warden_role": "warden_orin",
		"env_preset": "trial_canopy",
		"dais_y": SANCTUM_H,
		"accent": Color("#52D868"),
	},
	"trial_08_draka": {
		"trial_id": "trial_08_draka",
		"title": "PTEROS PEAK APEX VAULT GYM",
		"subtitle": "WARDEN RAMONA · DRAGON / STEEL",
		"element": "dragon",
		"warden_role": "warden_draka",
		"env_preset": "trial_dragon",
		"dais_y": SANCTUM_H,
		"accent": Color("#F0A82C"),
	},
}


static func get_trial_profile(raw_trial_id: String) -> Dictionary:
	var key := raw_trial_id.strip_edges().to_lower()
	if TRIAL_PROFILES.has(key):
		return (TRIAL_PROFILES[key] as Dictionary).duplicate(true)
	if key.contains("mirei") or key.contains("sparkcrag") or key.contains("fernhollow") or key.contains("02"):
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
	## Expansive 15.0m x 17.0m (X: -7.5..+7.5m, Z: -8.5..+8.5m) 3-Zone Pokémon Gym cathedral walls + sconces!
	var wall_h := 5.10
	HD2DEnvironment.add_box(stage, Vector3(15.6, wall_h, 0.42), Vector3(0.0, wall_h * 0.5, -8.62), wall_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.42, wall_h, 17.6), Vector3(-7.62, wall_h * 0.5, 0.0), wall_mat)
	HD2DEnvironment.add_box(stage, Vector3(0.42, wall_h, 17.6), Vector3(7.62, wall_h * 0.5, 0.0), wall_mat)
	# Dado + belt molding
	HD2DEnvironment.add_box(stage, Vector3(15.2, 1.12, 0.46), Vector3(0.0, 0.56, -8.56), dado_mat)
	HD2DEnvironment.add_box(stage, Vector3(15.2, 0.14, 0.50), Vector3(0.0, 1.14, -8.54), trim_mat)
	for sx: float in [-7.56, 7.56]:
		HD2DEnvironment.add_box(stage, Vector3(0.46, 1.12, 17.4), Vector3(sx, 0.56, 0.0), dado_mat)
		HD2DEnvironment.add_box(stage, Vector3(0.50, 0.14, 17.4), Vector3(sx, 1.14, 0.0), trim_mat)
	# Multi-zone overhead illumination across Lobby, Puzzle Arena & Sanctum
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 4.65, 6.20), fill_col, 0.92, 13.5)
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 4.65, 0.40), fill_col, 0.96, 14.5)
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 4.75, -6.10), fill_col, 1.02, 13.5)
	var sconce_glow := HD2DEnvironment.make_emissive_mat(fill_col, 0.72)
	for side: float in [-1.0, 1.0]:
		for sz_s: float in [-4.50, -0.40, 3.60, 6.80]:
			HD2DEnvironment.add_box(stage, Vector3(0.14, 0.46, 0.22), Vector3(side * 7.36, 2.52, sz_s), trim_mat, false)
			HD2DEnvironment.add_box(stage, Vector3(0.18, 0.26, 0.16), Vector3(side * 7.26, 2.62, sz_s), sconce_glow, false)
		# Crisp cardinal HD-2D lobby spectator benches flanking the grand entrance!
		stage.add_child(HD2DEnvironment.build_3d_park_bench(Vector3(side * 6.38, 0.0, 7.05), -90.0 if side > 0.0 else 90.0))


static func _build_sanctum_terrace_and_stairs(stage: Node3D, deck_mat: Material, step_mat: Material, trim_mat: Material, ring_mat: Material, glow_col: Color) -> void:
	## Zone 3 Grand Elevated Warden Sanctum (Z: -8.50..-4.55m, Y = +0.56m) + ceremonial steps!
	HD2DEnvironment.add_box(stage, Vector3(14.9, SANCTUM_H + 0.24, 4.10), Vector3(0.0, (SANCTUM_H - 0.24) * 0.5, -6.55), deck_mat)
	HD2DEnvironment.add_box(stage, Vector3(14.9, 0.10, 0.22), Vector3(0.0, SANCTUM_H - 0.03, -4.52), trim_mat)
	# Ceremonial 4-step wide staircase (Z: -4.10m up to -4.90m)
	for si in range(4):
		var sh := SANCTUM_H * (float(si + 1) / 4.0)
		var sz := -4.08 - float(si) * 0.24
		HD2DEnvironment.add_box(stage, Vector3(3.20, sh, 0.28), Vector3(0.0, sh * 0.5, sz), step_mat)
	# Raised Centerpiece Battle Medallion beneath Warden at Z = -6.6875m (Y = -214px)
	var wp := Vector3(0.0, SANCTUM_H, -6.6875)
	_add_cyl(stage, 1.88, 2.02, 0.04, 24, wp + Vector3(0.0, 0.02, 0.0), trim_mat, false)
	_add_cyl(stage, 1.64, 1.64, 0.05, 24, wp + Vector3(0.0, 0.025, 0.0), ring_mat, false)
	_add_cyl(stage, 1.38, 1.38, 0.056, 24, wp + Vector3(0.0, 0.028, 0.0), deck_mat, false)
	HD2DEnvironment.add_omni_glow(stage, wp + Vector3(0.0, 1.85, 0.20), glow_col, 1.45, 7.6)


static func _add_gym_welcome_mat(stage: Node3D, z_pos: float, _border_mat: Material, _core_mat: Material, y_pos: float = 0.028) -> void:
	## Crisp 256px HD-2D crimson & antique-gold embroidered woven welcome doormat (replaces flat 2-box rectangles!).
	HD2DFurnitureKit.make_hd2d_flat_rug(stage, "rug_welcome_doormat.png", Vector3(0.0, y_pos, z_pos), Vector2(2.14, 1.28), "GymWelcomeMatHD2D")


static func _add_entry_statues(stage: Node3D, _base_mat: Material, _trim_mat: Material, _glow_mat: Material, z_pos: float = 6.625) -> void:
	## Classic Pokémon Gym Twin Heroic HD-2D Guardian Statues synced 1:1 with TrialStatueWest/East!
	for sx: float in [-2.6875, 2.6875]:
		HD2DFurnitureKit.build_gym_guardian_statue(stage, Vector3(sx, 0.0, z_pos), sx > 0.0, 1.82)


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


static func build_elemental_gym(stage: Node3D, raw_trial_id: String, switch_specs: Array = [], subgate_specs: Array = []) -> Array[Dictionary]:
	## Dispatches Trials #2-#8 into 7 dramatically distinct 15m x 17m Pokémon-inspired HD-2D Gyms!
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
	_build_interactive_puzzle_props(stage, anims, prof, switch_specs, subgate_specs)
	return anims


static func _build_interactive_puzzle_props(stage: Node3D, anims: Array[Dictionary], prof: Dictionary, switch_specs: Array, subgate_specs: Array) -> void:
	## 1:1 3D visual bindings for each Gym's UNIQUE switch coordinates, toggleable sub-bridges/laser gates,
	## Lobby [R] Reset Pedestal, and Monumental Elemental Gate separating Zone 2 from Zone 3!
	var accent: Color = prof.get("accent", Color("#F4B236")) as Color
	var tid := str(prof.get("trial_id", "trial_02_mirei"))
	var brass := _make_brass_mat()
	var base_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4E5466"), Vector3(2.0, 2.0, 1.0), 0.70, true)

	# 1. Per-Gym Bespoke Hand-Crafted HD-2D Elemental Switch Props + Live Illuminated Status Rune Ring!
	var sw_list: Array = switch_specs
	if sw_list.is_empty():
		sw_list = [
			{ "id": "sw_1", "pos": Vector2(-176.0, 88.0) },
			{ "id": "sw_2", "pos": Vector2(176.0, 88.0) },
			{ "id": "sw_3", "pos": Vector2(0.0, -56.0) },
		]
	var sw_sprite_name := "gym_reset_pedestal.png"
	var sw_w := 1.06
	var sw_h := 1.32
	match tid:
		"trial_02_mirei":
			sw_sprite_name = "gym2_volt_switch.png"
			sw_w = 1.16
			sw_h = 1.34
		"trial_03_garrick":
			sw_sprite_name = "gym3_forge_valve.png"
			sw_w = 1.34
			sw_h = 1.18
		"trial_04_soren":
			sw_sprite_name = "gym4_alchemy_cauldron.png"
			sw_w = 1.24
			sw_h = 1.36
		"trial_05_yara":
			sw_sprite_name = "gym5_tide_sluice.png"
			sw_w = 1.02
			sw_h = 1.48
		"trial_06_cael":
			sw_sprite_name = "gym6_aurora_prism.png"
			sw_w = 1.02
			sw_h = 1.54
		"trial_07_orin":
			sw_sprite_name = "gym7_solar_mirror.png"
			sw_w = 1.04
			sw_h = 1.52
		"trial_08_draka":
			sw_sprite_name = "gym_reset_pedestal.png"
			sw_w = 1.10
			sw_h = 1.32
	for si in range(sw_list.size()):
		var sw_d := sw_list[si] as Dictionary
		var sid := str(sw_d.get("id", "sw_%d" % (si + 1)))
		var p2: Vector2 = sw_d.get("pos", Vector2.ZERO) as Vector2
		var p3 := Vector3(p2.x * PX_TO_M, 0.0, p2.y * PX_TO_M)
		var orb_mat := StandardMaterial3D.new()
		orb_mat.albedo_color = accent.darkened(0.35)
		orb_mat.emission_enabled = true
		orb_mat.emission = accent
		orb_mat.emission_energy_multiplier = 0.36
		orb_mat.roughness = 0.22
		# Ground illuminated status rune ring beneath the HD-2D prop (glows vibrant emerald when activated!)
		_add_cyl(stage, 0.62, 0.66, 0.035, 16, p3 + Vector3(0.0, 0.018, 0.0), orb_mat, false)
		HD2DFurnitureKit.make_hd2d_prop_sprite(
			stage, sw_sprite_name, p3 + Vector3(0.0, 0.02, 0.02),
			sw_w, sw_h, -10.0, false, Vector2(sw_w * 0.88, 0.72), 0.44, "HD2DGymSwitch_" + sid
		)
		var ol := HD2DEnvironment.add_omni_glow(stage, p3 + Vector3(0.0, 1.15, 0.28), accent, 0.56, 3.6)
		if stage.has_method("register_elemental_switch_3d"):
			stage.call("register_elemental_switch_3d", sid, orb_mat, ol, accent)

	# 2. Sub-Gates & Retractable Drawbridges (Laser Gates in Gym 2, Iron Drawbridges in Gym 3, Rising Coral Bridges in Gym 5!)
	for sg_raw in subgate_specs:
		var sg := sg_raw as Dictionary
		var gid := str(sg.get("id", ""))
		var gpos: Vector2 = sg.get("pos", Vector2.ZERO) as Vector2
		var gsz: Vector2 = sg.get("size", Vector2(72.0, 24.0)) as Vector2
		var gkind := str(sg.get("kind", "laser")) # "laser" (hides when open) | "bridge" (rises flush when open!)
		var gcol: Color = sg.get("color", accent) as Color
		var g3 := Vector3(gpos.x * PX_TO_M, 0.0, gpos.y * PX_TO_M)
		var gw := gsz.x * PX_TO_M
		var gd := gsz.y * PX_TO_M
		var groot := Node3D.new()
		groot.name = "ElementalSubGate_%s" % gid
		groot.position = g3
		stage.add_child(groot)
		if gkind == "bridge":
			# Retractable Drawbridge / Rising Pearl Bridge! (Starts sunk below lava/water, rises flush to y=0 when unlocked!)
			var bmat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color("#B8A488") if tid == "trial_05_yara" else Color("#7A5E4E"), Vector3(2.0, 2.0, 1.0), 0.70, true)
			HD2DEnvironment.add_box(groot, Vector3(gw, 0.24, gd), Vector3(0.0, -0.12, 0.0), bmat)
			HD2DEnvironment.add_box(groot, Vector3(gw + 0.06, 0.08, 0.10), Vector3(0.0, 0.04, -gd * 0.46), brass, false)
			HD2DEnvironment.add_box(groot, Vector3(gw + 0.06, 0.08, 0.10), Vector3(0.0, 0.04, gd * 0.46), brass, false)
			HD2DEnvironment.add_box(groot, Vector3(gw * 0.86, 0.03, gd * 0.22), Vector3(0.0, 0.018, 0.0), HD2DEnvironment.make_emissive_mat(gcol, 0.58), false)
		else:
			# Mauville / Sunyshore Toggleable Electric Laser Gate (3 vibrant beams + tall emitter pylons!)
			var lmat := HD2DEnvironment.make_emissive_mat(gcol, 1.15)
			var is_horiz := gw >= gd
			var span := gw if is_horiz else gd
			for side_s: float in [-1.0, 1.0]:
				var pp := Vector3(side_s * span * 0.48, 0.72, 0.0) if is_horiz else Vector3(0.0, 0.72, side_s * span * 0.48)
				_add_cyl(groot, 0.14, 0.18, 1.44, 8, pp, base_stone)
				_add_cyl(groot, 0.12, 0.12, 0.16, 8, pp + Vector3(0.0, 0.78, 0.0), lmat, false)
			var bsz1 := Vector3(span, 0.10, 0.10) if is_horiz else Vector3(0.10, 0.10, span)
			HD2DEnvironment.add_box(groot, bsz1, Vector3(0.0, 0.36, 0.0), lmat, false)
			HD2DEnvironment.add_box(groot, bsz1, Vector3(0.0, 0.80, 0.0), lmat, false)
			HD2DEnvironment.add_box(groot, bsz1, Vector3(0.0, 1.24, 0.0), lmat, false)
			HD2DEnvironment.add_omni_glow(groot, Vector3(0.0, 0.85, 0.0), gcol, 0.85, 2.8)
		if stage.has_method("register_elemental_subgate_3d"):
			stage.call("register_elemental_subgate_3d", gid, groot, gkind)

	# 3. Hand-Crafted HD-2D [R] Reset Puzzle Pedestal in Zone 1 East Lobby (Vector2(160, 206) -> X=+5.00m, Z=+6.44m)
	var rp := Vector3(160.0 * PX_TO_M, 0.0, 206.0 * PX_TO_M)
	HD2DFurnitureKit.build_gym_reset_pedestal(stage, rp, 1.18)

	# 4. Grand Elemental Energy Barrier separating Zone 2 from Zone 3 Sanctum (Y = -124px -> Z = -3.875m)
	var bz := -124.0 * PX_TO_M
	for sx: float in [-1.95, 1.95]:
		_add_cyl(stage, 0.22, 0.28, 1.06, 8, Vector3(sx, 0.53, bz), base_stone)
		_add_cyl(stage, 0.28, 0.24, 0.10, 8, Vector3(sx, 1.08, bz), brass)
		_add_cyl(stage, 0.14, 0.14, 0.18, 8, Vector3(sx, 1.22, bz), HD2DEnvironment.make_emissive_mat(accent, 0.68), false)
	var beam_root := Node3D.new()
	beam_root.name = "ElementalBarrierBeam3D"
	beam_root.position = Vector3(0.0, 0.0, bz)
	stage.add_child(beam_root)
	var rail_mat := HD2DEnvironment.make_emissive_mat(accent, 0.74)
	var veil_mat := StandardMaterial3D.new()
	veil_mat.albedo_color = Color(accent.r, accent.g, accent.b, 0.26)
	veil_mat.emission_enabled = true
	veil_mat.emission = accent
	veil_mat.emission_energy_multiplier = 0.42
	veil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil_mat.roughness = 0.16
	HD2DEnvironment.add_box(beam_root, Vector3(3.72, 0.10, 0.12), Vector3(0.0, 0.36, 0.0), rail_mat, false)
	HD2DEnvironment.add_box(beam_root, Vector3(3.72, 0.10, 0.12), Vector3(0.0, 0.78, 0.0), rail_mat, false)
	HD2DEnvironment.add_box(beam_root, Vector3(3.66, 0.38, 0.06), Vector3(0.0, 0.57, 0.0), veil_mat, false)
	if stage.has_method("register_elemental_barrier_3d"):
		stage.call("register_elemental_barrier_3d", beam_root)


# ==============================================================================
# GYM #2: FERNHOLLOW VOLT GYM (15m x 17m — Mauville/Sunyshore Laser Labyrinth!)
# ==============================================================================
static func _build_gym_02_volt_circuit(stage: Node3D, anims: Array[Dictionary]) -> void:
	var deck_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#3E4C68"), Vector3.ONE * 0.84, 0.54, true)
	var steel_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#465470"), Vector3.ONE * 0.84, 0.64, true)
	var dark_steel := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#283248"), Vector3.ONE * 0.84, 0.50, true)
	var copper := _make_copper_mat()
	var brass := _make_brass_mat()
	var volt_gold := HD2DEnvironment.make_emissive_mat(Color("#F8C02C"), 0.64)
	var volt_cyan := HD2DEnvironment.make_emissive_mat(Color("#24C4F4"), 0.60)
	var warn_amber := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#D89E28"), Vector3(4.0, 1.0, 1.0), 0.60, false)

	HD2DEnvironment.add_box(stage, Vector3(15.2, 0.28, 17.4), Vector3(0.0, -0.14, 0.0), deck_floor)
	_build_spacious_gym_shell(stage, steel_wall, dark_steel, warn_amber, Color("#BCE8FF"))

	# UNIQUE INTERIOR ARCHITECTURE: 3-Chamber Copper & Steel Transformer Partition Walls (1:1 with 2D colliders!)
	# West & East substation dividers with open mid-doorways (Z=0.0..+2.06m) framing the Red & Blue Laser Gates!
	for part in [
		[Vector3(-2.625, 0.72, 3.31), Vector3(0.56, 1.44, 2.56)],   # West wall lower (-84, +106)
		[Vector3(-2.625, 0.72, -1.625), Vector3(0.56, 1.44, 3.25)], # West wall upper (-84, -52)
		[Vector3(2.625, 0.72, 3.31), Vector3(0.56, 1.44, 2.56)],    # East wall lower (+84, +106)
		[Vector3(2.625, 0.72, -1.625), Vector3(0.56, 1.44, 3.25)],  # East wall upper (+84, -52)
		[Vector3(0.0, 0.58, 2.375), Vector3(4.76, 1.16, 0.64)],     # Central Dynamo Core Divider (lower baffle so Red/Blue Laser Gates shine right behind!)
	]:
		var pos3 := part[0] as Vector3
		var sz3 := part[1] as Vector3
		HD2DEnvironment.add_box(stage, sz3, pos3, dark_steel)
		HD2DEnvironment.add_box(stage, Vector3(sz3.x + 0.08, 0.14, sz3.z + 0.08), Vector3(pos3.x, sz3.y + 0.02, pos3.z), copper)
		HD2DEnvironment.add_box(stage, Vector3(sz3.x + 0.04, 0.08, sz3.z + 0.04), Vector3(pos3.x, sz3.y * 0.52, pos3.z), volt_cyan, false)

	# Glowing Sunyshore Floor Busbars tracing the circuit route West -> East -> Center -> Sanctum!
	for rx: float in [-5.10, 0.0, 5.10]:
		HD2DEnvironment.add_box(stage, Vector3(0.14, 0.028, 9.2), Vector3(rx, 0.014, 0.70), volt_gold, false)
	for bz: float in [-2.80, 0.625, 4.75]:
		HD2DEnvironment.add_box(stage, Vector3(11.4, 0.028, 0.12), Vector3(0.0, 0.014, bz), volt_cyan, false)
	anims.append({ "kind": "pulse_emissive", "mat": volt_gold, "base": 0.58, "amp": 0.18, "speed": 4.4, "phase": 0.0 })
	anims.append({ "kind": "pulse_emissive", "mat": volt_cyan, "base": 0.54, "amp": 0.18, "speed": 3.8, "phase": 1.2 })

	_build_sanctum_terrace_and_stairs(stage, dark_steel, copper, brass, volt_gold, Color("#FFE055"))

	# 8 Towering Hand-Crafted HD-2D Copper Tesla Coil Spires flanking outer bays & sanctum!
	for side: float in [-1.0, 1.0]:
		for ci in range(4):
			var cz := -6.20 + float(ci) * 3.90
			var cp := Vector3(side * 6.45, SANCTUM_H if ci == 0 else 0.0, cz)
			HD2DFurnitureKit.make_hd2d_prop_sprite(
				stage, "gym2_tesla_coil.png", cp + Vector3(0.0, 0.0, 0.04),
				1.38, 2.72, -8.0, side > 0.0, Vector2(1.16, 0.86), 0.48, "Gym2TeslaCoil"
			)
			var tl := HD2DEnvironment.add_omni_glow(stage, cp + Vector3(0.0, 2.48, 0.25), Color("#46ECFF") if ci % 2 == 0 else Color("#FFD844"), 1.08, 5.0)
			anims.append({ "kind": "flicker_light", "light": tl, "base": 1.08, "amp": 0.24, "speed": 7.5, "phase": float(ci) + side })

	var storm_win := _make_window_panel_mat("res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png", Color("#58D8FF"), 0.58)
	for wx: float in [-4.10, 4.10]:
		HD2DEnvironment.add_box(stage, Vector3(2.40, 2.30, 0.18), Vector3(wx, 2.95, -8.46), dark_steel)
		HD2DEnvironment.add_quad_screen(stage, Vector2(2.14, 2.04), Vector3(wx, 2.95, -8.35), storm_win)
	HD2DEnvironment.add_box(stage, Vector3(2.70, 2.40, 0.22), Vector3(0.0, 2.95, -8.44), dark_steel)
	HD2DEnvironment.add_box(stage, Vector3(0.84, 0.84, 0.16), Vector3(0.0, 2.98, -8.30), volt_gold, false, Vector3(0.0, 0.0, 45.0))
	HD2DEnvironment.add_box(stage, Vector3(0.44, 0.44, 0.18), Vector3(0.0, 2.98, -8.26), volt_cyan, false, Vector3(0.0, 0.0, 45.0))
	_add_entry_statues(stage, dark_steel, copper, volt_gold, 6.625)
	_add_gym_welcome_mat(stage, 7.90, brass, dark_steel)


# ==============================================================================
# GYM #3: KILNWICK CALDERA FORGE GYM (15m x 17m — Volcanic Magma Islands & Drawbridges!)
# ==============================================================================
static func _build_gym_03_caldera_forge(stage: Node3D, anims: Array[Dictionary]) -> void:
	var magma_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#624A44"), Vector3.ONE * 0.84, 0.84, true)
	var basalt_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#523A36"), Vector3.ONE * 0.84, 0.88, true)
	var pillar_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#86685E"), Vector3(2.0, 2.4, 1.0), 0.82, true)
	var lava_lake := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#FF6A20"), Vector3(5.5, 8.2, 1.0), 0.32, false, Color("#E84A12"), 0.86, false)
	var lava_fall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/lava_cascade_flow.png", Color("#FF7824"), Vector3(1.2, 2.4, 1.0), 0.30, false, Color("#E85414"), 0.78, false)
	var brass := _make_brass_mat()
	var ember_glow := HD2DEnvironment.make_emissive_mat(Color("#F0681E"), 0.68)

	# Full blazing subterranean Magma Sea beneath disconnected volcanic rock islands!
	HD2DEnvironment.add_box(stage, Vector3(15.2, 0.24, 17.4), Vector3(0.0, -0.46, 0.0), lava_lake, false)
	_build_spacious_gym_shell(stage, basalt_wall, pillar_mat, brass, Color("#FFB87C"))

	# UNIQUE ISLAND DECKS (1:1 synced with lava-pit colliders — West & East islands bridged across Z=0 lava trench by retractable iron Drawbridges!)
	HD2DEnvironment.add_box(stage, Vector3(14.8, 0.48, 3.90), Vector3(0.0, -0.24, 6.55), magma_floor)    # Zone 1 Lobby Cliff
	HD2DEnvironment.add_box(stage, Vector3(4.10, 0.48, 4.30), Vector3(-5.15, -0.24, 2.70), magma_floor)  # SW Anvil Island (Z: +0.55..+4.85m)
	HD2DEnvironment.add_box(stage, Vector3(4.10, 0.48, 4.30), Vector3(5.15, -0.24, 2.70), magma_floor)   # SE Bellows Island (Z: +0.55..+4.85m)
	HD2DEnvironment.add_box(stage, Vector3(4.40, 0.48, 4.10), Vector3(0.0, -0.24, -1.85), magma_floor)   # North Central Smelter Island
	HD2DEnvironment.add_box(stage, Vector3(3.90, 0.48, 3.40), Vector3(-5.15, -0.24, -2.25), magma_floor) # NW Slag Terrace (Z: -3.95..-0.55m)
	HD2DEnvironment.add_box(stage, Vector3(3.90, 0.48, 3.40), Vector3(5.15, -0.24, -2.25), magma_floor)  # NE Forge Terrace (Z: -3.95..-0.55m)
	# Entry causeways from Lobby -> SW/SE islands + upper volcanic causeways from NW/NE terraces -> Center Smelter -> Sanctum!
	HD2DEnvironment.add_box(stage, Vector3(2.60, 0.48, 2.10), Vector3(-5.15, -0.24, 5.10), magma_floor)
	HD2DEnvironment.add_box(stage, Vector3(2.60, 0.48, 2.10), Vector3(5.15, -0.24, 5.10), magma_floor)
	HD2DEnvironment.add_box(stage, Vector3(2.50, 0.48, 2.30), Vector3(-2.65, -0.24, -1.90), magma_floor)
	HD2DEnvironment.add_box(stage, Vector3(2.50, 0.48, 2.30), Vector3(2.65, -0.24, -1.90), magma_floor)
	HD2DEnvironment.add_box(stage, Vector3(2.80, 0.48, 2.60), Vector3(0.0, -0.24, -3.50), magma_floor)
	anims.append({ "kind": "pulse_emissive", "mat": lava_lake, "base": 0.78, "amp": 0.20, "speed": 2.4, "phase": 0.0 })

	_build_sanctum_terrace_and_stairs(stage, magma_floor, pillar_mat, brass, ember_glow, Color("#FF8832"))

	# Twin Cascading Lava Falls + Smoking Molten Crucibles + Roaring Braziers!
	for side: float in [-1.0, 1.0]:
		HD2DEnvironment.add_box(stage, Vector3(1.86, 4.20, 0.26), Vector3(side * 4.20, 2.55, -8.46), pillar_mat)
		HD2DEnvironment.add_quad_screen(stage, Vector2(1.24, 3.90), Vector3(side * 4.20, 2.52, -8.30), lava_fall)
		HD2DEnvironment.add_omni_glow(stage, Vector3(side * 4.20, 2.25, -7.20), Color("#FF7424"), 1.25, 5.8)
		for cz: float in [-2.00, 2.80]:
			var cp3 := Vector3(side * 6.48, 0.0, cz)
			HD2DFurnitureKit.make_hd2d_prop_sprite(
				stage, "gym3_magma_crucible.png", cp3,
				1.48, 1.48, -10.0, side > 0.0, Vector2(1.42, 1.02), 0.50, "Gym3MagmaCrucible"
			)
			stage.add_child(HD2DEnvironment.build_chimney_smoke_gpu(cp3 + Vector3(0.0, 1.22, 0.0), 0.72, true))
			var cl := HD2DEnvironment.add_omni_glow(stage, cp3 + Vector3(0.0, 1.25, 0.30), Color("#FF7C24"), 1.05, 4.8)
			anims.append({ "kind": "flicker_light", "light": cl, "base": 1.05, "amp": 0.20, "speed": 6.2, "phase": cz + side })
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 3.10, SANCTUM_H, -6.70), 1.06, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.65, 0.0, 4.95), 0.98, true))
	_add_framed_banner(stage, Vector3(0.0, 3.10, -8.40), Vector2(1.96, 1.22), "res://assets/interiors/posters/poster_triassic_volcano.png", basalt_wall, brass)
	_add_entry_statues(stage, pillar_mat, brass, ember_glow, 6.625)
	_add_gym_welcome_mat(stage, 7.90, brass, pillar_mat)


# ==============================================================================
# GYM #4: BOGSTILT MIRE BAYOU GYM (15m x 17m — Asymmetrical Zig-Zagging Cypress Stilt Maze!)
# ==============================================================================
static func _build_gym_04_mire_bayou(stage: Node3D, anims: Array[Dictionary]) -> void:
	var mire_water := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", Color("#1C4C3E"), Vector3(8.5, 9.5, 1.0), 0.22, false, Color("#247C5C"), 0.56, false)
	var boardwalk := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color("#8C7258"), Vector3.ONE * 0.84, 0.88, true)
	var dock_rail := HD2DEnvironment.make_interior_wood_mat(Color("#4E3A28"), Vector3(2.4, 1.6, 1.0))
	var bayou_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#3A5248"), Vector3.ONE * 0.84, 0.90, true)
	var spore_emerald := HD2DEnvironment.make_emissive_mat(Color("#48E47C"), 0.62)
	var venom_violet := HD2DEnvironment.make_emissive_mat(Color("#B258F4"), 0.64)
	var brass := _make_brass_mat()

	# Live Animated Bioluminescent Bayou Marsh Water Surface using hd2d_water.gdshader!
	var mire_w := HD2DEnvironment.build_water_plane(stage, Vector2(15.2, 17.4), Vector3(0.0, -0.22, 0.0), Vector2(8.0, 9.0))
	if mire_w.material_override is ShaderMaterial:
		var msm := mire_w.material_override as ShaderMaterial
		msm.set_shader_parameter("deep_color", Color("#0E3228"))
		msm.set_shader_parameter("shallow_color", Color("#1E6B4F"))
		msm.set_shader_parameter("sky_reflect_color", Color("#64E8A4"))
		msm.set_shader_parameter("sparkle_strength", 0.58)
	_build_spacious_gym_shell(stage, bayou_wall, dock_rail, brass, Color("#96F8B8"))

	# UNIQUE ASYMMETRICAL ZIG-ZAGGING S-CURVE CYPRESS BOARDWALK OVER THE BIOLUMINESCENT MARSH!
	HD2DEnvironment.add_box(stage, Vector3(14.8, 0.34, 3.80), Vector3(0.0, -0.17, 6.55), boardwalk)    # Zone 1 Entry Pier
	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.34, 2.50), Vector3(-0.80, -0.17, 3.25), boardwalk)  # South Cross-Pier (West Cauldron)
	HD2DEnvironment.add_box(stage, Vector3(2.80, 0.34, 2.60), Vector3(-5.20, -0.17, 4.80), boardwalk)  # SW Entry Spur
	HD2DEnvironment.add_box(stage, Vector3(2.80, 0.34, 5.20), Vector3(4.50, -0.17, 1.25), boardwalk)   # East Winding Walkway
	HD2DEnvironment.add_box(stage, Vector3(12.2, 0.34, 2.50), Vector3(0.60, -0.17, -1.25), boardwalk)  # North Cross-Pier (East & NW Cauldrons)
	HD2DEnvironment.add_box(stage, Vector3(2.80, 0.34, 3.10), Vector3(0.0, -0.17, -3.20), boardwalk)   # Final Sanctum Bridge
	# Bioluminescent Spore Lantern Pilings & Marsh Cypress Groves perched in the open swamp lagoons!
	for p_loc: Vector3 in [Vector3(-2.3, 0.0, 1.22), Vector3(1.72, 0.0, 1.22), Vector3(-7.1, 0.0, -1.80), Vector3(6.74, 0.0, 3.60)]:
		stage.add_child(HD2DEnvironment.build_hd2d_tree("cycad", p_loc, 0.62, int(absf(p_loc.x * 10.0)) % 5))
		HD2DEnvironment.add_omni_glow(stage, p_loc + Vector3(0.0, 1.15, 0.0), Color("#B868FF") if p_loc.x < 0.0 else Color("#58F48C"), 0.85, 4.2)
	# Hand-Crafted HD-2D Cypress Swamp Lantern Posts + Water Lilies & Reeds across the marsh pools!
	for lp_pt: Vector3 in [Vector3(-4.35, 0.0, 4.15), Vector3(3.0, 0.0, 2.05), Vector3(3.0, 0.0, -0.05), Vector3(-1.5, 0.0, -2.55), Vector3(1.5, 0.0, -2.55)]:
		HD2DFurnitureKit.make_hd2d_prop_sprite(
			stage, "gym4_bayou_lantern.png", lp_pt,
			1.04, 1.72, -8.0, lp_pt.x > 0.0, Vector2(0.84, 0.64), 0.44, "Gym4BayouLantern"
		)
		var llt := HD2DEnvironment.add_omni_glow(stage, lp_pt + Vector3(0.0, 1.24, 0.25), Color("#B868FF") if lp_pt.x < 0.0 else Color("#58F48C"), 0.86, 4.2)
		anims.append({ "kind": "flicker_light", "light": llt, "base": 0.86, "amp": 0.16, "speed": 5.2, "phase": lp_pt.x + lp_pt.z })
	for lily_p: Vector3 in [Vector3(-1.8, -0.18, 1.15), Vector3(0.8, -0.18, 0.60), Vector3(-4.2, -0.18, 0.70), Vector3(4.6, -0.18, 4.55)]:
		stage.add_child(HD2DEnvironment.build_lily_pad_sprite(lily_p, lily_p.x > 0.0, 1.15, lily_p.x * 28.0))
		stage.add_child(HD2DEnvironment.build_shore_reeds(lily_p + Vector3(0.45, 0.02, -0.25), 0.96, int(absf(lily_p.x * 7.0)) % 2, lily_p.z))

	_build_sanctum_terrace_and_stairs(stage, boardwalk, dock_rail, brass, venom_violet, Color("#7CF89A"))
	var bog_win := _make_window_panel_mat("res://assets/interiors/posters/poster_jurassic_canopy.png", Color("#4CE48A"), 0.54)
	for wx: float in [-4.00, 4.00]:
		HD2DEnvironment.add_box(stage, Vector3(2.30, 2.25, 0.18), Vector3(wx, 2.95, -8.46), dock_rail)
		HD2DEnvironment.add_quad_screen(stage, Vector2(2.05, 1.98), Vector3(wx, 2.95, -8.35), bog_win)
	_add_framed_banner(stage, Vector3(0.0, 3.05, -8.40), Vector2(1.75, 1.12), "res://assets/interiors/dojo_wall_emblem.png", dock_rail, brass)
	_add_entry_statues(stage, dock_rail, brass, spore_emerald, 6.625)
	_add_gym_welcome_mat(stage, 7.90, brass, dock_rail)


# ==============================================================================
# GYM #5: NAUTILUS LAGOON GYM (15m x 17m — Crystal Turquoise Lagoon & Rising Pearl Bridges!)
# ==============================================================================
static func _build_gym_05_tideglass_lagoon(stage: Node3D, anims: Array[Dictionary]) -> void:
	var pool_water := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", Color("#229AD0"), Vector3(8.5, 9.5, 1.0), 0.16, false, Color("#24B4F0"), 0.58, false)
	var pearl_marble := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_sky_pillar.png", Color("#DCEEF4"), Vector3.ONE * 0.84, 0.58, true)
	var reef_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#467692"), Vector3.ONE * 0.84, 0.76, true)
	var fluted_col := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#CFE2EA"), Vector3(1.8, 2.6, 1.0), 0.66, true)
	var aqua_glow := HD2DEnvironment.make_emissive_mat(Color("#1CC8F8"), 0.54)
	var pearl_gold := _make_brass_mat()

	# Live Animated Crystal Turquoise Lagoon Water Surface using hd2d_water.gdshader!
	var lag_w := HD2DEnvironment.build_water_plane(stage, Vector2(15.2, 17.4), Vector3(0.0, -0.22, 0.0), Vector2(8.0, 9.0))
	if lag_w.material_override is ShaderMaterial:
		var lsm := lag_w.material_override as ShaderMaterial
		lsm.set_shader_parameter("deep_color", Color("#0E547E"))
		lsm.set_shader_parameter("shallow_color", Color("#22A4DC"))
		lsm.set_shader_parameter("sky_reflect_color", Color("#9CF4FF"))
		lsm.set_shader_parameter("sparkle_strength", 0.84)
	_build_spacious_gym_shell(stage, reef_wall, fluted_col, pearl_gold, Color("#B6F6FF"))

	# UNIQUE PEARL-MARBLE ARCHIPELAGO OF 4 CORNER CORAL ISLANDS + GRAND CENTRAL FOUNTAIN RING!
	HD2DEnvironment.add_box(stage, Vector3(14.8, 0.34, 3.80), Vector3(0.0, -0.17, 6.55), pearl_marble)   # Zone 1 Poolside Deck
	HD2DEnvironment.add_box(stage, Vector3(3.20, 0.34, 4.80), Vector3(0.0, -0.17, 3.00), pearl_marble)   # Central Entry Pier
	HD2DEnvironment.add_box(stage, Vector3(3.80, 0.34, 3.40), Vector3(-4.90, -0.17, 3.00), pearl_marble) # SW Coral Island
	HD2DEnvironment.add_box(stage, Vector3(3.80, 0.34, 3.40), Vector3(4.90, -0.17, 3.00), pearl_marble)  # SE Coral Island
	HD2DEnvironment.add_box(stage, Vector3(11.6, 0.34, 1.90), Vector3(0.0, -0.17, 3.00), pearl_marble)   # Southern Marble Aqueduct
	HD2DEnvironment.add_box(stage, Vector3(3.80, 0.34, 3.40), Vector3(-4.90, -0.17, -1.55), pearl_marble) # NW Tide Island
	HD2DEnvironment.add_box(stage, Vector3(3.80, 0.34, 3.40), Vector3(4.90, -0.17, -1.55), pearl_marble)  # NE Tide Island
	HD2DEnvironment.add_box(stage, Vector3(11.6, 0.34, 1.90), Vector3(0.0, -0.17, -1.55), pearl_marble)   # Northern Aqueduct
	HD2DEnvironment.add_box(stage, Vector3(3.00, 0.34, 2.70), Vector3(0.0, -0.17, -3.30), pearl_marble)   # Sanctum Pier
	# Twin Ornate Octagonal Pearl-Marble Basin Fountains filled with shimmering turquoise water + HD-2D Cascading Water Spires!
	for side: float in [-1.0, 1.0]:
		var fp := Vector3(side * 2.15, -0.18, 0.72)
		var f_rim := _add_cyl(stage, 1.12, 1.22, 0.44, 8, fp + Vector3(0.0, 0.22, 0.0), pearl_marble)
		f_rim.rotation_degrees.y = 22.5
		var f_pool := _add_cyl(stage, 0.94, 0.94, 0.04, 8, fp + Vector3(0.0, 0.45, 0.0), aqua_glow, false)
		f_pool.rotation_degrees.y = 22.5
		HD2DEnvironment.make_ow_prop_sprite(stage, "water_fountain_spire.png", fp + Vector3(0.0, 0.45, 0.04), 1.48, 1.98, -10.0, side > 0.0, "Gym5ReefFountainSpire")
		HD2DEnvironment.add_omni_glow(stage, fp + Vector3(0.0, 1.65, 0.35), Color("#6CF4FF"), 0.74, 4.4)
		for cz: float in [-6.80, 5.45]:
			_add_cyl(stage, 0.32, 0.38, 4.65, 12, Vector3(side * 6.50, 2.32, cz), fluted_col)

	_build_sanctum_terrace_and_stairs(stage, pearl_marble, fluted_col, pearl_gold, aqua_glow, Color("#6AF4FF"))
	var ocean_win := _make_window_panel_mat("res://assets/interiors/lab_sunset_window.png", Color("#72EEFF"), 0.70)
	for wx: float in [-4.20, 0.0, 4.20]:
		var ww := 3.10 if wx == 0.0 else 2.40
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.24, 2.55, 0.18), Vector3(wx, 3.05, -8.46), fluted_col)
		HD2DEnvironment.add_quad_screen(stage, Vector2(ww, 2.28), Vector3(wx, 3.05, -8.35), ocean_win)
	_add_entry_statues(stage, fluted_col, pearl_gold, aqua_glow, 6.625)
	_add_gym_welcome_mat(stage, 7.90, pearl_gold, reef_wall)


# ==============================================================================
# GYM #6: WHITECAP VILLAGE GLACIER GYM (15m x 17m — Snowpoint TRUE Sliding-Ice Skating Rink!)
# ==============================================================================
static func _build_gym_06_frosthearth_glacier(stage: Node3D, anims: Array[Dictionary]) -> void:
	var ice_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_permafrost_chasm.png", Color("#6396B2"), Vector3(6.5, 7.5, 1.0), 0.12, true, Color("#36A8E4"), 0.10, false)
	var snow_ledge := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_sky_pillar.png", Color("#B2CEDC"), Vector3.ONE * 0.84, 0.78, true)
	var glacier_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#56789A"), Vector3.ONE * 0.84, 0.72, true)
	var ice_crystal := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/ice_monolith_faceted.png", Color("#65A4BE"), Vector3(1.6, 2.4, 1.0), 0.12, true, Color("#4CC8F4"), 0.24, false)
	var frost_bronze := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_frosted_bronze.png", Color("#A2C4D4"), Vector3(1.5, 2.0, 1.0), 0.42, true)
	var aurora_glow := HD2DEnvironment.make_emissive_mat(Color("#42CCF4"), 0.56)
	var amber_core := HD2DEnvironment.make_emissive_mat(Color("#FFB844"), 0.78)

	# Full gleaming translucent Mirror-Ice Skating Rink floor!
	HD2DEnvironment.add_box(stage, Vector3(15.2, 0.28, 17.4), Vector3(0.0, -0.14, 0.0), ice_floor)
	_build_spacious_gym_shell(stage, glacier_wall, frost_bronze, ice_crystal, Color("#8CCAE8"))

	# Snow-Covered Non-Slip Lobby Deck + Safe Snow Islands around the 3 Aurora Prisms!
	HD2DEnvironment.add_box(stage, Vector3(14.8, 0.08, 3.80), Vector3(0.0, 0.04, 6.60), snow_ledge) # Lobby snow deck
	for isl_p: Vector3 in [Vector3(-5.25, 0.04, 1.00), Vector3(0.0, 0.04, -0.5625), Vector3(5.25, 0.04, -1.75), Vector3(0.0, 0.04, -3.45)]:
		HD2DEnvironment.add_box(stage, Vector3(2.60, 0.08, 2.20), isl_p, snow_ledge)
		HD2DEnvironment.add_box(stage, Vector3(2.70, 0.04, 2.30), isl_p - Vector3(0.0, 0.02, 0.0), frost_bronze, false)

	# Hand-Crafted HD-2D Crystalline Glacier Ice-Bumper Clusters across the skating rink (1:1 with 2D bumper colliders!)
	for bi in range(5):
		var bp: Vector2 = [Vector2(-108.0, 96.0), Vector2(108.0, 96.0), Vector2(-60.0, -18.0), Vector2(108.0, -18.0), Vector2(-108.0, -76.0)][bi]
		var bp3 := Vector3(bp.x * PX_TO_M, 0.0, bp.y * PX_TO_M)
		HD2DFurnitureKit.make_hd2d_prop_sprite(
			stage, "gym6_ice_bumper.png", bp3 + Vector3(0.0, 0.0, 0.04),
			1.44, 1.32, -10.0, (bi % 2 == 1), Vector2(1.32, 0.88), 0.42, "Gym6IceBumper"
		)
		HD2DEnvironment.add_omni_glow(stage, bp3 + Vector3(0.0, 0.95, 0.24), Color("#58D8F8"), 0.36, 2.6)

	_build_sanctum_terrace_and_stairs(stage, snow_ledge, ice_crystal, frost_bronze, aurora_glow, Color("#6ADCF4"))
	for side: float in [-1.0, 1.0]:
		for mi in range(4):
			var mz := -6.60 + float(mi) * 4.10
			var my := SANCTUM_H if mi == 0 else 0.0
			HD2DFurnitureKit.make_hd2d_prop_sprite(
				stage, "gym6_ice_bumper.png", Vector3(side * 6.55, my, mz),
				2.08, 2.15 - float(mi) * 0.14, -8.0, side > 0.0, Vector2(1.80, 1.15), 0.44, "Gym6GlacierMonolith"
			)
		HD2DFurnitureKit.make_hd2d_prop_sprite(
			stage, "gym6_aurora_prism.png", Vector3(side * 3.10, SANCTUM_H, -6.65),
			1.08, 1.62, -8.0, side > 0.0, Vector2(0.92, 0.72), 0.42, "Gym6SanctumPrism"
		)
		HD2DEnvironment.add_omni_glow(stage, Vector3(side * 3.10, SANCTUM_H + 1.25, -6.45), Color("#F0B858"), 0.48, 3.2)

	var aurora_win := _make_window_panel_mat("res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png", Color("#76F2FF"), 0.76)
	for wx: float in [-4.20, 0.0, 4.20]:
		var ww := 3.10 if wx == 0.0 else 2.40
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.24, 2.60, 0.18), Vector3(wx, 3.05, -8.46), frost_bronze)
		HD2DEnvironment.add_quad_screen(stage, Vector2(ww, 2.34), Vector3(wx, 3.05, -8.35), aurora_win)
	_add_entry_statues(stage, frost_bronze, ice_crystal, aurora_glow, 6.625)
	_add_gym_welcome_mat(stage, 7.90, frost_bronze, glacier_wall, 0.092)


# ==============================================================================
# GYM #7: CYCAD CONSERVATORY GYM (15m x 17m — Celadon/Eterna Living Hedge Labyrinth!)
# ==============================================================================
static func _build_gym_07_cycad_conservatory(stage: Node3D, anims: Array[Dictionary]) -> void:
	var garden_grass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color("#65845c"), Vector3.ONE * 0.48, 0.90, true, Color.BLACK, 0.0, true, 0.26)
	var hedge_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color("#386253"), Vector3.ONE * 0.48, 0.92, true, Color.BLACK, 0.0, true, 0.40)
	var mossy_path := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#938D78"), Vector3.ONE * 0.54, 0.88, true, Color.BLACK, 0.0, true, 0.35)
	var stone_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#6C7A62"), Vector3.ONE * 0.84, 0.88, true)
	var timber := HD2DEnvironment.make_interior_wood_mat(Color("#543A22"), Vector3(2.4, 1.8, 1.0))
	var brass := _make_brass_mat()
	var emerald_glow := HD2DEnvironment.make_emissive_mat(Color("#52E068"), 0.58)
	var sap_glow := HD2DEnvironment.make_emissive_mat(Color("#F4BA38"), 0.66)

	HD2DEnvironment.add_box(stage, Vector3(15.2, 0.28, 17.4), Vector3(0.0, -0.14, 0.0), garden_grass)
	_build_spacious_gym_shell(stage, stone_wall, timber, brass, Color("#DCFFA8"))

	# Keep the walkable corridors visible above the hedge at the low camera angle.
	# The footprints still match the puzzle colliders.
	for hw in [
		[Vector3(-3.375, 0.30, 3.75), Vector3(4.50, 0.60, 0.88)],  # South-West Hedge Barrier (-108, +120)
		[Vector3(3.375, 0.30, 2.00), Vector3(4.50, 0.60, 0.88)],   # Mid-East Hedge Barrier (+108, +64)
		[Vector3(-1.875, 0.30, -0.50), Vector3(4.50, 0.60, 0.88)], # Central-West Hedge Barrier (-60, -16)
		[Vector3(2.875, 0.30, -2.50), Vector3(4.10, 0.60, 0.88)],  # North-East Hedge Barrier (+92, -80)
	]:
		var hp := hw[0] as Vector3
		var hsz := hw[1] as Vector3
		HD2DEnvironment.add_box(stage, Vector3(hsz.x + 0.14, 0.24, hsz.z + 0.14), Vector3(hp.x, 0.12, hp.z), timber)
		HD2DEnvironment.add_box(stage, hsz, hp, hedge_mat)
		HD2DEnvironment.add_box(stage, Vector3(hsz.x - 0.12, 0.18, hsz.z - 0.12), Vector3(hp.x, hsz.y, hp.z), garden_grass, false)
		stage.add_child(HD2DEnvironment.build_flower_bed(Vector3(hp.x, 0.04, hp.z + 0.62), Vector2(minf(2.2, hsz.x * 0.6), 0.42)))
		HD2DFurnitureKit.build_potted_plant(stage, Vector3(hp.x - hsz.x * 0.46, 0.0, hp.z + 0.44), 0, 0.68)
		HD2DFurnitureKit.build_potted_plant(stage, Vector3(hp.x + hsz.x * 0.46, 0.0, hp.z + 0.44), 1, 0.68)

	HD2DEnvironment.add_box(stage, Vector3(13.8, 0.04, 2.60), Vector3(0.0, 0.02, 6.50), mossy_path, false)
	_build_sanctum_terrace_and_stairs(stage, mossy_path, timber, brass, emerald_glow, Color("#B8FF96"))
	for side: float in [-1.0, 1.0]:
		for ti in range(4):
			var tz := -6.50 + float(ti) * 4.10
			var ty := SANCTUM_H if ti == 0 else 0.0
			stage.add_child(HD2DEnvironment.build_hd2d_tree("cycad", Vector3(side * 6.55, ty, tz), 0.96 + float(ti % 2) * 0.12, ti + (4 if side > 0.0 else 0)))
		HD2DFurnitureKit.make_hd2d_prop_sprite(
			stage, "gym4_bayou_lantern.png", Vector3(side * 3.05, SANCTUM_H, -6.60),
			1.04, 1.72, -8.0, side > 0.0, Vector2(0.84, 0.64), 0.42, "Gym7ConservatoryLantern"
		)
		HD2DEnvironment.add_omni_glow(stage, Vector3(side * 3.05, SANCTUM_H + 1.28, -6.40), Color("#F4BA38"), 0.92, 4.2)

	var glass_mat := _make_window_panel_mat("res://assets/interiors/posters/poster_jurassic_canopy.png", Color("#B6F8A8"), 0.66)
	for wx: float in [-4.20, 0.0, 4.20]:
		var ww := 3.10 if wx == 0.0 else 2.40
		HD2DEnvironment.add_box(stage, Vector3(ww + 0.24, 2.60, 0.18), Vector3(wx, 3.05, -8.46), brass)
		HD2DEnvironment.add_quad_screen(stage, Vector2(ww, 2.34), Vector3(wx, 3.05, -8.35), glass_mat)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(wx, 2.95, -6.55), 1.80, 4.8, Vector3(22.0, -8.0 if wx < 0.0 else (8.0 if wx > 0.0 else 0.0), 10.0), Color("#E4FFA8"), 0.13))
	_add_entry_statues(stage, stone_wall, brass, emerald_glow, 6.625)
	_add_gym_welcome_mat(stage, 7.90, brass, timber)


# ==============================================================================
# GYM #8: PTEROS PEAK APEX VAULT GYM (15m x 17m — Split-Wing Dragon Cathedral & Epoch Warp Pads!)
# ==============================================================================
static func _build_gym_08_apex_dragon_vault(stage: Node3D, anims: Array[Dictionary]) -> void:
	var vault_floor := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4E465E"), Vector3.ONE * 0.84, 0.56, true)
	var chasm_void := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color("#22122E"), Vector3(5.0, 8.0, 1.0), 0.30, false, Color("#561C68"), 0.48, false)
	var gold_inlay := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#D8AA4C"), Vector3(2.8, 6.4, 1.0), 0.44, true)
	var obsidian_wall := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#423A52"), Vector3.ONE * 0.84, 0.72, true)
	var basalt_col := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png", Color("#726682"), Vector3(1.8, 2.6, 1.0), 0.66, true)
	var crimson_carpet := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#98222C"), Vector3(2.0, 6.5, 1.0), 0.86, false)
	var brass := _make_brass_mat()
	var dragon_gold := HD2DEnvironment.make_emissive_mat(Color("#F4B22C"), 0.70)
	var dragon_crimson := HD2DEnvironment.make_emissive_mat(Color("#E63830"), 0.68)
	var warp_cyan := HD2DEnvironment.make_emissive_mat(Color("#54EEFF"), 0.92)

	# Deep Mystical Abyssal Chasm separating West Triassic Wing, Central Jurassic Nave & East Cretaceous Wing!
	HD2DEnvironment.add_box(stage, Vector3(15.2, 0.24, 17.4), Vector3(0.0, -0.52, 0.0), chasm_void, false)
	_build_spacious_gym_shell(stage, obsidian_wall, basalt_col, brass, Color("#FFE2A4"))

	# Three Isolated Imperial Wing Decks bridged ONLY by glowing Dragon Epoch Warp Pads!
	HD2DEnvironment.add_box(stage, Vector3(14.8, 0.54, 3.80), Vector3(0.0, -0.27, 6.55), vault_floor)    # Zone 1 Cathedral Entry
	HD2DEnvironment.add_box(stage, Vector3(3.90, 0.54, 8.80), Vector3(0.0, -0.27, 0.40), vault_floor)    # Central Jurassic Nave
	HD2DEnvironment.add_box(stage, Vector3(3.60, 0.54, 7.60), Vector3(-5.50, -0.27, 0.40), vault_floor)  # West Triassic Wing
	HD2DEnvironment.add_box(stage, Vector3(3.60, 0.54, 7.60), Vector3(5.50, -0.27, 0.40), vault_floor)   # East Cretaceous Wing
	# Crisp 256px Woven Crimson-and-Gold Imperial Runner Promenade down the Central Nave!
	var g8_pal := HD2DExtendedRooms._palette()
	for rz_i: float in [-1.55, 2.05, 5.45]:
		HD2DExtendedRooms._add_woven_rug(stage, Vector3(0.0, 0.018, rz_i), Vector2(2.35, 3.55), g8_pal, "crimson")

	# Hand-Crafted HD-2D Ornate Bronze & Rune Dragon Epoch Warp Pads (1:1 synced with ElementalTrialGym warp pads!)
	for wp_spec in [
		[Vector2(-42.0, 124.0), dragon_gold, Color("#F4B22C")],    # Center -> West Triassic Wing
		[Vector2(-168.0, 108.0), dragon_gold, Color("#F4B22C")],   # West Wing -> Center
		[Vector2(-168.0, -68.0), warp_cyan, Color("#54EEFF")],     # West North -> East Cretaceous Wing!
		[Vector2(168.0, 108.0), warp_cyan, Color("#54EEFF")],      # East South -> West Wing
		[Vector2(168.0, -68.0), dragon_crimson, Color("#FF4C44")], # East North -> Central North Apex Altar!
		[Vector2(42.0, 124.0), dragon_crimson, Color("#FF4C44")],  # Center -> East Wing
	]:
		var wp2 := wp_spec[0] as Vector2
		var wmat := wp_spec[1] as Material
		var wcol := wp_spec[2] as Color
		var wp3 := Vector3(wp2.x * PX_TO_M, 0.02, wp2.y * PX_TO_M)
		_add_cyl(stage, 0.54, 0.60, 0.03, 16, wp3, wmat, false)
		HD2DFurnitureKit.make_hd2d_flat_rug(stage, "gym8_warp_pad.png", wp3 + Vector3(0.0, 0.025, 0.0), Vector2(1.18, 1.18), "Gym8EpochWarpPad")
		HD2DEnvironment.add_omni_glow(stage, wp3 + Vector3(0.0, 0.45, 0.0), wcol, 0.72, 2.8)
	anims.append({ "kind": "pulse_emissive", "mat": dragon_gold, "base": 0.62, "amp": 0.22, "speed": 3.4, "phase": 0.0 })
	anims.append({ "kind": "pulse_emissive", "mat": warp_cyan, "base": 0.72, "amp": 0.24, "speed": 4.0, "phase": 1.0 })

	_build_sanctum_terrace_and_stairs(stage, vault_floor, gold_inlay, brass, dragon_gold, Color("#FFC044"))
	for side: float in [-1.0, 1.0]:
		for ci in range(4):
			var cz := -6.65 + float(ci) * 4.20
			var base_y := SANCTUM_H if ci == 0 else 0.0
			_add_cyl(stage, 0.32, 0.38, 4.75, 8, Vector3(side * 6.55, 2.375, cz), basalt_col)
			HD2DEnvironment.add_box(stage, Vector3(0.92, 0.20, 0.92), Vector3(side * 6.55, base_y + 0.10, cz), brass)
			HD2DEnvironment.add_box(stage, Vector3(0.20, 1.95, 0.26), Vector3(side * 5.75, 3.85, cz), brass, false, Vector3(0.0, 0.0, side * 32.0))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 3.15, SANCTUM_H, -6.75), 1.12, true))
		stage.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side * 2.85, 0.0, 5.25), 1.02, true))

	# Monumental Hand-Crafted HD-2D Imperial Dragon Emblem Wall Crest + Swaying Crimson-Gold Banners!
	HD2DFurnitureKit.make_hd2d_wall_prop(stage, "gym8_dragon_crest.png", Vector3(0.0, 3.18, -8.32), 2.65, 0.0, "Gym8ImperialDragonCrest")
	HD2DEnvironment.add_omni_glow(stage, Vector3(0.0, 3.18, -7.65), Color("#FF9C38"), 1.05, 5.4)
	for side: float in [-1.0, 1.0]:
		var ban_g8 := HD2DEnvironment.make_swaying_prop_quad(
			"res://assets/interiors/dojo_honor_banner.png",
			Vector2(1.18, 2.38),
			Vector3(side * 3.55, 3.10, -8.34),
			true,
			side * 1.4,
			0.024
		)
		stage.add_child(ban_g8)
		stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(side * 2.65, 3.15, -6.55), 1.75, 4.8, Vector3(22.0, -10.0 if side < 0.0 else 10.0, 10.0), Color("#FFD278"), 0.13))
	_add_entry_statues(stage, basalt_col, brass, dragon_gold, 6.625)
	_add_gym_welcome_mat(stage, 7.90, brass, crimson_carpet)
