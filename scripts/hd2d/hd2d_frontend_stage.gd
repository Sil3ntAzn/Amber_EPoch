class_name HD2DFrontendStage
extends Node3D

## Live 3D HD-2D Front-End Stage for Title Screen ("title") and Opening Cinematic ("cinematic").
## - "title" mode: Crisp golden-hour sunset basalt cliff overlook facing the distant smoking
##   Kindle Isles Volcano and shimmering amber-lit sea, framed by swaying pixel-art cycads,
##   glowing amber crystal outcrops, tall grass, wind-blown golden embers/dust motes, and
##   featured creatures (Kindlony, Finnyx & Cycylo, or the player's lead party partner) idling
##   happily on the cliff edge. Features far-only DoF so the foreground stays razor-sharp, plus
##   smooth 0.35s Stage 1 <-> Stage 2 camera framing.
## - "cinematic" mode: 3-beat volcanic monoliths, dashing starter ridge, and Legendary Fossil reveal.

const GROUNDED_AMBER_CRYSTAL_TEX_PATH: String = "res://assets/props/grounded_amber_crystal_cluster.png"
const STARTER_CONTACT_SHADOW_TEX_PATH: String = "res://assets/props/starter_contact_shadow.png"
const TITLE_SUNSET_PANORAMA_TEX_PATH: String = "res://assets/ui/cinematic/kindle_dusk.png"
const TITLE_WATERFALL_STRIP_TEX_PATH: String = "res://assets/ui/title_vista/title_waterfall_strip.png"
const TITLE_PTEROSAUR_SHEET_TEX_PATH: String = "res://assets/ui/title_vista/title_pterosaur_sheet.png"
const WATERFALL_SCROLL_SHADER_PATH: String = "res://shaders/vfx/pixel_waterfall_scroll.gdshader"

var stage_mode: String = "title" # "title" | "cinematic"
var external_camera_control: bool = false
var camera: Camera3D = null
var world_env: WorldEnvironment = null
var cam_attributes: CameraAttributesPractical = null

# Cinematic-mode references
var _legendary_sprite: Sprite3D = null
var _holo_ring_outer: MeshInstance3D = null
var _holo_ring_inner: MeshInstance3D = null
var _altar_light: OmniLight3D = null
var _ember_gpu: GPUParticles3D = null
var _starters_root: Node3D = null
var _starter_nodes: Array[Sprite3D] = []
var _cinematic_volcano_smoke: GPUParticles3D = null
var _cinematic_caldera_light: OmniLight3D = null
var _cinematic_lantern_lights: Array[OmniLight3D] = []
var _cinematic_beat_elapsed: float = 0.0
var _cinematic_override_progress: float = -1.0

# Title-mode sunset diorama references
var _featured_root: Node3D = null
var _featured_entries: Array[Dictionary] = []
var _featured_ids: Array[String] = []
var _volcano_smoke_gpu: GPUParticles3D = null
var _volcano_glow_light: OmniLight3D = null
var _dust_motes_gpu: GPUParticles3D = null
var _cliff_amber_lights: Array[OmniLight3D] = []
var _harbor_lantern_lights: Array[OmniLight3D] = []
var _soaring_legendary: Sprite3D = null
var _soaring_legendary_center: Vector3 = Vector3(3.8, 6.2, -23.0)
var _soaring_pterosaurs: Array[Dictionary] = []
var _ridge_crystal_glints: Array[Sprite3D] = []
var _panorama_crater_glow: Sprite3D = null

var _elapsed: float = 0.0
var _cinematic_beat: int = 1
var _cableway: Node3D
var _menu_stage_active: bool = false
var _menu_pan_weight: float = 0.0
var _menu_pan_tween: Tween = null
var _shake_amp: float = 0.0
var _roar_flash_t: float = 0.0


func setup_stage(mode: String = "title") -> void:
	stage_mode = mode
	if mode == "title":
		_build_title_sunset_environment()
		_build_title_sunset_diorama()
		_build_title_atmosphere_particles()
		set_featured_creatures(["kindlony", "finnyx", "cycylo"])

		camera = Camera3D.new()
		camera.name = "HD2DFrontendCamera"
		camera.fov = 34.0
		camera.position = Vector3(0.0, 2.00, 8.80)
		add_child(camera)
		camera.look_at(Vector3(0.0, 0.90, -8.0), Vector3.UP)
		camera.make_current()
	else:
		_build_cinematic_environment()
		_build_volcanic_vista()
		_cableway = preload("res://scripts/hd2d/saltwind_line.gd").new()
		add_child(_cableway)
		_cableway.visible = false
		_build_monoliths_and_altar()
		_build_legendary_centerpiece()
		_build_gpu_embers()
		_build_ridge_starters()

		camera = Camera3D.new()
		camera.name = "HD2DFrontendCamera"
		camera.fov = 34.0
		camera.position = Vector3(-9.5, 6.4, 15.5)
		add_child(camera)
		camera.look_at(Vector3(0.0, 2.2, 0.0), Vector3.UP)
		camera.make_current()
	if PixelArtEnforcer != null:
		PixelArtEnforcer.attach_gen5_pixel_outline_pass(self)


func _exit_tree() -> void:
	if _menu_pan_tween != null and _menu_pan_tween.is_valid():
		_menu_pan_tween.kill()
		_menu_pan_tween = null


func set_cinematic_beat(beat_idx: int) -> void:
	_cinematic_beat = beat_idx
	if _cableway:
		_cableway.visible = beat_idx == 2
	_cinematic_beat_elapsed = 0.0
	_cinematic_override_progress = -1.0
	if is_instance_valid(_starters_root):
		_starters_root.visible = false
	# Keep 3D _legendary_sprite hidden in cinematic mode so Beat 3's crisp 2D Apex silhouette & eye-flare never double-ghosts!
	if is_instance_valid(_legendary_sprite):
		_legendary_sprite.visible = false
	if is_instance_valid(_holo_ring_outer):
		_holo_ring_outer.visible = (beat_idx >= 3)
	if is_instance_valid(_holo_ring_inner):
		_holo_ring_inner.visible = (beat_idx >= 3)
	if beat_idx == 3:
		trigger_legendary_roar()


func set_cinematic_showcase(beat_idx: int, progress_01: float) -> void:
	set_cinematic_beat(beat_idx)
	_cinematic_override_progress = clampf(progress_01, 0.0, 1.0)
	_apply_cinematic_camera(Vector3.ZERO)


func trigger_legendary_roar(shake_override: float = 0.32) -> void:
	_roar_flash_t = 0.78
	_shake_amp = maxf(_shake_amp, shake_override)


func set_menu_stage_active(active: bool, immediate: bool = false) -> void:
	## Smoothly eases the HD-2D camera so the cliff creatures & smoking volcano frame
	## cleanly in the unobstructed right 55% of the viewport when Stage 2 menu opens.
	## Keeps foreground cliff, cycads, and creatures 100% razor-sharp (no foreground blur).
	_menu_stage_active = active
	if _menu_pan_tween != null and _menu_pan_tween.is_valid():
		_menu_pan_tween.kill()
		_menu_pan_tween = null
	var target_w: float = 1.0 if active else 0.0
	if immediate or not is_inside_tree():
		_menu_pan_weight = target_w
		return
	_menu_pan_tween = create_tween()
	_menu_pan_tween.tween_property(self, "_menu_pan_weight", target_w, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func set_menu_blur(active: bool) -> void:
	## Legacy compatibility alias — smoothly shifts camera framing without muddying foreground focus.
	set_menu_stage_active(active, false)


func get_featured_creature_ids() -> Array[String]:
	return _featured_ids.duplicate()


func set_featured_creatures(species_ids: Array[String]) -> void:
	## Places either the 3 iconic starters (no save) or the player's lead party partner(s)
	## idling happily on the sunlit basalt cliff edge with grounded shadows and crisp pixels.
	if stage_mode != "title":
		return
	var clean_ids: Array[String] = []
	for sid: String in species_ids:
		var s := sid.strip_edges().to_lower()
		if not s.is_empty():
			clean_ids.append(s)
	if clean_ids.is_empty():
		clean_ids = ["kindlony", "finnyx", "cycylo"]
	if clean_ids == _featured_ids and is_instance_valid(_featured_root) and not _featured_entries.is_empty():
		return
	_featured_ids = clean_ids

	if not is_instance_valid(_featured_root):
		_featured_root = Node3D.new()
		_featured_root.name = "CliffFeaturedCreatures"
		add_child(_featured_root)
	else:
		for ch in _featured_root.get_children():
			ch.queue_free()
	_featured_entries.clear()

	# Layout coordinates tuned so creatures sit organically on the lush foreground basalt cliff ledge,
	# balancing the distant smoking volcano (right-center) and framing cleanly above PRESS [ENTER] OR [E]!
	var slots: Array[Dictionary] = []
	if clean_ids.size() == 1:
		slots = [
			{"pos": Vector3(-0.35, 0.02, 0.62), "height": 1.54, "flip": false, "phase": 0.0, "shadow": Vector2(1.44, 0.84)},
		]
	elif clean_ids.size() == 2:
		slots = [
			{"pos": Vector3(-1.05, 0.02, 0.46), "height": 1.56, "flip": false, "phase": 0.0, "shadow": Vector2(1.42, 0.84)},
			{"pos": Vector3(0.78, 0.02, 0.14), "height": 1.48, "flip": true, "phase": 1.85, "shadow": Vector2(1.34, 0.80)},
		]
	else:
		slots = [
			{"pos": Vector3(-1.62, 0.02, 0.42), "height": 1.44, "flip": false, "phase": 0.0, "shadow": Vector2(1.36, 0.82)},
			{"pos": Vector3(-0.18, 0.02, 0.02), "height": 1.54, "flip": false, "phase": 1.7, "shadow": Vector2(1.44, 0.86)},
			{"pos": Vector3(1.34, 0.02, 0.36), "height": 1.46, "flip": true, "phase": 3.3, "shadow": Vector2(1.36, 0.82)},
		]

	for i in range(mini(clean_ids.size(), slots.size())):
		var sid: String = clean_ids[i]
		var slot: Dictionary = slots[i]
		var tex: Texture2D = _load_creature_cutout(sid)
		if tex == null:
			continue
		var world_pos: Vector3 = slot["pos"] as Vector3
		var target_h: float = float(slot["height"])
		var do_flip: bool = bool(slot["flip"])
		var phase: float = float(slot["phase"])
		var sh_sz: Vector2 = slot["shadow"] as Vector2

		var sp := Sprite3D.new()
		sp.name = "FeaturedCreature_%s_%d" % [sid, i]
		sp.texture = tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.alpha_scissor_threshold = 0.50
		sp.shaded = false
		sp.modulate = Color(1.04, 1.01, 0.96, 1.0)
		sp.double_sided = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.flip_h = do_flip
		var tex_h := maxf(1.0, float(tex.get_height()))
		sp.pixel_size = target_h / tex_h
		sp.offset = Vector2(0.0, tex_h * 0.48)
		sp.position = world_pos
		_featured_root.add_child(sp)

		var sh_decal := _create_starter_contact_shadow(_featured_root, world_pos, sh_sz, sid, i)
		_featured_entries.append({
			"sprite": sp,
			"shadow": sh_decal,
			"shadow_base_alpha": 0.92,
			"base_pos": world_pos,
			"phase": phase,
			"species_id": sid,
		})


static func _create_starter_contact_shadow(
	parent: Node3D,
	world_pos: Vector3,
	sz: Vector2,
	species_id: String,
	idx: int
) -> MeshInstance3D:
	## Soft, unmistakable dark contact shadow ellipse directly beneath each cliff creature
	## so Kindlony, Finnyx, Cycylo (and lead partners) sit firmly grounded on the grass ridge.
	var mi := MeshInstance3D.new()
	mi.name = "StarterContactShadow_%s_%d" % [species_id, idx]
	var qm := QuadMesh.new()
	qm.size = sz
	mi.mesh = qm
	mi.position = Vector3(world_pos.x, world_pos.y + 0.032, world_pos.z + 0.08)
	mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)

	var smat := StandardMaterial3D.new()
	var stex: Texture2D = null
	if ResourceLoader.exists(STARTER_CONTACT_SHADOW_TEX_PATH):
		stex = ResourceLoader.load(STARTER_CONTACT_SHADOW_TEX_PATH) as Texture2D
	if stex == null:
		stex = HD2DEnvironment.load_pixel_tex("res://assets/props/ground_shadow_decal.png")
	if stex != null:
		smat.albedo_texture = stex
		smat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	else:
		smat.albedo_color = Color(0.03, 0.04, 0.06, 0.84)
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smat.render_priority = 2
	mi.material_override = smat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _load_creature_cutout(species_id: String) -> Texture2D:
	var cutout_path := "res://assets/sprites/cutouts/%s.png" % species_id
	if ResourceLoader.exists(cutout_path):
		var t := ResourceLoader.load(cutout_path) as Texture2D
		if t != null:
			return t
	var atlas_tex := BW2SpriteAtlas.get_species_texture(species_id)
	if atlas_tex != null:
		return atlas_tex
	return BW2SpriteAtlas.get_species_texture("kindlony")


