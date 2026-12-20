class_name AltarPillarVFX
extends Node3D

## Modular HD-2D 3D Ornate Volcanic Shrine Pillars, Cast-Bronze Braziers & Lava Cascades
## (res://scenes/shrines/AltarPillarVFX.gd)
##
## Features:
##  - Smooth 36-segment cylindrical fluted basalt columns with spiral prehistoric petroglyph
##    collars and animated glowing molten lava fissures (`shrine_pillar_fissure.gdshader`).
##  - Wide, sculpted cast-bronze & dark-basalt brazier bowls (`brazier_bronze_ornate.png`)
##    with glowing coal beds, volumetric 3D billboard pixel-art particle flames
##    (`vfx_pixel_flame_sheet.png`), floating amber sparks (`vfx_pixel_ember.png`),
##    subtle rising heat smoke (`vfx_pixel_smoke_puff.png`), and flickering OmniLight3D.
##  - Curved volumetric cascading lava spillways (`shrine_lava_cascade.gdshader`) with
##    foaming splash embers and steam plumes where magma pours into the lake.

const TEX_PILLAR := "res://assets/tiles/legendary_shrines/pillar_fluted_petroglyph.png"
const TEX_PILLAR_MASK := "res://assets/tiles/legendary_shrines/pillar_fissure_mask.png"
const TEX_BRAZIER := "res://assets/tiles/legendary_shrines/brazier_bronze_ornate.png"
const TEX_LAVA_CASCADE := "res://assets/tiles/legendary_shrines/lava_cascade_flow.png"
const TEX_FLAME_SHEET := "res://assets/tiles/legendary_shrines/vfx_pixel_flame_sheet.png"
const TEX_SMOKE_PUFF := "res://assets/tiles/legendary_shrines/vfx_pixel_smoke_puff.png"
const TEX_EMBER := "res://assets/tiles/legendary_shrines/vfx_pixel_ember.png"
const TEX_FROSTED_PILLAR := "res://assets/tiles/legendary_shrines/pillar_frosted_bronze.png"

const SHADER_PILLAR := "res://shaders/shrine/shrine_pillar_fissure.gdshader"
const SHADER_CASCADE := "res://shaders/shrine/shrine_lava_cascade.gdshader"

var _brazier_lights: Array[Dictionary] = []
var _t: float = 0.0
var _pillar_shader_mat: ShaderMaterial = null
var _brazier_mat: StandardMaterial3D = null
var _bronze_trim_mat: StandardMaterial3D = null
var _coal_mat: StandardMaterial3D = null
var _cascade_mat: ShaderMaterial = null
var _flame_quad_mat: StandardMaterial3D = null
var _frost_flame_quad_mat: StandardMaterial3D = null
var _ember_quad_mat: StandardMaterial3D = null
var _smoke_quad_mat: StandardMaterial3D = null


func _process(delta: float) -> void:
	_t += delta
	# Organic per-brazier fire flicker (warm dancing light over columns & amphitheater!)
	for entry in _brazier_lights:
		var ol := entry.get("light") as OmniLight3D
		if not is_instance_valid(ol):
			continue
		var phase: float = float(entry.get("phase", 0.0))
		var base_e: float = float(entry.get("base_energy", 2.1))
		var flick := (
			sin(_t * 6.4 + phase) * 0.14
			+ sin(_t * 11.7 + phase * 1.9) * 0.08
			+ cos(_t * 4.1 - phase * 0.7) * 0.06
		)
		ol.light_energy = maxf(0.8, base_e + flick)


