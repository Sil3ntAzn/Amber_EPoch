class_name HD2DFurnitureKit
extends RefCounted

## AAA Octopath Traveler II / Dragon Quest III HD-2D Furniture & Prop Builder Kit.
## Renders crisp hand-crafted 16-bit/32-bit HD-2D pixel-art furniture sprites
## (beds, tufted couches, armchairs, Med-Bay waiting benches, coffee tables,
## dining tables, spindle chairs, study desks, nightstands, bookshelves, retro TVs,
## vintage refrigerators, kitchen hearths, floor lamps, wall clocks, herb racks,
## potted prehistoric plants, wall-mounted PCs, and braided woven rugs) with
## strict TEXTURE_FILTER_NEAREST, alpha-scissor 3D shadow casting, natural room
## lighting (shaded = true), grounded soft contact shadows, and warm lamp lights.

const HD2D_FURN_DIR: String = "res://assets/sprites/furniture_hd2d/"
const HD2D_TEX_DIR: String = "res://assets/textures/hd2d_furniture/"


static func _add_cyl(
	parent: Node3D,
	top_r: float,
	bot_r: float,
	h: float,
	pos: Vector3,
	mat: Material,
	segs: int = 10,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_sh: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_sphere(
	parent: Node3D,
	r: float,
	pos: Vector3,
	mat: Material,
	scale_v: Vector3 = Vector3.ONE,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_sh: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 10
	sm.rings = 6
	mi.mesh = sm
	mi.position = pos
	mi.scale = scale_v
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_capsule(
	parent: Node3D,
	r: float,
	h: float,
	pos: Vector3,
	mat: Material,
	scale_v: Vector3 = Vector3.ONE,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_sh: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = r
	cap.height = h
	cap.radial_segments = 10
	cap.rings = 5
	mi.mesh = cap
	mi.position = pos
	mi.scale = scale_v
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _make_brass_mat() -> StandardMaterial3D:
	var m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.66, 0.30), Vector3.ONE, 0.42, true)
	m.metallic = 0.40
	return m


static func _make_ceramic_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.28
	m.metallic = 0.04
	return m


static func _norm_yaw_180(deg: float) -> float:
	var a := fposmod(deg + 180.0, 360.0) - 180.0
	return a


# ==============================================================================
# CORE HD-2D SPRITE-PROP MOUNTING HELPERS (Crisp Nearest-Neighbor + Ground Shadow)
# ==============================================================================
static func make_hd2d_prop_sprite(
	parent: Node3D,
	file_name: String,
	world_pos: Vector3,
	max_w_m: float,
	max_h_m: float,
	tilt_x_deg: float = -12.0,
	flip_h: bool = false,
	shadow_size: Vector2 = Vector2.ZERO,
	shadow_alpha: float = 0.38,
	node_name: String = "HD2DProp"
) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = world_pos
	parent.add_child(root)

	var tex := HD2DEnvironment.load_pixel_tex(HD2D_FURN_DIR + file_name)
	if tex != null:
		var tw := maxi(1, tex.get_width())
		var th := maxi(1, tex.get_height())
		var px_sz := minf(max_w_m / float(tw), max_h_m / float(th))
		var sp := Sprite3D.new()
		sp.name = node_name + "Sprite"
		sp.texture = tex
		sp.centered = false
		sp.offset = Vector2(-float(tw) * 0.5, 0.0)
		sp.pixel_size = px_sz
		sp.flip_h = flip_h
		sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		sp.rotation_degrees = Vector3(tilt_x_deg, 0.0, 0.0)
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.alpha_scissor_threshold = 0.50
		sp.shaded = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.position = Vector3(0.0, 0.015, 0.0)
		root.add_child(sp)
	if shadow_size.x > 0.05 and shadow_size.y > 0.05:
		HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.010, 0.03), shadow_size, shadow_alpha)
	return root


static func make_hd2d_flat_rug(
	parent: Node3D,
	file_name: String,
	world_pos: Vector3,
	size_xz: Vector2,
	node_name: String = "HD2DWovenRug"
) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.name = node_name
	sp.set_meta("no_contact_shadow", true)
	var tex := HD2DEnvironment.load_pixel_tex(HD2D_FURN_DIR + file_name)
	if tex != null:
		var tw := maxi(1, tex.get_width())
		var th := maxi(1, tex.get_height())
		sp.texture = tex
		sp.pixel_size = minf(size_xz.x / float(tw), size_xz.y / float(th))
	sp.centered = true
	sp.position = world_pos
	sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.50
	sp.shaded = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sp)
	return sp