# ==============================================================================
# TITLE SCREEN MODE — LIVING GOLDEN-HOUR HD-2D SUNSET BASALT CLIFF DIORAMA
# ==============================================================================

func _build_title_sunset_environment() -> void:
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02

	# Warm Octopath × BW2 golden-hour color grading: vivid sunset sky + crisp grounded foreground
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.00
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.06

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.08, 0.11, 0.28)
	sky_mat.sky_horizon_color = Color(0.98, 0.54, 0.20)
	sky_mat.sky_curve = 0.085
	sky_mat.ground_bottom_color = Color(0.06, 0.08, 0.14)
	sky_mat.ground_horizon_color = Color(0.58, 0.32, 0.18)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.14
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.40, 0.56)
	env.ambient_light_energy = 0.52

	env.ssao_enabled = true
	env.ssao_radius = 0.80
	env.ssao_intensity = 1.48
	env.ssao_detail = 0.70

	# Restrained ACES bloom so crystals stay faceted golden-amber without blowing out or softening pixels
	env.glow_enabled = true
	env.glow_intensity = 0.16
	env.glow_strength = 0.48
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.45
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Zero atmospheric fog soup & ZERO blurry Depth of Field across every layer!
	env.fog_enabled = false

	cam_attributes = CameraAttributesPractical.new()
	cam_attributes.dof_blur_near_enabled = false
	cam_attributes.dof_blur_far_enabled = false
	cam_attributes.dof_blur_amount = 0.0

	world_env = WorldEnvironment.new()
	world_env.name = "HD2DTitleSunsetEnv"
	world_env.environment = env
	world_env.camera_attributes = cam_attributes
	add_child(world_env)

	# Low golden-hour key sunlight casting crisp diagonal raking shadows across the cliff & creatures
	var sun := DirectionalLight3D.new()
	sun.name = "GoldenHourKeySun"
	sun.light_color = Color(1.0, 0.80, 0.48)
	sun.light_energy = 1.72
	sun.rotation_degrees = Vector3(-16.0, -24.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.85
	sun.shadow_blur = 1.45
	add_child(sun)

	# Gentle warm sky fill from the front-right so pixel-art Sprite3D fronts stay bright & readable
	var fill := DirectionalLight3D.new()
	fill.name = "SunsetWarmBounceFill"
	fill.light_color = Color(1.0, 0.86, 0.68)
	fill.light_energy = 0.52
	fill.rotation_degrees = Vector3(-32.0, 148.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)


func _build_title_sunset_diorama() -> void:
	var diorama_root := Node3D.new()
	diorama_root.name = "GoldenHourCliffDiorama"
	add_child(diorama_root)

	# World-space triplanar pixel materials (unified texel density, crisp NEAREST filtering)
	var grass_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/lush_grass_hd2d.png",
		Color(0.46, 0.56, 0.38),
		Vector3(0.45, 0.45, 0.45),
		0.94,
		true,
		Color.BLACK,
		0.0,
		true,
		0.72
	)
	grass_mat.uv1_world_triplanar = true
	grass_mat.uv1_triplanar_sharpness = 8.0

	var basalt_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png",
		Color(0.38, 0.34, 0.38),
		Vector3(0.42, 0.42, 0.42),
		0.94,
		true,
		Color.BLACK,
		0.0,
		true,
		1.05
	)
	basalt_mat.uv1_world_triplanar = true
	basalt_mat.uv1_triplanar_sharpness = 8.0

	var far_volcano_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png",
		Color(0.28, 0.22, 0.30),
		Vector3(0.18, 0.18, 0.18),
		0.96,
		true,
		Color.BLACK,
		0.0,
		true,
		0.65
	)
	far_volcano_mat.uv1_world_triplanar = true

	var far_ridge_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png",
		Color(0.32, 0.25, 0.33),
		Vector3(0.22, 0.22, 0.22),
		0.95,
		true,
		Color.BLACK,
		0.0,
		false,
		0.4
	)
	far_ridge_mat.uv1_world_triplanar = true

	var lava_mat := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.48, 0.14), 2.8)

	# 1. MULTI-LAYER ZERO-BLUR PARALLAX SUNSET VISTA BACKDROP
	# Far Layer: Crisp 16-bit pixel-art Sunset Volcano & Terraced Waterfall Cliffs Panorama (zero DOF!)
	# Mid Layer: Twin animated scrolling waterfalls + splash mist + glowing amber ridge crystal halos
	# Sky Layer: Animated soaring pterosaur silhouettes + rising volcano smoke plume
	_build_parallax_sunset_vista_layers(diorama_root)

	# 2. FOREGROUND ORGANIC BASALT CLIFF OVERLOOK (SEAMLESS MEADOW PROMONTORY — ZERO BLOCKY STEPS!)
	# Seamless lush grass meadow plane extending smoothly beneath the camera with zero straight horizontal steps!
	var fg_meadow := MeshInstance3D.new()
	fg_meadow.name = "OrganicForegroundMeadow"
	var fg_pm := PlaneMesh.new()
	fg_pm.size = Vector2(20.0, 10.6)
	fg_meadow.mesh = fg_pm
	fg_meadow.position = Vector3(0.0, 0.0, 5.42)
	fg_meadow.material_override = grass_mat
	fg_meadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	diorama_root.add_child(fg_meadow)

	# Natural asymmetric mossy stepping stones tucked gently into the foreground grass
	for st_spec in [
		[Vector3(-2.15, 0.014, 1.62), 0.72, false],
		[Vector3(1.68, 0.014, 1.88), 0.64, true],
	]:
		diorama_root.add_child(HD2DEnvironment.build_mossy_stepping_stone(st_spec[0] as Vector3, float(st_spec[1]), bool(st_spec[2]), false))

	# Recessed natural basalt cliff skirts below the grass rim (has_moss_top=false so zero checkered bar protrudes!)
	diorama_root.add_child(BasaltCliffCluster.spawn_cluster(Vector3(0.0, -3.52, -0.05), 11.4, 3.25, 1.6, "north", 11, false, true, Color(0.32, 0.28, 0.34)))
	diorama_root.add_child(BasaltCliffCluster.spawn_cluster(Vector3(6.2, -3.42, -0.05), 5.2, 3.35, 1.6, "north", 23, false, true, Color(0.30, 0.26, 0.33)))
	diorama_root.add_child(BasaltCliffCluster.spawn_cluster(Vector3(-6.2, -3.42, -0.05), 5.2, 3.35, 1.6, "north", 37, false, true, Color(0.30, 0.26, 0.33)))

	# Sculpted organic hexagonal basalt crag shoulders framing the far outer foreground corners (zero box steps!)
	diorama_root.add_child(HD2DEnvironment.build_hex_basalt_cluster(Vector3(-4.55, -0.08, 0.28), 0.96, false))
	diorama_root.add_child(HD2DEnvironment.build_hex_basalt_cluster(Vector3(4.65, -0.06, 0.24), 1.00, false))
	diorama_root.add_child(HD2DEnvironment.build_hex_basalt_cluster(Vector3(-5.95, 0.04, 1.35), 1.18, false))
	diorama_root.add_child(HD2DEnvironment.build_hex_basalt_cluster(Vector3(6.05, 0.04, 1.30), 1.18, false))

	# 3. SWAYING PREHISTORIC CYCAD PALMS (FRAMING FAR OUTER CORNERS ONLY — ZERO WATERFALL OCCLUSION!)
	diorama_root.add_child(HD2DTree.spawn_tree("cycad_palm", Vector3(-6.95, 0.14, 1.65), 0.96, 101, Color(0.96, 0.90, 0.86), true))
	diorama_root.add_child(HD2DTree.spawn_tree("cycad_palm", Vector3(7.05, 0.14, 1.55), 0.96, 404, Color(0.98, 0.92, 0.88), true))

	# 4. GROUNDED PIXEL-ART AMBER CRYSTAL CLUSTERS NESTLED IN FOREGROUND BASALT ROCKS
	var crystal_positions: Array[Array] = [
		[Vector3(-3.55, 0.02, 1.15), 0.92, true],
		[Vector3(3.35, 0.02, 0.65), 1.02, true],
	]
	for cidx in range(crystal_positions.size()):
		var cspec: Array = crystal_positions[cidx]
		var cpos: Vector3 = cspec[0] as Vector3
		var csc: float = float(cspec[1])
		var clit: bool = bool(cspec[2])
		var outcrop := _build_grounded_amber_crystal_outcrop(cpos, csc, clit, cidx)
		diorama_root.add_child(outcrop)

	# Swaying cliff-edge tall grass & prehistoric fern tufts breaking up the cliff silhouette organically!
	_build_cliff_swaying_grass(diorama_root)


