class_name BasaltCliffCluster
extends Node3D

## Reusable Terraced, Beveled Volcanic Basalt Cliff Cluster (res://scenes/props/BasaltCliffCluster.tscn).
## Replaces flat 90-degree BoxMesh cliff slabs with:
##  - World-triplanar unified texel-density basalt masonry (TEXTURE_FILTER_NEAREST, zero stretching)
##  - Stepped, tapered hexagonal/octagonal basalt buttresses & staggered rock ledges
##  - Overhanging pixel-art moss/grass lip trim along top edges
##  - Protruding stepped basalt boulders along the vertical face
##  - Gently swaying hanging pixel-art vine curtains (Sprite3D + ShaderMaterial)

const SWAY_SHADER_PATH: String = "res://shaders/hd2d_foliage_sway.gdshader"
const FOLIAGE_DIR: String = "res://assets/props/hd2d_foliage/"

@export var segment_length_m: float = 8.0
@export var cliff_height_m: float = 2.75
@export var cliff_depth_m: float = 3.4
@export_enum("south", "west", "east", "north") var face_dir: String = "south"
@export var seed_idx: int = 0
@export var has_moss_top: bool = true
@export var has_vines: bool = true
@export var has_lower_shelf: bool = true
@export var rock_tint: Color = Color(0.36, 0.35, 0.39)
@export var moss_tint: Color = Color(0.44, 0.54, 0.34)

static var _triplanar_rock_cache: Dictionary = {}
static var _triplanar_grass_cache: Dictionary = {}
static var _vine_shader_cache: Shader = null


func _ready() -> void:
	rebuild()


static func spawn_cluster(
	world_pos: Vector3,
	length_m: float,
	height_m: float,
	depth_m: float,
	p_face_dir: String = "south",
	p_seed: int = 0,
	p_lower_shelf: bool = true,
	p_vines: bool = true,
	p_rock_tint: Color = Color(0.36, 0.35, 0.39)
) -> BasaltCliffCluster:
	var c := BasaltCliffCluster.new()
	c.name = "BasaltCliffCluster_%s_%d" % [p_face_dir, p_seed]
	c.position = world_pos
	c.segment_length_m = length_m
	c.cliff_height_m = height_m
	c.cliff_depth_m = depth_m
	c.face_dir = p_face_dir
	c.seed_idx = p_seed
	c.has_lower_shelf = p_lower_shelf
	c.has_vines = p_vines
	c.rock_tint = p_rock_tint
	return c


static func _get_rock_mat(tint: Color) -> StandardMaterial3D:
	var key := "%0.2f_%0.2f_%0.2f" % [tint.r, tint.g, tint.b]
	if _triplanar_rock_cache.has(key):
		return _triplanar_rock_cache[key] as StandardMaterial3D
	var mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png",
		tint,
		Vector3(0.46, 0.46, 0.46),
		0.94,
		true,
		Color.BLACK,
		0.0,
		true,
		1.05
	)
	# World-space triplanar locks unified texel density across every cliff length/angle!
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 8.0
	_triplanar_rock_cache[key] = mat
	return mat


static func _get_grass_mat(tint: Color) -> StandardMaterial3D:
	var key := "%0.2f_%0.2f_%0.2f" % [tint.r, tint.g, tint.b]
	if _triplanar_grass_cache.has(key):
		return _triplanar_grass_cache[key] as StandardMaterial3D
	var mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/lush_grass_hd2d.png",
		tint,
		Vector3(0.42, 0.42, 0.42),
		0.94,
		true,
		Color.BLACK,
		0.0,
		true,
		0.65
	)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_triplanar_sharpness = 8.0
	_triplanar_grass_cache[key] = mat
	return mat


static func _get_vine_shader() -> Shader:
	if _vine_shader_cache == null and ResourceLoader.exists(SWAY_SHADER_PATH):
		_vine_shader_cache = ResourceLoader.load(SWAY_SHADER_PATH) as Shader
	return _vine_shader_cache


