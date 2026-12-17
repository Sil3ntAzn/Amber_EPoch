class_name HD2DFrontendStage
extends Node3D

## Live 3D HD-2D Volcanic-Amber Mesozoic Front-End Stage for Opening Cinematic,
## Title Screen, and Main Menu. Renders glowing 3D storm-glass monoliths, reflective
## obsidian lake, rising GPUParticles3D embers, basalt ridge silhouettes, dashing 3D
## starter sprites (Kindlony, Finnyx, Cycylo), and a towering shaded Sprite3D Legendary
## Fossil centerpiece on a glowing Paleo-Tech altar with subtle tilt-shift DoF.

var stage_mode: String = "title" # "title" | "cinematic"
var camera: Camera3D = null
var world_env: WorldEnvironment = null
var cam_attributes: CameraAttributesPractical = null

var _legendary_sprite: Sprite3D = null
var _holo_ring_outer: MeshInstance3D = null
var _holo_ring_inner: MeshInstance3D = null
var _altar_light: OmniLight3D = null
var _ember_gpu: GPUParticles3D = null
var _starters_root: Node3D = null
var _starter_nodes: Array[Sprite3D] = []

var _elapsed: float = 0.0
var _cinematic_beat: int = 1
var _menu_blur_active: bool = false
var _shake_amp: float = 0.0
var _roar_flash_t: float = 0.0


func setup_stage(mode: String = "title") -> void:
	stage_mode = mode
	_build_environment()
	_build_volcanic_vista()
	_build_monoliths_and_altar()
	_build_legendary_centerpiece()
	_build_gpu_embers()
	if mode == "cinematic":
		_build_ridge_starters()

	camera = Camera3D.new()
	camera.name = "HD2DFrontendCamera"
	camera.fov = 40.0
	camera.position = Vector3(0.0, 4.2, 11.4) if mode == "title" else Vector3(-9.5, 6.4, 15.5)
	add_child(camera)
	camera.look_at(Vector3(0.0, 2.2, 0.0), Vector3.UP)
	camera.make_current()


func set_cinematic_beat(beat_idx: int) -> void:
	_cinematic_beat = beat_idx
	if beat_idx == 2 and is_instance_valid(_starters_root):
		_starters_root.visible = true
	elif beat_idx == 3:
		trigger_legendary_roar()


func trigger_legendary_roar() -> void:
	_roar_flash_t = 0.65
	_shake_amp = 0.28


func set_menu_blur(active: bool) -> void:
	_menu_blur_active = active
	if is_instance_valid(cam_attributes):
		if active:
			# Softly blur the entire HD-2D background behind BW2 Main Menu cards
			cam_attributes.dof_blur_far_distance = 3.2
			cam_attributes.dof_blur_far_transition = 3.5
			cam_attributes.dof_blur_amount = 0.16
		else:
			cam_attributes.dof_blur_far_distance = 16.0
			cam_attributes.dof_blur_far_transition = 7.0
			cam_attributes.dof_blur_amount = 0.075