func _build_grounded_amber_crystal_outcrop(
	pos: Vector3,
	scale_f: float,
	emit_light: bool,
	idx: int
) -> Node3D:
	## Grounded pixel-art Glowing Amber Crystal Cluster nestled firmly inside a basalt rock cradle,
	## paired with a soft warm OmniLight3D and gentle localized rising ember motes.
	var root := Node3D.new()
	root.name = "HD2DGroundedAmberCrystal_%d" % idx
	root.position = pos

	var tex: Texture2D = null
	if ResourceLoader.exists(GROUNDED_AMBER_CRYSTAL_TEX_PATH):
		tex = ResourceLoader.load(GROUNDED_AMBER_CRYSTAL_TEX_PATH) as Texture2D

	var sp := Sprite3D.new()
	sp.name = "AmberCrystalSprite"
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.50
	sp.shaded = true
	sp.double_sided = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	var tex_h := maxf(1.0, float(tex.get_height())) if tex != null else 56.0
	sp.pixel_size = (1.36 * scale_f) / tex_h
	sp.offset = Vector2(0.0, tex_h * 0.48)
	# Keep sprite albedo toned beneath the 1.72 golden-hour sun + warm bounce fill so faceted
	# honey-amber pixels stay richly saturated and never clip to white under ACES bloom!
	sp.modulate = Color(0.74, 0.64, 0.54, 1.0)
	root.add_child(sp)

	# Grounded dark contact shadow directly under the basalt rock nest
	var base_shadow := _create_starter_contact_shadow(root, Vector3.ZERO, Vector2(1.36 * scale_f, 0.82 * scale_f), "amber_crystal", idx)
	if base_shadow.material_override is StandardMaterial3D:
		(base_shadow.material_override as StandardMaterial3D).albedo_color = Color(1.0, 1.0, 1.0, 0.78)

	if emit_light:
		var ol := OmniLight3D.new()
		ol.name = "AmberCrystalWarmGlow"
		ol.light_color = Color(1.0, 0.68, 0.24)
		ol.light_energy = 0.46
		ol.omni_range = 3.2 * scale_f
		ol.omni_attenuation = 1.85
		ol.position = Vector3(0.08, 0.42 * scale_f, 0.42)
		root.add_child(ol)
		_cliff_amber_lights.append(ol)

		# Gentle localized rising golden ember motes drifting off the crystal prisms
		var motes := GPUParticles3D.new()
		motes.name = "CrystalEmberMotes"
		motes.amount = 8
		motes.lifetime = 2.6
		motes.preprocess = 1.4
		motes.position = Vector3(0.0, 0.55 * scale_f, 0.08)
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pmat.emission_box_extents = Vector3(0.40 * scale_f, 0.28 * scale_f, 0.22 * scale_f)
		pmat.direction = Vector3(0.15, 1.0, 0.0)
		pmat.spread = 22.0
		pmat.initial_velocity_min = 0.24
		pmat.initial_velocity_max = 0.52
		pmat.gravity = Vector3(0.05, 0.08, 0.0)
		pmat.scale_min = 0.55
		pmat.scale_max = 1.05
		var cgrad := Gradient.new()
		cgrad.offsets = PackedFloat32Array([0.0, 0.25, 0.78, 1.0])
		cgrad.colors = PackedColorArray([
			Color(1.0, 0.82, 0.36, 0.0),
			Color(1.0, 0.80, 0.32, 0.85),
			Color(0.98, 0.62, 0.18, 0.65),
			Color(0.92, 0.44, 0.10, 0.0),
		])
		var ctex := GradientTexture1D.new()
		ctex.gradient = cgrad
		pmat.color_ramp = ctex
		motes.process_material = pmat

		var qm := QuadMesh.new()
		qm.size = Vector2(0.065, 0.065)
		var qmat := StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qmat.billboard_keep_scale = true
		qmat.vertex_color_use_as_albedo = true
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.emission_enabled = true
		qmat.emission = Color(1.0, 0.76, 0.28)
		qmat.emission_energy_multiplier = 1.25
		qm.material = qmat
		motes.draw_pass_1 = qm
		root.add_child(motes)

	return root