static func make_hd2d_wall_prop(
	parent: Node3D,
	file_name: String,
	world_pos: Vector3,
	width_m: float,
	yaw_deg: float = 0.0,
	node_name: String = "HD2DWallProp"
) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.name = node_name
	sp.set_meta("no_contact_shadow", true)
	var tex := HD2DEnvironment.load_pixel_tex(HD2D_FURN_DIR + file_name)
	if tex != null:
		var tw := maxi(1, tex.get_width())
		sp.texture = tex
		sp.pixel_size = width_m / float(tw)
	sp.centered = true
	sp.position = world_pos
	sp.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.50
	sp.shaded = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(sp)
	return sp


# ==============================================================================
# NEW HERO HD-2D PROP BUILDERS (Potted Plants, Floor Lamps & Kitchen Hearths!)
# ==============================================================================
static func build_potted_plant(
	parent: Node3D,
	world_pos: Vector3,
	variant_idx: int = 0,
	scale_m: float = 1.0
) -> Node3D:
	var v := absi(variant_idx) % 3
	var fname := "potted_cycad_fern.png"
	var w_m := 0.96 * scale_m
	var h_m := 1.08 * scale_m
	if v == 1:
		fname = "potted_monstera_celadon.png"
		w_m = 0.88 * scale_m
		h_m = 1.08 * scale_m
	elif v == 2:
		fname = "potted_bonsai_amber.png"
		w_m = 0.82 * scale_m
		h_m = 0.80 * scale_m
	var root := make_hd2d_prop_sprite(
		parent, fname, world_pos, w_m, h_m,
		-10.0, false, Vector2(0.72 * scale_m, 0.52 * scale_m), 0.42, "HD2DPottedPlant"
	)
	if v == 2:
		HD2DEnvironment.add_omni_glow(root, Vector3(0.18 * scale_m, 0.36 * scale_m, 0.14), Color("#FFD278"), 0.36, 1.8)
	return root


static func build_floor_lamp(
	parent: Node3D,
	world_pos: Vector3,
	scale_m: float = 1.0,
	add_glow: bool = true
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "floor_lamp_brass.png", world_pos,
		0.62 * scale_m, 1.50 * scale_m,
		-6.0, false, Vector2(0.56 * scale_m, 0.42 * scale_m), 0.36, "HD2DFloorLamp"
	)
	if add_glow:
		HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 1.24 * scale_m, 0.22), Color("#FFD27E"), 0.84, 3.8)
	return root


static func build_kitchen_hearth_stove(
	parent: Node3D,
	world_pos: Vector3,
	width_m: float = 2.10,
	add_steam: bool = true
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "kitchen_hearth_stove.png", world_pos,
		width_m, width_m * 0.84,
		-8.0, false, Vector2(width_m * 1.02, 0.88), 0.40, "HD2DKitchenHearth"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(width_m * 0.16, 0.72, 0.42), Color("#FFA848"), 0.72, 3.6)
	if add_steam:
		var steam := HD2DEnvironment.build_chimney_smoke_gpu(Vector3(width_m * 0.18, 1.18, 0.04), 0.72, true)
		steam.name = "KitchenHearthSteamGPU"
		root.add_child(steam)
	return root


# ==============================================================================
# 1. HD-2D FOUR-POSTER QUILTED BED (Amber Patchwork or Botanical Cottage Quilt!)
# ==============================================================================
static func build_bed(
	parent: Node3D,
	center: Vector3,
	length_x: float,
	width_z: float,
	_frame_mat: Material,
	_trim_mat: Material,
	quilt_mat: Material,
	_pillow_mat: Material,
	head_side_x: float = -1.0
) -> Node3D:
	var is_botanical := false
	if quilt_mat != null and quilt_mat.has_meta("is_botanical_quilt"):
		is_botanical = bool(quilt_mat.get_meta("is_botanical_quilt"))
	elif quilt_mat is StandardMaterial3D:
		var qcol := (quilt_mat as StandardMaterial3D).albedo_color
		if qcol.g > qcol.r * 1.05:
			is_botanical = true
	var fname := "bed_botanical_vertical.png" if is_botanical else "bed_amber_vertical.png"
	var max_w := clampf(length_x * 0.88, 1.24, 1.56)
	var max_h := clampf(length_x * 1.06, 1.52, 1.84)
	return make_hd2d_prop_sprite(
		parent, fname, center + Vector3(0.0, 0.0, width_z * 0.10),
		max_w, max_h,
		-14.0, false, Vector2(max_w + 0.14, width_z + 0.18), 0.42, "HD2DSculptedBed"
	)


