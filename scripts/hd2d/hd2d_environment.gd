class_name HD2DEnvironment
extends RefCounted

## Reusable Vibrant Gen 5 (Black 2 & White 2) × Mesozoic Paleo-Tech ("Amber Epoch")
## HD-2D Diorama Builder. Features high-saturation Gen 5 color grading, ACES tonemap,
## Glow/Bloom, SSAO, subtle tilt-shift DoF, GPUParticles3D amber motes, hexagonal
## basalt columns, glowing amber crystal clusters, cycad palms, giant fossil ribcage
## arches, Pokémon flower beds, and iconic 3D Med-Bay / Tech Mart / Paleo-Lab / House architecture.

const WATER_SHADER_PATH: String = "res://shaders/hd2d_water.gdshader"


static func load_pixel_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


static func make_pixel_mat(
	tex_path: String,
	albedo_tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	roughness: float = 0.86,
	triplanar: bool = false,
	emission_col: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := load_pixel_tex(tex_path)
	if tex != null:
		mat.albedo_texture = tex
	mat.albedo_color = albedo_tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = roughness
	mat.uv1_scale = uv_scale
	if triplanar:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = false
	if emission_energy > 0.01:
		mat.emission_enabled = true
		mat.emission = emission_col
		mat.emission_energy_multiplier = emission_energy
	return mat


static func make_emissive_mat(color: Color, energy: float = 2.4) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.22
	return mat


static func build_world_env_and_sun(
	parent: Node3D,
	preset: String = "basalt_haven",
	focus_dist: float = 12.5
) -> Dictionary:
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02

	# Vibrant Pokémon Black 2 & White 2 color grading (punchy emerald, deep cyan, warm amber!)
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.03
	env.adjustment_contrast = 1.09
	env.adjustment_saturation = 1.26

	var sky_mat := ProceduralSkyMaterial.new()
	var sun_color := Color(1.0, 0.90, 0.66)
	var sun_energy: float = 1.20
	var sun_rot_deg := Vector3(-42.0, -32.0, 0.0)
	var amb_color := Color(0.38, 0.56, 0.78)
	var amb_energy: float = 0.38
	var fog_col := Color(0.56, 0.78, 0.88)
	var fog_density: float = 0.0085
	var glow_int: float = 0.42
	var glow_str: float = 0.72
	var glow_blm: float = 0.14
	var glow_thr: float = 1.25

	match preset:
		"bedroom", "house_f1":
			sky_mat.sky_top_color = Color(0.16, 0.14, 0.16)
			sky_mat.sky_horizon_color = Color(0.32, 0.24, 0.18)
			sky_mat.ground_bottom_color = Color(0.08, 0.06, 0.07)
			sky_mat.ground_horizon_color = Color(0.16, 0.12, 0.11)
			sun_color = Color(1.0, 0.88, 0.64)
			sun_energy = 0.86
			sun_rot_deg = Vector3(-48.0, 24.0, 0.0)
			amb_color = Color(0.68, 0.58, 0.48)
			amb_energy = 0.40
			fog_density = 0.0
			env.adjustment_saturation = 1.20
			glow_int = 0.32
			glow_str = 0.65
			glow_blm = 0.08
			glow_thr = 1.35
		"valencius_lab":
			sky_mat.sky_top_color = Color(0.05, 0.10, 0.18)
			sky_mat.sky_horizon_color = Color(0.10, 0.24, 0.36)
			sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.10)
			sky_mat.ground_horizon_color = Color(0.08, 0.14, 0.22)
			sun_color = Color(0.84, 0.94, 1.0)
			sun_energy = 0.80
			sun_rot_deg = Vector3(-52.0, 18.0, 0.0)
			amb_color = Color(0.32, 0.50, 0.68)
			amb_energy = 0.42
			fog_density = 0.0
			env.adjustment_saturation = 1.24
			glow_int = 0.28
			glow_str = 0.62
			glow_blm = 0.06
			glow_thr = 1.35
		"route_1":
			sky_mat.sky_top_color = Color(0.14, 0.52, 0.92)
			sky_mat.sky_horizon_color = Color(0.68, 0.90, 0.88)
			sky_mat.ground_bottom_color = Color(0.14, 0.32, 0.18)
			sky_mat.ground_horizon_color = Color(0.36, 0.62, 0.42)
			sun_color = Color(1.0, 0.94, 0.72)
			sun_energy = 1.26
			sun_rot_deg = Vector3(-44.0, -24.0, 0.0)
			amb_color = Color(0.36, 0.62, 0.74)
			amb_energy = 0.40
			fog_col = Color(0.58, 0.84, 0.82)
			fog_density = 0.008
		"battle_caldera":
			sky_mat.sky_top_color = Color(0.30, 0.08, 0.10)
			sky_mat.sky_horizon_color = Color(0.96, 0.46, 0.16)
			sky_mat.ground_bottom_color = Color(0.14, 0.06, 0.08)
			sky_mat.ground_horizon_color = Color(0.42, 0.18, 0.12)
			sun_color = Color(1.0, 0.74, 0.40)
			sun_energy = 1.35
			sun_rot_deg = Vector3(-36.0, -34.0, 0.0)
			amb_color = Color(0.62, 0.34, 0.28)
			amb_energy = 0.42
			fog_col = Color(0.72, 0.34, 0.18)
			fog_density = 0.011
			glow_int = 0.50
			glow_blm = 0.16
		"battle_citadel":
			sky_mat.sky_top_color = Color(0.05, 0.10, 0.26)
			sky_mat.sky_horizon_color = Color(0.14, 0.50, 0.72)
			sky_mat.ground_bottom_color = Color(0.05, 0.07, 0.14)
			sky_mat.ground_horizon_color = Color(0.10, 0.26, 0.40)
			sun_color = Color(0.76, 0.94, 1.0)
			sun_energy = 1.28
			sun_rot_deg = Vector3(-38.0, 32.0, 0.0)
			amb_color = Color(0.28, 0.52, 0.78)
			amb_energy = 0.44
			fog_col = Color(0.16, 0.40, 0.58)
			fog_density = 0.010
			glow_int = 0.48
			glow_blm = 0.15
		"battle_route":
			sky_mat.sky_top_color = Color(0.14, 0.48, 0.88)
			sky_mat.sky_horizon_color = Color(0.94, 0.78, 0.52)
			sky_mat.ground_bottom_color = Color(0.16, 0.28, 0.16)
			sky_mat.ground_horizon_color = Color(0.46, 0.54, 0.34)
			sun_color = Color(1.0, 0.90, 0.64)
			sun_energy = 1.32
			sun_rot_deg = Vector3(-38.0, -28.0, 0.0)
			amb_color = Color(0.38, 0.58, 0.74)
			amb_energy = 0.42
			fog_col = Color(0.72, 0.80, 0.72)
			fog_density = 0.0085
			glow_int = 0.46
			glow_blm = 0.15
		_: # basalt_haven (Vibrant Golden-Hour Gen 5 Frontier Town — balanced highlights)
			sky_mat.sky_top_color = Color(0.14, 0.46, 0.86)
			sky_mat.sky_horizon_color = Color(0.98, 0.74, 0.44)
			sky_mat.ground_bottom_color = Color(0.16, 0.26, 0.18)
			sky_mat.ground_horizon_color = Color(0.48, 0.52, 0.38)
			sun_color = Color(1.0, 0.86, 0.58)
			sun_energy = 1.16
			sun_rot_deg = Vector3(-40.0, -34.0, 0.0)
			amb_color = Color(0.38, 0.54, 0.74)
			amb_energy = 0.38
			fog_col = Color(0.82, 0.74, 0.58)
			fog_density = 0.008
			glow_int = 0.36
			glow_str = 0.68
			glow_blm = 0.10
			glow_thr = 1.30

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY if fog_density > 0.0 else Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.08)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb_color
	env.ambient_light_energy = amb_energy

	# Balanced HD-2D Bloom (high HDR threshold keeps bright pixel textures crisp without white-out!) + Grounded SSAO
	env.glow_enabled = true
	env.glow_intensity = glow_int
	env.glow_strength = glow_str
	env.glow_bloom = glow_blm
	env.glow_hdr_threshold = glow_thr
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.ssao_enabled = true
	env.ssao_radius = 0.75
	env.ssao_intensity = 1.40

	if fog_density > 0.0:
		env.fog_enabled = true
		env.fog_light_color = fog_col
		env.fog_density = fog_density
		env.fog_sky_affect = 0.35

	# Delicate HD-2D Tilt-Shift Depth-of-Field
	var cam_attr := CameraAttributesPractical.new()
	cam_attr.dof_blur_far_enabled = true
	cam_attr.dof_blur_far_distance = focus_dist + 5.2
	cam_attr.dof_blur_far_transition = 6.5
	cam_attr.dof_blur_near_enabled = true
	cam_attr.dof_blur_near_distance = maxf(1.8, focus_dist - 4.6)
	cam_attr.dof_blur_near_transition = 3.0
	cam_attr.dof_blur_amount = 0.075

	var we := WorldEnvironment.new()
	we.name = "HD2DWorldEnvironment"
	we.environment = env
	we.camera_attributes = cam_attr
	parent.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "HD2DSunLight"
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.rotation_degrees = sun_rot_deg
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 1.0
	sun.shadow_blur = 1.20
	parent.add_child(sun)

	return { "world_env": we, "sun": sun, "camera_attributes": cam_attr }