func rebuild() -> void:
	for ch in get_children():
		ch.queue_free()

	# Local convention: cliff spans along local X (-length/2 .. +length/2), front face looks toward +Z.
	match face_dir:
		"west":
			rotation_degrees = Vector3(0.0, -90.0, 0.0)
		"east":
			rotation_degrees = Vector3(0.0, 90.0, 0.0)
		"north":
			rotation_degrees = Vector3(0.0, 180.0, 0.0)
		_:
			rotation_degrees = Vector3.ZERO

	var rock_mat := _get_rock_mat(rock_tint)
	var rock_dark := _get_rock_mat(rock_tint.darkened(0.14))
	var grass_mat := _get_grass_mat(moss_tint)
	var half_l := segment_length_m * 0.5
	var front_z := cliff_depth_m * 0.5

	# 1. Recessed organic backing mass (slightly stepped inward so front buttresses create rich depth)
	HD2DEnvironment.add_box(self, Vector3(segment_length_m, cliff_height_m * 0.94, cliff_depth_m * 0.86), Vector3(0.0, cliff_height_m * 0.47, -cliff_depth_m * 0.07), rock_dark)
	if has_moss_top:
		HD2DEnvironment.add_box(self, Vector3(segment_length_m + 0.16, 0.24, cliff_depth_m * 0.92), Vector3(0.0, cliff_height_m - 0.04, -cliff_depth_m * 0.04), grass_mat)

	# 2. Overlapping beveled/tapered basalt column buttresses breaking up the entire straight cliff face!
	var step_x := 1.75
	var col_count := maxi(3, int(ceil(segment_length_m / step_x)))
	for ci in range(col_count):
		var t := (float(ci) + 0.5) / float(col_count)
		var lx := lerpf(-half_l + 0.65, half_l - 0.65, t)
		var h_hash := absi(seed_idx * 37 + ci * 73 + int(round(segment_length_m * 11.0)))
		var col_h := cliff_height_m * lerpf(0.92, 1.06, float(h_hash % 17) / 16.0)
		var r_bot := lerpf(0.92, 1.28, float((h_hash / 5) % 13) / 12.0)
		var r_top := r_bot * lerpf(0.78, 0.89, float((h_hash / 11) % 11) / 10.0)
		var z_jut := front_z - 0.32 + lerpf(-0.22, 0.26, float((h_hash / 3) % 19) / 18.0)

		var col_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = r_top
		cyl.bottom_radius = r_bot
		cyl.height = col_h
		cyl.radial_segments = 7
		col_mi.mesh = cyl
		col_mi.position = Vector3(lx, col_h * 0.5, z_jut)
		col_mi.rotation_degrees = Vector3(0.0, float((h_hash % 7) * 26), 0.0)
		col_mi.material_override = rock_mat if (ci % 2 == 0) else rock_dark
		col_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(col_mi)

		# Rounded overhanging mossy cap pillow on top of each terraced basalt buttress
		if has_moss_top:
			var cap_mi := MeshInstance3D.new()
			var cap_c := CylinderMesh.new()
			cap_c.top_radius = r_top * 1.06
			cap_c.bottom_radius = r_top * 1.12
			cap_c.height = 0.26
			cap_c.radial_segments = 7
			cap_mi.mesh = cap_c
			cap_mi.position = Vector3(lx, col_h + 0.06, z_jut + 0.04)
			cap_mi.rotation_degrees = col_mi.rotation_degrees
			cap_mi.material_override = grass_mat
			cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(cap_mi)

		# Protruding lower/mid stepped basalt rock shelf boulders breaking the base silhouette
		if has_lower_shelf and ((h_hash % 3) != 0):
			var sh_h := cliff_height_m * lerpf(0.32, 0.54, float((h_hash / 7) % 13) / 12.0)
			var sh_r := lerpf(0.62, 0.96, float((h_hash / 13) % 11) / 10.0)
			var sh_mi := MeshInstance3D.new()
			var sh_c := CylinderMesh.new()
			sh_c.top_radius = sh_r * 0.78
			sh_c.bottom_radius = sh_r * 1.04
			sh_c.height = sh_h
			sh_c.radial_segments = 6
			sh_mi.mesh = sh_c
			sh_mi.position = Vector3(lx + lerpf(-0.30, 0.30, float(h_hash % 9) / 8.0), sh_h * 0.5, z_jut + r_bot * 0.62)
			sh_mi.rotation_degrees = Vector3(0.0, float((h_hash % 9) * 20), 0.0)
			sh_mi.material_override = rock_mat
			sh_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(sh_mi)
			if has_moss_top and sh_h >= 0.85:
				var scap := MeshInstance3D.new()
				var scc := CylinderMesh.new()
				scc.top_radius = sh_r * 0.84
				scc.bottom_radius = sh_r * 0.88
				scc.height = 0.16
				scc.radial_segments = 6
				scap.mesh = scc
				scap.position = Vector3(sh_mi.position.x, sh_h + 0.04, sh_mi.position.z)
				scap.rotation_degrees = sh_mi.rotation_degrees
				scap.material_override = grass_mat
				add_child(scap)

	# 3. Overhanging Pixel-Art Moss/Grass Lip Trim along the upper front crest
	if has_moss_top:
		var lip_tex := HD2DEnvironment.load_pixel_tex(FOLIAGE_DIR + "cliff_moss_lip.png")
		if lip_tex != null:
			var lip_span := 2.45
			var lip_cnt := maxi(2, int(ceil(segment_length_m / lip_span)))
			for li in range(lip_cnt):
				var lx := lerpf(-half_l + lip_span * 0.45, half_l - lip_span * 0.45, (float(li) + 0.5) / float(lip_cnt))
				var sp := Sprite3D.new()
				sp.name = "MossLip_%d" % li
				sp.texture = lip_tex
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.shaded = true
				sp.double_sided = true
				sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				sp.alpha_scissor_threshold = 0.50
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sp.pixel_size = lip_span / maxf(1.0, float(lip_tex.get_width()))
				sp.position = Vector3(lx, cliff_height_m - 0.14, front_z + 0.62)
				sp.flip_h = (li % 2 == 1)
				add_child(sp)

	# 4. Gently Swaying Hanging Pixel-Art Vine Curtains draped down the basalt cliff face
	if has_vines:
		var vine_a := HD2DEnvironment.load_pixel_tex(FOLIAGE_DIR + "hanging_vines_a.png")
		var vine_b := HD2DEnvironment.load_pixel_tex(FOLIAGE_DIR + "hanging_vines_b.png")
		var v_shader := _get_vine_shader()
		var vine_cnt := maxi(1, int(floor(segment_length_m / 3.6)))
		for vi in range(vine_cnt):
			var vh := absi(seed_idx * 29 + vi * 53)
			var tex := vine_a if (vh % 2 == 0) else vine_b
			if tex == null:
				continue
			var lx := lerpf(-half_l + 1.1, half_l - 1.1, (float(vi) + 0.5) / float(vine_cnt)) + lerpf(-0.4, 0.4, float(vh % 7) / 6.0)
			var v_h_m := clampf(cliff_height_m * lerpf(0.56, 0.80, float(vh % 11) / 10.0), 1.2, 2.45)
			var sp := Sprite3D.new()
			sp.name = "HangingVines_%d" % vi
			sp.texture = tex
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.shaded = true
			sp.double_sided = true
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sp.alpha_scissor_threshold = 0.50
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var tex_h := maxf(1.0, float(tex.get_height()))
			sp.pixel_size = v_h_m / tex_h
			# Anchor top of vine curtain right beneath the mossy cliff lip!
			sp.offset = Vector2(0.0, -tex_h * 0.48)
			sp.position = Vector3(lx, cliff_height_m - 0.04, front_z + 0.68)
			sp.flip_h = ((vh / 3) % 2 == 1)
			if v_shader != null:
				var sm := ShaderMaterial.new()
				sm.shader = v_shader
				sm.set_shader_parameter("albedo_tex", tex)
				sm.set_shader_parameter("tint_color", Color.WHITE)
				sm.set_shader_parameter("sway_speed", 1.35)
				sm.set_shader_parameter("sway_strength", 0.065)
				sm.set_shader_parameter("phase_offset", float(vh % 100) * 0.12)
				sm.set_shader_parameter("anchor_bottom", 0.0) # Top-anchored vine sway!
				sp.material_override = sm
			add_child(sp)