# ==============================================================================
# 2. HD-2D FARMHOUSE DINING TABLE + SPINDLE-BACK WOODEN CHAIRS
# ==============================================================================
static func build_dining_table(
	parent: Node3D,
	center: Vector3,
	size_xz: Vector2,
	_height_m: float,
	_top_mat: Material,
	_leg_mat: Material,
	_runner_mat: Material = null,
	top_node_name: String = ""
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "dining_table_oak.png", center + Vector3(0.0, 0.0, 0.08),
		size_xz.x * 1.12, size_xz.x * 0.80,
		-16.0, false, Vector2(size_xz.x + 0.18, size_xz.y + 0.18), 0.38, "HD2DDiningTable"
	)
	if not top_node_name.is_empty():
		var marker := Node3D.new()
		marker.name = top_node_name
		marker.position = Vector3(0.0, 0.62, 0.0)
		root.add_child(marker)
	return root


static func add_dining_tableware(
	_table_root: Node3D,
	_top_y: float,
	_bowl_mat: Material,
	_berry_red_mat: Material,
	_berry_gold_mat: Material,
	_berry_green_mat: Material
) -> void:
	# Tableware (carved berry bowl, plates, cutlery, mugs & crimson runner) is baked crisply into dining_table_oak.png!
	pass


static func build_wooden_chair(
	parent: Node3D,
	center: Vector3,
	facing_yaw_deg: float,
	_frame_mat: Material,
	_seat_mat: Material,
	_cushion_mat: Material = null
) -> Node3D:
	var yaw := _norm_yaw_180(facing_yaw_deg)
	var is_back := absf(yaw) >= 90.0
	var fname := "chair_oak_back.png" if is_back else "chair_oak_front.png"
	return make_hd2d_prop_sprite(
		parent, fname, center,
		0.50, 0.86,
		-10.0, false, Vector2(0.42, 0.38), 0.32, "HD2DWoodenChair"
	)


# ==============================================================================
# 3. HD-2D PLUSH TUFTED SOFA, EMERALD WINGBACK ARMCHAIR & MED-BAY WAITING COUCH
# ==============================================================================
static func build_plush_sofa(
	parent: Node3D,
	center: Vector3,
	width_x: float,
	depth_z: float,
	facing_yaw_deg: float,
	_wood_mat: Material,
	_fabric_mat: Material,
	_pillow_accent_mat: Material = null,
	seat_count: int = 2
) -> Node3D:
	var yaw := _norm_yaw_180(facing_yaw_deg)
	if seat_count <= 1:
		# Strictly 4-way cardinal Pokémon Emerald Wingback Armchair (ZERO diagonal angles!)
		var fname_arm := "armchair_emerald_front.png"
		var flip_arm := false
		if absf(yaw) >= 135.0:
			fname_arm = "armchair_emerald_back.png"
		elif absf(yaw) >= 45.0:
			fname_arm = "armchair_emerald_side.png"
			flip_arm = (yaw > 0.0) # Default side sprite faces straight West (-X); flip for East (+X)!
		return make_hd2d_prop_sprite(
			parent, fname_arm, center + Vector3(0.0, 0.0, 0.08),
			maxf(width_x * 1.28, 0.88), 1.06,
			-10.0, flip_arm, Vector2(maxf(width_x, 0.72), maxf(depth_z, 0.66)), 0.42, "HD2DArmchair"
		)
	var is_back := absf(yaw) >= 135.0
	var fname := "sofa_crimson_back.png" if is_back else "sofa_crimson_front.png"
	return make_hd2d_prop_sprite(
		parent, fname, center + Vector3(0.0, 0.0, 0.08),
		width_x * 1.14, 1.02 if not is_back else 0.94,
		-14.0, false, Vector2(width_x + 0.14, depth_z + 0.14), 0.42, "HD2DPlushSofa"
	)