func _ensure_shared_materials() -> void:
	if _pillar_shader_mat == null:
		var sh := ResourceLoader.load(SHADER_PILLAR) as Shader
		if sh != null:
			_pillar_shader_mat = ShaderMaterial.new()
			_pillar_shader_mat.shader = sh
			_pillar_shader_mat.set_shader_parameter("albedo_tex", ResourceLoader.load(TEX_PILLAR))
			_pillar_shader_mat.set_shader_parameter("fissure_mask_tex", ResourceLoader.load(TEX_PILLAR_MASK))
			_pillar_shader_mat.set_shader_parameter("uv_scale", Vector2(1.0, 1.0))
			_pillar_shader_mat.set_shader_parameter("emission_strength", 2.1)

	if _brazier_mat == null:
		_brazier_mat = StandardMaterial3D.new()
		_brazier_mat.albedo_texture = ResourceLoader.load(TEX_BRAZIER) as Texture2D
		_brazier_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_brazier_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)
		_brazier_mat.metallic = 0.55
		_brazier_mat.roughness = 0.42

	if _bronze_trim_mat == null:
		_bronze_trim_mat = StandardMaterial3D.new()
		_bronze_trim_mat.albedo_color = Color("#9A6A38")
		_bronze_trim_mat.metallic = 0.58
		_bronze_trim_mat.roughness = 0.40

	if _coal_mat == null:
		_coal_mat = StandardMaterial3D.new()
		_coal_mat.albedo_color = Color("#FF7A1C")
		_coal_mat.emission_enabled = true
		_coal_mat.emission = Color("#FF6A14")
		_coal_mat.emission_energy_multiplier = 2.8
		_coal_mat.roughness = 0.35

	if _cascade_mat == null:
		var csh := ResourceLoader.load(SHADER_CASCADE) as Shader
		if csh != null:
			_cascade_mat = ShaderMaterial.new()
			_cascade_mat.shader = csh
			_cascade_mat.set_shader_parameter("lava_tex", ResourceLoader.load(TEX_LAVA_CASCADE))
			_cascade_mat.set_shader_parameter("scroll_speed", 0.62)
			_cascade_mat.set_shader_parameter("emission_strength", 2.45)

	if _flame_quad_mat == null:
		_flame_quad_mat = StandardMaterial3D.new()
		_flame_quad_mat.albedo_texture = ResourceLoader.load(TEX_FLAME_SHEET) as Texture2D
		_flame_quad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_flame_quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flame_quad_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flame_quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flame_quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_flame_quad_mat.particles_anim_h_frames = 4
		_flame_quad_mat.particles_anim_v_frames = 1
		_flame_quad_mat.particles_anim_loop = true
		_flame_quad_mat.vertex_color_use_as_albedo = true
		_flame_quad_mat.no_depth_test = false

	if _frost_flame_quad_mat == null:
		_frost_flame_quad_mat = StandardMaterial3D.new()
		var base_f := ResourceLoader.load(TEX_FLAME_SHEET) as Texture2D
		if base_f != null and base_f.get_image() != null:
			var fimg := base_f.get_image().duplicate() as Image
			fimg.convert(Image.FORMAT_RGBA8)
			for fy in range(fimg.get_height()):
				for fx in range(fimg.get_width()):
					var c := fimg.get_pixel(fx, fy)
					if c.a > 0.01:
						var lum := clampf(maxf(c.r, maxf(c.g, c.b)), 0.0, 1.0)
						fimg.set_pixel(fx, fy, Color(lum, lum, lum, c.a))
			_frost_flame_quad_mat.albedo_texture = ImageTexture.create_from_image(fimg)
		else:
			_frost_flame_quad_mat.albedo_texture = base_f
		_frost_flame_quad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_frost_flame_quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_frost_flame_quad_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_frost_flame_quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_frost_flame_quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_frost_flame_quad_mat.particles_anim_h_frames = 4
		_frost_flame_quad_mat.particles_anim_v_frames = 1
		_frost_flame_quad_mat.particles_anim_loop = true
		_frost_flame_quad_mat.vertex_color_use_as_albedo = true
		_frost_flame_quad_mat.no_depth_test = false

	if _ember_quad_mat == null:
		_ember_quad_mat = StandardMaterial3D.new()
		_ember_quad_mat.albedo_texture = ResourceLoader.load(TEX_EMBER) as Texture2D
		_ember_quad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_ember_quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ember_quad_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_ember_quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ember_quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_ember_quad_mat.vertex_color_use_as_albedo = true

	if _smoke_quad_mat == null:
		_smoke_quad_mat = StandardMaterial3D.new()
		_smoke_quad_mat.albedo_texture = ResourceLoader.load(TEX_SMOKE_PUFF) as Texture2D
		_smoke_quad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_smoke_quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_smoke_quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_smoke_quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_smoke_quad_mat.vertex_color_use_as_albedo = true