static func add_box(
	parent: Node3D,
	sz: Vector3,
	pos: Vector3,
	mat: Material,
	cast_shadows: bool = true,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func add_quad_screen(
	parent: Node3D,
	sz: Vector2,
	pos: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	## Full [0..1, 0..1] UV QuadMesh facing +Z so pixel-art posters, maps, and monitors
	## display their entire artwork crisp and un-cropped (unlike BoxMesh's 3x2 face atlas).
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = sz
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func add_omni_glow(
	parent: Node3D,
	pos: Vector3,
	col: Color,
	energy: float = 1.6,
	radius: float = 4.8,
	shadows: bool = false
) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = col
	light.light_energy = energy
	light.omni_range = radius
	light.omni_attenuation = 1.40
	light.shadow_enabled = shadows
	parent.add_child(light)
	return light


static func build_water_plane(parent: Node3D, sz: Vector2, pos: Vector3, uv_scale: Vector2 = Vector2(6.5, 5.0)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = sz
	mi.mesh = pm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sh := load(WATER_SHADER_PATH) as Shader
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		var wtex := load_pixel_tex("res://assets/tiles/bw2/water_bw2.png")
		if wtex != null:
			sm.set_shader_parameter("water_tex", wtex)
		sm.set_shader_parameter("uv_scale", uv_scale)
		sm.set_shader_parameter("deep_color", Color(0.04, 0.34, 0.56))
		sm.set_shader_parameter("shallow_color", Color(0.14, 0.72, 0.88))
		sm.set_shader_parameter("sky_reflect_color", Color(0.78, 0.96, 1.0))
		sm.set_shader_parameter("sparkle_strength", 1.15)
		mi.material_override = sm
	else:
		mi.material_override = make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", Color(0.22, 0.78, 0.94), Vector3(uv_scale.x, uv_scale.y, 1.0), 0.14)
	parent.add_child(mi)
	return mi


# ==============================================================================
# Iconic Mesozoic Paleo-Tech Setpieces (Amber Epoch Identity)
# ==============================================================================

static func build_amber_crystal_cluster(world_pos: Vector3, scale_mult: float = 1.0, add_light: bool = true) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var amber_core := make_emissive_mat(Color(1.0, 0.54, 0.08), 1.45)
	var amber_bright := make_emissive_mat(Color(1.0, 0.76, 0.18), 1.75)
	var specs: Array[Array] = [
		[Vector3(0.0, 0.42, 0.0), Vector3(0.26, 0.88, 0.26), Vector3(8.0, 15.0, -10.0), true],
		[Vector3(-0.24, 0.28, 0.14), Vector3(0.20, 0.62, 0.20), Vector3(-14.0, 40.0, 22.0), false],
		[Vector3(0.24, 0.30, -0.10), Vector3(0.22, 0.68, 0.22), Vector3(16.0, -25.0, -20.0), false],
		[Vector3(0.06, 0.20, 0.22), Vector3(0.16, 0.44, 0.16), Vector3(24.0, 5.0, 12.0), true],
	]
	for sp in specs:
		var prism := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		var sz: Vector3 = (sp[1] as Vector3) * scale_mult
		cm.top_radius = sz.x * 0.15
		cm.bottom_radius = sz.x * 0.62
		cm.height = sz.y
		cm.radial_segments = 6
		prism.mesh = cm
		prism.position = (sp[0] as Vector3) * scale_mult
		prism.rotation_degrees = sp[2] as Vector3
		prism.material_override = amber_bright if bool(sp[3]) else amber_core
		root.add_child(prism)
	if add_light:
		add_omni_glow(root, Vector3(0.0, 0.65 * scale_mult, 0.0), Color(1.0, 0.72, 0.18), 1.65, 4.2 * scale_mult)
	return root


static func build_hex_basalt_cluster(world_pos: Vector3, scale_mult: float = 1.0, with_amber: bool = true) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var basalt_dark := make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.24, 0.27, 0.35), Vector3(1.5, 2.5, 1.0), 0.84, true)
	var basalt_top := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.32, 0.36, 0.44), Vector3(1.5, 1.5, 1.0), 0.78, true)
	var cols: Array[Array] = [
		[Vector3(0.0, 0.0, 0.0), 0.52, 1.85],
		[Vector3(-0.62, 0.0, 0.24), 0.46, 1.25],
		[Vector3(0.60, 0.0, 0.22), 0.44, 1.45],
		[Vector3(0.18, 0.0, -0.58), 0.48, 2.25],
		[Vector3(-0.46, 0.0, -0.42), 0.42, 0.92],
	]
	for c in cols:
		var h: float = float(c[2]) * scale_mult
		var r: float = float(c[1]) * scale_mult
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r * 0.96
		cm.bottom_radius = r
		cm.height = h
		cm.radial_segments = 6
		mi.mesh = cm
		mi.position = (c[0] as Vector3) * scale_mult + Vector3(0.0, h * 0.5, 0.0)
		mi.material_override = basalt_dark
		root.add_child(mi)
		# Crisp beveled basalt cap rim
		var cap := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = r * 0.92
		cc.bottom_radius = r * 0.98
		cc.height = 0.08 * scale_mult
		cc.radial_segments = 6
		cap.mesh = cc
		cap.position = (c[0] as Vector3) * scale_mult + Vector3(0.0, h + 0.03 * scale_mult, 0.0)
		cap.material_override = basalt_top
		root.add_child(cap)
	if with_amber:
		root.add_child(build_amber_crystal_cluster(Vector3(-0.28, 0.72, 0.38) * scale_mult, 0.78 * scale_mult, true))
	return root