static func build_lounge_bench(
	parent: Node3D,
	center: Vector3,
	width_x: float,
	depth_z: float,
	facing_yaw_deg: float,
	_wood_mat: Material,
	_seat_pad_mat: Material
) -> Node3D:
	var yaw := _norm_yaw_180(facing_yaw_deg)
	var is_back := absf(yaw) >= 135.0
	var fname := "sofa_crimson_back.png" if is_back else "medbay_bench_crimson.png"
	return make_hd2d_prop_sprite(
		parent, fname, center + Vector3(0.0, 0.0, 0.06),
		width_x * 1.12, 1.04 if not is_back else 0.92,
		-14.0, false, Vector2(width_x + 0.14, depth_z + 0.14), 0.40, "HD2DLoungeBench"
	)


# ==============================================================================
# 4. HD-2D STUDY DESK, NIGHTSTAND, COFFEE TABLE & RETRO TV CONSOLE
# ==============================================================================
static func build_study_desk(
	parent: Node3D,
	center: Vector3,
	width_x: float,
	depth_z: float,
	_height_m: float,
	_top_mat: Material,
	_body_mat: Material
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "study_desk_oak.png", center + Vector3(0.0, 0.0, depth_z * 0.12),
		width_x * 1.02, clampf(width_x * 0.86, 1.02, 1.48),
		-12.0, false, Vector2(width_x + 0.12, depth_z + 0.12), 0.40, "HD2DStudyDesk"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(width_x * 0.30, 1.12, 0.20), Color("#B8FFC8"), 0.42, 2.4)
	return root


static func build_nightstand(
	parent: Node3D,
	center: Vector3,
	width_x: float,
	depth_z: float,
	_height_m: float,
	_top_mat: Material,
	_body_mat: Material
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "nightstand_lamp.png", center + Vector3(0.0, 0.0, 0.06),
		maxf(width_x * 1.18, 0.66), 1.12,
		-10.0, false, Vector2(width_x + 0.12, depth_z + 0.12), 0.36, "HD2DNightstand"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.98, 0.24), Color("#FFD078"), 0.62, 2.8)
	return root


static func build_coffee_table(
	parent: Node3D,
	center: Vector3,
	size_xz: Vector2,
	_height_m: float,
	_top_mat: Material,
	_leg_mat: Material
) -> Node3D:
	return make_hd2d_prop_sprite(
		parent, "coffee_table_walnut.png", center + Vector3(0.0, 0.0, 0.06),
		size_xz.x * 1.18, size_xz.x * 0.82,
		-18.0, false, Vector2(size_xz.x + 0.14, size_xz.y + 0.14), 0.34, "HD2DCoffeeTable"
	)


static func build_tv_console(
	parent: Node3D,
	center: Vector3,
	width_x: float,
	depth_z: float,
	_stand_h: float,
	_wood_mat: Material,
	_dark_mat: Material,
	_tv_slate_mat: Material,
	_screen_mat: Material
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "tv_console_retro.png", center + Vector3(0.0, 0.0, 0.06),
		width_x * 1.08, 1.40,
		-8.0, false, Vector2(width_x + 0.12, depth_z + 0.12), 0.38, "HD2DTVConsole"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.88, 0.38), Color("#90D8FF"), 0.34, 2.2)
	return root


# ==============================================================================
# 5. HD-2D RETRO FRIDGE, GRAND BOOKSHELF, ROUND CAFE TABLE, BAR STOOL & SHOE RACK
# ==============================================================================
static func build_retro_fridge(
	parent: Node3D,
	center: Vector3,
	_cream_mat: Material = null,
	_trim_mat: Material = null
) -> Node3D:
	return make_hd2d_prop_sprite(
		parent, "retro_fridge_cream.png", center + Vector3(0.0, 0.0, 0.08),
		0.96, 1.72,
		-8.0, false, Vector2(0.88, 0.72), 0.42, "HD2DRetroFridge"
	)


