class_name LightingManager
extends RefCounted

## Centralized Story-Driven HD-2D Lighting & Atmosphere Director for Amber Epoch.
## Shared by OverworldZone2D (HD2DOverworldStage) and HD2DBattleStage so every battle
## seamlessly mirrors the player's current location, era, and story beat.

const LIGHTING_PRESETS: Dictionary = {
	"DAYLIGHT_MORNING": {
		"sun_color": Color(1.0, 0.96, 0.88),
		"sun_energy": 1.46,
		"sun_rot": Vector3(-40.0, -36.0, 0.0),
		"shadow_blur": 1.5,
		"ambient_color": Color(0.72, 0.84, 0.98),
		"ambient_energy": 0.56,
		"sky_top": Color(0.28, 0.50, 0.72),
		"sky_horizon": Color(0.84, 0.88, 0.86),
		"ground_horizon": Color(0.32, 0.36, 0.28),
		"fog_enabled": true,
		"fog_color": Color(0.76, 0.82, 0.82),
		"fog_density": 0.005,
		"saturation": 1.02,
		"contrast": 1.07,
		"exposure": 0.94,
		"glow_intensity": 0.24,
		"glow_threshold": 1.22,
		"godray_color": Color(1.0, 0.95, 0.82),
		"godray_alpha": 0.11,
		"particle_mode": "pollen",
		"particle_color": Color(1.0, 0.94, 0.64, 0.72),
		"particle_count": 32,
		"perimeter_light_color": Color(0, 0, 0, 0),
		"perimeter_light_energy": 0.0,
		"lightning": false,
	},
	"AFTERNOON_GOLDEN": {
		"sun_color": Color(1.0, 0.84, 0.62),
		"sun_energy": 1.68,
		"sun_rot": Vector3(-28.0, -45.0, 0.0),
		"shadow_blur": 1.5,
		"ambient_color": Color(0.92, 0.74, 0.54),
		"ambient_energy": 0.48,
		"sky_top": Color(0.30, 0.38, 0.56),
		"sky_horizon": Color(0.92, 0.68, 0.42),
		"ground_horizon": Color(0.36, 0.28, 0.22),
		"fog_enabled": true,
		"fog_color": Color(0.82, 0.66, 0.46),
		"fog_density": 0.008,
		"saturation": 1.08,
		"contrast": 1.11,
		"exposure": 0.93,
		"glow_intensity": 0.28,
		"glow_threshold": 1.18,
		"godray_color": Color(1.0, 0.82, 0.48),
		"godray_alpha": 0.15,
		"particle_mode": "pollen",
		"particle_color": Color(1.0, 0.84, 0.42, 0.78),
		"particle_count": 38,
		"perimeter_light_color": Color(1.0, 0.70, 0.28),
		"perimeter_light_energy": 0.75,
		"lightning": false,
	},
	"CANOPY_DAPPLED": {
		"sun_color": Color(0.94, 0.98, 0.78),
		"sun_energy": 1.28,
		"sun_rot": Vector3(-48.0, -32.0, 0.0),
		"shadow_blur": 1.6,
		"ambient_color": Color(0.42, 0.70, 0.52),
		"ambient_energy": 0.54,
		"sky_top": Color(0.18, 0.36, 0.28),
		"sky_horizon": Color(0.50, 0.68, 0.48),
		"ground_horizon": Color(0.20, 0.28, 0.18),
		"fog_enabled": true,
		"fog_color": Color(0.44, 0.58, 0.44),
		"fog_density": 0.011,
		"saturation": 1.04,
		"contrast": 1.09,
		"exposure": 0.92,
		"glow_intensity": 0.26,
		"glow_threshold": 1.18,
		"godray_color": Color(0.86, 1.0, 0.72),
		"godray_alpha": 0.17,
		"particle_mode": "spores",
		"particle_color": Color(0.66, 0.96, 0.56, 0.76),
		"particle_count": 42,
		"perimeter_light_color": Color(0.54, 0.88, 0.48),
		"perimeter_light_energy": 0.45,
		"lightning": false,
	},
	"CAVERN_VOLCANIC": {
		"sun_color": Color(1.0, 0.82, 0.58),
		"sun_energy": 1.42,
		"sun_rot": Vector3(-44.0, -26.0, 0.0),
		"shadow_blur": 1.5,
		"ambient_color": Color(0.56, 0.40, 0.44),
		"ambient_energy": 0.64,
		"sky_top": Color(0.09, 0.06, 0.12),
		"sky_horizon": Color(0.36, 0.14, 0.10),
		"ground_horizon": Color(0.18, 0.10, 0.10),
		"fog_enabled": true,
		"fog_color": Color(0.22, 0.12, 0.14),
		"fog_density": 0.0052,
		"saturation": 1.10,
		"contrast": 1.12,
		"exposure": 1.04,
		"glow_intensity": 0.44,
		"glow_threshold": 1.32,
		"godray_color": Color(1.0, 0.68, 0.32),
		"godray_alpha": 0.16,
		"particle_mode": "embers",
		"particle_color": Color(1.0, 0.56, 0.18, 0.94),
		"particle_count": 56,
		"perimeter_light_color": Color(1.0, 0.44, 0.14),
		"perimeter_light_energy": 1.35,
		"lightning": false,
		"color_grade": "volcanic_ember",
	},
	"EVENING_STORM": {
		"sun_color": Color(0.72, 0.82, 1.0),
		"sun_energy": 1.08,
		"sun_rot": Vector3(-34.0, -48.0, 0.0),
		"shadow_blur": 1.6,
		"ambient_color": Color(0.42, 0.54, 0.78),
		"ambient_energy": 0.50,
		"sky_top": Color(0.08, 0.13, 0.24),
		"sky_horizon": Color(0.24, 0.34, 0.50),
		"ground_horizon": Color(0.12, 0.16, 0.24),
		"fog_enabled": true,
		"fog_color": Color(0.18, 0.26, 0.40),
		"fog_density": 0.015,
		"saturation": 1.04,
		"contrast": 1.12,
		"exposure": 0.94,
		"glow_intensity": 0.32,
		"glow_threshold": 1.14,
		"godray_color": Color(0.46, 0.80, 1.0),
		"godray_alpha": 0.10,
		"particle_mode": "rain",
		"particle_color": Color(0.70, 0.88, 1.0, 0.64),
		"particle_count": 90,
		"perimeter_light_color": Color(0.18, 0.84, 1.0),
		"perimeter_light_energy": 1.15,
		"lightning": true,
	},
	"NIGHT_ECLIPSE": {
		"sun_color": Color(1.0, 0.45, 0.25),
		"sun_energy": 1.32,
		"sun_rot": Vector3(-24.0, -52.0, 0.0),
		"shadow_blur": 1.5,
		"ambient_color": Color(0.24, 0.20, 0.40),
		"ambient_energy": 0.30,
		"sky_top": Color(0.06, 0.05, 0.14),
		"sky_horizon": Color(0.36, 0.14, 0.18),
		"ground_horizon": Color(0.12, 0.08, 0.12),
		"fog_enabled": true,
		"fog_color": Color(0.20, 0.10, 0.18),
		"fog_density": 0.016,
		"saturation": 1.12,
		"contrast": 1.16,
		"exposure": 0.92,
		"glow_intensity": 0.36,
		"glow_threshold": 1.10,
		"godray_color": Color(1.0, 0.44, 0.22),
		"godray_alpha": 0.13,
		"particle_mode": "ash_amber",
		"particle_color": Color(1.0, 0.58, 0.20, 0.88),
		"particle_count": 64,
		"perimeter_light_color": Color(1.0, 0.36, 0.22),
		"perimeter_light_energy": 1.55,
		"lightning": true,
	},
	"NIGHT_CITADEL": {
		"sun_color": Color(1.0, 0.90, 0.68),
		"sun_energy": 1.44,
		"sun_rot": Vector3(-52.0, -26.0, 0.0),
		"shadow_blur": 1.4,
		"ambient_color": Color(0.28, 0.34, 0.56),
		"ambient_energy": 0.38,
		"sky_top": Color(0.05, 0.07, 0.16),
		"sky_horizon": Color(0.16, 0.20, 0.34),
		"ground_horizon": Color(0.10, 0.12, 0.20),
		"fog_enabled": true,
		"fog_color": Color(0.12, 0.15, 0.26),
		"fog_density": 0.011,
		"saturation": 1.06,
		"contrast": 1.13,
		"exposure": 0.95,
		"glow_intensity": 0.32,
		"glow_threshold": 1.14,
		"godray_color": Color(1.0, 0.88, 0.56),
		"godray_alpha": 0.15,
		"particle_mode": "pollen",
		"particle_color": Color(1.0, 0.88, 0.50, 0.80),
		"particle_count": 40,
		"perimeter_light_color": Color(1.0, 0.82, 0.40),
		"perimeter_light_energy": 1.25,
		"lightning": false,
	},
}