static func build_cycad_palm(world_pos: Vector3, scale_mult: float = 1.0) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var trunk_mat := make_pixel_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color(0.50, 0.34, 0.20), Vector3(1.0, 3.0, 1.0), 0.90, true)
	var frond_dark := make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", Color(0.18, 0.58, 0.24), Vector3(2.0, 1.0, 1.0), 0.82)
	var frond_hi := make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", Color(0.32, 0.80, 0.30), Vector3(2.0, 1.0, 1.0), 0.80)

	# Segmented stout prehistoric cycad trunk
	for seg in range(4):
		var cy := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = (0.30 - float(seg) * 0.035) * scale_mult
		cm.bottom_radius = (0.36 - float(seg) * 0.03) * scale_mult
		cm.height = 0.44 * scale_mult
		cm.radial_segments = 7
		cy.mesh = cm
		cy.position = Vector3(sin(float(seg) * 0.4) * 0.06, (0.22 + float(seg) * 0.40) * scale_mult, 0.0)
		cy.material_override = trunk_mat
		root.add_child(cy)

	# Radial crown of 8 arching prehistoric fern fronds
	var crown_y: float = 1.72 * scale_mult
	for i in range(8):
		var ang_deg: float = float(i) * 45.0
		var rad: float = deg_to_rad(ang_deg)
		var frond_len: float = (1.35 if i % 2 == 0 else 1.08) * scale_mult
		var tilt: float = -22.0 if i % 2 == 0 else -38.0
		var holder := Node3D.new()
		holder.position = Vector3(0.0, crown_y, 0.0)
		holder.rotation_degrees = Vector3(0.0, ang_deg, 0.0)
		add_box(
			holder,
			Vector3(0.42 * scale_mult, 0.07 * scale_mult, frond_len),
			Vector3(0.0, 0.08 * scale_mult, frond_len * 0.46),
			frond_hi if i % 2 == 0 else frond_dark,
			true,
			Vector3(tilt, 0.0, 0.0)
		)
		root.add_child(holder)
		# Small amber seed cone at center of cycad crown
		if i == 0:
			var cone := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 0.22 * scale_mult
			sp.height = 0.36 * scale_mult
			cone.mesh = sp
			cone.position = Vector3(0.0, crown_y + 0.14 * scale_mult, 0.0)
			cone.material_override = make_emissive_mat(Color(0.98, 0.68, 0.18), 0.55)
			root.add_child(cone)
		var _unused := rad
	return root


static func build_fossil_ribcage_arch(world_pos: Vector3, span_w: float = 5.4, arch_h: float = 3.8) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var bone_ivory := make_interior_plaster_mat(Color(0.84, 0.78, 0.64))
	var obsidian := make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.16, 0.20, 0.28), Vector3(1.5, 2.0, 1.0), 0.50, true)
	var amber_glow := make_emissive_mat(Color(1.0, 0.62, 0.12), 1.55)
	var cyan_glow := make_emissive_mat(Color(0.08, 0.82, 0.98), 1.50)

	# Twin Paleo-Tech Obsidian Anchor Pylons flanking the road
	for side in [-1.0, 1.0]:
		var px: float = side * (span_w * 0.5)
		add_box(root, Vector3(0.92, 1.55, 0.92), Vector3(px, 0.78, 0.0), obsidian)
		add_box(root, Vector3(0.98, 0.12, 0.98), Vector3(px, 1.48, 0.0), cyan_glow, false)
		add_box(root, Vector3(0.14, 1.25, 0.96), Vector3(px, 0.78, 0.0), amber_glow, false)
		add_omni_glow(root, Vector3(px, 1.75, 0.45), Color(0.20, 0.92, 1.0), 1.5, 4.4)

	# 3 Pairings of Giant Curved Fossilized Prehistoric Ribs arching dramatically overhead!
	for rz in [-0.65, 0.0, 0.65]:
		for seg in range(9):
			var t := float(seg) / 8.0
			var ang := lerpf(0.08 * PI, 0.92 * PI, t)
			var rx := cos(ang) * (span_w * 0.50)
			var ry := 0.85 + sin(ang) * (arch_h - 0.85)
			var rot_z := rad_to_deg(ang - PI * 0.5)
			add_box(root, Vector3(0.30, 0.82, 0.24), Vector3(rx, ry, rz), bone_ivory, true, Vector3(0.0, 0.0, rot_z))

	# Sculpted Glowing Ammonite Spiral Medallion at the Keystone Crown!
	var am_outer := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.42
	tor.outer_radius = 0.68
	tor.rings = 16
	tor.ring_segments = 8
	am_outer.mesh = tor
	am_outer.position = Vector3(0.0, arch_h + 0.15, 0.0)
	am_outer.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	am_outer.material_override = bone_ivory
	root.add_child(am_outer)

	var am_core := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.34
	sph.height = 0.68
	am_core.mesh = sph
	am_core.position = Vector3(0.0, arch_h + 0.15, 0.0)
	am_core.material_override = amber_glow
	root.add_child(am_core)
	add_omni_glow(root, Vector3(0.0, arch_h + 0.15, 0.55), Color(1.0, 0.72, 0.18), 2.1, 6.2)
	return root