static func build_bookshelf_3d(
	parent: Node3D,
	center: Vector3,
	width_x: float,
	height_y: float,
	depth_z: float,
	_wood_mat: Material,
	_dark_mat: Material,
	_seed_idx: int = 0,
	rot_y_deg: float = 0.0
) -> Node3D:
	if absf(rot_y_deg) < 25.0:
		# Front-facing grand illustrated oak bookcase with trailing ivy, scrolls & brass globe!
		return make_hd2d_prop_sprite(
			parent, "bookshelf_oak_grand.png", center + Vector3(0.0, 0.0, 0.08),
			width_x * 1.14, height_y * 1.08,
			-6.0, false, Vector2(width_x + 0.14, depth_z + 0.14), 0.38, "HD2DBookshelf3D"
		)

	# Side-wall angled bookcase (West/East walls in Med-Bay!): sculpted silk-walnut 3D cabinet
	# with our crisp hand-illustrated bookshelf_oak_grand.png art mapped onto the recessed front face!
	var root := Node3D.new()
	root.name = "HD2DBookshelf3D"
	root.position = center
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(root)

	var walnut_fine := HD2DEnvironment.make_walnut_cabinet_mat()
	var hz := depth_z * 0.5
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.012, 0.0), Vector2(width_x + 0.16, depth_z + 0.16), 0.38)
	HD2DEnvironment.add_box(root, Vector3(width_x, height_y, depth_z - 0.04), Vector3(0.0, height_y * 0.5, -0.02), walnut_fine)
	HD2DEnvironment.add_box(root, Vector3(width_x + 0.08, 0.08, depth_z + 0.05), Vector3(0.0, height_y + 0.02, 0.0), walnut_fine)
	HD2DEnvironment.add_box(root, Vector3(width_x + 0.04, 0.08, depth_z + 0.02), Vector3(0.0, 0.04, 0.0), walnut_fine)
	var btex := HD2DEnvironment.load_pixel_tex(HD2D_FURN_DIR + "bookshelf_oak_grand.png")
	if btex != null:
		var fmat := StandardMaterial3D.new()
		fmat.albedo_texture = btex
		fmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		fmat.alpha_scissor_threshold = 0.5
		fmat.roughness = 0.78
		HD2DEnvironment.add_quad_screen(root, Vector2(width_x * 1.02, height_y * 1.02), Vector3(0.0, height_y * 0.52, hz - 0.01), fmat)
	return root


static func build_pedestal_cafe_table(
	parent: Node3D,
	center: Vector3,
	radius_m: float,
	_height_m: float,
	_top_mat: Material,
	_leg_mat: Material
) -> Node3D:
	return make_hd2d_prop_sprite(
		parent, "cafe_table_round.png", center + Vector3(0.0, 0.0, 0.04),
		maxf(radius_m * 2.45, 0.94), 1.12,
		-14.0, false, Vector2(radius_m * 2.1, radius_m * 1.8), 0.36, "HD2DCafeTable"
	)


static func build_bar_stool(
	parent: Node3D,
	center: Vector3,
	wood_mat: Material,
	_cushion_mat: Material
) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DBarStool"
	root.position = center
	parent.add_child(root)
	var brass := _make_brass_mat()
	var velvet := HD2DEnvironment.make_velvet_mat(false)
	var walnut := HD2DEnvironment.make_walnut_cabinet_mat()
	for ang_d: float in [45.0, 135.0, 225.0, 315.0]:
		var rad := deg_to_rad(ang_d)
		_add_cyl(root, 0.018, 0.015, 0.44, Vector3(cos(rad) * 0.11, 0.22, sin(rad) * 0.11), walnut, 6, Vector3(sin(rad) * 8.0, 0.0, -cos(rad) * 8.0))
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.10
	tm.outer_radius = 0.12
	tm.rings = 14
	tm.ring_segments = 6
	ring.mesh = tm
	ring.position = Vector3(0.0, 0.16, 0.0)
	ring.material_override = brass
	root.add_child(ring)
	_add_cyl(root, 0.16, 0.15, 0.045, Vector3(0.0, 0.44, 0.0), wood_mat, 12)
	_add_cyl(root, 0.145, 0.155, 0.055, Vector3(0.0, 0.485, 0.0), velvet, 12)
	return root


