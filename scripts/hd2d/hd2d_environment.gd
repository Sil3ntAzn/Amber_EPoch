class_name HD2DEnvironment
extends RefCounted

## Reusable Vibrant Gen 5 (Black 2 & White 2) × Mesozoic Paleo-Tech ("Amber Epoch")
## HD-2D Diorama Builder. Features high-saturation Gen 5 color grading, ACES tonemap,
## Glow/Bloom, SSAO, subtle tilt-shift DoF, GPUParticles3D amber motes, hexagonal
## basalt columns, glowing amber crystal clusters, cycad palms, giant fossil ribcage
## arches, Pokémon flower beds, and iconic 3D Med-Bay / Tech Mart / Paleo-Lab / House architecture.

const WATER_SHADER_PATH: String = "res://shaders/hd2d_water.gdshader"
const SHORE_FOAM_SHADER_PATH: String = "res://shaders/hd2d_shore_foam.gdshader"
const FOLIAGE_SWAY_SHADER_PATH: String = "res://shaders/hd2d_foliage_sway.gdshader"
const HD2D_FOLIAGE_DIR: String = "res://assets/props/hd2d_foliage/"
const HD2D_ARCH_DIR: String = "res://assets/props/hd2d_architecture/"

static var _normal_tex_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _signpost_tex_cache: Dictionary = {}
static var _godray_shader: Shader = null
static var _shore_foam_shader: Shader = null
static var _foliage_sway_shader: Shader = null


static func clear_caches() -> void:
	_normal_tex_cache.clear()
	_mat_cache.clear()
	_tex_cache.clear()
	_signpost_tex_cache.clear()
	_godray_shader = null


static func load_pixel_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


static func get_pixel_normal_map(albedo_tex: Texture2D, cache_key: String, strength: float = 2.6) -> ImageTexture:
	## Generates and caches a crisp nearest-neighbor pixel-art Sobel normal map from any
	## pixel albedo texture so rock, masonry, wood, dirt, and stone steps catch raking sunlight!
	if albedo_tex == null:
		return null
	if _normal_tex_cache.has(cache_key):
		return _normal_tex_cache[cache_key] as ImageTexture
	var src: Image = albedo_tex.get_image()
	if src == null:
		return null
	var img: Image = src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	if w < 2 or h < 2:
		return null
	# Cap normal-map synthesis at 64x64 (native pixel-art tile density) for fast boot & razor-sharp pixel grain
	if w > 64 or h > 64:
		var scale_f: float = 64.0 / float(maxi(w, h))
		w = maxi(8, int(round(float(w) * scale_f)))
		h = maxi(8, int(round(float(h) * scale_f)))
		img.resize(w, h, Image.INTERPOLATE_NEAREST)

	var luma := PackedFloat32Array()
	luma.resize(w * h)
	for y in range(h):
		for x in range(w):
			var c: Color = img.get_pixel(x, y)
			luma[y * w + x] = c.r * 0.299 + c.g * 0.587 + c.b * 0.114

	var norm_img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ym := (y - 1 + h) % h
		var yp := (y + 1) % h
		for x in range(w):
			var xm := (x - 1 + w) % w
			var xp := (x + 1) % w
			var tl: float = luma[ym * w + xm]
			var t: float  = luma[ym * w + x]
			var tr: float = luma[ym * w + xp]
			var l: float  = luma[y * w + xm]
			var r: float  = luma[y * w + xp]
			var bl: float = luma[yp * w + xm]
			var b: float  = luma[yp * w + x]
			var br: float = luma[yp * w + xp]
			var dx: float = (tr + 2.0 * r + br) - (tl + 2.0 * l + bl)
			var dy: float = (bl + 2.0 * b + br) - (tl + 2.0 * t + tr)
			var n := Vector3(-dx * strength, -dy * strength, 1.0).normalized()
			norm_img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))

	var norm_tex := ImageTexture.create_from_image(norm_img)
	_normal_tex_cache[cache_key] = norm_tex
	return norm_tex


static func make_pixel_mat(
	tex_path: String,
	albedo_tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	roughness: float = 0.92,
	triplanar: bool = false,
	emission_col: Color = Color.BLACK,
	emission_energy: float = 0.0,
	enable_normal: bool = true,
	normal_scale: float = 0.85
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := load_pixel_tex(tex_path)
	if tex != null:
		mat.albedo_texture = tex
		if enable_normal:
			var ntex := get_pixel_normal_map(tex, tex_path, 2.4)
			if ntex != null:
				mat.normal_enabled = true
				mat.normal_texture = ntex
				mat.normal_scale = normal_scale
	mat.albedo_color = albedo_tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = maxf(0.86, roughness) if enable_normal else roughness
	mat.metallic = 0.0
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
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.22
	return mat


static var _contact_shadow_tex_cache: ImageTexture = null


static func _get_contact_shadow_tex() -> ImageTexture:
	if _contact_shadow_tex_cache != null:
		return _contact_shadow_tex_cache
	var w := 32
	var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := (float(w) - 1.0) * 0.5
	var cy := (float(h) - 1.0) * 0.5
	var rx := float(w) * 0.47
	var ry := float(h) * 0.45
	for y in range(h):
		for x in range(w):
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			var d := sqrt(dx * dx + dy * dy)
			if d >= 1.0:
				continue
			# Smoothly feathered dark contact shadow disc (alpha scaled by caller to e.g. 0.45!)
			var a := 0.0
			if d <= 0.54:
				a = 1.0
			elif d <= 0.76:
				a = 0.74
			elif d <= 0.90:
				a = 0.42
			else:
				a = 0.16
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	_contact_shadow_tex_cache = ImageTexture.create_from_image(img)
	return _contact_shadow_tex_cache


static func add_ground_shadow_decal(parent: Node3D, pos: Vector3, sz: Vector2 = Vector2(1.0, 0.72), alpha: float = 0.45) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "ContactShadowDecal"
	var qm := QuadMesh.new()
	qm.size = sz
	mi.mesh = qm
	mi.position = Vector3(pos.x, pos.y + 0.024, pos.z)
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = _get_contact_shadow_tex()
	smat.albedo_color = Color(1.0, 1.0, 1.0, clampf(alpha, 0.05, 0.95))
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smat.render_priority = 4
	mi.material_override = smat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func build_world_env_and_sun(
	parent: Node3D,
	preset: String = "basalt_haven",
	focus_dist: float = 12.5
) -> Dictionary:
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.96

	# Grounded Octopath / Pewter Gym HD-2D color grading:
	# Desaturated earthy terrain & walls (~20-30% calmer) so crisp pixel Sprite3Ds,
	# glowing amber crystals, and elemental attacks pop as unmistakable focal points!
	env.adjustment_enabled = true
	env.adjustment_brightness = 0.98
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 0.90

	var sky_mat := ProceduralSkyMaterial.new()
	var sun_color := Color(1.0, 0.93, 0.80)
	var sun_energy: float = 1.32
	var sun_rot_deg := Vector3(-42.0, -38.0, 0.0)
	var amb_color := Color(0.36, 0.42, 0.54)
	var amb_energy: float = 0.36
	var fog_col := Color(0.62, 0.66, 0.64)
	var fog_density: float = 0.0075
	var glow_int: float = 0.25
	var glow_str: float = 0.62
	var glow_blm: float = 0.08
	var glow_thr: float = 1.25

	match preset:
		"bedroom", "house_f1":
			sky_mat.sky_top_color = Color(0.14, 0.12, 0.14)
			sky_mat.sky_horizon_color = Color(0.28, 0.22, 0.16)
			sky_mat.ground_bottom_color = Color(0.06, 0.05, 0.06)
			sky_mat.ground_horizon_color = Color(0.14, 0.10, 0.09)
			sun_color = Color(1.0, 0.92, 0.78)
			sun_energy = 1.05
			sun_rot_deg = Vector3(-42.0, -38.0, 0.0)
			amb_color = Color(0.48, 0.42, 0.36)
			amb_energy = 0.36
			fog_density = 0.0
			env.adjustment_saturation = 0.94
		"valencius_lab", "med_bay", "med_bay_2f", "residence_workshop", "tech_mart", "battle_dojo", \
		"sparkcrag_guildhall", "bogstilt_apricorn_workshop", "apex_battle_colosseum", \
		"paleo_lab", "fossil_nursery", "amber_arcade", "amber_preserve_lobby", "obsidian_syndicate_hq":
			# Warm Sunlit HD-2D Pokémon Interior (balanced parchment light so plaster walls never blow out!)
			sky_mat.sky_top_color = Color(0.24, 0.40, 0.60)
			sky_mat.sky_horizon_color = Color(0.86, 0.78, 0.62)
			sky_mat.ground_bottom_color = Color(0.14, 0.11, 0.09)
			sky_mat.ground_horizon_color = Color(0.30, 0.24, 0.18)
			sun_color = Color(1.0, 0.91, 0.76)
			sun_energy = 0.94 if preset in ["valencius_lab", "paleo_lab"] else 0.84
			sun_rot_deg = Vector3(-44.0, -38.0, 0.0)
			amb_color = Color(0.54, 0.47, 0.39)
			amb_energy = 0.36
			fog_density = 0.0
			env.adjustment_saturation = 0.96
		"epoch_citadel_hub":
			# Monumental Pokémon League Courtyard Cathedral — dramatic twilight-indigo vault & warm amber key!
			sky_mat.sky_top_color = Color(0.10, 0.14, 0.26)
			sky_mat.sky_horizon_color = Color(0.36, 0.40, 0.56)
			sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.14)
			sky_mat.ground_horizon_color = Color(0.20, 0.22, 0.30)
			sun_color = Color(1.0, 0.92, 0.78)
			sun_energy = 1.32
			sun_rot_deg = Vector3(-46.0, -32.0, 0.0)
			amb_color = Color(0.50, 0.56, 0.72)
			amb_energy = 0.62
			fog_density = 0.0
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 0.98
		"epoch_council_kaelen", "trial_caldera":
			# Blazing Molten Volcanic Forge Cathedral — warm basalt readability + dramatic magma glow!
			sky_mat.sky_top_color = Color(0.16, 0.09, 0.10)
			sky_mat.sky_horizon_color = Color(0.50, 0.24, 0.16)
			sky_mat.ground_bottom_color = Color(0.12, 0.06, 0.05)
			sky_mat.ground_horizon_color = Color(0.30, 0.16, 0.12)
			sun_color = Color(1.0, 0.84, 0.62)
			sun_energy = 1.36
			sun_rot_deg = Vector3(-44.0, -30.0, 0.0)
			amb_color = Color(0.64, 0.42, 0.36)
			amb_energy = 0.60
			fog_density = 0.0
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 1.00
		"epoch_council_lyra", "trial_mire":
			# Bioluminescent Twilight Canopy & Bayou Sanctuary — deep emerald-indigo shade + readable foliage!
			sky_mat.sky_top_color = Color(0.08, 0.18, 0.20)
			sky_mat.sky_horizon_color = Color(0.24, 0.46, 0.38)
			sky_mat.ground_bottom_color = Color(0.06, 0.12, 0.10)
			sky_mat.ground_horizon_color = Color(0.16, 0.28, 0.24)
			sun_color = Color(0.90, 1.0, 0.90)
			sun_energy = 1.24
			sun_rot_deg = Vector3(-44.0, -34.0, 0.0)
			amb_color = Color(0.38, 0.58, 0.50)
			amb_energy = 0.58
			fog_density = 0.0
			env.adjustment_contrast = 1.10
			env.adjustment_saturation = 0.98
		"epoch_council_vance", "trial_volt":
			# Dark Storm-Glass Electric Spire — crisp readable steel-slate architecture + electric accents!
			sky_mat.sky_top_color = Color(0.08, 0.14, 0.28)
			sky_mat.sky_horizon_color = Color(0.24, 0.38, 0.58)
			sky_mat.ground_bottom_color = Color(0.06, 0.10, 0.18)
			sky_mat.ground_horizon_color = Color(0.16, 0.24, 0.38)
			sun_color = Color(0.92, 0.96, 1.0)
			sun_energy = 1.32
			sun_rot_deg = Vector3(-46.0, -36.0, 0.0)
			amb_color = Color(0.46, 0.58, 0.78)
			amb_energy = 0.62
			fog_density = 0.0
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 1.00
		"epoch_council_petra", "trial_dragon":
			# Monumental Carved-Amber & Obsidian Dragon/Archon Vault — crisp sculpted stone + golden glow!
			sky_mat.sky_top_color = Color(0.14, 0.12, 0.18)
			sky_mat.sky_horizon_color = Color(0.44, 0.32, 0.22)
			sky_mat.ground_bottom_color = Color(0.10, 0.08, 0.11)
			sky_mat.ground_horizon_color = Color(0.26, 0.20, 0.16)
			sun_color = Color(1.0, 0.90, 0.70)
			sun_energy = 1.36
			sun_rot_deg = Vector3(-44.0, -32.0, 0.0)
			amb_color = Color(0.58, 0.50, 0.46)
			amb_energy = 0.60
			fog_density = 0.0
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 0.98
		"epoch_council_chamber":
			sky_mat.sky_top_color = Color(0.12, 0.14, 0.20)
			sky_mat.sky_horizon_color = Color(0.36, 0.32, 0.28)
			sky_mat.ground_bottom_color = Color(0.08, 0.08, 0.10)
			sky_mat.ground_horizon_color = Color(0.22, 0.20, 0.18)
			sun_color = Color(1.0, 0.92, 0.76)
			sun_energy = 1.30
			sun_rot_deg = Vector3(-44.0, -34.0, 0.0)
			amb_color = Color(0.50, 0.50, 0.58)
			amb_energy = 0.58
			fog_density = 0.0
			env.adjustment_saturation = 0.96
		"apex_observatory":
			# Starlit Storm-Glass Champion Cathedral (Sinnoh Cynthia x Unova Iris x Amber Epoch Golden Aurora!)
			sky_mat.sky_top_color = Color(0.10, 0.13, 0.26)
			sky_mat.sky_horizon_color = Color(0.48, 0.38, 0.44)
			sky_mat.ground_bottom_color = Color(0.08, 0.09, 0.14)
			sky_mat.ground_horizon_color = Color(0.24, 0.20, 0.28)
			sun_color = Color(1.0, 0.92, 0.74)
			sun_energy = 1.38
			sun_rot_deg = Vector3(-40.0, -28.0, 0.0)
			amb_color = Color(0.54, 0.56, 0.74)
			amb_energy = 0.64
			fog_density = 0.0
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 1.00
		"hall_of_epochs":
			# Sacred Pokémon Hall of Fame Sanctuary — rich dark marble serenity & golden Eternal Flame!
			sky_mat.sky_top_color = Color(0.10, 0.12, 0.22)
			sky_mat.sky_horizon_color = Color(0.40, 0.34, 0.28)
			sky_mat.ground_bottom_color = Color(0.08, 0.08, 0.12)
			sky_mat.ground_horizon_color = Color(0.24, 0.20, 0.18)
			sun_color = Color(1.0, 0.92, 0.74)
			sun_energy = 1.30
			sun_rot_deg = Vector3(-46.0, -30.0, 0.0)
			amb_color = Color(0.54, 0.50, 0.60)
			amb_energy = 0.62
			fog_density = 0.0
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 0.98
		"trial_reef":
			# Sunlit Crystal Lagoon Gym — crisp ocean-turquoise caustics + bright pearl-marble key!
			sky_mat.sky_top_color = Color(0.12, 0.36, 0.58)
			sky_mat.sky_horizon_color = Color(0.54, 0.84, 0.92)
			sky_mat.ground_bottom_color = Color(0.08, 0.22, 0.34)
			sky_mat.ground_horizon_color = Color(0.20, 0.48, 0.62)
			sun_color = Color(0.94, 0.98, 1.0)
			sun_energy = 1.28
			sun_rot_deg = Vector3(-40.0, -32.0, 0.0)
			amb_color = Color(0.42, 0.60, 0.72)
			amb_energy = 0.44
			fog_density = 0.0
			env.adjustment_saturation = 0.96
		"trial_glacier":
			# Polar Aurora Crystal Ice Rink Gym — crisp arctic-blue skylight + warm amber hearth accent!
			sky_mat.sky_top_color = Color(0.06, 0.14, 0.28)
			sky_mat.sky_horizon_color = Color(0.32, 0.62, 0.78)
			sky_mat.ground_bottom_color = Color(0.06, 0.12, 0.20)
			sky_mat.ground_horizon_color = Color(0.18, 0.34, 0.48)
			sun_color = Color(0.88, 0.96, 1.0)
			sun_energy = 1.24
			sun_rot_deg = Vector3(-42.0, -34.0, 0.0)
			amb_color = Color(0.42, 0.58, 0.74)
			amb_energy = 0.44
			fog_density = 0.0
			env.adjustment_saturation = 0.95
		"trial_canopy":
			# Sun-Dappled Glass Botanical Conservatory Gym — warm verdant sunlight + soft forest bounce!
			sky_mat.sky_top_color = Color(0.18, 0.44, 0.56)
			sky_mat.sky_horizon_color = Color(0.76, 0.88, 0.72)
			sky_mat.ground_bottom_color = Color(0.12, 0.22, 0.14)
			sky_mat.ground_horizon_color = Color(0.28, 0.44, 0.30)
			sun_color = Color(1.0, 0.96, 0.80)
			sun_energy = 1.28
			sun_rot_deg = Vector3(-40.0, -34.0, 0.0)
			amb_color = Color(0.44, 0.56, 0.44)
			amb_energy = 0.44
			fog_density = 0.0
			env.adjustment_saturation = 0.95
		"hidden_grotto", "amber_preserve_dome":
			# Lush Sun-Dappled Prehistoric Sanctuary matching Route 1 Overworld!
			sky_mat.sky_top_color = Color(0.22, 0.46, 0.70)
			sky_mat.sky_horizon_color = Color(0.76, 0.82, 0.72)
			sky_mat.ground_bottom_color = Color(0.14, 0.20, 0.14)
			sky_mat.ground_horizon_color = Color(0.32, 0.42, 0.30)
			sun_color = Color(1.0, 0.94, 0.80)
			sun_energy = 1.26
			sun_rot_deg = Vector3(-42.0, -34.0, 0.0)
			amb_color = Color(0.46, 0.56, 0.48)
			amb_energy = 0.44
			fog_density = 0.0
			env.adjustment_saturation = 0.94
		"trial_arena":
			# Grounded Pewter Gym / Octopath Stone Hall with dramatic raking skylight beams
			sky_mat.sky_top_color = Color(0.08, 0.09, 0.12)
			sky_mat.sky_horizon_color = Color(0.22, 0.20, 0.18)
			sky_mat.ground_bottom_color = Color(0.05, 0.05, 0.06)
			sky_mat.ground_horizon_color = Color(0.12, 0.11, 0.10)
			sun_color = Color(1.0, 0.92, 0.78)
			sun_energy = 1.24
			sun_rot_deg = Vector3(-42.0, -38.0, 0.0)
			amb_color = Color(0.30, 0.34, 0.44)
			amb_energy = 0.32
			fog_density = 0.0
			env.adjustment_saturation = 0.90
		"route_1":
			sky_mat.sky_top_color = Color(0.20, 0.42, 0.68)
			sky_mat.sky_horizon_color = Color(0.70, 0.76, 0.68)
			sky_mat.ground_bottom_color = Color(0.14, 0.20, 0.14)
			sky_mat.ground_horizon_color = Color(0.32, 0.42, 0.30)
			sun_color = Color(1.0, 0.93, 0.80)
			sun_energy = 1.32
			sun_rot_deg = Vector3(-42.0, -38.0, 0.0)
			amb_color = Color(0.34, 0.44, 0.48)
			amb_energy = 0.36
			fog_col = Color(0.58, 0.68, 0.62)
			fog_density = 0.0070
			env.adjustment_saturation = 0.88
		"battle_caldera":
			sky_mat.sky_top_color = Color(0.22, 0.08, 0.09)
			sky_mat.sky_horizon_color = Color(0.76, 0.38, 0.18)
			sky_mat.ground_bottom_color = Color(0.10, 0.05, 0.06)
			sky_mat.ground_horizon_color = Color(0.32, 0.16, 0.12)
			sun_color = Color(1.0, 0.84, 0.62)
			sun_energy = 1.34
			sun_rot_deg = Vector3(-42.0, -38.0, 0.0)
			amb_color = Color(0.46, 0.30, 0.26)
			amb_energy = 0.36
			fog_col = Color(0.58, 0.30, 0.20)
			fog_density = 0.0085
			env.adjustment_saturation = 0.92
		"battle_citadel":
			sky_mat.sky_top_color = Color(0.05, 0.09, 0.20)
			sky_mat.sky_horizon_color = Color(0.14, 0.36, 0.52)
			sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.12)
			sky_mat.ground_horizon_color = Color(0.10, 0.20, 0.32)
			sun_color = Color(0.88, 0.94, 1.0)
			sun_energy = 1.28
			sun_rot_deg = Vector3(-42.0, -38.0, 0.0)
			amb_color = Color(0.28, 0.40, 0.56)
			amb_energy = 0.36
			fog_col = Color(0.18, 0.34, 0.48)
			fog_density = 0.0080
			env.adjustment_saturation = 0.92
		"battle_route":
			sky_mat.sky_top_color = Color(0.22, 0.44, 0.70)
			sky_mat.sky_horizon_color = Color(0.82, 0.74, 0.58)
			sky_mat.ground_bottom_color = Color(0.16, 0.20, 0.14)
			sky_mat.ground_horizon_color = Color(0.40, 0.44, 0.32)
			sun_color = Color(1.0, 0.93, 0.80)
			sun_energy = 1.34
			sun_rot_deg = Vector3(-42.0, -38.0, 0.0)
			amb_color = Color(0.38, 0.44, 0.52)
			amb_energy = 0.36
			fog_col = Color(0.68, 0.68, 0.60)
			fog_density = 0.0065
			env.adjustment_saturation = 0.88
		_: # basalt_haven (Grounded Golden-Hour Octopath Frontier Town)
			sky_mat.sky_top_color = Color(0.20, 0.40, 0.66)
			sky_mat.sky_horizon_color = Color(0.86, 0.68, 0.48)
			sky_mat.ground_bottom_color = Color(0.14, 0.19, 0.14)
			sky_mat.ground_horizon_color = Color(0.40, 0.42, 0.34)
			sun_color = Color(1.0, 0.93, 0.80)
			sun_energy = 1.30
			sun_rot_deg = Vector3(-42.0, -38.0, 0.0)
			amb_color = Color(0.40, 0.44, 0.52)
			amb_energy = 0.36
			fog_col = Color(0.72, 0.66, 0.56)
			fog_density = 0.0070
			env.adjustment_saturation = 0.88

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY if fog_density > 0.0 else Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.06)
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb_color
	env.ambient_light_energy = amb_energy

	# Selective HDR Bloom (glow_hdr_threshold = 1.32 -> ONLY glowing crystals/runes/fire/VFX bloom, NEVER UI!)
	env.glow_enabled = true
	env.glow_intensity = maxf(0.36, glow_int + 0.12)
	env.glow_strength = maxf(0.80, glow_str)
	env.glow_bloom = maxf(0.08, glow_blm)
	env.glow_hdr_threshold = maxf(1.32, glow_thr)
	env.glow_hdr_scale = 1.45
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(1, 0.72)
	env.set_glow_level(2, 0.88)
	env.set_glow_level(3, 0.58)
	env.set_glow_level(4, 0.28)
	var grade_k := "warm_daylight"
	if preset in ["epoch_council_kaelen", "trial_caldera", "battle_caldera"]:
		grade_k = "volcanic_ember"
	elif preset in ["epoch_council_lyra", "trial_mire", "trial_canopy", "hidden_grotto", "amber_preserve_dome"]:
		grade_k = "canopy_emerald"
	elif preset in ["epoch_council_vance", "trial_volt", "battle_citadel"]:
		grade_k = "storm_cobalt"
	elif preset in ["trial_glacier", "trial_reef"]:
		grade_k = "glacial_frost"
	elif preset in ["epoch_citadel_hub", "apex_observatory", "hall_of_epochs"]:
		grade_k = "moonlit_indigo"
	env.adjustment_color_correction = LightingManager.get_color_grading_lut(grade_k)

	# Grounded Octopath SSAO (rich dark crevices under rock ledges, stairs, and wall corners!)
	env.ssao_enabled = true
	env.ssao_radius = 0.80
	env.ssao_intensity = 1.60
	env.ssao_detail = 0.75

	if fog_density > 0.0:
		env.fog_enabled = true
		env.fog_light_color = fog_col
		env.fog_density = fog_density
		env.fog_sky_affect = 0.32

	# Subtle HD-2D Tilt-Shift Depth-of-Field (far blur dialed back ~30% so upper-row landmarks stay crisp!)
	var cam_attr := CameraAttributesPractical.new()
	cam_attr.dof_blur_far_enabled = true
	cam_attr.dof_blur_far_distance = focus_dist + 8.6
	cam_attr.dof_blur_far_transition = 10.5
	cam_attr.dof_blur_near_enabled = true
	cam_attr.dof_blur_near_distance = maxf(1.8, focus_dist - 4.8)
	cam_attr.dof_blur_near_transition = 3.0
	cam_attr.dof_blur_amount = 0.044

	var we := WorldEnvironment.new()
	we.name = "HD2DWorldEnvironment"
	we.environment = env
	we.camera_attributes = cam_attr
	parent.add_child(we)

	# Dramatic Angled Raking Key Sunlight (-42, -38, 0) casting long soft PCF Sprite3D & ledge shadows!
	var sun := DirectionalLight3D.new()
	sun.name = "HD2DSunLight"
	sun.light_color = sun_color
	sun.light_energy = sun_energy
	sun.rotation_degrees = sun_rot_deg
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.85
	sun.shadow_blur = 1.50
	parent.add_child(sun)

	return { "world_env": we, "sun": sun, "camera_attributes": cam_attr }


static func _get_volumetric_godray_shader() -> Shader:
	if _godray_shader != null:
		return _godray_shader
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 ray_color : source_color = vec4(1.0, 0.93, 0.78, 0.14);