static func build_flower_bed(world_pos: Vector3, size_xz: Vector2 = Vector2(2.2, 1.1)) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var wood := make_interior_wood_mat(Color(0.56, 0.36, 0.20), Vector3(2.0, 1.0, 1.0))
	var soil := make_pixel_mat("res://assets/tiles/bw2/grass_bw2.png", Color(0.22, 0.48, 0.18), Vector3(2.0, 1.0, 1.0), 0.94)
	add_box(root, Vector3(size_xz.x + 0.18, 0.16, size_xz.y + 0.18), Vector3(0.0, 0.08, 0.0), wood)
	add_box(root, Vector3(size_xz.x, 0.18, size_xz.y), Vector3(0.0, 0.10, 0.0), soil, false)

	var cols := [
		make_emissive_mat(Color(1.0, 0.30, 0.32), 0.55),
		make_emissive_mat(Color(1.0, 0.82, 0.18), 0.65),
		make_emissive_mat(Color(0.28, 0.86, 1.0), 0.55),
		make_emissive_mat(Color(1.0, 0.96, 0.92), 0.45),
	]
	var nx := maxi(3, int(size_xz.x * 2.5))
	var nz := maxi(2, int(size_xz.y * 2.2))
	for iz in range(nz):
		for ix in range(nx):
			var fx := lerpf(-size_xz.x * 0.40, size_xz.x * 0.40, float(ix) / float(maxi(1, nx - 1)))
			var fz := lerpf(-size_xz.y * 0.36, size_xz.y * 0.36, float(iz) / float(maxi(1, nz - 1)))
			add_box(root, Vector3(0.16, 0.14, 0.16), Vector3(fx, 0.26, fz), cols[(ix + iz * 2) % cols.size()], false)
	return root


# ==============================================================================
# Iconic Pokémon + Paleo-Tech 3D Buildings
# ==============================================================================