func spawn_fluted_brazier_column(base_pos: Vector3, column_height: float = 2.45, idx: int = 0) -> Node3D:
	## Builds a smooth 36-segment fluted cylindrical basalt column crowned by a wide cast-bronze
	## brazier bowl with volumetric 3D billboard pixel-art flames, rising amber sparks & flickering light.
	_ensure_shared_materials()
	var col_root := Node3D.new()
	col_root.name = "OrnateFlutedBrazier_%d" % idx
	col_root.position = base_pos
	add_child(col_root)

	# 1. Stepped circular stone & bronze plinth base rising out of the magma lake (36 radial segments!)
	_make_smooth_cyl(col_root, 0.78, 0.90, 0.72, 36, Vector3(0.0, -0.22, 0.0), _pillar_shader_mat, true)
	_make_smooth_cyl(col_root, 0.68, 0.76, 0.24, 36, Vector3(0.0, 0.24, 0.0), _bronze_trim_mat, true)
	_make_smooth_torus(col_root, 0.56, 0.69, 36, Vector3(0.0, 0.36, 0.0), _bronze_trim_mat)

	# 2. Smooth 36-segment cylindrical fluted shaft with spiral petroglyphs & glowing lava fissures
	var shaft_h := column_height
	_make_smooth_cyl(col_root, 0.44, 0.50, shaft_h, 36, Vector3(0.0, 0.36 + shaft_h * 0.5, 0.0), _pillar_shader_mat, true)

	# 3. Sculpted circular capital molding rings under the brazier
	var cap_y := 0.36 + shaft_h
	_make_smooth_torus(col_root, 0.44, 0.57, 36, Vector3(0.0, cap_y - 0.04, 0.0), _bronze_trim_mat)
	_make_smooth_cyl(col_root, 0.64, 0.50, 0.20, 36, Vector3(0.0, cap_y + 0.09, 0.0), _brazier_mat, true)

	# 4. Wide Ornate Cast-Bronze & Dark-Basalt Brazier Bowl (smooth 36-segment flared basin!)
	var bowl_y := cap_y + 0.30
	_make_smooth_cyl(col_root, 0.86, 0.58, 0.34, 36, Vector3(0.0, bowl_y, 0.0), _brazier_mat, true)
	# Heavy rounded bronze rim lip encircling the bowl opening
	_make_smooth_torus(col_root, 0.76, 0.90, 36, Vector3(0.0, bowl_y + 0.16, 0.0), _bronze_trim_mat)
	# Glowing recessed magma-coal bed inside the bowl
	_make_smooth_cyl(col_root, 0.70, 0.56, 0.08, 32, Vector3(0.0, bowl_y + 0.11, 0.0), _coal_mat, false)

	# 5. Volumetric 3D Particle Fire (Layer A: Billboard Pixel-Art Flames!)
	var fire_y := bowl_y + 0.24
	var flames := GPUParticles3D.new()
	flames.name = "BrazierFlamesGPU"
	flames.position = Vector3(0.0, fire_y, 0.0)
	flames.amount = 22
	flames.lifetime = 0.85
	flames.preprocess = 1.2
	flames.visibility_aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, 4.0, 4.0))

	var fpm := ParticleProcessMaterial.new()
	fpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fpm.emission_sphere_radius = 0.36
	fpm.direction = Vector3(0.0, 1.0, 0.0)
	fpm.spread = 16.0
	fpm.gravity = Vector3(0.0, 1.25, 0.0)
	fpm.initial_velocity_min = 0.55
	fpm.initial_velocity_max = 1.15
	fpm.scale_min = 0.75
	fpm.scale_max = 1.25
	fpm.anim_speed_min = 1.8
	fpm.anim_speed_max = 2.6
	fpm.anim_offset_max = 1.0

	var fgrad := Gradient.new()
	fgrad.offsets = PackedFloat32Array([0.0, 0.22, 0.65, 1.0])
	fgrad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.76, 0.92),
		Color(1.0, 0.78, 0.28, 0.96),
		Color(0.96, 0.36, 0.10, 0.72),
		Color(0.55, 0.12, 0.05, 0.0),
	])
	var framp := GradientTexture1D.new()
	framp.gradient = fgrad
	fpm.color_ramp = framp
	flames.process_material = fpm

	var fqm := QuadMesh.new()
	fqm.size = Vector2(0.82, 1.08)
	fqm.material = _flame_quad_mat
	flames.draw_pass_1 = fqm
	col_root.add_child(flames)

	# 6. Volumetric Rising Amber Sparks (Layer B)
	var sparks := GPUParticles3D.new()
	sparks.name = "BrazierSparksGPU"
	sparks.position = Vector3(0.0, fire_y + 0.12, 0.0)
	sparks.amount = 14
	sparks.lifetime = 1.45
	sparks.preprocess = 1.0
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 0.42
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 32.0
	spm.gravity = Vector3(0.0, 0.85, 0.0)
	spm.initial_velocity_min = 0.8
	spm.initial_velocity_max = 1.8
	spm.scale_min = 0.45
	spm.scale_max = 0.95
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	sgrad.colors = PackedColorArray([Color(1.0, 0.92, 0.56, 1.0), Color(1.0, 0.52, 0.14, 0.85), Color(0.8, 0.2, 0.05, 0.0)])
	var sramp := GradientTexture1D.new()
	sramp.gradient = sgrad
	spm.color_ramp = sramp
	sparks.process_material = spm
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.14, 0.14)
	sqm.material = _ember_quad_mat
	sparks.draw_pass_1 = sqm
	col_root.add_child(sparks)

	# 7. Localized Flickering Warm Firelight
	var ol := OmniLight3D.new()
	ol.name = "BrazierFireLight"
	ol.position = Vector3(0.0, fire_y + 0.65, 0.0)
	ol.light_color = Color("#FF9436")
	ol.light_energy = 2.15
	ol.omni_range = 8.2
	ol.omni_attenuation = 1.15
	col_root.add_child(ol)
	_brazier_lights.append({
		"light": ol,
		"phase": float(idx) * 1.45,
		"base_energy": 2.15,
	})
	return col_root