static func build_shoe_rack(
	parent: Node3D,
	center: Vector3,
	_wood_mat: Material
) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DShoeRack"
	root.position = center
	parent.add_child(root)
	var walnut := HD2DEnvironment.make_walnut_cabinet_mat()
	for sx: float in [-0.28, 0.28]:
		for sz: float in [-0.11, 0.11]:
			_add_cyl(root, 0.018, 0.016, 0.30, Vector3(sx, 0.15, sz), walnut, 6)
	for sy: float in [0.09, 0.24]:
		HD2DEnvironment.add_box(root, Vector3(0.60, 0.028, 0.24), Vector3(0.0, sy, 0.0), walnut)
	var red_sh := _make_ceramic_mat(Color("#C83430"))
	var brn_sh := _make_ceramic_mat(Color("#6E462C"))
	var sole := _make_ceramic_mat(Color("#EDE8DC"))
	for i in range(2):
		var sx := -0.14 + float(i) * 0.28
		var sm := red_sh if i == 0 else brn_sh
		for ox: float in [-0.045, 0.045]:
			_add_capsule(root, 0.034, 0.14, Vector3(sx + ox, 0.295, 0.0), sm, Vector3(1.0, 0.78, 1.0), Vector3(90.0, 0.0, 0.0), false)
			HD2DEnvironment.add_box(root, Vector3(0.068, 0.018, 0.14), Vector3(sx + ox, 0.265, 0.0), sole, false)
	return root


# ==============================================================================
# 6. HD-2D WALL-MOUNTED POKÉMON CENTER PC WORKSTATION (Flush against North Wall!)
# ==============================================================================
static func build_wall_pc_terminal(
	parent: Node3D,
	wall_base_pos: Vector3,
	facing_yaw_deg: float,
	_screen_mat: Material
) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DWallPCTerminal"
	root.position = wall_base_pos
	root.rotation_degrees = Vector3(0.0, facing_yaw_deg, 0.0)
	parent.add_child(root)
	make_hd2d_prop_sprite(
		root, "wall_pc_medbay.png", Vector3(0.0, 0.0, 0.16),
		1.26, 1.56,
		-4.0, false, Vector2(1.04, 0.60), 0.36, "HD2DWallPCProp"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 1.18, 0.44), Color(0.32, 0.86, 0.98), 0.54, 2.4)
	return root


# ==============================================================================
# 7. HD-2D BEDROOM PC DESK, HEARTH, LAB, MART, DOJO, ARCADE & GYM STATUE HELPERS
# ==============================================================================
static func build_bedroom_pc_desk(
	parent: Node3D,
	center: Vector3,
	width_x: float = 2.02,
	depth_z: float = 0.94
) -> Node3D:
	## Classic Pokémon Trainer Oak Study Desk with Retro CRT PC, Keyboard, Banker's Lamp & Seated Poké Ball!
	var root := make_hd2d_prop_sprite(
		parent, "bedroom_pc_desk.png", center + Vector3(0.0, 0.0, depth_z * 0.14),
		width_x * 1.04, clampf(width_x * 0.98, 1.48, 2.02),
		-10.0, false, Vector2(width_x + 0.12, depth_z + 0.12), 0.40, "HD2DBedroomPCDesk"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(-width_x * 0.24, 1.18, 0.28), Color("#6CE0FF"), 0.42, 2.2)
	HD2DEnvironment.add_omni_glow(root, Vector3(width_x * 0.30, 1.24, 0.24), Color("#B8FFC8"), 0.44, 2.4)
	return root


static func build_stone_fireplace(
	parent: Node3D,
	world_pos: Vector3,
	height_m: float = 2.15,
	anims: Array[Dictionary] = []
) -> Node3D:
	## Hand-crafted HD-2D Carved Stone Fireplace & Crackling Hearth with warm flickering firelight!
	var root := make_hd2d_prop_sprite(
		parent, "stone_fireplace_hearth.png", world_pos + Vector3(0.0, 0.0, 0.14),
		height_m * 0.94, height_m,
		-4.0, false, Vector2(height_m * 0.96, 0.78), 0.44, "HD2DStoneFireplace"
	)
	var fl := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, height_m * 0.34, 0.62), Color("#FF9B3E"), 1.28, 5.2)
	anims.append({ "kind": "flicker_light", "light": fl, "base": 1.28, "amp": 0.22, "speed": 6.6, "phase": world_pos.x })
	return root


static func build_gym_guardian_statue(
	parent: Node3D,
	world_pos: Vector3,
	flip_h: bool = false,
	height_m: float = 1.78
) -> Node3D:
	## Heroic HD-2D Carved Obsidian & Gold Prehistoric Guardian Gym Entrance Statue!
	var root := make_hd2d_prop_sprite(
		parent, "gym_guardian_statue.png", world_pos + Vector3(0.0, 0.0, 0.06),
		height_m * 0.86, height_m,
		-8.0, flip_h, Vector2(1.06, 0.86), 0.50, "HD2DGymGuardianStatue"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, height_m * 0.36, 0.42), Color("#FFBA42"), 0.48, 2.6)
	return root