static func build_3d_building(preset: String, world_pos: Vector3, title: String = "") -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DBuilding_" + preset
	root.position = world_pos

	var stone_mat := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.72, 0.68, 0.64), Vector3(2.0, 1.5, 1.0), 0.88, true)
	var obsidian_mat := make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.18, 0.22, 0.30), Vector3(2.0, 1.5, 1.0), 0.52, true)
	var wood_mat := make_interior_wood_mat(Color(0.58, 0.38, 0.22), Vector3(2.0, 2.0, 1.0))
	var plaster_mat := make_interior_plaster_mat(Color(0.76, 0.73, 0.65))
	var warm_win := make_emissive_mat(Color(0.98, 0.78, 0.34), 1.25)
	var cyan_glass := make_emissive_mat(Color(0.08, 0.78, 0.96), 1.35)
	var amber_conduit := make_emissive_mat(Color(0.96, 0.60, 0.12), 1.35)

	match preset:
		"paleo_lab":
			# Von Valencius's Paleo-Research Lab: Obsidian Storm-Glass + Amber/Cyan Conduits + Glowing DNA Bio-Dome
			var trim_mat := make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.56, 0.66, 0.78), Vector3(2.0, 1.0, 1.0), 0.42, true)
			var roof_mat := make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.16, 0.28, 0.44), Vector3(2.5, 2.0, 1.0), 0.48, true)
			add_box(root, Vector3(5.8, 0.28, 4.2), Vector3(0.0, 0.14, 0.0), obsidian_mat)
			add_box(root, Vector3(5.3, 2.45, 3.7), Vector3(0.0, 1.48, 0.0), obsidian_mat)
			add_box(root, Vector3(5.6, 0.22, 4.0), Vector3(0.0, 2.78, 0.0), trim_mat)
			add_box(root, Vector3(4.7, 0.65, 3.1), Vector3(0.0, 3.18, 0.0), roof_mat)
			# Twin Hexagonal Basalt Buttresses
			for sx in [-2.65, 2.65]:
				var col_m := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.34
				cm.bottom_radius = 0.42
				cm.height = 2.65
				cm.radial_segments = 6
				col_m.mesh = cm
				col_m.position = Vector3(sx, 1.32, 1.72)
				col_m.material_override = obsidian_mat
				root.add_child(col_m)
			# Glowing Cyan Bio-Dome + Golden Amber DNA Core
			var dome := MeshInstance3D.new()
			var sph := SphereMesh.new()
			sph.radius = 1.12
			sph.height = 1.42
			dome.mesh = sph
			dome.position = Vector3(0.0, 3.65, -0.05)
			var dome_mat := StandardMaterial3D.new()
			dome_mat.albedo_color = Color(0.14, 0.88, 1.0, 0.52)
			dome_mat.emission_enabled = true
			dome_mat.emission = Color(0.12, 0.84, 1.0)
			dome_mat.emission_energy_multiplier = 1.6
			dome_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dome.material_override = dome_mat
			root.add_child(dome)
			add_box(root, Vector3(0.32, 1.05, 0.32), Vector3(0.0, 3.70, -0.05), amber_conduit, false, Vector3(0.0, 45.0, 0.0))
			# Bright Cyan & Amber Paleo-Tech Conduit Trim Lines
			add_box(root, Vector3(5.38, 0.11, 0.14), Vector3(0.0, 2.58, 1.85), cyan_glass, false)
			add_box(root, Vector3(5.38, 0.10, 0.14), Vector3(0.0, 0.44, 1.85), amber_conduit, false)
			add_box(root, Vector3(1.42, 1.52, 0.14), Vector3(0.0, 1.00, 1.86), cyan_glass, false)
			add_box(root, Vector3(1.12, 0.78, 0.12), Vector3(-1.72, 1.48, 1.86), warm_win, false)
			add_box(root, Vector3(1.12, 0.78, 0.12), Vector3(1.72, 1.48, 1.86), warm_win, false)
			add_omni_glow(root, Vector3(0.0, 1.55, 2.55), Color(0.18, 0.92, 1.0), 1.20, 4.8)
			add_omni_glow(root, Vector3(0.0, 4.35, 0.0), Color(1.0, 0.74, 0.22), 1.05, 4.6)
		"med_bay":
			# Iconic Pokémon Center / Med-Bay: Vivid Crimson-Amber Roof + Giant Glowing Amber-Orb Emblem!
			var red_roof := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.18, 0.16), Vector3(2.5, 2.0, 1.0), 0.66, true)
			var red_glow := make_emissive_mat(Color(1.0, 0.28, 0.22), 1.35)
			var med_wall := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.74, 0.71, 0.66), Vector3(2.4, 1.6, 1.0), 0.88, true)
			add_box(root, Vector3(5.0, 0.24, 3.8), Vector3(0.0, 0.12, 0.0), obsidian_mat)
			add_box(root, Vector3(4.6, 2.08, 3.3), Vector3(0.0, 1.26, 0.0), med_wall)
			add_box(root, Vector3(5.05, 0.62, 3.70), Vector3(0.0, 2.54, 0.0), red_roof)
			add_box(root, Vector3(4.30, 0.50, 2.95), Vector3(0.0, 3.04, 0.0), red_roof)
			add_box(root, Vector3(5.10, 0.10, 0.14), Vector3(0.0, 2.24, 1.82), amber_conduit, false)
			# Giant Iconic Glowing Amber-Orb Emblem on the Crimson Roof!
			var emb_ring := MeshInstance3D.new()
			var etor := TorusMesh.new()
			etor.inner_radius = 0.34
			etor.outer_radius = 0.52
			etor.rings = 16
			etor.ring_segments = 8
			emb_ring.mesh = etor
			emb_ring.position = Vector3(0.0, 2.75, 1.88)
			emb_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			emb_ring.material_override = amber_conduit
			root.add_child(emb_ring)
			add_box(root, Vector3(0.98, 0.12, 0.12), Vector3(0.0, 2.75, 1.90), obsidian_mat, false)
			add_box(root, Vector3(0.28, 0.28, 0.16), Vector3(0.0, 2.75, 1.92), cyan_glass, false)
			# Illuminated Double Glass Entry + Windows
			add_box(root, Vector3(1.24, 1.38, 0.14), Vector3(0.0, 0.92, 1.66), cyan_glass, false)
			add_box(root, Vector3(0.90, 0.70, 0.12), Vector3(-1.48, 1.34, 1.66), warm_win, false)
			add_box(root, Vector3(0.90, 0.70, 0.12), Vector3(1.48, 1.34, 1.66), warm_win, false)
			add_omni_glow(root, Vector3(0.0, 1.50, 2.35), Color(1.0, 0.56, 0.38), 1.05, 4.4)
			var _keep := red_glow
		"tech_mart":
			# Iconic Pokémon Mart / Tech Mart: Vibrant Cobalt-Cyan Roof + Glowing "MART" Beacon!
			var blue_roof := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.10, 0.48, 0.86), Vector3(2.5, 2.0, 1.0), 0.58, true)
			add_box(root, Vector3(4.6, 0.24, 3.5), Vector3(0.0, 0.12, 0.0), obsidian_mat)
			add_box(root, Vector3(4.2, 2.02, 3.1), Vector3(0.0, 1.22, 0.0), plaster_mat)
			add_box(root, Vector3(4.68, 0.56, 3.48), Vector3(0.0, 2.48, 0.0), blue_roof)
			add_box(root, Vector3(3.95, 0.42, 2.78), Vector3(0.0, 2.94, 0.0), blue_roof)
			add_box(root, Vector3(4.72, 0.10, 0.14), Vector3(0.0, 2.20, 1.74), cyan_glass, false)
			# Glowing Cyan Storefront Windows & Entry
			add_box(root, Vector3(1.10, 1.32, 0.14), Vector3(-0.75, 0.90, 1.56), cyan_glass, false)
			add_box(root, Vector3(1.65, 0.92, 0.14), Vector3(0.95, 1.22, 1.56), warm_win, false)
			# Glowing "MART" Roof Sign
			add_box(root, Vector3(1.65, 0.56, 0.22), Vector3(0.0, 3.25, 1.15), obsidian_mat)
			add_box(root, Vector3(1.50, 0.42, 0.24), Vector3(0.0, 3.25, 1.16), cyan_glass, false)
			add_omni_glow(root, Vector3(0.0, 1.50, 2.25), Color(0.18, 0.84, 1.0), 1.15, 4.5)
		_:
			# Cozy Pokémon Hometown Cottage (Player's House / Fossil Nursery)
			var roof_tint := Color(0.88, 0.28, 0.18) if preset == "player_house" else Color(0.22, 0.64, 0.44)
			var roof_mat := make_pixel_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", roof_tint, Vector3(3.0, 2.0, 1.0), 0.74, true)
			add_box(root, Vector3(4.6, 0.24, 3.5), Vector3(0.0, 0.12, 0.0), stone_mat)
			add_box(root, Vector3(4.2, 1.16, 3.05), Vector3(0.0, 0.80, 0.0), stone_mat)
			add_box(root, Vector3(4.3, 1.06, 3.15), Vector3(0.0, 1.86, 0.0), plaster_mat)
			add_box(root, Vector3(4.38, 0.12, 3.24), Vector3(0.0, 1.36, 0.0), wood_mat)
			add_box(root, Vector3(0.14, 2.12, 0.14), Vector3(-2.10, 1.26, 1.55), wood_mat)
			add_box(root, Vector3(0.14, 2.12, 0.14), Vector3(2.10, 1.26, 1.55), wood_mat)
			# Layered stepped pitched roof
			add_box(root, Vector3(4.85, 0.42, 3.72), Vector3(0.0, 2.54, 0.0), roof_mat)
			add_box(root, Vector3(4.65, 0.42, 2.90), Vector3(0.0, 2.92, 0.0), roof_mat)
			add_box(root, Vector3(4.45, 0.38, 1.98), Vector3(0.0, 3.28, 0.0), roof_mat)
			add_box(root, Vector3(4.35, 0.26, 1.08), Vector3(0.0, 3.56, 0.0), roof_mat)
			# Stone chimney + Wooden Mailbox
			add_box(root, Vector3(0.58, 1.28, 0.58), Vector3(1.28, 3.68, -0.35), obsidian_mat)
			add_box(root, Vector3(0.12, 0.62, 0.12), Vector3(-1.88, 0.31, 1.88), wood_mat)
			add_box(root, Vector3(0.32, 0.24, 0.28), Vector3(-1.88, 0.68, 1.88), make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.88, 0.24, 0.20), Vector3.ONE, 0.70))
			# Warm glowing windows + Flower boxes + Oak front door
			add_box(root, Vector3(0.84, 0.58, 0.12), Vector3(-1.14, 1.86, 1.58), warm_win, false)
			add_box(root, Vector3(0.84, 0.58, 0.12), Vector3(1.14, 1.86, 1.58), warm_win, false)
			add_box(root, Vector3(0.78, 0.54, 0.12), Vector3(-1.28, 0.84, 1.54), warm_win, false)
			add_box(root, Vector3(0.78, 0.54, 0.12), Vector3(1.28, 0.84, 1.54), warm_win, false)
			add_box(root, Vector3(0.86, 0.18, 0.24), Vector3(-1.28, 0.52, 1.62), make_emissive_mat(Color(1.0, 0.34, 0.36), 0.45), false)
			add_box(root, Vector3(0.86, 0.18, 0.24), Vector3(1.28, 0.52, 1.62), make_emissive_mat(Color(1.0, 0.82, 0.20), 0.45), false)
			add_box(root, Vector3(0.84, 1.14, 0.14), Vector3(0.0, 0.70, 1.54), wood_mat)
			add_box(root, Vector3(1.24, 0.14, 0.58), Vector3(0.0, 1.34, 1.74), roof_mat)
			add_box(root, Vector3(0.18, 0.24, 0.18), Vector3(0.60, 1.04, 1.65), amber_conduit, false)
			add_omni_glow(root, Vector3(0.45, 1.15, 2.15), Color(1.0, 0.78, 0.36), 1.20, 4.4)

	if not title.is_empty():
		var lbl3d := Label3D.new()
		lbl3d.text = title
		lbl3d.position = Vector3(0.0, 0.38, 2.22)
		lbl3d.font_size = 24
		lbl3d.pixel_size = 0.0085
		lbl3d.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		lbl3d.modulate = Color(1.0, 0.90, 0.54)
		lbl3d.outline_modulate = Color(0.04, 0.06, 0.10)
		lbl3d.outline_size = 8
		root.add_child(lbl3d)

	return root