func spawn_frosted_brazier_column(base_pos: Vector3, column_height: float = 2.25, idx: int = 0) -> Node3D:
	## Builds a sculpted frosted-bronze & fluted glacial-basalt brazier column crowned by a
	## wide frosted-bronze basin spewing roaring blue-cyan elemental flames & icy sparks
	## (matching Groudon's volcanic shrine benchmark for Kyurem's Glacial Sovereign chamber!).
	_ensure_shared_materials()
	var col_root := Node3D.new()
	col_root.name = "FrostedBronzeBrazier_%d" % idx
	col_root.position = base_pos
	add_child(col_root)

	var frost_pillar_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(TEX_FROSTED_PILLAR):
		frost_pillar_mat.albedo_texture = ResourceLoader.load(TEX_FROSTED_PILLAR) as Texture2D
	frost_pillar_mat.albedo_color = Color("#B8DCF0")
	frost_pillar_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	frost_pillar_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)
	frost_pillar_mat.roughness = 0.48
	frost_pillar_mat.metallic = 0.35

	var frost_bronze_mat := StandardMaterial3D.new()
	frost_bronze_mat.albedo_color = Color("#8898A8")
	frost_bronze_mat.metallic = 0.62
	frost_bronze_mat.roughness = 0.36

	var frost_core_mat := StandardMaterial3D.new()
	frost_core_mat.albedo_color = Color("#62EEFF")
	frost_core_mat.emission_enabled = true
	frost_core_mat.emission = Color("#34D4FF")
	frost_core_mat.emission_energy_multiplier = 3.2
	frost_core_mat.roughness = 0.20

	# 1. Stepped frosted plinth base
	_make_smooth_cyl(col_root, 0.78, 0.90, 0.68, 36, Vector3(0.0, -0.22, 0.0), frost_pillar_mat, true)
	_make_smooth_cyl(col_root, 0.66, 0.75, 0.22, 36, Vector3(0.0, 0.22, 0.0), frost_bronze_mat, true)
	_make_smooth_torus(col_root, 0.56, 0.68, 36, Vector3(0.0, 0.34, 0.0), frost_bronze_mat)

	# 2. Fluted frosted-bronze spiral shaft
	var shaft_h := column_height
	_make_smooth_cyl(col_root, 0.44, 0.50, shaft_h, 36, Vector3(0.0, 0.34 + shaft_h * 0.5, 0.0), frost_pillar_mat, true)

	# 3. Sculpted capital rings & flared frosted-bronze brazier bowl
	var cap_y := 0.34 + shaft_h
	_make_smooth_torus(col_root, 0.44, 0.57, 36, Vector3(0.0, cap_y - 0.04, 0.0), frost_bronze_mat)
	_make_smooth_cyl(col_root, 0.64, 0.50, 0.20, 36, Vector3(0.0, cap_y + 0.09, 0.0), frost_pillar_mat, true)
	var bowl_y := cap_y + 0.30
	_make_smooth_cyl(col_root, 0.86, 0.58, 0.34, 36, Vector3(0.0, bowl_y, 0.0), frost_bronze_mat, true)
	_make_smooth_torus(col_root, 0.76, 0.90, 36, Vector3(0.0, bowl_y + 0.16, 0.0), frost_bronze_mat)
	_make_smooth_cyl(col_root, 0.70, 0.56, 0.08, 32, Vector3(0.0, bowl_y + 0.11, 0.0), frost_core_mat, false)

	# 4. Roaring Blue-Cyan Elemental Flame Particles (volumetric 3D pixel flames!)
	var fire_y := bowl_y + 0.24
	var flames := GPUParticles3D.new()
	flames.name = "FrostedBrazierFlamesGPU"
	flames.position = Vector3(0.0, fire_y, 0.0)
	flames.amount = 24
	flames.lifetime = 0.88
	flames.preprocess = 1.2
	flames.visibility_aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, 4.2, 4.0))

	var fpm := ParticleProcessMaterial.new()
	fpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fpm.emission_sphere_radius = 0.36
	fpm.direction = Vector3(0.0, 1.0, 0.0)
	fpm.spread = 16.0
	fpm.gravity = Vector3(0.0, 1.35, 0.0)
	fpm.initial_velocity_min = 0.60
	fpm.initial_velocity_max = 1.25
	fpm.scale_min = 0.80
	fpm.scale_max = 1.35
	fpm.anim_speed_min = 1.8
	fpm.anim_speed_max = 2.6
	fpm.anim_offset_max = 1.0

	var fgrad := Gradient.new()
	fgrad.offsets = PackedFloat32Array([0.0, 0.24, 0.66, 1.0])
	fgrad.colors = PackedColorArray([
		Color(0.88, 0.99, 1.0, 0.94),
		Color(0.32, 0.88, 1.0, 0.96),
		Color(0.10, 0.44, 0.96, 0.76),
		Color(0.08, 0.18, 0.56, 0.0),
	])
	var framp := GradientTexture1D.new()
	framp.gradient = fgrad
	fpm.color_ramp = framp
	flames.process_material = fpm

	var fqm := QuadMesh.new()
	fqm.size = Vector2(0.86, 1.16)
	fqm.material = _frost_flame_quad_mat
	flames.draw_pass_1 = fqm
	col_root.add_child(flames)

	# 5. Rising Glacial Cyan Frost Sparks
	var sparks := GPUParticles3D.new()
	sparks.name = "FrostedBrazierSparksGPU"
	sparks.position = Vector3(0.0, fire_y + 0.14, 0.0)
	sparks.amount = 16
	sparks.lifetime = 1.45
	sparks.preprocess = 1.0
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 0.42
	spm.direction = Vector3(0.0, 1.0, 0.0)
	spm.spread = 34.0
	spm.gravity = Vector3(0.0, 0.75, 0.0)
	spm.initial_velocity_min = 0.75
	spm.initial_velocity_max = 1.65
	spm.scale_min = 0.45
	spm.scale_max = 0.95
	var sgrad := Gradient.new()
	sgrad.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
	sgrad.colors = PackedColorArray([Color(0.84, 0.98, 1.0, 1.0), Color(0.28, 0.82, 1.0, 0.88), Color(0.12, 0.36, 0.86, 0.0)])
	var sramp := GradientTexture1D.new()
	sramp.gradient = sgrad
	spm.color_ramp = sramp
	sparks.process_material = spm
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.14, 0.14)
	sqm.material = _ember_quad_mat
	sparks.draw_pass_1 = sqm
	col_root.add_child(sparks)

	# 6. Localized Flickering Azure Firelight
	var ol := OmniLight3D.new()
	ol.name = "FrostedBrazierLight"
	ol.position = Vector3(0.0, fire_y + 0.65, 0.0)
	ol.light_color = Color("#4CE4FF")
	ol.light_energy = 2.25
	ol.omni_range = 8.8
	ol.omni_attenuation = 1.15
	col_root.add_child(ol)
	_brazier_lights.append({
		"light": ol,
		"phase": float(idx) * 1.45,
		"base_energy": 2.25,
	})
	return col_root