func _build_parallax_sunset_vista_layers(parent: Node3D) -> void:
	## Zero-blur multi-layer parallax sunset vista:
	## - Far Layer (z=-35.2): Crisp 16-bit pixel-art Sunset Volcano, Terraced Waterfall Cliffs & Amber Crystals panorama
	## - Mid Layer (z=-34.4): Twin animated cascading waterfall ribbons, misty splash particles, glowing ridge crystal halos & crater smoke
	## - Sky Layer (z=-24.5..-28.5): Soaring animated pterosaur silhouettes drifting across the sunset horizon
	var vista_root := Node3D.new()
	vista_root.name = "ZeroBlurParallaxSunsetVista"
	parent.add_child(vista_root)

	var pano_w: float = 45.0
	var pano_h: float = 28.125
	var pano_center := Vector3(0.0, -0.15, -35.2)

	# 1. FAR LAYER: Crisp TEXTURE_FILTER_NEAREST Sunset Panorama Backdrop (zero DOF, zero fog wash)
	var pano_tex: Texture2D = null
	if ResourceLoader.exists(TITLE_SUNSET_PANORAMA_TEX_PATH):
		pano_tex = ResourceLoader.load(TITLE_SUNSET_PANORAMA_TEX_PATH) as Texture2D
	if pano_tex == null and FileAccess.file_exists(TITLE_SUNSET_PANORAMA_TEX_PATH):
		var pim := Image.load_from_file(ProjectSettings.globalize_path(TITLE_SUNSET_PANORAMA_TEX_PATH))
		if pim != null and not pim.is_empty():
			pano_tex = ImageTexture.create_from_image(pim)

	var pano_mi := MeshInstance3D.new()
	pano_mi.name = "FarSunsetVolcanoPanorama"
	var pano_qm := QuadMesh.new()
	pano_qm.size = Vector2(pano_w, pano_h)
	pano_mi.mesh = pano_qm
	pano_mi.position = pano_center
	var pano_mat := StandardMaterial3D.new()
	pano_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pano_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	pano_mat.disable_fog = true
	pano_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if pano_tex != null:
		pano_mat.albedo_texture = pano_tex
	else:
		pano_mat.albedo_color = Color(0.85, 0.45, 0.25)
	pano_mi.material_override = pano_mat
	pano_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vista_root.add_child(pano_mi)

	# 2. VOLCANO CRATER GLOW & LIVE RISING PIXEL SMOKE PLUME (aligned to panorama caldera at u=0.588, v=0.44)
	var caldera_world := Vector3(
		pano_center.x + (0.322 - 0.5) * pano_w,
		pano_center.y + (0.5 - 0.454) * pano_h,
		pano_center.z + 0.65
	)
	var glow_tex := _make_radial_amber_halo_tex()
	_panorama_crater_glow = Sprite3D.new()
	_panorama_crater_glow.name = "PanoramaCraterGlow"
	_panorama_crater_glow.texture = glow_tex
	_panorama_crater_glow.pixel_size = 0.095
	_panorama_crater_glow.shaded = false
	_panorama_crater_glow.double_sided = true
	_panorama_crater_glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_panorama_crater_glow.modulate = Color(1.0, 0.64, 0.22, 0.42)
	var cg_mat := StandardMaterial3D.new()
	cg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cg_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cg_mat.albedo_texture = glow_tex
	cg_mat.albedo_color = Color(1.0, 0.62, 0.20, 0.44)
	cg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	cg_mat.disable_fog = true
	_panorama_crater_glow.material_override = cg_mat
	_panorama_crater_glow.position = caldera_world + Vector3(0.0, 0.15, 0.0)
	vista_root.add_child(_panorama_crater_glow)

	_volcano_smoke_gpu = GPUParticles3D.new()
	_volcano_smoke_gpu.name = "VolcanoSmokePlume"
	_volcano_smoke_gpu.position = caldera_world + Vector3(0.15, 0.45, 0.35)
	_volcano_smoke_gpu.amount = 28
	_volcano_smoke_gpu.lifetime = 6.4
	_volcano_smoke_gpu.preprocess = 3.8
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 0.65
	spm.direction = Vector3(0.68, 0.85, 0.0)
	spm.spread = 15.0
	spm.gravity = Vector3(0.35, 0.12, 0.0)
	spm.initial_velocity_min = 0.65
	spm.initial_velocity_max = 1.25
	spm.scale_min = 0.95
	spm.scale_max = 2.35
	var smoke_grad := Gradient.new()
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	smoke_grad.colors = PackedColorArray([
		Color(0.98, 0.62, 0.36, 0.0),
		Color(0.84, 0.56, 0.44, 0.34),
		Color(0.42, 0.30, 0.42, 0.20),
		Color(0.28, 0.22, 0.34, 0.0),
	])
	var smoke_grad_tex := GradientTexture1D.new()
	smoke_grad_tex.gradient = smoke_grad
	spm.color_ramp = smoke_grad_tex
	_volcano_smoke_gpu.process_material = spm

	var sqm := QuadMesh.new()
	sqm.size = Vector2(1.85, 1.45)
	var smat := StandardMaterial3D.new()
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.billboard_keep_scale = true
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = _make_soft_smoke_puff_tex()
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	smat.disable_fog = true
	sqm.material = smat
	_volcano_smoke_gpu.draw_pass_1 = sqm
	_volcano_smoke_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_volcano_smoke_gpu.emitting = true
	vista_root.add_child(_volcano_smoke_gpu)

	# 3. MID LAYER: TWIN ANIMATED CASCADING WATERFALLS + MISTY SPLASHES + GLOWING RIDGE CRYSTALS
	var wf_tex: Texture2D = null
	if ResourceLoader.exists(TITLE_WATERFALL_STRIP_TEX_PATH):
		wf_tex = ResourceLoader.load(TITLE_WATERFALL_STRIP_TEX_PATH) as Texture2D
	if wf_tex == null and FileAccess.file_exists(TITLE_WATERFALL_STRIP_TEX_PATH):
		var wim := Image.load_from_file(ProjectSettings.globalize_path(TITLE_WATERFALL_STRIP_TEX_PATH))
		if wim != null and not wim.is_empty():
			wf_tex = ImageTexture.create_from_image(wim)
	var wf_shader: Shader = null
	if ResourceLoader.exists(WATERFALL_SCROLL_SHADER_PATH):
		wf_shader = ResourceLoader.load(WATERFALL_SCROLL_SHADER_PATH) as Shader

	# Use the painted lips of the falls as anchors, in panorama UV space.
	var waterfall_slots: Array[Dictionary] = [
		{"name": "LeftWaterfallUpper", "u": 0.353, "v": 0.643, "w": 1.2, "h": 1.45, "speed": 0.62, "tilt": -3.0},
		{"name": "LeftWaterfallLower", "u": 0.391, "v": 0.723, "w": 1.0, "h": 1.52, "speed": 0.70, "tilt": -2.0},
		{"name": "RightWaterfallUpper", "u": 0.573, "v": 0.612, "w": 0.48, "h": 1.48, "speed": 0.65, "tilt": 1.0},
		{"name": "RightWaterfallLower", "u": 0.786, "v": 0.659, "w": 0.56, "h": 1.56, "speed": 0.72, "tilt": 1.0},
	]
	if wf_tex != null and wf_shader != null:
		for wf in waterfall_slots:
			var wf_mi := MeshInstance3D.new()
			wf_mi.name = str(wf["name"])
			var wf_qm := QuadMesh.new()
			wf_qm.size = Vector2(float(wf["w"]), float(wf["h"]))
			wf_mi.mesh = wf_qm
			wf_mi.position = Vector3(
				pano_center.x + (float(wf["u"]) - 0.5) * pano_w,
				pano_center.y + (0.5 - float(wf["v"])) * pano_h,
				pano_center.z + 0.72
			)
			wf_mi.rotation_degrees = Vector3(0.0, 0.0, float(wf["tilt"]))
			var wf_mat := ShaderMaterial.new()
			wf_mat.shader = wf_shader
			wf_mat.set_shader_parameter("albedo_tex", wf_tex)
			wf_mat.set_shader_parameter("scroll_speed", float(wf["speed"]))
			wf_mat.set_shader_parameter("foam_shimmer", 0.30)
			wf_mat.set_shader_parameter("tint_color", Color(1.0, 0.90, 0.74, 0.56))
			wf_mi.material_override = wf_mat
			wf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			vista_root.add_child(wf_mi)

	# Plunge-pool pixel waterfall mist sparkles at left & right basins
	for splash_spec in [
		{"name": "LeftWaterfallSplash", "u": 0.391, "v": 0.748},
		{"name": "RightWaterfallSplash", "u": 0.786, "v": 0.687},
	]:
		var sp_gpu := GPUParticles3D.new()
		sp_gpu.name = str(splash_spec["name"])
		sp_gpu.position = Vector3(
			pano_center.x + (float(splash_spec["u"]) - 0.5) * pano_w,
			pano_center.y + (0.5 - float(splash_spec["v"])) * pano_h,
			pano_center.z + 0.90
		)
		sp_gpu.amount = 14
		sp_gpu.lifetime = 1.6
		sp_gpu.preprocess = 1.0
		var mpm := ParticleProcessMaterial.new()
		mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		mpm.emission_box_extents = Vector3(1.6, 0.35, 0.1)
		mpm.direction = Vector3(0.0, 1.0, 0.0)
		mpm.spread = 35.0
		mpm.initial_velocity_min = 0.45
		mpm.initial_velocity_max = 1.15
		mpm.gravity = Vector3(0.0, -0.35, 0.0)
		mpm.scale_min = 0.65
		mpm.scale_max = 1.35
		var mg := Gradient.new()
		mg.offsets = PackedFloat32Array([0.0, 0.30, 1.0])
		mg.colors = PackedColorArray([
			Color(1.0, 0.95, 0.86, 0.0),
			Color(1.0, 0.92, 0.82, 0.48),
			Color(1.0, 0.88, 0.78, 0.0),
		])
		var mgt := GradientTexture1D.new()
		mgt.gradient = mg
		mpm.color_ramp = mgt
		sp_gpu.process_material = mpm
		var mqm := QuadMesh.new()
		mqm.size = Vector2(0.95, 0.85)
		var mqm_mat := StandardMaterial3D.new()
		mqm_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mqm_mat.billboard_keep_scale = true
		mqm_mat.vertex_color_use_as_albedo = true
		mqm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mqm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mqm_mat.albedo_texture = _make_soft_smoke_puff_tex()
		mqm_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mqm_mat.disable_fog = true
		mqm.material = mqm_mat
		sp_gpu.draw_pass_1 = mqm
		sp_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp_gpu.emitting = true
		vista_root.add_child(sp_gpu)

	# Pulsing glowing amber crystal halos perched on the 4 mid-ground ridge crystal clusters
	_ridge_crystal_glints.clear()
	var ridge_crystals: Array[Vector2] = [
		Vector2(0.062, 0.652),
		Vector2(0.151, 0.741),
		Vector2(0.934, 0.345),
		Vector2(0.786, 0.544),
	]
	for rc_idx in range(ridge_crystals.size()):
		var uv := ridge_crystals[rc_idx]
		var gsp := Sprite3D.new()
		gsp.name = "RidgeAmberCrystalHalo_%d" % rc_idx
		gsp.texture = glow_tex
		gsp.pixel_size = 0.052
		gsp.shaded = false
		gsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var gmat := StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gmat.albedo_texture = glow_tex
		gmat.albedo_color = Color(1.0, 0.80, 0.32, 0.45)
		gmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		gmat.disable_fog = true
		gsp.material_override = gmat
		gsp.position = Vector3(
			pano_center.x + (uv.x - 0.5) * pano_w,
			pano_center.y + (0.5 - uv.y) * pano_h,
			pano_center.z + 0.85
		)
		vista_root.add_child(gsp)
		_ridge_crystal_glints.append(gsp)

	# 4. SKY PARALLAX LAYER: Soaring Animated Pterosaur Silhouettes drifting across the warm sunset horizon
	_soaring_pterosaurs.clear()
	var ptero_tex: Texture2D = null
	if ResourceLoader.exists(TITLE_PTEROSAUR_SHEET_TEX_PATH):
		ptero_tex = ResourceLoader.load(TITLE_PTEROSAUR_SHEET_TEX_PATH) as Texture2D
	if ptero_tex == null and FileAccess.file_exists(TITLE_PTEROSAUR_SHEET_TEX_PATH):
		var pti := Image.load_from_file(ProjectSettings.globalize_path(TITLE_PTEROSAUR_SHEET_TEX_PATH))
		if pti != null and not pti.is_empty():
			ptero_tex = ImageTexture.create_from_image(pti)

	if ptero_tex != null:
		# Keep pterosaurs gliding cleanly through the sunlit lower canyon horizon (NEVER crossing AMBER EPOCH / subtitle text!)
		var ptero_specs: Array[Dictionary] = [
			{"y": 1.75, "z": -26.0, "px": 0.026, "speed": 0.92, "span": 19.0, "phase": 0.14, "dir": 1.0, "tint": Color(0.46, 0.25, 0.34, 0.68)},
			{"y": 2.35, "z": -28.0, "px": 0.022, "speed": 0.76, "span": 21.0, "phase": 0.62, "dir": -1.0, "tint": Color(0.52, 0.30, 0.38, 0.58)},
			{"y": 1.35, "z": -29.5, "px": 0.019, "speed": 0.64, "span": 22.0, "phase": 0.38, "dir": 1.0, "tint": Color(0.58, 0.34, 0.40, 0.50)},
		]
		for pidx in range(ptero_specs.size()):
			var pspec := ptero_specs[pidx]
			var psp := Sprite3D.new()
			psp.name = "SoaringPterosaur_%d" % pidx
			psp.texture = ptero_tex
			psp.hframes = 2
			psp.frame = pidx % 2
			psp.pixel_size = float(pspec["px"])
			psp.shaded = false
			psp.double_sided = true
			psp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			psp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			psp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			psp.modulate = pspec["tint"] as Color
			psp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			psp.position = Vector3(0.0, float(pspec["y"]), float(pspec["z"]))
			vista_root.add_child(psp)
			_soaring_pterosaurs.append({
				"sprite": psp,
				"speed": float(pspec["speed"]),
				"span": float(pspec["span"]),
				"base_y": float(pspec["y"]),
				"base_z": float(pspec["z"]),
				"phase": float(pspec["phase"]),
				"dir": float(pspec["dir"]),
			})