const VALID_ARENA_THEMES: PackedStringArray = [
	"meadow_clearing",
	"triassic_stadium",
	"volcanic_cavern",
	"jurassic_canopy",
	"storm_glass_deck",
	"kpg_crater",
	"epoch_observatory",
	"waterfront_shoreline",
]


static func resolve_zone_atmosphere(
	zone_id: String = "",
	habitat_id: String = "",
	battle_context: Dictionary = {}
) -> Dictionary:
	## Auto-syncs lighting_preset & arena_theme from explicit battle_context overrides,
	## current overworld zone_id, habitat_id, trainer/boss role, and story beat!
	var explicit_light := str(battle_context.get("lighting_preset", "")).strip_edges().to_upper()
	var explicit_theme := str(battle_context.get("arena_theme", "")).strip_edges().to_lower()

	var payload_h := str(battle_context.get("habitat", "")).strip_edges().to_lower()
	var z := ""
	if payload_h.is_empty():
		z = str(battle_context.get("zone_id", zone_id)).strip_edges().to_lower()
		if z.is_empty() and GameState != null:
			z = str(GameState.current_zone_id).strip_edges().to_lower()
	var h := payload_h if not payload_h.is_empty() else str(battle_context.get("habitat_id", habitat_id)).strip_edges().to_lower()
	var trial_id := str(battle_context.get("trial_id", "")).strip_edges().to_lower()
	var trainer_s := str(battle_context.get("trainer_name", "")).strip_edges().to_lower()
	var combined := "%s %s %s %s" % [h, z, trial_id, trainer_s]

	var light_id := "DAYLIGHT_MORNING"
	var theme_id := "meadow_clearing"

	if bool(battle_context.get("is_chimera_climax", false)) or combined.contains("kpg") or combined.contains("crater") or combined.contains("chimera") or combined.contains("extinction"):
		light_id = "NIGHT_ECLIPSE"
		theme_id = "kpg_crater"
	elif combined.contains("citadel") or combined.contains("observatory") or combined.contains("council") or combined.contains("champion") or combined.contains("ossuary") or combined.contains("drakeperch") or combined.contains("spire"):
		light_id = "NIGHT_CITADEL"
		theme_id = "epoch_observatory"
	elif combined.contains("storm_glass") or combined.contains("lattice") or combined.contains("stormcrest") or combined.contains("sera") or combined.contains("voltrax") or combined.contains("rift") or combined.contains("glacial") or combined.contains("frost"):
		light_id = "EVENING_STORM"
		theme_id = "storm_glass_deck"
	elif combined.contains("caldera") or combined.contains("volcan") or combined.contains("cave") or combined.contains("cavern") or combined.contains("magma") or combined.contains("ignisaur") or combined.contains("obsidian"):
		light_id = "CAVERN_VOLCANIC"
		theme_id = "volcanic_cavern"
	elif combined.contains("canopy") or combined.contains("fernwood") or combined.contains("amberlink") or combined.contains("jurassic") or combined.contains("verdant"):
		light_id = "CANOPY_DAPPLED"
		theme_id = "jurassic_canopy"
	elif combined.contains("waterfront") or combined.contains("shoreline") or combined.contains("tidepool") or combined.contains("splice_port") or combined.contains("fishing") or combined.contains("coastal") or combined.contains("lagoon") or combined.contains("reef"):
		light_id = "DAYLIGHT_MORNING"
		theme_id = "waterfront_shoreline"
	elif combined.contains("sparkcrag") or combined.contains("taro") or combined.contains("trial_01") or combined.contains("stadium") or combined.contains("dojo"):
		var pres := ArenaEnvironment.resolve_arena_presentation(battle_context)
		if bool(pres.get("show_spectators", false)):
			light_id = "AFTERNOON_GOLDEN"
			theme_id = "triassic_stadium"
		else:
			light_id = "AFTERNOON_GOLDEN"
			theme_id = "meadow_clearing"
	else:
		light_id = "DAYLIGHT_MORNING"
		theme_id = "meadow_clearing"

	if LIGHTING_PRESETS.has(explicit_light):
		light_id = explicit_light
	if VALID_ARENA_THEMES.has(explicit_theme):
		theme_id = explicit_theme

	return {
		"lighting_preset": light_id,
		"arena_theme": theme_id,
	}