static func build_lab_cryo_cylinder(
	parent: Node3D,
	world_pos: Vector3,
	is_cyan: bool = false,
	height_m: float = 2.28
) -> Node3D:
	var fname := "lab_cryo_cyan.png" if is_cyan else "lab_cryo_ammonite.png"
	var root := make_hd2d_prop_sprite(
		parent, fname, world_pos + Vector3(0.0, 0.0, 0.08),
		height_m * 0.56, height_m,
		-6.0, is_cyan, Vector2(0.96, 0.78), 0.46, "HD2DLabCryoCylinder"
	)
	var gcol := Color("#4CE4FF") if is_cyan else Color("#FFB444")
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, height_m * 0.55, 0.46), gcol, 0.82, 3.8)
	return root


static func build_lab_revival_console(
	parent: Node3D,
	world_pos: Vector3,
	width_m: float = 2.18
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "lab_revival_console.png", world_pos + Vector3(0.0, 0.0, 0.12),
		width_m, width_m * 0.86,
		-8.0, false, Vector2(width_m + 0.14, 1.02), 0.44, "HD2DLabRevivalConsole"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 1.24, 0.44), Color("#6CE6FF"), 0.64, 3.4)
	return root


static func build_lab_server_rack(
	parent: Node3D,
	world_pos: Vector3,
	height_m: float = 2.02
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "lab_server_mainframe.png", world_pos + Vector3(0.0, 0.0, 0.08),
		height_m * 0.50, height_m,
		-6.0, false, Vector2(1.06, 0.72), 0.44, "HD2DLabServerRack"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, height_m * 0.62, 0.40), Color("#68E0FF"), 0.52, 2.8)
	return root


static func build_fossil_vitrine(
	parent: Node3D,
	world_pos: Vector3,
	height_m: float = 1.76,
	node_name: String = "HD2DFossilVitrine"
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "lab_fossil_vitrine.png", world_pos + Vector3(0.0, 0.0, 0.06),
		height_m * 0.66, height_m,
		-6.0, false, Vector2(1.06, 0.82), 0.46, node_name
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, height_m * 0.64, 0.40), Color("#FFE294"), 0.66, 3.2)
	return root


static func build_arcade_cabinet(
	parent: Node3D,
	world_pos: Vector3,
	glow_col: Color = Color("#68E4FF"),
	height_m: float = 1.82
) -> Node3D:
	var root := make_hd2d_prop_sprite(
		parent, "arcade_cabinet_retro.png", world_pos + Vector3(0.0, 0.0, 0.08),
		height_m * 0.58, height_m,
		-8.0, false, Vector2(1.18, 0.88), 0.46, "HD2DArcadeCabinet"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, height_m * 0.66, 0.48), glow_col, 0.54, 2.8)
	return root


static func build_bedroom_stairs_down(
	parent: Node3D,
	world_pos: Vector3,
	width_m: float = 1.96,
	height_m: float = 1.56
) -> Node3D:
	## Hand-crafted HD-2D Carved Oak & Crimson-Carpeted Descending Stairwell (zero blocky timber cubes!).
	return make_hd2d_prop_sprite(
		parent, "stairs_bedroom_down.png", world_pos + Vector3(0.0, 0.0, 0.10),
		width_m, height_m,
		-14.0, false, Vector2(width_m + 0.12, 1.14), 0.44, "HD2DBedroomStairsDown"
	)


static func build_wardrobe_dresser(
	parent: Node3D,
	world_pos: Vector3,
	width_m: float = 1.24,
	height_m: float = 1.20
) -> Node3D:
	## Hand-crafted HD-2D Trainer's Oak Trophy Dresser (championship cup, scarf & framed photo).
	return make_hd2d_prop_sprite(
		parent, "bedroom_wardrobe_dresser.png", world_pos + Vector3(0.0, 0.0, 0.08),
		width_m, height_m,
		-8.0, false, Vector2(width_m + 0.10, 0.68), 0.38, "HD2DWardrobeDresser"
	)