static func _make_radial_amber_halo_tex() -> ImageTexture:
	var sz: int = 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length() / c
			if d < 1.0:
				var a := pow(1.0 - d, 1.8)
				img.set_pixel(x, y, Color(1.0, 0.92, 0.62, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _build_distant_volcano_horizon(
	parent: Node3D,
	volcano_mat: StandardMaterial3D,
	ridge_mat: StandardMaterial3D,
	lava_mat: StandardMaterial3D
) -> void:
	var horizon := Node3D.new()
	horizon.name = "KindleIslesVolcanoHorizon"
	parent.add_child(horizon)

	# Main layered Kindle Isles Volcano Peak (positioned at x=+4.2, z=-30 so it rises grandly
	# behind the cliff creatures in Stage 1 AND anchors the right 55% horizon in Stage 2!)
	var v_base := Vector3(4.2, -3.1, -30.5)
	var cone_tiers: Array[Array] = [
		[Vector3(0.0, 3.6, 0.0), 6.2, 16.5, 7.6, 11, volcano_mat],
		[Vector3(0.15, 7.8, -0.3), 2.6, 7.2, 5.6, 10, volcano_mat],
		[Vector3(-0.65, 10.6, -0.2), 1.45, 3.1, 2.2, 9, volcano_mat],
		[Vector3(1.15, 10.1, 0.1), 1.15, 2.6, 1.9, 8, volcano_mat],
		# Flanking volcanic caldera shoulders & coastal mountain spurs
		[Vector3(11.8, 3.2, -1.8), 2.4, 10.2, 6.8, 9, ridge_mat],
		[Vector3(-8.8, 2.5, -2.5), 2.2, 9.5, 5.4, 9, ridge_mat],
		[Vector3(-19.5, 2.0, -4.0), 2.8, 11.5, 4.6, 8, ridge_mat],
	]
	for tspec in cone_tiers:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(tspec[1])
		cm.bottom_radius = float(tspec[2])
		cm.height = float(tspec[3])
		cm.radial_segments = int(tspec[4])
		mi.mesh = cm
		mi.position = v_base + (tspec[0] as Vector3)
		mi.material_override = tspec[5] as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		horizon.add_child(mi)

	# Glowing molten caldera rim nestled inside the summit saddle + soft sunset crater light
	var caldera_pos := v_base + Vector3(0.25, 11.3, 0.25)
	HD2DEnvironment.add_box(horizon, Vector3(2.8, 0.42, 1.8), caldera_pos, lava_mat, false)
	_volcano_glow_light = HD2DEnvironment.add_omni_glow(horizon, caldera_pos + Vector3(0.0, 1.6, 1.8), Color(1.0, 0.46, 0.14), 3.4, 22.0)

	# Distant stepped volcanic sea stacks rising from the amber-lit water for strong parallax depth
	var stacks: Array[Array] = [
		[Vector3(-10.5, -1.6, -15.5), 1.0, 2.4, 3.4],
		[Vector3(-4.8, -2.2, -19.0), 0.7, 1.8, 2.2],
		[Vector3(12.2, -1.5, -16.8), 1.2, 2.8, 3.8],
		[Vector3(-15.5, -1.8, -22.0), 1.4, 3.2, 3.2],
	]
	for st in stacks:
		var smi := MeshInstance3D.new()
		var scm := CylinderMesh.new()
		scm.top_radius = float(st[1])
		scm.bottom_radius = float(st[2])
		scm.height = float(st[3])
		scm.radial_segments = 7
		smi.mesh = scm
		smi.position = st[0] as Vector3
		smi.material_override = ridge_mat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		horizon.add_child(smi)

	# GPUParticles3D drifting volcanic smoke plume rising gently across the sunset sky
	_volcano_smoke_gpu = GPUParticles3D.new()
	_volcano_smoke_gpu.name = "VolcanoSmokePlume"
	_volcano_smoke_gpu.position = caldera_pos + Vector3(0.0, 0.7, 0.0)
	_volcano_smoke_gpu.amount = 36
	_volcano_smoke_gpu.lifetime = 6.8
	_volcano_smoke_gpu.preprocess = 4.0
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 1.15
	spm.direction = Vector3(0.45, 1.0, 0.0)
	spm.spread = 18.0
	spm.gravity = Vector3(0.32, 0.18, 0.0)
	spm.initial_velocity_min = 0.75
	spm.initial_velocity_max = 1.45
	spm.scale_min = 1.4
	spm.scale_max = 3.4
	var smoke_grad := Gradient.new()
	smoke_grad.offsets = PackedFloat32Array([0.0, 0.25, 0.72, 1.0])
	smoke_grad.colors = PackedColorArray([
		Color(0.95, 0.58, 0.34, 0.0),
		Color(0.76, 0.48, 0.38, 0.36),
		Color(0.34, 0.26, 0.36, 0.22),
		Color(0.22, 0.18, 0.28, 0.0),
	])
	var smoke_grad_tex := GradientTexture1D.new()
	smoke_grad_tex.gradient = smoke_grad
	spm.color_ramp = smoke_grad_tex
	_volcano_smoke_gpu.process_material = spm

	var sqm := QuadMesh.new()
	sqm.size = Vector2(2.1, 1.7)
	var smat := StandardMaterial3D.new()
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.billboard_keep_scale = true
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_texture = _make_soft_smoke_puff_tex()
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sqm.material = smat
	_volcano_smoke_gpu.draw_pass_1 = sqm
	_volcano_smoke_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_volcano_smoke_gpu.emitting = true
	horizon.add_child(_volcano_smoke_gpu)


func _build_distant_harbor_lanterns(parent: Node3D) -> void:
	## Distant Basalt Haven harbor cottages & warm glowing amber lanterns nestled along the left dusk cove.
	var harbor := Node3D.new()
	harbor.name = "DistantBasaltHavenHarbor"
	parent.add_child(harbor)

	var wall_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.24, 0.21, 0.25), Vector3(1.5, 1.5, 1.0), 0.92, true
	)
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.32, 0.22, 0.16)
	roof_mat.roughness = 0.92
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.28, 0.20, 0.14)
	wood_mat.roughness = 0.90
	var amber_lit_mat := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.72, 0.24), 3.4)
	var lantern_core_mat := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.84, 0.36), 4.2)

	# Rocky harbor quay & wooden pier stretching out over the twilight bay
	HD2DEnvironment.add_box(harbor, Vector3(6.8, 1.35, 3.2), Vector3(-6.4, -3.15, -13.6), wall_mat, false)
	HD2DEnvironment.add_box(harbor, Vector3(3.2, 0.24, 1.15), Vector3(-2.6, -3.12, -13.1), wood_mat, false)

	# Three quaint pixel-textured harbor cottages with warm glowing amber windows
	var cottages: Array[Array] = [
		[Vector3(-8.2, -2.05, -14.2), Vector3(1.55, 1.05, 1.25)],
		[Vector3(-6.1, -2.00, -13.9), Vector3(1.85, 1.20, 1.35)],
		[Vector3(-4.2, -2.10, -14.3), Vector3(1.45, 0.98, 1.18)],
	]
	for c_spec in cottages:
		var cpos: Vector3 = c_spec[0] as Vector3
		var csz: Vector3 = c_spec[1] as Vector3
		HD2DEnvironment.add_box(harbor, csz, cpos, wall_mat, false)
		HD2DEnvironment.add_box(harbor, Vector3(csz.x * 1.14, 0.42, csz.z * 1.14), cpos + Vector3(0.0, csz.y * 0.5 + 0.18, 0.0), roof_mat, false)
		HD2DEnvironment.add_box(harbor, Vector3(0.32, 0.28, 0.08), cpos + Vector3(-csz.x * 0.22, 0.04, csz.z * 0.51), amber_lit_mat, false)
		HD2DEnvironment.add_box(harbor, Vector3(0.32, 0.28, 0.08), cpos + Vector3(csz.x * 0.22, 0.04, csz.z * 0.51), amber_lit_mat, false)

	# Five glowing harbor lantern posts along the pier & quay + water glints
	var lantern_positions: Array[Vector3] = [
		Vector3(-8.6, -2.15, -12.6),
		Vector3(-6.6, -2.15, -12.4),
		Vector3(-4.6, -2.15, -12.5),
		Vector3(-2.8, -2.55, -12.8),
		Vector3(-1.3, -2.55, -13.1),
	]
	for idx in range(lantern_positions.size()):
		var lpos: Vector3 = lantern_positions[idx]
		HD2DEnvironment.add_box(harbor, Vector3(0.10, 0.85, 0.10), lpos + Vector3(0.0, -0.35, 0.0), wood_mat, false)
		HD2DEnvironment.add_box(harbor, Vector3(0.24, 0.24, 0.24), lpos + Vector3(0.0, 0.14, 0.0), lantern_core_mat, false)
		# Soft shimmering lantern reflection on the water surface right beneath each post
		HD2DEnvironment.add_box(harbor, Vector3(0.38, 0.04, 1.20), Vector3(lpos.x, -3.46, lpos.z + 0.85), amber_lit_mat, false)
		if idx % 2 == 0:
			var ol := HD2DEnvironment.add_omni_glow(harbor, lpos + Vector3(0.0, 0.25, 0.45), Color(1.0, 0.72, 0.26), 1.35, 5.4)
			_harbor_lantern_lights.append(ol)


func _build_soaring_legendary_silhouette(parent: Node3D) -> void:
	## Animated distant Legendary silhouette soaring majestically high above Worldhearth's glowing caldera.
	var tex: Texture2D = PortedDexLoader.get_base_sprite("rayquaza")
	if tex == null:
		tex = _make_soaring_wyvern_silhouette_tex()
	if tex == null:
		return

	_soaring_legendary = Sprite3D.new()
	_soaring_legendary.name = "SoaringLegendarySilhouette"
	_soaring_legendary.texture = tex
	_soaring_legendary.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_soaring_legendary.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_soaring_legendary.shaded = false
	_soaring_legendary.double_sided = true
	_soaring_legendary.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_soaring_legendary.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	# Silhouetted obsidian-indigo with subtle molten-amber rim backlit against the golden dusk sky
	_soaring_legendary.modulate = Color(0.14, 0.11, 0.20, 0.88)
	var th := maxf(1.0, float(tex.get_height()))
	_soaring_legendary.pixel_size = 2.65 / th
	_soaring_legendary.position = _soaring_legendary_center
	parent.add_child(_soaring_legendary)