static var _color_grade_lut_cache: Dictionary = {}
static var _pixel_mote_tex_cache: Dictionary = {}


static func get_color_grading_lut(grade_id: String = "warm_daylight") -> GradientTexture1D:
	## Procedural Octopath-style Warm-Highlight / Cool-Shadow Split-Tone 1D LUT for Environment.adjustment_color_correction!
	var key := grade_id.strip_edges().to_lower()
	if _color_grade_lut_cache.has(key):
		return _color_grade_lut_cache[key] as GradientTexture1D
	var grad := Gradient.new()
	var c0 := Color(0.015, 0.024, 0.045)
	var c1 := Color(0.24, 0.26, 0.30)
	var c2 := Color(0.76, 0.74, 0.70)
	var c3 := Color(1.00, 0.985, 0.945)
	match key:
		"golden_hour":
			c0 = Color(0.032, 0.018, 0.048)
			c1 = Color(0.28, 0.23, 0.24)
			c2 = Color(0.80, 0.73, 0.62)
			c3 = Color(1.00, 0.96, 0.87)
		"canopy_emerald":
			c0 = Color(0.010, 0.032, 0.028)
			c1 = Color(0.20, 0.27, 0.24)
			c2 = Color(0.73, 0.77, 0.68)
			c3 = Color(0.99, 1.00, 0.92)
		"volcanic_ember":
			c0 = Color(0.040, 0.022, 0.052)
			c1 = Color(0.28, 0.22, 0.25)
			c2 = Color(0.80, 0.70, 0.62)
			c3 = Color(1.00, 0.95, 0.85)
		"storm_cobalt":
			c0 = Color(0.012, 0.024, 0.058)
			c1 = Color(0.21, 0.26, 0.34)
			c2 = Color(0.70, 0.76, 0.82)
			c3 = Color(0.94, 0.99, 1.00)
		"moonlit_indigo":
			c0 = Color(0.024, 0.028, 0.068)
			c1 = Color(0.22, 0.25, 0.36)
			c2 = Color(0.71, 0.74, 0.82)
			c3 = Color(0.96, 0.95, 1.00)
		"glacial_frost":
			c0 = Color(0.018, 0.034, 0.064)
			c1 = Color(0.23, 0.28, 0.35)
			c2 = Color(0.74, 0.80, 0.86)
			c3 = Color(0.96, 0.99, 1.00)
		_: # warm_daylight
			c0 = Color(0.015, 0.024, 0.045)
			c1 = Color(0.24, 0.26, 0.30)
			c2 = Color(0.76, 0.74, 0.70)
			c3 = Color(1.00, 0.985, 0.945)
	grad.offsets = PackedFloat32Array([0.0, 0.26, 0.74, 1.0])
	grad.colors = PackedColorArray([c0, c1, c2, c3])
	var lut := GradientTexture1D.new()
	lut.width = 64
	lut.gradient = grad
	_color_grade_lut_cache[key] = lut
	return lut


static func resolve_grade_id_for_preset(preset_id: String) -> String:
	var k := preset_id.strip_edges().to_upper()
	match k:
		"AFTERNOON_GOLDEN":
			return "golden_hour"
		"CANOPY_DAPPLED":
			return "canopy_emerald"
		"CAVERN_VOLCANIC":
			return "volcanic_ember"
		"EVENING_STORM":
			return "storm_cobalt"
		"NIGHT_ECLIPSE", "NIGHT_CITADEL":
			return "moonlit_indigo"
		_:
			return "warm_daylight"


static func get_pixel_mote_texture(kind: String = "pollen") -> ImageTexture:
	## Crisp 8x8 TEXTURE_FILTER_NEAREST procedural pixel mote/ember/mist/snow sprite texture!
	if _pixel_mote_tex_cache.has(kind):
		return _pixel_mote_tex_cache[kind] as ImageTexture
	var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match kind:
		"embers", "ash_amber":
			for y in range(8):
				for x in range(8):
					var d := absi(x - 3) + absi(y - 3)
					if d <= 1:
						img.set_pixel(x, y, Color(1.0, 0.96, 0.74, 1.0))
					elif d == 2:
						img.set_pixel(x, y, Color(1.0, 0.58, 0.18, 0.88))
					elif d == 3 and (x == 3 or y == 3):
						img.set_pixel(x, y, Color(0.95, 0.28, 0.08, 0.45))
		"snow":
			for p in [Vector2i(3, 1), Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4), Vector2i(3, 5), Vector2i(1, 3), Vector2i(2, 3), Vector2i(4, 3), Vector2i(5, 3)]:
				img.set_pixel(p.x, p.y, Color(0.96, 0.99, 1.0, 0.95))
			for p2 in [Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4)]:
				img.set_pixel(p2.x, p2.y, Color(0.76, 0.90, 1.0, 0.65))
		"mist":
			for y in range(8):
				for x in range(8):
					var dx := (float(x) - 3.5) / 3.5
					var dy := (float(y) - 3.5) / 2.2
					var dd := dx * dx + dy * dy
					if dd <= 0.85:
						img.set_pixel(x, y, Color(0.86, 0.96, 1.0, 0.42 if dd < 0.35 else 0.20))
		_: # pollen / spores / rune motes
			for y in range(8):
				for x in range(8):
					var d := absi(x - 3) + absi(y - 3)
					if d <= 1:
						img.set_pixel(x, y, Color(1.0, 1.0, 0.92, 0.98))
					elif d == 2:
						img.set_pixel(x, y, Color(1.0, 0.94, 0.74, 0.62))
	var tex := ImageTexture.create_from_image(img)
	_pixel_mote_tex_cache[kind] = tex
	return tex


static func get_preset(preset_id: String) -> Dictionary:
	var key := preset_id.strip_edges().to_upper()
	if LIGHTING_PRESETS.has(key):
		return LIGHTING_PRESETS[key] as Dictionary
	return LIGHTING_PRESETS["DAYLIGHT_MORNING"] as Dictionary


static func apply_preset_to_stage(
	parent: Node3D,
	preset_id: String,
	dof_far_distance: float = 21.0,
	dof_far_transition: float = 8.5,
	dof_amount: float = 0.055,
	spawn_stage_particles: bool = true,
	particle_extents: Vector3 = Vector3(9.5, 2.4, 6.2)
) -> Dictionary:
	## Applies a complete LIGHTING_PRESETS profile to a 3D HD-2D stage (creating or updating
	## WorldEnvironment, DirectionalLight3D, far-only DoF CameraAttributesPractical,
	## and preset-specific ambient particles).
	var p := get_preset(preset_id)

	# 1. WorldEnvironment (ACES Tonemap, SSAO, Controlled HDR Glow, Subtle Atmospheric Fog, Far-Only DoF)
	var we := parent.get_node_or_null("HD2DWorldEnvironment") as WorldEnvironment
	if we == null:
		we = WorldEnvironment.new()
		we.name = "HD2DWorldEnvironment"
		parent.add_child(we)

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = p["sky_top"] as Color
	sky_mat.sky_horizon_color = p["sky_horizon"] as Color
	sky_mat.ground_bottom_color = (p["ground_horizon"] as Color).darkened(0.35)
	sky_mat.ground_horizon_color = p["ground_horizon"] as Color
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = p["ambient_color"] as Color
	env.ambient_light_energy = float(p["ambient_energy"])

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(p["exposure"])
	env.tonemap_white = 4.6

	env.ssao_enabled = true
	env.ssao_radius = 0.85
	env.ssao_intensity = 1.60
	env.ssao_power = 1.35
	env.ssao_light_affect = 0.25

	# Selective HDR Bloom (glow_hdr_threshold = 1.32 -> ONLY true HDR runes/crystals/lava/fire/VFX bloom, NEVER terrain or UI!)
	env.glow_enabled = true
	env.glow_intensity = clampf(float(p["glow_intensity"]) + 0.12, 0.34, 0.52)
	env.glow_strength = 0.84
	env.glow_bloom = 0.08
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = maxf(1.30, float(p["glow_threshold"]))
	env.glow_hdr_scale = 1.45
	env.set_glow_level(1, 0.75)
	env.set_glow_level(2, 0.90)
	env.set_glow_level(3, 0.60)
	env.set_glow_level(4, 0.30)

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = float(p["contrast"])
	env.adjustment_saturation = float(p["saturation"])
	var grade_id := str(p.get("color_grade", resolve_grade_id_for_preset(preset_id)))
	env.adjustment_color_correction = get_color_grading_lut(grade_id)

	env.fog_enabled = bool(p.get("fog_enabled", false))
	env.fog_light_color = p["fog_color"] as Color
	env.fog_light_energy = 0.85
	env.fog_density = float(p["fog_density"])
	env.fog_sky_affect = 0.35
	we.environment = env

	# Subtle Octopath-style Near + Far Miniature-Diorama Depth of Field
	# (keeps the mid-ground player/fighters razor-sharp while softening foreground edge & distant horizon!)
	if dof_far_distance > 1.0 and RenderingServer.get_rendering_device() != null:
		var attrs := CameraAttributesPractical.new()
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = dof_far_distance
		attrs.dof_blur_far_transition = dof_far_transition
		attrs.dof_blur_near_enabled = true
		attrs.dof_blur_near_distance = clampf(dof_far_distance * 0.24, 2.2, 5.2)
		attrs.dof_blur_near_transition = 2.2
		attrs.dof_blur_amount = dof_amount
		we.camera_attributes = attrs
	else:
		we.camera_attributes = null

	# 2. Dramatic Raking DirectionalLight3D with Soft PCF Shadows (shadow_blur = 1.5)
	var sun := parent.get_node_or_null("HD2DSunLight") as DirectionalLight3D
	if sun == null:
		sun = DirectionalLight3D.new()
		sun.name = "HD2DSunLight"
		parent.add_child(sun)
	sun.light_color = p["sun_color"] as Color
	sun.light_energy = float(p["sun_energy"])
	sun.rotation_degrees = p["sun_rot"] as Vector3
	sun.shadow_enabled = true
	sun.shadow_bias = 0.03
	sun.shadow_normal_bias = 0.90
	sun.shadow_blur = float(p["shadow_blur"])
	sun.shadow_opacity = 0.84
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 44.0

	# 3. Preset-Specific 2-Layer Parallax Ambient Atmospheric Particles (Mid-Ground + Close Foreground Drift)
	var old_part := parent.get_node_or_null("LightingAtmosphereParticles")
	if old_part != null:
		old_part.queue_free()
	var part_node: Node3D = null
	if spawn_stage_particles:
		part_node = _spawn_preset_particles(parent, p, particle_extents)

	return {
		"world_env": we,
		"sun": sun,
		"particles": part_node,
		"preset": p,
	}


static func _spawn_preset_particles(parent: Node3D, p: Dictionary, extents: Vector3) -> Node3D:
	var mode: String = str(p.get("particle_mode", "pollen"))
	var col: Color = p["particle_color"] as Color
	var cnt: int = int(p.get("particle_count", 36))

	var root := Node3D.new()
	root.name = "LightingAtmosphereParticles"
	parent.add_child(root)

	var mote_tex := get_pixel_mote_texture(mode)
	for layer_i in range(2):
		var is_fg := (layer_i == 1)
		if is_fg and mode == "rain":
			continue
		var cp := CPUParticles3D.new()
		cp.name = "ParallaxForegroundMotes" if is_fg else "MidgroundBiomeMotes"
		cp.amount = maxi(10, cnt / 3) if is_fg else cnt
		cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		cp.emission_box_extents = Vector3(extents.x * (0.72 if is_fg else 1.0), extents.y * (0.85 if is_fg else 1.0), extents.z * (0.40 if is_fg else 1.0))
		cp.preprocess = 2.0

		var qm := QuadMesh.new()
		var mat := StandardMaterial3D.new()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		if mode != "rain":
			mat.albedo_texture = mote_tex
		mat.albedo_color = Color(col.r, col.g, col.b, col.a * (0.58 if is_fg else 0.92))
		mat.emission_enabled = true
		mat.emission = Color(col.r, col.g, col.b)
		mat.emission_energy_multiplier = (2.25 if mode in ["embers", "ash_amber"] else 1.48) if not is_fg else (1.75 if mode in ["embers", "ash_amber"] else 1.15)

		var fg_z_off := extents.z * 0.58 if is_fg else 0.0
		var sc_mult := 1.45 if is_fg else 1.0
		match mode:
			"rain":
				cp.position = Vector3(0.0, 7.6, -0.5)
				cp.lifetime = 0.85
				cp.direction = Vector3(-0.22, -1.0, 0.05).normalized()
				cp.spread = 4.0
				cp.gravity = Vector3(0.0, -4.0, 0.0)
				cp.initial_velocity_min = 10.5
				cp.initial_velocity_max = 13.5
				mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
				qm.size = Vector2(0.035, 0.58)
			"embers":
				cp.position = Vector3(0.0, 0.5, fg_z_off)
				cp.lifetime = 3.0 if is_fg else 2.7
				cp.direction = Vector3(0.22, 1.0, 0.06).normalized()
				cp.spread = 30.0
				cp.gravity = Vector3(0.0, 0.52, 0.0)
				cp.initial_velocity_min = 0.75
				cp.initial_velocity_max = 1.85
				qm.size = Vector2(0.14 * sc_mult, 0.14 * sc_mult)
			"ash_amber":
				cp.position = Vector3(0.0, 2.2, fg_z_off)
				cp.lifetime = 3.4
				cp.direction = Vector3(-0.35, 0.65, 0.1).normalized()
				cp.spread = 42.0
				cp.gravity = Vector3(0.0, 0.20, 0.0)
				cp.initial_velocity_min = 0.6
				cp.initial_velocity_max = 1.6
				qm.size = Vector2(0.15 * sc_mult, 0.15 * sc_mult)
			"spores":
				cp.position = Vector3(0.0, 2.4, fg_z_off)
				cp.lifetime = 4.4
				cp.direction = Vector3(0.28, -0.10, 0.08).normalized()
				cp.spread = 58.0
				cp.gravity = Vector3(0.0, 0.03, 0.0)
				cp.initial_velocity_min = 0.18
				cp.initial_velocity_max = 0.48
				qm.size = Vector2(0.13 * sc_mult, 0.13 * sc_mult)
			_:
				cp.position = Vector3(0.0, 2.5, fg_z_off)
				cp.lifetime = 4.2
				cp.direction = Vector3(0.25, 0.18, 0.05).normalized()
				cp.spread = 50.0
				cp.gravity = Vector3(0.0, 0.05, 0.0)
				cp.initial_velocity_min = 0.20
				cp.initial_velocity_max = 0.55
				qm.size = Vector2(0.12 * sc_mult, 0.12 * sc_mult)

		qm.material = mat
		cp.mesh = qm
		root.add_child(cp)
	return root