void fragment() {
	// AAA Octopath II Volumetric Light Shaft: dual-frequency animated god-ray beams + drifting dust shimmer!
	float edge_x = sin(clamp(UV.x, 0.0, 1.0) * 3.14159265);
	edge_x = pow(edge_x, 1.45);
	float top_fade = smoothstep(0.0, 0.16, UV.y);
	float bot_fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.25);
	float beam_a = 0.70 + 0.30 * sin(UV.x * 16.0 + TIME * 0.38);
	float beam_b = 0.80 + 0.20 * cos(UV.x * 32.0 - TIME * 0.52 + UV.y * 2.4);
	float mote_shimmer = 0.88 + 0.18 * sin(UV.y * 26.0 - TIME * 1.15 + UV.x * 12.0);
	float a = edge_x * top_fade * bot_fade * beam_a * beam_b * mote_shimmer * ray_color.a;
	ALBEDO = ray_color.rgb * 1.18;
	ALPHA = clamp(a, 0.0, 0.42);
}
"""
	_godray_shader = sh
	return sh


static func build_volumetric_light_shaft(
	world_pos: Vector3,
	width_m: float = 1.8,
	length_m: float = 5.6,
	rot_deg: Vector3 = Vector3(12.0, -18.0, -28.0),
	color: Color = Color(1.0, 0.93, 0.78),
	opacity: float = 0.14
) -> Node3D:
	## Angled volumetric god-ray plane pair (soft additive gradient shader, low opacity 0.12-0.18)
	## streaming from high interior windows, Trial skylights, and Route 1 canopy gaps!
	var root := Node3D.new()
	root.name = "VolumetricLightShaft"
	root.position = world_pos
	root.rotation_degrees = rot_deg

	var smat := ShaderMaterial.new()
	smat.shader = _get_volumetric_godray_shader()
	smat.set_shader_parameter("ray_color", Color(color.r, color.g, color.b, clampf(opacity, 0.05, 0.24)))

	for angle_y in [0.0, 28.0]:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(width_m, length_m)
		mi.mesh = qm
		mi.position = Vector3(0.0, -length_m * 0.5, 0.0)
		mi.rotation_degrees = Vector3(0.0, angle_y, 0.0)
		mi.material_override = smat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	return root


static func _apply_pixel_outline(img: Image, outline_col: Color) -> void:
	## Applies a crisp 1px dark-tinted outline around opaque pixels with zero semi-transparent white halos.
	var w := img.get_width()
	var h := img.get_height()
	var to_outline: Array[Vector2i] = []
	for y in range(h):
		for x in range(w):
			if img.get_pixel(x, y).a >= 0.5:
				continue
			var touches := false
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx >= 0 and nx < w and ny >= 0 and ny < h:
					if img.get_pixel(nx, ny).a >= 0.5:
						touches = true
						break
			if touches:
				to_outline.append(Vector2i(x, y))
	for pt in to_outline:
		img.set_pixel(pt.x, pt.y, Color(outline_col.r, outline_col.g, outline_col.b, 1.0))


static func make_cutout_sprite(
	tex: Texture2D,
	height_m: float,
	pos: Vector3 = Vector3.ZERO,
	flip_h: bool = false,
	billboard_y: bool = true,
	cast_shadows: bool = true,
	offset_y_ratio: float = 0.46
) -> Sprite3D:
	## Standard Octopath × BW2 HD-2D crisp pixel-art Sprite3D cutout (ALPHA_CUT_DISCARD, shaded, shadowed).
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = true
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.50
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y if billboard_y else BaseMaterial3D.BILLBOARD_DISABLED
	sp.flip_h = flip_h
	if tex != null:
		var th := maxf(1.0, float(tex.get_height()))
		sp.pixel_size = height_m / th
		sp.offset = Vector2(0.0, th * offset_y_ratio)
	sp.position = pos
	return sp


static func get_cycad_amber_cone_tex() -> ImageTexture:
	## Crisp 16x22 pixel-art golden-amber prehistoric cycad seed cone with 1px dark bronze outline.
	var key := "prop_cycad_amber_cone_v1"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(16, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_dk := Color(0.54, 0.28, 0.08, 1.0)
	var c_mid := Color(0.84, 0.52, 0.14, 1.0)
	var c_hi := Color(1.0, 0.78, 0.28, 1.0)
	var c_glint := Color(1.0, 0.93, 0.60, 1.0)
	for y in range(2, 20):
		var ny := (float(y) - 11.0) / 8.8
		var half_w := sqrt(maxf(0.0, 1.0 - ny * ny)) * 5.2
		if y < 6:
			half_w *= 0.82
		for x in range(1, 15):
			var dx := absf(float(x) - 7.5)
			if dx <= half_w:
				var diamond := ((x + y) % 3 == 0) or ((x - y + 16) % 4 == 0)
				var col := c_mid
				if float(x) < 6.5 and y < 12:
					col = c_glint if (y < 8 and x == 6) else c_hi
				elif float(x) > 9.5 or y > 15:
					col = c_dk
				elif diamond:
					col = c_dk if y > 11 else c_hi
				img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.18, 0.10, 0.04, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_mossy_rock_cluster_tex(variant: int = 0) -> ImageTexture:
	## Crisp 34x22 pixel-art mossy volcanic basalt rock cluster + scattered pebbles (1px dark outline, zero halos).
	var v := absi(variant) % 3
	var key := "prop_mossy_rock_cluster_%d" % v
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(34, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_dk := Color(0.26, 0.25, 0.27, 1.0)
	var c_mid := Color(0.42, 0.40, 0.39, 1.0)
	var c_hi := Color(0.58, 0.55, 0.50, 1.0)
	var c_moss_dk := Color(0.22, 0.36, 0.18, 1.0)
	var c_moss_lt := Color(0.38, 0.54, 0.25, 1.0)
	# 3 overlapping natural boulder silhouettes (main center-left, shoulder right, low front pebble)
	var rocks: Array[Array] = [
		[Vector2(14.0 + float(v), 13.5), Vector2(8.5, 6.8)],
		[Vector2(23.0 - float(v), 15.0), Vector2(6.5, 4.8)],
		[Vector2(7.0, 16.5), Vector2(4.6, 3.3)],
	]
	for ri in range(rocks.size()):
		var rc: Vector2 = rocks[ri][0] as Vector2
		var rr: Vector2 = rocks[ri][1] as Vector2
		for y in range(2, 21):
			for x in range(1, 33):
				var nx := (float(x) - rc.x) / rr.x
				var ny := (float(y) - rc.y) / rr.y
				var crag := 0.12 * sin(float(x + v * 5) * 0.9 + float(y) * 0.5)
				if nx * nx + ny * ny <= 1.0 + crag and y <= 19:
					var col := c_mid
					if ny < -0.32 and nx < 0.25:
						col = c_hi
					elif ny > 0.38 or nx > 0.45:
						col = c_dk
					# Organic moss cap on upper boulder shelves
					if ny < -0.22 and ny > -0.82 and absf(nx + 0.1) < 0.62 and ((x * 7 + y * 11 + v) % 5) < 3:
						col = c_moss_lt if ny < -0.48 else c_moss_dk
					elif ((x * 13 + y * 5) % 11) == 0:
						col = c_dk
					img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.11, 0.10, 0.12, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_amber_crystal_cutout_tex(glint_only: bool = false) -> ImageTexture:
	## Crisp 30x38 pixel-art faceted golden-amber prehistoric crystal cluster on mossy basalt base (1px dark outline).
	var key := "prop_amber_crystal_glint" if glint_only else "prop_amber_crystal_body"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(30, 38, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_rock := Color(0.28, 0.27, 0.30, 1.0)
	var c_rock_hi := Color(0.42, 0.40, 0.42, 1.0)
	var c_moss := Color(0.28, 0.44, 0.22, 1.0)
	var c_dk := Color(0.62, 0.28, 0.05, 1.0)
	var c_mid := Color(0.92, 0.54, 0.10, 1.0)
	var c_hi := Color(1.0, 0.78, 0.24, 1.0)
	var c_spec := Color(1.0, 0.95, 0.68, 1.0)

	# 3 angled faceted crystal prisms: [tip_x, tip_y, base_x, base_y, half_width]
	var shards: Array[Array] = [
		[7.0, 14.0, 11.0, 31.0, 3.6],
		[23.0, 12.0, 19.0, 31.0, 3.8],
		[15.0, 3.0, 15.0, 32.0, 4.9],
	]
	for sh in shards:
		var tx: float = float(sh[0]); var ty: float = float(sh[1])
		var bx: float = float(sh[2]); var by: float = float(sh[3])
		var hw: float = float(sh[4])
		for y in range(int(ty), int(by) + 1):
			var t := clampf((float(y) - ty) / maxf(1.0, by - ty), 0.0, 1.0)
			var cx := lerpf(tx, bx, t)
			var w_here := hw * (t * 2.2 if t < 0.24 else lerpf(0.55, 1.0, (t - 0.24) / 0.76))
			for x in range(2, 28):
				var dx := float(x) - cx
				if absf(dx) <= w_here:
					if glint_only:
						if absf(dx + w_here * 0.18) <= w_here * 0.42 and t > 0.14 and t < 0.84:
							img.set_pixel(x, y, c_spec if dx < 0.0 else c_hi)
					else:
						var col := c_mid
						if dx < -w_here * 0.22:
							col = c_spec if (t > 0.18 and t < 0.46) else c_hi
						elif dx > w_here * 0.26:
							col = c_dk
						elif int(x + y) % 5 == 0 and t < 0.65:
							col = c_hi
						img.set_pixel(x, y, col)

	if not glint_only:
		# Grounded mossy basalt plinth hugging the crystal roots
		for y in range(27, 36):
			for x in range(4, 26):
				var nx := (float(x) - 15.0) / 10.5
				var ny := (float(y) - 32.0) / 4.2
				if nx * nx + ny * ny <= 1.0:
					var col := c_rock_hi if y < 30 else c_rock
					if y <= 29 and (x % 3 == 0):
						col = c_moss
					img.set_pixel(x, y, col)
		_apply_pixel_outline(img, Color(0.18, 0.09, 0.04, 1.0))

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_hex_basalt_outcrop_tex(variant: int = 0) -> ImageTexture:
	## Crisp 42x48 pixel-art stepped hexagonal basalt columns with beveled pale-slate caps & mossy joints.
	var v := absi(variant) % 2
	var key := "prop_hex_basalt_outcrop_%d" % v
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(42, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_cap_hi := Color(0.56, 0.58, 0.62, 1.0)
	var c_cap_mid := Color(0.42, 0.45, 0.50, 1.0)
	var c_face_lt := Color(0.34, 0.37, 0.44, 1.0)
	var c_face_mid := Color(0.25, 0.28, 0.34, 1.0)
	var c_face_dk := Color(0.17, 0.19, 0.25, 1.0)
	var c_moss_lt := Color(0.36, 0.52, 0.24, 1.0)
	var c_moss_dk := Color(0.22, 0.35, 0.16, 1.0)

	# Stepped basalt pillars [center_x, top_y, half_width, bottom_y] drawn back-to-front!
	var pillars: Array[Array] = [
		[22, 5 if v == 0 else 8, 6, 45],
		[13, 13 if v == 0 else 10, 6, 45],
		[31, 16 if v == 0 else 14, 5, 45],
		[20, 21, 6, 46],
		[9, 27, 5, 46],
		[33, 28, 5, 46],
	]
	for pl in pillars:
		var cx: int = int(pl[0])
		var ty: int = int(pl[1])
		var hw: int = int(pl[2])
		var by: int = int(pl[3])
		for y in range(ty, by):
			for x in range(cx - hw, cx + hw + 1):
				if x < 1 or x >= 41 or y < 1 or y >= 47:
					continue
				var rel_x := x - cx
				if y <= ty + 2:
					# Beveled hexagonal top cap
					var cap_trim := 2 if y == ty else (1 if y == ty + 1 else 0)
					if abs(rel_x) <= hw - cap_trim:
						var is_moss := ((x + y + v) % 4 == 0) and y == ty + 1
						img.set_pixel(x, y, c_moss_lt if is_moss else (c_cap_hi if rel_x <= 0 else c_cap_mid))
				else:
					# Vertical 3-facet basalt shaft (lit left facet, mid center facet, shadowed right facet)
					var col := c_face_mid
					if rel_x <= -hw + 2:
						col = c_face_lt
					elif rel_x >= hw - 2:
						col = c_face_dk
					# Horizontal fracture cracks & mossy ledges
					if (y - ty) % 9 == 0 and abs(rel_x) < hw:
						col = c_face_dk
					elif y == ty + 3 and abs(rel_x) <= hw - 1 and (x % 3 == 0):
						col = c_moss_dk
					elif y >= by - 4 and ((x * 5 + y * 3) % 4 == 0):
						col = c_moss_dk
					img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.09, 0.10, 0.14, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_street_lantern_tex(lit_glass_only: bool = false) -> ImageTexture:
	## Crisp 28x54 pixel-art wrought-iron & oak Amber Street Lantern with carved sandstone plinth!
	var key := "prop_street_lantern_glow" if lit_glass_only else "prop_street_lantern_body"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(28, 54, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_stone_hi := Color(0.74, 0.68, 0.58, 1.0)
	var c_stone_dk := Color(0.52, 0.47, 0.40, 1.0)
	var c_wood_hi := Color(0.54, 0.36, 0.20, 1.0)
	var c_wood_dk := Color(0.32, 0.20, 0.11, 1.0)
	var c_iron_hi := Color(0.32, 0.34, 0.40, 1.0)
	var c_iron_dk := Color(0.16, 0.17, 0.21, 1.0)
	var c_amber_hi := Color(1.0, 0.92, 0.58, 1.0)
	var c_amber_mid := Color(0.98, 0.72, 0.24, 1.0)

	if not lit_glass_only:
		# Carved stepped sandstone plinth (y=44..51)
		for y in range(44, 52):
			var hw := 5 if y >= 47 else 4
			for x in range(14 - hw, 14 + hw):
				img.set_pixel(x, y, c_stone_hi if x < 14 and y < 49 else c_stone_dk)
		# Tapered oak timber lamp post with iron collar bands (y=15..44)
		for y in range(15, 44):
			for x in range(12, 16):
				var is_band := (y == 22 or y == 36 or y == 15)
				if is_band:
					img.set_pixel(x, y, c_iron_hi if x < 14 else c_iron_dk)
				else:
					img.set_pixel(x, y, c_wood_hi if x < 14 else c_wood_dk)
		# Ornate wrought-iron scroll arms flanking lantern collar (y=14..19)
		for dx: int in [-4, -3, 3, 4]:
			img.set_pixel(14 + dx, 17, c_iron_dk)
			img.set_pixel(14 + dx, 18, c_iron_hi if dx < 0 else c_iron_dk)
		for x in range(10, 18):
			img.set_pixel(x, 15, c_iron_hi if x < 14 else c_iron_dk)
			img.set_pixel(x, 16, c_iron_dk)
		# Lantern iron cage & sloped hooded roof + finial (y=3..14)
		for y in range(7, 15):
			for x in range(10, 18):
				if x == 10 or x == 17 or x == 13 or y == 14:
					img.set_pixel(x, y, c_iron_dk if x >= 14 else c_iron_hi)
				else:
					img.set_pixel(x, y, c_amber_hi if (x <= 13 and y <= 11) else c_amber_mid)
		# Hooded cap & finial spire
		for y in range(3, 7):
			var hw := 6 - (6 - y)
			if y == 3:
				hw = 1
			elif y == 4:
				hw = 2
			for x in range(14 - hw, 14 + hw):
				img.set_pixel(x, y, c_iron_hi if x < 14 else c_iron_dk)
		_apply_pixel_outline(img, Color(0.08, 0.08, 0.11, 1.0))
	else:
		# Glowing amber glass pane overlay only (driven by DuskLightController!)
		for y in range(8, 14):
			for x in range(11, 17):
				if x != 13:
					img.set_pixel(x, y, c_amber_hi if (x < 14 and y < 12) else c_amber_mid)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_wildflower_bush_tex(variant: int = 0) -> ImageTexture:
	## Crisp 24x20 pixel-art organic prehistoric wildflower bush & clover cluster (1px dark green outline!).
	var v := absi(variant) % 4
	var key := "prop_wildflower_bush_%d" % v
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(24, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var leaf_dk := Color(0.16, 0.34, 0.15, 1.0)
	var leaf_mid := Color(0.25, 0.48, 0.20, 1.0)
	var leaf_hi := Color(0.39, 0.62, 0.26, 1.0)
	var petals: Array[Array] = [
		[Color(0.88, 0.34, 0.28, 1.0), Color(0.98, 0.58, 0.46, 1.0)],
		[Color(0.92, 0.72, 0.20, 1.0), Color(1.0, 0.88, 0.46, 1.0)],
		[Color(0.34, 0.66, 0.84, 1.0), Color(0.64, 0.88, 0.98, 1.0)],
		[Color(0.92, 0.88, 0.76, 1.0), Color(1.0, 0.98, 0.92, 1.0)],
	]
	var p_col: Color = petals[v][0] as Color
	var p_hi: Color = petals[v][1] as Color
	var p_ctr := Color(1.0, 0.84, 0.24, 1.0) if v != 1 else Color(0.86, 0.40, 0.14, 1.0)

	# 3 lush rounded foliage lobes forming an organic shrub silhouette
	var lobes: Array[Array] = [
		[Vector2(12.0, 12.5), Vector2(8.5, 5.5)],
		[Vector2(6.5, 14.2), Vector2(4.8, 3.8)],
		[Vector2(17.5, 14.0), Vector2(4.8, 3.8)],
	]
	for lb in lobes:
		var lc: Vector2 = lb[0] as Vector2
		var lr: Vector2 = lb[1] as Vector2
		for y in range(4, 19):
			for x in range(1, 23):
				var nx := (float(x) - lc.x) / lr.x
				var ny := (float(y) - lc.y) / lr.y
				if nx * nx + ny * ny <= 1.0 + 0.10 * sin(float(x * 3 + y)):
					var col := leaf_mid
					if ny < -0.25:
						col = leaf_hi
					elif ny > 0.35:
						col = leaf_dk
					img.set_pixel(x, y, col)
	# Bright pixel blossoms nestled across the upper bush foliage
	var blooms: Array[Vector2i] = [
		Vector2i(7, 10), Vector2i(12, 8), Vector2i(17, 11), Vector2i(10, 14), Vector2i(15, 14),
	]
	for b: Vector2i in blooms:
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			img.set_pixel(b.x + d.x, b.y + d.y, p_hi if d.y < 0 else p_col)
		img.set_pixel(b.x, b.y, p_ctr)

	_apply_pixel_outline(img, Color(0.08, 0.16, 0.08, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_meadow_bed_pad_tex() -> ImageTexture:
	## Soft organic 40x24 pixel-art mossy meadow earth & clover ground pad for wildflower clusters (zero wooden boxes!).
	var key := "prop_meadow_bed_pad_v1"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(40, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_soil := Color(0.32, 0.25, 0.17, 1.0)
	var c_moss_dk := Color(0.22, 0.36, 0.17, 1.0)
	var c_moss_lt := Color(0.32, 0.48, 0.22, 1.0)
	for y in range(24):
		for x in range(40):
			var nx := (float(x) - 19.5) / 17.5
			var ny := (float(y) - 11.5) / 9.5
			var wobble := 0.12 * sin(float(x) * 0.55) * cos(float(y) * 0.65)
			var d := nx * nx + ny * ny + wobble
			if d <= 0.92:
				var h := absi((x * 73856093) ^ (y * 19349663)) % 13
				if d < 0.52:
					img.set_pixel(x, y, c_soil if h < 8 else c_moss_dk)
				elif h < 10:
					img.set_pixel(x, y, c_moss_lt if h < 5 else c_moss_dk)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_potted_fern_cutout_tex(variant: int = 0) -> ImageTexture:
	## Crisp 26x34 pixel-art ribbed terracotta pot + lush prehistoric fern fronds (1px dark outline, zero BoxMesh pots!).
	var v := absi(variant) % 2
	var key := "prop_potted_fern_%d" % v
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(26, 34, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pot_hi := Color(0.84, 0.44, 0.26, 1.0)
	var pot_mid := Color(0.68, 0.32, 0.18, 1.0)
	var pot_dk := Color(0.46, 0.20, 0.11, 1.0)
	var leaf_dk := Color(0.16, 0.36, 0.16, 1.0)
	var leaf_mid := Color(0.28, 0.52, 0.22, 1.0)
	var leaf_hi := Color(0.46, 0.68, 0.28, 1.0)

	# Fanned prehistoric fern fronds emerging from top of terracotta pot (y=3..20)
	var frond_angles: Array[float] = [-1.05, -0.58, -0.15, 0.28, 0.72, 1.12]
	for fi in range(frond_angles.size()):
		var ang: float = frond_angles[fi] + (0.06 if v == 1 else 0.0)
		var flen: float = 11.0 if (fi == 2 or fi == 3) else (9.5 if (fi == 1 or fi == 4) else 7.8)
		for step in range(2, int(flen * 2.0)):
			var t := float(step) / (flen * 2.0)
			var fx := 13.0 + sin(ang) * t * flen
			var fy := 20.0 - cos(ang) * t * flen + t * t * 3.2
			var ix := clampi(int(round(fx)), 2, 23)
			var iy := clampi(int(round(fy)), 2, 20)
			var col := leaf_hi if t > 0.6 else (leaf_mid if t > 0.3 else leaf_dk)
			img.set_pixel(ix, iy, col)
			if t > 0.22 and t < 0.88:
				img.set_pixel(clampi(ix + 1, 2, 23), iy, leaf_mid if fi >= 3 else leaf_hi)
				img.set_pixel(ix, clampi(iy - 1, 2, 20), leaf_hi if t > 0.5 else leaf_dk)

	# Ribbed terracotta pot body + rolled rim (y=19..32)
	for y in range(19, 33):
		var t := float(y - 19) / 13.0
		var hw := 6.2 if y <= 21 else lerpf(5.4, 3.8, t)
		for x in range(4, 22):
			if absf(float(x) - 12.5) <= hw:
				var col := pot_mid
				if float(x) < 11.0:
					col = pot_hi
				elif float(x) > 14.5 or y == 22 or y == 32:
					col = pot_dk
				img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.14, 0.10, 0.08, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_oak_barrel_cutout_tex(with_water_top: bool = false) -> ImageTexture:
	## High-density 40x46 pixel-art iron-banded oak barrel matching house prop texel scale (~56px/m, fine 1px outline!).
	var key := "prop_oak_barrel_water_v2" if with_water_top else "prop_oak_barrel_std_v2"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w: int = 40
	var h: int = 46
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var w_spec := Color(0.74, 0.53, 0.30, 1.0)
	var w_hi   := Color(0.62, 0.42, 0.22, 1.0)
	var w_mid  := Color(0.49, 0.32, 0.17, 1.0)
	var w_sh   := Color(0.36, 0.23, 0.12, 1.0)
	var w_dk   := Color(0.24, 0.15, 0.08, 1.0)
	var iron_hi  := Color(0.46, 0.48, 0.54, 1.0)
	var iron_mid := Color(0.30, 0.32, 0.37, 1.0)
	var iron_dk  := Color(0.18, 0.19, 0.23, 1.0)
	var rivet_c  := Color(0.66, 0.68, 0.74, 1.0)
	var water_hi := Color(0.50, 0.80, 0.90, 1.0)
	var water_md := Color(0.30, 0.62, 0.76, 1.0)
	var water_dk := Color(0.18, 0.42, 0.56, 1.0)

	var cx: float = 19.5
	for y in range(6, 43):
		var ny: float = (float(y) - 24.5) / 18.5
		var hw: float = 11.4 + (1.0 - ny * ny) * 3.4
		for x in range(3, 37):
			var dx: float = float(x) - cx
			if absf(dx) > hw:
				continue
			# Curved top rim & recessed lid / water surface (y = 6..12)
			var lid_dy: float = (float(y) - 9.2) / 3.4
			var lid_dx: float = dx / maxf(1.0, hw - 0.8)
			if y <= 13 and (lid_dx * lid_dx + lid_dy * lid_dy) <= 1.0:
				var rim_d: float = lid_dx * lid_dx + lid_dy * lid_dy
				if rim_d >= 0.70:
					img.set_pixel(x, y, w_spec if y < 9 else w_hi)
				elif with_water_top:
					var rip: bool = (y == 9 and absi(int(dx)) <= 5 and ((x + y) % 3 == 0))
					img.set_pixel(x, y, water_hi if rip else (water_dk if y <= 8 else water_md))
				else:
					var plank_g: bool = (int(x - 4) % 5 == 0)
					var lid_c: Color = w_dk if y <= 8 else (w_sh if plank_g else w_mid)
					img.set_pixel(x, y, lid_c)
				continue

			# Two hammered iron barrel hoops (y=15..17 and y=32..34) + subtle underside shadow
			if (y >= 15 and y <= 17) or (y >= 32 and y <= 34):
				var is_top_edge: bool = (y == 15 or y == 32)
				var is_bot_edge: bool = (y == 17 or y == 34)
				var col: Color = iron_hi if (is_top_edge and dx < 3.0) else (iron_dk if (is_bot_edge or dx > 5.0) else iron_mid)
				if (y == 16 or y == 33) and (absi(int(dx + 7.0)) <= 0 or absi(int(dx - 0.0)) <= 0 or absi(int(dx - 7.0)) <= 0):
					col = rivet_c
				img.set_pixel(x, y, col)
			else:
				# Cylindrical shaded vertical oak staves with crisp 1px dark stave seams
				var u: float = dx / maxf(1.0, hw)
				var col: Color = w_spec if u < -0.52 else (w_hi if u < -0.14 else (w_mid if u < 0.34 else (w_sh if u < 0.72 else w_dk)))
				# Curved stave seams converging subtly toward top/bottom
				var stave_coord: float = dx * (1.0 + ny * ny * 0.14)
				var near_seam: bool = absf(fposmod(stave_coord + 24.0, 4.6) - 2.3) < 0.45
				if near_seam:
					col = col.darkened(0.26)
				# Shadow directly under each iron hoop & under top rim
				if y == 13 or y == 18 or y == 35:
					col = col.darkened(0.28)
				elif y >= 41:
					col = col.darkened(0.24)
				img.set_pixel(x, y, col)

	_apply_pixel_outline(img, Color(0.13, 0.09, 0.06, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_supply_crate_cutout_tex() -> ImageTexture:
	## High-density 56x58 pixel-art stacked timber expedition supply crates matching house prop texel scale (~56px/m, fine 1px outline!).
	var key := "prop_supply_crate_stack_v2"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var w: int = 56
	var h: int = 58
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var w_top  := Color(0.79, 0.59, 0.34, 1.0)
	var w_hi   := Color(0.69, 0.49, 0.26, 1.0)
	var w_mid  := Color(0.56, 0.38, 0.20, 1.0)
	var w_sh   := Color(0.43, 0.28, 0.14, 1.0)
	var w_dk   := Color(0.30, 0.19, 0.10, 1.0)
	var seam   := Color(0.22, 0.14, 0.07, 1.0)
	var iron_h := Color(0.44, 0.45, 0.50, 1.0)
	var iron_d := Color(0.22, 0.23, 0.27, 1.0)
	var amber_h := Color(1.00, 0.84, 0.34, 1.0)
	var amber_m := Color(0.92, 0.64, 0.18, 1.0)
	var amber_d := Color(0.60, 0.36, 0.10, 1.0)

	# Helper closure to paint a richly detailed wooden crate (top beveled lip + recessed planks + frame + diagonal brace + corner iron brackets!)
	var draw_crate := func(x0: int, y0: int, x1: int, y1: int, draw_emblem: bool) -> void:
		var cw: int = x1 - x0
		var ch: int = y1 - y0
		var top_lip: int = 4
		var frame_w: int = 4
		# 1. Sunlit top bevel plane (slight 3/4 depth lip!)
		for y in range(y0, y0 + top_lip):
			var inset: int = (y0 + top_lip - 1 - y) / 2
			for x in range(x0 + inset, x1 - inset):
				var c: Color = w_top if y == y0 else (w_hi if (x % 7 != 0) else w_mid)
				if y == y0 + top_lip - 1:
					c = w_sh
				img.set_pixel(x, y, c)
		# 2. Front face planks + diagonal slat + outer frame rails
		var fy0: int = y0 + top_lip
		for y in range(fy0, y1):
			for x in range(x0, x1):
				var lx: int = x - x0
				var ly: int = y - fy0
				var fh: int = y1 - fy0
				var in_left: bool   = lx < frame_w
				var in_right: bool  = lx >= cw - frame_w
				var in_top: bool    = ly < frame_w
				var in_bot: bool    = ly >= fh - frame_w
				var is_frame: bool  = in_left or in_right or in_top or in_bot

				var col: Color = w_mid
				if is_frame:
					if in_top:
						col = w_top if ly == 0 else (w_hi if ly < frame_w - 1 else w_sh)
					elif in_bot:
						col = w_hi if ly == fh - frame_w else (w_sh if ly < fh - 1 else w_dk)
					elif in_left:
						col = w_hi if lx < 2 else (w_mid if lx == 2 else w_sh)
					else:
						col = w_mid if lx == cw - frame_w else (w_sh if lx < cw - 1 else w_dk)
					# Inner miter/groove shadow separating frame from recessed interior
					if (lx == frame_w - 1 and not in_top and not in_bot) or (ly == frame_w - 1 and not in_left and not in_right):
						col = seam
				else:
					# Recessed horizontal planks with subtle grain & 1px horizontal plank seams
					var inner_h: int = maxi(1, fh - frame_w * 2)
					var iy: int = ly - frame_w
					var ix: int = lx - frame_w
					var inner_w: int = maxi(1, cw - frame_w * 2)
					var plank_h: int = maxi(4, inner_h / 4)
					var p_row: int = iy % plank_h
					var shade_x: float = float(ix) / float(inner_w)
					col = w_hi if shade_x < 0.25 else (w_mid if shade_x < 0.72 else w_sh)
					if p_row == 0:
						col = seam
					elif p_row == 1:
						col = col.lightened(0.08)
					elif ((ix * 7 + iy * 13) % 23 == 0):
						col = col.darkened(0.10)
					# Diagonal reinforcement wooden brace across interior
					var diag_d: float = absf(float(ix) / float(inner_w) - float(iy) / float(inner_h))
					if diag_d < 0.13:
						col = w_hi if diag_d < 0.05 else w_mid
					elif diag_d < 0.17:
						col = w_dk
					# Top/left inner recess shadow cast by frame
					if iy == 0 or ix == 0:
						col = col.darkened(0.32)
				img.set_pixel(x, y, col)

		# 3. Forged iron corner brackets + bronze nail dots on all 4 corners of front face
		for corner in [
			Vector2i(x0 + 1, fy0 + 1),
			Vector2i(x1 - 4, fy0 + 1),
			Vector2i(x0 + 1, y1 - 4),
			Vector2i(x1 - 4, y1 - 4),
		]:
			var cx0: int = (corner as Vector2i).x
			var cy0: int = (corner as Vector2i).y
			for by in range(3):
				for bx in range(3):
					var bc: Color = iron_h if (bx == 0 or by == 0) else iron_d
					if bx == 1 and by == 1:
						bc = w_top
					img.set_pixel(cx0 + bx, cy0 + by, bc)

		# 4. Crisp faceted amber-gold diamond expedition crest stencil in center of lower crate
		if draw_emblem:
			var ex: int = (x0 + x1) / 2
			var ey: int = (fy0 + y1) / 2
			for dy in range(-5, 6):
				for dx in range(-5, 6):
					var md: int = absi(dx) + absi(dy)
					if md == 5:
						img.set_pixel(ex + dx, ey + dy, amber_d)
					elif md <= 4:
						var ac: Color = amber_h if (dx <= 0 and dy <= 0 and md <= 2) else (amber_m if md <= 3 else amber_d)
						img.set_pixel(ex + dx, ey + dy, ac)

	# Bottom wide expedition crate (x=5..50, y=26..55)
	draw_crate.call(5, 26, 51, 55, true)
	# Subtle cast shadow of upper crate resting onto lower crate top lip
	for sx in range(13, 44):
		for sy in range(26, 29):
			var base_c := img.get_pixel(sx, sy)
			if base_c.a > 0.5:
				img.set_pixel(sx, sy, base_c.darkened(0.34))
	# Upper smaller offset expedition crate (x=13..42, y=6..27)
	draw_crate.call(13, 6, 43, 27, false)

	_apply_pixel_outline(img, Color(0.14, 0.09, 0.06, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_pier_bucket_cutout_tex() -> ImageTexture:
	## Crisp 22x20 pixel-art iron bait bucket + coiled hemp dock rope (1px dark outline!).
	var key := "prop_pier_bait_bucket_v1"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(22, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var iron_hi := Color(0.56, 0.60, 0.66, 1.0)
	var iron_mid := Color(0.38, 0.41, 0.47, 1.0)
	var iron_dk := Color(0.22, 0.24, 0.29, 1.0)
	var rope_hi := Color(0.84, 0.72, 0.44, 1.0)
	var rope_dk := Color(0.58, 0.46, 0.24, 1.0)
	# Coiled dock rope resting to the right (x=12..20, y=12..18)
	for y in range(12, 18):
		for x in range(12, 20):
			var d := Vector2((float(x) - 15.5) / 3.8, (float(y) - 15.0) / 2.6).length()
			if d <= 1.0 and d >= 0.32:
				img.set_pixel(x, y, rope_hi if (x + y) % 2 == 0 else rope_dk)
	# Tapered galvanized bait bucket (x=3..13, y=5..18)
	for y in range(6, 18):
		var t := float(y - 6) / 12.0
		var hw := lerpf(4.6, 3.4, t)
		for x in range(3, 14):
			var dx := float(x) - 8.0
			if absf(dx) <= hw:
				var col := iron_hi if dx < -1.2 else (iron_dk if dx > 1.5 else iron_mid)
				if y == 6 or y == 10:
					col = iron_dk
				img.set_pixel(x, y, col)
	# Arched wire bail handle
	for x in range(5, 12):
		var hy := 4 if (x >= 7 and x <= 9) else 5
		img.set_pixel(x, hy, iron_hi)
	_apply_pixel_outline(img, Color(0.10, 0.11, 0.14, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_hanging_lantern_tex(lit_glass_only: bool = false) -> ImageTexture:
	## Crisp 18x26 pixel-art wrought-iron & amber hanging harbor/stall lantern (1px dark outline!).
	var key := "prop_hanging_lantern_glow" if lit_glass_only else "prop_hanging_lantern_body"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(18, 26, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var iron_hi := Color(0.36, 0.38, 0.44, 1.0)
	var iron_dk := Color(0.16, 0.17, 0.22, 1.0)
	var amber_hi := Color(1.0, 0.92, 0.56, 1.0)
	var amber_mid := Color(0.98, 0.72, 0.22, 1.0)

	if not lit_glass_only:
		# Top iron suspension ring & hood (y=2..9)
		for y in range(2, 6):
			img.set_pixel(8, y, iron_hi); img.set_pixel(9, y, iron_dk)
		for y in range(6, 10):
			var hw := y - 4
			for x in range(9 - hw, 9 + hw):
				img.set_pixel(x, y, iron_hi if x < 9 else iron_dk)
		# Lantern glass chamber & iron bars (y=10..20)
		for y in range(10, 21):
			for x in range(4, 14):
				if x == 4 or x == 13 or x == 8 or y == 20:
					img.set_pixel(x, y, iron_dk if x >= 9 else iron_hi)
				else:
					img.set_pixel(x, y, amber_hi if (x < 9 and y < 17) else amber_mid)
		# Bottom finial drop (y=21..23)
		for x in range(6, 12):
			img.set_pixel(x, 21, iron_dk)
		img.set_pixel(8, 22, iron_dk); img.set_pixel(9, 22, iron_dk)
		_apply_pixel_outline(img, Color(0.08, 0.08, 0.12, 1.0))
	else:
		for y in range(11, 20):
			for x in range(5, 13):
				if x != 8:
					img.set_pixel(x, y, amber_hi if (x < 9 and y < 17) else amber_mid)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_berry_basket_tex(berry_col: Color, berry_hi: Color) -> ImageTexture:
	## Crisp 24x20 pixel-art woven wicker basket overflowing with shaded pixel berries (zero SphereMesh balls!).
	var key := "prop_berry_basket_%s" % berry_col.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(24, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var w_hi := Color(0.84, 0.66, 0.36, 1.0)
	var w_mid := Color(0.68, 0.48, 0.24, 1.0)
	var w_dk := Color(0.44, 0.29, 0.14, 1.0)
	var leaf := Color(0.24, 0.50, 0.20, 1.0)
	var b_dk := berry_col.darkened(0.32)
	# Overflowing mound of 5 pixel berries peeking out of basket top (y=4..11)
	for bc: Vector2i in [Vector2i(7, 8), Vector2i(12, 6), Vector2i(16, 8), Vector2i(9, 10), Vector2i(14, 10)]:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if dx * dx + dy * dy <= 5:
					var px: int = clampi(bc.x + dx, 2, 21)
					var py: int = clampi(bc.y + dy, 2, 13)
					var col := berry_hi if (dx < 0 and dy < 0) else (b_dk if dy > 1 else berry_col)
					img.set_pixel(px, py, col)
		img.set_pixel(bc.x, clampi(bc.y - 2, 2, 13), leaf)
	# Woven wicker basket body (y=10..18)
	for y in range(10, 19):
		var t := float(y - 10) / 8.0
		var hw := lerpf(8.5, 6.2, t)
		for x in range(2, 22):
			if absf(float(x) - 11.5) <= hw:
				var weave := ((x / 2 + y / 2) % 2 == 0)
				var col := w_hi if (y == 10 or (weave and x < 14)) else (w_dk if y == 18 or x > 15 else w_mid)
				img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.14, 0.09, 0.05, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_honey_jar_tex(honey_col: Color, honey_hi: Color) -> ImageTexture:
	## Crisp 16x22 pixel-art glass amber-honey jar with cork stopper & warm specular highlight!
	var key := "prop_honey_jar_%s" % honey_col.to_html(false)
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(16, 22, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cork_hi := Color(0.70, 0.50, 0.28, 1.0)
	var cork_dk := Color(0.44, 0.28, 0.14, 1.0)
	var glass_rim := Color(0.86, 0.92, 0.94, 1.0)
	var h_dk := honey_col.darkened(0.28)
	# Cork stopper (y=3..6)
	for y in range(3, 7):
		for x in range(6, 10):
			img.set_pixel(x, y, cork_hi if x < 8 else cork_dk)
	# Glass collar neck (y=6..8)
	for x in range(5, 11):
		img.set_pixel(x, 7, glass_rim)
	# Rounded honey glass belly (y=8..20)
	for y in range(8, 20):
		var hw := 4.8 if (y >= 10 and y <= 18) else 3.6
		for x in range(2, 14):
			var dx := float(x) - 7.5
			if absf(dx) <= hw:
				var col := honey_hi if (dx < -1.0 and y < 16) else (h_dk if (dx > 2.0 or y >= 18) else honey_col)
				if x == 5 and y >= 10 and y <= 15:
					col = Color(1.0, 0.96, 0.78, 1.0)
				img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.16, 0.09, 0.04, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_herb_bundle_tex(variant: int = 0) -> ImageTexture:
	## Crisp 16x24 pixel-art hanging dried prehistoric herb bundle tied with hemp twine!
	var v := absi(variant) % 2
	var key := "prop_herb_bundle_%d" % v
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(16, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var twine := Color(0.80, 0.66, 0.36, 1.0)
	var leaf_dk := Color(0.18, 0.38, 0.16, 1.0)
	var leaf_mid := Color(0.30, 0.54, 0.22, 1.0)
	var leaf_hi := Color(0.46, 0.68, 0.28, 1.0)
	var bud := Color(0.94, 0.74, 0.26, 1.0) if v == 0 else Color(0.86, 0.44, 0.56, 1.0)

	# Hanging twine & gathered stems at top (y=2..8)
	for y in range(2, 8):
		img.set_pixel(7, y, twine if y <= 4 else leaf_dk)
		img.set_pixel(8, y, twine if y <= 4 else leaf_mid)
	for x in range(6, 10):
		img.set_pixel(x, 7, twine)
	# Fanning dried herb leaves hanging downward (y=8..21)
	for y in range(8, 22):
		var t := float(y - 8) / 13.0
		var hw := lerpf(1.8, 4.8, sin(t * PI * 0.85))
		for x in range(2, 14):
			var dx := float(x) - 7.5
			if absf(dx) <= hw and ((x + y) % 4 != 0 or y < 14):
				var col := leaf_hi if dx < -0.5 else (leaf_dk if dx > 1.2 else leaf_mid)
				if y >= 17 and (x % 3 == 0):
					col = bud
				img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.08, 0.15, 0.08, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_ammonite_keystone_tex() -> ImageTexture:
	## Crisp 36x36 pixel-art carved fossil ivory & glowing amber Ammonite Keystone Medallion (replaces Sphere+Torus!).
	var key := "prop_ammonite_keystone_v1"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(36, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bone_hi := Color(0.92, 0.87, 0.74, 1.0)
	var bone_mid := Color(0.76, 0.70, 0.58, 1.0)
	var bone_dk := Color(0.48, 0.42, 0.34, 1.0)
	var amb_hi := Color(1.0, 0.88, 0.40, 1.0)
	var amb_mid := Color(0.96, 0.62, 0.14, 1.0)

	for y in range(2, 34):
		for x in range(2, 34):
			var dx := float(x) - 17.5
			var dy := float(y) - 17.5
			var r := sqrt(dx * dx + dy * dy) / 15.0
			if r > 1.0:
				continue
			var ang := atan2(dy, dx)
			if ang < 0.0:
				ang += TAU
			var col := bone_mid
			if r > 0.74:
				var rib := fmod(ang, TAU / 12.0) < 0.12
				col = bone_dk if rib else (bone_hi if dy < 0.0 else bone_mid)
			elif r < 0.44:
				col = amb_hi if r < 0.24 else amb_mid
			else:
				var spiral := fmod(ang + r * 6.5, TAU)
				col = amb_hi if spiral < 1.8 else bone_dk
			img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.14, 0.11, 0.08, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_foraging_alcove_pad_tex(mode: String = "dry") -> ImageTexture:
	## Dedicated 48x48 pixel-art soft mossy clearing pad & textured volcanic loam foraging bed
	## (replaces untextured flat CylinderMesh soil discs beneath Berry Trees & Honey Trees!).
	var key := "foraging_alcove_pad_%s" % mode
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var is_honey := (mode == "honey_gold")
	var is_wet := (mode == "wet" or mode == "wet_mulched")
	var is_mulch := (mode == "mulched" or mode == "wet_mulched")

	var rim_moss_lt := Color(0.46, 0.56, 0.24, 1.0) if is_honey else Color(0.36, 0.52, 0.24, 1.0)
	var rim_moss_dk := Color(0.30, 0.38, 0.16, 1.0) if is_honey else Color(0.22, 0.36, 0.16, 1.0)
	var petal := Color(0.96, 0.76, 0.24, 1.0) if is_honey else Color(0.92, 0.88, 0.62, 1.0)
	var soil_a := Color(0.16, 0.10, 0.06, 1.0) if is_wet else (Color(0.30, 0.21, 0.12, 1.0) if is_mulch else Color(0.38, 0.27, 0.17, 1.0))
	var soil_b := Color(0.22, 0.14, 0.09, 1.0) if is_wet else (Color(0.24, 0.16, 0.09, 1.0) if is_mulch else Color(0.31, 0.21, 0.13, 1.0))
	var soil_rim := Color(0.11, 0.07, 0.04, 1.0) if is_wet else Color(0.22, 0.15, 0.09, 1.0)
	var mulch_fleck := Color(0.74, 0.48, 0.16, 1.0)
	var pebble := Color(0.56, 0.53, 0.46, 1.0)

	for y in range(48):
		for x in range(48):
			var dx := (float(x) - 23.5) / 21.5
			var dy := (float(y) - 23.5) / 21.5
			var ang := atan2(dy, dx)
			var wobble := 0.07 * sin(ang * 5.0 + 0.6) + 0.05 * cos(ang * 7.0)
			var r := sqrt(dx * dx + dy * dy) + wobble
			if r > 0.96:
				continue
			var h := absi((x * 374761393) ^ (y * 668265263)) % 23
			# Soft dithered edge blending foraging soil & moss pad organically into meadow grass (NO sharp brown oval!)
			if r > 0.72:
				var keep_p := (0.96 - r) / 0.24
				if (float(h) / 22.0) > keep_p:
					continue
			if r > 0.56:
				# Soft mossy & grass-dithered transition ring
				if r > 0.64 or (h % 2 == 0):
					var col := rim_moss_lt if (h % 3 != 0) else rim_moss_dk
					if h == 0 and r > 0.66 and r < 0.84:
						col = petal
					elif h == 1 and r > 0.62 and r < 0.76:
						col = pebble
					img.set_pixel(x, y, col)
				else:
					img.set_pixel(x, y, soil_a)
			else:
				# Rich pixel-tilled volcanic soil center (furrows + wet sheen or amber mulch nuggets!)
				var furrow := ((y % 4) == 0) and (not is_honey)
				var col := soil_b if (furrow or (h % 3 == 0)) else soil_a
				if is_honey and r < 0.46:
					col = rim_moss_dk if h < 11 else soil_a
				if is_mulch and (h == 2 or h == 9):
					col = mulch_fleck
				elif is_wet and h == 5:
					col = soil_a.lightened(0.14)
				img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func get_seam_grass_tuft_tex(variant: int = 0) -> ImageTexture:
	return _get_seam_grass_tuft_tex(variant)


static func _get_seam_grass_tuft_tex(variant: int = 0) -> ImageTexture:
	## Crisp 20x14 pixel-art base grass, clover & moss tuft to hide 3D building/fence/bench ground seams!
	var v := absi(variant) % 3
	var key := "prop_seam_grass_tuft_%d" % v
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(20, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var dk := Color(0.17, 0.34, 0.15, 1.0)
	var mid := Color(0.28, 0.48, 0.20, 1.0)
	var hi := Color(0.42, 0.64, 0.26, 1.0)
	var stone := Color(0.54, 0.50, 0.44, 1.0)
	var stone_dk := Color(0.36, 0.33, 0.30, 1.0)
	var blades: Array[Array] = [
		[4, 7], [7, 5], [10, 4], [13, 6], [16, 8],
	]
	for b in blades:
		var bx: int = int(b[0]) + (1 if v == 1 and int(b[0]) < 15 else 0)
		var top_y: int = int(b[1])
		for y in range(top_y, 13):
			var sway := -1 if (bx < 9 and y <= top_y + 2) else (1 if (bx > 11 and y <= top_y + 2) else 0)
			var px := clampi(bx + sway, 1, 18)
			img.set_pixel(px, y, hi if y <= top_y + 1 else (mid if y < 10 else dk))
			if y >= 9 and px + 1 < 19:
				img.set_pixel(px + 1, y, dk)
	if v == 2:
		# Tiny mossy foundation stone tucked into the tuft
		for y in range(9, 13):
			for x in range(11, 17):
				img.set_pixel(x, y, stone if y <= 10 else stone_dk)
	_apply_pixel_outline(img, Color(0.09, 0.16, 0.08, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func _get_corner_quoin_moss_tex() -> ImageTexture:
	## Crisp 14x24 pixel-art carved sandstone corner quoin & creeping moss vertical trim accent.
	var key := "prop_corner_quoin_moss_v1"
	if _tex_cache.has(key):
		return _tex_cache[key] as ImageTexture
	var img := Image.create(14, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var st_hi := Color(0.76, 0.70, 0.58, 1.0)
	var st_mid := Color(0.60, 0.55, 0.45, 1.0)
	var st_dk := Color(0.42, 0.38, 0.31, 1.0)
	var moss := Color(0.30, 0.48, 0.22, 1.0)
	for blk in range(4):
		var y0 := 2 + blk * 5
		var w_blk := 9 if (blk % 2 == 0) else 6
		for y in range(y0, mini(22, y0 + 4)):
			for x in range(2, 2 + w_blk):
				var col := st_hi if y == y0 else (st_dk if y == y0 + 3 else st_mid)
				if blk >= 2 and x <= 4 and y == y0:
					col = moss
				img.set_pixel(x, y, col)
	_apply_pixel_outline(img, Color(0.16, 0.14, 0.11, 1.0))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func add_architectural_seam_accents(
	parent: Node3D,
	footprint_w: float,
	footprint_d: float,
	eave_y: float = 2.35,
	with_vines: bool = true
) -> void:
	## Hides harsh 3D ground & wall seams on buildings with crisp Sprite3D vines, corner quoins & grass tufts!
	var hw := footprint_w * 0.5
	var hd := footprint_d * 0.5
	# Ground-level mossy grass/clover tufts hugging foundation corners & front flanks
	var tuft_positions: Array[Array] = [
		[Vector3(-hw + 0.10, 0.0, hd + 0.12), 0, 0.46, false],
		[Vector3(hw - 0.10, 0.0, hd + 0.12), 2, 0.48, true],
		[Vector3(-hw - 0.10, 0.0, hd * 0.45), 1, 0.44, false],
		[Vector3(hw + 0.10, 0.0, hd * 0.45), 1, 0.44, true],
		[Vector3(-hw * 0.65, 0.0, hd + 0.11), 2, 0.38, false],
		[Vector3(hw * 0.65, 0.0, hd + 0.11), 0, 0.38, true],
	]
	for t_i in range(tuft_positions.size()):
		var ts: Array = tuft_positions[t_i]
		var t_tex := _get_seam_grass_tuft_tex(int(ts[1]))
		var sp := make_cutout_sprite(t_tex, float(ts[2]), ts[0] as Vector3, bool(ts[3]), false, true, 0.42)
		sp.name = "SeamTuft_%d" % t_i
		parent.add_child(sp)

	# Carved stone corner quoins with moss accents framing the front-left & front-right foundation corners
	var q_tex := _get_corner_quoin_moss_tex()
	var q_i := 0
	for side_x: float in [-1.0, 1.0]:
		var qsp := make_cutout_sprite(q_tex, 1.02, Vector3(side_x * (hw - 0.06), 0.18, hd + 0.04), side_x > 0.0, false, false, 0.48)
		qsp.name = "CornerQuoinAccent_%d" % q_i
		q_i += 1
		parent.add_child(qsp)

	# Draped pixel-art trailing ivy vines softening upper eaves & cornice seams!
	if with_vines:
		var vine_a := load_pixel_tex(HD2D_FOLIAGE_DIR + "hanging_vines_a.png")
		var vine_b := load_pixel_tex(HD2D_FOLIAGE_DIR + "hanging_vines_b.png")
		if vine_a == null:
			vine_a = _make_hanging_vine_tex()
		if vine_b == null:
			vine_b = vine_a
		var v_i := 0
		for v_spec: Array in [
			[Vector3(-hw * 0.72, eave_y, hd + 0.06), vine_a, 0.92, false],
			[Vector3(hw * 0.72, eave_y, hd + 0.06), vine_b, 0.88, true],
		]:
			var vsp := make_cutout_sprite(v_spec[1] as Texture2D, float(v_spec[2]), v_spec[0] as Vector3, bool(v_spec[3]), false, false, -0.35)
			vsp.name = "EaveVineAccent_%d" % v_i
			v_i += 1
			parent.add_child(vsp)


static func build_pixel_rock_debris(
	world_pos: Vector3,
	seed_idx: int = 0,
	scale_mult: float = 1.0,
	rock_tint: Color = Color(0.46, 0.44, 0.42)
) -> Node3D:
	## Crisp layered pixel-art mossy basalt rock cluster Sprite3D cutouts (zero raw BoxMesh cubes!).
	var root := Node3D.new()
	root.name = "PixelRockCluster_%d" % seed_idx
	root.position = world_pos
	var v_front := absi(seed_idx) % 3
	var v_back := (v_front + 1) % 3
	var tint_mod := Color(
		clampf(0.84 + rock_tint.r * 0.34, 0.82, 1.08),
		clampf(0.84 + rock_tint.g * 0.34, 0.82, 1.08),
		clampf(0.84 + rock_tint.b * 0.34, 0.82, 1.08)
	)
	var sp_front := make_cutout_sprite(
		_get_mossy_rock_cluster_tex(v_front),
		0.56 * scale_mult,
		Vector3(0.0, 0.0, 0.04),
		(seed_idx % 2 == 1),
		true,
		true,
		0.40
	)
	sp_front.modulate = tint_mod
	root.add_child(sp_front)

	var sp_back := make_cutout_sprite(
		_get_mossy_rock_cluster_tex(v_back),
		0.44 * scale_mult,
		Vector3(0.24 * scale_mult if seed_idx % 2 == 0 else -0.24 * scale_mult, 0.0, -0.14 * scale_mult),
		(seed_idx % 2 == 0),
		true,
		true,
		0.40
	)
	sp_back.modulate = tint_mod.darkened(0.08)
	root.add_child(sp_back)
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(0.95 * scale_mult, 0.62 * scale_mult), 0.54)
	return root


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
		sm.set_shader_parameter("deep_color", Color(0.05, 0.25, 0.39))
		sm.set_shader_parameter("shallow_color", Color(0.14, 0.50, 0.60))
		sm.set_shader_parameter("sky_reflect_color", Color(0.68, 0.86, 0.94))
		sm.set_shader_parameter("sparkle_strength", 0.68)
		mi.material_override = sm
	else:
		mi.material_override = make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", Color(0.22, 0.78, 0.94), Vector3(uv_scale.x, uv_scale.y, 1.0), 0.14)
	parent.add_child(mi)
	return mi


# ==============================================================================
# Iconic Mesozoic Paleo-Tech Setpieces (Amber Epoch Identity)
# ==============================================================================

static func build_3d_stone_brazier(world_pos: Vector3, scale_mult: float = 1.0, add_light: bool = true) -> Node3D:
	## Handcrafted grounded Carved Basalt Stone Brazier / Fire-Bowl (Sprite3D + Dusk-aware warm OmniLight3D).
	## Replaces bare floating ground flames in town hubs with authentic carved basalt stonework!
	var root := Node3D.new()
	root.name = "HD2DStoneBrazier"
	root.position = world_pos
	var brazier_tex := load_pixel_tex("res://assets/props/carved_basalt_brazier.png")
	if brazier_tex != null:
		var sp := make_cutout_sprite(brazier_tex, 1.24 * scale_mult, Vector3.ZERO, false, true, true, 0.47)
		sp.name = "StoneBrazierSprite"
		root.add_child(sp)
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(1.02 * scale_mult, 0.72 * scale_mult), 0.56)
	if add_light:
		var glow := add_omni_glow(root, Vector3(0.0, 0.96 * scale_mult, 0.14), Color("#FFB04A"), 0.48, 4.6 * scale_mult)
		var dc := DuskLightController.new()
		dc.name = "DuskLightController"
		root.add_child(dc)
		dc.register_light(glow, 1.45, 0.42, 0.08)
	return root


static func build_amber_crystal_cluster(world_pos: Vector3, scale_mult: float = 1.0, add_light: bool = true) -> Node3D:
	## Crisp layered pixel-art Amber Crystal Cluster Sprite3D cutouts (zero raw CylinderMesh prisms!).
	var root := Node3D.new()
	root.name = "HD2DAmberCrystalCluster"
	root.position = world_pos
	var body_tex := _get_amber_crystal_cutout_tex(false)
	var glint_tex := _get_amber_crystal_cutout_tex(true)
	var flip_v := (int(round(world_pos.x * 3.0 + world_pos.z * 5.0)) % 2 == 1)

	# Back depth-staggered crystal shard silhouette + main front crystal cluster
	var sp_back := make_cutout_sprite(body_tex, 0.92 * scale_mult, Vector3(-0.18 * scale_mult, 0.0, -0.14 * scale_mult), not flip_v, true, true, 0.46)
	sp_back.modulate = Color(0.92, 0.84, 0.78)
	root.add_child(sp_back)

	var sp_main := make_cutout_sprite(body_tex, 1.24 * scale_mult, Vector3(0.0, 0.0, 0.02), flip_v, true, true, 0.46)
	root.add_child(sp_main)

	# Subtle selective-emissive crystal heart glint (tuned cleanly for ACES glow_hdr_threshold = 1.25!)
	var sp_glint := Sprite3D.new()
	sp_glint.texture = glint_tex
	sp_glint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp_glint.shaded = false
	sp_glint.double_sided = true
	sp_glint.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sp_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp_glint.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp_glint.flip_h = flip_v
	sp_glint.pixel_size = (1.24 * scale_mult) / float(glint_tex.get_height())
	sp_glint.offset = Vector2(0.0, float(glint_tex.get_height()) * 0.46)
	sp_glint.position = Vector3(0.0, 0.0, 0.05)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_texture = glint_tex
	gmat.albedo_color = Color(1.0, 0.64, 0.14)
	gmat.emission_enabled = true
	gmat.emission_texture = glint_tex
	gmat.emission = Color(1.0, 0.54, 0.08)
	gmat.emission_energy_multiplier = 0.86
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	gmat.alpha_scissor_threshold = 0.35
	gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	gmat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	gmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sp_glint.material_override = gmat
	root.add_child(sp_glint)

	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(1.18 * scale_mult, 0.82 * scale_mult), 0.56)
	if add_light:
		add_omni_glow(root, Vector3(0.0, 0.68 * scale_mult, 0.16), Color(1.0, 0.72, 0.18), 1.45, 4.0 * scale_mult)
	return root


static func build_hex_basalt_cluster(world_pos: Vector3, scale_mult: float = 1.0, with_amber: bool = true) -> Node3D:
	## Crisp layered pixel-art Stepped Hexagonal Basalt Outcrop Sprite3D cutouts (zero raw CylinderMesh columns!).
	var root := Node3D.new()
	root.name = "HD2DHexBasaltOutcrop"
	root.position = world_pos
	var seed_v := absi(int(round(world_pos.x * 7.0 + world_pos.z * 11.0)))
	var back_tex := _get_hex_basalt_outcrop_tex((seed_v + 1) % 2)
	var front_tex := _get_hex_basalt_outcrop_tex(seed_v % 2)

	var sp_back := make_cutout_sprite(back_tex, 2.08 * scale_mult, Vector3(0.16 * scale_mult, 0.0, -0.24 * scale_mult), (seed_v % 2 == 1), true, true, 0.46)
	sp_back.modulate = Color(0.88, 0.90, 0.94)
	root.add_child(sp_back)

	var sp_front := make_cutout_sprite(front_tex, 1.88 * scale_mult, Vector3(-0.08 * scale_mult, 0.0, 0.10 * scale_mult), (seed_v % 2 == 0), true, true, 0.46)
	root.add_child(sp_front)

	# Grounded mossy grass seam tufts around the outcrop base
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(seed_v % 3), 0.46 * scale_mult, Vector3(-0.56 * scale_mult, 0.0, 0.34 * scale_mult), false, true, true, 0.42))
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex((seed_v + 1) % 3), 0.42 * scale_mult, Vector3(0.58 * scale_mult, 0.0, 0.28 * scale_mult), true, true, true, 0.42))
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(2.05 * scale_mult, 1.42 * scale_mult), 0.62)

	if with_amber:
		root.add_child(build_amber_crystal_cluster(Vector3(-0.24, 0.18, 0.36) * scale_mult, 0.72 * scale_mult, true))
	return root


static func build_cycad_palm(world_pos: Vector3, scale_mult: float = 1.0, seed_idx: int = 0) -> Node3D:
	## Handcrafted layered HD-2D Pixel-Art Prehistoric Cycad Palm (zero primitive cylinder/box meshes!).
	return HD2DTree.spawn_tree("cycad_palm", world_pos, scale_mult, seed_idx)


static func build_hd2d_tree(style: String, world_pos: Vector3, scale_mult: float = 1.0, seed_idx: int = 0, custom_tint: Color = Color.WHITE, with_shadows: bool = true) -> HD2DTree:
	return HD2DTree.spawn_tree(style, world_pos, scale_mult, seed_idx, custom_tint, with_shadows)


static func _get_shore_foam_shader() -> Shader:
	if _shore_foam_shader == null and ResourceLoader.exists(SHORE_FOAM_SHADER_PATH):
		_shore_foam_shader = ResourceLoader.load(SHORE_FOAM_SHADER_PATH) as Shader
	return _shore_foam_shader


static func _get_foliage_sway_shader() -> Shader:
	if _foliage_sway_shader == null and ResourceLoader.exists(FOLIAGE_SWAY_SHADER_PATH):
		_foliage_sway_shader = ResourceLoader.load(FOLIAGE_SWAY_SHADER_PATH) as Shader
	return _foliage_sway_shader


static func build_shore_foam_strip(world_pos: Vector3, length_m: float, width_m: float = 0.62, yaw_deg: float = 0.0, phase: float = 0.0) -> MeshInstance3D:
	## Animated pixel-art shoreline foam strip lapping gently against banks & cliffs.
	var mi := MeshInstance3D.new()
	mi.name = "ShoreFoamStrip"
	mi.add_to_group("hd2d_shore_foam")
	var pm := PlaneMesh.new()
	pm.size = Vector2(length_m, width_m)
	mi.mesh = pm
	mi.position = world_pos
	mi.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := _get_shore_foam_shader()
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("mode_ring", 0.0)
		sm.set_shader_parameter("phase_offset", phase)
		sm.set_shader_parameter("foam_color", Color(0.84, 0.95, 1.0, 0.72))
		mi.material_override = sm
	return mi


static func build_piling_ripple_ring(world_pos: Vector3, radius_m: float = 0.78, phase: float = 0.0) -> MeshInstance3D:
	## Animated pixel-stepped water ripple ring circling a pier piling or stepping stone!
	var mi := MeshInstance3D.new()
	mi.name = "PilingRippleRing"
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius_m * 2.0, radius_m * 2.0)
	mi.mesh = pm
	mi.position = world_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh := _get_shore_foam_shader()
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("mode_ring", 1.0)
		sm.set_shader_parameter("phase_offset", phase)
		sm.set_shader_parameter("foam_color", Color(0.86, 0.96, 1.0, 0.76))
		mi.material_override = sm
	return mi


static func build_sloped_pebble_bank(world_pos: Vector3, length_m: float, yaw_deg: float = 0.0, seed_idx: int = 0) -> Node3D:
	## Naturalized sloped sandstone/pebble shoreline terrace breaking up straight water-to-grass cuts.
	var root := Node3D.new()
	root.name = "SlopedPebbleBank_%d" % seed_idx
	root.position = world_pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)

	var sand_mat := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.76, 0.69, 0.56), Vector3(0.55, 0.55, 0.55), 0.94, true)
	sand_mat.uv1_world_triplanar = true
	var stone_mat := make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.44, 0.42, 0.40), Vector3(0.50, 0.50, 0.50), 0.94, true)
	stone_mat.uv1_world_triplanar = true
	var moss_mat := make_pixel_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color(0.42, 0.52, 0.34), Vector3(0.48, 0.48, 0.48), 0.94, true)
	moss_mat.uv1_world_triplanar = true

	# Gently tilted sandstone pebble apron sloping down into the water (+local Z is land, -local Z is water)
	add_box(root, Vector3(length_m, 0.14, 0.92), Vector3(0.0, 0.02, -0.22), sand_mat, true, Vector3(-14.0, 0.0, 0.0))
	add_box(root, Vector3(length_m, 0.16, 0.48), Vector3(0.0, 0.09, 0.16), moss_mat, true, Vector3(-8.0, 0.0, 0.0))

	# Staggered weathered shoreline mossy boulder & pebble Sprite3D cutouts (zero CylinderMesh stones!)
	var stone_sprite_tex := load_pixel_tex(HD2D_FOLIAGE_DIR + "mossy_stone_sprite.png")
	var b_cnt := maxi(3, int(round(length_m / 1.15)))
	for bi in range(b_cnt):
		var bh := absi(seed_idx * 41 + bi * 29)
		var lx := lerpf(-length_m * 0.45, length_m * 0.45, (float(bi) + 0.5) / float(b_cnt))
		var lz := lerpf(-0.36, 0.14, float(bh % 9) / 8.0)
		var sc_b := lerpf(0.38, 0.62, float((bh / 3) % 11) / 10.0)
		var b_tex: Texture2D = stone_sprite_tex if (stone_sprite_tex != null and bi % 2 == 0) else _get_mossy_rock_cluster_tex(bh)
		var bsp := make_cutout_sprite(b_tex, sc_b, Vector3(lx, 0.04, lz), (bh % 2 == 1), true, true, 0.36)
		bsp.name = "ShoreBoulderCutout_%d" % bi
		root.add_child(bsp)
	return root


static func build_shore_reeds(world_pos: Vector3, scale_mult: float = 1.0, variant: int = 0, phase: float = 0.0) -> Sprite3D:
	## Swaying pixel-art shoreline reeds & cattails (shaded Sprite3D + vertex sway).
	var tex := load_pixel_tex(HD2D_FOLIAGE_DIR + ("reeds_cattails_a.png" if variant % 2 == 0 else "reeds_cattails_b.png"))
	var sp := Sprite3D.new()
	sp.name = "ShoreReeds"
	sp.add_to_group("hd2d_shore_reeds")
	if tex != null:
		sp.texture = tex
		var th := maxf(1.0, float(tex.get_height()))
		sp.pixel_size = (1.18 * scale_mult) / th
		sp.offset = Vector2(0.0, th * 0.46)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = true
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.position = world_pos
	sp.rotation_degrees = Vector3(0.0, lerpf(-16.0, 16.0, fmod(absf(phase * 1.3), 1.0)), 0.0)
	sp.flip_h = (variant % 3 == 1)
	var sh := _get_foliage_sway_shader()
	if sh != null and tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("tint_color", Color.WHITE)
		sm.set_shader_parameter("sway_speed", 2.0)
		sm.set_shader_parameter("sway_strength", 0.095)
		sm.set_shader_parameter("phase_offset", phase)
		sm.set_shader_parameter("anchor_bottom", 1.0)
		sp.material_override = sm
	return sp


static func build_lily_pad_sprite(world_pos: Vector3, with_blossom: bool = false, scale_mult: float = 1.0, yaw_deg: float = 0.0) -> Sprite3D:
	## Crisp pixel-art water lily pad (plain or lotus-blossom) floating flat on water.
	var tex := load_pixel_tex(HD2D_FOLIAGE_DIR + ("lily_pad_blossom.png" if with_blossom else "lily_pad_plain.png"))
	var sp := Sprite3D.new()
	sp.name = "WaterLilyPad"
	sp.add_to_group("hd2d_water_lilies")
	if tex != null:
		sp.texture = tex
		sp.pixel_size = (0.76 * scale_mult) / maxf(1.0, float(tex.get_width()))
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = true
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.position = world_pos
	sp.rotation_degrees = Vector3(-90.0, yaw_deg, 0.0)
	return sp


static func build_mossy_stepping_stone(world_pos: Vector3, scale_mult: float = 1.0, flip_h: bool = false, with_ripple: bool = true) -> Node3D:
	## Weathered mossy shoreline stepping stone + optional subtle water ripple ring.
	var root := Node3D.new()
	root.name = "MossySteppingStone"
	root.add_to_group("hd2d_mossy_stones")
	root.position = world_pos
	var tex := load_pixel_tex(HD2D_FOLIAGE_DIR + "mossy_stone_sprite.png")
	if tex != null:
		var sp := Sprite3D.new()
		sp.texture = tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.shaded = true
		sp.double_sided = true
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var th := maxf(1.0, float(tex.get_height()))
		sp.pixel_size = (0.56 * scale_mult) / th
		sp.offset = Vector2(0.0, th * 0.36)
		sp.flip_h = flip_h
		root.add_child(sp)
	if with_ripple:
		root.add_child(build_piling_ripple_ring(Vector3(0.0, 0.03, 0.0), 0.62 * scale_mult, world_pos.x * 0.7 + world_pos.z * 0.5))
	return root


static func build_mossy_basalt_boulder(world_pos: Vector3, scale_mult: float = 1.0, variant: int = 0) -> Node3D:
	## Handcrafted pixel-art Mossy Basalt Boulder Sprite3D (zero CylinderMesh / stray yellow crystal artifacts!).
	var root := Node3D.new()
	root.name = "MossyBasaltBoulder_%d" % absi(variant)
	root.position = world_pos
	var fname := "mossy_basalt_boulder_a.png" if (absi(variant) % 2 == 0) else "mossy_basalt_boulder_b.png"
	var tex := load_pixel_tex(HD2D_ARCH_DIR + fname)
	if tex == null:
		tex = _get_mossy_rock_cluster_tex(variant)
	var flip_x := (absi(variant) % 4) >= 2
	var sp := make_cutout_sprite(tex, 1.48 * scale_mult, Vector3.ZERO, flip_x, true, true, 0.44)
	sp.name = "BoulderSprite"
	root.add_child(sp)
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(absi(variant) % 3), 0.40 * scale_mult, Vector3(-0.52 * scale_mult, 0.0, 0.28 * scale_mult), false, true, true, 0.40))
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex((absi(variant) + 1) % 3), 0.36 * scale_mult, Vector3(0.56 * scale_mult, 0.0, 0.24 * scale_mult), true, true, true, 0.40))
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(1.95 * scale_mult, 1.32 * scale_mult), 0.62)
	return root


static func build_carved_stone_lantern(world_pos: Vector3, scale_mult: float = 1.0, enable_shadow: bool = true) -> Node3D:
	## Handcrafted pixel-art Carved Basalt & Warm Amber Stone Lantern Tower
	## (Sprite3D + warm #FFE082 OmniLight3D w/ shadow + rising amber ember/firefly GPUParticles3D!).
	var root := Node3D.new()
	root.name = "CarvedStoneLantern"
	root.position = world_pos
	var body_tex := load_pixel_tex(HD2D_ARCH_DIR + "carved_stone_lantern_body.png")
	var glow_tex := load_pixel_tex(HD2D_ARCH_DIR + "carved_stone_lantern_glow.png")
	if body_tex != null:
		var sp := make_cutout_sprite(body_tex, 2.02 * scale_mult, Vector3.ZERO, false, true, true, 0.48)
		sp.name = "StoneLanternBody"
		root.add_child(sp)
	if glow_tex != null:
		var gsp := make_cutout_sprite(glow_tex, 2.02 * scale_mult, Vector3(0.0, 0.0, 0.028), false, true, false, 0.48)
		gsp.name = "StoneLanternGlow"
		gsp.shaded = false
		gsp.add_to_group("hd2d_dusk_emissive")
		root.add_child(gsp)
	var ol := add_omni_glow(root, Vector3(0.0, 1.24 * scale_mult, 0.24), Color(1.0, 0.878, 0.510), 1.38, 3.6 * scale_mult)
	ol.name = "StoneLanternLight"
	ol.shadow_enabled = enable_shadow
	ol.omni_attenuation = 1.55
	ol.add_to_group("hd2d_dusk_light")

	# Rising tiny warm golden ember / firefly motes drifting gently above the lantern cap
	var embers := GPUParticles3D.new()
	embers.name = "LanternEmberParticles"
	embers.amount = 8
	embers.lifetime = 2.4
	embers.preprocess = 1.2
	embers.position = Vector3(0.0, 1.35 * scale_mult, 0.14)
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(0.32 * scale_mult, 0.24 * scale_mult, 0.22 * scale_mult)
	pmat.direction = Vector3(0.10, 1.0, 0.0)
	pmat.spread = 28.0
	pmat.initial_velocity_min = 0.22
	pmat.initial_velocity_max = 0.48
	pmat.gravity = Vector3(0.04, 0.06, 0.0)
	pmat.scale_min = 0.55
	pmat.scale_max = 1.05
	var cgrad := Gradient.new()
	cgrad.offsets = PackedFloat32Array([0.0, 0.28, 0.78, 1.0])
	cgrad.colors = PackedColorArray([
		Color(1.0, 0.90, 0.54, 0.0),
		Color(1.0, 0.88, 0.48, 0.90),
		Color(1.0, 0.72, 0.28, 0.65),
		Color(0.95, 0.55, 0.15, 0.0),
	])
	var ctex := GradientTexture1D.new()
	ctex.gradient = cgrad
	pmat.color_ramp = ctex
	embers.process_material = pmat
	var qm := QuadMesh.new()
	qm.size = Vector2(0.06, 0.06)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.vertex_color_use_as_albedo = true
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.emission_enabled = true
	qmat.emission = Color(1.0, 0.88, 0.50)
	qmat.emission_energy_multiplier = 1.30
	qm.material = qmat
	embers.draw_pass_1 = qm
	root.add_child(embers)

	var fern_tex := load_pixel_tex(HD2D_ARCH_DIR + "gate_triassic_fern.png")
	root.add_child(make_cutout_sprite(
		fern_tex if fern_tex != null else _get_seam_grass_tuft_tex(1),
		0.48 * scale_mult,
		Vector3(0.36 * scale_mult, 0.0, 0.22 * scale_mult),
		false,
		true,
		true,
		0.44
	))
	var sh_decal := add_ground_shadow_decal(root, Vector3.ZERO, Vector2(1.24 * scale_mult, 0.84 * scale_mult), 0.72)
	var deep_sh := load_pixel_tex("res://assets/props/starter_contact_shadow.png")
	if deep_sh != null and sh_decal.material_override is StandardMaterial3D:
		(sh_decal.material_override as StandardMaterial3D).albedo_texture = deep_sh
		(sh_decal.material_override as StandardMaterial3D).render_priority = 2
	return root


static func build_fossil_ribcage_arch(world_pos: Vector3, _span_w: float = 5.4, arch_h: float = 4.75) -> Node3D:
	## Upgraded to handcrafted HD-2D Fossil-Stone & Amber Gatehouse Arch (NorthGateArch.tscn — zero BoxMesh/TorusMesh/CylinderMesh!).
	var gate_ps: PackedScene = ResourceLoader.load("res://scenes/props/NorthGateArch.tscn") as PackedScene if ResourceLoader.exists("res://scenes/props/NorthGateArch.tscn") else null
	var arch: NorthGateArch = gate_ps.instantiate() as NorthGateArch if gate_ps != null else NorthGateArch.new()
	arch.name = "NorthGateArch"
	arch.position = world_pos
	arch.arch_height_m = clampf(maxf(arch_h, 4.65), 3.6, 6.0)
	return arch


static func _make_flower_sprig_tex(petal_col: Color, petal_hi: Color) -> ImageTexture:
	## Crisp 16x16 pixel-art wildflower & clover sprig for lush low timber flower planters.
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.10, 0.14, 0.08, 1.0)
	var leaf_dk := Color(0.18, 0.36, 0.16, 1.0)
	var leaf_lt := Color(0.32, 0.54, 0.24, 1.0)
	var center := Color(0.96, 0.82, 0.28, 1.0)
	# Lush leafy base tuft
	for x in range(2, 14):
		for y in range(11, 15):
			if ((x + y) % 3 != 0) or y >= 13:
				img.set_pixel(x, y, leaf_dk if y >= 13 else leaf_lt)
	# Three upright stems + soft pixel blossoms
	for stem in [[4, 7], [8, 5], [12, 8]]:
		var sx: int = int(stem[0])
		var sy: int = int(stem[1])
		for yy in range(sy + 1, 13):
			img.set_pixel(sx, yy, leaf_dk)
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if abs(dx) + abs(dy) <= 1:
					img.set_pixel(clampi(sx + dx, 0, 15), clampi(sy + dy, 0, 15), petal_hi if dy < 0 else petal_col)
		img.set_pixel(sx, sy, center)
		if sy + 2 < 16:
			img.set_pixel(clampi(sx - 1, 0, 15), sy + 2, ink)
	return ImageTexture.create_from_image(img)


static func _make_hanging_vine_tex() -> ImageTexture:
	## Crisp 32x24 pixel-art trailing ivy & mossy fern vines draping over warm sandstone eaves.
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color(0.08, 0.16, 0.08, 1.0)
	var dk := Color(0.18, 0.38, 0.18, 1.0)
	var mid := Color(0.28, 0.52, 0.24, 1.0)
	var hi := Color(0.44, 0.66, 0.30, 1.0)
	var tendrils := [
		[3, 18], [7, 13], [11, 21], [16, 15], [21, 22], [25, 14], [29, 19],
	]
	# Top leafy garland along cornice
	for x in range(1, 31):
		for y in range(0, 5):
			if ((x * 5 + y * 3) % 4) != 0 or y <= 2:
				img.set_pixel(x, y, hi if y <= 1 else (mid if y <= 3 else dk))
	# Trailing vertical vine strands with alternating pixel leaves
	for t in tendrils:
		var tx: int = int(t[0])
		var tlen: int = int(t[1])
		for y in range(3, mini(23, tlen)):
			var sway: int = int(round(sin(float(y) * 0.55 + float(tx)) * 1.0))
			var px := clampi(tx + sway, 1, 30)
			img.set_pixel(px, y, dk if y % 2 == 0 else mid)
			if y % 3 == 0:
				var side := 1 if (y % 6 == 0) else -1
				img.set_pixel(clampi(px + side, 0, 31), y, hi)
				if y + 1 < 24:
					img.set_pixel(clampi(px + side, 0, 31), y + 1, ink)
	return ImageTexture.create_from_image(img)


static func make_ammonite_plaza_mosaic_mat() -> StandardMaterial3D:
	## Crisp 160x160 TEXTURE_FILTER_NEAREST carved sandstone & golden-amber Ammonite Spiral Mosaic
	## inlaid symmetrically inside a circular 24-keystone cobblestone plaza ring in Basalt Haven.
	## Uses an optically centered Archimedean-logarithmic spiral with perpendicular-corrected wall
	## width, sculpted aperture cap, evenly spaced curved chamber septa, and 3D stone bevel shading.
	var sz := 160
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := float(sz) * 0.5
	var inv_rad := 1.0 / (half - 2.0)

	# Cohesive Warm Sandstone, Basalt Mortar & Hammered-Amber Palette
	var c_ink := Color(0.18, 0.14, 0.11, 1.0)
	var c_mortar := Color(0.27, 0.22, 0.18, 1.0)
	var c_curb_hi := Color(0.80, 0.74, 0.63, 1.0)
	var c_curb_lt := Color(0.72, 0.66, 0.55, 1.0)
	var c_curb_dk := Color(0.57, 0.51, 0.42, 1.0)
	var c_curb_sh := Color(0.45, 0.40, 0.33, 1.0)
	var c_bronze_hi := Color(0.76, 0.57, 0.32, 1.0)
	var c_bronze_dk := Color(0.48, 0.33, 0.18, 1.0)
	var c_stone_a := Color(0.67, 0.61, 0.51, 1.0)
	var c_stone_b := Color(0.61, 0.56, 0.47, 1.0)
	var c_stone_seam := Color(0.42, 0.37, 0.30, 1.0)
	var c_moss := Color(0.36, 0.48, 0.28, 1.0)
	var c_amber_spec := Color(0.95, 0.74, 0.28, 1.0)
	var c_amber_hi := Color(0.86, 0.58, 0.17, 1.0)
	var c_amber_mid := Color(0.71, 0.43, 0.12, 1.0)
	var c_amber_sh := Color(0.50, 0.28, 0.08, 1.0)
	var c_amber_septa := Color(0.30, 0.17, 0.06, 1.0)
	var c_amber_groove := Color(0.18, 0.12, 0.08, 1.0)

	# Spiral geometry parameters (2.85 full whorls, mouth oriented gracefully SE at +40 deg)
	var t_max := 2.85
	var theta_max := t_max * TAU
	var rot_offset := 1.642 # Places outer aperture cleanly at SE (+40 deg) for iconic tilted-camera framing
	var spiral_origin := Vector2(-0.070, -0.004) # Optical centering offset so all 4 quadrants sit balanced in the disc
	var end_r := 0.031 + 0.148 * t_max + 0.018 * t_max * t_max
	var end_w := 0.031 + 0.038 * t_max
	var end_world_ang := theta_max + rot_offset
	var end_pt := spiral_origin + Vector2(cos(end_world_ang), sin(end_world_ang)) * end_r
	var end_tan := Vector2(-sin(end_world_ang), cos(end_world_ang)).normalized()

	# Top-left directional sunlight vector for carved stone & amber bevel highlights
	var light_dir := Vector2(-0.72, -0.69).normalized()

	for y in range(sz):
		for x in range(sz):
			var nx := (float(x) - half + 0.5) * inv_rad
			var ny := (float(y) - half + 0.5) * inv_rad
			var r := sqrt(nx * nx + ny * ny)
			if r > 1.0:
				continue
			var ang := atan2(ny, nx)
			if ang < 0.0:
				ang += TAU
			var dir_vec := Vector2(nx, ny) / maxf(0.0001, r)
			var lit := dir_vec.dot(light_dir) # +1 at top-left, -1 at bottom-right
			var h := absi((x * 374761393) ^ (y * 668265263)) % 23
			var col := c_stone_a

			# 1. Symmetrical Circular Cobblestone Perimeter Ring (24 radial keystones + bronze inner bezel)
			if r > 0.962:
				col = c_ink
			elif r > 0.822:
				var seg_step := TAU / 24.0
				var seg := int(floor(ang / seg_step))
				var local_a := fmod(ang, seg_step)
				var arc_dist := minf(local_a, seg_step - local_a) * r
				if arc_dist < 0.014:
					col = c_mortar
				else:
					var base_stone := c_curb_lt if (seg % 2 == 0) else c_curb_dk
					# Subtle top-left bevel highlight & bottom-right shadow on each curb stone
					if r > 0.935:
						col = c_curb_hi if lit > -0.15 else c_curb_sh
					elif r < 0.844:
						col = c_curb_sh if lit > -0.15 else c_curb_hi
					else:
						col = base_stone.lightened(0.07) if lit > 0.35 else (base_stone.darkened(0.08) if lit < -0.35 else base_stone)
						if h == 0:
							col = col.darkened(0.07)
						elif h == 1:
							col = col.lightened(0.05)
			elif r > 0.808:
				col = c_ink
			elif r > 0.780:
				# Thin carved aged-bronze bezel ring framing the sandstone medallion
				col = c_bronze_hi if lit > -0.10 else c_bronze_dk
			elif r > 0.764:
				col = c_ink
			else:
				# 2. Inner Carved Sandstone Medallion Field (concentric radial flagstones)
				var wedge := int(floor(ang / (TAU / 12.0)))
				var wedge_rem := fmod(ang, TAU / 12.0)
				var wedge_arc := minf(wedge_rem, (TAU / 12.0) - wedge_rem) * r
				var ring_idx := 0 if r < 0.42 else 1
				col = c_stone_a if ((wedge + ring_idx) % 2 == 0) else c_stone_b
				if absf(r - 0.42) < 0.011 or (r > 0.22 and wedge_arc < 0.010):
					col = c_stone_seam
				elif h == 0 and r > 0.64:
					col = c_moss
				elif h == 1:
					col = col.lightened(0.04)
				elif h == 2:
					col = col.darkened(0.04)

				# 3. Optically Centered, Mathematically Smooth Ammonite Spiral Shell
				var sp_vec := Vector2(nx, ny) - spiral_origin
				var sp_r := sp_vec.length()
				var sp_ang := atan2(sp_vec.y, sp_vec.x) - rot_offset
				sp_ang = fposmod(sp_ang, TAU)

				var best_norm := 99.0
				var best_signed := 0.0
				var best_theta := 0.0
				var best_w := 0.05
				var best_nrm_vec := Vector2.ZERO
				var is_mouth_cap := false

				for turn in range(4):
					var theta := sp_ang + float(turn) * TAU
					if theta > theta_max:
						continue
					var t := theta / TAU
					var spiral_r := 0.031 + 0.148 * t + 0.018 * t * t
					var dr_dtheta := (0.148 + 0.036 * t) / TAU
					var cos_psi := spiral_r / maxf(0.0001, sqrt(spiral_r * spiral_r + dr_dtheta * dr_dtheta))
					var tube_w := 0.031 + 0.038 * t
					var signed_perp := (sp_r - spiral_r) * cos_psi
					var norm_d := absf(signed_perp) / tube_w
					if norm_d < best_norm:
						best_norm = norm_d
						best_signed = signed_perp / tube_w
						best_theta = theta
						best_w = tube_w
						var rad_dir := sp_vec / maxf(0.0001, sp_r)
						best_nrm_vec = rad_dir * signf(signed_perp)

				# Sculpted C1-smooth rounded outer shell aperture cap at theta = theta_max
				var cap_vec := Vector2(nx, ny) - end_pt
				if cap_vec.dot(end_tan) >= 0.0:
					var cap_norm := cap_vec.length() / (end_w * 1.03)
					if cap_norm < best_norm:
						best_norm = cap_norm
						best_signed = cap_norm
						best_theta = theta_max
						best_w = end_w * 1.03
						best_nrm_vec = cap_vec.normalized() if cap_vec.length_squared() > 0.00001 else end_tan
						is_mouth_cap = true

				# Center umbilicus pearl smoothly capping theta = 0
				if sp_r < 0.062 and best_norm > 0.72:
					var u_norm := sp_r / 0.062
					if u_norm < best_norm:
						best_norm = u_norm
						best_signed = 0.0
						best_theta = 0.0
						best_w = 0.062
						best_nrm_vec = sp_vec.normalized() if sp_r > 0.0001 else light_dir

				if best_norm <= 1.08:
					# Carved stone recess shadow directly hugging the outer wall of the amber shell
					if best_norm > 0.97:
						col = c_amber_groove if (best_nrm_vec.dot(light_dir) < 0.25) else c_stone_seam
					elif best_norm > 0.82:
						# Crisp uniform-thickness dark carved border around every whorl
						col = c_amber_groove
					else:
						# Evenly proportioned curved radial chamber septa lines along the spiral
						var t_hit := best_theta / TAU
						var septum_hit := false
						var septum_bevel_hi := false
						if not is_mouth_cap and best_theta > 0.40 * TAU:
							# Evenly spaced curved radial chamber septa (~34 bold carved ribs across the shell)
							var s_coord := 5.2 * t_hit + 2.4 * t_hit * t_hit
							# Graceful forward suture arch across the whorl width
							var curved_s := s_coord - 0.16 * (1.0 - best_signed * best_signed)
							var frac := fposmod(curved_s, 1.0)
							# Guaranteed crisp ~1.6-2.0px solid carved septum rib at 160x160 resolution
							var line_w := clampf(0.19 / (0.62 + 0.38 * t_hit), 0.135, 0.21)
							if frac < line_w:
								septum_hit = true
							elif frac < line_w + 0.11:
								septum_bevel_hi = true

						# Sculpted 3D dome + directional sunlight bevel shading across each amber chamber
						var dome := sqrt(maxf(0.0, 1.0 - (best_norm / 0.84) * (best_norm / 0.84)))
						var bevel_l := best_nrm_vec.dot(light_dir) * best_norm
						var shade := dome * 0.64 + bevel_l * 0.40
						if septum_hit:
							col = c_amber_septa
						elif is_mouth_cap and best_norm > 0.60:
							# Flared carved amber lip along the shell opening
							col = c_amber_spec if bevel_l > -0.1 else c_amber_sh
						elif septum_bevel_hi and shade > 0.24:
							col = c_amber_spec
						elif shade > 0.66:
							col = c_amber_spec
						elif shade > 0.38:
							col = c_amber_hi
						elif shade > 0.14:
							col = c_amber_mid
						else:
							col = c_amber_sh

			img.set_pixel(x, y, col)

	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	var ntex := get_pixel_normal_map(tex, "ammonite_mosaic_v3", 2.6)
	if ntex != null:
		mat.normal_enabled = true
		mat.normal_texture = ntex
		mat.normal_scale = 0.72
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness = 0.88
	mat.metallic = 0.06
	return mat


static func make_grass_edge_decal_mat(variant: int = 0, biome_mode: String = "meadow") -> StandardMaterial3D:
	## Soft pixel-art edge blending decal laid along stone curbs:
	##   - "meadow": grass tufts, wild clover & warm dirt
	##   - "ochre":  feathered sandstone-to-ochre gravel & canyon pebbles
	##   - "basalt": cracked dark basalt chips, volcanic ash & cliff scree
	var key := "grass_edge_decal_%s_%d" % [biome_mode, variant]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_dirt := Color(0.46, 0.40, 0.30, 1.0)
	var c_moss_dk := Color(0.24, 0.36, 0.18, 1.0)
	var c_moss_lt := Color(0.36, 0.50, 0.24, 1.0)
	var c_clover := Color(0.46, 0.62, 0.28, 1.0)
	var c_blossom := Color(0.92, 0.84, 0.44, 1.0) if (variant % 2 == 0) else Color(0.92, 0.90, 0.82, 1.0)

	if biome_mode == "ochre":
		c_dirt = Color(0.64, 0.44, 0.26, 1.0)
		c_moss_dk = Color(0.52, 0.34, 0.20, 1.0)
		c_moss_lt = Color(0.76, 0.56, 0.34, 1.0)
		c_clover = Color(0.88, 0.72, 0.46, 1.0)
		c_blossom = Color(0.96, 0.86, 0.62, 1.0)
	elif biome_mode == "basalt":
		c_dirt = Color(0.16, 0.18, 0.24, 1.0)
		c_moss_dk = Color(0.12, 0.14, 0.20, 1.0)
		c_moss_lt = Color(0.26, 0.29, 0.38, 1.0)
		c_clover = Color(0.38, 0.42, 0.52, 1.0)
		c_blossom = Color(0.78, 0.62, 0.32, 1.0) if (variant % 2 == 0) else Color(0.48, 0.56, 0.68, 1.0)
	elif biome_mode == "volcanic":
		c_dirt = Color(0.20, 0.14, 0.14, 1.0)
		c_moss_dk = Color(0.14, 0.10, 0.11, 1.0)
		c_moss_lt = Color(0.32, 0.22, 0.20, 1.0)
		c_clover = Color(0.46, 0.28, 0.22, 1.0)
		c_blossom = Color(0.95, 0.48, 0.18, 1.0) if (variant % 2 == 0) else Color(0.66, 0.38, 0.26, 1.0)
	elif biome_mode == "snow":
		c_dirt = Color(0.72, 0.82, 0.92, 1.0)
		c_moss_dk = Color(0.62, 0.74, 0.88, 1.0)
		c_moss_lt = Color(0.84, 0.91, 0.98, 1.0)
		c_clover = Color(0.94, 0.97, 1.00, 1.0)
		c_blossom = Color(0.76, 0.92, 1.00, 1.0)
	elif biome_mode == "marsh":
		c_dirt = Color(0.20, 0.28, 0.22, 1.0)
		c_moss_dk = Color(0.14, 0.26, 0.18, 1.0)
		c_moss_lt = Color(0.24, 0.42, 0.26, 1.0)
		c_clover = Color(0.34, 0.54, 0.32, 1.0)
		c_blossom = Color(0.74, 0.90, 0.52, 1.0) if (variant % 2 == 0) else Color(0.46, 0.78, 0.72, 1.0)

	for y in range(24):
		for x in range(24):
			var dx := (float(x) - 11.5) / 10.5
			var dy := (float(y) - 11.5) / 10.5
			var d := sqrt(dx * dx + dy * dy)
			var h := absi(((x + variant * 7) * 73856093) ^ ((y + variant * 13) * 19349663)) % 29
			if d < 0.92:
				if variant == 2 and d < 0.68 and h < 14:
					img.set_pixel(x, y, c_dirt if h < 9 else c_moss_dk)
				elif d < 0.82 and h < 11:
					img.set_pixel(x, y, c_moss_dk if h < 5 else (c_moss_lt if h < 9 else c_clover))
				elif d < 0.48 and h == 12:
					img.set_pixel(x, y, c_blossom)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.4
	mat.roughness = 0.94
	mat.metallic = 0.0
	_mat_cache[key] = mat
	return mat


static func build_flower_bed(world_pos: Vector3, size_xz: Vector2 = Vector2(2.2, 1.1)) -> Node3D:
	## Lush organic HD-2D pixel-art wildflower bush & clover bed (ZERO BoxMesh planter cubes!).
	var root := Node3D.new()
	root.name = "HD2DWildflowerBed"
	root.position = world_pos

	# Soft mossy meadow & clover ground pad lying flat on grass (Sprite3D, zero wooden box frame!)
	var pad_tex := _get_meadow_bed_pad_tex()
	var pad_sp := Sprite3D.new()
	pad_sp.name = "MeadowPad"
	pad_sp.texture = pad_tex
	pad_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pad_sp.shaded = true
	pad_sp.double_sided = true
	pad_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	pad_sp.alpha_scissor_threshold = 0.50
	pad_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pad_sp.pixel_size = (size_xz.x + 0.35) / float(pad_tex.get_width())
	pad_sp.position = Vector3(0.0, 0.028, 0.0)
	pad_sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	root.add_child(pad_sp)

	# Depth-staggered layered pixel-art wildflower shrubs & blossom tufts (1px dark outlines, shaded, shadowed!)
	var seed_b := absi(int(round(world_pos.x * 13.0 + world_pos.z * 7.0)))
	var nx := maxi(3, int(round(size_xz.x * 1.65)))
	var nz := maxi(2, int(round(size_xz.y * 1.65)))
	for iz in range(nz):
		for ix in range(nx):
			var jx := sin(float(ix * 5 + iz * 11 + seed_b)) * 0.12
			var jz := cos(float(ix * 7 + iz * 3 + seed_b)) * 0.08
			var fx := lerpf(-size_xz.x * 0.38, size_xz.x * 0.38, float(ix) / float(maxi(1, nx - 1))) + jx
			var fz := lerpf(-size_xz.y * 0.30, size_xz.y * 0.30, float(iz) / float(maxi(1, nz - 1))) + jz
			var b_tex := _get_wildflower_bush_tex(ix + iz * 2 + seed_b)
			var h_b := lerpf(0.42, 0.56, float((ix * 3 + iz + seed_b) % 5) / 4.0)
			var sp := make_cutout_sprite(b_tex, h_b, Vector3(fx, 0.02, fz), ((ix + iz + seed_b) % 2 == 1), true, true, 0.42)
			root.add_child(sp)
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(size_xz.x + 0.25, size_xz.y + 0.25), 0.38)
	return root


static func build_3d_park_bench(world_pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	## Cozy warm-oak wooden park bench with dark wrought-iron frame, armrests & mossy base grass tufts!
	var root := Node3D.new()
	root.position = world_pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var oak := make_interior_wood_mat(Color(0.60, 0.40, 0.22), Vector3(2.0, 1.0, 1.0))
	var iron := make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.20, 0.21, 0.24), Vector3.ONE, 0.72, true)
	# Wrought-iron legs & side armrests
	for sx in [-0.62, 0.62]:
		add_box(root, Vector3(0.08, 0.42, 0.46), Vector3(sx, 0.21, 0.0), iron)
		add_box(root, Vector3(0.08, 0.48, 0.08), Vector3(sx, 0.56, -0.20), iron)
		add_box(root, Vector3(0.09, 0.06, 0.44), Vector3(sx, 0.56, 0.0), iron)
	# Warm wooden seat planks & backrest slats
	add_box(root, Vector3(1.52, 0.07, 0.22), Vector3(0.0, 0.41, 0.10), oak)
	add_box(root, Vector3(1.52, 0.07, 0.22), Vector3(0.0, 0.41, -0.11), oak)
	add_box(root, Vector3(1.52, 0.16, 0.06), Vector3(0.0, 0.64, -0.22), oak, true, Vector3(-10.0, 0.0, 0.0))
	add_box(root, Vector3(1.52, 0.14, 0.06), Vector3(0.0, 0.82, -0.25), oak, true, Vector3(-10.0, 0.0, 0.0))
	# Grounded grass/clover seam accents tucked behind the bench feet
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(0), 0.34, Vector3(-0.76, 0.0, -0.18), false, true, true, 0.40))
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(1), 0.32, Vector3(0.76, 0.0, -0.18), true, true, true, 0.40))
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(1.75, 0.85), 0.56)
	return root


static func build_3d_supply_crates(world_pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	## High-density pixel-art expedition supply crates (56x58) & iron-banded oak barrel (40x46) matching house prop texel scale!
	var root := Node3D.new()
	root.name = "HD2DSupplyCrates"
	root.position = world_pos
	var flip_c := (rot_y_deg < 0.0)
	var crate_sp := make_cutout_sprite(_get_supply_crate_cutout_tex(), 0.98, Vector3(-0.22, 0.0, -0.02), flip_c, true, true, 0.46)
	crate_sp.name = "SupplyCrateSprite"
	root.add_child(crate_sp)
	var barrel_sp := make_cutout_sprite(get_oak_barrel_cutout_tex(false), 0.72, Vector3(0.32, 0.0, 0.14), not flip_c, true, true, 0.45)
	barrel_sp.name = "OakBarrelSprite"
	root.add_child(barrel_sp)
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(2), 0.30, Vector3(-0.52, 0.0, 0.18), false, true, true, 0.40))
	# Dedicated dark semi-transparent contact shadows grounding both the stacked crates and barrel!
	var crate_sh := add_ground_shadow_decal(root, Vector3(-0.22, 0.0, 0.12), Vector2(1.08, 0.64), 0.48)
	crate_sh.name = "CrateContactShadow"
	var barrel_sh := add_ground_shadow_decal(root, Vector3(0.32, 0.0, 0.22), Vector2(0.72, 0.50), 0.48)
	barrel_sh.name = "BarrelContactShadow"
	return root


static func build_3d_potted_fern(world_pos: Vector3, scale_mult: float = 0.72) -> Node3D:
	## Crisp pixel-art ribbed terracotta potted prehistoric fern Sprite3D cutout (zero BoxMesh pot cubes!).
	var root := Node3D.new()
	root.name = "HD2DPottedFern"
	root.position = world_pos
	var v_p := absi(int(round(world_pos.x * 5.0 + world_pos.z * 7.0))) % 2
	var fern_sp := make_cutout_sprite(get_potted_fern_cutout_tex(v_p), 1.32 * scale_mult, Vector3.ZERO, (v_p == 1), true, true, 0.46)
	root.add_child(fern_sp)
	var pot_sh := add_ground_shadow_decal(root, Vector3(0.0, 0.0, 0.04), Vector2(0.86 * scale_mult, 0.60 * scale_mult), 0.45)
	pot_sh.name = "PottedFernContactShadow"
	return root


static func build_3d_stone_steps(world_pos: Vector3, width_m: float = 2.6, steps_count: int = 3, rot_y_deg: float = 0.0) -> Node3D:
	## Grounded mossy carved sandstone curb steps guiding paths toward cliffs, Overlook & Route 1!
	var root := Node3D.new()
	root.position = world_pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var step_mat := make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.76, 0.72, 0.62), Vector3(2.0, 1.0, 1.0), 0.92, true)
	var curb_mat := make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.62, 0.62, 0.50), Vector3(1.5, 1.0, 1.0), 0.92, true)
	for i in range(steps_count):
		var sh := 0.06 + float(i) * 0.04
		var sz := float(steps_count - 1 - i) * 0.48 - float(steps_count - 1) * 0.24
		add_box(root, Vector3(width_m, sh, 0.44), Vector3(0.0, sh * 0.5, sz), step_mat, false)
	for sx in [-width_m * 0.5 - 0.14, width_m * 0.5 + 0.14]:
		add_box(root, Vector3(0.24, 0.22, float(steps_count) * 0.50), Vector3(sx, 0.11, 0.0), curb_mat)
	return root


# ==============================================================================
# Iconic Pokémon + Paleo-Tech 3D Buildings
# ==============================================================================

static func build_3d_building(
	preset: String,
	world_pos: Vector3,
	title: String = "",
	building_ref: OverworldBuilding = null,
	anim_registry: Dictionary = {}
) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DBuilding_" + preset
	root.position = world_pos

	# Cohesive Warm HD-2D Palette matching Von Valencius's Sunlit 2-Story Lab (roughness=0.90, ZERO dark charcoal boxes!)
	var sandstone_mat := make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.82, 0.75, 0.63), Vector3(1.8, 1.4, 1.0), 0.90, true)
	var base_stone := make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.62, 0.58, 0.49), Vector3(2.0, 1.0, 1.0), 0.92, true)
	var plaster_mat := make_interior_plaster_mat(Color(0.89, 0.84, 0.73))
	var oak_mat := make_interior_wood_mat(Color(0.54, 0.35, 0.19), Vector3(2.0, 2.0, 1.0))
	var dark_oak := make_interior_wood_mat(Color(0.30, 0.19, 0.11), Vector3(2.0, 2.0, 1.0))
	var brass_mat := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.76, 0.60, 0.28), Vector3.ONE, 0.52, true, Color.BLACK, 0.0, false)
	brass_mat.metallic = 0.32
	var warm_amber_win := StandardMaterial3D.new()
	var win_pane_tex := load_pixel_tex("res://assets/props/window_golden_pane.png")
	if win_pane_tex != null:
		warm_amber_win.albedo_texture = win_pane_tex
		warm_amber_win.emission_texture = win_pane_tex
	else:
		warm_amber_win.albedo_color = Color(0.98, 0.84, 0.54)
	warm_amber_win.albedo_color = Color(0.98, 0.92, 0.80)
	warm_amber_win.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	warm_amber_win.roughness = 0.28
	warm_amber_win.emission_enabled = true
	warm_amber_win.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	warm_amber_win.emission = Color("#FFCA68")
	warm_amber_win.emission_energy_multiplier = 0.26
	var warm_glass_door := make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.76, 0.74, 0.62), Vector3.ONE, 0.34, false, Color(0.94, 0.76, 0.40), 0.30, false).duplicate() as StandardMaterial3D
	var plaque_bg := make_interior_wood_mat(Color(0.24, 0.15, 0.09), Vector3.ONE)
	var dusk_ctrl := DuskLightController.new()
	dusk_ctrl.name = "DuskLightController"
	root.add_child(dusk_ctrl)
	dusk_ctrl.register_emissive_material(warm_amber_win, 0.24, 1.48)
	dusk_ctrl.register_emissive_material(warm_glass_door, 0.28, 1.28)

	match preset:
		"paleo_lab":
			# Reusable Landmark HD-2D Professor Von Valencius's Paleo-Research Lab Exterior
			# (2-story sandstone/basalt & bronze architecture, rooftop solar arrays, glowing amber conduits,
			# grounded Relay Box, attached Mesozoic Greenhouse Wing & responsive LabDoor sliding glass doors!)
			if ResourceLoader.exists("res://scenes/buildings/ValenciusLabExterior.tscn"):
				var lab_ps := ResourceLoader.load("res://scenes/buildings/ValenciusLabExterior.tscn") as PackedScene
				if lab_ps != null:
					var lab_inst := lab_ps.instantiate() as Node3D
					lab_inst.position = world_pos
					return lab_inst
			# Fallback inline if scene unavailable
			var roof_slate := make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", Color(0.74, 0.58, 0.48), Vector3(2.6, 1.8, 1.0), 0.84, true)
			# Mossy carved stone foundation plinth + front stone steps
			add_box(root, Vector3(5.8, 0.32, 4.15), Vector3(0.0, 0.16, 0.0), base_stone)
			add_box(root, Vector3(2.2, 0.14, 0.46), Vector3(0.0, 0.07, 2.22), sandstone_mat, false)
			# 1F Warm Carved Sandstone Story + 2F Cream Plaster Half-Timbered Story
			add_box(root, Vector3(5.36, 1.38, 3.74), Vector3(0.0, 1.00, 0.0), sandstone_mat)
			add_box(root, Vector3(5.44, 1.18, 3.82), Vector3(0.0, 2.24, 0.0), plaster_mat)
			# Crisp Dark-Oak Half-Timber Framing (Corner Pillars, Floor Girt, Cornice & Upper Vertical Studs)
			add_box(root, Vector3(5.58, 0.14, 3.96), Vector3(0.0, 1.68, 0.0), dark_oak)
			add_box(root, Vector3(5.68, 0.16, 4.06), Vector3(0.0, 2.86, 0.0), dark_oak)
			for tx_p in [-2.68, -1.16, 1.16, 2.68]:
				add_box(root, Vector3(0.18, 2.62, 0.18), Vector3(tx_p, 1.58, 1.88), dark_oak)
				add_box(root, Vector3(0.18, 2.62, 0.18), Vector3(tx_p, 1.58, -1.88), dark_oak)
			# Stepped Warm Pitched Shingled Roof + Sunlit Glass Conservatory Skylight Cupola!
			add_box(root, Vector3(6.02, 0.42, 4.38), Vector3(0.0, 3.12, 0.0), roof_slate)
			add_box(root, Vector3(5.66, 0.40, 3.46), Vector3(0.0, 3.50, 0.0), roof_slate)
			add_box(root, Vector3(5.32, 0.36, 2.42), Vector3(0.0, 3.84, 0.0), roof_slate)
			add_box(root, Vector3(4.96, 0.28, 1.32), Vector3(0.0, 4.12, 0.0), roof_slate)
			add_box(root, Vector3(5.04, 0.12, 0.20), Vector3(0.0, 4.30, 0.0), dark_oak)
			# Refined Brass & Amber Skylight Dormer crowning the roof (echoing the sunlit 2F lab windows!)
			add_box(root, Vector3(1.88, 0.56, 1.04), Vector3(0.0, 4.42, 0.05), dark_oak)
			add_box(root, Vector3(1.66, 0.40, 0.88), Vector3(0.0, 4.44, 0.08), warm_amber_win, false)
			add_box(root, Vector3(2.04, 0.14, 1.18), Vector3(0.0, 4.74, 0.05), roof_slate)
			# Stone chimney on far right wing
			add_box(root, Vector3(0.56, 1.35, 0.56), Vector3(2.15, 3.95, -0.55), sandstone_mat)
			add_box(root, Vector3(0.64, 0.12, 0.64), Vector3(2.15, 4.66, -0.55), dark_oak)

			# Recessed Double Oak Wooden Entrance Doors + Carved Timber Portico Awning!
			add_box(root, Vector3(1.68, 1.54, 0.18), Vector3(0.0, 1.04, 1.86), dark_oak)
			add_box(root, Vector3(0.68, 1.36, 0.14), Vector3(-0.37, 0.98, 1.90), oak_mat)
			add_box(root, Vector3(0.68, 1.36, 0.14), Vector3(0.37, 0.98, 1.90), oak_mat)
			# Warm arched window panes in upper door panels + brass handles
			add_box(root, Vector3(0.42, 0.44, 0.16), Vector3(-0.37, 1.24, 1.91), warm_amber_win, false)
			add_box(root, Vector3(0.42, 0.44, 0.16), Vector3(0.37, 1.24, 1.91), warm_amber_win, false)
			add_box(root, Vector3(0.06, 0.18, 0.08), Vector3(-0.09, 0.92, 1.99), brass_mat, false)
			add_box(root, Vector3(0.06, 0.18, 0.08), Vector3(0.09, 0.92, 1.99), brass_mat, false)
			# Timber Porch Posts & Pitched Entrance Canopy
			for px_d in [-0.94, 0.94]:
				add_box(root, Vector3(0.14, 1.66, 0.14), Vector3(px_d, 1.00, 2.24), dark_oak)
			add_box(root, Vector3(2.26, 0.16, 0.72), Vector3(0.0, 1.88, 2.12), roof_slate, true, Vector3(14.0, 0.0, 0.0))

			# Carved Wooden "VON VALENCIUS PALEO-LAB" Plaque mounted proudly above the entrance!
			add_box(root, Vector3(2.74, 0.44, 0.12), Vector3(0.0, 2.24, 2.02), dark_oak)
			add_box(root, Vector3(2.58, 0.34, 0.14), Vector3(0.0, 2.24, 2.03), plaque_bg)
			add_box(root, Vector3(2.64, 0.04, 0.15), Vector3(0.0, 2.41, 2.04), brass_mat, false)
			add_box(root, Vector3(2.64, 0.04, 0.15), Vector3(0.0, 2.07, 2.04), brass_mat, false)
			var sign_lbl := Label3D.new()
			sign_lbl.text = "VON VALENCIUS PALEO-LAB"
			sign_lbl.position = Vector3(0.0, 2.24, 2.12)
			sign_lbl.font_size = 18
			sign_lbl.pixel_size = 0.0056
			sign_lbl.shaded = false
			sign_lbl.modulate = Color(1.0, 0.92, 0.72)
			sign_lbl.outline_modulate = Color(0.14, 0.08, 0.04)
			sign_lbl.outline_size = 6
			root.add_child(sign_lbl)

			# Arched Glowing Warm-Amber Windows on 1F & 2F (with timber mullions & sills!)
			for wx in [-1.92, 1.92]:
				# 1F Tall Arched Window
				add_box(root, Vector3(1.12, 1.04, 0.12), Vector3(wx, 1.04, 1.87), dark_oak)
				add_box(root, Vector3(0.92, 0.84, 0.14), Vector3(wx, 1.04, 1.89), warm_amber_win, false)
				add_box(root, Vector3(0.76, 0.22, 0.14), Vector3(wx, 1.50, 1.88), dark_oak)
				add_box(root, Vector3(0.62, 0.16, 0.15), Vector3(wx, 1.48, 1.90), warm_amber_win, false)
				add_box(root, Vector3(0.06, 0.96, 0.16), Vector3(wx, 1.08, 1.91), dark_oak, false)
				add_box(root, Vector3(0.94, 0.06, 0.16), Vector3(wx, 1.06, 1.91), dark_oak, false)
				add_box(root, Vector3(1.20, 0.10, 0.22), Vector3(wx, 0.50, 1.94), sandstone_mat)
				# 2F Upper Mullioned Lab Window
				add_box(root, Vector3(1.02, 0.76, 0.12), Vector3(wx, 2.28, 1.90), dark_oak)
				add_box(root, Vector3(0.84, 0.60, 0.14), Vector3(wx, 2.28, 1.92), warm_amber_win, false)
				add_box(root, Vector3(0.06, 0.62, 0.16), Vector3(wx, 2.28, 1.94), dark_oak, false)
				add_box(root, Vector3(0.86, 0.06, 0.16), Vector3(wx, 2.28, 1.94), dark_oak, false)

			# Hanging Pixel-Art Green Vines draping naturally along the eaves & sandstone cornice!
			var vine_tex := _make_hanging_vine_tex()
			for v_spec in [
				[Vector3(-1.92, 2.72, 1.99), 1.45, false],
				[Vector3(1.92, 2.72, 1.99), 1.45, true],
				[Vector3(-2.52, 1.58, 1.99), 1.15, true],
				[Vector3(2.52, 1.58, 1.99), 1.15, false],
			]:
				var vsp := Sprite3D.new()
				vsp.texture = vine_tex
				vsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				vsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
				vsp.shaded = true
				vsp.double_sided = true
				vsp.flip_h = bool(v_spec[2])
				vsp.pixel_size = float(v_spec[1]) / 32.0
				vsp.position = v_spec[0] as Vector3
				root.add_child(vsp)

			# Terracotta Potted Prehistoric Ferns flanking the wooden double doors!
			root.add_child(build_3d_potted_fern(Vector3(-1.42, 0.0, 2.18), 0.72))
			root.add_child(build_3d_potted_fern(Vector3(1.42, 0.0, 2.18), 0.72))
			add_omni_glow(root, Vector3(0.0, 1.45, 2.55), Color(1.0, 0.80, 0.44), 0.65, 4.4)
			title = "" # Already rendered cleanly on the carved wooden Lab plaque!
		"med_bay":
			# Reusable Iconic HD-2D Amber-Core Med-Bay Exterior (domed terracotta roof, glowing amber skylight,
			# prominent glowing Amber-Crest Sign, animated sliding glass doors, lanterns, planters & bench!)
			if ResourceLoader.exists("res://scenes/buildings/AmberCoreMedBayExterior.tscn"):
				var med_ps := ResourceLoader.load("res://scenes/buildings/AmberCoreMedBayExterior.tscn") as PackedScene
				if med_ps != null:
					var med_inst := med_ps.instantiate() as Node3D
					med_inst.position = world_pos
					return med_inst
			# Fallback inline if scene unavailable
			var red_roof := make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", Color(0.92, 0.76, 0.72), Vector3(2.2, 1.6, 1.0), 0.84, true)
			add_box(root, Vector3(5.05, 0.28, 3.85), Vector3(0.0, 0.14, 0.0), base_stone)
			add_box(root, Vector3(4.64, 1.12, 3.36), Vector3(0.0, 0.84, 0.0), sandstone_mat)
			add_box(root, Vector3(4.70, 1.02, 3.42), Vector3(0.0, 1.84, 0.0), plaster_mat)
			add_box(root, Vector3(4.84, 0.14, 3.56), Vector3(0.0, 1.38, 0.0), dark_oak)
			for cx_p in [-2.32, 2.32]:
				for cz_p in [-1.66, 1.66]:
					add_box(root, Vector3(0.20, 2.18, 0.20), Vector3(cx_p, 1.28, cz_p), dark_oak)
			add_box(root, Vector3(4.88, 0.14, 3.60), Vector3(0.0, 2.32, 0.0), dark_oak)
			add_box(root, Vector3(5.16, 0.56, 3.82), Vector3(0.0, 2.62, 0.0), red_roof)
			add_box(root, Vector3(4.42, 0.46, 3.04), Vector3(0.0, 3.08, 0.0), red_roof)
			add_box(root, Vector3(3.64, 0.30, 2.12), Vector3(0.0, 3.42, 0.0), red_roof)
			# Original Golden Amber-Orb / Ammonite Fossil Crest on Terracotta Roof (matching Med-Bay interior!)
			var crest_fb := Sprite3D.new()
			crest_fb.name = "AmberCrestSign"
			crest_fb.texture = load_pixel_tex("res://assets/props/medbay_amber_crest_sign.png")
			crest_fb.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			crest_fb.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			crest_fb.pixel_size = 1.12 / 64.0
			crest_fb.position = Vector3(0.0, 2.86, 1.94)
			crest_fb.shaded = false
			root.add_child(crest_fb)
			# Warm Timber-Framed Glass Double Entry + Warm Amber Windows + Potted Ferns
			add_box(root, Vector3(1.46, 1.48, 0.14), Vector3(0.0, 0.96, 1.68), dark_oak)
			add_box(root, Vector3(1.22, 1.30, 0.16), Vector3(0.0, 0.94, 1.70), warm_glass_door, false)
			add_box(root, Vector3(0.08, 1.32, 0.18), Vector3(0.0, 0.94, 1.71), dark_oak, false)
			for wx in [-1.48, 1.48]:
				add_box(root, Vector3(1.02, 0.82, 0.12), Vector3(wx, 1.34, 1.68), dark_oak)
				add_box(root, Vector3(0.84, 0.64, 0.14), Vector3(wx, 1.34, 1.70), warm_amber_win, false)
				add_box(root, Vector3(0.06, 0.66, 0.16), Vector3(wx, 1.34, 1.72), dark_oak, false)
			root.add_child(build_3d_potted_fern(Vector3(-1.18, 0.0, 1.98), 0.64))
			root.add_child(build_3d_potted_fern(Vector3(1.18, 0.0, 1.98), 0.64))
			add_omni_glow(root, Vector3(0.0, 1.45, 2.25), Color(1.0, 0.78, 0.48), 0.60, 4.0)
		"tech_mart":
			# Warm Stone & Slate-Blue Shingled Roof Tech Mart (matching village HD-2D warmth!)
			var blue_roof := make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", Color(0.46, 0.64, 0.84), Vector3(2.0, 1.6, 1.0), 0.84, true)
			add_box(root, Vector3(4.65, 0.26, 3.55), Vector3(0.0, 0.13, 0.0), base_stone)
			add_box(root, Vector3(4.24, 1.08, 3.12), Vector3(0.0, 0.80, 0.0), sandstone_mat)
			add_box(root, Vector3(4.30, 0.96, 3.18), Vector3(0.0, 1.76, 0.0), plaster_mat)
			add_box(root, Vector3(4.40, 0.12, 3.28), Vector3(0.0, 1.32, 0.0), dark_oak)
			for cx_m in [-2.10, 2.10]:
				add_box(root, Vector3(0.18, 2.08, 0.18), Vector3(cx_m, 1.24, 1.54), dark_oak)
			add_box(root, Vector3(4.72, 0.54, 3.54), Vector3(0.0, 2.48, 0.0), blue_roof)
			add_box(root, Vector3(3.98, 0.42, 2.80), Vector3(0.0, 2.94, 0.0), blue_roof)
			# Recessed Animated Double Doorway with True Dark Opening Portal (proud of wall at z=1.56!)
			var tm_door_root := Node3D.new()
			tm_door_root.name = "InteractiveDoor3D"
			tm_door_root.position = Vector3(-0.75, 0.26, 1.56)
			root.add_child(tm_door_root)
			add_box(tm_door_root, Vector3(0.10, 1.38, 0.22), Vector3(-0.58, 0.69, 0.08), dark_oak)
			add_box(tm_door_root, Vector3(0.10, 1.38, 0.22), Vector3(0.58, 0.69, 0.08), dark_oak)
			add_box(tm_door_root, Vector3(1.28, 0.12, 0.26), Vector3(0.0, 1.38, 0.10), dark_oak)
			var tm_portal_mat := _make_dark_doorway_opening_mat(Color("#9CEEFF"))
			var tm_portal := MeshInstance3D.new()
			tm_portal.name = "InteriorOpeningPortal"
			var tm_qm := QuadMesh.new()
			tm_qm.size = Vector2(1.08, 1.30)
			tm_portal.mesh = tm_qm
			tm_portal.position = Vector3(0.0, 0.66, 0.035)
			tm_portal.material_override = tm_portal_mat
			tm_portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tm_door_root.add_child(tm_portal)
			var tm_leaf_l := Node3D.new()
			tm_leaf_l.name = "DoorLeafL"
			tm_leaf_l.position = Vector3(-0.54, 0.0, 0.115)
			tm_door_root.add_child(tm_leaf_l)
			add_box(tm_leaf_l, Vector3(0.52, 1.28, 0.05), Vector3(0.27, 0.65, 0.0), warm_glass_door, false)
			var tm_leaf_r := Node3D.new()
			tm_leaf_r.name = "DoorLeafR"
			tm_leaf_r.position = Vector3(0.54, 0.0, 0.115)
			tm_door_root.add_child(tm_leaf_r)
			add_box(tm_leaf_r, Vector3(0.52, 1.28, 0.05), Vector3(-0.27, 0.65, 0.0), warm_glass_door, false)
			if is_instance_valid(building_ref):
				var tm_de := {
					"leaf_l": tm_leaf_l, "leaf_r": tm_leaf_r, "interior_mesh": tm_portal,
					"is_double": true, "slide_dist": 0.48, "interior_mat": tm_portal_mat,
					"open_target": 0.0, "open_cur": 0.0, "glow_col": Color("#9CEEFF"),
				}
				var tm_list: Array = anim_registry.get("animated_doors", []) as Array
				tm_list.append(tm_de)
				anim_registry["animated_doors"] = tm_list
				building_ref.door_opened.connect(func() -> void: tm_de["open_target"] = 1.0)
				building_ref.door_closed.connect(func() -> void: tm_de["open_target"] = 0.0)
			add_box(root, Vector3(1.76, 1.02, 0.12), Vector3(0.95, 1.22, 1.56), dark_oak)
			add_box(root, Vector3(1.58, 0.84, 0.14), Vector3(0.95, 1.22, 1.58), warm_amber_win, false)
			var mart_lamp := add_omni_glow(root, Vector3(0.0, 1.45, 2.15), Color(1.0, 0.82, 0.50), 0.0, 4.6)
			dusk_ctrl.register_light(mart_lamp, 1.50, 0.0, 0.05)
			add_architectural_seam_accents(root, 4.30, 3.18, 2.24, true)
		_:
			# Cozy Warm Stone, Cream Plaster & Half-Timbered Cottage (Player's House / Rival Vex's House / Workshop!)
			var roof_tint := Color(0.90, 0.76, 0.66) if preset == "player_house" else (Color(0.56, 0.68, 0.84) if preset == "rival_house" else Color(0.54, 0.78, 0.58))
			# Gentle vertical gradient & ambient occlusion across stepped roof tiers (deeper toward overhangs/edges!)
			var roof_tier_eave := make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", roof_tint * Color(0.74, 0.68, 0.67), Vector3(2.2, 1.6, 1.0), 0.92, true)
			var roof_tier_low := make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", roof_tint * Color(0.82, 0.77, 0.76), Vector3(2.2, 1.6, 1.0), 0.90, true)
			var roof_tier_mid := make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", roof_tint * Color(0.90, 0.86, 0.85), Vector3(2.2, 1.6, 1.0), 0.89, true)
			var roof_tier_top := make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", roof_tint * Color(0.96, 0.94, 0.92), Vector3(2.2, 1.6, 1.0), 0.88, true)
			var eave_ao_mat := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.20, 0.14, 0.12), Vector3.ONE, 0.96, false)
			add_box(root, Vector3(4.6, 0.26, 3.5), Vector3(0.0, 0.13, 0.0), base_stone)
			add_box(root, Vector3(4.24, 1.16, 3.08), Vector3(0.0, 0.82, 0.0), sandstone_mat)
			add_box(root, Vector3(4.32, 1.06, 3.16), Vector3(0.0, 1.88, 0.0), plaster_mat)
			add_box(root, Vector3(4.42, 0.13, 3.26), Vector3(0.0, 1.38, 0.0), dark_oak)
			for tx_h in [-2.12, 2.12]:
				add_box(root, Vector3(0.16, 2.16, 0.16), Vector3(tx_h, 1.28, 1.56), dark_oak)
			# Soft under-eave ambient occlusion shadow lip where roof overhangs upper plaster wall
			var eave_ao := add_box(root, Vector3(4.66, 0.11, 3.50), Vector3(0.0, 2.34, 0.0), eave_ao_mat, false)
			eave_ao.name = "RoofEaveAOTrim"
			# Layered stepped pitched roof with subtle vertical shading from sunlit ridge down to deeper eave overhang
			var rt1 := add_box(root, Vector3(4.86, 0.42, 3.74), Vector3(0.0, 2.56, 0.0), roof_tier_eave)
			rt1.name = "HouseRoofTier1Eave"
			var rt2 := add_box(root, Vector3(4.66, 0.42, 2.92), Vector3(0.0, 2.94, 0.0), roof_tier_low)
			rt2.name = "HouseRoofTier2Low"
			var rt3 := add_box(root, Vector3(4.46, 0.38, 2.00), Vector3(0.0, 3.30, 0.0), roof_tier_mid)
			rt3.name = "HouseRoofTier3Mid"
			var rt4 := add_box(root, Vector3(4.34, 0.26, 1.10), Vector3(0.0, 3.58, 0.0), roof_tier_top)
			rt4.name = "HouseRoofTier4Ridge"
			# Subtle darkened gable edge fascia strips framing the lower overhang corners into natural world lighting
			for gx_edge in [-2.435, 2.435]:
				add_box(root, Vector3(0.06, 0.42, 3.74), Vector3(gx_edge, 2.56, 0.0), eave_ao_mat, false)
			# Carved Stone Chimney + Gently Puffing Chimney Smoke (GPUParticles3D!) + Wooden Mailbox
			add_box(root, Vector3(0.56, 1.12, 0.56), Vector3(1.42, 3.36, 0.22), sandstone_mat)
			add_box(root, Vector3(0.66, 0.14, 0.66), Vector3(1.42, 3.96, 0.22), dark_oak)
			var smoke_gpu := build_chimney_smoke_gpu(Vector3(1.42, 4.08, 0.22), 1.18, false)
			smoke_gpu.name = "ChimneySmokeGPU"
			root.add_child(smoke_gpu)

			add_box(root, Vector3(0.12, 0.62, 0.12), Vector3(-1.92, 0.31, 1.94), dark_oak)
			add_box(root, Vector3(0.32, 0.24, 0.28), Vector3(-1.92, 0.68, 1.94), make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.80, 0.26, 0.22) if preset == "player_house" else Color(0.34, 0.48, 0.72), Vector3.ONE, 0.84))

			# Warm Golden-Hour Reflected Windows + Swaying Pixel-Art Flowerboxes underneath!
			for wx_h in [-1.34, 1.34]:
				add_box(root, Vector3(0.92, 0.68, 0.12), Vector3(wx_h, 1.90, 1.58), dark_oak)
				add_quad_screen(root, Vector2(0.78, 0.54), Vector3(wx_h, 1.90, 1.65), warm_amber_win)
				add_box(root, Vector3(0.86, 0.64, 0.12), Vector3(wx_h, 0.88, 1.55), dark_oak)
				add_quad_screen(root, Vector2(0.72, 0.50), Vector3(wx_h, 0.88, 1.62), warm_amber_win)
				add_box(root, Vector3(0.90, 0.10, 0.20), Vector3(wx_h, 0.55, 1.64), oak_mat)
				# Gently swaying flowerboxes perched under both 1F & 2F windows!
				var fb_1f := make_swaying_prop_quad("res://assets/props/window_flowerbox.png", Vector2(0.90, 0.45), Vector3(wx_h, 0.66, 1.72), false, wx_h * 1.4, 0.022)
				fb_1f.name = "WindowFlowerbox1F_" + ("L" if wx_h < 0.0 else "R")
				root.add_child(fb_1f)
				var fb_2f := make_swaying_prop_quad("res://assets/props/window_flowerbox.png", Vector2(0.84, 0.42), Vector3(wx_h, 1.62, 1.72), false, wx_h * 1.8 + 0.9, 0.024)
				fb_2f.name = "WindowFlowerbox2F_" + ("L" if wx_h < 0.0 else "R")
				root.add_child(fb_2f)

			# Recessed Animated Oak Front Door with True Dark Interior Opening (strictly proud of wall at z=1.54!)
			var house_door_root := Node3D.new()
			house_door_root.name = "InteractiveDoor3D"
			house_door_root.position = Vector3(0.0, 0.16, 1.54)
			root.add_child(house_door_root)
			# Outer dark-oak jambs & header lintel creating 3D recessed shadow depth
			add_box(house_door_root, Vector3(0.11, 1.26, 0.24), Vector3(-0.46, 0.63, 0.10), dark_oak)
			add_box(house_door_root, Vector3(0.11, 1.26, 0.24), Vector3(0.46, 0.63, 0.10), dark_oak)
			add_box(house_door_root, Vector3(1.04, 0.12, 0.28), Vector3(0.0, 1.26, 0.12), dark_oak)
			# Dark inner recess reveal liners + warm wooden interior floor threshold
			var h_recess_dark := StandardMaterial3D.new()
			h_recess_dark.albedo_color = Color(0.04, 0.035, 0.052)
			h_recess_dark.roughness = 0.98
			h_recess_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			add_box(house_door_root, Vector3(0.03, 1.20, 0.16), Vector3(-0.40, 0.60, 0.12), h_recess_dark, false)
			add_box(house_door_root, Vector3(0.03, 1.20, 0.16), Vector3(0.40, 0.60, 0.12), h_recess_dark, false)
			add_box(house_door_root, Vector3(0.84, 0.035, 0.16), Vector3(0.0, 1.20, 0.12), h_recess_dark, false)
			add_box(house_door_root, Vector3(0.82, 0.035, 0.18), Vector3(0.0, 0.02, 0.12), oak_mat, false)
			# Deep dark interior opening portal strictly in front of sandstone wall (z = +0.055)
			var h_portal_mat := _make_dark_doorway_opening_mat(Color("#FFD072"))
			var h_portal := MeshInstance3D.new()
			h_portal.name = "InteriorOpeningPortal"
			var h_qm := QuadMesh.new()
			h_qm.size = Vector2(0.82, 1.20)
			h_portal.mesh = h_qm
			h_portal.position = Vector3(0.0, 0.60, 0.055)
			h_portal.material_override = h_portal_mat
			h_portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			house_door_root.add_child(h_portal)
			# Animated Oak Door Leaf anchored on left jamb pivot (retracts smoothly into jamb pocket when opened!)
			var h_leaf_l := Node3D.new()
			h_leaf_l.name = "DoorLeafL"
			h_leaf_l.position = Vector3(-0.41, 0.0, 0.14)
			house_door_root.add_child(h_leaf_l)
			add_box(h_leaf_l, Vector3(0.81, 1.18, 0.055), Vector3(0.405, 0.59, 0.0), oak_mat, false)
			add_box(h_leaf_l, Vector3(0.28, 0.30, 0.065), Vector3(0.405, 0.86, 0.01), warm_amber_win, false)
			add_box(h_leaf_l, Vector3(0.06, 0.14, 0.05), Vector3(0.69, 0.56, 0.035), brass_mat, false)
			if is_instance_valid(building_ref):
				var h_de := {
					"leaf_l": h_leaf_l, "leaf_r": null, "interior_mesh": h_portal,
					"is_double": false, "slide_dist": 0.42, "interior_mat": h_portal_mat,
					"open_target": 0.0, "open_cur": 0.0, "glow_col": Color("#FFD072"),
				}
				var h_list: Array = anim_registry.get("animated_doors", []) as Array
				h_list.append(h_de)
				anim_registry["animated_doors"] = h_list
				building_ref.door_opened.connect(func() -> void: h_de["open_target"] = 1.0)
				building_ref.door_closed.connect(func() -> void: h_de["open_target"] = 0.0)
			# Striped cloth porch awning (terracotta & warm cream stripes) framed cleanly over the doorway
			var awn_c1 := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#C44B38") if preset == "player_house" else Color("#3A6898"), Vector3.ONE, 0.86, false)
			var awn_c2 := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#EAE0C8"), Vector3.ONE, 0.88, false)
			for ai in range(5):
				var ax: float = -0.48 + float(ai) * 0.24
				add_box(root, Vector3(0.235, 0.08, 0.62), Vector3(ax, 1.44, 1.82), awn_c1 if (ai % 2 == 0) else awn_c2, true, Vector3(16.0, 0.0, 0.0))
				add_box(root, Vector3(0.235, 0.14, 0.05), Vector3(ax, 1.29, 2.09), awn_c1 if (ai % 2 == 0) else awn_c2, false)
			# Swinging wrought-iron & carved wood Hanging Cottage Sign mounted on the solid stone wall trim
			# between the porch awning (+0.598) and the right windowpane (+0.98) — zero window overlap!
			var h_sign := make_swaying_prop_quad("res://assets/props/hanging_cottage_sign.png", Vector2(0.36, 0.29), Vector3(0.75, 1.18, 1.62), true, world_pos.x * 0.7, 0.022)
			h_sign.name = "HangingCottageSign"
			root.add_child(h_sign)

			# Lived-In Porch Clutter (Welcome Mat, Potted Ferns, Stacked Firewood, Copper Watering Can, Porch Lantern — all >= 1.5m clear of door path!)
			var mat_sp := Sprite3D.new()
			mat_sp.name = "PorchWelcomeMat"
			mat_sp.texture = load_pixel_tex("res://assets/props/porch_welcome_mat.png")
			mat_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			mat_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			mat_sp.alpha_scissor_threshold = 0.50
			mat_sp.shaded = true
			mat_sp.double_sided = true
			mat_sp.pixel_size = 1.08 / 48.0
			mat_sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			mat_sp.position = Vector3(0.0, 0.035, 1.98)
			root.add_child(mat_sp)

			# Flanking Potted Prehistoric Ferns tucked close to doorway jambs
			root.add_child(build_3d_potted_fern(Vector3(-0.74, 0.0, 1.74), 0.56))
			root.add_child(build_3d_potted_fern(Vector3(0.74, 0.0, 1.74), 0.56))

			# Stacked Split Oak Firewood tucked cleanly against the West porch wall
			var fw_sp := Sprite3D.new()
			fw_sp.name = "PorchFirewoodStack"
			fw_sp.texture = load_pixel_tex("res://assets/props/porch_firewood_stack.png")
			fw_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			fw_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			fw_sp.alpha_scissor_threshold = 0.50
			fw_sp.shaded = true
			fw_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			fw_sp.pixel_size = 0.82 / 40.0
			fw_sp.offset = Vector2(0.0, 16.0)
			fw_sp.position = Vector3(-1.46, 0.02, 1.76)
			root.add_child(fw_sp)

			# Vintage Copper Watering Can tucked beside the East flowerbox wall
			var wc_sp := Sprite3D.new()
			wc_sp.name = "PorchWateringCan"
			wc_sp.texture = load_pixel_tex("res://assets/props/porch_watering_can.png")
			wc_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			wc_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			wc_sp.alpha_scissor_threshold = 0.50
			wc_sp.shaded = true
			wc_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			wc_sp.pixel_size = 0.52 / 28.0
			wc_sp.offset = Vector2(0.0, 14.0)
			wc_sp.position = Vector3(1.52, 0.02, 1.80)
			root.add_child(wc_sp)

			# Warm brass wall porch lantern + soft ground-spill dusk OmniLight3D!
			var porch_lantern_glow := make_emissive_mat(Color("#FFC862"), 1.35)
			add_box(root, Vector3(0.14, 0.22, 0.14), Vector3(-0.62, 1.24, 1.66), porch_lantern_glow, false)
			add_box(root, Vector3(0.18, 0.05, 0.18), Vector3(-0.62, 1.36, 1.66), dark_oak)
			var house_lamp := add_omni_glow(root, Vector3(0.0, 1.22, 2.22), Color("#FFB95A"), 0.28, 5.2)
			dusk_ctrl.register_light(house_lamp, 1.65, 0.26, 0.06)
			# Crisp Sprite3D architectural seam accents (corner quoins, hanging eave vines & base grass tufts!)
			add_architectural_seam_accents(root, 4.32, 3.16, 2.38, true)
			title = "" # Keep cottage porches free of floating vector Label3D clutter!

	# No floating roof/facade Label3D overlays — buildings rely on diegetic entrance signposts & roof emblems.
	return root


static func _make_dark_doorway_opening_mat(glow_col: Color = Color("#FFD072")) -> StandardMaterial3D:
	var w := 32
	var h := 40
	var img_a := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var img_e := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ty := float(y) / float(h - 1)
		for x in range(w):
			var tx := absf((float(x) + 0.5) / float(w) - 0.5) * 2.0
			var edge_ao := clampf(1.0 - smoothstep(0.62, 1.0, tx) * 0.72, 0.22, 1.0)
			var floor_band := smoothstep(0.66, 0.98, ty)
			var col := Color(0.035, 0.032, 0.052).lerp(Color(0.14, 0.10, 0.085), smoothstep(0.18, 0.90, ty) * edge_ao)
			col = col.lerp(Color(0.38, 0.26, 0.15), floor_band * edge_ao)
			if x <= 1 or x >= w - 2 or y <= 2:
				col = Color(0.025, 0.022, 0.038)
			img_a.set_pixel(x, y, col)
			var ev := pow(floor_band, 1.30) * edge_ao * 0.90 + smoothstep(0.45, 0.85, ty) * (1.0 - tx * 0.8) * 0.14
			if x <= 1 or x >= w - 2 or y <= 3:
				ev = 0.0
			img_e.set_pixel(x, y, Color(ev, ev, ev, 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img_a)
	mat.albedo_color = Color.WHITE
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_texture = ImageTexture.create_from_image(img_e)
	mat.emission = glow_col
	mat.emission_energy_multiplier = 0.22
	mat.roughness = 0.96
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


static func build_epoch_citadel_horizon(world_pos: Vector3) -> Node3D:
	## Dramatic distant HD-2D silhouette of the Epoch Citadel towering across the northern sea/caldera
	## visible directly from Basalt Haven's North-East Scenic Overlook!
	var root := Node3D.new()
	root.name = "EpochCitadelSilhouette"
	root.position = world_pos
	var spire_dark := make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.16, 0.20, 0.30), Vector3(4.0, 4.0, 1.0), 0.92, true)
	var spire_mid := make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color(0.24, 0.28, 0.40), Vector3(3.0, 3.0, 1.0), 0.84, true)
	var amber_beacon := make_emissive_mat(Color(1.0, 0.66, 0.16), 1.85)
	var cyan_seam := make_emissive_mat(Color(0.14, 0.76, 0.94), 1.35)

	# Stepped volcanic island base + grand citadel bastions
	add_box(root, Vector3(13.5, 3.2, 5.5), Vector3(0.0, 1.6, 0.0), spire_dark, false)
	add_box(root, Vector3(9.6, 4.6, 4.2), Vector3(0.0, 4.8, 0.0), spire_mid, false)
	# Twin flanking storm-glass towers
	for sx in [-4.0, 4.0]:
		add_box(root, Vector3(1.85, 7.2, 1.85), Vector3(sx, 6.2, 0.2), spire_dark, false)
		add_box(root, Vector3(0.24, 5.4, 0.24), Vector3(sx, 6.6, 1.12), cyan_seam, false)
		add_box(root, Vector3(1.15, 1.4, 1.15), Vector3(sx, 10.4, 0.2), spire_mid, false)
	# Central Apex Observatory Spire + glowing Amber Summit Beacon!
	add_box(root, Vector3(3.2, 9.8, 3.0), Vector3(0.0, 8.0, 0.0), spire_dark, false)
	add_box(root, Vector3(1.9, 3.8, 1.9), Vector3(0.0, 14.2, 0.0), spire_mid, false)
	add_box(root, Vector3(0.55, 2.6, 0.55), Vector3(0.0, 16.8, 0.0), amber_beacon, false)
	add_box(root, Vector3(0.32, 7.6, 0.22), Vector3(0.0, 9.4, 1.54), amber_beacon, false)
	return root


static func build_3d_streetlamp(world_pos: Vector3) -> Node3D:
	## Crisp pixel-art Iron-and-Oak Amber Street Lantern Sprite3D cutout (zero raw BoxMesh cubes!).
	var root := Node3D.new()
	root.name = "HD2DStreetLantern"
	root.position = world_pos
	var body_tex := _get_street_lantern_tex(false)
	var glow_tex := _get_street_lantern_tex(true)

	var body_sp := make_cutout_sprite(body_tex, 2.52, Vector3.ZERO, false, true, true, 0.46)
	body_sp.name = "StreetLanternBody"
	root.add_child(body_sp)

	# Selective emissive amber glass pane overlay driven cleanly by DuskLightController!
	var glow_sp := Sprite3D.new()
	glow_sp.name = "StreetLanternGlow"
	glow_sp.texture = glow_tex
	glow_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glow_sp.shaded = false
	glow_sp.double_sided = true
	glow_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	glow_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	glow_sp.pixel_size = 2.52 / float(glow_tex.get_height())
	glow_sp.offset = Vector2(0.0, float(glow_tex.get_height()) * 0.46)
	glow_sp.position = Vector3(0.0, 0.0, 0.03)
	var warm_amber_glass := StandardMaterial3D.new()
	warm_amber_glass.albedo_texture = glow_tex
	warm_amber_glass.albedo_color = Color(1.0, 0.88, 0.48)
	warm_amber_glass.emission_enabled = true
	warm_amber_glass.emission_texture = glow_tex
	warm_amber_glass.emission = Color("#FFB84D")
	warm_amber_glass.emission_energy_multiplier = 0.30
	warm_amber_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	warm_amber_glass.alpha_scissor_threshold = 0.35
	warm_amber_glass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	warm_amber_glass.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	warm_amber_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_sp.material_override = warm_amber_glass
	root.add_child(glow_sp)

	# Grounded base grass seam accent & soft contact shadow
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(0), 0.32, Vector3(0.24, 0.0, 0.14), false, true, true, 0.40))
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(0.88, 0.66), 0.56)
	var lamp_omni := add_omni_glow(root, Vector3(0.0, 2.16, 0.0), Color("#FFB84D"), 0.0, 5.4)
	var lamp_dusk := DuskLightController.new()
	lamp_dusk.name = "DuskLightController"
	root.add_child(lamp_dusk)
	lamp_dusk.register_light(lamp_omni, 1.65, 0.0, 0.08)
	lamp_dusk.register_emissive_material(warm_amber_glass, 0.30, 1.55)
	return root


static func build_ruined_column(world_pos: Vector3, height_m: float = 2.8, broken_top: bool = true) -> Node3D:
	# Ancient carved basalt temple column (with optional broken angled top) for HD-2D Battle Arena ruins!
	var root := Node3D.new()
	root.position = world_pos
	var stone := make_pixel_mat("res://assets/tiles/bw2/ancient_basalt_arena.png", Color(0.84, 0.82, 0.88), Vector3(1.4, 2.2, 1.0), 0.86, true)
	var moss_cap := make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.86, 0.90, 0.84), Vector3(1.0, 1.0, 1.0), 0.90, true)
	add_box(root, Vector3(1.04, 0.34, 1.04), Vector3(0.0, 0.17, 0.0), stone)
	var shaft := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.36
	cm.bottom_radius = 0.42
	cm.height = height_m
	cm.radial_segments = 8
	shaft.mesh = cm
	shaft.position = Vector3(0.0, 0.34 + height_m * 0.5, 0.0)
	shaft.material_override = stone
	root.add_child(shaft)
	if broken_top:
		add_box(root, Vector3(0.68, 0.34, 0.62), Vector3(0.08, 0.32 + height_m, -0.04), moss_cap, true, Vector3(12.0, 18.0, -18.0))
	else:
		add_box(root, Vector3(1.08, 0.28, 1.08), Vector3(0.0, 0.44 + height_m, 0.0), moss_cap)
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(1.45, 1.10), 0.72)
	return root


static func build_spectator_bleacher(world_pos: Vector3, width_m: float = 4.2, rot_y_deg: float = 0.0) -> Node3D:
	# Prehistoric-meets-Stadium carved stone & timber spectator bleachers framing the PB Ranked Battle Arena!
	var root := Node3D.new()
	root.position = world_pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var stone := make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.66, 0.62, 0.58), Vector3(2.2, 1.2, 1.0), 0.88, true)
	var timber := make_interior_wood_mat(Color(0.54, 0.34, 0.18), Vector3(3.0, 1.0, 1.0))
	var canopy := make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", Color(0.92, 0.84, 0.78), Vector3(2.5, 1.0, 1.0), 0.72, true)
	for tier in range(3):
		var th: float = 0.42 * float(tier + 1)
		var tz: float = -float(tier) * 0.68
		add_box(root, Vector3(width_m, th, 0.64), Vector3(0.0, th * 0.5, tz), stone)
		add_box(root, Vector3(width_m + 0.08, 0.09, 0.50), Vector3(0.0, th + 0.05, tz + 0.04), timber)
	# Twin awning posts + sloped terracotta spectator awning
	for px in [-width_m * 0.44, width_m * 0.44]:
		add_box(root, Vector3(0.16, 2.35, 0.16), Vector3(px, 1.48, -1.55), timber)
	add_box(root, Vector3(width_m + 0.36, 0.16, 2.25), Vector3(0.0, 2.58, -0.82), canopy, true, Vector3(14.0, 0.0, 0.0))
	return root


static func build_3d_fern_or_tree(world_pos: Vector3, is_tall_tree: bool = false, scale_mult: float = 1.0) -> Node3D:
	if is_tall_tree:
		var style := "triassic_pine" if (int(round(world_pos.x + world_pos.z)) % 2 == 0) else "triassic_broadleaf"
		return HD2DTree.spawn_tree(style, world_pos, scale_mult, int(round(world_pos.x * 7.0 + world_pos.z * 11.0)))
	var root := Node3D.new()
	root.position = world_pos
	var fern_tex := load_pixel_tex("res://assets/tiles/bw2/bw2_fern_prop.png")
	if fern_tex != null:
		var sp := Sprite3D.new()
		sp.texture = fern_tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sp.shaded = true
		sp.double_sided = true
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.pixel_size = (1.12 * scale_mult) / maxf(1.0, float(fern_tex.get_height()))
		sp.offset = Vector2(0.0, float(fern_tex.get_height()) * 0.46)
		root.add_child(sp)
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(1.15 * scale_mult, 0.78 * scale_mult), 0.65)
	return root


static func build_3d_fence_segment(world_pos: Vector3, length_m: float = 1.6) -> Node3D:
	var root := Node3D.new()
	root.position = world_pos
	var warm_wood := make_interior_wood_mat(Color(0.68, 0.48, 0.28), Vector3(1.5, 1.0, 1.0))
	var dark_cap := make_interior_wood_mat(Color(0.36, 0.22, 0.12), Vector3.ONE)
	add_box(root, Vector3(length_m, 0.08, 0.07), Vector3(0.0, 0.22, 0.0), warm_wood)
	add_box(root, Vector3(length_m, 0.08, 0.07), Vector3(0.0, 0.48, 0.0), warm_wood)
	var posts: int = maxi(2, int(round(length_m / 0.42)) + 1)
	for i in range(posts):
		var px: float = lerpf(-length_m * 0.46, length_m * 0.46, float(i) / float(maxi(1, posts - 1)))
		add_box(root, Vector3(0.11, 0.64, 0.10), Vector3(px, 0.32, 0.0), warm_wood)
		add_box(root, Vector3(0.13, 0.07, 0.12), Vector3(px, 0.66, 0.0), dark_cap)
		# Dedicated dark semi-transparent contact shadow grounding each individual fence post!
		var post_sh := add_ground_shadow_decal(root, Vector3(px, 0.0, 0.12), Vector2(0.42, 0.34), 0.46)
		post_sh.name = "FencePostContactShadow_%d" % i
	# Soft pixel grass seam accents hiding the wooden post-to-grass joints!
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(0), 0.30, Vector3(-length_m * 0.36, 0.0, 0.08), false, true, true, 0.40))
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(1), 0.28, Vector3(length_m * 0.36, 0.0, 0.08), true, true, true, 0.40))
	var rail_sh := add_ground_shadow_decal(root, Vector3(0.0, 0.0, 0.14), Vector2(length_m * 1.04, 0.44), 0.38)
	rail_sh.name = "FenceRailContactShadow"
	return root


const _SIGN_FONT_3X5: Dictionary = {
	"A": ["010", "101", "111", "101", "101"],
	"B": ["110", "101", "110", "101", "110"],
	"C": ["011", "100", "100", "100", "011"],
	"D": ["110", "101", "101", "101", "110"],
	"E": ["111", "100", "110", "100", "111"],
	"F": ["111", "100", "110", "100", "100"],
	"G": ["011", "100", "101", "101", "011"],
	"H": ["101", "101", "111", "101", "101"],
	"I": ["111", "010", "010", "010", "111"],
	"J": ["001", "001", "001", "101", "010"],
	"K": ["101", "101", "110", "101", "101"],
	"L": ["100", "100", "100", "100", "111"],
	"M": ["101", "111", "101", "101", "101"],
	"N": ["110", "101", "101", "101", "101"],
	"O": ["010", "101", "101", "101", "010"],
	"P": ["110", "101", "110", "100", "100"],
	"Q": ["010", "101", "101", "111", "011"],
	"R": ["110", "101", "110", "101", "101"],
	"S": ["011", "100", "010", "001", "110"],
	"T": ["111", "010", "010", "010", "010"],
	"U": ["101", "101", "101", "101", "111"],
	"V": ["101", "101", "101", "101", "010"],
	"W": ["101", "101", "101", "111", "101"],
	"X": ["101", "101", "010", "101", "101"],
	"Y": ["101", "101", "010", "010", "010"],
	"Z": ["111", "001", "010", "100", "111"],
	"0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"],
	"2": ["110", "001", "010", "100", "111"],
	"3": ["110", "001", "010", "001", "110"],
	"4": ["101", "101", "111", "001", "001"],
	"5": ["111", "100", "110", "001", "110"],
	"6": ["011", "100", "111", "101", "111"],
	"7": ["111", "001", "010", "010", "010"],
	"8": ["111", "101", "111", "101", "111"],
	"9": ["111", "101", "111", "001", "110"],
	"-": ["000", "000", "111", "000", "000"],
	"!": ["010", "010", "010", "000", "010"],
	" ": ["000", "000", "000", "000", "000"],
}


static func _get_custom_signpost_tex(label_text: String, base_tex: Texture2D) -> Texture2D:
	## Stamps razor-sharp 3x5 nearest-neighbor pixel-art lettering onto a blank wooden signpost board
	## so every town, trial hall, mart, and landmark sign reads accurately (zero wrong-town or blank boards!).
	var clean := label_text.strip_edges().to_upper()
	if clean.is_empty() or base_tex == null:
		return base_tex
	if _signpost_tex_cache.has(clean):
		return _signpost_tex_cache[clean] as Texture2D
	var src_img := base_tex.get_image()
	if src_img == null:
		return base_tex
	var img := src_img.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var iw := img.get_width()
	var ih := img.get_height()
	# Detect the wooden signboard horizontal & vertical span on the upper 65% of the texture
	var board_top := ih
	var board_bot := 0
	var board_l := iw
	var board_r := 0
	for y in range(int(ih * 0.12), int(ih * 0.64)):
		var row_opaque := 0
		var rmin := iw
		var rmax := 0
		for x in range(iw):
			if img.get_pixel(x, y).a > 0.5:
				row_opaque += 1
				if x < rmin:
					rmin = x
				if x > rmax:
					rmax = x
		if row_opaque >= int(iw * 0.48):
			if y < board_top:
				board_top = y
			if y > board_bot:
				board_bot = y
			if rmin < board_l:
				board_l = rmin
			if rmax > board_r:
				board_r = rmax
	if board_bot <= board_top + 6:
		return base_tex
	# Split into up to 2 short pixel lines
	var words := clean.split(" ", false)
	var lines: Array[String] = []
	if words.size() >= 2 and clean.length() > 9:
		lines.append(words[0].substr(0, 10))
		lines.append(words[1].substr(0, 10))
	elif clean.length() > 10:
		lines.append(clean.substr(0, 10))
	else:
		lines.append(clean)
	var board_w := maxi(10, (board_r - board_l) - 6)
	var board_h := maxi(8, (board_bot - board_top) - 4)
	var max_chars := 1
	for ln in lines:
		max_chars = maxi(max_chars, ln.length())
	var px_scale := 1
	if (max_chars * 4 - 1) * 2 <= board_w and (lines.size() * 6 - 1) * 2 <= board_h:
		px_scale = 2
	var total_h := (lines.size() * 6 - 1) * px_scale
	var start_y := board_top + 2 + maxi(0, (board_h - total_h) / 2)
	var ink_col := Color("#F7E6B6")
	var shd_col := Color("#2B1A0D")
	for li in range(lines.size()):
		var ln := lines[li]
		var line_w := (ln.length() * 4 - 1) * px_scale
		var cur_x := board_l + 3 + maxi(0, (board_w - line_w) / 2)
		var cur_y := start_y + li * 6 * px_scale
		for ci in range(ln.length()):
			var ch := ln.substr(ci, 1)
			var glyph: Array = _SIGN_FONT_3X5.get(ch, _SIGN_FONT_3X5[" "]) as Array
			for gy in range(5):
				var row_s: String = str(glyph[gy])
				for gx in range(3):
					if row_s.substr(gx, 1) == "1":
						for sy in range(px_scale):
							for sx in range(px_scale):
								var px := cur_x + gx * px_scale + sx
								var py := cur_y + gy * px_scale + sy
								if px + 1 < iw and py + 1 < ih:
									img.set_pixel(px + 1, py + 1, shd_col)
								if px >= 0 and px < iw and py >= 0 and py < ih:
									img.set_pixel(px, py, ink_col)
			cur_x += 4 * px_scale
	var tex := ImageTexture.create_from_image(img)
	_signpost_tex_cache[clean] = tex
	return tex


static func build_3d_signpost(world_pos: Vector3, label_text: String = "") -> Node3D:
	## Handcrafted baked pixel-art Wooden Town / Route / Pier Signpost Sprite3D (ZERO sans-serif Label3D!).
	var root := Node3D.new()
	root.name = "HD2DWoodenSignpost"
	root.position = world_pos
	var clean := label_text.strip_edges().to_upper()
	var tex_path := HD2D_ARCH_DIR + "wooden_signpost_hd2d.png"
	var use_baked_custom := false
	if clean.contains("BASALT HAVEN") or clean == "BASALT":
		tex_path = HD2D_ARCH_DIR + "wooden_signpost_basalt_haven.png"
		use_baked_custom = true
	elif clean.contains("ROUTE"):
		tex_path = HD2D_ARCH_DIR + "wooden_signpost_route_1.png"
		use_baked_custom = true
	elif clean.contains("PIER") or clean.contains("FISH"):
		tex_path = HD2D_ARCH_DIR + "wooden_signpost_fishing_pier.png"
		use_baked_custom = true
	var sign_tex := load_pixel_tex(tex_path)
	if sign_tex == null:
		sign_tex = load_pixel_tex(HD2D_ARCH_DIR + "wooden_signpost_hd2d.png")
		use_baked_custom = false
	if sign_tex != null and not use_baked_custom and not clean.is_empty():
		sign_tex = _get_custom_signpost_tex(clean, sign_tex)
	if sign_tex != null:
		var sign_h := 1.58 if clean.contains("ROUTE") else 1.50
		var sp := make_cutout_sprite(sign_tex, sign_h, Vector3.ZERO, false, false, true, 0.48)
		sp.name = "SignpostSprite"
		root.add_child(sp)
	if clean.contains("ROUTE"):
		var fern_t := load_pixel_tex(HD2D_ARCH_DIR + "gate_triassic_fern.png")
		var fl_t := load_pixel_tex(HD2D_ARCH_DIR + "gate_wildflower_cluster.png")
		if fern_t != null:
			root.add_child(make_cutout_sprite(fern_t, 0.56, Vector3(0.46, 0.0, 0.16), false, true, true, 0.44))
			root.add_child(make_cutout_sprite(fern_t, 0.48, Vector3(-0.44, 0.0, -0.10), true, true, true, 0.44))
		if fl_t != null:
			root.add_child(make_cutout_sprite(fl_t, 0.44, Vector3(-0.34, 0.0, 0.22), false, true, true, 0.44))
			root.add_child(make_cutout_sprite(fl_t, 0.40, Vector3(0.32, 0.0, 0.26), true, true, true, 0.44))
	else:
		root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(2), 0.30, Vector3(0.24, 0.0, 0.14), false, true, true, 0.40))
	var sh_s := add_ground_shadow_decal(root, Vector3.ZERO, Vector2(0.98, 0.62), 0.66)
	var deep_s := load_pixel_tex("res://assets/props/starter_contact_shadow.png")
	if deep_s != null and sh_s.material_override is StandardMaterial3D:
		(sh_s.material_override as StandardMaterial3D).albedo_texture = deep_s
		(sh_s.material_override as StandardMaterial3D).render_priority = 2
	return root


static func build_3d_lore_tablet(world_pos: Vector3, era_key: String = "triassic") -> Node3D:
	## Handcrafted 3D Carved Ancient Amber Lore Tablet / Runestone Stele (TEXTURE_FILTER_NEAREST!)
	## Stepped basalt plinth + tapered carved obelisk + glowing era-colored carved rune inlays + bronze crown!
	var root := Node3D.new()
	root.name = "HD2DAncientLoreTablet"
	root.position = world_pos

	var glow_col := Color("#FFB83E")
	match era_key.strip_edges().to_lower():
		"marine", "reef", "tideglass":
			glow_col = Color("#5CE6FF")
		"volcanic", "caldera", "ashcradle":
			glow_col = Color("#FF6A34")
		"glacial", "frosthearth":
			glow_col = Color("#8CEEFF")
		"canopy", "cycad", "solar":
			glow_col = Color("#6CEB86")

	var basalt := make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#3E424E"), Vector3(1.8, 1.8, 1.0), 0.88, true)
	var basalt_dk := make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color("#282C36"), Vector3(1.6, 1.4, 1.0), 0.90, true)
	var bronze := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#BA8842"), Vector3.ONE, 0.44, true)
	bronze.metallic = 0.42
	var rune_mat := make_emissive_mat(glow_col, 1.65)

	# Stepped carved stone pedestal plinth
	add_box(root, Vector3(1.18, 0.20, 0.86), Vector3(0.0, 0.10, 0.0), basalt_dk, true)
	add_box(root, Vector3(0.96, 0.16, 0.68), Vector3(0.0, 0.28, 0.0), basalt, true)
	# Tapered carved basalt obelisk slab + bronze corner molding + peaked capstone
	add_box(root, Vector3(0.84, 1.28, 0.34), Vector3(0.0, 1.00, 0.0), basalt, true)
	add_box(root, Vector3(0.92, 0.10, 0.42), Vector3(0.0, 1.66, 0.0), bronze, true)
	add_box(root, Vector3(0.62, 0.20, 0.30), Vector3(0.0, 1.80, 0.0), basalt_dk, true)
	# Glowing Amber Accord Crest Diamond + 3 Horizontal Carved Rune Lines on front face!
	add_box(root, Vector3(0.24, 0.24, 0.06), Vector3(0.0, 1.38, 0.17), rune_mat, false, Vector3(0.0, 0.0, 45.0))
	for ry in [1.06, 0.88, 0.70]:
		var rw := 0.56 if ry > 0.80 else 0.40
		add_box(root, Vector3(rw, 0.055, 0.05), Vector3(0.0, ry, 0.17), rune_mat, false)
	# Flanking slim bronze tablet border pilasters
	for sx: float in [-0.42, 0.42]:
		add_box(root, Vector3(0.08, 1.30, 0.38), Vector3(sx, 1.00, 0.0), bronze, true)
	add_omni_glow(root, Vector3(0.0, 1.15, 0.55), glow_col, 0.68, 3.6)
	add_ground_shadow_decal(root, Vector3(0.0, 0.0, 0.06), Vector2(1.48, 1.04), 0.62)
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
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	var w_key := "proc_wood_%02x%02x%02x" % [int(base_col.r * 255.0), int(base_col.g * 255.0), int(base_col.b * 255.0)]
	var ntex := get_pixel_normal_map(tex, w_key, 2.8)
	if ntex != null:
		mat.normal_enabled = true
		mat.normal_texture = ntex
		mat.normal_scale = 0.80
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = 0.92
	mat.metallic = 0.0
	return mat


static func make_interior_plaster_mat(base_col: Color = Color(0.84, 0.79, 0.69)) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(32):
			var speckle := 0.97 + float(((x * 13 + y * 29) % 5)) * 0.012
			var c := base_col * speckle
			img.set_pixel(x, y, Color(clampf(c.r, 0.0, 1.0), clampf(c.g, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 1.0))
	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	var p_key := "proc_plaster_%02x%02x%02x" % [int(base_col.r * 255.0), int(base_col.g * 255.0), int(base_col.b * 255.0)]
	var ntex := get_pixel_normal_map(tex, p_key, 1.8)
	if ntex != null:
		mat.normal_enabled = true
		mat.normal_texture = ntex
		mat.normal_scale = 0.55
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = Vector3(3.0, 2.0, 1.0)
	mat.uv1_triplanar = true
	mat.roughness = 0.92
	mat.metallic = 0.0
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


static func make_framed_poster_mat(poster_path: String) -> StandardMaterial3D:
	## Loads a scene-specific 16-bit/32-bit pixel-art framed poster (TEXTURE_FILTER_NEAREST,
	## matte warm museum paper sheen with gentle readability — ZERO neon glare!).
	var cache_key := "poster_mat:" + poster_path
	if _mat_cache.has(cache_key):
		return _mat_cache[cache_key] as StandardMaterial3D
	var tex := load_pixel_tex(poster_path)
	if tex == null:
		return make_dino_poster_mat()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.14
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.88
	mat.metallic = 0.0
	_mat_cache[cache_key] = mat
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


static func make_floating_e_keycap_indicator() -> Sprite3D:
	## Crisp 20x20 pixel-art floating [E] keycap badge shown above nearby interactables in 3D HD-2D scenes.
	var key := "e_keycap_tex"
	var tex: ImageTexture = _tex_cache.get(key) as ImageTexture
	if tex == null:
		var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var ink := Color(0.05, 0.06, 0.10, 0.98)
		var rim := Color(0.98, 0.78, 0.24, 1.0)
		var rim_dk := Color(0.68, 0.46, 0.12, 1.0)
		var face := Color(0.10, 0.13, 0.20, 0.96)
		var face_hi := Color(0.16, 0.20, 0.30, 0.96)
		var glyph := Color(1.0, 0.97, 0.86, 1.0)
		# Rounded 16x16 keycap body + small bottom pointer chevron
		for y in range(1, 17):
			for x in range(2, 18):
				var corner := (x == 2 or x == 17) and (y == 1 or y == 16)
				if corner:
					continue
				if x == 2 or x == 17 or y == 1 or y == 16:
					img.set_pixel(x, y, ink)
				elif x == 3 or x == 16 or y == 2:
					img.set_pixel(x, y, rim)
				elif y == 15 or y == 14:
					img.set_pixel(x, y, rim_dk)
				elif y <= 4:
					img.set_pixel(x, y, face_hi)
				else:
					img.set_pixel(x, y, face)
		# Tiny bottom center pointer arrow toward the interactable object
		for px in [8, 9, 10, 11]:
			img.set_pixel(px, 17, rim)
		for px in [9, 10]:
			img.set_pixel(px, 18, ink)
		# Crisp 5x7 pixel-art bold letter 'E' centered at x=7..12, y=5..11
		var e_rows: Array[String] = [
			"11111",
			"11000",
			"11000",
			"11110",
			"11000",
			"11000",
			"11111",
		]
		for ry in range(7):
			for rx in range(5):
				if e_rows[ry][rx] == "1":
					img.set_pixel(7 + rx + 1, 5 + ry + 1, ink)
					img.set_pixel(7 + rx, 5 + ry, glyph)
		tex = ImageTexture.create_from_image(img)
		_tex_cache[key] = tex

	var sp := Sprite3D.new()
	sp.name = "FloatingInteractKeycap"
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.render_priority = 12
	sp.pixel_size = 0.028
	sp.visible = false
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sp


static func build_3d_wooden_pier(anchor_shore_pos: Vector3, length_m: float = 4.2, width_m: float = 2.15) -> Node3D:
	## Weathered cedar-and-iron fishing pier extending northward (-Z) from the shoreline over animated water!
	## Includes cross-planks, timber support pilings sunk into water, side guardrails, rope bollards & bait bucket.
	var root := Node3D.new()
	root.name = "WoodenFishingPier3D"
	root.position = anchor_shore_pos

	var cedar := make_interior_wood_mat(Color(0.56, 0.39, 0.24), Vector3(2.4, 1.0, 1.0))
	var cedar_alt := make_interior_wood_mat(Color(0.49, 0.33, 0.20), Vector3(2.4, 1.0, 1.0))
	var piling_dk := make_interior_wood_mat(Color(0.28, 0.19, 0.12), Vector3(1.0, 1.0, 1.0))
	var rope_mat := make_interior_wood_mat(Color(0.76, 0.65, 0.42), Vector3.ONE)
	var iron_mat := make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.24, 0.27, 0.33), Vector3.ONE, 0.65, true)

	# Heavy longitudinal timber stringers beneath the planks
	for sx in [-width_m * 0.38, width_m * 0.38]:
		add_box(root, Vector3(0.18, 0.18, length_m + 0.3), Vector3(sx, 0.08, -length_m * 0.5), piling_dk)

	# Individual weathered wooden cross-planks extending smoothly out over the water
	var plank_cnt := maxi(8, int(round(length_m / 0.36)))
	var step_z := length_m / float(plank_cnt)
	for pi in range(plank_cnt):
		var pz := -0.14 - (float(pi) + 0.5) * step_z
		var jitter_w := 0.04 if (pi % 3 == 0) else 0.0
		var pm_mat := cedar if (pi % 2 == 0) else cedar_alt
		add_box(root, Vector3(width_m + jitter_w, 0.11, step_z * 0.86), Vector3(0.0, 0.18, pz), pm_mat)

	# Sunken support pilings + sturdy wooden side railings along left & right edges (north tip stays open for fishing!)
	var half_w: float = width_m * 0.5 + 0.06
	var post_zs: Array[float] = [-0.25, -length_m * 0.34, -length_m * 0.68, -length_m + 0.10]
	for side_x: float in [-1.0, 1.0]:
		var rx: float = side_x * half_w
		for pz in post_zs:
			var post := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.11
			cyl.bottom_radius = 0.13
			cyl.height = 1.48
			cyl.radial_segments = 8
			post.mesh = cyl
			post.position = Vector3(rx, 0.18, pz)
			post.material_override = piling_dk
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(post)
			# Coiled hemp rope collar near post cap
			var ring := MeshInstance3D.new()
			var rc := CylinderMesh.new()
			rc.top_radius = 0.135
			rc.bottom_radius = 0.135
			rc.height = 0.11
			rc.radial_segments = 8
			ring.mesh = rc
			ring.position = Vector3(rx, 0.72, pz)
			ring.material_override = rope_mat
			root.add_child(ring)
			# Animated pixel-art water ripple ring around each submerged timber piling!
			if pz < -0.40:
				root.add_child(build_piling_ripple_ring(Vector3(rx, 0.028, pz), 0.78, rx * 0.9 + pz * 0.7))
		# Top & middle wooden guardrails running along both sides of the pier
		add_box(root, Vector3(0.09, 0.08, length_m - 0.18), Vector3(rx, 0.78, -length_m * 0.52), cedar)
		add_box(root, Vector3(0.07, 0.06, length_m - 0.18), Vector3(rx, 0.48, -length_m * 0.52), cedar_alt)

	# Crisp pixel-art bait bucket + coiled dock rope Sprite3D & wrought-iron harbor lantern Sprite3D (zero CylinderMesh/BoxMesh!)
	var bucket_sp := make_cutout_sprite(
		_get_pier_bucket_cutout_tex(),
		0.48,
		Vector3(-width_m * 0.34, 0.24, -length_m + 0.55),
		false,
		true,
		true,
		0.44
	)
	bucket_sp.name = "PierBaitBucketSprite"
	root.add_child(bucket_sp)

	var h_lan_body := make_cutout_sprite(
		_get_hanging_lantern_tex(false),
		0.56,
		Vector3(half_w, 0.90, -length_m + 0.10),
		false,
		true,
		true,
		0.44
	)
	h_lan_body.name = "PierHarborLantern"
	root.add_child(h_lan_body)
	var h_lan_glow_tex := _get_hanging_lantern_tex(true)
	var h_lan_glow := Sprite3D.new()
	h_lan_glow.texture = h_lan_glow_tex
	h_lan_glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	h_lan_glow.shaded = false
	h_lan_glow.double_sided = true
	h_lan_glow.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	h_lan_glow.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	h_lan_glow.pixel_size = 0.56 / float(h_lan_glow_tex.get_height())
	h_lan_glow.offset = Vector2(0.0, float(h_lan_glow_tex.get_height()) * 0.44)
	h_lan_glow.position = Vector3(half_w, 0.90, -length_m + 0.13)
	var h_lan_mat := StandardMaterial3D.new()
	h_lan_mat.albedo_texture = h_lan_glow_tex
	h_lan_mat.albedo_color = Color(1.0, 0.88, 0.46)
	h_lan_mat.emission_enabled = true
	h_lan_mat.emission_texture = h_lan_glow_tex
	h_lan_mat.emission = Color("#FFB84D")
	h_lan_mat.emission_energy_multiplier = 1.45
	h_lan_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	h_lan_mat.alpha_scissor_threshold = 0.35
	h_lan_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	h_lan_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	h_lan_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	h_lan_glow.material_override = h_lan_mat
	root.add_child(h_lan_glow)
	add_omni_glow(root, Vector3(half_w, 1.12, -length_m + 0.10), Color(1.0, 0.78, 0.36), 0.95, 4.2)

	# Shoreline mossy grass seam tufts where the pier timber abutment meets the bank!
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(0), 0.42, Vector3(-half_w - 0.18, 0.0, -0.04), false, true, true, 0.42))
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(2), 0.42, Vector3(half_w + 0.18, 0.0, -0.04), true, true, true, 0.42))
	return root


static func make_floating_glyph_bubble_3d(glyph: String = "?", accent: Color = Color(1.0, 0.80, 0.24)) -> Sprite3D:
	## Crisp 22x22 pixel-art speech/alert bubble ('?' for rod gift Angler, '!' for fishing bite trigger!).
	var key := "glyph_bubble_%s_%s" % [glyph, accent.to_html(false)]
	var tex: ImageTexture = _tex_cache.get(key) as ImageTexture
	if tex == null:
		var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var ink := Color(0.05, 0.06, 0.10, 0.98)
		var bg := Color(0.98, 0.96, 0.88, 0.98)
		var rim := accent
		for y in range(1, 18):
			for x in range(2, 20):
				var corner := (x == 2 or x == 19) and (y == 1 or y == 17)
				if corner:
					continue
				if x == 2 or x == 19 or y == 1 or y == 17:
					img.set_pixel(x, y, ink)
				elif x == 3 or x == 18 or y == 2 or y == 16:
					img.set_pixel(x, y, rim)
				else:
					img.set_pixel(x, y, bg)
		# Speech tail pointing down
		for px in [9, 10, 11, 12]:
			img.set_pixel(px, 18, ink)
		for px in [10, 11]:
			img.set_pixel(px, 19, ink)
			img.set_pixel(px, 18, bg)
		var rows: Array[String]
		var g_col := Color(0.10, 0.14, 0.24, 1.0)
		var ox := 8
		var oy := 5
		if glyph == "!":
			rows = [
				"..11.",
				"..11.",
				"..11.",
				"..11.",
				"..11.",
				".....",
				"..11.",
				"..11.",
			]
			g_col = Color(0.88, 0.14, 0.14, 1.0)
		elif glyph == "..." or glyph == "…":
			rows = [
				".........",
				".........",
				".11.11.11",
				".11.11.11",
			]
			g_col = Color(0.18, 0.22, 0.30, 1.0)
			ox = 6
			oy = 6
		elif glyph == "♥" or glyph == "heart":
			rows = [
				".11.11.",
				"1111111",
				"1111111",
				".11111.",
				"..111..",
				"...1...",
			]
			g_col = Color(0.92, 0.22, 0.38, 1.0)
			ox = 7
			oy = 6
		else:
			rows = [
				".111.",
				"1...1",
				"....1",
				"..11.",
				"..1..",
				".....",
				"..1..",
				"..1..",
			]
		for ry in range(rows.size()):
			for rx in range(rows[ry].length()):
				if rows[ry][rx] == "1":
					if ox + rx + 1 < 22 and oy + ry + 1 < 22:
						img.set_pixel(ox + rx + 1, oy + ry + 1, Color(0.0, 0.0, 0.0, 0.22))
					if ox + rx < 22 and oy + ry < 22:
						img.set_pixel(ox + rx, oy + ry, g_col)
		tex = ImageTexture.create_from_image(img)
		_tex_cache[key] = tex

	var sp := Sprite3D.new()
	sp.name = "FloatingBubble3D_" + glyph
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.render_priority = 13
	sp.pixel_size = 0.030
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sp


static func make_fishing_bobber_3d() -> Node3D:
	## Crisp red-and-white pixel-art Pokémon fishing bobber Sprite3D + expanding water ripple ring!
	var holder := Node3D.new()
	holder.name = "FishingBobber3D"
	var key := "fishing_bobber_tex"
	var tex: ImageTexture = _tex_cache.get(key) as ImageTexture
	if tex == null:
		var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var ink := Color(0.06, 0.07, 0.10, 1.0)
		var red := Color(0.92, 0.18, 0.18, 1.0)
		var red_hi := Color(1.0, 0.56, 0.52, 1.0)
		var wht := Color(0.97, 0.97, 0.96, 1.0)
		var wht_sh := Color(0.76, 0.80, 0.86, 1.0)
		# Antenna tip
		img.set_pixel(7, 1, red); img.set_pixel(8, 1, red)
		img.set_pixel(7, 2, ink); img.set_pixel(8, 2, ink)
		img.set_pixel(7, 3, wht); img.set_pixel(8, 3, wht)
		# Round red/white bobber body centered at (7.5, 9.0), radius 4.5
		for y in range(4, 15):
			for x in range(3, 13):
				var d := Vector2(float(x) - 7.5, float(y) - 9.0).length()
				if d <= 4.7 and d >= 3.8:
					img.set_pixel(x, y, ink)
				elif d < 3.8:
					if y < 9:
						img.set_pixel(x, y, red_hi if (x <= 6 and y <= 6) else red)
					elif y == 9:
						img.set_pixel(x, y, ink)
					else:
						img.set_pixel(x, y, wht_sh if y >= 12 else wht)
		tex = ImageTexture.create_from_image(img)
		_tex_cache[key] = tex

	var sp := Sprite3D.new()
	sp.name = "BobberSprite"
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.pixel_size = 0.034
	sp.position = Vector3(0.0, 0.24, 0.0)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(sp)

	# Expanding translucent foam ripple ring lying flat on the water surface
	var r_key := "water_ripple_ring_tex"
	var r_tex: ImageTexture = _tex_cache.get(r_key) as ImageTexture
	if r_tex == null:
		var rimg := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		rimg.fill(Color(0, 0, 0, 0))
		for y in range(32):
			for x in range(32):
				var d := Vector2(float(x) - 15.5, float(y) - 15.5).length()
				if absf(d - 12.5) <= 1.35:
					rimg.set_pixel(x, y, Color(0.92, 0.98, 1.0, 0.88))
				elif absf(d - 7.5) <= 0.95:
					rimg.set_pixel(x, y, Color(0.68, 0.94, 1.0, 0.56))
		r_tex = ImageTexture.create_from_image(rimg)
		_tex_cache[r_key] = r_tex

	var ripple := MeshInstance3D.new()
	ripple.name = "RippleRing"
	var qm := QuadMesh.new()
	qm.size = Vector2(1.1, 1.1)
	ripple.mesh = qm
	ripple.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ripple.position = Vector3(0.0, 0.06, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_texture = r_tex
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ripple.material_override = rmat
	ripple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(ripple)
	return holder


static func build_3d_berry_stall(world_pos: Vector3, rot_y_deg: float = 0.0) -> Node3D:
	## Handcrafted HD-2D Wooden Outdoor Berry & Sap Market Stall:
	## timber posts, striped canvas awning, woven pixel-art berry baskets, glowing amber honey jars,
	## hanging prehistoric herb bundles, and a warm amber lantern!
	var root := Node3D.new()
	root.name = "HD2DBerryMarketStall"
	root.position = world_pos
	root.rotation_degrees.y = rot_y_deg

	var wood_mat := make_interior_wood_mat(Color(0.60, 0.40, 0.22), Vector3(2.0, 2.0, 1.0))
	var wood_dk := make_interior_wood_mat(Color(0.38, 0.24, 0.13), Vector3(1.5, 1.5, 1.0))

	# Pixel-art shaded cloth awning texture (warm muted terracotta & weathered cream folds + scalloped valance!)
	var awn_tex: Texture2D = load_pixel_tex("res://assets/props/berry_stall_awning_hd2d.png")
	if awn_tex == null:
		var awn_key := "berry_stall_awning_tex"
		awn_tex = _tex_cache.get(awn_key) as ImageTexture
		if awn_tex == null:
			var aimg := Image.create(32, 16, false, Image.FORMAT_RGBA8)
			for y in range(16):
				for x in range(32):
					var stripe := int(x / 4) % 2 == 0
					var col := Color(0.68, 0.34, 0.20) if stripe else Color(0.84, 0.77, 0.64)
					if y >= 14:
						col = col.darkened(0.26)
					elif y == 0:
						col = col.lightened(0.08)
					aimg.set_pixel(x, y, col)
			awn_tex = ImageTexture.create_from_image(aimg)
			_tex_cache[awn_key] = awn_tex
	var awn_mat := StandardMaterial3D.new()
	awn_mat.albedo_texture = awn_tex
	awn_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	awn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	awn_mat.alpha_scissor_threshold = 0.45
	awn_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	awn_mat.roughness = 0.92
	var awn_ntex := get_pixel_normal_map(awn_tex, "berry_stall_awning_hd2d", 1.8)
	if awn_ntex != null:
		awn_mat.normal_enabled = true
		awn_mat.normal_texture = awn_ntex
		awn_mat.normal_scale = 0.55

	# Grounded shadow decal, raised timber shopkeeper duckboard & counter
	add_ground_shadow_decal(root, Vector3.ZERO, Vector2(3.15, 1.85), 0.52)
	add_box(root, Vector3(2.20, 0.28, 0.76), Vector3(0.0, 0.14, -0.32), wood_dk, true)
	add_box(root, Vector3(2.55, 0.74, 0.92), Vector3(0.0, 0.37, 0.16), wood_mat, true)
	add_box(root, Vector3(2.70, 0.09, 1.08), Vector3(0.0, 0.77, 0.16), wood_dk, true)

	# Raised 4 corner timber posts (2.56m tall!) + high crossbeam so Botanist Tala's face is 100% visible!
	for px in [-1.18, 1.18]:
		for pz in [-0.36, 0.56]:
			add_box(root, Vector3(0.13, 2.56, 0.13), Vector3(px, 1.28, pz), wood_dk, true)
	add_box(root, Vector3(2.60, 0.10, 0.12), Vector3(0.0, 2.48, 0.56), wood_dk, true)
	add_box(root, Vector3(2.60, 0.10, 0.12), Vector3(0.0, 2.66, -0.36), wood_dk, true)

	# Raised shaded pixel-art cloth awning (gentler 8 deg pitch & trim depth so center opening stays wide open!)
	var awning := MeshInstance3D.new()
	awning.name = "ShadedClothAwning"
	var aplane := PlaneMesh.new()
	aplane.size = Vector2(2.94, 1.44)
	awning.mesh = aplane
	awning.position = Vector3(0.0, 2.60, 0.12)
	awning.rotation_degrees = Vector3(8.5, 0.0, 0.0)
	awning.material_override = awn_mat
	awning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(awning)

	# 3 crisp pixel-art overflowing woven berry basket Sprite3D cutouts (ZERO SphereMesh balls!)
	var basket_specs: Array[Array] = [
		[-0.82, Color(0.24, 0.64, 0.98), Color(0.58, 0.84, 1.0)],
		[-0.24, Color(0.96, 0.42, 0.62), Color(1.0, 0.72, 0.82)],
		[0.34,  Color(0.98, 0.78, 0.20), Color(1.0, 0.92, 0.54)],
	]
	for bspec in basket_specs:
		var bx: float = float(bspec[0])
		var b_tex := _get_berry_basket_tex(bspec[1] as Color, bspec[2] as Color)
		var bsp := make_cutout_sprite(b_tex, 0.42, Vector3(bx, 0.82, 0.34), false, true, true, 0.46)
		bsp.name = "BerryBasketSprite"
		root.add_child(bsp)

	# Crisp pixel-art Sweet Amber-Honey & Spiced Honey Bait glass jar Sprite3D cutouts (ZERO CylinderMesh!)
	for jspec: Array in [
		[0.84, Color(0.98, 0.72, 0.16), Color(1.0, 0.88, 0.44), 0.38],
		[1.08, Color(0.96, 0.42, 0.12), Color(1.0, 0.68, 0.34), 0.34],
	]:
		var j_tex := _get_honey_jar_tex(jspec[1] as Color, jspec[2] as Color)
		var jsp := make_cutout_sprite(j_tex, float(jspec[3]), Vector3(float(jspec[0]), 0.82, 0.32), false, true, true, 0.46)
		jsp.name = "HoneyJarSprite"
		root.add_child(jsp)

	# Crisp pixel-art hanging dried prehistoric herb bundles tucked neatly near outer posts (center face sightline clear!)
	var herb_xs: Array[float] = [-0.94, 0.76]
	for hi in range(herb_xs.size()):
		var h_tex := _get_herb_bundle_tex(hi)
		var hsp := make_cutout_sprite(h_tex, 0.44, Vector3(herb_xs[hi], 2.44, 0.56), (hi % 2 == 1), true, true, -0.44)
		hsp.name = "HangingHerbBundle_%d" % hi
		root.add_child(hsp)

	# Warm glowing hanging wrought-iron stall lantern Sprite3D cutout (DuskLightController managed!)
	var sl_body := make_cutout_sprite(_get_hanging_lantern_tex(false), 0.50, Vector3(1.24, 2.40, 0.60), false, true, true, -0.44)
	sl_body.name = "StallHangingLantern"
	root.add_child(sl_body)
	var sl_glow_tex := _get_hanging_lantern_tex(true)
	var sl_glow := Sprite3D.new()
	sl_glow.texture = sl_glow_tex
	sl_glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sl_glow.shaded = false
	sl_glow.double_sided = true
	sl_glow.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sl_glow.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sl_glow.pixel_size = 0.50 / float(sl_glow_tex.get_height())
	sl_glow.offset = Vector2(0.0, float(sl_glow_tex.get_height()) * -0.44)
	sl_glow.position = Vector3(1.24, 2.40, 0.63)
	var lan_mat := StandardMaterial3D.new()
	lan_mat.albedo_texture = sl_glow_tex
	lan_mat.albedo_color = Color(1.0, 0.88, 0.46)
	lan_mat.emission_enabled = true
	lan_mat.emission_texture = sl_glow_tex
	lan_mat.emission = Color("#FFB84D")
	lan_mat.emission_energy_multiplier = 0.30
	lan_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lan_mat.alpha_scissor_threshold = 0.35
	lan_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lan_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	lan_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sl_glow.material_override = lan_mat
	root.add_child(sl_glow)

	# Base grass seam tufts tucking the wooden stall counter naturally into the turf
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(0), 0.38, Vector3(-1.30, 0.0, 0.64), false, true, true, 0.40))
	root.add_child(make_cutout_sprite(_get_seam_grass_tuft_tex(2), 0.36, Vector3(1.30, 0.0, 0.64), true, true, true, 0.40))
	var stall_lamp := add_omni_glow(root, Vector3(1.26, 1.64, 0.68), Color("#FFB84D"), 0.0, 4.8)
	var stall_dusk := DuskLightController.new()
	stall_dusk.name = "DuskLightController"
	root.add_child(stall_dusk)
	stall_dusk.register_light(stall_lamp, 1.55, 0.0, 0.07)
	stall_dusk.register_emissive_material(lan_mat, 0.30, 1.55)
	return root


static func build_chimney_smoke_gpu(world_pos: Vector3, scale_mult: float = 1.0, is_cooking_steam: bool = false) -> GPUParticles3D:
	## Soft rising pixel-art chimney smoke or kitchen simmering pot steam (GPUParticles3D).
	var gpu := GPUParticles3D.new()
	gpu.name = "CookingSteamGPU" if is_cooking_steam else "ChimneySmokeGPU"
	gpu.position = world_pos
	gpu.amount = 10 if is_cooking_steam else 14
	gpu.lifetime = 1.8 if is_cooking_steam else 3.2
	gpu.preprocess = 1.6
	gpu.emitting = true
	gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.14, 0.04, 0.14) * scale_mult
	pm.direction = Vector3(0.18 if not is_cooking_steam else 0.04, 1.0, -0.06)
	pm.spread = 16.0 if not is_cooking_steam else 10.0
	pm.gravity = Vector3(0.16 if not is_cooking_steam else 0.0, 0.12, -0.04)
	pm.initial_velocity_min = (0.32 if is_cooking_steam else 0.58) * scale_mult
	pm.initial_velocity_max = (0.54 if is_cooking_steam else 0.92) * scale_mult
	pm.scale_min = (0.65 if is_cooking_steam else 0.72) * scale_mult
	pm.scale_max = (1.15 if is_cooking_steam else 1.55) * scale_mult

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	if is_cooking_steam:
		grad.colors = PackedColorArray([
			Color(1.0, 0.97, 0.90, 0.0),
			Color(1.0, 0.96, 0.88, 0.62),
			Color(0.98, 0.95, 0.88, 0.36),
			Color(0.96, 0.94, 0.90, 0.0),
		])
	else:
		grad.colors = PackedColorArray([
			Color(0.96, 0.93, 0.88, 0.0),
			Color(0.95, 0.92, 0.86, 0.76),
			Color(0.90, 0.88, 0.84, 0.42),
			Color(0.88, 0.86, 0.84, 0.0),
		])
	var ctex := GradientTexture1D.new()
	ctex.gradient = grad
	pm.color_ramp = ctex
	gpu.process_material = pm

	var qm := QuadMesh.new()
	var puff_sz: float = (0.32 if is_cooking_steam else 0.68) * scale_mult
	qm.size = Vector2(puff_sz, puff_sz)
	var qmat := StandardMaterial3D.new()
	var puff_tex := load_pixel_tex("res://assets/props/chimney_smoke_puff.png")
	if puff_tex != null:
		qmat.albedo_texture = puff_tex
	qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.vertex_color_use_as_albedo = true
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.no_depth_test = false
	qm.material = qmat
	gpu.draw_pass_1 = qm
	return gpu


static func make_swaying_prop_quad(
	tex_path: String,
	size_m: Vector2,
	world_pos: Vector3,
	anchor_top: bool = false,
	phase: float = 0.0,
	sway_amp: float = 0.028
) -> MeshInstance3D:
	## Crisp TEXTURE_FILTER_NEAREST swaying quad (window flowerboxes, hanging cottage signs, banners).
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size_m
	mi.mesh = qm
	mi.position = world_pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var tex := load_pixel_tex(tex_path)
	if ResourceLoader.exists("res://assets/shaders/sway_prop_hd2d.gdshader"):
		var sh := ResourceLoader.load("res://assets/shaders/sway_prop_hd2d.gdshader") as Shader
		if sh != null:
			var smat := ShaderMaterial.new()
			smat.shader = sh
			if tex != null:
				smat.set_shader_parameter("albedo_tex", tex)
			smat.set_shader_parameter("anchor_top", anchor_top)
			smat.set_shader_parameter("sway_phase", phase)
			smat.set_shader_parameter("sway_amplitude", sway_amp)
			smat.set_shader_parameter("sway_speed", 1.85)
			mi.material_override = smat
			return mi
	var fb_mat := StandardMaterial3D.new()
	if tex != null:
		fb_mat.albedo_texture = tex
	fb_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fb_mat.alpha_scissor_threshold = 0.45
	fb_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fb_mat.roughness = 0.88
	mi.material_override = fb_mat
	return mi