static func _make_soaring_wyvern_silhouette_tex() -> ImageTexture:
	var w: int = 48
	var h: int = 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var dark := Color(0.14, 0.11, 0.22, 1.0)
	var rim := Color(0.95, 0.64, 0.22, 0.95)
	for x in range(8, 40):
		var dx := float(x - 24) / 16.0
		var wing_y := int(round(12.0 - (1.0 - dx * dx) * 5.0 + absf(dx) * 3.0))
		var thick := 3 if absf(dx) < 0.35 else 2
		for dy in range(thick):
			var py := clampi(wing_y + dy, 0, h - 1)
			img.set_pixel(x, py, rim if dy == 0 else dark)
	# Sweeping crest & tail
	for x in range(21, 28):
		for y in range(7, 16):
			img.set_pixel(x, y, dark)
	img.set_pixel(24, 6, rim)
	return ImageTexture.create_from_image(img)


func _build_cliff_swaying_grass(parent: Node3D) -> void:
	var grass_root := Node3D.new()
	grass_root.name = "CliffSwayingTallGrass"
	parent.add_child(grass_root)

	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/tiles/bw2/bw2_fern_prop.png")
	var reed_a := HD2DEnvironment.load_pixel_tex("res://assets/props/hd2d_foliage/reeds_cattails_a.png")
	var reed_b := HD2DEnvironment.load_pixel_tex("res://assets/props/hd2d_foliage/reeds_cattails_b.png")
	var flower_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/hd2d_architecture/gate_wildflower_cluster.png")
	var sway_shader: Shader = null
	if ResourceLoader.exists(HD2DEnvironment.FOLIAGE_SWAY_SHADER_PATH):
		sway_shader = ResourceLoader.load(HD2DEnvironment.FOLIAGE_SWAY_SHADER_PATH) as Shader

	# Rich organic layered fringe along the foreground cliff lip & meadow corners so there is zero straight edge!
	var tufts: Array[Array] = [
		[Vector3(-3.85, 0.0, 0.22), 0.88, 0, false],
		[Vector3(-3.15, 0.0, 0.16), 0.72, 1, true],
		[Vector3(-2.45, 0.0, 0.14), 0.76, 0, false],
		[Vector3(-1.82, 0.0, 0.18), 0.58, 3, false],
		[Vector3(-1.35, 0.0, 0.12), 0.64, 0, true],
		[Vector3(-0.72, 0.0, 0.14), 0.54, 2, false],
		[Vector3(0.48, 0.0, 0.14), 0.62, 0, true],
		[Vector3(1.12, 0.0, 0.18), 0.56, 3, true],
		[Vector3(1.65, 0.0, 0.12), 0.66, 1, false],
		[Vector3(2.38, 0.0, 0.14), 0.78, 0, true],
		[Vector3(3.12, 0.0, 0.18), 0.76, 2, true],
		[Vector3(3.75, 0.0, 0.24), 0.88, 0, false],
		[Vector3(-3.05, 0.0, 1.95), 0.86, 0, false],
		[Vector3(-2.35, 0.0, 2.25), 0.52, 3, false],
		[Vector3(2.65, 0.0, 2.15), 0.52, 3, true],
		[Vector3(3.45, 0.0, 1.95), 0.86, 0, true],
		[Vector3(4.35, 0.0, 1.45), 0.78, 1, false],
		[Vector3(5.25, 0.04, 0.78), 0.90, 0, false],
		[Vector3(-5.15, 0.04, 0.82), 0.90, 2, true],
	]
	for idx in range(tufts.size()):
		var spec := tufts[idx]
		var pos: Vector3 = spec[0] as Vector3
		var h_m: float = float(spec[1])
		var kind: int = int(spec[2])
		var do_flip: bool = bool(spec[3])
		var tex: Texture2D = fern_tex if kind == 0 else (reed_a if kind == 1 else (reed_b if kind == 2 else (flower_tex if flower_tex != null else fern_tex)))
		if tex == null:
			continue
		var sp := Sprite3D.new()
		sp.name = "CliffGrass_%d" % idx
		sp.texture = tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.shaded = true
		sp.double_sided = true
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.alpha_scissor_threshold = 0.50
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.flip_h = do_flip
		var th := maxf(1.0, float(tex.get_height()))
		sp.pixel_size = h_m / th
		sp.offset = Vector2(0.0, th * 0.48)
		sp.position = pos
		var tint := Color(0.92, 0.96, 0.82) if kind == 0 else Color(0.86, 0.92, 0.72)
		sp.modulate = tint
		if sway_shader != null:
			var sm := ShaderMaterial.new()
			sm.shader = sway_shader
			sm.set_shader_parameter("albedo_tex", tex)
			sm.set_shader_parameter("tint_color", tint)
			sm.set_shader_parameter("sway_speed", 1.85)
			sm.set_shader_parameter("sway_strength", 0.095)
			sm.set_shader_parameter("phase_offset", float(idx) * 0.85)
			sm.set_shader_parameter("anchor_bottom", 1.0)
			sp.material_override = sm
		grass_root.add_child(sp)


func _build_title_atmosphere_particles() -> void:
	# 1. Wind-blown warm amber embers drifting across the foreground sunset vista
	_ember_gpu = GPUParticles3D.new()
	_ember_gpu.name = "TitleSunsetEmbers"
	_ember_gpu.position = Vector3(1.2, 0.8, 1.0)
	_ember_gpu.amount = 48
	_ember_gpu.lifetime = 4.6
	_ember_gpu.preprocess = 2.4
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7.5, 1.4, 4.5)
	pm.direction = Vector3(0.75, 0.35, 0.05)
	pm.spread = 24.0
	pm.gravity = Vector3(0.18, 0.14, 0.0)
	pm.initial_velocity_min = 0.45
	pm.initial_velocity_max = 1.25
	pm.scale_min = 0.55
	pm.scale_max = 1.20
	pm.color = Color(1.0, 0.72, 0.24, 0.92)
	_ember_gpu.process_material = pm

	var spark_tex := _make_diamond_mote_tex()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.075, 0.075)
	var emat := StandardMaterial3D.new()
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emat.billboard_keep_scale = true
	emat.albedo_texture = spark_tex
	emat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	emat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	emat.albedo_color = Color(1.0, 0.84, 0.36)
	emat.emission_enabled = true
	emat.emission = Color(1.0, 0.58, 0.16)
	emat.emission_energy_multiplier = 2.2
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = emat
	_ember_gpu.draw_pass_1 = qm
	_ember_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ember_gpu.emitting = true
	add_child(_ember_gpu)

	# 2. Gentle golden dust motes lazily floating in the golden-hour sunbeams
	_dust_motes_gpu = GPUParticles3D.new()
	_dust_motes_gpu.name = "TitleGoldenDustMotes"
	_dust_motes_gpu.position = Vector3(0.8, 1.6, 2.2)
	_dust_motes_gpu.amount = 36
	_dust_motes_gpu.lifetime = 6.2
	_dust_motes_gpu.preprocess = 3.0
	var dm := ParticleProcessMaterial.new()
	dm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dm.emission_box_extents = Vector3(6.8, 2.0, 3.6)
	dm.direction = Vector3(0.55, 0.12, 0.0)
	dm.spread = 35.0
	dm.gravity = Vector3(0.05, 0.03, 0.0)
	dm.initial_velocity_min = 0.14
	dm.initial_velocity_max = 0.42
	dm.scale_min = 0.45
	dm.scale_max = 0.95
	dm.color = Color(1.0, 0.90, 0.58, 0.72)
	_dust_motes_gpu.process_material = dm

	var dqm := QuadMesh.new()
	dqm.size = Vector2(0.055, 0.055)
	var dmat := StandardMaterial3D.new()
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dmat.billboard_keep_scale = true
	dmat.albedo_texture = spark_tex
	dmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dmat.albedo_color = Color(1.0, 0.92, 0.62, 0.78)
	dmat.emission_enabled = true
	dmat.emission = Color(1.0, 0.86, 0.46)
	dmat.emission_energy_multiplier = 1.45
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dqm.material = dmat
	_dust_motes_gpu.draw_pass_1 = dqm
	_dust_motes_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dust_motes_gpu.emitting = true
	add_child(_dust_motes_gpu)


static func _make_diamond_mote_tex() -> ImageTexture:
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(5):
		for x in range(5):
			var d := absi(x - 2) + absi(y - 2)
			if d == 0:
				img.set_pixel(x, y, Color(1.0, 1.0, 0.92, 1.0))
			elif d == 1:
				img.set_pixel(x, y, Color(1.0, 0.88, 0.46, 0.82))
			elif d == 2:
				img.set_pixel(x, y, Color(1.0, 0.72, 0.24, 0.32))
	return ImageTexture.create_from_image(img)


static func _make_soft_smoke_puff_tex() -> ImageTexture:
	var sz: int = 24
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(sz) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx := (float(x) + 0.5 - c) / (c * 0.92)
			var dy := (float(y) + 0.5 - c) / (c * 0.84)
			var d2 := dx * dx + dy * dy
			if d2 < 1.0:
				# Stepped pixel-art painterly dither falloff for cohesive HD-2D smoke
				var a := clampf(1.0 - d2, 0.0, 1.0)
				a = floor(a * 4.0 + 0.25) / 4.0
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 0.85)))
	return ImageTexture.create_from_image(img)


# ==============================================================================
# OPENING CINEMATIC MODE — PRESERVED VOLCANIC MONOLITHS & LEGENDARY REVEAL
# ==============================================================================

func _build_cinematic_environment() -> void:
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

	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.45

	env.glow_enabled = true
	env.glow_intensity = 0.16
	env.glow_strength = 0.48
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.45
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Zero atmospheric fog soup & ZERO blurry Depth of Field across every opening cinematic beat!
	env.fog_enabled = false

	cam_attributes = CameraAttributesPractical.new()
	cam_attributes.dof_blur_far_enabled = false
	cam_attributes.dof_blur_near_enabled = false
	cam_attributes.dof_blur_amount = 0.0

	world_env = WorldEnvironment.new()
	world_env.name = "HD2DFrontendEnv"
	world_env.environment = env
	world_env.camera_attributes = cam_attributes
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.80, 0.48)
	sun.light_energy = 1.72
	sun.rotation_degrees = Vector3(-18.0, -24.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.025
	sun.shadow_normal_bias = 0.85
	add_child(sun)

	var fill := DirectionalLight3D.new()
	fill.light_color = Color(1.0, 0.86, 0.68)
	fill.light_energy = 0.50
	fill.rotation_degrees = Vector3(-32.0, 148.0, 0.0)
	fill.shadow_enabled = false
	add_child(fill)


func _build_volcanic_vista() -> void:
	## Zero-Blur Multi-Layer Worldhearth Sunset Parallax Vista + Organic Jagged Basalt Overlook
	## overlooking a shimmering golden coastal inlet framed by crisp pixel cycads, ferns & mossy boulders!
	var vista_root := Node3D.new()
	vista_root.name = "CinematicWorldhearthVista"
	add_child(vista_root)

	# 1. Reuse the crisp Zero-Blur Multi-Layer Sunset Volcano Parallax (caldera, shimmering golden sunset
	#    coastal inlet, twin animated cascading waterfalls, glowing ridge crystals, smoke plume & pterosaurs!)
	_build_parallax_sunset_vista_layers(vista_root)

	# 2. Natural Organic Jagged Basalt Overlook Framing (ZERO boxy grass cubes or rectangular cutouts!)
	# Sculpted volcanic basalt rock formations, mossy coastal boulders, swaying prehistoric ferns,
	# grounded glowing amber crystals & cycad silhouettes organically framing the bottom-left and
	# bottom-right corners while leaving the golden sunset coastal inlet & Worldhearth volcano 100% open!
	var basalt_crag_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png",
		Color(0.24, 0.21, 0.27),
		Vector3(0.42, 0.42, 0.42),
		0.95,
		true,
		Color.BLACK,
		0.0,
		true,
		1.0
	)
	basalt_crag_mat.uv1_world_triplanar = true
	# Irregular faceted volcanic basalt crag outcrops hugging only the far bottom-left & bottom-right corners
	for crag_spec in [
		[Vector3(-4.15, -0.95, 2.55), 1.45, 2.35, 1.45, 7, 14.0],
		[Vector3(-3.05, -1.18, 3.15), 1.05, 1.85, 1.15, 7, -18.0],
		[Vector3(-2.15, -1.35, 3.65), 0.78, 1.42, 0.92, 6, 22.0],
		[Vector3(4.25, -0.92, 2.45), 1.50, 2.40, 1.48, 7, -12.0],
		[Vector3(3.12, -1.15, 3.10), 1.08, 1.88, 1.18, 7, 16.0],
		[Vector3(2.22, -1.32, 3.60), 0.80, 1.45, 0.94, 6, -24.0],
	]:
		var cmi := MeshInstance3D.new()
		var ccm := CylinderMesh.new()
		ccm.top_radius = float(crag_spec[1])
		ccm.bottom_radius = float(crag_spec[2])
		ccm.height = float(crag_spec[3])
		ccm.radial_segments = int(crag_spec[4])
		cmi.mesh = ccm
		cmi.position = crag_spec[0] as Vector3
		cmi.rotation_degrees = Vector3(0.0, float(crag_spec[5]), 0.0)
		cmi.material_override = basalt_crag_mat
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		vista_root.add_child(cmi)

	# Natural mossy coastal boulders seated along the jagged volcanic ledges
	for st_spec in [
		[Vector3(-3.65, -0.22, 2.75), 1.02, false],
		[Vector3(-2.55, -0.62, 3.30), 0.92, true],
		[Vector3(2.62, -0.60, 3.25), 0.94, false],
		[Vector3(3.75, -0.18, 2.65), 1.04, true],
	]:
		vista_root.add_child(HD2DEnvironment.build_mossy_stepping_stone(st_spec[0] as Vector3, float(st_spec[1]), bool(st_spec[2]), false))

	# 3. Crisp Pixel Prehistoric Cycad Palms, Grounded Amber Crystals & Swaying Overlook Ferns
	var overlook_trees: Array[Array] = [
		["cycad_palm", Vector3(-4.55, -0.35, 2.15), 0.96, 11],
		["cycad_palm", Vector3(4.65, -0.32, 2.05), 0.96, 66],
	]
	for tr in overlook_trees:
		vista_root.add_child(HD2DTree.spawn_tree(str(tr[0]), tr[1] as Vector3, float(tr[2]), int(tr[3]), Color(0.95, 0.90, 0.84), true))

	# Grounded glowing amber crystal clusters nestled naturally on the left & right basalt crags
	vista_root.add_child(_build_grounded_amber_crystal_outcrop(Vector3(-3.55, -0.22, 2.38), 0.86, true, 10))
	vista_root.add_child(_build_grounded_amber_crystal_outcrop(Vector3(3.65, -0.18, 2.28), 0.88, true, 11))

	# Swaying pixel ferns & coastal reeds framing both jagged basalt headlands cleanly in view!
	var fern_tex := HD2DEnvironment.load_pixel_tex("res://assets/tiles/bw2/bw2_fern_prop.png")
	var reed_a := HD2DEnvironment.load_pixel_tex("res://assets/props/hd2d_foliage/reeds_cattails_a.png")
	var reed_b := HD2DEnvironment.load_pixel_tex("res://assets/props/hd2d_foliage/reeds_cattails_b.png")
	var sway_shader: Shader = null
	if ResourceLoader.exists(HD2DEnvironment.FOLIAGE_SWAY_SHADER_PATH):
		sway_shader = ResourceLoader.load(HD2DEnvironment.FOLIAGE_SWAY_SHADER_PATH) as Shader
	var overlook_foliage: Array[Array] = [
		[Vector3(-3.88, -0.24, 2.68), 0.98, 0, false],
		[Vector3(-3.02, -0.52, 2.95), 0.92, 0, true],
		[Vector3(-2.35, -0.78, 3.25), 0.86, 1, false],
		[Vector3(-1.72, -0.92, 3.55), 0.78, 0, true],
		[Vector3(1.80, -0.90, 3.50), 0.78, 0, false],
		[Vector3(2.42, -0.76, 3.20), 0.88, 2, true],
		[Vector3(3.08, -0.48, 2.90), 0.94, 0, false],
		[Vector3(3.95, -0.20, 2.62), 1.00, 0, true],
	]
	for idx in range(overlook_foliage.size()):
		var spec := overlook_foliage[idx]
		var fpos: Vector3 = spec[0] as Vector3
		var fh: float = float(spec[1])
		var fkind: int = int(spec[2])
		var fflip: bool = bool(spec[3])
		var ftex: Texture2D = fern_tex if fkind == 0 else (reed_a if fkind == 1 else reed_b)
		if ftex == null:
			continue
		var sp := Sprite3D.new()
		sp.name = "CinematicOverlookFoliage_%d" % idx
		sp.texture = ftex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.shaded = true
		sp.double_sided = true
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.flip_h = fflip
		var fth := maxf(1.0, float(ftex.get_height()))
		sp.pixel_size = fh / fth
		sp.offset = Vector2(0.0, fth * 0.48)
		sp.position = fpos
		var ftint := Color(0.92, 0.95, 0.80) if fkind == 0 else Color(0.86, 0.92, 0.72)
		sp.modulate = ftint
		if sway_shader != null:
			var sm := ShaderMaterial.new()
			sm.shader = sway_shader
			sm.set_shader_parameter("albedo_tex", ftex)
			sm.set_shader_parameter("tint_color", ftint)
			sm.set_shader_parameter("sway_speed", 1.75)
			sm.set_shader_parameter("sway_strength", 0.085)
			sm.set_shader_parameter("phase_offset", float(idx) * 0.95)
			sm.set_shader_parameter("anchor_bottom", 1.0)
			sp.material_override = sm
		vista_root.add_child(sp)

	# 5. Warm Golden-Hour Volumetric God-Ray Shafts sweeping diagonally across the Worldhearth vista
	vista_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(
		Vector3(-2.4, 5.4, -7.5), 2.8, 10.6, Vector3(14.0, -18.0, -28.0), Color(1.0, 0.76, 0.36), 0.11
	))
	vista_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(
		Vector3(2.2, 5.6, -8.5), 3.4, 11.4, Vector3(12.0, -16.0, -26.0), Color(1.0, 0.74, 0.32), 0.12
	))
	vista_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(
		Vector3(6.2, 4.8, -6.5), 2.2, 9.2, Vector3(14.0, -14.0, -24.0), Color(1.0, 0.80, 0.42), 0.08
	))


func _build_monoliths_and_altar() -> void:
	# Keep lightweight altar light reference valid without cluttering the clean Worldhearth panorama with blocky boxes
	_altar_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.8, 1.4), Color(1.0, 0.72, 0.24), 1.4, 8.5)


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
	qm.size = Vector2(0.048, 0.048)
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
	var ids: Array[String] = ["kindlony", "finnyx", "cycylo"]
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

	if stage_mode == "title":
		_process_title_diorama(delta)
		return

	_cinematic_beat_elapsed += delta
	_process_parallax_vista_layers()

	for idx in range(_cliff_amber_lights.size()):
		var ol := _cliff_amber_lights[idx]
		if is_instance_valid(ol):
			ol.light_energy = 0.46 + sin(_elapsed * 2.1 + float(idx) * 1.4) * 0.06

	if is_instance_valid(_cinematic_caldera_light):
		_cinematic_caldera_light.light_energy = 3.8 + sin(_elapsed * 2.2) * 0.65
	for li in range(_cinematic_lantern_lights.size()):
		var ol := _cinematic_lantern_lights[li]
		if is_instance_valid(ol):
			ol.light_energy = 1.75 + sin(_elapsed * 3.1 + float(li) * 1.7) * 0.25

	if is_instance_valid(_legendary_sprite):
		var breath := sin(_elapsed * 2.8) * 0.03
		var roar_sc := 1.0 + clampf(_roar_flash_t * 0.25, 0.0, 0.18)
		_legendary_sprite.scale = Vector3((1.0 - breath * 0.5) * roar_sc, (1.0 + breath) * roar_sc, 1.0)
		_legendary_sprite.position.y = 0.82 + sin(_elapsed * 1.9) * 0.08
	if _roar_flash_t > 0.0:
		_roar_flash_t = maxf(0.0, _roar_flash_t - delta)
		if is_instance_valid(_altar_light):
			_altar_light.light_energy = 2.6 + _roar_flash_t * 6.5
	elif is_instance_valid(_altar_light):
		_altar_light.light_energy = 2.5 + sin(_elapsed * 3.2) * 0.4

	if not is_instance_valid(camera) or external_camera_control:
		return

	var shake_vec := Vector3.ZERO
	if _shake_amp > 0.01 and TrainerSettings.screen_shake_enabled:
		_shake_amp = maxf(0.0, _shake_amp - delta * 0.72)
		shake_vec = Vector3(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp), 0.0)

	_apply_cinematic_camera(shake_vec)