static func build_3d_streetlamp(world_pos: Vector3) -> Node3D:
	# Amber-Conduit Paleo-Tech Streetlamp: Obsidian column + cyan collar + glowing amber crystal core
	var root := Node3D.new()
	root.position = world_pos
	var obsidian := make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.18, 0.22, 0.30), Vector3.ONE, 0.48, true)
	var amber_core := make_emissive_mat(Color(0.98, 0.70, 0.18), 1.55)
	var cyan_ring := make_emissive_mat(Color(0.12, 0.84, 0.98), 1.35)
	add_box(root, Vector3(0.34, 0.34, 0.34), Vector3(0.0, 0.17, 0.0), obsidian)
	add_box(root, Vector3(0.13, 1.72, 0.13), Vector3(0.0, 1.12, 0.0), obsidian)
	add_box(root, Vector3(0.28, 0.08, 0.28), Vector3(0.0, 1.92, 0.0), cyan_ring, false)
	add_box(root, Vector3(0.32, 0.44, 0.32), Vector3(0.0, 2.18, 0.0), amber_core, false)
	add_box(root, Vector3(0.46, 0.14, 0.46), Vector3(0.0, 2.46, 0.0), obsidian)
	add_omni_glow(root, Vector3(0.0, 2.15, 0.0), Color(1.0, 0.74, 0.28), 1.30, 4.6)
	return root


static func build_3d_fern_or_tree(world_pos: Vector3, is_tall_tree: bool = false, scale_mult: float = 1.0) -> Node3D:
	if is_tall_tree:
		return build_cycad_palm(world_pos, scale_mult)
	var root := Node3D.new()
	root.position = world_pos
	var fern_tex := load_pixel_tex("res://assets/tiles/bw2/bw2_fern_prop.png")
	if fern_tex != null:
		var sp := Sprite3D.new()
		sp.texture = fern_tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = true
		sp.double_sided = true
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.pixel_size = (1.12 * scale_mult) / maxf(1.0, float(fern_tex.get_height()))
		sp.offset = Vector2(0.0, float(fern_tex.get_height()) * 0.46)
		root.add_child(sp)
	return root


static func build_3d_fence_segment(world_pos: Vector3, length_m: float = 1.6) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var white_wood := make_interior_plaster_mat(Color(0.95, 0.93, 0.86))
	add_box(root, Vector3(length_m, 0.08, 0.07), Vector3(0.0, 0.22, 0.0), white_wood)
	add_box(root, Vector3(length_m, 0.08, 0.07), Vector3(0.0, 0.48, 0.0), white_wood)
	var posts: int = maxi(2, int(round(length_m / 0.42)) + 1)
	for i in range(posts):
		var px: float = lerpf(-length_m * 0.46, length_m * 0.46, float(i) / float(maxi(1, posts - 1)))
		add_box(root, Vector3(0.11, 0.68, 0.10), Vector3(px, 0.34, 0.0), white_wood)
	return root


static func build_3d_signpost(world_pos: Vector3, label_text: String = "") -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var wood := make_interior_wood_mat(Color(0.56, 0.38, 0.20), Vector3.ONE)
	var board := make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.12, 0.16, 0.24), Vector3.ONE, 0.55, true)
	var accent := make_emissive_mat(Color(1.0, 0.74, 0.20), 2.0)
	add_box(root, Vector3(0.14, 0.84, 0.14), Vector3(0.0, 0.42, 0.0), wood)
	add_box(root, Vector3(1.05, 0.66, 0.14), Vector3(0.0, 0.96, 0.0), wood)
	add_box(root, Vector3(0.90, 0.52, 0.16), Vector3(0.0, 0.96, 0.01), board)
	add_box(root, Vector3(0.84, 0.06, 0.17), Vector3(0.0, 1.14, 0.01), accent, false)
	if not label_text.is_empty():
		var lbl := Label3D.new()
		lbl.text = label_text
		lbl.position = Vector3(0.0, 0.94, 0.12)
		lbl.font_size = 20
		lbl.pixel_size = 0.0065
		lbl.modulate = Color(0.96, 0.98, 1.0)
		lbl.outline_modulate = Color(0.04, 0.06, 0.10)
		lbl.outline_size = 6
		root.add_child(lbl)
	return root


# ==============================================================================
# Crisp Pixel-Art Interior Textures (Amber-Orb Rug, Dino Poster, Wood, Quilt, Map)
# ==============================================================================

static func make_interior_wood_mat(base_col: Color = Color(0.68, 0.46, 0.27), uv_scale: Vector3 = Vector3(5.0, 4.0, 1.0)) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		var seam_y := (y % 8 == 0)
		var plank_row := y / 8
		var tone := 1.0 + (0.04 if (plank_row % 2 == 0) else -0.04)
		for x in range(32):
			var seam_x := ((x + plank_row * 13) % 32 == 0)
			var grain := 0.96 + float(((x * 5 + y * 11) % 7)) * 0.012
			var c := base_col * (tone * grain)
			if seam_y or seam_x:
				c = base_col.darkened(0.32)
			img.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = 0.78
	return mat


static func make_interior_plaster_mat(base_col: Color = Color(0.92, 0.87, 0.74)) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var speckle := 0.97 + float(((x * 13 + y * 29) % 5)) * 0.012
			var c := base_col * speckle
			img.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(3.0, 2.0, 1.0)
	mat.uv1_triplanar = true
	mat.roughness = 0.92
	return mat


static func make_amber_orb_rug_mat() -> StandardMaterial3D:
	# Bright iconic Pokémon-style Amber-Orb Rug (crimson-amber top, crisp ivory bottom, obsidian band, glowing gold center!)
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var c_top := Color(0.92, 0.24, 0.16)
	var c_top_hi := Color(1.0, 0.46, 0.20)
	var c_bot := Color(0.96, 0.95, 0.90)
	var c_band := Color(0.12, 0.15, 0.22)
	var c_gold := Color(1.0, 0.78, 0.18)
	var c_cyan := Color(0.22, 0.94, 1.0)
	for y in range(32):
		for x in range(32):
			var dx := (float(x) - 15.5) / 15.5
			var dy := (float(y) - 15.5) / 15.5
			var r := sqrt(dx * dx + dy * dy)
			if r > 0.98:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var col := c_bot
			if r > 0.88:
				col = c_band
			elif r < 0.20:
				col = c_cyan if r < 0.10 else c_gold
			elif r < 0.30:
				col = c_band
			elif absf(dy) < 0.11:
				col = c_band
			elif dy < 0.0:
				col = c_top_hi if (r < 0.72 and dx < 0.15) else c_top
			else:
				col = c_bot
			img.set_pixel(x, y, col)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness = 0.92
	return mat


static func make_dino_poster_mat() -> StandardMaterial3D:
	# Crisp 64x64 Gen 5 Fossil/Dino Hero Poster featuring Kindlony cutout over volcanic sunburst!
	var mat := StandardMaterial3D.new()
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	var center := Vector2(32.0, 32.0)
	for y in range(64):
		var t := float(y) / 63.0
		var sky := Color(0.08, 0.16, 0.34).lerp(Color(0.32, 0.12, 0.08), t)
		for x in range(64):
			var is_outer := (x <= 1 or x >= 62 or y <= 1 or y >= 62)
			var is_inner := (x == 2 or x == 61 or y == 2 or y == 61)
			if is_outer:
				img.set_pixel(x, y, Color(1.0, 0.78, 0.22))
			elif is_inner:
				img.set_pixel(x, y, Color(0.18, 0.90, 1.0))
			else:
				var d := Vector2(float(x), float(y)).distance_to(center)
				var ang := atan2(float(y) - 32.0, float(x) - 32.0)
				var ray := 0.18 if (int(floor((ang + PI) / (TAU / 12.0))) % 2 == 0) else 0.0
				var glow := clampf(1.0 - d / 26.0, 0.0, 1.0) * 0.48
				var col := sky.lerp(Color(1.0, 0.72, 0.20), clampf(glow + ray * 0.45, 0.0, 0.78))
				img.set_pixel(x, y, col)

	var tex := load_pixel_tex("res://assets/sprites/cutouts/kindlony.png")
	if tex != null and tex.get_image() != null:
		var src := tex.get_image().duplicate() as Image
		if src.is_compressed():
			src.decompress()
		src.convert(Image.FORMAT_RGBA8)
		src.resize(50, 50, Image.INTERPOLATE_NEAREST)
		img.blend_rect(src, Rect2i(0, 0, 50, 50), Vector2i(7, 8))

	var poster_tex := ImageTexture.create_from_image(img)
	mat.albedo_texture = poster_tex
	mat.emission_enabled = true
	mat.emission_texture = poster_tex
	mat.emission_energy_multiplier = 0.55
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.72
	return mat


static func make_quilt_mat(base_col: Color = Color(0.90, 0.54, 0.16)) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var diag := ((x + y) % 8 == 0) or ((x - y + 32) % 8 == 0)
			var col := base_col.darkened(0.18) if diag else (base_col.lightened(0.08) if ((x / 8 + y / 8) % 2 == 0) else base_col)
			img.set_pixel(x, y, col)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.94
	return mat