func _build_environment() -> void:
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.08, 0.10, 0.22)
	sky_mat.sky_horizon_color = Color(0.86, 0.36, 0.16)
	sky_mat.ground_bottom_color = Color(0.07, 0.06, 0.10)
	sky_mat.ground_horizon_color = Color(0.46, 0.20, 0.14)
	sky_mat.sky_curve = 0.22
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.38, 0.56)
	env.ambient_light_energy = 0.68

	env.glow_enabled = true
	env.glow_intensity = 0.80
	env.glow_strength = 0.96
	env.glow_bloom = 0.28
	env.glow_hdr_threshold = 0.86
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.fog_enabled = true
	env.fog_light_color = Color(0.56, 0.28, 0.22)
	env.fog_density = 0.014
	env.fog_sky_affect = 0.30

	cam_attributes = CameraAttributesPractical.new()
	cam_attributes.dof_blur_far_enabled = true
	cam_attributes.dof_blur_far_distance = 16.0
	cam_attributes.dof_blur_far_transition = 7.0
	cam_attributes.dof_blur_near_enabled = true
	cam_attributes.dof_blur_near_distance = 4.2
	cam_attributes.dof_blur_near_transition = 2.6
	cam_attributes.dof_blur_amount = 0.075

	world_env = WorldEnvironment.new()
	world_env.name = "HD2DFrontendEnv"
	world_env.environment = env
	world_env.camera_attributes = cam_attributes
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.72, 0.42)
	sun.light_energy = 1.95
	sun.rotation_degrees = Vector3(-28.0, -32.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.03
	add_child(sun)


func _build_volcanic_vista() -> void:
	var basalt := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.24, 0.22, 0.28), Vector3(6.0, 3.0, 1.0), 0.88, true)
	var ridge_dark := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.18, 0.16, 0.22), Vector3(8.0, 4.0, 1.0), 0.90, true)
	var lava_glow := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.44, 0.12), 2.9)

	# Dark reflective basin water lake mirroring the monoliths & volcanic glow
	var lake := HD2DEnvironment.build_water_plane(self, Vector2(56.0, 42.0), Vector3(0.0, 0.0, -4.0), Vector2(20.0, 16.0))
	if lake.material_override is ShaderMaterial:
		var lsm := lake.material_override as ShaderMaterial
		lsm.set_shader_parameter("deep_color", Color(0.03, 0.09, 0.16))
		lsm.set_shader_parameter("shallow_color", Color(0.08, 0.22, 0.34))
		lsm.set_shader_parameter("sky_reflect_color", Color(0.96, 0.56, 0.30))
		lsm.set_shader_parameter("sparkle_strength", 0.55)

	# Dramatic Volcanic Caldera Mountain Silhouette on left horizon + glowing magma vent
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.6
	cm.bottom_radius = 9.5
	cm.height = 10.5
	cm.radial_segments = 10
	cone.mesh = cm
	cone.position = Vector3(-9.5, 4.8, -16.5)
	cone.material_override = ridge_dark
	add_child(cone)
	HD2DEnvironment.add_box(self, Vector3(2.4, 0.65, 2.4), Vector3(-9.5, 10.0, -16.5), lava_glow, false)
	HD2DEnvironment.add_omni_glow(self, Vector3(-9.5, 11.2, -15.0), Color(1.0, 0.44, 0.14), 3.6, 16.0)

	# Flanking Basalt Cliff Ridges & Foreground Outcrops with prehistoric ferns
	HD2DEnvironment.add_box(self, Vector3(14.0, 4.5, 6.5), Vector3(11.5, 2.1, -14.5), ridge_dark)
	HD2DEnvironment.add_box(self, Vector3(8.5, 2.2, 4.2), Vector3(-7.6, 1.0, 3.8), basalt)
	HD2DEnvironment.add_box(self, Vector3(8.5, 2.4, 4.2), Vector3(7.8, 1.1, 3.6), basalt)
	# Ridge walkway across midground (used by dashing starters in Opening Cinematic!)
	HD2DEnvironment.add_box(self, Vector3(18.0, 1.4, 2.2), Vector3(0.0, 0.70, -4.6), basalt)

	for fp in [
		Vector3(-6.2, 2.1, 3.2), Vector3(-4.8, 2.1, 4.2),
		Vector3(6.0, 2.2, 3.0), Vector3(4.8, 2.2, 4.0),
		Vector3(-5.2, 1.4, -4.2), Vector3(5.2, 1.4, -4.2),
	]:
		add_child(HD2DEnvironment.build_3d_fern_or_tree(fp, false, 1.45))