func spawn_curved_lava_cascade(center_pos: Vector3, angle_rad: float, inner_r: float, outer_r: float, top_y: float, lake_y: float, width_m: float = 0.68, idx: int = 0) -> Node3D:
	## Builds a smooth curved volumetric lava waterfall spilling naturally from the circular altar's
	## carved radial magma spillway down over the stepped rings into the magma lake, complete with
	## glowing splash foam embers & rising steam/smoke plumes!
	_ensure_shared_materials()
	var casc_root := Node3D.new()
	casc_root.name = "LavaCascade_%d" % idx
	casc_root.position = center_pos
	add_child(casc_root)

	var dir_xz := Vector3(cos(angle_rad), 0.0, sin(angle_rad))
	var tangent_xz := Vector3(-sin(angle_rad), 0.0, cos(angle_rad))

	# Build smooth curved ribbon mesh (18 lengthwise subdivisions x 4 width subdivisions)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_v := 18
	var segs_u := 4
	var grid: Array[Array] = []
	for iv in range(segs_v + 1):
		var v := float(iv) / float(segs_v)  # 0 = altar rim crest, 1 = splashing into magma lake
		# Smooth parabolic waterfall curve projecting outward over the amphitheater tiers
		var rad := lerpf(inner_r, outer_r, pow(v, 0.72))
		var py := lerpf(top_y, lake_y, pow(v, 1.55))
		# Slightly widen the stream as it fans out at the bottom splash
		var half_w := width_m * 0.5 * lerpf(0.82, 1.38, pow(v, 1.25))
		var row: Array[Dictionary] = []
		for iu in range(segs_u + 1):
			var u := float(iu) / float(segs_u)
			var side_f := (u - 0.5) * 2.0
			# Gentle convex bulge across the ribbon cross-section for volumetric fullness!
			var bulge := (1.0 - side_f * side_f) * 0.07
			var pt := dir_xz * (rad + bulge) + tangent_xz * (side_f * half_w) + Vector3(0.0, py + bulge * 0.4, 0.0)
			row.append({ "pos": pt, "uv": Vector2(u, v) })
		grid.append(row)

	for iv in range(segs_v):
		for iu in range(segs_u):
			var a: Dictionary = grid[iv][iu]
			var b: Dictionary = grid[iv][iu + 1]
			var c: Dictionary = grid[iv + 1][iu]
			var d: Dictionary = grid[iv + 1][iu + 1]
			st.set_uv(a["uv"] as Vector2)
			st.add_vertex(a["pos"] as Vector3)
			st.set_uv(b["uv"] as Vector2)
			st.add_vertex(b["pos"] as Vector3)
			st.set_uv(d["uv"] as Vector2)
			st.add_vertex(d["pos"] as Vector3)

			st.set_uv(a["uv"] as Vector2)
			st.add_vertex(a["pos"] as Vector3)
			st.set_uv(d["uv"] as Vector2)
			st.add_vertex(d["pos"] as Vector3)
			st.set_uv(c["uv"] as Vector2)
			st.add_vertex(c["pos"] as Vector3)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "LavaCascadeRibbonMesh"
	mi.mesh = st.commit()
	mi.material_override = _cascade_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	casc_root.add_child(mi)

	# Foaming lava splash particles & rising steam/smoke plume at the lake impact point!
	var splash_pos := dir_xz * (outer_r + 0.08) + Vector3(0.0, lake_y + 0.08, 0.0)

	var foam := GPUParticles3D.new()
	foam.name = "LavaFoamSplashGPU"
	foam.position = splash_pos
	foam.amount = 10
	foam.lifetime = 0.72
	foam.preprocess = 0.7
	var fpm := ParticleProcessMaterial.new()
	fpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	fpm.emission_sphere_radius = 0.26
	fpm.direction = Vector3(dir_xz.x * 0.45, 1.0, dir_xz.z * 0.45).normalized()
	fpm.spread = 36.0
	fpm.gravity = Vector3(0.0, -3.4, 0.0)
	fpm.initial_velocity_min = 0.85
	fpm.initial_velocity_max = 1.75
	fpm.scale_min = 0.45
	fpm.scale_max = 0.95
	var fgrad := Gradient.new()
	fgrad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	fgrad.colors = PackedColorArray([Color(1.0, 0.94, 0.65, 0.95), Color(1.0, 0.56, 0.16, 0.80), Color(0.75, 0.18, 0.05, 0.0)])
	var framp := GradientTexture1D.new()
	framp.gradient = fgrad
	fpm.color_ramp = framp
	foam.process_material = fpm
	var fqm := QuadMesh.new()
	fqm.size = Vector2(0.18, 0.18)
	fqm.material = _ember_quad_mat
	foam.draw_pass_1 = fqm
	casc_root.add_child(foam)

	var steam := GPUParticles3D.new()
	steam.name = "LavaSteamPlumeGPU"
	steam.position = splash_pos + Vector3(0.0, 0.12, 0.0)
	steam.amount = 8
	steam.lifetime = 2.1
	steam.preprocess = 1.4
	var stpm := ParticleProcessMaterial.new()
	stpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	stpm.emission_sphere_radius = 0.34
	stpm.direction = Vector3(0.0, 1.0, 0.0)
	stpm.spread = 22.0
	stpm.gravity = Vector3(0.0, 0.35, 0.0)
	stpm.initial_velocity_min = 0.35
	stpm.initial_velocity_max = 0.72
	stpm.scale_min = 0.65
	stpm.scale_max = 1.45
	var stgrad := Gradient.new()
	stgrad.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	stgrad.colors = PackedColorArray([
		Color(1.0, 0.78, 0.52, 0.0),
		Color(0.92, 0.64, 0.44, 0.24),
		Color(0.50, 0.38, 0.34, 0.0),
	])
	var stramp := GradientTexture1D.new()
	stramp.gradient = stgrad
	stpm.color_ramp = stramp
	steam.process_material = stpm
	var stqm := QuadMesh.new()
	stqm.size = Vector2(0.78, 0.78)
	stqm.material = _smoke_quad_mat
	steam.draw_pass_1 = stqm
	casc_root.add_child(steam)

	return casc_root


func _make_smooth_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, segs: int, pos: Vector3, mat: Material, cast_sh: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _make_smooth_torus(parent: Node3D, inner_r: float, outer_r: float, rings: int, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = rings
	tm.ring_segments = 16
	mi.mesh = tm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi
