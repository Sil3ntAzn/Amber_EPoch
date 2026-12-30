class_name HD2DLegendaryShrineStage
extends Node3D

## True HD-2D 3D Legendary Shrine Stage Renderer (res://scripts/hd2d/hd2d_legendary_shrine_stage.gd).
## Replaces flat 2D BuildingInterior drawings with handcrafted 3D pixel-textured shrines
## (strictly TEXTURE_FILTER_NEAREST) blending iconic mainline Pokémon Legendary chambers
## with Amber Epoch's carved basalt, glowing amber seams, ammonite/fossil reliefs, prehistoric
## ferns/cycads, and aged-bronze relic pedestals!
##
## Features:
##  - 5 bespoke 3D biome layouts:
##      volcanic_magma_cavern  (Stepped obsidian magma-pool cavern — Groudon / Worldhearth)
##      sky_pillar_summit      (Windswept broken sky-pillar colonnade — Rayquaza / Drakeperch)
##      permafrost_chasm       (Crystalline glacial spires chasm — Kyurem / Frosthearth)
##      ancient_columned_ruin  (Fluted basalt temple + amber clockwork dais — Dialga / Giratina / Mewtwo)
##      abyssal_sea_cave       (Flooded sapphire sea-cavern + tidal stairs — Kyogre / Jirachi)
##  - Animated overworld Legendary Sprite3D with grounded contact shadow, rotating rune aura,
##    dynamic OmniLight3D, and biome-reactive GPUParticles3D.
##  - Smooth inner-walkway approach camera tilt/pan framing the looming Legendary ahead.
##  - Signature 3D awakening animations (rise_magma, descend_sky, emerge_frost, flare_primal, breach_abyss)
##    with camera shake and dynamic light pulse!

const PIXELS_PER_METER: float = 16.0

var chamber_ref: Node = null
var biome_layout: String = "volcanic_magma_cavern"
var species_id: String = "groudon"
var accent_color: Color = Color("#F4A236")
var secondary_color: Color = Color("#FF5A24")

var world_env: WorldEnvironment = null
var sun_light: DirectionalLight3D = null
var camera: Camera3D = null
var altar_light: OmniLight3D = null
var entrance_pulse_light: OmniLight3D = null
var relic_crystal_mesh: MeshInstance3D = null
var _relic_pedestal_root: Node3D = null
var boss_sprite_3d: Sprite3D = null
var boss_shadow_3d: MeshInstance3D = null
var boss_aura_ring_3d: MeshInstance3D = null
var player_sprite_3d: Sprite3D = null
var follower_sprite_3d: Sprite3D = null
var shockwave_ring_3d: MeshInstance3D = null
var _env_particles: GPUParticles3D = null
var _boss_ember_particles: GPUParticles3D = null
var _pillar_vfx: AltarPillarVFX = null
var _altar_spiral_mat: ShaderMaterial = null
var _boss_underglow_light: OmniLight3D = null
var _heat_shimmer_layer: CanvasLayer = null

var _t: float = 0.0
var _boss_base_pos: Vector3 = Vector3(0.0, 0.78, -2.55)
var _boss_anim_offset: Vector3 = Vector3.ZERO
var _boss_anim_scale: float = 1.0
var _boss_visible: bool = true
var _approach_blend: float = 0.0
var _cutscene_focus_blend: float = 0.0
var _shake_trauma: float = 0.0
var _pulse_energy: float = 0.0
var _shockwave_t: float = 0.0
var _mat_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()

# Modern-Era Cinematic Director Overrides & Physical 3D Seal Set-Pieces
var _cinematic_cam_override: bool = false
var _cinematic_cam_pos: Vector3 = Vector3(0.0, 7.6, 11.4)
var _cinematic_cam_rot_deg: Vector3 = Vector3(-31.0, 0.0, 0.0)
var _cinematic_cam_fov: float = 31.5
var _cinematic_show_player: bool = false
var _cinematic_player_pos_override: Vector3 = Vector3.ZERO
var _cinematic_has_player_pos_override: bool = false
var _player_knockback_offset: Vector3 = Vector3.ZERO
var _player_brace_scale: Vector3 = Vector3.ONE
var _boss_flare_mat: ShaderMaterial = null
var _boss_is_shiny: bool = false
var _boss_shiny_data: Resource = null
var _boss_shiny_shader_mat: ShaderMaterial = null
var _boss_rearing_active: bool = false
var _shiny_starburst_root: Node3D = null
var _cinematic_vfx_root: Node3D = null
var _seal_rune_rings: Array[MeshInstance3D] = []
var _seal_chains: Array[Node3D] = []
var _energy_pillar_node: Node3D = null
var _monolith_prism_root: Node3D = null
var _monolith_crack_mats: Array[StandardMaterial3D] = []
var _monolith_body_mat: StandardMaterial3D = null
var _world_shift_steps: Array[Node3D] = []
var _active_shards: Array[Dictionary] = []
var _base_env_snapshot: Dictionary = {}


func setup_from_chamber(chamber: Node, p_biome_layout: String, p_species_id: String, p_accent: Color, p_secondary: Color) -> void:
	chamber_ref = chamber
	biome_layout = p_biome_layout.strip_edges().to_lower()
	species_id = p_species_id.strip_edges().to_lower()
	accent_color = p_accent
	secondary_color = p_secondary
	_rng.seed = hash(biome_layout + ":" + species_id)

	_setup_environment_and_camera()
	_build_base_sanctuary_dais()
	_build_biome_architecture()
	_build_prehistoric_amber_accents()
	_build_relic_pedestal()
	_build_legendary_actor()
	_build_player_and_follower_actors()
	_build_biome_particles()
	_build_volcanic_heat_shimmer()
	_sync_actors_from_2d(0.0)
	_update_visual_animations(0.0)
	_update_camera(0.0)


func _exit_tree() -> void:
	if is_instance_valid(_heat_shimmer_layer):
		_heat_shimmer_layer.queue_free()
		_heat_shimmer_layer = null


func set_boss_visible(is_vis: bool) -> void:
	_boss_visible = is_vis
	if is_instance_valid(boss_sprite_3d):
		boss_sprite_3d.visible = is_vis
	if is_instance_valid(boss_shadow_3d):
		boss_shadow_3d.visible = is_vis
	if is_instance_valid(boss_aura_ring_3d):
		boss_aura_ring_3d.visible = is_vis
	if is_instance_valid(altar_light):
		altar_light.light_energy = 2.4 if is_vis else 0.5


func set_relic_inserted(inserted: bool) -> void:
	if is_instance_valid(relic_crystal_mesh):
		relic_crystal_mesh.visible = inserted


func set_cutscene_camera_focus(enabled: bool) -> void:
	_cutscene_focus_blend = 1.0 if enabled else 0.0


func add_camera_shake(trauma: float) -> void:
	_shake_trauma = clampf(_shake_trauma + trauma, 0.0, 1.0)


func trigger_awakening_pulse(energy: float = 7.0) -> void:
	_pulse_energy = energy
	_shockwave_t = 1.0


func set_showcase_awakened_pose() -> void:
	## Deterministic dramatic showcase pose at the peak of the roar (camera tilted up over
	## the smooth circular amphitheater, glowing magma spiral & flaming bronze braziers!).
	_approach_blend = 1.0
	_cutscene_focus_blend = 1.0
	_pulse_energy = 4.2
	_shockwave_t = 0.0
	_boss_anim_offset = Vector3(0.0, 0.02, 0.0)
	_boss_anim_scale = 1.06
	set_relic_inserted(true)
	if is_instance_valid(player_sprite_3d):
		player_sprite_3d.visible = false
	if is_instance_valid(follower_sprite_3d):
		follower_sprite_3d.visible = false
	_sync_actors_from_2d(0.0)
	_update_visual_animations(0.0)
	_update_camera(0.0)


func play_signature_entrance_vfx(style: String, instant: bool = false) -> void:
	## Signature mainline-style 3D Legendary awakening choreography!
	if instant or not is_inside_tree():
		_boss_anim_offset = Vector3.ZERO
		_boss_anim_scale = 1.0
		trigger_awakening_pulse(5.5)
		return

	var st := style.strip_edges().to_lower()
	_cutscene_focus_blend = 1.0
	set_relic_inserted(true)

	match st:
		"descend_sky":
			# Swoops down from high above the Sky-Spine Pillar with emerald ozone flare!
			_boss_anim_offset = Vector3(0.0, 6.2, -1.2)
			_boss_anim_scale = 0.85
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			tw.tween_property(self, "_boss_anim_offset", Vector3.ZERO, 0.52)
			tw.parallel().tween_property(self, "_boss_anim_scale", 1.12, 0.52)
			await tw.finished
			add_camera_shake(0.85)
			trigger_awakening_pulse(8.0)
			var tw2 := create_tween()
			tw2.tween_property(self, "_boss_anim_scale", 1.0, 0.22)
			await tw2.finished
		"rise_magma", "breach_abyss":
			# Trembles and surges upward out of molten magma / abyssal surge!
			_boss_anim_offset = Vector3(0.0, -2.0, 0.0)
			_boss_anim_scale = 0.72
			add_camera_shake(0.65)
			trigger_awakening_pulse(6.5)
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "_boss_anim_offset", Vector3(0.0, 0.20, 0.0), 0.62)
			tw.parallel().tween_property(self, "_boss_anim_scale", 1.08, 0.62)
			await tw.finished
			add_camera_shake(0.75)
			trigger_awakening_pulse(8.5)
			var tw2 := create_tween()
			tw2.tween_property(self, "_boss_anim_offset", Vector3.ZERO, 0.22)
			tw2.parallel().tween_property(self, "_boss_anim_scale", 1.0, 0.22)
			await tw2.finished
		"emerge_frost":
			# Shatters glacial stasis in a freezing flash!
			_boss_anim_scale = 0.92
			add_camera_shake(0.50)
			trigger_awakening_pulse(7.0)
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "_boss_anim_scale", 1.10, 0.45)
			await tw.finished
			add_camera_shake(0.70)
			var tw2 := create_tween()
			tw2.tween_property(self, "_boss_anim_scale", 1.0, 0.20)
			await tw2.finished
		_:
			# "flare_primal": Temporal / Astral primal aura surge + dynamic light explosion!
			add_camera_shake(0.60)
			trigger_awakening_pulse(8.5)
			var tw := create_tween()
			tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(self, "_boss_anim_offset", Vector3(0.0, 0.35, 0.0), 0.35)
			tw.parallel().tween_property(self, "_boss_anim_scale", 1.12, 0.35)
			await tw.finished
			add_camera_shake(0.70)
			var tw2 := create_tween()
			tw2.tween_property(self, "_boss_anim_offset", Vector3.ZERO, 0.28)
			tw2.parallel().tween_property(self, "_boss_anim_scale", 1.0, 0.28)
			await tw2.finished


func _process(delta: float) -> void:
	_t += delta
	if _shake_trauma > 0.0:
		_shake_trauma = maxf(0.0, _shake_trauma - delta * 1.9)
	if _pulse_energy > 0.0:
		_pulse_energy = maxf(0.0, _pulse_energy - delta * 6.5)
	if _shockwave_t > 0.0:
		_shockwave_t = maxf(0.0, _shockwave_t - delta * 1.8)

	_sync_actors_from_2d(delta)
	_update_visual_animations(delta)
	_update_active_shards(delta)
	_update_camera(delta)


func _setup_environment_and_camera() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "ShrineWorldEnvironment"
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 0.92
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 11.0
	env.fog_depth_end = 30.0

	var bg_col := Color(0.09, 0.05, 0.06)
	var amb_col := Color(0.45, 0.28, 0.22)
	var sun_col := Color(1.0, 0.78, 0.54)
	var sun_energy := 1.15
	match biome_layout:
		"volcanic_magma_cavern":
			bg_col = Color(0.12, 0.045, 0.035)
			amb_col = Color(0.56, 0.25, 0.16)
			sun_col = Color(1.0, 0.72, 0.42)
			sun_energy = 1.20
		"sky_pillar_summit":
			bg_col = Color(0.16, 0.26, 0.34)
			amb_col = Color(0.50, 0.68, 0.66)
			sun_col = Color(0.95, 0.98, 0.84)
			sun_energy = 1.45
		"solar_amber_ziggurat":
			bg_col = Color(0.18, 0.08, 0.08)
			amb_col = Color(0.72, 0.46, 0.28)
			sun_col = Color(1.0, 0.85, 0.54)
			sun_energy = 1.48
		"permafrost_chasm":
			bg_col = Color(0.03, 0.06, 0.14)
			amb_col = Color(0.36, 0.64, 0.88)
			sun_col = Color(0.84, 0.96, 1.0)
			sun_energy = 1.32
		"abyssal_sea_cave":
			bg_col = Color(0.04, 0.09, 0.16)
			amb_col = Color(0.24, 0.50, 0.68)
			sun_col = Color(0.68, 0.92, 1.0)
			sun_energy = 1.10
		_: # ancient_columned_ruin
			bg_col = Color(0.04, 0.025, 0.09)
			amb_col = Color(0.46, 0.38, 0.56)
			sun_col = Color(1.0, 0.86, 0.64)
			sun_energy = 1.25

	env.background_mode = Environment.BG_COLOR
	env.background_color = bg_col
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb_col
	env.ambient_light_energy = 0.78
	env.fog_light_color = bg_col.lightened(0.20)
	env.fog_density = 0.18 if biome_layout == "permafrost_chasm" else 0.48
	if biome_layout == "permafrost_chasm":
		env.fog_depth_begin = 22.0
		env.fog_depth_end = 58.0
	world_env.environment = env

	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = false # Preserve razor-sharp TEXTURE_FILTER_NEAREST HD-2D crispness
	world_env.camera_attributes = attrs
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "ShrineKeyLight"
	sun_light.light_color = sun_col
	sun_light.light_energy = sun_energy
	sun_light.shadow_enabled = true
	sun_light.rotation_degrees = Vector3(-48.0, 26.0, 0.0)
	add_child(sun_light)

	camera = Camera3D.new()
	camera.name = "ShrineHD2DCamera"
	camera.fov = 31.5
	camera.position = Vector3(0.0, 7.2, 10.6)
	camera.rotation_degrees = Vector3(-31.0, 0.0, 0.0)
	camera.current = true
	add_child(camera)
	if PixelArtEnforcer != null:
		PixelArtEnforcer.attach_gen5_pixel_outline_pass(self)


func _load_pixel_mat(tex_path: String, tint: Color = Color.WHITE, uv_scale: Vector3 = Vector3.ONE, roughness: float = 0.90, emissive_col: Color = Color(0, 0, 0, 0), emissive_energy: float = 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s_%.2f_%s_%.2f" % [tex_path, tint.to_html(false), str(uv_scale), roughness, emissive_col.to_html(false), emissive_energy]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		var tex := ResourceLoader.load(tex_path) as Texture2D
		if tex != null:
			mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = roughness
	mat.metallic = 0.08
	if emissive_energy > 0.01:
		mat.emission_enabled = true
		mat.emission = emissive_col
		mat.emission_energy_multiplier = emissive_energy
	_mat_cache[key] = mat
	return mat


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, cast_sh: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, segs: int, pos: Vector3, mat: Material, cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_base_sanctuary_dais() -> void:
	var audio_def := LegendaryShrineRegistry.get_biome_audio_defaults(biome_layout)
	var floor_tex := str(audio_def.get("floor_tex", "res://assets/tiles/legendary_shrines/floor_ancient_ruin.png"))
	var floor_tint := Color("#746B8E") if biome_layout == "ancient_columned_ruin" else Color.WHITE
	var floor_uv := Vector3(7.0, 10.0, 1.0) if biome_layout == "ancient_columned_ruin" else Vector3(4.5, 4.5, 1.0)
	var floor_mat := _load_pixel_mat(floor_tex, floor_tint, floor_uv, 0.90)
	var step_riser_mat := _load_pixel_mat(
		"res://assets/tiles/legendary_shrines/altar_step_riser.png",
		Color("#7E7692") if biome_layout == "ancient_columned_ruin" else Color.WHITE,
		Vector3(6.0, 1.0, 1.0),
		0.88
	)
	var basalt_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#7C7A8C"), Vector3(2.0, 1.0, 1.0), 0.90)
	var bronze_mat := _load_pixel_mat("", Color("#865E38"), Vector3.ONE, 0.48)
	bronze_mat.metallic = 0.50
	var amber_seam_mat := _load_pixel_mat("", Color("#C874E8") if biome_layout == "ancient_columned_ruin" else Color("#F4A236"), Vector3.ONE, 0.30, Color("#B454E0") if biome_layout == "ancient_columned_ruin" else Color("#F4A236"), 1.35)

	# 1. Stepped Approach Causeway (player walks north along z = +5.2 -> +1.6)
	var causeway_z := 3.6 if biome_layout == "volcanic_magma_cavern" else 3.45
	var causeway_len := 6.2 if biome_layout == "volcanic_magma_cavern" else 5.8
	var causeway_w := 4.8 if biome_layout == "volcanic_magma_cavern" else 3.8
	_add_box(self, Vector3(causeway_w, 0.42, causeway_len), Vector3(0.0, -0.21, causeway_z), floor_mat, false)
	for sx: float in [-causeway_w * 0.5 - 0.08, causeway_w * 0.5 + 0.08]:
		_add_box(self, Vector3(0.18, 0.12, causeway_len), Vector3(sx, 0.04, causeway_z), bronze_mat, false)
		_add_box(self, Vector3(0.06, 0.04, causeway_len - 0.3), Vector3(sx * 0.93, 0.02, causeway_z), amber_seam_mat, false)

	if biome_layout == "volcanic_magma_cavern":
		# ======================================================================
		# SMOOTH MULTI-TIERED CIRCULAR STONE AMPHITHEATER DAIS (64 SEGMENTS!)
		# Zero angular octagonal/polygonal facets — concentric carved rings,
		# recessed golden magma seams, and luminous animated central spiral!
		# ======================================================================
		var altar_c := Vector3(0.0, 0.0, -2.55)

		# Tier 1: Wide submerged volcanic foundation ring rising smoothly out of the magma lake
		_add_cyl(self, 4.92, 5.26, 0.62, 64, altar_c + Vector3(0.0, -0.26, 0.0), step_riser_mat, true)
		var tier1_rim := MeshInstance3D.new()
		var t1_tm := TorusMesh.new()
		t1_tm.inner_radius = 4.78
		t1_tm.outer_radius = 4.98
		t1_tm.rings = 64
		t1_tm.ring_segments = 16
		tier1_rim.mesh = t1_tm
		tier1_rim.position = altar_c + Vector3(0.0, 0.04, 0.0)
		tier1_rim.material_override = bronze_mat
		add_child(tier1_rim)

		# Glowing recessed magma moat seam circling between Tier 1 & Tier 2
		var seam1 := MeshInstance3D.new()
		var s1_tm := TorusMesh.new()
		s1_tm.inner_radius = 4.44
		s1_tm.outer_radius = 4.64
		s1_tm.rings = 64
		s1_tm.ring_segments = 12
		seam1.mesh = s1_tm
		seam1.position = altar_c + Vector3(0.0, 0.08, 0.0)
		seam1.material_override = amber_seam_mat
		add_child(seam1)

		# Tier 2: Concentric carved stone amphitheater step ring
		_add_cyl(self, 4.30, 4.48, 0.36, 64, altar_c + Vector3(0.0, 0.22, 0.0), step_riser_mat, true)
		var tier2_rim := MeshInstance3D.new()
		var t2_tm := TorusMesh.new()
		t2_tm.inner_radius = 4.18
		t2_tm.outer_radius = 4.35
		t2_tm.rings = 64
		t2_tm.ring_segments = 16
		tier2_rim.mesh = t2_tm
		tier2_rim.position = altar_c + Vector3(0.0, 0.40, 0.0)
		tier2_rim.material_override = bronze_mat
		add_child(tier2_rim)

		# Tier 3: Elevated Ceremonial Circular Altar Platform (smooth 64-segment stone & cast-bronze rim!)
		_add_cyl(self, 3.82, 3.96, 0.30, 64, altar_c + Vector3(0.0, 0.51, 0.0), step_riser_mat, true)
		var tier3_rim := MeshInstance3D.new()
		var t3_tm := TorusMesh.new()
		t3_tm.inner_radius = 3.74
		t3_tm.outer_radius = 3.90
		t3_tm.rings = 64
		t3_tm.ring_segments = 16
		tier3_rim.mesh = t3_tm
		tier3_rim.position = altar_c + Vector3(0.0, 0.655, 0.0)
		tier3_rim.material_override = bronze_mat
		add_child(tier3_rim)

		# Seamless Top Disc mapped with 16-bit carved concentric basalt rings, ancient glyphs,
		# volcanic scrollwork & animated golden-amber magma spiral channel (`shrine_magma_spiral.gdshader`)!
		var top_disc := MeshInstance3D.new()
		top_disc.name = "CircularAltarMagmaSpiralDisc"
		var dpm := PlaneMesh.new()
		dpm.size = Vector2(7.66, 7.66)
		top_disc.mesh = dpm
		top_disc.position = altar_c + Vector3(0.0, 0.668, 0.0)
		var spiral_sh := ResourceLoader.load("res://shaders/shrine/shrine_magma_spiral.gdshader") as Shader
		if spiral_sh != null:
			_altar_spiral_mat = ShaderMaterial.new()
			_altar_spiral_mat.shader = spiral_sh
			_altar_spiral_mat.set_shader_parameter("albedo_tex", ResourceLoader.load("res://assets/tiles/legendary_shrines/altar_amphitheater_top.png"))
			_altar_spiral_mat.set_shader_parameter("magma_mask_tex", ResourceLoader.load("res://assets/tiles/legendary_shrines/altar_magma_mask.png"))
			_altar_spiral_mat.set_shader_parameter("emission_strength", 1.85)
			top_disc.material_override = _altar_spiral_mat
		else:
			top_disc.material_override = _load_pixel_mat("res://assets/tiles/legendary_shrines/altar_amphitheater_top.png", Color.WHITE, Vector3.ONE, 0.82)
		top_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(top_disc)
	elif biome_layout == "solar_amber_ziggurat":
		# Stepped Mesoamerican Obsidian & Hammered-Gold Ziggurat Pyramid Terraces beneath the Sun-Calendar Medallion!
		var obs_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#9A8CA0"), Vector3(4.5, 4.5, 1.0), 0.86)
		var obs_step_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#7C6E84"), Vector3(3.5, 1.0, 1.0), 0.88)
		var gold_trim := _load_pixel_mat("", Color("#B8822A"), Vector3.ONE, 0.40, Color("#D89A30"), 0.06)
		gold_trim.metallic = 0.58
		var jade_inlay := _load_pixel_mat("", Color("#24A88E"), Vector3.ONE, 0.32, Color("#30CAA8"), 0.38)
		# Tier 1: Wide stepped carved-obsidian ziggurat base with perimeter hammered-gold cornice edge (top surface stays dark carved obsidian!)
		_add_box(self, Vector3(9.46, 0.09, 8.86), Vector3(0.0, 0.14, -2.55), gold_trim, false)
		_add_box(self, Vector3(9.28, 0.36, 8.68), Vector3(0.0, 0.06, -2.55), obs_mat, false)
		# Tier 2: Mid ziggurat terrace step with perimeter gold trim & turquoise-jade ceremonial inlay band (top stays dark carved obsidian!)
		_add_box(self, Vector3(8.38, 0.07, 7.98), Vector3(0.0, 0.40, -2.55), gold_trim, false)
		_add_box(self, Vector3(8.42, 0.035, 8.02), Vector3(0.0, 0.35, -2.55), jade_inlay, false)
		_add_box(self, Vector3(8.20, 0.28, 7.80), Vector3(0.0, 0.33, -2.55), obs_mat, false)
		# Tier 3: Circular temple crown supporting the carved Aztec Sun-Calendar Medallion
		_add_cyl(self, 3.84, 4.02, 0.24, 64, Vector3(0.0, 0.54, -2.55), obs_step_mat, false)
		var z_rim := MeshInstance3D.new()
		var z_tm := TorusMesh.new()
		z_tm.inner_radius = 3.74
		z_tm.outer_radius = 3.92
		z_tm.rings = 64
		z_tm.ring_segments = 16
		z_rim.mesh = z_tm
		z_rim.position = Vector3(0.0, 0.645, -2.55)
		z_rim.material_override = gold_trim
		add_child(z_rim)
	else:
		# Smooth concentric circular stone temple dais (64 segments — zero blocky stair boxes!)
		_add_cyl(self, 4.18, 4.46, 0.34, 64, Vector3(0.0, 0.14, -2.55), step_riser_mat, false)
		_add_cyl(self, 3.68, 3.98, 0.58, 64, Vector3(0.0, 0.30, -2.55), step_riser_mat, false)
		_add_cyl(self, 3.44, 3.54, 0.12, 64, Vector3(0.0, 0.59, -2.55), floor_mat, false)
		var rim_t := MeshInstance3D.new()
		var rtm := TorusMesh.new()
		rtm.inner_radius = 3.56
		rtm.outer_radius = 3.72
		rtm.rings = 64
		rtm.ring_segments = 14
		rim_t.mesh = rtm
		rim_t.position = Vector3(0.0, 0.625, -2.55)
		rim_t.material_override = bronze_mat
		add_child(rim_t)


func _build_biome_architecture() -> void:
	var pillar_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color.WHITE, Vector3(1.5, 2.0, 1.0), 0.86)
	var bronze_mat := _load_pixel_mat("", Color("#8C6239"), Vector3.ONE, 0.48)
	var amber_glow := _load_pixel_mat("", Color("#F4A236"), Vector3.ONE, 0.25, Color("#F4A236"), 2.4)

	match biome_layout:
		"volcanic_magma_cavern":
			# 1. Animated Dual-Layer Molten Magma Sea surrounding the circular amphitheater!
			var lake := MeshInstance3D.new()
			lake.name = "VolcanicMagmaLake"
			var lpm := PlaneMesh.new()
			lpm.size = Vector2(48.0, 48.0)
			lake.mesh = lpm
			lake.position = Vector3(0.0, -0.56, -2.0)
			var lake_sh := ResourceLoader.load("res://shaders/shrine/shrine_magma_lake.gdshader") as Shader
			if lake_sh != null:
				var lmat := ShaderMaterial.new()
				lmat.shader = lake_sh
				lmat.set_shader_parameter("magma_tex", ResourceLoader.load("res://assets/tiles/legendary_shrines/magma_lake_seamless.png"))
				lmat.set_shader_parameter("uv_tiling", 6.8)
				lmat.set_shader_parameter("emission_strength", 1.35)
				lake.material_override = lmat
			else:
				lake.material_override = _load_pixel_mat("res://assets/tiles/legendary_shrines/magma_lake_seamless.png", Color.WHITE, Vector3(8.0, 8.0, 1.0), 0.30, Color("#FF5818"), 1.6)
			add_child(lake)

			# 2. Curved Obsidian Volcanic Cavern Amphitheater Backdrop Wall (smooth 48-seg arc, zero boxy cubes!)
			var wall_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/cavern_wall_basalt.png", Color("#907470"), Vector3(6.0, 1.4, 1.0), 0.94, Color("#7A2610"), 0.16)
			wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			var cavern_wall := MeshInstance3D.new()
			cavern_wall.name = "VolcanicCavernBackdropWall"
			var cw_cyl := CylinderMesh.new()
			cw_cyl.top_radius = 17.5
			cw_cyl.bottom_radius = 16.8
			cw_cyl.height = 12.5
			cw_cyl.radial_segments = 48
			cw_cyl.cap_top = false
			cw_cyl.cap_bottom = false
			cavern_wall.mesh = cw_cyl
			cavern_wall.position = Vector3(0.0, 5.0, -2.55)
			cavern_wall.material_override = wall_mat
			cavern_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(cavern_wall)

			# Distant sculpted volcanic basalt cliff ribs breaking up the cavern wall silhouette
			var cliff_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/cavern_wall_basalt.png", Color("#56403E"), Vector3(2.0, 1.8, 1.0), 0.95)
			for ci in range(-4, 5):
				var ang := float(ci) * 0.34
				var rx := sin(ang) * 10.8
				var rz := -2.55 - cos(ang) * 8.8
				var ch := 6.6 + absf(sin(float(ci) * 1.9)) * 3.0
				_add_cyl(self, 0.95, 1.65, ch, 20, Vector3(rx, ch * 0.5 - 0.6, rz), cliff_mat, false)

			# 3. Modular AltarPillarVFX: 6 Curved Volumetric Lava Cascades + 6 Ornate Fluted Brazier Columns!
			_pillar_vfx = AltarPillarVFX.new()
			_pillar_vfx.name = "VolcanicAltarPillarVFX"
			add_child(_pillar_vfx)

			var altar_c := Vector3(0.0, 0.0, -2.55)
			# 6 Smooth Volumetric Cascading Lava Overflows aligned 1:1 with the 6 carved radial spillways!
			for sp_i in range(6):
				var sp_ang := deg_to_rad(30.0 + float(sp_i) * 60.0)
				_pillar_vfx.spawn_curved_lava_cascade(
					altar_c,
					sp_ang,
					3.72,   # starts right at the upper carved circular lip
					5.32,   # arcs smoothly over all 3 stone tiers into the magma lake
					0.67,   # upper altar top surface
					-0.56,  # molten magma lake splash elevation
					0.74,   # volumetric waterfall ribbon width
					sp_i
				)

			# 6 Smooth 36-Segment Fluted Basalt Columns crowned with Ornate Bronze Braziers & 3D Particle Fires!
			# Framed in a grand symmetrical crescent so all 6 roaring braziers sit completely inside the cinematic frame!
			var col_specs: Array[Array] = [
				[Vector3(-4.45, 0.0, 0.25), 1.55],
				[Vector3(4.45, 0.0, 0.25), 1.55],
				[Vector3(-5.15, 0.0, -2.25), 1.95],
				[Vector3(5.15, 0.0, -2.25), 1.95],
				[Vector3(-4.25, 0.0, -5.25), 2.35],
				[Vector3(4.25, 0.0, -5.25), 2.35],
			]
			for idx_c in range(col_specs.size()):
				var cpos: Vector3 = col_specs[idx_c][0] as Vector3
				var ch_col: float = float(col_specs[idx_c][1])
				_pillar_vfx.spawn_fluted_brazier_column(cpos, ch_col, idx_c)

		"sky_pillar_summit":
			# Handcrafted 16-bit HD-2D Sky Pillar Summit: panoramic cyclonic storm sky, organic floating mossy crags,
			# volumetric golden-emerald god-rays, curved dragon balustrade & weathered jade-stone columns (ZERO blocky cubes!)
			var sky_bg_p := "res://assets/tiles/legendary_domains/bg_sky_pillar_summit.png"
			if ResourceLoader.exists(sky_bg_p):
				var sky_tex := ResourceLoader.load(sky_bg_p) as Texture2D
				var bg_q := MeshInstance3D.new()
				bg_q.name = "SkyPillarHD2DBackdrop"
				var bqm := QuadMesh.new()
				bqm.size = Vector2(44.0, 25.0)
				bg_q.mesh = bqm
				bg_q.position = Vector3(0.0, -2.2, -14.5)
				var bmat := StandardMaterial3D.new()
				bmat.albedo_texture = sky_tex
				bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				bmat.disable_fog = true
				bg_q.material_override = bmat
				bg_q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(bg_q)

			var altar_sky_p := "res://assets/tiles/legendary_domains/altar_sky_pillar.png"
			if ResourceLoader.exists(altar_sky_p):
				var adisc := MeshInstance3D.new()
				adisc.name = "SkyPillarCircularAltarDisc"
				var apm := PlaneMesh.new()
				apm.size = Vector2(7.6, 7.6)
				adisc.mesh = apm
				adisc.position = Vector3(0.0, 0.658, -2.55)
				var amat := StandardMaterial3D.new()
				amat.albedo_texture = ResourceLoader.load(altar_sky_p) as Texture2D
				amat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				amat.disable_fog = true
				adisc.material_override = amat
				adisc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(adisc)

			for prop_spec: Array in [
				["res://assets/tiles/legendary_domains/prop_sky_dragon_balustrade.png", Vector3(0.0, 1.38, -5.05), 2.1, false],
				["res://assets/tiles/legendary_domains/prop_sky_pillar_col.png", Vector3(-3.8, 2.35, 0.45), 5.0, false],
				["res://assets/tiles/legendary_domains/prop_sky_pillar_col.png", Vector3(3.8, 2.35, 0.45), 5.0, true],
				["res://assets/tiles/legendary_domains/prop_sky_floating_crag.png", Vector3(-4.8, 2.65, -4.4), 2.1, false],
				["res://assets/tiles/legendary_domains/prop_sky_floating_crag.png", Vector3(4.8, 2.95, -4.8), 2.2, true],
			]:
				var pp := str(prop_spec[0])
				if ResourceLoader.exists(pp):
					var ptex := ResourceLoader.load(pp) as Texture2D
					if ptex != null:
						var psp := Sprite3D.new()
						psp.set_meta("no_contact_shadow", true)
						psp.texture = ptex
						psp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						psp.shaded = false
						psp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
						psp.flip_h = bool(prop_spec[3])
						psp.pixel_size = float(prop_spec[2]) / maxf(1.0, float(ptex.get_height()))
						psp.position = prop_spec[1] as Vector3
						psp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						add_child(psp)

			var beam_p := "res://assets/tiles/legendary_domains/vfx_volumetric_beam.png"
			if ResourceLoader.exists(beam_p):
				var btex := ResourceLoader.load(beam_p) as Texture2D
				if btex != null:
					var bsp := Sprite3D.new()
					bsp.set_meta("no_contact_shadow", true)
					bsp.texture = btex
					bsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					bsp.pixel_size = 6.8 / maxf(1.0, float(btex.get_height()))
					bsp.position = Vector3(0.0, 3.6, -3.2)
					var bm := StandardMaterial3D.new()
					bm.albedo_texture = btex
					bm.albedo_color = Color(0.86, 1.0, 0.82, 0.34)
					bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					bm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
					bm.disable_fog = true
					bsp.material_override = bm
					bsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(bsp)

		"solar_amber_ziggurat":
			# Bespoke Cretaceous Mesoamerican Solar-Amber Ziggurat for Quetzalquaza (100% separate from Rayquaza's Sky Pillar!)
			var zig_bg_p := "res://assets/tiles/legendary_domains/bg_solar_amber_ziggurat.png"
			if ResourceLoader.exists(zig_bg_p):
				var ztex := ResourceLoader.load(zig_bg_p) as Texture2D
				var zbg := MeshInstance3D.new()
				zbg.name = "SolarZigguratHD2DBackdrop"
				var zqm := QuadMesh.new()
				zqm.size = Vector2(46.0, 26.5)
				zbg.mesh = zqm
				zbg.position = Vector3(0.0, -1.6, -14.5)
				var zbmat := StandardMaterial3D.new()
				zbmat.albedo_texture = ztex
				zbmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				zbmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				zbmat.disable_fog = true
				zbg.material_override = zbmat
				zbg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(zbg)

			var altar_zig_p := "res://assets/tiles/legendary_domains/altar_solar_amber_ziggurat.png"
			if ResourceLoader.exists(altar_zig_p):
				var zdisc := MeshInstance3D.new()
				zdisc.name = "SolarZigguratSunCalendarDisc"
				var zpm := PlaneMesh.new()
				zpm.size = Vector2(7.65, 7.65)
				zdisc.mesh = zpm
				zdisc.position = Vector3(0.0, 0.662, -2.55)
				var zamat := StandardMaterial3D.new()
				zamat.albedo_texture = ResourceLoader.load(altar_zig_p) as Texture2D
				zamat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				zamat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				zamat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				zamat.disable_fog = true
				zdisc.material_override = zamat
				zdisc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(zdisc)

			for zprop_spec: Array in [
				["res://assets/tiles/legendary_domains/prop_ziggurat_sun_arch.png", Vector3(0.0, 1.56, -5.20), 2.35, false],
				["res://assets/tiles/legendary_domains/prop_ziggurat_serpent_pillar.png", Vector3(-4.05, 2.30, 0.55), 4.75, false],
				["res://assets/tiles/legendary_domains/prop_ziggurat_serpent_pillar.png", Vector3(4.05, 2.30, 0.55), 4.75, true],
				["res://assets/tiles/legendary_domains/prop_ziggurat_serpent_pillar.png", Vector3(-4.80, 2.45, -4.35), 4.35, false],
				["res://assets/tiles/legendary_domains/prop_ziggurat_serpent_pillar.png", Vector3(4.80, 2.45, -4.35), 4.35, true],
			]:
				var zpp := str(zprop_spec[0])
				if ResourceLoader.exists(zpp):
					var zptex := ResourceLoader.load(zpp) as Texture2D
					if zptex != null:
						var zsp := Sprite3D.new()
						zsp.set_meta("no_contact_shadow", true)
						zsp.texture = zptex
						zsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						zsp.shaded = false
						zsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
						zsp.flip_h = bool(zprop_spec[3])
						zsp.pixel_size = float(zprop_spec[2]) / maxf(1.0, float(zptex.get_height()))
						zsp.position = zprop_spec[1] as Vector3
						zsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						add_child(zsp)

			# Warm golden-amber brazier pools cast by the 4 Feathered-Serpent Flame Pillars!
			for braz_pos: Vector3 in [
				Vector3(-4.05, 4.15, 0.55), Vector3(4.05, 4.15, 0.55),
				Vector3(-4.80, 4.15, -4.35), Vector3(4.80, 4.15, -4.35),
			]:
				var bl := OmniLight3D.new()
				bl.position = braz_pos
				bl.light_color = Color("#FFBA48")
				bl.light_energy = 1.65
				bl.omni_range = 9.0
				add_child(bl)

			var zbeam_p := "res://assets/tiles/legendary_domains/vfx_volumetric_beam.png"
			if ResourceLoader.exists(zbeam_p):
				var zbtex := ResourceLoader.load(zbeam_p) as Texture2D
				if zbtex != null:
					var zbsp := Sprite3D.new()
					zbsp.set_meta("no_contact_shadow", true)
					zbsp.texture = zbtex
					zbsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					zbsp.pixel_size = 6.9 / maxf(1.0, float(zbtex.get_height()))
					zbsp.position = Vector3(0.0, 3.65, -3.15)
					var zbm := StandardMaterial3D.new()
					zbm.albedo_texture = zbtex
					zbm.albedo_color = Color(1.0, 0.84, 0.42, 0.36)
					zbm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					zbm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					zbm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					zbm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
					zbm.disable_fog = true
					zbsp.material_override = zbm
					zbsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(zbsp)

		"permafrost_chasm":
			# 1. Panoramic Pixel-Art Aurora Borealis & Starry Polar Night Skybox (eliminates empty navy void!)
			var sky_path := "res://assets/tiles/legendary_shrines/skybox_polar_aurora_chasm.png"
			if ResourceLoader.exists(sky_path):
				var sky_cyl := MeshInstance3D.new()
				sky_cyl.name = "PolarAuroraSkyboxDome"
				var scm := CylinderMesh.new()
				scm.top_radius = 28.0
				scm.bottom_radius = 28.0
				scm.height = 24.0
				scm.radial_segments = 48
				scm.cap_top = false
				scm.cap_bottom = false
				sky_cyl.mesh = scm
				sky_cyl.position = Vector3(0.0, 9.2, -2.55)
				sky_cyl.rotation_degrees = Vector3(0.0, 180.0, 0.0)
				var smat := StandardMaterial3D.new()
				smat.albedo_texture = ResourceLoader.load(sky_path) as Texture2D
				smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				smat.cull_mode = BaseMaterial3D.CULL_DISABLED
				smat.uv1_scale = Vector3(2.0, 1.0, 1.0)
				smat.disable_fog = true
				sky_cyl.material_override = smat
				sky_cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(sky_cyl)

			# 2. Frozen Crystalline Glacial Chasm Floor with subtle aurora ice reflection
			var ice_floor := _load_pixel_mat("res://assets/tiles/legendary_shrines/floor_permafrost_chasm.png", Color("#64A8D4"), Vector3(12.0, 12.0, 1.0), 0.30, Color("#1C6CA4"), 0.62)
			var chasm := MeshInstance3D.new()
			chasm.name = "GlacialChasmFloor"
			var cpm := PlaneMesh.new()
			cpm.size = Vector2(56.0, 56.0)
			chasm.mesh = cpm
			chasm.position = Vector3(0.0, -0.46, -2.0)
			chasm.material_override = ice_floor
			add_child(chasm)

			# 3. Jagged Faceted Ice-Cavern Cliffs & Ancient Crystal Monolith Spires (zero smooth cones!)
			var ice_cliff_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/ice_monolith_faceted.png", Color("#7CC4E8"), Vector3(2.0, 2.5, 1.0), 0.42, Color("#2488C4"), 0.32)
			var ice_core_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/ice_monolith_faceted.png", Color("#B6F0FF"), Vector3(1.5, 2.0, 1.0), 0.22, Color("#4AD8FF"), 1.35)
			var dark_crag_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#344B66"), Vector3(2.0, 2.2, 1.0), 0.85, Color("#143050"), 0.18)

			for ci in range(-5, 6):
				var ang := float(ci) * 0.28
				var dist := 11.4 + (1.8 if absi(ci) % 2 == 1 else 0.0)
				var rx := sin(ang) * dist
				var rz := -2.55 - cos(ang) * (dist * 0.86)
				var ch := 5.8 + absf(sin(float(ci) * 1.7 + 0.5)) * 4.2
				# Layered jagged cliff rib + angled crystalline monolith crystal jutting out
				var cliff := _add_cyl(self, 0.62, 1.75, ch, 6, Vector3(rx, ch * 0.5 - 0.6, rz), dark_crag_mat if absi(ci) % 2 == 0 else ice_cliff_mat, false)
				cliff.rotation_degrees = Vector3(float((ci % 3) - 1) * 5.0, float(ci) * 28.0, float(ci) * -2.2)
				# Faceted glowing glacial crystal jutting beside the cliff
				var shard_h := 2.8 + float(absi(ci) % 3) * 1.35
				var shard := _add_cyl(self, 0.14, 0.58, shard_h, 6, Vector3(rx * 0.84, shard_h * 0.48 - 0.3, rz * 0.86), ice_core_mat, true)
				shard.rotation_degrees = Vector3(8.0, float(ci) * 42.0, (12.0 if ci < 0 else -12.0))

			# 4. Six Sculpted Frosted-Bronze Spiral Braziers Spewing Roaring Blue Elemental Flames!
			_pillar_vfx = AltarPillarVFX.new()
			_pillar_vfx.name = "GlacialAltarPillarVFX"
			add_child(_pillar_vfx)

			var frost_brazier_specs: Array[Array] = [
				[Vector3(-4.45, 0.0, 0.25), 1.50],
				[Vector3(4.45, 0.0, 0.25), 1.50],
				[Vector3(-5.15, 0.0, -2.25), 1.90],
				[Vector3(5.15, 0.0, -2.25), 1.90],
				[Vector3(-4.25, 0.0, -5.25), 2.30],
				[Vector3(4.25, 0.0, -5.25), 2.30],
			]
			for fbi in range(frost_brazier_specs.size()):
				var fb_pos: Vector3 = frost_brazier_specs[fbi][0] as Vector3
				var fb_h: float = float(frost_brazier_specs[fbi][1])
				_pillar_vfx.spawn_frosted_brazier_column(fb_pos, fb_h, fbi)

		"abyssal_sea_cave":
			# Handcrafted 16-bit HD-2D Cave of Origin (Marine Cave) / Whirl Islands subterranean sea cavern!
			var sea_bg := "res://assets/tiles/legendary_domains/bg_whirl_islands.png" if species_id == "lugia" else "res://assets/tiles/legendary_domains/bg_cave_of_origin_marine.png"
			if ResourceLoader.exists(sea_bg):
				var sbg := MeshInstance3D.new()
				sbg.name = "AbyssalHD2DBackdrop"
				var sqm := QuadMesh.new()
				sqm.size = Vector2(28.0, 15.75)
				sbg.mesh = sqm
				sbg.position = Vector3(0.0, 2.8, -14.5)
				var sbmat := StandardMaterial3D.new()
				sbmat.albedo_texture = ResourceLoader.load(sea_bg) as Texture2D
				sbmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sbmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				sbmat.disable_fog = true
				sbg.material_override = sbmat
				sbg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(sbg)

			var water_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/floor_abyssal_cave.png", Color("#1C72B8"), Vector3(10.0, 10.0, 1.0), 0.22, Color("#1488C8"), 1.15)
			var sea := MeshInstance3D.new()
			var spm := PlaneMesh.new()
			spm.size = Vector2(44.0, 44.0)
			sea.mesh = spm
			sea.position = Vector3(0.0, -0.42, -2.0)
			sea.material_override = water_mat
			add_child(sea)

			var sea_altar := "res://assets/tiles/legendary_domains/altar_whirl_islands.png" if species_id == "lugia" else "res://assets/tiles/legendary_domains/altar_marine_cave.png"
			if ResourceLoader.exists(sea_altar):
				var sdisc := MeshInstance3D.new()
				sdisc.name = "AbyssalCircularAltarDisc"
				var sapm := PlaneMesh.new()
				sapm.size = Vector2(7.6, 7.6)
				sdisc.mesh = sapm
				sdisc.position = Vector3(0.0, 0.658, -2.55)
				var samat := StandardMaterial3D.new()
				samat.albedo_texture = ResourceLoader.load(sea_altar) as Texture2D
				samat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				samat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				samat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				samat.disable_fog = true
				sdisc.material_override = samat
				sdisc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(sdisc)

			var spray_p := "res://assets/tiles/legendary_domains/prop_waterfall_spray.png"
			if ResourceLoader.exists(spray_p):
				var stex := ResourceLoader.load(spray_p) as Texture2D
				if stex != null:
					for sp_pos: Array in [
						[Vector3(0.0, 1.35, -5.25), 2.1, false],
						[Vector3(-3.0, 1.15, -4.65), 1.75, false],
						[Vector3(3.0, 1.15, -4.65), 1.75, true],
					]:
						var wsp := Sprite3D.new()
						wsp.set_meta("no_contact_shadow", true)
						wsp.texture = stex
						wsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						wsp.shaded = false
						wsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
						wsp.flip_h = bool(sp_pos[2])
						wsp.pixel_size = float(sp_pos[1]) / maxf(1.0, float(stex.get_height()))
						wsp.position = sp_pos[0] as Vector3
						var wmat := StandardMaterial3D.new()
						wmat.albedo_texture = stex
						wmat.albedo_color = Color(0.76, 0.95, 1.0, 0.42)
						wmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						wmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
						wmat.disable_fog = true
						wmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
						wsp.material_override = wmat
						wsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						add_child(wsp)

			var coral_p := "res://assets/tiles/legendary_domains/prop_amethyst_cluster.png"
			if ResourceLoader.exists(coral_p):
				var ctex := ResourceLoader.load(coral_p) as Texture2D
				if ctex != null:
					for side: float in [-1.0, 1.0]:
						var csp := Sprite3D.new()
						csp.set_meta("no_contact_shadow", true)
						csp.texture = ctex
						csp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						csp.shaded = false
						csp.modulate = Color("#5AE6FF")
						csp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
						csp.flip_h = (side > 0.0)
						csp.pixel_size = 3.8 / maxf(1.0, float(ctex.get_height()))
						csp.position = Vector3(side * 3.85, 1.85, 0.35)
						csp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
						add_child(csp)

			for ap: Vector3 in [Vector3(-3.8, 0.0, 1.8), Vector3(3.8, 0.0, 1.8), Vector3(-4.0, 0.0, -4.4), Vector3(4.0, 0.0, -4.4)]:
				var sl := OmniLight3D.new()
				sl.position = ap + Vector3(0.0, 3.6, 0.0)
				sl.light_color = Color("#4CEEFF")
				sl.light_energy = 1.45
				sl.omni_range = 8.5
				add_child(sl)

		_: # "ancient_columned_ruin" (Spear Pillar / Distortion World / Cerulean Cave / Hall of Origin / Bell Tower / Dragonspiral / Sealed Chambers / Birth / Newmoon / Old Chateau!)
			var ruin_bg_map: Dictionary = {
				"mewtwo": "bg_cerulean_cave.png",
				"arceus": "bg_hall_of_origin.png",
				"dialga": "bg_spear_pillar.png",
				"palkia": "bg_spear_pillar.png",
				"ho_oh": "bg_bell_tower.png",
				"lugia": "bg_whirl_islands.png",
				"zapdos": "bg_kanto_power_plant.png",
				"moltres": "bg_mt_ember.png",
				"reshiram": "bg_dragonspiral_reshiram.png",
				"zekrom": "bg_dragonspiral_zekrom.png",
				"regirock": "bg_regi_desert_ruins.png",
				"regice": "bg_regi_island_cave.png",
				"registeel": "bg_regi_ancient_tomb.png",
				"regigigas": "bg_regi_snowpoint_temple.png",
				"regipyre": "bg_regi_desert_ruins.png",
				"regitide": "bg_regi_island_cave.png",
				"regiflora": "bg_ilex_forest_shrine.png",
				"regibrawl": "bg_regi_desert_ruins.png",
				"regivenom": "bg_regi_ancient_tomb.png",
				"regiterra": "bg_regi_desert_ruins.png",
				"regigale": "bg_regi_snowpoint_temple.png",
				"regipsyche": "bg_spear_pillar.png",
				"regichitin": "bg_ilex_forest_shrine.png",
				"regiwraith": "bg_newmoon_island.png",
				"regiumbra": "bg_newmoon_island.png",
				"regifae": "bg_reflection_cave.png",
				"deoxys": "bg_birth_island.png",
				"darkrai": "bg_newmoon_island.png",
				"rotom": "bg_old_chateau_tv_room.png",
				"suicune": "bg_burned_tower_basement.png",
				"celebi": "bg_ilex_forest_shrine.png",
				"latias": "bg_southern_island.png",
				"latios": "bg_southern_island.png",
				"heatran": "bg_stark_mountain.png",
				"uxie": "bg_lake_acuity.png",
				"mesprit": "bg_lake_verity.png",
				"azelf": "bg_lake_valor.png",
				"cresselia": "bg_fullmoon_island.png",
				"shaymin": "bg_flower_paradise.png",
				"cobalion": "bg_mistralton_cave.png",
				"terrakion": "bg_trial_chamber.png",
				"virizion": "bg_rumination_field.png",
				"landorus": "bg_abundant_shrine.png",
				"victini": "bg_liberty_garden.png",
				"volcarona": "bg_relic_castle.png",
				"xerneas": "bg_team_flare_xerneas.png",
				"yveltal": "bg_team_flare_yveltal.png",
				"zygarde": "bg_terminus_cave.png",
				"diancie": "bg_reflection_cave.png",
				"solgaleo": "bg_altar_sunne.png",
				"lunala": "bg_altar_moone.png",
				"necrozma": "bg_megalo_tower.png",
				"tapu_koko": "bg_ruins_conflict.png",
				"tapu_lele": "bg_ruins_life.png",
				"tapu_bulu": "bg_ruins_abundance.png",
				"tapu_fini": "bg_ruins_hope.png",
				"zacian": "bg_slumbering_weald.png",
				"zamazenta": "bg_slumbering_weald.png",
				"eternatus": "bg_hammerlocke_summit.png",
				"calyrex": "bg_crown_calyrex.png",
				"glastrier": "bg_crown_glastrier.png",
				"spectrier": "bg_crown_spectrier.png",
				"regieleki": "bg_split_regieleki.png",
				"regidrago": "bg_split_regidrago.png",
				"enamorus": "bg_scarlet_bog.png",
				"koraidon": "bg_area_zero_koraidon.png",
				"miraidon": "bg_area_zero_miraidon.png",
				"wo_chien": "bg_shrine_wo_chien.png",
				"chien_pao": "bg_shrine_chien_pao.png",
				"ting_lu": "bg_shrine_ting_lu.png",
				"chi_yu": "bg_shrine_chi_yu.png",
				"ogerpon": "bg_dreaded_den.png",
				"terapagos": "bg_area_zero_underdepths.png",
			}
			var ruin_altar_map: Dictionary = {
				"mewtwo": "altar_cerulean_cave.png",
				"arceus": "altar_hall_of_origin.png",
				"dialga": "altar_spear_pillar.png",
				"palkia": "altar_spear_pillar.png",
				"ho_oh": "altar_bell_tower.png",
				"lugia": "altar_whirl_islands.png",
				"zapdos": "altar_power_plant.png",
				"moltres": "altar_mt_ember.png",
				"reshiram": "altar_dragonspiral.png",
				"zekrom": "altar_dragonspiral.png",
				"regirock": "altar_regi_desert.png",
				"regice": "altar_glacial_grotto.png",
				"registeel": "altar_regi_steel.png",
				"regigigas": "altar_spear_pillar.png",
				"regipyre": "altar_mt_ember.png",
				"regitide": "altar_glacial_grotto.png",
				"regiflora": "altar_ilex_forest.png",
				"regibrawl": "altar_regi_desert.png",
				"regivenom": "altar_regi_steel.png",
				"regiterra": "altar_regi_desert.png",
				"regigale": "altar_spear_pillar.png",
				"regipsyche": "altar_spear_pillar.png",
				"regichitin": "altar_regi_desert.png",
				"regiwraith": "altar_newmoon.png",
				"regiumbra": "altar_split_drago.png",
				"regifae": "altar_reflection_cave.png",
				"deoxys": "altar_birth_island.png",
				"darkrai": "altar_newmoon.png",
				"rotom": "altar_old_chateau.png",
				"suicune": "altar_burned_tower.png",
				"celebi": "altar_ilex_forest.png",
				"latias": "altar_southern_island.png",
				"latios": "altar_southern_island.png",
				"heatran": "altar_stark_mountain.png",
				"uxie": "altar_lake_acuity.png",
				"mesprit": "altar_lake_verity.png",
				"azelf": "altar_lake_valor.png",
				"cresselia": "altar_fullmoon_island.png",
				"shaymin": "altar_flower_paradise.png",
				"cobalion": "altar_mistralton_cave.png",
				"terrakion": "altar_trial_chamber.png",
				"virizion": "altar_rumination_field.png",
				"landorus": "altar_abundant_shrine.png",
				"victini": "altar_liberty_garden.png",
				"volcarona": "altar_relic_castle.png",
				"xerneas": "altar_team_flare_life.png",
				"yveltal": "altar_team_flare_dest.png",
				"zygarde": "altar_terminus_cave.png",
				"diancie": "altar_reflection_cave.png",
				"solgaleo": "altar_sunne.png",
				"lunala": "altar_moone.png",
				"necrozma": "altar_megalo_tower.png",
				"tapu_koko": "altar_alolan_ruins.png",
				"tapu_lele": "altar_alolan_ruins.png",
				"tapu_bulu": "altar_alolan_ruins.png",
				"tapu_fini": "altar_alolan_ruins.png",
				"zacian": "altar_slumbering_weald.png",
				"zamazenta": "altar_slumbering_weald.png",
				"eternatus": "altar_hammerlocke.png",
				"calyrex": "altar_crown_shrine.png",
				"glastrier": "altar_crown_shrine.png",
				"spectrier": "altar_crown_shrine.png",
				"regieleki": "altar_split_eleki.png",
				"regidrago": "altar_split_drago.png",
				"enamorus": "altar_scarlet_bog.png",
				"koraidon": "altar_area_zero.png",
				"miraidon": "altar_area_zero.png",
				"wo_chien": "altar_ruin_shrine.png",
				"chien_pao": "altar_ruin_shrine.png",
				"ting_lu": "altar_ruin_shrine.png",
				"chi_yu": "altar_ruin_shrine.png",
				"ogerpon": "altar_dreaded_den.png",
				"terapagos": "altar_underdepths.png",
			}
			var ruin_col_map: Dictionary = {
				"mewtwo": "prop_amethyst_cluster.png",
				"arceus": "prop_marble_pillar.png",
				"dialga": "prop_spear_broken_col.png",
				"palkia": "prop_spear_broken_col.png",
				"ho_oh": "prop_pagoda_eave.png",
				"zapdos": "prop_power_generator.png",
				"moltres": "prop_magma_vent.png",
				"reshiram": "prop_dragonspiral_arch.png",
				"zekrom": "prop_dragonspiral_arch.png",
				"regirock": "prop_braille_tablet.png",
				"regice": "prop_braille_tablet.png",
				"registeel": "prop_braille_tablet.png",
				"regigigas": "prop_braille_tablet.png",
				"regipyre": "prop_braille_tablet.png",
				"regitide": "prop_braille_tablet.png",
				"regiflora": "prop_braille_tablet.png",
				"regibrawl": "prop_braille_tablet.png",
				"regivenom": "prop_braille_tablet.png",
				"regiterra": "prop_braille_tablet.png",
				"regigale": "prop_braille_tablet.png",
				"regipsyche": "prop_braille_tablet.png",
				"regichitin": "prop_braille_tablet.png",
				"regiwraith": "prop_braille_tablet.png",
				"regiumbra": "prop_braille_tablet.png",
				"regifae": "prop_braille_tablet.png",
				"darkrai": "prop_dead_gnarled_tree.png",
				"suicune": "prop_burned_timber_pillar.png",
				"latias": "prop_southern_palm_frond.png",
				"latios": "prop_southern_palm_frond.png",
				"heatran": "prop_magma_vent.png",
				"shaymin": "prop_gracidea_cluster.png",
				"cobalion": "prop_mistralton_vein_pillar.png",
				"terrakion": "prop_spear_broken_col.png",
				"volcarona": "prop_relic_hieroglyph_pillar.png",
				"zygarde": "prop_zygarde_hex_cluster.png",
				"diancie": "prop_diancie_diamond.png",
				"solgaleo": "prop_spear_broken_col.png",
				"lunala": "prop_spear_broken_col.png",
				"tapu_koko": "prop_spear_broken_col.png",
				"tapu_lele": "prop_gracidea_cluster.png",
				"tapu_bulu": "prop_relic_hieroglyph_pillar.png",
				"calyrex": "prop_crown_royal_banner.png",
				"glastrier": "prop_crown_royal_banner.png",
				"spectrier": "prop_crown_royal_banner.png",
				"regieleki": "prop_braille_tablet.png",
				"regidrago": "prop_braille_tablet.png",
				"koraidon": "prop_tera_hex_spire.png",
				"miraidon": "prop_tera_hex_spire.png",
				"wo_chien": "prop_ruin_seal_stake.png",
				"chien_pao": "prop_ruin_seal_stake.png",
				"ting_lu": "prop_ruin_seal_stake.png",
				"chi_yu": "prop_ruin_seal_stake.png",
				"ogerpon": "prop_oni_stone_lantern.png",
				"terapagos": "prop_tera_hex_spire.png",
			}
			var ruin_bg := "res://assets/tiles/legendary_domains/" + str(ruin_bg_map.get(species_id, "bg_distortion_world.png"))
			if ResourceLoader.exists(ruin_bg):
				var rbg := MeshInstance3D.new()
				rbg.name = "RuinHD2DBackdrop"
				var rqm := QuadMesh.new()
				rqm.size = Vector2(40.0, 28.0)
				rbg.mesh = rqm
				rbg.position = Vector3(0.0, -1.2, -14.5)
				var rmat := StandardMaterial3D.new()
				rmat.albedo_texture = ResourceLoader.load(ruin_bg) as Texture2D
				rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				rmat.disable_fog = true
				rbg.material_override = rmat
				rbg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(rbg)

			var ruin_altar := "res://assets/tiles/legendary_domains/" + str(ruin_altar_map.get(species_id, "altar_distortion_world.png"))
			if ResourceLoader.exists(ruin_altar):
				var rdisc := MeshInstance3D.new()
				rdisc.name = "RuinCircularAltarDisc"
				var rpm := PlaneMesh.new()
				rpm.size = Vector2(7.6, 7.6)
				rdisc.mesh = rpm
				rdisc.position = Vector3(0.0, 0.658, -2.55)
				var ramat := StandardMaterial3D.new()
				ramat.albedo_texture = ResourceLoader.load(ruin_altar) as Texture2D
				ramat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				ramat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				ramat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				ramat.disable_fog = true
				rdisc.material_override = ramat
				rdisc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(rdisc)

			var col_asset := "res://assets/tiles/legendary_domains/" + str(ruin_col_map.get(species_id, "prop_distortion_monolith.png"))
			if ResourceLoader.exists(col_asset):
				var ctex := ResourceLoader.load(col_asset) as Texture2D
				if ctex != null:
					for side: float in [-1.0, 1.0]:
						for z_col: float in [0.65, -4.6]:
							var csp := Sprite3D.new()
							csp.set_meta("no_contact_shadow", true)
							csp.texture = ctex
							csp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
							csp.shaded = false
							csp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
							csp.flip_h = (side > 0.0)
							csp.pixel_size = (4.35 if z_col > 0.0 else 3.65) / maxf(1.0, float(ctex.get_height()))
							csp.position = Vector3(side * (4.15 if z_col > 0.0 else 4.85), 2.15, z_col)
							csp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
							add_child(csp)

			# Iconic overhead / centerpiece landmark accents for Spear Pillar (Dialga / Palkia), Birth Island (Deoxys), Old Chateau (Rotom)
			var center_prop_path := ""
			var center_prop_pos := Vector3(0.0, 3.8, -4.2)
			var center_prop_h := 2.9
			var center_additive := true
			if species_id == "dialga":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_temporal_rift_ring.png"
			elif species_id == "palkia":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_spatial_fracture.png"
			elif species_id == "deoxys":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_birth_meteorite.png"
				center_prop_pos = Vector3(0.0, 2.0, -4.5)
				center_prop_h = 2.6
				center_additive = false
			elif species_id == "rotom":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_old_chateau_crt_tv.png"
				center_prop_pos = Vector3(0.0, 1.85, -4.6)
				center_prop_h = 2.4
				center_additive = false
			elif species_id == "celebi":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_ilex_wood_shrine.png"
				center_prop_pos = Vector3(0.0, 1.85, -4.6)
				center_prop_h = 2.45
				center_additive = false
			elif species_id in ["latias", "latios"]:
				center_prop_path = "res://assets/tiles/legendary_domains/prop_southern_tablet.png"
				center_prop_pos = Vector3(0.0, 1.85, -4.6)
				center_prop_h = 2.45
				center_additive = false
			elif species_id == "landorus":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_abundant_stone_shrine.png"
				center_prop_pos = Vector3(0.0, 1.95, -4.7)
				center_prop_h = 2.60
				center_additive = false
			elif species_id == "victini":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_victini_v_spark.png"
				center_prop_pos = Vector3(0.0, 3.3, -4.2)
				center_prop_h = 1.65
				center_additive = true
			elif species_id == "solgaleo":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_ultra_wormhole_gold.png"
				center_prop_pos = Vector3(0.0, 3.85, -4.3)
				center_prop_h = 3.0
				center_additive = true
			elif species_id == "lunala":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_ultra_wormhole_violet.png"
				center_prop_pos = Vector3(0.0, 3.85, -4.3)
				center_prop_h = 3.0
				center_additive = true
			elif species_id == "necrozma":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_prism_shard_beam.png"
				center_prop_pos = Vector3(0.0, 3.6, -4.1)
				center_prop_h = 5.4
				center_additive = true
			elif species_id in ["zacian", "zamazenta"]:
				center_prop_path = "res://assets/tiles/legendary_domains/prop_slumbering_sword_shield.png"
				center_prop_pos = Vector3(0.0, 1.9, -4.6)
				center_prop_h = 2.55
				center_additive = false
			elif species_id == "eternatus":
				center_prop_path = "res://assets/tiles/legendary_domains/prop_dynamax_beam_red.png"
				center_prop_pos = Vector3(0.0, 3.8, -4.2)
				center_prop_h = 6.2
				center_additive = true
			if not center_prop_path.is_empty() and ResourceLoader.exists(center_prop_path):
				var cptex := ResourceLoader.load(center_prop_path) as Texture2D
				if cptex != null:
					var cpsp := Sprite3D.new()
					cpsp.set_meta("no_contact_shadow", true)
					cpsp.texture = cptex
					cpsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					cpsp.shaded = false
					cpsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if center_additive else SpriteBase3D.ALPHA_CUT_DISCARD
					cpsp.pixel_size = center_prop_h / maxf(1.0, float(cptex.get_height()))
					cpsp.position = center_prop_pos
					if center_additive:
						var cpmat := StandardMaterial3D.new()
						cpmat.albedo_texture = cptex
						cpmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						cpmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
						cpmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						cpmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
						cpmat.disable_fog = true
						cpsp.material_override = cpmat
					cpsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(cpsp)


func _build_prehistoric_amber_accents() -> void:
	## Ties every official Legendary chamber organically into Amber Epoch:
	## prehistoric ferns/cycads, carved amber crystal seams, and embedded fossil reliefs!
	if biome_layout == "volcanic_magma_cavern":
		# Keep the circular volcanic stone amphitheater & cascading lava rim 100% pure and unobstructed!
		return
	# Keep all circular HD-2D Sanctuaries 100% pure & non-blocky (no floating green 3D box-ferns!)
	return


func _build_relic_pedestal() -> void:
	## Handcrafted 16-bit Carved Bronze & Slate Relic Socket Pedestal centered cleanly on the south approach walkway!
	var ped_pos := Vector3(0.0, 0.0, 3.05) if biome_layout == "volcanic_magma_cavern" else Vector3(0.0, 0.02, 1.55)
	_relic_pedestal_root = Node3D.new()
	_relic_pedestal_root.name = "RelicPedestalRoot3D"
	add_child(_relic_pedestal_root)
	var ped_path := "res://assets/tiles/legendary_domains/prop_shard_pedestal.png"
	if ResourceLoader.exists(ped_path):
		var ptex := ResourceLoader.load(ped_path) as Texture2D
		if ptex != null:
			var psp := Sprite3D.new()
			psp.name = "RelicPedestalSprite3D"
			psp.set_meta("no_contact_shadow", true)
			psp.texture = ptex
			psp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			psp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			psp.shaded = false
			psp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			psp.pixel_size = 1.12 / maxf(1.0, float(ptex.get_height()))
			psp.offset = Vector2(0.0, float(ptex.get_height()) * 0.5)
			psp.position = ped_pos
			psp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_relic_pedestal_root.add_child(psp)

	# Floating glowing Key Relic Orb hovering cleanly above the south pedestal socket
	var crys_mat := _load_pixel_mat("", accent_color.lightened(0.25), Vector3.ONE, 0.15, accent_color, 3.0)
	var sph := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	sm.radial_segments = 16
	sm.rings = 10
	sph.mesh = sm
	sph.position = ped_pos + Vector3(0.0, 1.24, 0.0)
	sph.material_override = crys_mat
	sph.visible = false
	add_child(sph)
	relic_crystal_mesh = sph


func _build_legendary_actor() -> void:
	## Animated Overworld Legendary Sprite3D at the focal altar center + shadow + rune aura + dynamic lights!
	PortedDexLoader.ensure_loaded()
	var tex: Texture2D = FusionSpriteBuilder._resolve_base_texture(species_id)
	if tex == null:
		tex = PortedDexLoader.get_base_sprite(species_id)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(species_id)

	# Realistic Soft Elliptical 3D Contact Shadow grounding the Legendary right onto the glowing sigil!
	boss_shadow_3d = MeshInstance3D.new()
	boss_shadow_3d.name = "LegendaryContactShadow3D"
	var sh_pm := PlaneMesh.new()
	sh_pm.size = Vector2(3.35, 2.45)
	boss_shadow_3d.mesh = sh_pm
	boss_shadow_3d.position = Vector3(_boss_base_pos.x, 0.684, _boss_base_pos.z + 0.10)
	var sh_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for sy in range(32):
		for sx in range(32):
			var dx := (float(sx) - 15.5) / 14.5
			var dy := (float(sy) - 15.5) / 14.5
			var d := sqrt(dx * dx + dy * dy)
			var a := clampf(pow(maxf(0.0, 1.0 - d), 1.45) * 0.88, 0.0, 0.88)
			sh_img.set_pixel(sx, sy, Color(0.03, 0.01, 0.01, a))
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = ImageTexture.create_from_image(sh_img)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.render_priority = 4
	boss_shadow_3d.material_override = sh_mat
	boss_shadow_3d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(boss_shadow_3d)

	# Rotating Glowing Elemental Aura Ring (skipped in volcanic layout where the luminous carved
	# golden-amber magma spiral channel naturally encircles Groudon!)
	if biome_layout != "volcanic_magma_cavern":
		boss_aura_ring_3d = MeshInstance3D.new()
		var arm := TorusMesh.new()
		arm.inner_radius = 1.44
		arm.outer_radius = 1.49
		arm.rings = 48
		arm.ring_segments = 10
		boss_aura_ring_3d.mesh = arm
		boss_aura_ring_3d.position = Vector3(_boss_base_pos.x, 0.68, _boss_base_pos.z)
		var aura_mat := StandardMaterial3D.new()
		aura_mat.albedo_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.42)
		aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		aura_mat.emission_enabled = true
		aura_mat.emission = accent_color
		aura_mat.emission_energy_multiplier = 1.05
		aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		boss_aura_ring_3d.material_override = aura_mat
		add_child(boss_aura_ring_3d)

	# Expanding Awakening Shockwave Ring (sleek translucent amber energy pulse)
	shockwave_ring_3d = MeshInstance3D.new()
	var swm := TorusMesh.new()
	swm.inner_radius = 1.40
	swm.outer_radius = 1.46
	shockwave_ring_3d.mesh = swm
	shockwave_ring_3d.position = Vector3(_boss_base_pos.x, 0.86, _boss_base_pos.z)
	var sw_mat := StandardMaterial3D.new()
	sw_mat.albedo_color = Color(secondary_color.r, secondary_color.g, secondary_color.b, 0.45)
	sw_mat.emission_enabled = true
	sw_mat.emission = secondary_color.lightened(0.20)
	sw_mat.emission_energy_multiplier = 2.6
	sw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shockwave_ring_3d.material_override = sw_mat
	shockwave_ring_3d.visible = false
	add_child(shockwave_ring_3d)

	# Crisp TEXTURE_FILTER_NEAREST Legendary Sprite3D anchored cleanly onto the glowing magma spiral!
	boss_sprite_3d = Sprite3D.new()
	boss_sprite_3d.name = "LegendaryBossSprite3D"
	boss_sprite_3d.set_meta("no_contact_shadow", true)
	boss_sprite_3d.texture = tex
	boss_sprite_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	boss_sprite_3d.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	boss_sprite_3d.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	boss_sprite_3d.centered = true
	boss_sprite_3d.shaded = false
	if biome_layout in ["sky_pillar_summit", "solar_amber_ziggurat"] and (species_id.to_lower() in ["rayquaza", "quetzalquaza"]):
		_boss_base_pos.z = -2.55
	if tex != null:
		var max_d := maxf(float(tex.get_width()), float(tex.get_height()))
		var target_size_m := 3.18 if biome_layout == "volcanic_magma_cavern" else (2.92 if species_id.to_lower() in ["rayquaza", "quetzalquaza"] else 2.75)
		boss_sprite_3d.pixel_size = clampf(target_size_m / maxf(1.0, max_d), 0.015, 0.056)
		# Compute exact bottom-most opaque pixel so Groudon's claws plant firmly on the circular altar!
		var bottom_pad_ratio := 0.0
		var bimg := tex.get_image()
		if bimg != null and bimg.get_height() > 0:
			var last_opaque_y := bimg.get_height() - 1
			for py in range(bimg.get_height() - 1, -1, -1):
				var found_row := false
				for px in range(bimg.get_width()):
					if bimg.get_pixel(px, py).a > 0.25:
						found_row = true
						break
				if found_row:
					last_opaque_y = py
					break
			bottom_pad_ratio = float(bimg.get_height() - 1 - last_opaque_y) / float(bimg.get_height())
		var full_h_m := float(tex.get_height()) * boss_sprite_3d.pixel_size
		_boss_base_pos.y = 0.67 + full_h_m * (0.50 - bottom_pad_ratio)
	boss_sprite_3d.position = _boss_base_pos
	if is_instance_valid(boss_shadow_3d):
		boss_shadow_3d.position = Vector3(_boss_base_pos.x, 0.684, _boss_base_pos.z + 0.10)
	if is_instance_valid(boss_aura_ring_3d):
		boss_aura_ring_3d.position = Vector3(_boss_base_pos.x, 0.68, _boss_base_pos.z)
	if is_instance_valid(shockwave_ring_3d):
		shockwave_ring_3d.position = Vector3(_boss_base_pos.x, 0.86, _boss_base_pos.z)
	add_child(boss_sprite_3d)

	# Ambient Altar Spotlight + Warm Magma Spiral Underglow + Dynamic Entrance Pulse Light
	altar_light = OmniLight3D.new()
	altar_light.name = "AltarAccentLight"
	altar_light.position = Vector3(_boss_base_pos.x, 2.75, _boss_base_pos.z + 1.1)
	altar_light.light_color = accent_color.lightened(0.18)
	altar_light.light_energy = 2.6
	altar_light.omni_range = 11.5
	add_child(altar_light)

	_boss_underglow_light = OmniLight3D.new()
	_boss_underglow_light.name = "MagmaSpiralUnderglowLight"
	_boss_underglow_light.position = Vector3(_boss_base_pos.x, 1.05, _boss_base_pos.z + 0.35)
	_boss_underglow_light.light_color = Color("#FFAE36")
	_boss_underglow_light.light_energy = 2.8 if biome_layout == "volcanic_magma_cavern" else 1.2
	_boss_underglow_light.omni_range = 7.5
	add_child(_boss_underglow_light)

	entrance_pulse_light = OmniLight3D.new()
	entrance_pulse_light.name = "EntrancePulseLight"
	entrance_pulse_light.position = Vector3(_boss_base_pos.x, 1.9, _boss_base_pos.z + 1.0)
	entrance_pulse_light.light_color = secondary_color.lightened(0.30)
	entrance_pulse_light.light_energy = 0.0
	entrance_pulse_light.omni_range = 14.0
	add_child(entrance_pulse_light)


func _build_player_and_follower_actors() -> void:
	# Crisp 3D Player & Follower sprites synced 1:1 with the chamber's 2D OverworldPlayer!
	player_sprite_3d = Sprite3D.new()
	player_sprite_3d.name = "ShrinePlayer3D"
	player_sprite_3d.set_meta("no_contact_shadow", true)
	player_sprite_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	player_sprite_3d.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	player_sprite_3d.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	player_sprite_3d.pixel_size = 0.036
	player_sprite_3d.shaded = false
	add_child(player_sprite_3d)

	# Grounded contact shadow under player
	var psh := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.42
	pm.bottom_radius = 0.42
	pm.height = 0.015
	psh.mesh = pm
	psh.position = Vector3(0.0, -0.52, 0.0)
	var psm := StandardMaterial3D.new()
	psm.albedo_color = Color(0.02, 0.02, 0.04, 0.48)
	psm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	psm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	psh.material_override = psm
	player_sprite_3d.add_child(psh)

	follower_sprite_3d = Sprite3D.new()
	follower_sprite_3d.name = "ShrineFollower3D"
	follower_sprite_3d.set_meta("no_contact_shadow", true)
	follower_sprite_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	follower_sprite_3d.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	follower_sprite_3d.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	follower_sprite_3d.pixel_size = 0.022
	follower_sprite_3d.shaded = false
	add_child(follower_sprite_3d)

	var shrine_lead := GameState.get_first_non_egg_party_member(false) if GameState != null else {}
	if not shrine_lead.is_empty():
		var lead_sp := str(shrine_lead.get("species_id", "kindlony")).strip_edges().to_lower()
		var ftex := BW2SpriteAtlas.get_species_texture(lead_sp)
		if ftex == null:
			ftex = PortedDexLoader.get_base_sprite(lead_sp)
		follower_sprite_3d.texture = ftex
		if ftex != null:
			follower_sprite_3d.pixel_size = clampf(1.05 / maxf(1.0, float(ftex.get_height())), 0.012, 0.034)
			ShinyVisuals.apply_to_sprite_3d(follower_sprite_3d, lead_sp, bool(shrine_lead.get("is_shiny", false)), false)
	else:
		follower_sprite_3d.visible = false


func _build_biome_particles() -> void:
	## Environmental reactivity: rising heat embers, drifting frost, ozone sparks, or golden amber motes!
	_env_particles = GPUParticles3D.new()
	_env_particles.name = "ShrineBiomeParticles"
	_env_particles.position = Vector3(0.0, 1.4, -1.2)
	_env_particles.amount = 92 if biome_layout == "permafrost_chasm" else 48
	_env_particles.lifetime = 3.6 if biome_layout == "permafrost_chasm" else 3.2
	_env_particles.preprocess = 1.6

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(6.8, 2.2, 5.8)
	pm.scale_min = 0.7
	pm.scale_max = 1.5

	var p_col := Color("#F4A236")
	match biome_layout:
		"volcanic_magma_cavern":
			p_col = Color("#FF7A28")
			pm.gravity = Vector3(0.0, 1.35, 0.0)
			pm.initial_velocity_min = 0.4
			pm.initial_velocity_max = 1.2
		"permafrost_chasm":
			p_col = Color("#A8F2FF")
			pm.gravity = Vector3(0.25, -0.75, 0.0)
			pm.initial_velocity_min = 0.2
			pm.initial_velocity_max = 0.6
		"sky_pillar_summit":
			p_col = Color("#62FFA8")
			pm.gravity = Vector3(1.8, 0.55, 0.0)
			pm.initial_velocity_min = 0.8
			pm.initial_velocity_max = 2.0
		"solar_amber_ziggurat":
			p_col = Color("#FFD454")
			pm.gravity = Vector3(0.45, 0.95, 0.0)
			pm.initial_velocity_min = 0.45
			pm.initial_velocity_max = 1.25
		"abyssal_sea_cave":
			p_col = Color("#46ECFF")
			pm.gravity = Vector3(0.0, 0.55, 0.0)
			pm.initial_velocity_min = 0.15
			pm.initial_velocity_max = 0.45
		_:
			p_col = Color("#FFD468")
			pm.gravity = Vector3(0.0, 0.35, 0.0)
			pm.initial_velocity_min = 0.1
			pm.initial_velocity_max = 0.4
	_env_particles.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14) if biome_layout == "volcanic_magma_cavern" else Vector2(0.095, 0.095)
	var qmat := StandardMaterial3D.new()
	if (biome_layout == "volcanic_magma_cavern" or biome_layout == "permafrost_chasm") and ResourceLoader.exists(AltarPillarVFX.TEX_EMBER):
		qmat.albedo_texture = ResourceLoader.load(AltarPillarVFX.TEX_EMBER) as Texture2D
		qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		qmat.albedo_color = Color(1.0, 0.86, 0.48) if biome_layout == "volcanic_magma_cavern" else Color(0.68, 0.94, 1.0, 0.88)
	else:
		# Crisp 5x5 pixel diamond sparkle mote (zero flat untextured square quads!)
		var d_img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
		d_img.fill(Color(0, 0, 0, 0))
		for dp: Vector2i in [
			Vector2i(2, 0), Vector2i(2, 4), Vector2i(0, 2), Vector2i(4, 2),
			Vector2i(2, 1), Vector2i(2, 3), Vector2i(1, 2), Vector2i(3, 2),
			Vector2i(2, 2),
		]:
			var da := 1.0 if dp == Vector2i(2, 2) else (0.78 if (absi(dp.x - 2) + absi(dp.y - 2) == 1) else 0.42)
			d_img.set_pixelv(dp, Color(1.0, 1.0, 1.0, da))
		qmat.albedo_texture = ImageTexture.create_from_image(d_img)
		qmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		qmat.albedo_color = p_col.lightened(0.20)
		qmat.disable_fog = true
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.billboard_keep_scale = true
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	_env_particles.draw_pass_1 = qm
	add_child(_env_particles)

	# Dedicated rising ember ring swirling tightly around Groudon on the volcanic altar!
	if biome_layout == "volcanic_magma_cavern":
		_boss_ember_particles = GPUParticles3D.new()
		_boss_ember_particles.name = "BossAuraEmbersGPU"
		_boss_ember_particles.position = Vector3(_boss_base_pos.x, 0.85, _boss_base_pos.z)
		_boss_ember_particles.amount = 34
		_boss_ember_particles.lifetime = 2.1
		_boss_ember_particles.preprocess = 1.5
		var bpm := ParticleProcessMaterial.new()
		bpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		bpm.emission_ring_axis = Vector3.UP
		bpm.emission_ring_height = 0.25
		bpm.emission_ring_radius = 2.35
		bpm.emission_ring_inner_radius = 1.05
		bpm.direction = Vector3(0.0, 1.0, 0.0)
		bpm.spread = 18.0
		bpm.gravity = Vector3(0.0, 1.05, 0.0)
		bpm.tangential_accel_min = 0.45
		bpm.tangential_accel_max = 1.10
		bpm.initial_velocity_min = 0.55
		bpm.initial_velocity_max = 1.35
		bpm.scale_min = 0.55
		bpm.scale_max = 1.25
		var bgrad := Gradient.new()
		bgrad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
		bgrad.colors = PackedColorArray([
			Color(1.0, 0.96, 0.72, 0.0),
			Color(1.0, 0.86, 0.42, 0.95),
			Color(1.0, 0.44, 0.12, 0.75),
			Color(0.65, 0.14, 0.04, 0.0),
		])
		var bramp := GradientTexture1D.new()
		bramp.gradient = bgrad
		bpm.color_ramp = bramp
		_boss_ember_particles.process_material = bpm
		var bqm := QuadMesh.new()
		bqm.size = Vector2(0.16, 0.16)
		bqm.material = qmat
		_boss_ember_particles.draw_pass_1 = bqm
		add_child(_boss_ember_particles)


func _build_volcanic_heat_shimmer() -> void:
	## Subtle screen-space UV heat-shimmer post-process layered cleanly BELOW the Boss Dialogue UI!
	if biome_layout != "volcanic_magma_cavern":
		return
	var sh := ResourceLoader.load("res://shaders/shrine/shrine_heat_shimmer.gdshader") as Shader
	if sh == null:
		return
	_heat_shimmer_layer = CanvasLayer.new()
	_heat_shimmer_layer.name = "VolcanicHeatShimmerLayer"
	_heat_shimmer_layer.layer = 10 # Strictly beneath Boss Dialogue Box (layer 82)
	add_child(_heat_shimmer_layer)
	var rect := ColorRect.new()
	rect.name = "HeatShimmerOverlay"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("shimmer_strength", 0.0013)
	mat.set_shader_parameter("shimmer_speed", 2.8)
	mat.set_shader_parameter("shimmer_freq", 26.0)
	rect.material = mat
	_heat_shimmer_layer.add_child(rect)


func _sync_actors_from_2d(delta: float) -> void:
	if chamber_ref == null:
		return
	var p2d := chamber_ref.get("player") as OverworldPlayer
	if is_instance_valid(p2d) and is_instance_valid(player_sprite_3d):
		var px := clampf(p2d.position.x / PIXELS_PER_METER, -2.5, 2.5)
		var pz := clampf(p2d.position.y / PIXELS_PER_METER + 0.85, 0.95, 5.4)
		var base_p3 := _cinematic_player_pos_override if _cinematic_has_player_pos_override else Vector3(px, 0.58, pz)
		player_sprite_3d.position = base_p3 + _player_knockback_offset
		player_sprite_3d.scale = _player_brace_scale
		# Pull live directional frame directly from OverworldPlayer's sprite so outfit/facing matches 1:1!
		var p_spr := p2d.find_child("AnimatedSprite2D", true, false) as AnimatedSprite2D
		if is_instance_valid(p_spr) and p_spr.sprite_frames != null and p_spr.sprite_frames.has_animation(p_spr.animation):
			var cur_tex := p_spr.sprite_frames.get_frame_texture(p_spr.animation, p_spr.frame)
			if cur_tex != null:
				player_sprite_3d.hframes = 1
				player_sprite_3d.vframes = 1
				player_sprite_3d.texture = cur_tex
				player_sprite_3d.pixel_size = clampf(1.22 / maxf(1.0, float(cur_tex.get_height())), 0.022, 0.052)
				player_sprite_3d.flip_h = p_spr.flip_h
		else:
			if player_sprite_3d.texture == null:
				var role_id := OverworldPlayer.resolve_active_player_role(false)
				var sp_path := BW2CharacterSprite.resolve_sheet_path(role_id)
				if not sp_path.is_empty() and ResourceLoader.exists(sp_path):
					var sheet := ResourceLoader.load(sp_path) as Texture2D
					if sheet != null:
						player_sprite_3d.texture = sheet
						player_sprite_3d.hframes = 4
						player_sprite_3d.vframes = 4
						var cell_h := maxf(1.0, float(sheet.get_height()) / 4.0)
						player_sprite_3d.pixel_size = 1.32 / cell_h
			if player_sprite_3d.texture != null and player_sprite_3d.vframes == 4:
				var fdir := p2d.facing_dir
				var row := 3 # UP (back-view facing the towering altar!)
				if absf(fdir.x) > absf(fdir.y):
					row = 1 if fdir.x < 0.0 else 2
				elif fdir.y > 0.1:
					row = 0
				player_sprite_3d.frame_coords = Vector2i(0, row)

		# Approach camera blend activates smoothly once player steps onto the inner walkway (z < 3.4)!
		var target_app := clampf((3.6 - pz) / 2.2, 0.0, 1.0)
		_approach_blend = lerpf(_approach_blend, target_app, minf(1.0, delta * 3.8)) if delta > 0.0 else maxf(_approach_blend, target_app)

		if is_instance_valid(follower_sprite_3d):
			follower_sprite_3d.position = Vector3(px - 1.05, 0.52 + absf(sin(_t * 4.2)) * 0.06, pz + 0.45)


func _update_visual_animations(_delta: float) -> void:
	if is_instance_valid(boss_sprite_3d) and _boss_visible:
		var bob := sin(_t * 2.4) * (0.045 if biome_layout == "volcanic_magma_cavern" else 0.10)
		boss_sprite_3d.position = _boss_base_pos + _boss_anim_offset + Vector3(0.0, bob, 0.0)
		boss_sprite_3d.scale = Vector3.ONE * _boss_anim_scale
	if _altar_spiral_mat != null:
		_altar_spiral_mat.set_shader_parameter("heat_boost", clampf(_pulse_energy * 0.22, 0.0, 1.5))
	if is_instance_valid(_boss_underglow_light) and _boss_visible:
		var base_u := 2.8 if biome_layout == "volcanic_magma_cavern" else 1.2
		_boss_underglow_light.light_energy = base_u + sin(_t * 4.2) * 0.35 + _pulse_energy * 0.30
	if is_instance_valid(player_sprite_3d):
		player_sprite_3d.visible = _cinematic_show_player or (_cutscene_focus_blend < 0.72)
	if is_instance_valid(follower_sprite_3d):
		follower_sprite_3d.visible = (not _cinematic_cam_override) and (_cutscene_focus_blend < 0.72) and (follower_sprite_3d.texture != null)
	if is_instance_valid(boss_aura_ring_3d) and _boss_visible:
		boss_aura_ring_3d.rotation.y = _t * 0.9
		var sc := 1.0 + sin(_t * 3.2) * 0.05
		boss_aura_ring_3d.scale = Vector3(sc, 1.0, sc)
	if is_instance_valid(relic_crystal_mesh) and relic_crystal_mesh.visible:
		relic_crystal_mesh.rotation.y = _t * 1.8
		relic_crystal_mesh.position.y = 1.25 + sin(_t * 3.5) * 0.08
	if is_instance_valid(relic_crystal_mesh) and _cinematic_cam_override:
		relic_crystal_mesh.visible = false
	if is_instance_valid(_relic_pedestal_root):
		_relic_pedestal_root.visible = not _cinematic_cam_override
	if is_instance_valid(entrance_pulse_light):
		entrance_pulse_light.light_energy = _pulse_energy
	if is_instance_valid(altar_light) and _boss_visible:
		altar_light.light_energy = 2.4 + sin(_t * 3.4) * 0.45 + _pulse_energy * 0.4
	if is_instance_valid(shockwave_ring_3d):
		if _shockwave_t > 0.02:
			shockwave_ring_3d.visible = true
			var u := 1.0 - _shockwave_t
			var rs := lerpf(0.95, 2.35, ease(u, 0.45))
			shockwave_ring_3d.scale = Vector3(rs, 1.0, rs)
			var mat := shockwave_ring_3d.material_override as StandardMaterial3D
			if mat != null:
				mat.albedo_color.a = clampf(_shockwave_t * 0.52, 0.0, 0.52)
		else:
			shockwave_ring_3d.visible = false


func _update_camera(delta: float) -> void:
	if not is_instance_valid(camera):
		return
	if _cinematic_cam_override:
		camera.position = _cinematic_cam_pos
		camera.rotation_degrees = _cinematic_cam_rot_deg
		camera.fov = _cinematic_cam_fov
	else:
		var focus := maxf(_approach_blend, _cutscene_focus_blend)
		var base_pos := Vector3(0.0, 5.15, 11.35) if biome_layout == "ancient_columned_ruin" else (Vector3(0.0, 5.10, 11.45) if biome_layout in ["sky_pillar_summit", "solar_amber_ziggurat"] else Vector3(0.0, 7.6, 11.4))
		# Tilt & pan slightly upward on the circular volcanic amphitheater during cutscene focus so the
		# player stays cleanly below the dialogue box and Groudon + all 6 flaming braziers + lava cascades shine!
		var focus_pos := Vector3(0.0, 5.85, 10.65) if biome_layout == "volcanic_magma_cavern" else (Vector3(0.0, 4.70, 10.35) if biome_layout in ["sky_pillar_summit", "solar_amber_ziggurat"] else Vector3(0.0, 5.1, 9.6))
		var tgt_pos := base_pos.lerp(focus_pos, focus)

		var base_pitch := -17.2 if biome_layout == "ancient_columned_ruin" else (-18.2 if biome_layout in ["sky_pillar_summit", "solar_amber_ziggurat"] else -31.0)
		var focus_pitch := -21.2 if biome_layout == "volcanic_magma_cavern" else (-15.8 if biome_layout in ["sky_pillar_summit", "solar_amber_ziggurat"] else -18.5)
		var tgt_pitch := lerpf(base_pitch, focus_pitch, focus)

		if delta > 0.0:
			camera.position = camera.position.lerp(tgt_pos, minf(1.0, delta * 4.2))
			camera.rotation_degrees.x = lerpf(camera.rotation_degrees.x, tgt_pitch, minf(1.0, delta * 4.2))
			camera.rotation_degrees.y = lerpf(camera.rotation_degrees.y, 0.0, minf(1.0, delta * 4.2))
			camera.fov = lerpf(camera.fov, 31.5, minf(1.0, delta * 4.2))
		else:
			camera.position = tgt_pos
			camera.rotation_degrees = Vector3(tgt_pitch, 0.0, 0.0)
			camera.fov = 31.5

	if _shake_trauma > 0.001:
		var sq := _shake_trauma * _shake_trauma
		camera.h_offset = _rng.randf_range(-0.34, 0.34) * sq
		camera.v_offset = _rng.randf_range(-0.26, 0.26) * sq
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


# ==============================================================================
# MODERN SWITCH-ERA CINEMATIC DIRECTOR HOOKS (ZERO DOF BLUR, NEAREST PIXEL ART)
# ==============================================================================

func enforce_zero_dof() -> void:
	if is_instance_valid(world_env) and world_env.camera_attributes is CameraAttributesPractical:
		var cap := world_env.camera_attributes as CameraAttributesPractical
		cap.dof_blur_far_enabled = false
		cap.dof_blur_near_enabled = false
		cap.dof_blur_amount = 0.0
	if is_instance_valid(camera) and camera.attributes is CameraAttributesPractical:
		var ccap := camera.attributes as CameraAttributesPractical
		ccap.dof_blur_far_enabled = false
		ccap.dof_blur_near_enabled = false
		ccap.dof_blur_amount = 0.0


func capture_cinematic_snapshot() -> Dictionary:
	enforce_zero_dof()
	var snap: Dictionary = {}
	if is_instance_valid(camera):
		snap["cam_pos"] = camera.position
		snap["cam_rot"] = camera.rotation_degrees
		snap["cam_fov"] = camera.fov
	if is_instance_valid(world_env) and world_env.environment != null:
		var env := world_env.environment
		snap["bg_color"] = env.background_color
		snap["ambient_color"] = env.ambient_light_color
		snap["ambient_energy"] = env.ambient_light_energy
		snap["fog_color"] = env.fog_light_color
		snap["fog_density"] = env.fog_density
		snap["glow_intensity"] = env.glow_intensity
	if is_instance_valid(sun_light):
		snap["sun_color"] = sun_light.light_color
		snap["sun_energy"] = sun_light.light_energy
		snap["sun_rot"] = sun_light.rotation_degrees
	_base_env_snapshot = snap.duplicate(true)
	return snap


func is_boss_shiny() -> bool:
	return _boss_is_shiny


func set_boss_shiny_state(is_shiny: bool, data: Resource = null) -> void:
	## Swaps the Stage 1 overworld Legendary Sprite3D cleanly between normal and Shiny form
	## (strictly TEXTURE_FILTER_NEAREST, using dedicated shiny sprite or ShinyPaletteSwap shader).
	_boss_is_shiny = is_shiny
	_boss_shiny_data = data
	set_boss_rearing_cinematic_pose(_boss_rearing_active)


func set_boss_rearing_cinematic_pose(active: bool) -> void:
	## Swaps Groudon between his towering dynamic roaring power-flex sprite (Stage 1 Shrine Cutscene)
	## and his grounded resting battle-idle stance, preserving exact foot contact on the altar
	## and seamlessly respecting shiny state!
	_boss_rearing_active = active
	if not is_instance_valid(boss_sprite_3d):
		return
	var tex: Texture2D = null
	var use_shiny_shader := false
	var target_size_m := 3.18 if biome_layout == "volcanic_magma_cavern" else 2.75
	if _boss_is_shiny:
		if active:
			var shiny_rear := "res://assets/sprites/legendaries/%s_rearing_roar_shiny.png" % species_id
			if ResourceLoader.exists(shiny_rear):
				tex = ResourceLoader.load(shiny_rear) as Texture2D
				target_size_m = 4.35 if species_id == "groudon" else 3.35
		if tex == null and _boss_shiny_data != null and _boss_shiny_data.has_method("resolve_shiny_cutscene_texture"):
			tex = _boss_shiny_data.call("resolve_shiny_cutscene_texture", active) as Texture2D
			if tex != null and active and species_id == "groudon":
				target_size_m = 4.35
		if tex == null:
			tex = ShinyVisuals.load_dedicated_shiny_texture(species_id)
		if tex == null:
			use_shiny_shader = true
	if tex == null:
		if active and species_id == "groudon":
			const REARING_PATH := "res://assets/sprites/legendaries/groudon_rearing_roar.png"
			if ResourceLoader.exists(REARING_PATH):
				tex = ResourceLoader.load(REARING_PATH) as Texture2D
				target_size_m = 4.35
		if tex == null:
			PortedDexLoader.ensure_loaded()
			tex = FusionSpriteBuilder._resolve_base_texture(species_id)
			if tex == null:
				tex = PortedDexLoader.get_base_sprite(species_id)
			if tex == null:
				tex = BW2SpriteAtlas.get_species_texture(species_id)
	if tex == null:
		return
	boss_sprite_3d.texture = tex
	boss_sprite_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if _boss_is_shiny and use_shiny_shader:
		var custom_sh: Shader = (_boss_shiny_data.get("shiny_palette_shader") as Shader) if _boss_shiny_data != null else null
		_boss_shiny_shader_mat = ShinyVisuals.make_shiny_material_3d(species_id, tex, false, custom_sh)
		boss_sprite_3d.material_override = _boss_shiny_shader_mat
	else:
		_boss_shiny_shader_mat = null
		if boss_sprite_3d.material_override != _boss_flare_mat:
			boss_sprite_3d.material_override = null
	var max_d := maxf(float(tex.get_width()), float(tex.get_height()))
	boss_sprite_3d.pixel_size = clampf(target_size_m / maxf(1.0, max_d), 0.015, 0.062)
	var bottom_pad_ratio := 0.0
	var bimg := tex.get_image()
	if bimg != null and bimg.get_height() > 0:
		var last_opaque_y := bimg.get_height() - 1
		for py in range(bimg.get_height() - 1, -1, -1):
			var found_row := false
			for px in range(bimg.get_width()):
				if bimg.get_pixel(px, py).a > 0.25:
					found_row = true
					break
			if found_row:
				last_opaque_y = py
				break
		bottom_pad_ratio = float(bimg.get_height() - 1 - last_opaque_y) / float(bimg.get_height())
	var full_h_m := float(tex.get_height()) * boss_sprite_3d.pixel_size
	_boss_base_pos.y = 0.67 + full_h_m * (0.50 - bottom_pad_ratio)
	boss_sprite_3d.position = _boss_base_pos + _boss_anim_offset
	if _boss_flare_mat != null:
		_boss_flare_mat.set_shader_parameter("sprite_tex", tex)


func stage_rearing_chain_shatter_moment(elem_col: Color, sec_col: Color) -> void:
	## Deterministic peak-drama staging of Stage 1: Groudon rearing high & roaring molten fire
	## while ancient golden energy chains actively snap, explode into blinding golden sparks,
	## and radiate molten shockwaves across the circular spiral altar!
	set_boss_rearing_cinematic_pose(true)
	clear_cinematic_vfx()
	var root := _ensure_cinematic_vfx_root()
	var altar_c := Vector3(_boss_base_pos.x, 0.68, _boss_base_pos.z)

	# 1. Three ignited concentric golden rune shockwave rings across the spiral dais
	for ri in range(3):
		var ring := MeshInstance3D.new()
		ring.name = "ShatterShockwaveRing_%d" % ri
		var tm := TorusMesh.new()
		var rad := 1.65 + float(ri) * 0.96
		tm.inner_radius = rad - 0.07
		tm.outer_radius = rad + 0.07
		tm.rings = 56
		tm.ring_segments = 10
		ring.mesh = tm
		ring.position = altar_c + Vector3(0.0, 0.04 + float(ri) * 0.02, 0.0)
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = Color("#FFF4B8")
		rmat.emission_enabled = true
		rmat.emission = Color("#FFC642") if ri < 2 else elem_col
		rmat.emission_energy_multiplier = 3.8 - float(ri) * 0.55
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ring.material_override = rmat
		root.add_child(ring)
		_seal_rune_rings.append(ring)

	# 2. Four Ancient Golden Energy Chains actively SNAPPING & SHATTERING mid-air!
	# Tuned for ACES tonemapping so chains stay blazing saturated GOLD/AMBER (zero blown-out white blocks!)
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#F5AE34")
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#FF8616")
	gold_mat.emission_energy_multiplier = 2.05
	gold_mat.metallic = 0.65
	gold_mat.roughness = 0.25

	var gold_hot_mat := StandardMaterial3D.new()
	gold_hot_mat.albedo_color = Color("#FFE278")
	gold_hot_mat.emission_enabled = true
	gold_hot_mat.emission = Color("#FFAE28")
	gold_hot_mat.emission_energy_multiplier = 2.65
	gold_hot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var spark_sprite_mat := StandardMaterial3D.new()
	if ResourceLoader.exists(AltarPillarVFX.TEX_EMBER):
		spark_sprite_mat.albedo_texture = ResourceLoader.load(AltarPillarVFX.TEX_EMBER) as Texture2D
		spark_sprite_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spark_sprite_mat.albedo_color = Color(1.0, 0.82, 0.30, 0.96)
	spark_sprite_mat.emission_enabled = true
	spark_sprite_mat.emission = Color("#FFAE28")
	spark_sprite_mat.emission_energy_multiplier = 2.2
	spark_sprite_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_sprite_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_sprite_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_sprite_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED

	var bronze_bollard := _load_pixel_mat("", Color("#A27342"), Vector3.ONE, 0.36)
	bronze_bollard.metallic = 0.72

	# Position chains so front-left, front-right, mid-left, mid-right snap dramatically right beside Groudon's raised arms!
	var chain_angles := [deg_to_rad(28.0), deg_to_rad(152.0), deg_to_rad(-18.0), deg_to_rad(198.0)]
	for ci in range(chain_angles.size()):
		var ang: float = chain_angles[ci]
		var chain_root := Node3D.new()
		chain_root.name = "ShatteringGoldChain_%d" % ci
		root.add_child(chain_root)
		var p_start := altar_c + Vector3(cos(ang) * 3.72, 0.08, sin(ang) * 3.72)
		var p_end := altar_c + Vector3(cos(ang) * 1.48, 2.35 if ci < 2 else 2.05, sin(ang) * 1.48)
		_add_cyl(chain_root, 0.16, 0.22, 0.34, 12, p_start + Vector3(0.0, 0.10, 0.0), bronze_bollard, true)

		# Intact anchored outer half (links 0..7) + snapping gap (8..10) + recoiling shattered links flying outward!
		var snap_pos := p_start.lerp(p_end, 0.62) + Vector3(0.0, 0.15, 0.0)
		for li in range(15):
			var u := float(li) / 14.0
			var link := MeshInstance3D.new()
			var ltm := TorusMesh.new()
			ltm.inner_radius = 0.052
			ltm.outer_radius = 0.112
			ltm.rings = 14
			ltm.ring_segments = 8
			link.mesh = ltm
			var lp := p_start.lerp(p_end, u) + Vector3(0.0, -sin(u * PI) * 0.10, 0.0)
			if li >= 8 and li <= 11:
				# Actively snapping & flying outward in an explosive golden arc!
				var blast := float(li - 7)
				var radial := Vector3(cos(ang + (blast - 2.0) * 0.32), 0.50 + blast * 0.20, sin(ang + (blast - 2.0) * 0.32))
				lp = snap_pos + radial * (0.26 + blast * 0.16)
				link.rotation_degrees = Vector3(32.0 * blast, 54.0 * blast, 25.0 * blast)
				link.scale = Vector3(0.92, 0.92, 1.32)
				link.material_override = gold_hot_mat
			elif li > 11:
				# Whipping upper chain stubs tearing off Groudon's claws!
				lp += Vector3(cos(ang) * 0.22, 0.24 + float(li - 11) * 0.10, sin(ang) * 0.22)
				link.rotation_degrees = Vector3(45.0 * float(li), rad_to_deg(-ang) + 60.0, 30.0)
				link.scale = Vector3(0.86, 0.86, 1.28)
				link.material_override = gold_hot_mat
			else:
				link.rotation_degrees = Vector3(88.0 if li % 2 == 0 else 18.0, rad_to_deg(-ang) + 90.0, 0.0)
				link.scale = Vector3(1.0, 1.0, 1.46)
				link.material_override = gold_mat
			link.position = lp
			chain_root.add_child(link)

		# Additive golden starburst flare & delicate ember sparks right at each chain snap point!
		var flash_core := MeshInstance3D.new()
		var fqm := QuadMesh.new()
		fqm.size = Vector2(0.72, 0.72)
		flash_core.mesh = fqm
		flash_core.position = snap_pos
		flash_core.material_override = spark_sprite_mat
		chain_root.add_child(flash_core)

		for si in range(10):
			var sa := float(si) * (TAU / 10.0) + float(ci) * 0.4
			var s_dist := 0.24 + float(si % 3) * 0.22
			var spk := MeshInstance3D.new()
			var sqm := QuadMesh.new()
			var ssz := 0.18 if si % 2 == 0 else 0.12
			sqm.size = Vector2(ssz, ssz)
			spk.mesh = sqm
			spk.position = snap_pos + Vector3(cos(sa) * s_dist, sin(sa) * s_dist, cos(sa + 1.1) * 0.24)
			spk.material_override = spark_sprite_mat
			spk.name = "ChainSnapSpark_%d_%d" % [ci, si]
			chain_root.add_child(spk)

		_spawn_ember_burst(snap_pos, sec_col, 24)
		_seal_chains.append(chain_root)


func restore_cinematic_snapshot(snap: Dictionary) -> void:
	_boss_is_shiny = false
	_boss_shiny_data = null
	_boss_shiny_shader_mat = null
	set_boss_rearing_cinematic_pose(false)
	_cinematic_cam_override = false
	_cinematic_show_player = false
	_cinematic_has_player_pos_override = false
	_player_knockback_offset = Vector3.ZERO
	_player_brace_scale = Vector3.ONE
	_boss_anim_offset = Vector3.ZERO
	_boss_anim_scale = 1.0
	_cutscene_focus_blend = 0.0
	_shake_trauma = 0.0
	set_boss_power_flare(0.0, 0.0, accent_color, secondary_color)
	clear_cinematic_vfx()

	var use_snap := snap if not snap.is_empty() else _base_env_snapshot
	if is_instance_valid(camera) and use_snap.has("cam_pos"):
		camera.position = use_snap["cam_pos"] as Vector3
		camera.rotation_degrees = use_snap["cam_rot"] as Vector3
		camera.fov = float(use_snap.get("cam_fov", 31.5))
	if is_instance_valid(world_env) and world_env.environment != null and use_snap.has("bg_color"):
		var env := world_env.environment
		env.background_color = use_snap["bg_color"] as Color
		env.ambient_light_color = use_snap["ambient_color"] as Color
		env.ambient_light_energy = float(use_snap.get("ambient_energy", 0.78))
		env.fog_light_color = use_snap["fog_color"] as Color
		env.fog_density = float(use_snap.get("fog_density", 0.48))
		env.glow_intensity = float(use_snap.get("glow_intensity", 0.55))
	if is_instance_valid(sun_light) and use_snap.has("sun_color"):
		sun_light.light_color = use_snap["sun_color"] as Color
		sun_light.light_energy = float(use_snap.get("sun_energy", 1.2))
		sun_light.rotation_degrees = use_snap["sun_rot"] as Vector3
	enforce_zero_dof()
	_sync_actors_from_2d(0.0)
	_update_visual_animations(0.0)
	_update_camera(0.0)


func set_cinematic_camera(pos: Vector3, rot_deg: Vector3, fov_deg: float, show_player_in_shot: bool = true) -> void:
	_cinematic_cam_override = true
	_cinematic_cam_pos = pos
	_cinematic_cam_rot_deg = rot_deg
	_cinematic_cam_fov = fov_deg
	_cinematic_show_player = show_player_in_shot
	enforce_zero_dof()
	_update_camera(0.0)


func set_cinematic_player_pose(pos_3d: Vector3, show_player: bool = true) -> void:
	_cinematic_has_player_pos_override = true
	_cinematic_player_pos_override = pos_3d
	_cinematic_show_player = show_player
	if is_instance_valid(player_sprite_3d):
		player_sprite_3d.visible = show_player
		player_sprite_3d.position = pos_3d + _player_knockback_offset
		player_sprite_3d.scale = _player_brace_scale


func get_boss_screen_uv() -> Vector2:
	if not is_instance_valid(camera) or not is_instance_valid(boss_sprite_3d):
		return Vector2(0.50, 0.42)
	var vp := get_viewport()
	if vp == null:
		return Vector2(0.50, 0.42)
	var vp_sz := vp.get_visible_rect().size
	if vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return Vector2(0.50, 0.42)
	var wp := boss_sprite_3d.global_position + Vector3(0.0, 0.25, 0.0)
	var proj := camera.unproject_position(wp)
	return Vector2(clampf(proj.x / vp_sz.x, 0.15, 0.85), clampf(proj.y / vp_sz.y, 0.15, 0.80))


func apply_elemental_lighting_mood(mood: String, blend: float, elem_col: Color) -> void:
	if not is_instance_valid(world_env) or world_env.environment == null:
		return
	enforce_zero_dof()
	var base := _base_env_snapshot
	if base.is_empty():
		base = capture_cinematic_snapshot()
	var t := clampf(blend, 0.0, 1.0)
	var target_bg := Color(0.18, 0.025, 0.018)
	var target_amb := Color(0.76, 0.24, 0.10)
	var target_sun := Color(1.0, 0.54, 0.22)
	var target_sun_e := 1.75
	var target_glow := 0.88
	match mood.strip_edges().to_lower():
		"glacial_aurora":
			target_bg = Color(0.03, 0.07, 0.17)
			target_amb = Color(0.24, 0.56, 0.84)
			target_sun = Color(0.76, 0.94, 1.0)
			target_sun_e = 1.55
			target_glow = 0.72
		"abyssal_storm":
			target_bg = Color(0.02, 0.05, 0.16)
			target_amb = Color(0.14, 0.48, 0.78)
			target_sun = Color(0.54, 0.90, 1.0)
			target_sun_e = 1.55
			target_glow = 0.78
		"sky_tempest":
			target_bg = Color(0.06, 0.20, 0.24)
			target_amb = Color(0.32, 0.82, 0.62)
			target_sun = Color(0.92, 1.0, 0.72)
			target_sun_e = 1.75
			target_glow = 0.80
		"void_eclipse":
			target_bg = Color(0.05, 0.02, 0.12)
			target_amb = Color(0.46, 0.26, 0.78)
			target_sun = Color(1.0, 0.74, 0.36)
			target_sun_e = 1.55
			target_glow = 0.82
		_: # volcanic_crimson
			target_bg = Color(0.14, 0.024, 0.018)
			target_amb = Color(0.68, 0.22, 0.10)
			target_sun = Color(1.0, 0.56, 0.24)
			target_sun_e = 1.60
			target_glow = 0.72

	var env := world_env.environment
	env.background_color = (base.get("bg_color", env.background_color) as Color).lerp(target_bg, t)
	env.ambient_light_color = (base.get("ambient_color", env.ambient_light_color) as Color).lerp(target_amb, t)
	env.ambient_light_energy = lerpf(float(base.get("ambient_energy", 0.78)), 0.94, t)
	env.fog_light_color = (base.get("fog_color", env.fog_light_color) as Color).lerp(target_bg.lightened(0.16), t)
	env.glow_intensity = lerpf(float(base.get("glow_intensity", 0.55)), target_glow, t)
	if is_instance_valid(sun_light):
		sun_light.light_color = (base.get("sun_color", sun_light.light_color) as Color).lerp(target_sun, t)
		sun_light.light_energy = lerpf(float(base.get("sun_energy", 1.2)), target_sun_e, t)


func set_boss_power_flare(flare_mix: float, rim_intensity: float, elem_col: Color, core_col: Color = Color("#FFF4C2")) -> void:
	## Drives crisp TEXTURE_FILTER_NEAREST 2-frame white-gold silhouette flare & elemental rim glow!
	if not is_instance_valid(boss_sprite_3d):
		return
	if flare_mix <= 0.005 and rim_intensity <= 0.005:
		boss_sprite_3d.material_override = _boss_shiny_shader_mat if (_boss_is_shiny and _boss_shiny_shader_mat != null) else null
		boss_sprite_3d.modulate = Color.WHITE
		return
	if _boss_flare_mat == null:
		var sh := ResourceLoader.load("res://shaders/shrine/boss_silhouette_flare.gdshader") as Shader
		if sh != null:
			_boss_flare_mat = ShaderMaterial.new()
			_boss_flare_mat.shader = sh
	if _boss_flare_mat != null and boss_sprite_3d.texture != null:
		_boss_flare_mat.set_shader_parameter("sprite_tex", boss_sprite_3d.texture)
		_boss_flare_mat.set_shader_parameter("flare_mix", clampf(flare_mix, 0.0, 1.0))
		_boss_flare_mat.set_shader_parameter("flare_color", core_col)
		_boss_flare_mat.set_shader_parameter("flare_boost", 2.35)
		_boss_flare_mat.set_shader_parameter("rim_intensity", clampf(rim_intensity, 0.0, 1.0))
		_boss_flare_mat.set_shader_parameter("rim_color", elem_col)
		boss_sprite_3d.material_override = _boss_flare_mat
	else:
		boss_sprite_3d.modulate = Color.WHITE.lerp(core_col * 2.2, clampf(flare_mix, 0.0, 1.0))


func play_player_knockback_brace(instant: bool = false) -> void:
	## Subtle 1-step physical knockback & braced crouch on OverworldPlayer during Legendary Power-Flex!
	if not is_instance_valid(player_sprite_3d):
		return
	_spawn_player_brace_dust()
	if instant or not is_inside_tree():
		_player_knockback_offset = Vector3(0.0, -0.05, 0.42)
		_player_brace_scale = Vector3(1.10, 0.90, 1.0)
		_sync_actors_from_2d(0.0)
		return
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_player_knockback_offset", Vector3(0.0, -0.06, 0.48), 0.14)
	tw.parallel().tween_property(self, "_player_brace_scale", Vector3(1.14, 0.86, 1.0), 0.12)
	tw.chain().tween_property(self, "_player_knockback_offset", Vector3(0.0, -0.03, 0.36), 0.18)
	tw.parallel().tween_property(self, "_player_brace_scale", Vector3(1.04, 0.96, 1.0), 0.18)


func _spawn_player_brace_dust() -> void:
	if not is_instance_valid(player_sprite_3d):
		return
	var root := _ensure_cinematic_vfx_root()
	var puff := GPUParticles3D.new()
	puff.name = "PlayerBraceDustGPU"
	puff.position = player_sprite_3d.position + Vector3(0.0, -0.42, 0.15)
	puff.one_shot = true
	puff.explosiveness = 0.92
	puff.amount = 14
	puff.lifetime = 0.55
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.45, 1.0)
	pm.spread = 58.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.9
	pm.gravity = Vector3(0.0, -1.8, 0.0)
	pm.scale_min = 0.8
	pm.scale_max = 1.5
	puff.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = Color(0.88, 0.78, 0.64, 0.80)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	puff.draw_pass_1 = qm
	root.add_child(puff)
	puff.emitting = true


func _ensure_cinematic_vfx_root() -> Node3D:
	if not is_instance_valid(_cinematic_vfx_root):
		_cinematic_vfx_root = Node3D.new()
		_cinematic_vfx_root.name = "CinematicSealVFXRoot"
		add_child(_cinematic_vfx_root)
	return _cinematic_vfx_root


func clear_cinematic_vfx() -> void:
	_seal_rune_rings.clear()
	_seal_chains.clear()
	_energy_pillar_node = null
	_monolith_prism_root = null
	_monolith_crack_mats.clear()
	_monolith_body_mat = null
	_world_shift_steps.clear()
	_active_shards.clear()
	if is_instance_valid(_shiny_starburst_root):
		_shiny_starburst_root.queue_free()
		_shiny_starburst_root = null
	if is_instance_valid(_cinematic_vfx_root):
		_cinematic_vfx_root.queue_free()
		_cinematic_vfx_root = null


func spawn_legendary_shiny_starburst(instant_showcase: bool = false) -> Node3D:
	## Iconic Golden Star-Burst VFX at the climax of Beat 3 Power-Flex for Shiny Legendaries!
	## Spawns an expanding ring of crisp TEXTURE_FILTER_NEAREST 4-point & 8-point golden-cyan
	## pixel stars encircling the towering Legendary + GPU star trails + warm gold flash light.
	if is_instance_valid(_shiny_starburst_root):
		_shiny_starburst_root.queue_free()
	var root := _ensure_cinematic_vfx_root()
	_shiny_starburst_root = Node3D.new()
	_shiny_starburst_root.name = "LegendaryShinyStarburstVFX"
	var center := Vector3(_boss_base_pos.x, _boss_base_pos.y + 0.12, _boss_base_pos.z + 0.42)
	_shiny_starburst_root.position = center
	root.add_child(_shiny_starburst_root)

	var tex_4pt := ShinyVisuals.get_star_particle_texture()
	var tex_8pt := ShinyVisuals.get_star_8pt_particle_texture()

	# 1. Subtle Translucent Golden-Cyan Sparkle Halo Ring framing the silhouette (ACES-safe!)
	var halo := MeshInstance3D.new()
	halo.name = "ShinyHaloRing"
	var htm := TorusMesh.new()
	htm.inner_radius = 2.26
	htm.outer_radius = 2.33
	htm.rings = 48
	htm.ring_segments = 8
	halo.mesh = htm
	halo.rotation_degrees = Vector3(72.0, 0.0, 0.0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.90, 0.44, 0.24)
	hmat.emission_enabled = true
	hmat.emission = Color("#FFD654")
	hmat.emission_energy_multiplier = 1.15
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo.material_override = hmat
	_shiny_starburst_root.add_child(halo)

	# 2. Primary Expanding Ring of 12 Crisp 8-Point & 4-Point Pixel Stars around silhouette perimeter!
	var outer_count := 12
	for si in range(outer_count):
		var ang := (float(si) / float(outer_count)) * TAU + 0.22
		var is_major := (si % 2 == 0)
		var star := Sprite3D.new()
		star.name = "ShinyRingStar_%d" % si
		star.texture = tex_8pt if is_major else tex_4pt
		star.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		star.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		star.shaded = false
		star.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		star.transparent = true
		star.no_depth_test = false
		star.render_priority = 12
		star.pixel_size = 0.036 if is_major else 0.030
		star.modulate = Color(1.0, 0.95, 0.68, 1.0) if (si % 3 != 1) else Color(0.68, 0.96, 1.0, 1.0)
		var dir_v := Vector3(cos(ang) * 1.24, sin(ang) * 0.94 + 0.12, sin(ang * 2.0) * 0.20 + 0.28)
		_shiny_starburst_root.add_child(star)
		if instant_showcase or not is_inside_tree():
			var r_show := 2.48 if is_major else 2.06
			star.position = dir_v * r_show
			star.scale = Vector3.ONE * (1.12 if is_major else 0.92)
		else:
			star.position = dir_v * 0.45
			star.scale = Vector3.ONE * 0.20
			var stw := star.create_tween()
			var delay := 0.025 * float(si % 4)
			var dur := 0.78 if is_major else 0.68
			var target_r := 3.05 if is_major else 2.48
			if delay > 0.0:
				stw.tween_interval(delay)
			stw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			stw.tween_property(star, "position", dir_v * target_r, dur)
			stw.parallel().tween_property(star, "scale", Vector3.ONE * (1.28 if is_major else 1.02), dur * 0.38)
			stw.chain().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
			stw.tween_property(star, "scale", Vector3.ONE * 0.04, 0.26)
			stw.parallel().tween_property(star, "modulate:a", 0.0, 0.26)

	# 3. Inner Trailing Glitter Ring (8 smaller crisp 4-point & 8-point stars hugging outer silhouette cleanly)
	for ti in range(8):
		var tang := (float(ti) / 8.0) * TAU + 0.52
		var tstar := Sprite3D.new()
		tstar.name = "ShinyInnerSparkle_%d" % ti
		tstar.texture = tex_4pt if (ti % 2 == 0) else tex_8pt
		tstar.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		tstar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		tstar.shaded = false
		tstar.transparent = true
		tstar.render_priority = 11
		tstar.pixel_size = 0.022 if (ti % 2 == 0) else 0.026
		tstar.modulate = Color(0.64, 0.96, 1.0, 0.95) if (ti % 2 == 1) else Color(1.0, 0.92, 0.56, 0.98)
		var tdir := Vector3(cos(tang) * 1.24, sin(tang) * 0.90 + 0.14, 0.34)
		_shiny_starburst_root.add_child(tstar)
		if instant_showcase or not is_inside_tree():
			tstar.position = tdir * (1.68 + float(ti % 2) * 0.22)
			tstar.scale = Vector3.ONE * (0.90 if ti % 2 == 0 else 1.02)
		else:
			tstar.position = tdir * 0.32
			tstar.scale = Vector3.ONE * 0.15
			var itw := tstar.create_tween()
			itw.tween_interval(0.10 + 0.02 * float(ti % 3))
			itw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			itw.tween_property(tstar, "position", tdir * 2.15, 0.62)
			itw.parallel().tween_property(tstar, "scale", Vector3.ONE * 1.08, 0.28)
			itw.chain().tween_property(tstar, "modulate:a", 0.0, 0.25)

	# 4. Balanced Golden Flash Light + Dual 4pt/8pt GPU Star Particle Bursts (keeps dais spiral crisp!)
	var flash_l := OmniLight3D.new()
	flash_l.name = "ShinyBurstOmniLight"
	flash_l.position = Vector3(0.0, 0.55, 1.35)
	flash_l.light_color = Color("#FFE074")
	flash_l.light_energy = 1.05 if instant_showcase else 2.2
	flash_l.omni_range = 9.5
	_shiny_starburst_root.add_child(flash_l)

	if not instant_showcase:
		var gpu4 := ShinyVisuals.make_shiny_sparkle_particles_3d(true, 1.45)
		_shiny_starburst_root.add_child(gpu4)
		var gpu8 := ShinyVisuals.make_shiny_star8_particles_3d(true, 1.75)
		_shiny_starburst_root.add_child(gpu8)
		if is_inside_tree():
			halo.scale = Vector3.ONE * 0.28
			var htw := halo.create_tween()
			htw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			htw.tween_property(halo, "scale", Vector3.ONE * 1.48, 0.65)
			htw.parallel().tween_property(hmat, "albedo_color:a", 0.0, 0.65)
			htw.parallel().tween_property(flash_l, "light_energy", 0.0, 0.72)

	return _shiny_starburst_root


func setup_sealed_state_for_style(style_name: String, elem_col: Color, sec_col: Color) -> void:
	## Mounts physical 3D seal geometry on the altar matching the encounter's cinematic_style!
	clear_cinematic_vfx()
	var root := _ensure_cinematic_vfx_root()
	var altar_c := Vector3(_boss_base_pos.x, 0.68, _boss_base_pos.z)
	var st := style_name.strip_edges().to_upper()

	match st:
		"RESONANCE_SURGE":
			# 1. Three Concentric Carved Shrine Rune Rings (ignite outward in sequence!)
			for ri in range(3):
				var ring := MeshInstance3D.new()
				ring.name = "ResonanceRuneRing_%d" % ri
				var tm := TorusMesh.new()
				var rad := 1.45 + float(ri) * 0.92
				tm.inner_radius = rad - 0.08
				tm.outer_radius = rad + 0.08
				tm.rings = 48
				tm.ring_segments = 10
				ring.mesh = tm
				ring.position = altar_c + Vector3(0.0, 0.04 + float(ri) * 0.02, 0.0)
				var rmat := StandardMaterial3D.new()
				rmat.albedo_color = Color("#8C6239")
				rmat.emission_enabled = true
				rmat.emission = elem_col
				rmat.emission_energy_multiplier = 0.25
				rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				ring.material_override = rmat
				root.add_child(ring)
				_seal_rune_rings.append(ring)

			# 2. Four Tight Interlocking Forged Bronze/Obsidian Seal-Chains anchored into altar bollards!
			var bronze_link_mat := _load_pixel_mat("", Color("#A27342"), Vector3.ONE, 0.34)
			bronze_link_mat.metallic = 0.72
			var dark_link_mat := _load_pixel_mat("", Color("#242630"), Vector3.ONE, 0.44)
			dark_link_mat.metallic = 0.62
			var tether_mat := _load_pixel_mat("", elem_col, Vector3.ONE, 0.28, elem_col, 0.48)
			for ci in range(4):
				var ang := deg_to_rad(36.0 + float(ci) * 90.0)
				var chain_root := Node3D.new()
				chain_root.name = "SealChain_%d" % ci
				root.add_child(chain_root)
				var p_start := altar_c + Vector3(cos(ang) * 3.68, 0.08, sin(ang) * 3.68)
				var p_end := altar_c + Vector3(cos(ang) * 1.38, 1.18, sin(ang) * 1.38)
				# Heavy cast-bronze anchor bollard at the outer altar rim
				_add_cyl(chain_root, 0.16, 0.22, 0.34, 12, p_start + Vector3(0.0, 0.10, 0.0), bronze_link_mat, true)
				# Continuous glowing rune-tether spine running through the interlocking chain links
				var span := p_end - p_start
				var spine := _add_cyl(chain_root, 0.032, 0.032, span.length(), 8, p_start.lerp(p_end, 0.5) + Vector3(0.0, -0.06, 0.0), tether_mat, false)
				spine.look_at_from_position(p_start.lerp(p_end, 0.5) + Vector3(0.0, -0.06, 0.0), p_end, Vector3.UP)
				spine.rotate_object_local(Vector3.RIGHT, PI * 0.5)
				for li in range(16):
					var u := float(li) / 15.0
					var link := MeshInstance3D.new()
					var ltm := TorusMesh.new()
					ltm.inner_radius = 0.055
					ltm.outer_radius = 0.115
					ltm.rings = 14
					ltm.ring_segments = 8
					link.mesh = ltm
					var lp := p_start.lerp(p_end, u) + Vector3(0.0, -sin(u * PI) * 0.12, 0.0)
					link.position = lp
					link.scale = Vector3(1.0, 1.0, 1.45)
					link.rotation_degrees = Vector3(88.0 if li % 2 == 0 else 18.0, rad_to_deg(-ang) + 90.0, 0.0)
					link.material_override = bronze_link_mat.duplicate() if li % 2 == 0 else dark_link_mat.duplicate()
					chain_root.add_child(link)
				_seal_chains.append(chain_root)

			# 3. Towering Translucent Elemental Energy Pillar framing the altar without washing out Groudon!
			_energy_pillar_node = Node3D.new()
			_energy_pillar_node.name = "ResonanceEnergyPillar3D"
			_energy_pillar_node.position = altar_c
			_energy_pillar_node.visible = false
			root.add_child(_energy_pillar_node)
			for pi in range(2):
				var cyl := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 2.65 if pi == 0 else 2.10
				cm.bottom_radius = 2.85 if pi == 0 else 2.25
				cm.height = 10.5
				cm.radial_segments = 32
				cm.cap_top = false
				cm.cap_bottom = false
				cyl.mesh = cm
				cyl.position = Vector3(0.0, 5.2, 0.0)
				var pmat := StandardMaterial3D.new()
				pmat.albedo_color = Color(elem_col.r, elem_col.g, elem_col.b, 0.11 if pi == 0 else 0.14)
				pmat.emission_enabled = true
				pmat.emission = elem_col if pi == 0 else sec_col
				pmat.emission_energy_multiplier = 1.35 if pi == 0 else 1.75
				pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
				pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				cyl.material_override = pmat
				_energy_pillar_node.add_child(cyl)

		"MONOLITH_AWAKENING":
			# Cracked Paleo-Tech Obsidian Prism encasing the Legendary until shattered!
			set_boss_visible(false)
			_monolith_prism_root = Node3D.new()
			_monolith_prism_root.name = "MonolithSealPrism3D"
			_monolith_prism_root.position = altar_c
			root.add_child(_monolith_prism_root)

			_monolith_body_mat = _load_pixel_mat(
				"res://assets/tiles/legendary_shrines/pillar_carved_basalt.png",
				Color("#242834"),
				Vector3(2.0, 2.5, 1.0),
				0.55,
				elem_col,
				0.10
			).duplicate() as StandardMaterial3D

			var main_prism := _add_cyl(_monolith_prism_root, 0.25, 1.38, 3.65, 6, Vector3(0.0, 1.82, 0.0), _monolith_body_mat, true)
			main_prism.name = "ObsidianPrismCore"
			_add_cyl(_monolith_prism_root, 1.48, 1.62, 0.32, 6, Vector3(0.0, 0.16, 0.0), _load_pixel_mat("", Color("#8C6239"), Vector3.ONE, 0.42), true)

			# 6 Glowing Fracture Seams wrapping the obsidian prism (escalate basalt -> amber -> molten white!)
			for fi in range(6):
				var fang := float(fi) * TAU / 6.0
				var cmat := StandardMaterial3D.new()
				cmat.albedo_color = Color("#3A3E4A")
				cmat.emission_enabled = true
				cmat.emission = elem_col
				cmat.emission_energy_multiplier = 0.25
				cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_monolith_crack_mats.append(cmat)
				var crack := _add_box(
					_monolith_prism_root,
					Vector3(0.11, 2.85, 0.16),
					Vector3(cos(fang) * 0.92, 1.65, sin(fang) * 0.92),
					cmat,
					false,
					Vector3(14.0 * sin(fang), rad_to_deg(-fang), -14.0 * cos(fang))
				)
				crack.name = "MonolithCrackSeam_%d" % fi

		"APEX_DESCENT":
			# Legendary starts soaring high above the dais; small ground shadow waiting to expand!
			_boss_anim_offset = Vector3(0.0, 9.8, -1.6)
			_boss_anim_scale = 0.78
			if is_instance_valid(boss_shadow_3d):
				boss_shadow_3d.scale = Vector3(0.18, 1.0, 0.18)

		"WORLD_SHIFT_PATH":
			# 6 Paired Carved Basalt Pillars & Glowing Amber Light-Stairs tucked beneath the causeway!
			var pmat := _load_pixel_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color.WHITE, Vector3(1.5, 1.5, 1.0), 0.85)
			var gmat := _load_pixel_mat("", elem_col, Vector3.ONE, 0.22, elem_col, 2.5)
			for si in range(6):
				var step_node := Node3D.new()
				step_node.name = "WorldShiftStep_%d" % si
				var sz := 4.4 - float(si) * 0.82
				step_node.position = Vector3(0.0, -1.55, sz)
				root.add_child(step_node)
				_add_box(step_node, Vector3(3.4, 0.22, 0.62), Vector3(0.0, 0.11, 0.0), pmat, true)
				_add_box(step_node, Vector3(3.0, 0.06, 0.16), Vector3(0.0, 0.24, 0.0), gmat, false)
				for side: float in [-1.95, 1.95]:
					_add_cyl(step_node, 0.24, 0.30, 1.25 + float(si) * 0.18, 8, Vector3(side, 0.65, 0.0), pmat, true)
					_add_cyl(step_node, 0.14, 0.14, 0.22, 8, Vector3(side, 1.38 + float(si) * 0.18, 0.0), gmat, false)
				_world_shift_steps.append(step_node)


func animate_seal_break_style(style_name: String, elem_col: Color, sec_col: Color, instant: bool = false) -> void:
	## Executes Beat 2 physical 3D seal-breaking set-pieces for all 4 cinematic styles!
	var st := style_name.strip_edges().to_upper()
	var altar_c := Vector3(_boss_base_pos.x, 0.68, _boss_base_pos.z)
	set_relic_inserted(true)

	match st:
		"RESONANCE_SURGE":
			set_boss_rearing_cinematic_pose(true)
			if _seal_rune_rings.is_empty():
				setup_sealed_state_for_style(st, elem_col, sec_col)
			# 1. Ignite 3 concentric shrine rune rings outward in sequence!
			for ri in range(_seal_rune_rings.size()):
				var ring := _seal_rune_rings[ri]
				if not is_instance_valid(ring):
					continue
				var rmat := ring.material_override as StandardMaterial3D
				if rmat != null:
					rmat.albedo_color = sec_col
					rmat.emission = elem_col.lightened(0.25)
					rmat.emission_energy_multiplier = 4.2
				add_camera_shake(0.28 + float(ri) * 0.12)
				trigger_awakening_pulse(4.5 + float(ri) * 1.4)
				if not instant and is_inside_tree():
					await get_tree().create_timer(0.14).timeout

			# 2. Snap physical bronze/obsidian seal-chains outward & dissolve into pixel embers!
			for ci in range(_seal_chains.size()):
				var ch := _seal_chains[ci]
				if not is_instance_valid(ch):
					continue
				var ang := deg_to_rad(42.0 + float(ci) * 90.0)
				for link in ch.get_children():
					if link is MeshInstance3D:
						var lm := (link as MeshInstance3D).material_override as StandardMaterial3D
						if lm != null:
							lm.emission = Color("#FFF4C2")
							lm.emission_energy_multiplier = 5.0
						if not instant:
							_launch_flying_shard(
								link as MeshInstance3D,
								Vector3(cos(ang) * randf_range(3.2, 6.2), randf_range(2.2, 4.8), sin(ang) * randf_range(3.2, 6.2))
							)
				_spawn_ember_burst(altar_c + Vector3(cos(ang) * 2.1, 0.9, sin(ang) * 2.1), elem_col, 16)
			if AudioManager != null:
				AudioManager.play_sfx("sfx_iron_clang", 0.04, -1.0)
			add_camera_shake(0.68)

			# 3. Erupt towering elemental energy pillar around the altar!
			if is_instance_valid(_energy_pillar_node):
				_energy_pillar_node.visible = true
				_energy_pillar_node.scale = Vector3(0.25, 1.0, 0.25)
				if instant or not is_inside_tree():
					_energy_pillar_node.scale = Vector3(1.08, 1.0, 1.08)
					for ch_clean in _seal_chains:
						if is_instance_valid(ch_clean):
							ch_clean.visible = false
				else:
					var ptw := create_tween()
					ptw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
					ptw.tween_property(_energy_pillar_node, "scale", Vector3(1.12, 1.0, 1.12), 0.34)
					await ptw.finished

		"MONOLITH_AWAKENING":
			if not is_instance_valid(_monolith_prism_root):
				setup_sealed_state_for_style(st, elem_col, sec_col)
			# 3 Escalating Glow Stages: Basalt -> Amber/Element -> Molten White!
			var stages: Array[Dictionary] = [
				{ "col": Color("#8C6239"), "energy": 1.2, "shake": 0.25, "scale": 1.02 },
				{ "col": elem_col, "energy": 3.4, "shake": 0.48, "scale": 1.06 },
				{ "col": Color("#FFFBE6"), "energy": 6.8, "shake": 0.78, "scale": 1.12 },
			]
			for s_cfg in stages:
				var scol := s_cfg["col"] as Color
				var seng := float(s_cfg["energy"])
				for cm in _monolith_crack_mats:
					cm.albedo_color = scol
					cm.emission = scol
					cm.emission_energy_multiplier = seng
				if _monolith_body_mat != null:
					_monolith_body_mat.emission = scol
					_monolith_body_mat.emission_energy_multiplier = seng * 0.22
				if is_instance_valid(_monolith_prism_root):
					_monolith_prism_root.scale = Vector3.ONE * float(s_cfg["scale"])
				add_camera_shake(float(s_cfg["shake"]))
				trigger_awakening_pulse(seng)
				if not instant and is_inside_tree():
					await get_tree().create_timer(0.24).timeout

			# Physically shatter monolith into 24 crisp pixel-textured rock/crystal shards!
			if is_instance_valid(_monolith_prism_root):
				_monolith_prism_root.visible = false
			_spawn_monolith_shatter_shards(altar_c + Vector3(0.0, 1.45, 0.0), elem_col, sec_col, 24)
			_spawn_ember_burst(altar_c + Vector3(0.0, 1.5, 0.0), sec_col, 26)
			if AudioManager != null:
				AudioManager.play_sfx("sfx_wall_collapse", 0.03, -1.0)
			set_boss_visible(true)
			_boss_anim_scale = 1.14
			add_camera_shake(0.90)
			trigger_awakening_pulse(9.0)
			if not instant and is_inside_tree():
				var stw := create_tween()
				stw.tween_property(self, "_boss_anim_scale", 1.0, 0.28)
				await stw.finished
			else:
				_boss_anim_scale = 1.0

		"APEX_DESCENT":
			# Tilt skyward, rapidly expand ground shadow, then slam Legendary onto dais!
			set_boss_visible(true)
			if instant or not is_inside_tree():
				_boss_anim_offset = Vector3.ZERO
				_boss_anim_scale = 1.06
				if is_instance_valid(boss_shadow_3d):
					boss_shadow_3d.scale = Vector3.ONE
				trigger_awakening_pulse(8.5)
				return
			var saved_rot := _cinematic_cam_rot_deg
			var sky_tw := create_tween()
			sky_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			sky_tw.tween_property(self, "_cinematic_cam_rot_deg", Vector3(20.0, saved_rot.y, 0.0), 0.34)
			if is_instance_valid(boss_shadow_3d):
				sky_tw.parallel().tween_property(boss_shadow_3d, "scale", Vector3(1.36, 1.0, 1.36), 0.42)
			await sky_tw.finished

			var slam_tw := create_tween()
			slam_tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			slam_tw.tween_property(self, "_boss_anim_offset", Vector3.ZERO, 0.36)
			slam_tw.parallel().tween_property(self, "_boss_anim_scale", 1.14, 0.36)
			slam_tw.parallel().tween_property(self, "_cinematic_cam_rot_deg", saved_rot, 0.34)
			await slam_tw.finished
			if is_instance_valid(boss_shadow_3d):
				boss_shadow_3d.scale = Vector3.ONE
			add_camera_shake(0.95)
			trigger_awakening_pulse(9.2)
			_spawn_ember_burst(altar_c + Vector3(0.0, 0.3, 0.0), elem_col, 28)
			var settle := create_tween()
			settle.tween_property(self, "_boss_anim_scale", 1.0, 0.22)
			await settle.finished

		"WORLD_SHIFT_PATH":
			if _world_shift_steps.is_empty():
				setup_sealed_state_for_style(st, elem_col, sec_col)
			# Sequential rising wave of basalt pillars & glowing light-stairs along causeway!
			for si in range(_world_shift_steps.size()):
				var step_n := _world_shift_steps[si]
				if not is_instance_valid(step_n):
					continue
				var target_y := 0.04 + float(si) * 0.08
				_spawn_ember_burst(Vector3(0.0, target_y + 0.3, step_n.position.z), elem_col, 10)
				if instant or not is_inside_tree():
					step_n.position.y = target_y
				else:
					var rtw := create_tween()
					rtw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					rtw.tween_property(step_n, "position:y", target_y, 0.22)
					add_camera_shake(0.22)
					await get_tree().create_timer(0.09).timeout
			trigger_awakening_pulse(7.5)


func _spawn_monolith_shatter_shards(origin: Vector3, elem_col: Color, sec_col: Color, count: int = 24) -> void:
	var root := _ensure_cinematic_vfx_root()
	var rock_mat := _load_pixel_mat("res://assets/tiles/legendary_shrines/pillar_carved_basalt.png", Color("#323644"), Vector3.ONE, 0.72)
	var crys_mat := _load_pixel_mat("", sec_col, Vector3.ONE, 0.20, elem_col, 2.8)
	for i in range(count):
		var mi := MeshInstance3D.new()
		mi.name = "MonolithShard_%d" % i
		var cm := CylinderMesh.new()
		var sz := randf_range(0.14, 0.34)
		cm.top_radius = 0.0
		cm.bottom_radius = sz * 0.55
		cm.height = sz * randf_range(1.1, 2.0)
		cm.radial_segments = 5
		mi.mesh = cm
		var ang := float(i) * (TAU / float(maxi(1, count))) + randf_range(-0.22, 0.22)
		mi.position = origin + Vector3(cos(ang) * randf_range(0.2, 0.7), randf_range(-0.6, 0.8), sin(ang) * randf_range(0.2, 0.7))
		mi.material_override = crys_mat if i % 3 == 0 else rock_mat
		root.add_child(mi)
		var spd := randf_range(3.0, 6.8)
		_launch_flying_shard(mi, Vector3(cos(ang) * spd, randf_range(2.0, 5.4), sin(ang) * spd))


func _launch_flying_shard(node: MeshInstance3D, vel: Vector3) -> void:
	_active_shards.append({
		"node": node,
		"vel": vel,
		"spin": Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0)),
		"life": 1.35,
	})


func _update_active_shards(delta: float) -> void:
	if _active_shards.is_empty():
		return
	for i in range(_active_shards.size() - 1, -1, -1):
		var entry := _active_shards[i]
		var nd := entry.get("node") as Node3D
		var life := float(entry.get("life", 0.0)) - delta
		if not is_instance_valid(nd) or life <= 0.0:
			if is_instance_valid(nd):
				nd.visible = false
			_active_shards.remove_at(i)
			continue
		var vel := entry["vel"] as Vector3
		vel.y -= 12.5 * delta
		entry["vel"] = vel
		entry["life"] = life
		nd.position += vel * delta
		nd.rotation += (entry["spin"] as Vector3) * delta
		if life < 0.35:
			nd.scale = Vector3.ONE * clampf(life / 0.35, 0.05, 1.0)


func _spawn_ember_burst(origin: Vector3, elem_col: Color, amount: int = 18) -> void:
	var root := _ensure_cinematic_vfx_root()
	var gp := GPUParticles3D.new()
	gp.position = origin
	gp.one_shot = true
	gp.explosiveness = 0.90
	gp.amount = amount
	gp.lifetime = 0.85
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 80.0
	pm.initial_velocity_min = 1.4
	pm.initial_velocity_max = 3.8
	pm.gravity = Vector3(0.0, -2.0, 0.0)
	pm.scale_min = 0.7
	pm.scale_max = 1.6
	gp.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.15, 0.15)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = elem_col.lightened(0.35)
	qmat.emission_enabled = true
	qmat.emission = elem_col
	qmat.emission_energy_multiplier = 3.2
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = qmat
	gp.draw_pass_1 = qm
	root.add_child(gp)
	gp.emitting = true