static func make_world_map_mat() -> StandardMaterial3D:
	# Detailed 64x40 Gen 5 Mesozoic Basin Cartography Wall Map with islands, coastal shallows,
	# volcanic caldera, emerald canopy, Amber-Conduit route lines, and glowing town pins!
	var img := Image.create(64, 40, false, Image.FORMAT_RGBA8)
	var deep_sea := Color(0.10, 0.34, 0.60)
	var shallow_sea := Color(0.20, 0.58, 0.80)
	var sand := Color(0.88, 0.78, 0.50)
	var forest := Color(0.22, 0.68, 0.30)
	var highlands := Color(0.42, 0.78, 0.34)
	var caldera := Color(0.68, 0.34, 0.22)
	var snow_peak := Color(0.86, 0.92, 0.98)

	for y in range(40):
		for x in range(64):
			if x == 0 or x == 63 or y == 0 or y == 39:
				img.set_pixel(x, y, Color(0.96, 0.76, 0.26))
				continue
			var d1 := Vector2((float(x) - 21.0) / 15.0, (float(y) - 21.0) / 13.0).length()
			var d2 := Vector2((float(x) - 46.0) / 12.0, (float(y) - 19.0) / 11.0).length()
			var wobble := 0.14 * sin(float(x) * 0.35 + float(y) * 0.22) + 0.09 * cos(float(x) * 0.20 - float(y) * 0.45)
			var h := maxf(1.0 - d1, 1.0 - d2) + wobble
			var col := deep_sea
			if h > 0.06:
				col = shallow_sea
			if h > 0.18:
				col = sand
			if h > 0.26:
				col = forest
			if h > 0.44:
				col = highlands
			if h > 0.58 and x < 30 and y < 22:
				col = caldera
			elif h > 0.62 and x >= 38:
				col = snow_peak
			if (x % 8 == 0 or y % 8 == 0) and col == deep_sea:
				col = col.lightened(0.08)
			img.set_pixel(x, y, col)

	var route_pts: Array[Vector2i] = [
		Vector2i(14, 28), Vector2i(21, 25), Vector2i(24, 16),
		Vector2i(34, 18), Vector2i(46, 15), Vector2i(49, 25),
	]
	var route_col := Color(1.0, 0.84, 0.28)
	for i in range(route_pts.size() - 1):
		var a := route_pts[i]
		var b := route_pts[i + 1]
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for s in range(steps + 1):
			var t := float(s) / float(maxi(1, steps))
			var rx := clampi(int(round(lerpf(float(a.x), float(b.x), t))), 1, 62)
			var ry := clampi(int(round(lerpf(float(a.y), float(b.y), t))), 1, 38)
			img.set_pixel(rx, ry, route_col)

	for pi in range(route_pts.size()):
		var pt := route_pts[pi]
		var pin_col := Color(1.0, 0.30, 0.24) if pi == 0 else (Color(0.20, 0.94, 1.0) if pi == 3 else Color(1.0, 0.72, 0.16))
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var px := clampi(pt.x + dx, 1, 62)
				var py := clampi(pt.y + dy, 1, 38)
				img.set_pixel(px, py, Color.WHITE if (dx == 0 and dy == 0) else pin_col)

	var map_tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = map_tex
	mat.emission_enabled = true
	mat.emission_texture = map_tex
	mat.emission_energy_multiplier = 0.28
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.78
	return mat


static func make_tv_broadcast_mat() -> StandardMaterial3D:
	# Crisp 48x32 Retro Gen 5 Bedroom TV showing a live Pokémon Battle Broadcast!
	var img := Image.create(48, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(48):
			var col := Color(0.24, 0.66, 0.96) if y < 18 else Color(0.24, 0.72, 0.32)
			if y % 2 == 0:
				col = col.lightened(0.06)
			if x == 0 or x == 47 or y == 0 or y == 31:
				col = Color(0.10, 0.16, 0.26)
			img.set_pixel(x, y, col)
	for x in range(4, 18):
		img.set_pixel(x, 4, Color(0.20, 0.95, 0.42))
		img.set_pixel(x, 5, Color(0.12, 0.64, 0.26))
	for x in range(30, 44):
		img.set_pixel(x, 4, Color(1.0, 0.76, 0.20))
		img.set_pixel(x, 5, Color(0.76, 0.42, 0.12))
	for dy in range(16, 25):
		for dx in range(10, 17):
			img.set_pixel(dx, dy, Color(1.0, 0.46, 0.14))
		for dx in range(31, 38):
			img.set_pixel(dx, dy, Color(0.18, 0.86, 1.0))
	for dx in range(19, 29):
		img.set_pixel(dx, 20, Color(1.0, 0.96, 0.56))
		img.set_pixel(dx, 21, Color(1.0, 0.76, 0.22))
	var tv_tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tv_tex
	mat.emission_enabled = true
	mat.emission_texture = tv_tex
	mat.emission_energy_multiplier = 0.72
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.45
	return mat


static func make_pc_screen_mat() -> StandardMaterial3D:
	# Crisp 48x32 Paleo-Link OS Cyan Terminal Screen with Box Grid & Amber-Orb header!
	var img := Image.create(48, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(48):
			var col := Color(0.05, 0.18, 0.28)
			if y < 6:
				col = Color(0.10, 0.42, 0.58)
			elif (x >= 4 and x <= 43 and y >= 9 and y <= 27) and ((x - 4) % 8 == 0 or (y - 9) % 6 == 0):
				col = Color(0.20, 0.88, 1.0)
			if x == 0 or x == 47 or y == 0 or y == 31:
				col = Color(0.26, 0.94, 1.0)
			img.set_pixel(x, y, col)
	for y in range(2, 5):
		for x in range(4, 16):
			img.set_pixel(x, y, Color(1.0, 0.78, 0.22))
	var pc_tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = pc_tex
	mat.emission_enabled = true
	mat.emission_texture = pc_tex
	mat.emission_energy_multiplier = 0.82
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.35
	return mat


static func spawn_ambient_motes(parent: Node3D, center: Vector3, extents: Vector3, color: Color = Color(1.0, 0.86, 0.38, 0.85), count: int = 48) -> GPUParticles3D:
	# Authentic GPUParticles3D golden amber motes & sunlit dust drifting gently through 3D space
	var p := GPUParticles3D.new()
	p.name = "HD2DAmbientMotesGPU"
	p.position = center
	p.amount = count
	p.lifetime = 4.6
	p.preprocess = 2.4
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.gravity = Vector3(0.04, 0.14, 0.0)
	pm.initial_velocity_min = 0.08
	pm.initial_velocity_max = 0.26
	pm.direction = Vector3(0.25, 1.0, 0.0)
	pm.spread = 45.0
	pm.scale_min = 0.7
	pm.scale_max = 1.4
	pm.color = color
	p.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	var qmat := StandardMaterial3D.new()
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.albedo_color = color
	qmat.emission_enabled = true
	qmat.emission = Color(color.r, color.g, color.b)
	qmat.emission_energy_multiplier = 2.8
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	p.draw_pass_1 = qm
	p.emitting = true
	parent.add_child(p)
	return p