static func build_gym_reset_pedestal(
	parent: Node3D,
	world_pos: Vector3,
	height_m: float = 1.12
) -> Node3D:
	## Hand-crafted HD-2D Carved Basalt Gym Puzzle Reset Pedestal topped with glowing Amber Orb!
	var root := make_hd2d_prop_sprite(
		parent, "gym_reset_pedestal.png", world_pos + Vector3(0.0, 0.0, 0.04),
		height_m * 0.92, height_m,
		-10.0, false, Vector2(0.84, 0.64), 0.46, "HD2DGymResetPedestal"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, height_m * 0.80, 0.28), Color("#FFB838"), 0.72, 2.8)
	return root


static func build_game_corner_stool(
	parent: Node3D,
	world_pos: Vector3,
	height_m: float = 0.70
) -> Node3D:
	return make_hd2d_prop_sprite(
		parent, "game_corner_stool.png", world_pos,
		height_m * 0.64, height_m,
		-8.0, false, Vector2(0.44, 0.36), 0.34, "HD2DGameCornerStool"
	)


static func build_game_corner_slot(
	parent: Node3D,
	world_pos: Vector3,
	glow_col: Color = Color("#FFB020"),
	height_m: float = 1.50,
	with_stool: bool = true
) -> Node3D:
	## Classic Pokémon Game Corner 777 Slot Machine with brass-and-velvet casino stool!
	var root := make_hd2d_prop_sprite(
		parent, "game_corner_slot_machine.png", world_pos + Vector3(0.0, 0.0, 0.06),
		height_m * 0.70, height_m,
		-8.0, false, Vector2(1.06, 0.78), 0.44, "HD2DGameCornerSlot"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, height_m * 0.64, 0.44), glow_col, 0.56, 2.6)
	if with_stool:
		build_game_corner_stool(root, Vector3(0.0, 0.0, 0.56), 0.68)
	return root


static func build_game_corner_card_table(
	parent: Node3D,
	world_pos: Vector3,
	width_m: float = 1.92
) -> Node3D:
	## Classic Pokémon Emerald-Felt Card Game Table ("Dino 21") with cards, chips & stools!
	var root := make_hd2d_prop_sprite(
		parent, "game_corner_card_table.png", world_pos + Vector3(0.0, 0.0, 0.06),
		width_m, width_m * 0.72,
		-14.0, false, Vector2(width_m + 0.14, 1.18), 0.44, "HD2DGameCornerCardTable"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 1.10, 0.25), Color("#FFE294"), 0.52, 3.0)
	build_game_corner_stool(root, Vector3(-0.46, 0.0, 0.58), 0.66)
	build_game_corner_stool(root, Vector3(0.46, 0.0, 0.58), 0.66)
	return root


static func build_game_corner_voltorb_table(
	parent: Node3D,
	world_pos: Vector3,
	width_m: float = 1.74
) -> Node3D:
	## Classic Pokémon Voltorb Flip / Amber Flip 5x5 Illuminated Logic Board Table!
	var root := make_hd2d_prop_sprite(
		parent, "game_corner_voltorb_table.png", world_pos + Vector3(0.0, 0.0, 0.06),
		width_m, width_m * 0.84,
		-14.0, false, Vector2(width_m + 0.12, 1.18), 0.44, "HD2DGameCornerVoltorbTable"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 1.05, 0.28), Color("#FFB840"), 0.62, 3.0)
	build_game_corner_stool(root, Vector3(0.0, 0.0, 0.62), 0.66)
	return root


static func build_game_corner_roulette_table(
	parent: Node3D,
	world_pos: Vector3,
	width_m: float = 1.92
) -> Node3D:
	## Classic Pokémon Game Corner Emerald-Felt Roulette & Spinner Wheel Table!
	var root := make_hd2d_prop_sprite(
		parent, "game_corner_roulette_table.png", world_pos + Vector3(0.0, 0.0, 0.06),
		width_m, width_m * 0.72,
		-14.0, false, Vector2(width_m + 0.14, 1.18), 0.44, "HD2DGameCornerRouletteTable"
	)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 1.06, 0.25), Color("#6CE6B0"), 0.50, 2.8)
	build_game_corner_stool(root, Vector3(-0.46, 0.0, 0.58), 0.66)
	build_game_corner_stool(root, Vector3(0.46, 0.0, 0.58), 0.66)
	return root