func _build_monoliths_and_altar() -> void:
	var obsidian := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.16, 0.20, 0.28), Vector3(2.0, 5.0, 1.0), 0.48, true)
	var cyan_conduit := HD2DEnvironment.make_emissive_mat(Color(0.18, 0.92, 1.0), 3.0)
	var amber_conduit := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.68, 0.18), 2.8)

	# 5 Towering 3D Storm-Glass Paleo-Tech Monoliths with glowing cyan & amber conduit lines
	var monolith_specs: Array[Array] = [
		[Vector3(-6.4, 4.2, -7.2), Vector3(1.5, 8.6, 1.5), true],
		[Vector3(-3.4, 3.2, -9.8), Vector3(1.2, 6.6, 1.2), false],
		[Vector3(4.8, 5.2, -6.8), Vector3(1.8, 10.6, 1.8), true],
		[Vector3(8.4, 3.6, -9.2), Vector3(1.3, 7.4, 1.3), false],
		[Vector3(0.8, 3.8, -12.6), Vector3(1.5, 7.8, 1.5), true],
	]
	for spec in monolith_specs:
		var pos: Vector3 = spec[0] as Vector3
		var sz: Vector3 = spec[1] as Vector3
		var is_cyan: bool = bool(spec[2])
		HD2DEnvironment.add_box(self, sz, pos, obsidian)
		var g_mat := cyan_conduit if is_cyan else amber_conduit
		# Sleek twin vertical Paleo-Tech edge strips + glowing spire cap (no cross silhouette!)
		HD2DEnvironment.add_box(self, Vector3(0.10, sz.y * 0.90, 0.10), pos + Vector3(-sz.x * 0.46, 0.0, sz.z * 0.48), g_mat, false)
		HD2DEnvironment.add_box(self, Vector3(0.10, sz.y * 0.90, 0.10), pos + Vector3(sz.x * 0.46, 0.0, sz.z * 0.48), g_mat, false)
		HD2DEnvironment.add_box(self, Vector3(sz.x * 0.55, 0.38, sz.z * 0.55), pos + Vector3(0.0, sz.y * 0.52, 0.0), g_mat, false)
		HD2DEnvironment.add_omni_glow(self, pos + Vector3(0.0, 1.2, 1.6), Color(0.22, 0.90, 1.0) if is_cyan else Color(1.0, 0.68, 0.20), 1.9, 7.2)

	# Central Carved Basalt Altar Pedestal rising out of the reflective basin
	var ped := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = 2.65
	pc.bottom_radius = 3.20
	pc.height = 0.85
	pc.radial_segments = 8
	ped.mesh = pc
	ped.position = Vector3(0.0, 0.42, 0.0)
	ped.material_override = obsidian
	add_child(ped)

	# Dual Counter-Rotating 3D Holographic Halo Rings positioned cleanly BEHIND the Legendary Fossil!
	_holo_ring_outer = MeshInstance3D.new()
	var t_out := TorusMesh.new()
	t_out.inner_radius = 2.18
	t_out.outer_radius = 2.30
	t_out.rings = 32
	t_out.ring_segments = 8
	_holo_ring_outer.mesh = t_out
	_holo_ring_outer.position = Vector3(0.0, 2.25, -1.25)
	_holo_ring_outer.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_holo_ring_outer.material_override = amber_conduit
	_holo_ring_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_holo_ring_outer)

	_holo_ring_inner = MeshInstance3D.new()
	var t_in := TorusMesh.new()
	t_in.inner_radius = 1.72
	t_in.outer_radius = 1.80
	t_in.rings = 28
	t_in.ring_segments = 8
	_holo_ring_inner.mesh = t_in
	_holo_ring_inner.position = Vector3(0.0, 2.25, -1.15)
	_holo_ring_inner.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_holo_ring_inner.material_override = cyan_conduit
	_holo_ring_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_holo_ring_inner)

	_altar_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 2.4, 1.8), Color(1.0, 0.72, 0.24), 2.6, 8.5)


func _build_legendary_centerpiece() -> void:
	var tex := HD2DEnvironment.load_pixel_tex("res://assets/ui/title_legendary_art.png")
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture("ignition_fossil")
	if tex == null:
		return
	_legendary_sprite = Sprite3D.new()
	_legendary_sprite.name = "HD2DLegendaryFossil"
	_legendary_sprite.texture = tex
	_legendary_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_legendary_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_legendary_sprite.shaded = true
	_legendary_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_legendary_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_legendary_sprite.pixel_size = 3.15 / maxf(1.0, float(tex.get_height()))
	_legendary_sprite.offset = Vector2(0.0, float(tex.get_height()) * 0.48)
	_legendary_sprite.position = Vector3(0.0, 0.80, 0.15)
	add_child(_legendary_sprite)


func _build_gpu_embers() -> void:
	# Authentic GPUParticles3D rising volcanic-amber embers
	_ember_gpu = GPUParticles3D.new()
	_ember_gpu.name = "HD2DEmberGPUParticles"
	_ember_gpu.position = Vector3(0.0, 0.6, -2.0)
	_ember_gpu.amount = 90
	_ember_gpu.lifetime = 3.8
	_ember_gpu.preprocess = 2.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11.0, 0.8, 9.0)
	pm.direction = Vector3(-0.18, 1.0, 0.0)
	pm.spread = 22.0
	pm.gravity = Vector3(0.25, 0.65, 0.0)
	pm.initial_velocity_min = 0.65
	pm.initial_velocity_max = 1.85
	pm.scale_min = 0.65
	pm.scale_max = 1.45
	pm.color = Color(1.0, 0.66, 0.18, 0.95)
	_ember_gpu.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.albedo_color = Color(1.0, 0.78, 0.26)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.56, 0.14)
	mat.emission_energy_multiplier = 3.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = mat
	_ember_gpu.draw_pass_1 = qm
	_ember_gpu.emitting = true
	add_child(_ember_gpu)