func _apply_cinematic_camera(shake_vec: Vector3) -> void:
	if not is_instance_valid(camera):
		return
	# Opening Cinematic 3-Beat Real-Time HD-2D 3D Camera Choreography (14.0s B2W2 cold open)
	if _cinematic_beat == 1:
		# Beat 1 (The Ancient Spark): Calm elevated drift over the Worldhearth sunset vista
		var t1 := _cinematic_override_progress if _cinematic_override_progress >= 0.0 else clampf(_cinematic_beat_elapsed / 4.2, 0.0, 1.0)
		camera.position = Vector3(lerpf(-1.6, -1.2, t1), 2.45, 9.2) + shake_vec
		camera.look_at(Vector3(lerpf(-0.8, -0.5, t1), 0.95, -8.5), Vector3.UP)
	elif _cinematic_beat == 2:
		# Beat 2 (Kindle Isles · Worldhearth): Smooth elevated zero-blur parallax pan framing the jagged
		# basalt cliff overlook, shimmering coastal inlet, twin waterfalls, pterosaurs & smoking Worldhearth caldera!
		var raw_t2 := _cinematic_override_progress if _cinematic_override_progress >= 0.0 else clampf(_cinematic_beat_elapsed / 5.2, 0.0, 1.0)
		if _cableway:
			_cableway.pose(raw_t2)
		var t2 := raw_t2 * raw_t2 * (3.0 - 2.0 * raw_t2)
		camera.position = Vector3(lerpf(-1.35, 1.25, t2), lerpf(2.38, 2.16, t2), lerpf(9.25, 8.65, t2)) + shake_vec
		camera.look_at(Vector3(lerpf(-0.55, 0.65, t2), lerpf(0.88, 0.72, t2), -8.5), Vector3.UP)
	else:
		# Beat 3 (Starters & Apex Anomaly Tease): Dramatic centered push-in over the sunset caldera vista
		var raw_t3 := _cinematic_override_progress if _cinematic_override_progress >= 0.0 else clampf(_cinematic_beat_elapsed / 4.2, 0.0, 1.0)
		var t3 := 1.0 - pow(1.0 - raw_t3, 2.0)
		camera.position = Vector3(lerpf(0.4, 0.0, t3), lerpf(2.30, 2.05, t3), lerpf(9.10, 8.20, t3)) + shake_vec
		camera.look_at(Vector3(0.0, 0.90, -8.5), Vector3.UP)


func _process_parallax_vista_layers() -> void:
	## Shared live animation for soaring pterosaurs, pulsing ridge amber crystals & caldera crater glow.
	for p_entry in _soaring_pterosaurs:
		var psp: Sprite3D = p_entry.get("sprite") as Sprite3D
		if not is_instance_valid(psp):
			continue
		var speed: float = float(p_entry.get("speed", 1.1))
		var span: float = float(p_entry.get("span", 24.0))
		var base_y: float = float(p_entry.get("base_y", 4.0))
		var base_z: float = float(p_entry.get("base_z", -26.0))
		var ph: float = float(p_entry.get("phase", 0.0))
		var dir_sign: float = float(p_entry.get("dir", 1.0))
		var u := fmod(_elapsed * speed * 0.045 + ph, 1.0)
		var px := lerpf(-span, span, u) if dir_sign > 0.0 else lerpf(span, -span, u)
		var py := base_y + sin(_elapsed * 1.15 + ph * 6.28) * 0.42
		psp.position = Vector3(px, py, base_z)
		psp.flip_h = (dir_sign < 0.0)
		psp.frame = int(floorf(_elapsed * 3.2 + ph * 8.0)) % 2

	for ridx in range(_ridge_crystal_glints.size()):
		var gsp := _ridge_crystal_glints[ridx]
		if is_instance_valid(gsp):
			var gp := 0.5 + 0.5 * sin(_elapsed * 2.2 + float(ridx) * 1.65)
			var c_col := Color(1.0, lerpf(0.74, 0.90, gp), lerpf(0.28, 0.46, gp), lerpf(0.26, 0.56, gp))
			gsp.modulate = c_col
			if gsp.material_override is StandardMaterial3D:
				(gsp.material_override as StandardMaterial3D).albedo_color = c_col
			var gsc := 0.90 + 0.22 * gp
			gsp.scale = Vector3(gsc, gsc, 1.0)
	if is_instance_valid(_panorama_crater_glow):
		var cp := 0.5 + 0.5 * sin(_elapsed * 2.6)
		var cr_col := Color(1.0, lerpf(0.56, 0.74, cp), 0.20, lerpf(0.26, 0.50, cp))
		_panorama_crater_glow.modulate = cr_col
		if _panorama_crater_glow.material_override is StandardMaterial3D:
			(_panorama_crater_glow.material_override as StandardMaterial3D).albedo_color = cr_col


func _process_title_diorama(delta: float) -> void:
	# Gentle breathing & happy idle hops on the featured cliff creatures
	for entry in _featured_entries:
		var sp: Sprite3D = entry.get("sprite") as Sprite3D
		if not is_instance_valid(sp):
			continue
		var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
		var ph: float = float(entry.get("phase", 0.0))
		var breath := sin(_elapsed * 2.5 + ph) * 0.032
		# Periodic cheerful micro-hop every ~4.5s (staggered per starter)
		var hop_cycle := fmod(_elapsed * 0.24 + ph * 0.31, 1.0)
		var hop_y := 0.0
		if hop_cycle < 0.09:
			hop_y = sin((hop_cycle / 0.09) * PI) * 0.18
		sp.scale = Vector3(1.0 - breath * 0.45, 1.0 + breath + hop_y * 0.14, 1.0)
		sp.position = Vector3(base_pos.x, base_pos.y + hop_y, base_pos.z)

		# Contact shadow tightens & softens naturally during cheerful idle hops
		var sh: MeshInstance3D = entry.get("shadow") as MeshInstance3D
		if is_instance_valid(sh):
			var sh_scale := clampf(1.0 - hop_y * 0.90, 0.74, 1.0)
			sh.scale = Vector3(sh_scale, sh_scale, 1.0)
			if sh.material_override is StandardMaterial3D:
				var base_a: float = float(entry.get("shadow_base_alpha", 0.88))
				(sh.material_override as StandardMaterial3D).albedo_color.a = base_a * sh_scale

	# Subtle warm ember pulse on cliff amber crystals, distant Basalt Haven harbor lanterns, and volcano crater glow
	for idx in range(_cliff_amber_lights.size()):
		var ol := _cliff_amber_lights[idx]
		if is_instance_valid(ol):
			ol.light_energy = 0.46 + sin(_elapsed * 2.1 + float(idx) * 1.4) * 0.06
	for hidx in range(_harbor_lantern_lights.size()):
		var hol := _harbor_lantern_lights[hidx]
		if is_instance_valid(hol):
			hol.light_energy = 1.32 + sin(_elapsed * 3.0 + float(hidx) * 1.9) * 0.22
	if is_instance_valid(_volcano_glow_light):
		_volcano_glow_light.light_energy = 2.8 + sin(_elapsed * 1.8) * 0.45

	# Distant soaring Legendary silhouette circling majestically high above Worldhearth's caldera
	if is_instance_valid(_soaring_legendary):
		var orbit_t := _elapsed * 0.28
		var prev_x := _soaring_legendary.position.x
		var next_x := _soaring_legendary_center.x + cos(orbit_t) * 5.2
		var next_y := _soaring_legendary_center.y + sin(orbit_t * 2.0) * 0.65
		var next_z := _soaring_legendary_center.z + sin(orbit_t) * 2.4
		_soaring_legendary.position = Vector3(next_x, next_y, next_z)
		_soaring_legendary.flip_h = (next_x < prev_x)
		_soaring_legendary.rotation_degrees.z = clampf((next_x - prev_x) * -28.0, -7.5, 7.5)

	# Animate soaring pterosaur silhouettes, ridge amber crystal halos & volcano crater ember pulse
	_process_parallax_vista_layers()

	if not is_instance_valid(camera) or external_camera_control:
		return

	var shake_vec := Vector3.ZERO
	if _shake_amp > 0.01:
		_shake_amp = maxf(0.0, _shake_amp - delta * 0.85)
		shake_vec = Vector3(randf_range(-_shake_amp, _shake_amp), randf_range(-_shake_amp, _shake_amp), 0.0)

	# Gentle ~0.28m slow parallax breathing across the multi-layer sunset vista
	var drift_x := sin(_elapsed * 0.28) * 0.28
	var drift_y := cos(_elapsed * 0.21) * 0.06

	# Stage 1 (w=0): Heroic full-bleed vista framing Kindlony on the mossy basalt ledge, glowing crystals,
	#                twin animated cliff waterfalls, smoking volcano peak, and soaring pterosaurs!
	# Stage 2 (w=1): Gently adjusts framing so the full smoking volcano cone, soaring pterosaurs & twin waterfalls
	#                shine cleanly in the unobstructed vista band above the carved Menu & Continue Card!
	var w := clampf(_menu_pan_weight, 0.0, 1.0)
	var base_cam := Vector3(0.0, lerpf(2.14, 2.30, w), lerpf(8.80, 9.05, w))
	var base_look := Vector3(0.0, lerpf(1.02, 1.24, w), -8.0)

	camera.position = base_cam + Vector3(drift_x, drift_y, 0.0) + shake_vec
	camera.look_at(base_look + Vector3(drift_x * 0.22, 0.0, 0.0), Vector3.UP)