func _build_ridge_starters() -> void:
	_starters_root = Node3D.new()
	_starters_root.name = "CinematicStarterRidge"
	_starters_root.visible = false
	add_child(_starters_root)
	var ids := ["kindlony", "finnyx", "cycylo"]
	for i in range(ids.size()):
		var tex := BW2SpriteAtlas.get_species_texture(ids[i])
		if tex == null:
			continue
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.pixel_size = 1.65 / maxf(1.0, float(tex.get_height()))
		sp.offset = Vector2(0.0, float(tex.get_height()) * 0.48)
		sp.position = Vector3(-7.0 + float(i) * 2.4, 1.42, -4.4)
		_starters_root.add_child(sp)
		_starter_nodes.append(sp)


func _process(delta: float) -> void:
	_elapsed += delta

	if is_instance_valid(_holo_ring_outer):
		_holo_ring_outer.rotation.y += delta * 0.35
	if is_instance_valid(_holo_ring_inner):
		_holo_ring_inner.rotation.y -= delta * 0.55

	if is_instance_valid(_legendary_sprite):
		var breath := sin(_elapsed * 2.8) * 0.03
		var roar_sc := 1.0 + clampf(_roar_flash_t * 0.25, 0.0, 0.18)
		_legendary_sprite.scale = Vector3((1.0 - breath * 0.5) * roar_sc, (1.0 + breath) * roar_sc, 1.0)
		_legendary_sprite.position.y = 0.82 + sin(_elapsed * 1.9) * 0.08
	if _roar_flash_t > 0.0:
		_roar_flash_t = maxf(0.0, _roar_flash_t - delta)
		if is_instance_valid(_altar_light):
			_altar_light.light_energy = 2.6 + _roar_flash_t * 6.0
	elif is_instance_valid(_altar_light):
		_altar_light.light_energy = 2.5 + sin(_elapsed * 3.2) * 0.4

	if not is_instance_valid(camera):
		return

	var shake_vec := Vector3.ZERO
	if _shake_amp > 0.01:
		_shake_amp = maxf(0.0, _shake_amp - delta * 0.85)
		shake_vec = Vector3(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp), 0.0)

	if stage_mode == "title":
		# Slow cinematic 3D camera orbit over glowing monoliths & Legendary Fossil
		var orbit_ang := sin(_elapsed * 0.22) * 0.22
		var cam_r := 11.4 if not _menu_blur_active else 12.2
		camera.position = Vector3(sin(orbit_ang) * cam_r, 3.85 + sin(_elapsed * 0.35) * 0.22, cos(orbit_ang) * cam_r) + shake_vec
		camera.look_at(Vector3(0.0, 2.55, 0.0), Vector3.UP)
	else:
		# Opening Cinematic 3-Beat Real-Time 3D Camera Flyover
		if _cinematic_beat == 1:
			var t1 := clampf(_elapsed / 3.5, 0.0, 1.0)
			camera.position = Vector3(lerpf(-9.5, 3.5, t1), lerpf(6.8, 3.9, t1), lerpf(15.5, 11.2, t1)) + shake_vec
			camera.look_at(Vector3(lerpf(-3.0, 0.0, t1), 2.5, -3.5), Vector3.UP)
		elif _cinematic_beat == 2:
			var t2 := clampf((_elapsed - 3.5) / 4.0, 0.0, 1.0)
			for i in range(_starter_nodes.size()):
				var sp := _starter_nodes[i]
				if is_instance_valid(sp):
					sp.position.x = lerpf(-8.5, 8.5, clampf(t2 * 1.15 - float(i) * 0.10, 0.0, 1.0))
					sp.position.y = 1.42 + absf(sin(_elapsed * 12.0 + float(i))) * 0.35
			camera.position = Vector3(lerpf(-5.5, 5.5, t2), 3.4, 3.2) + shake_vec
			camera.look_at(Vector3(lerpf(-4.0, 4.0, t2), 2.1, -4.4), Vector3.UP)
		else:
			var t3 := clampf((_elapsed - 7.5) / 2.2, 0.0, 1.0)
			camera.position = Vector3(0.0, lerpf(4.4, 2.9, t3), lerpf(11.8, 7.6, t3)) + shake_vec
			camera.look_at(Vector3(0.0, 2.45, 0.0), Vector3.UP)
