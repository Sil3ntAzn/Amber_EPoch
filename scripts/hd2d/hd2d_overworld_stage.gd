class_name HD2DOverworldStage
extends Node3D

## True 3D HD-2D Vibrant Gen 5 (Black 2 & White 2) × Mesozoic Paleo-Tech Overworld Diorama
## for the Vertical Slice (Basalt Haven & Route 1).
## Mirrors OverworldZone2D's authoritative 2D collision/warp/NPC layout at 16px = 1.0m,
## featuring vibrant emerald grass, volcanic basalt roads with amber conduit trims,
## Giant Fossilized Ribcage Arches, Hexagonal Basalt Columns studded with glowing Amber Crystals,
## Cycad Palms & Mesozoic Ferns, Pokémon Flower Beds, Route 1 signposts, Amber-Conduit streetlamps,
## swaying dense Tall Grass with live leaf-burst particles, living NPCs with idle glances,
## floating Pokémon '!' Trainer Exclamation popups, and bouncy Sprite3D Follower!

const PX_TO_M: float = 1.0 / 16.0
const ArchBuilder = preload("res://scripts/hd2d/hd2d_architecture_builder.gd")
const PLAYER_LANTERN_BASE_RANGE_M: float = 4.25
const PLAYER_LANTERN_RADIUS_BOOST: float = 1.18 # +18% wider nighttime ambient lantern radius!

const Residents = preload("res://scripts/expedition/cast.gd")
var zone_ref: OverworldZone2D = null
var camera: Camera3D = null
var player_billboard: HD2DSpriteBillboard = null
var follower_billboard: HD2DSpriteBillboard = null
var _player_lantern_light: OmniLight3D = null
var _follower_fire_light: OmniLight3D = null
var _follower_fire_halo: Sprite3D = null
var _follower_fire_halo_mat: StandardMaterial3D = null
static var _fire_halo_tex_3d: ImageTexture = null
var _follower_antic_bubble_3d: Sprite3D = null
var _follower_antic_last_emote: String = ""

var _npc_pairs: Array[Dictionary] = [] # { "node2d", "billboard", "is_trainer", "excl_label", "indicator", "base_facing", "glance_phase" }
var _sprocket_ambush_pairs: Array[Dictionary] = [] # { "node2d", "root", "grunt_a", "grunt_b", "alert_cue", "indicator" }
var _route1_vex_pairs: Array[Dictionary] = [] # { "node2d", "root", "billboard", "indicator" }
var _birch_rescue_pairs: Array[Dictionary] = [] # { "node2d", "root", "prof_bb", "chaser_root", "chaser_sp", "indicator" }
var _rival_walkup_pairs: Array[Dictionary] = [] # { "node2d", "root", "billboard", "indicator" }
var _amber_capsule_pairs: Array[Dictionary] = [] # { "node2d", "root", "sprite", "base_y", "phase" }
var _campsite_pairs: Array[Dictionary] = [] # { "node2d", "root", "flame_sp", "fire_light", "party_bbs", "phase" }
var _bike_heist_pairs: Array[Dictionary] = [] # { "node2d", "root", "grunt_a", "grunt_b", "bike_sp", "indicator" }
var _wheelworks_display_bike: Sprite3D = null
var _heist_cutscene_root: Node3D = null
var _heist_cutscene_ga: HD2DSpriteBillboard = null
var _heist_cutscene_gb: HD2DSpriteBillboard = null
var _heist_cutscene_bike: Sprite3D = null
var _heist_cutscene_excl: Sprite3D = null
var _ambient_creature_pairs: Array[Dictionary] = [] # { "node2d", "billboard", "base_pos", "behavior", "phase" }
var _chonk_pairs: Array[Dictionary] = [] # { "node2d", "billboard" }
var _chonk_roadblock_pairs: Array[Dictionary] = [] # { "node2d", "root", "sprite3d", "shadow3d", "zzz3d" }
var _rotom_monitor_pairs: Array[Dictionary] = [] # { "node2d", "root", "screen_mat", "light" }
var _shiny_ambree_pairs: Array[Dictionary] = [] # { "node2d", "root", "billboard", "sparkle", "light" }
var _berry_tree_pairs: Array[Dictionary] = [] # { "tree2d", "sprite3d", "phase", "shake_t", "base_x" }
var _honey_tree_pairs: Array[Dictionary] = [] # { "tree2d", "sprite3d", "drip_particles", "alert_cue", "sway_t", "base_x" }
var medbay_exteriors: Array[AmberCoreMedBayExterior] = []
var lab_exteriors: Array[ValenciusLabExterior] = []
var north_gate_arch: NorthGateArch = null
var gate_atmosphere: Node3D = null
var _gate_arch_chime_played: bool = false
var _world_env: WorldEnvironment = null
var _sun_light: DirectionalLight3D = null
var time_weather_atmosphere: TimeWeatherAtmosphere = null
var _use_dynamic_tod: bool = true
var _volumetric_godrays: Array[Node3D] = []
var _night_fireflies: GPUParticles3D = null
var _night_firefly_mat: StandardMaterial3D = null
var _ambient_parallax_root: Node3D = null
var _tall_grass_sway_mat: ShaderMaterial = null
var _ground_mat: Material = null
var _road_mat: ShaderMaterial = null
var _fg_fade_mats: Array[ShaderMaterial] = []
var _weather_vfx_root: Node3D = null
var _weather_ash_gpu: GPUParticles3D = null
var _weather_ember_gpu: GPUParticles3D = null
var _weather_rain_gpu: GPUParticles3D = null
var _weather_splash_gpu: GPUParticles3D = null
var _weather_storm_shards_gpu: GPUParticles3D = null
var _weather_storm_rain_gpu: GPUParticles3D = null
var _weather_snow_gpu: GPUParticles3D = null
var _rain_puddles: Array[MeshInstance3D] = []
var _foreground_towers: Dictionary = {}
var _building_shelter_pts_2d: Array[Vector2] = []
var _road_cells: Dictionary = {}
var _boardwalk_cells: Dictionary = {}
var _arch_anim_registry: Dictionary = {}
var _living_bobbing_props: Array[Dictionary] = [] # { "node": Node3D, "base_y": float, "bob_amp": float, "roll_amp": float, "pitch_amp": float, "speed": float, "phase": float }
var _synced_visibility_props: Array[Dictionary] = [] # { "node2d": Node2D, "node3d": Node3D }
var _e_keycap_3d: Sprite3D = null
var _fishing_bobber_3d: Node3D = null
var _fishing_bite_alert_3d: Sprite3D = null
var _fishing_biting: bool = false
var _fishing_bobber_base: Vector3 = Vector3.ZERO
var _tall_grass_tufts: Array[Dictionary] = [] # { "node": Sprite3D, "phase": float }
var _living_wind_hubs: Array[Node3D] = []
var _living_glider_pairs: Array[Dictionary] = [] # { "sky2d": SkyGliderAmbient, "birds": Array[Node3D], "shadows": Array[MeshInstance3D] }
var _living_glow_lights: Array[Dictionary] = [] # { "light": OmniLight3D, "base_e": float, "phase": float }
var _grass_zones_2d: Array[Rect2] = []
var _grass_leaf_burst: CPUParticles3D = null
var _leaf_burst_cd: float = 0.0
var _player_bike_mode: bool = false
var _bike_dust_gpu: GPUParticles3D = null
var _wheelworks_gears: Array[Node3D] = []
var _wild_creature_pairs: Array[Dictionary] = [] # { "node2d", "rig", "billboard", "leaf_gpu", "alert_sp", "shiny_gpu", "shiny_light", "twinkle_sfx", "twinkle_timer", "spawn_sfx" }
var _shaking_grass_rig: Dictionary = {} # { "node2d", "root", "tufts", "blades_gpu", "glint_light", "rustle_sfx" }
var _last_follower_species: String = ""
var _last_follower_shiny: bool = false
var _cam_pitch_deg: float = 35.0
var _cam_dist: float = 15.6
var _anim_t: float = 0.0


func setup_from_zone(zone: OverworldZone2D) -> void:
	zone_ref = zone
	_arch_anim_registry.clear()
	_living_bobbing_props.clear()
	_synced_visibility_props.clear()
	if zone.zone_id in ["sparkcrag_city", "amberlink_hub"]:
		# Castelia-City style skyscraper framing: gently lower camera pitch & step back so towering multi-story
		# skyscrapers, skybridges & Preservation Society HQ soar cleanly across the metropolis vista!
		_cam_pitch_deg = 24.5
		_cam_dist = 18.6
	else:
		_cam_pitch_deg = 35.0
		_cam_dist = 15.6
	var atmo: Dictionary = zone.get_resolved_atmosphere()
	var preset_id: String = str(atmo.get("lighting_preset", "DAYLIGHT_MORNING"))
	if zone.zone_id in ["rimwatch_camp", "caldera_flats", "caldera_arch", "epoch_citadel", "kpg_central_spire"]:
		preset_id = "AFTERNOON_GOLDEN"
	elif zone.zone_id in ["ochrebasin", "drakeperch"]:
		preset_id = "AFTERNOON_GOLDEN"
	elif zone.zone_id in ["fernwood_canopy", "route_rest_canopy", "helix_atoll", "route_rest_mirewatch"]:
		preset_id = "CANOPY_DAPPLED"
	elif zone.zone_id in ["tideglass_cove", "cycad_spire", "sparkcrag_city", "amberlink_hub", "prism_shoreline", "splice_port"]:
		preset_id = "DAYLIGHT_MORNING"
	# Subtle Octopath Traveler II / DQ3 HD-2D Tilt-Shift Depth of Field:
	# Softens ONLY distant horizon ridges & extreme bottom edge while keeping the playable mid-ground,
	# player, NPCs, signs, and CanvasLayer UI 100% tack-sharp!
	var light_res := LightingManager.apply_preset_to_stage(self, preset_id, _cam_dist + 3.4, 6.0, 0.029, false)
	_world_env = light_res.get("world_env") as WorldEnvironment
	_sun_light = light_res.get("sun") as DirectionalLight3D
	if is_instance_valid(_world_env) and _world_env.camera_attributes is CameraAttributesPractical:
		var cattrs := _world_env.camera_attributes as CameraAttributesPractical
		cattrs.dof_blur_far_enabled = true
		cattrs.dof_blur_far_distance = _cam_dist + 4.05
		cattrs.dof_blur_far_transition = 6.0
		cattrs.dof_blur_near_enabled = true
		cattrs.dof_blur_near_distance = maxf(2.0, _cam_dist - 4.3)
		cattrs.dof_blur_near_transition = 3.2
		cattrs.dof_blur_amount = 0.018
	# Soft atmospheric depth haze along the rim for Camp Cretacea & warm canyon haze for Ochre Town
	if is_instance_valid(_world_env) and _world_env.environment != null:
		var wenv := _world_env.environment
		if zone.zone_id == "rimwatch_camp":
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.44, 0.34, 0.30)
			wenv.fog_light_energy = 0.85
			wenv.fog_density = 0.011
			wenv.fog_aerial_perspective = 0.32
		elif zone.zone_id == "ochrebasin":
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.84, 0.62, 0.38)
			wenv.fog_light_energy = 0.90
			wenv.fog_density = 0.0085
			wenv.fog_aerial_perspective = 0.25
		elif zone.zone_id in ["sparkcrag_city", "amberlink_hub"]:
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.58, 0.64, 0.74)
			wenv.fog_light_energy = 0.90
			wenv.fog_density = 0.0048
			wenv.fog_aerial_perspective = 0.18
		elif zone.zone_id in ["frosthearth", "glacier_vault"]:
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.76, 0.88, 0.98)
			wenv.fog_light_energy = 0.92
			wenv.fog_density = 0.0075
			wenv.fog_aerial_perspective = 0.22
		elif zone.zone_id in ["bogstilt", "route_rest_mirewatch"]:
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.32, 0.46, 0.40)
			wenv.fog_light_energy = 0.84
			wenv.fog_density = 0.0095
			wenv.fog_aerial_perspective = 0.24
		elif zone.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]:
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.46, 0.24, 0.18)
			wenv.fog_light_energy = 0.88
			wenv.fog_density = 0.0085
			wenv.fog_aerial_perspective = 0.22
		elif zone.zone_id in ["drakeperch", "geyserwind_hall", "kpg_central_spire"]:
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.48, 0.56, 0.64)
			wenv.fog_light_energy = 0.88
			wenv.fog_density = 0.007
			wenv.fog_aerial_perspective = 0.22
		elif zone.zone_id == "epoch_citadel":
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.42, 0.32, 0.36)
			wenv.fog_light_energy = 0.88
			wenv.fog_density = 0.009
			wenv.fog_aerial_perspective = 0.26
		elif zone.zone_id == "storm_glass_lattice":
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.34, 0.46, 0.66)
			wenv.fog_light_energy = 0.90
			wenv.fog_density = 0.008
			wenv.fog_aerial_perspective = 0.24
		elif zone.zone_id in ["apex_distortion_spire", "umbra_crypt"]:
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.28, 0.16, 0.42)
			wenv.fog_light_energy = 0.86
			wenv.fog_density = 0.010
			wenv.fog_aerial_perspective = 0.28
		elif zone.zone_id in ["fernwood_canopy", "route_rest_canopy", "helix_atoll"]:
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.46, 0.64, 0.48)
			wenv.fog_light_energy = 0.88
			wenv.fog_density = 0.0065
			wenv.fog_aerial_perspective = 0.20
		elif zone.zone_id in ["prism_shoreline", "splice_port"]:
			wenv.fog_enabled = true
			wenv.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			wenv.fog_light_color = Color(0.62, 0.82, 0.92)
			wenv.fog_light_energy = 0.92
			wenv.fog_density = 0.0055
			wenv.fog_aerial_perspective = 0.18
	_use_dynamic_tod = preset_id in ["DAYLIGHT_MORNING", "AFTERNOON_GOLDEN", "CANOPY_DAPPLED"]
	_volumetric_godrays.clear()
	if _use_dynamic_tod and TimeOfDayManager != null:
		TimeOfDayManager.apply_to_world_and_sun(_world_env, _sun_light)

	time_weather_atmosphere = TimeWeatherAtmosphere.new()
	time_weather_atmosphere.name = "TimeWeatherAtmosphere"
	add_child(time_weather_atmosphere)
	time_weather_atmosphere.auto_sync_every_frame = _use_dynamic_tod
	time_weather_atmosphere.bind_stage(_world_env, _sun_light, zone.zone_id)

	camera = Camera3D.new()
	camera.name = "HD2DOverworldCamera"
	camera.fov = 32.0
	add_child(camera)
	camera.make_current()
	if PixelArtEnforcer != null:
		PixelArtEnforcer.attach_landscape_pass(self, 1.0)

	_build_terrain_and_roads()
	if zone_ref.zone_id == "whaleback_viaduct":
		preload("res://scripts/hd2d/whaleback.gd").build(self)
	elif zone_ref.zone_id == "bellwick":
		preload("res://overworld/bellwick.gd").build(self)
	_build_perimeter_cliffs_and_forest()
	_build_buildings_and_world_props()
	_build_berry_trees()
	_build_honey_trees()
	_build_3d_benches()
	_build_tall_grass_fields()
	_build_grass_rustle_particles()
	_build_dynamic_actors()
	_build_wild_creatures_and_phenomena()
	_build_night_fireflies()
	_build_layered_ambient_particles()
	_build_dynamic_weather_vfx()

	_e_keycap_3d = HD2DEnvironment.make_floating_e_keycap_indicator()
	_e_keycap_3d.visible = false
	add_child(_e_keycap_3d)
	if is_instance_valid(zone_ref.player):
		zone_ref.player.use_3d_interact_prompt = true

	_fishing_bite_alert_3d = HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color(1.0, 0.34, 0.22))
	_fishing_bite_alert_3d.visible = false
	add_child(_fishing_bite_alert_3d)

	var center_3d := Vector3(float(zone.map_tiles_w) * 0.5, 2.4, float(zone.map_tiles_h) * 0.5)
	var ext_3d := Vector3(float(zone.map_tiles_w) * 0.45, 2.2, float(zone.map_tiles_h) * 0.45)
	var mote_col := Color(1.0, 0.88, 0.42, 0.82)
	var mote_cnt: int = 56
	if zone.zone_id == "ochrebasin":
		# Subtle sunlit sandstone dust motes across Ochre Town canyon
		mote_col = Color(0.98, 0.80, 0.48, 0.72)
		mote_cnt = 64
	elif zone.zone_id == "sparkcrag_city":
		# Electric-amber & storm-glass sparks drifting across Galvona basalt cliffs
		mote_col = Color(1.0, 0.80, 0.36, 0.84)
		mote_cnt = 60
	elif zone.zone_id == "rimwatch_camp":
		# Warm rising campfire embers across Camp Cretacea caldera rim
		mote_col = Color(1.0, 0.64, 0.24, 0.86)
		mote_cnt = 64
	elif zone.zone_id == "frosthearth":
		# Crisp drifting alpine snow motes across Whitecap Village & Glacier Vault
		mote_col = Color(0.88, 0.96, 1.0, 0.88)
		mote_cnt = 72
	elif zone.zone_id in ["bogstilt", "route_rest_mirewatch"]:
		# Soft glowing marsh fireflies drifting over Bogstilt & Mirewatch walkways
		mote_col = Color(0.68, 0.98, 0.52, 0.82)
		mote_cnt = 64
	elif zone.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]:
		# Glowing forge embers over volcanic caldera zones
		mote_col = Color(1.0, 0.54, 0.20, 0.86)
		mote_cnt = 64
	elif zone.zone_id in ["drakeperch", "geyserwind_hall", "kpg_central_spire", "epoch_citadel"]:
		# High-altitude golden wind/steam motes
		mote_col = Color(0.96, 0.86, 0.58, 0.80)
		mote_cnt = 60
	elif zone.zone_id == "storm_glass_lattice":
		# Crackling storm-glass electric-cyan sparks
		mote_col = Color(0.44, 0.92, 1.0, 0.88)
		mote_cnt = 68
	elif zone.zone_id in ["apex_distortion_spire", "umbra_crypt"]:
		# Ethereal crimson-violet Distortion Realm rift motes
		mote_col = Color(0.82, 0.42, 1.0, 0.88)
		mote_cnt = 72
	elif zone.zone_id in ["prism_shoreline", "splice_port"]:
		# Sparkling turquoise coastal prism sea-spray motes
		mote_col = Color(0.62, 0.96, 1.0, 0.82)
		mote_cnt = 58
	elif zone.zone_id in ["fernwood_canopy", "route_rest_canopy", "helix_atoll"]:
		# Sunlit golden canopy spores & pollen
		mote_col = Color(0.92, 0.98, 0.56, 0.82)
		mote_cnt = 62
	HD2DEnvironment.spawn_ambient_motes(self, center_3d, ext_3d, mote_col, mote_cnt)

	_sync_all_actors(0.0)
	_snap_camera_to_player()


func _map_2d(p2: Vector2) -> Vector3:
	return Vector3(p2.x * PX_TO_M, 0.0, p2.y * PX_TO_M)


func _get_ground_surface_y(p2: Vector2) -> float:
	if zone_ref != null and zone_ref.zone_id == "basalt_haven" and p2.x >= 554.0 and p2.x <= 598.0 and p2.y <= 98.0:
		return 0.24
	var cell := Vector2i(int(floor(p2.x * PX_TO_M)), int(floor(p2.y * PX_TO_M)))
	if _boardwalk_cells.has(cell):
		# Raised timber boardwalk decking top sits cleanly at y = 0.21m
		return 0.212
	if zone_ref != null and zone_ref.zone_id == "rimwatch_camp" and p2.x >= 288.0 and p2.x <= 544.0 and p2.y <= 204.0:
		return 0.185
	if _road_cells.has(cell):
		# Cobblestone road slab top sits at y = 0.0625; place grounded actors & decals flush atop it!
		return 0.064
	return 0.002


func _spawn_pixel_prop_billboard(tex_path: String, pos: Vector3, height_m: float = 1.45, flip_h: bool = false, tint: Color = Color(0.84, 0.86, 0.78)) -> void:
	if not ResourceLoader.exists(tex_path):
		return
	var tex := ResourceLoader.load(tex_path) as Texture2D
	if tex == null:
		return
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.35
	sp.shaded = true
	sp.double_sided = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.flip_h = flip_h
	sp.modulate = tint
	var th := maxf(1.0, float(tex.get_height()))
	sp.pixel_size = height_m / th
	sp.offset = Vector2(0.0, th * 0.48)
	sp.position = pos
	add_child(sp)


# A small amber footprint hangs over unread slabs. Its three-toed
# silhouette echoes the track stamps in the paving, even with glow off.
func _add_tablet_beacon(tablet: Node3D, lore: DynamicLoreNPC) -> void:
	var art := [
		"......kkk......", ".....kgwgk.....", "..kk.kgwgk.kk..",
		".kgwkkgggkkwgk.", ".kgggkgagkgggk.", "..kgggaaggggk..",
		"...kkgaagakk...", "....kgaaagk....", "....kggaagk....",
		".....kkkkk.....", "...............", "......kkk......",
		"......kgk......", ".......k.......",
	]
	var colors := {"k": Color("#302037"), "w": Color("#FFF9CB"), "g": Color("#FFDA68"), "a": Color("#E18133")}
	var img := Image.create(15, art.size(), false, Image.FORMAT_RGBA8)
	for y in art.size():
		for x in 15:
			var ink: String = art[y][x]
			if colors.has(ink):
				img.set_pixel(x, y, colors[ink])
	var marker := Sprite3D.new()
	marker.name = "FossilTrace"
	marker.texture = ImageTexture.create_from_image(img)
	marker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	marker.pixel_size = 0.044
	marker.position.y = 2.38
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.shaded = false
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tablet.add_child(marker)
	var drift := marker.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	drift.tween_property(marker, "position:y", 2.50, 0.85)
	drift.tween_property(marker, "position:y", 2.38, 0.85)
	lore.dialogue_finished.connect(marker.queue_free, CONNECT_ONE_SHOT)


func _build_terrain_and_roads() -> void:
	var w_m := float(zone_ref.map_tiles_w)
	var h_m := float(zone_ref.map_tiles_h)
	var cx := w_m * 0.5
	var cz := h_m * 0.5

	# Multi-Tone Organic Octopath × BW2 Biome Terrain (Coastal Meadow / Jungle Moss / Volcanic Basalt)
	var meadow_sh := ResourceLoader.load("res://shaders/hd2d_meadow_ground.gdshader") as Shader if ResourceLoader.exists("res://shaders/hd2d_meadow_ground.gdshader") else null
	var ground_tex_path := "res://assets/tiles/bw2/lush_grass_hd2d.png"
	var base_g_tint := Color(0.58, 0.65, 0.46) if zone_ref.zone_id == "route_1" else Color(0.62, 0.68, 0.50)
	var sunlit_g_tint := Color(0.80, 0.84, 0.50) if zone_ref.zone_id == "route_1" else Color(0.82, 0.86, 0.54)
	var moss_g_tint := Color(0.42, 0.52, 0.38)
	match zone_ref.zone_id:
		"ochrebasin":
			# Organic seamless ochre-sandstone canyon floor (zero square tile grid!)
			ground_tex_path = "res://assets/tiles/bw2/lush_grass_hd2d.png"
			base_g_tint = Color(0.76, 0.56, 0.34)
			sunlit_g_tint = Color(0.95, 0.74, 0.44)
			moss_g_tint = Color(0.52, 0.35, 0.21)
		"sparkcrag_city", "amberlink_hub":
			# Dedicated seamless urban storm-basalt & sandstone metropolis bedrock
			ground_tex_path = ""
			base_g_tint = Color(0.62, 0.66, 0.74)
			sunlit_g_tint = Color(0.80, 0.82, 0.88)
			moss_g_tint = Color(0.46, 0.50, 0.60)
		"prism_shoreline":
			ground_tex_path = "res://assets/tiles/bw2/mossy_cobble_hd2d.png"
			base_g_tint = Color("#c8ae81")
			sunlit_g_tint = Color("#ebd29f")
			moss_g_tint = Color("#8ab29f")
		"tideglass_cove", "splice_port", "bellwick":
			base_g_tint = Color(0.64, 0.72, 0.52)
			sunlit_g_tint = Color(0.88, 0.86, 0.60)
			moss_g_tint = Color(0.46, 0.60, 0.46)
		"cycad_spire", "fernwood_canopy", "route_rest_canopy", "helix_atoll":
			base_g_tint = Color(0.42, 0.58, 0.36)
			sunlit_g_tint = Color(0.68, 0.80, 0.44)
			moss_g_tint = Color(0.28, 0.44, 0.28)
		"rimwatch_camp", "epoch_citadel":
			ground_tex_path = "res://assets/tiles/bw2/mossy_cobble_hd2d.png"
			base_g_tint = Color(0.32, 0.31, 0.36)
			sunlit_g_tint = Color(0.50, 0.44, 0.39)
			moss_g_tint = Color(0.23, 0.23, 0.28)
		"glacier_vault":
			# The Trench is a drowned volcanic shelf, with glacial meltwater.
			ground_tex_path = "res://assets/tiles/legendary_shrines/floor_abyssal_cave.png"
			base_g_tint = Color("#476880")
			sunlit_g_tint = Color("#72b8bd")
			moss_g_tint = Color("#326974")
		"frosthearth":
			# Crisp alpine snowpack with soft cool-slate shadows (zero flat 2D!)
			ground_tex_path = ""
			base_g_tint = Color(0.70, 0.79, 0.88)
			sunlit_g_tint = Color(0.79, 0.85, 0.91)
			moss_g_tint = Color(0.57, 0.69, 0.82)
		"bogstilt", "route_rest_mirewatch":
			# Dedicated mossy marshland peat + dark glistening bayou pools
			ground_tex_path = ""
			base_g_tint = Color(0.62, 0.78, 0.64)
			sunlit_g_tint = Color(0.84, 0.96, 0.76)
			moss_g_tint = Color(0.44, 0.62, 0.56)
		"ashcradle", "caldera_flats", "caldera_arch":
			# Dedicated seamless cracked volcanic forge basalt & warm ember-dusted ash (zero green cliff banding!)
			ground_tex_path = ""
			base_g_tint = Color(0.66, 0.56, 0.54)
			sunlit_g_tint = Color(0.88, 0.68, 0.58)
			moss_g_tint = Color(0.46, 0.38, 0.40)
		"storm_glass_lattice":
			# Fractured indigo storm-slate laced with luminous electric-cyan storm-glass crystal veins
			ground_tex_path = ""
			base_g_tint = Color(0.56, 0.68, 0.84)
			sunlit_g_tint = Color(0.76, 0.90, 1.00)
			moss_g_tint = Color(0.34, 0.44, 0.64)
		"apex_distortion_spire", "umbra_crypt":
			# Cracked dark-obsidian Distortion Realm plateau threaded with crimson-violet rift veins
			ground_tex_path = ""
			base_g_tint = Color(0.54, 0.42, 0.68)
			sunlit_g_tint = Color(0.78, 0.54, 0.92)
			moss_g_tint = Color(0.34, 0.24, 0.48)
		"drakeperch", "kpg_central_spire":
			# Weathered high-altitude limestone & cliff moss
			ground_tex_path = "res://assets/tiles/bw2/mossy_cobble_hd2d.png"
			base_g_tint = Color(0.42, 0.48, 0.44)
			sunlit_g_tint = Color(0.66, 0.70, 0.58)
			moss_g_tint = Color(0.28, 0.34, 0.32)
		"geyserwind_hall":
			# Geothermal mineral slate & sunlit basin stone
			ground_tex_path = "res://assets/tiles/bw2/mossy_cobble_hd2d.png"
			base_g_tint = Color(0.36, 0.42, 0.46)
			sunlit_g_tint = Color(0.58, 0.64, 0.68)
			moss_g_tint = Color(0.24, 0.28, 0.34)
	var grass_tex: Texture2D = null
	if ground_tex_path.is_empty() and zone_ref.zone_id in ["frosthearth", "glacier_vault"]:
		var snow_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		var rng_s := RandomNumberGenerator.new()
		rng_s.seed = 20260711
		for sy in range(32):
			for sx in range(32):
				var wave := sin(float(sx) * 0.39 + float(sy) * 0.22) * 0.5 + 0.5
				var n := rng_s.randf()
				var col := Color(0.90, 0.95, 0.99, 1.0)
				if wave > 0.78 or n > 0.92:
					col = Color(0.98, 0.99, 1.0, 1.0)
				elif wave < 0.26:
					col = Color(0.76, 0.85, 0.94, 1.0)
				elif n < 0.12:
					col = Color(0.82, 0.89, 0.96, 1.0)
				snow_img.set_pixel(sx, sy, col)
		grass_tex = ImageTexture.create_from_image(snow_img)
	elif ground_tex_path.is_empty() and zone_ref.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]:
		# Seamless 32x32 rich layered volcanic basalt & subtle warm soot grain (no polka-dots!)
		var ash_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		var rng_a := RandomNumberGenerator.new()
		rng_a.seed = 20260722
		for sy in range(32):
			for sx in range(32):
				var wave := sin(float(sx) * 0.39) * cos(float(sy) * 0.39)
				var grain := rng_a.randf()
				var crack := ((sx + sy * 2) % 16 == 0) and (((sx * 3 + sy) % 5) != 0)
				var col := Color("#3E3234")
				if crack:
					col = Color("#281F22") if grain > 0.16 else Color("#5C352B")
				elif wave > 0.38:
					col = Color("#4B3C3D") if grain > 0.45 else Color("#443638")
				elif wave < -0.38:
					col = Color("#312729")
				elif grain > 0.86:
					col = Color("#504040")
				elif grain < 0.20:
					col = Color("#32282B")
				ash_img.set_pixel(sx, sy, col)
		grass_tex = ImageTexture.create_from_image(ash_img)
	elif ground_tex_path.is_empty() and zone_ref.zone_id in ["sparkcrag_city", "amberlink_hub"]:
		# Seamless 32x32 storm-basalt bedrock & slate micro-fractures (zero green strata!)
		var spk_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		var rng_k := RandomNumberGenerator.new()
		rng_k.seed = 20260733
		for sy in range(32):
			for sx in range(32):
				var grain := rng_k.randf()
				var seam := (sy % 16 == 0 and (sx % 6 != 0)) or ((sx + (sy / 16) * 8) % 16 == 0 and (sy % 5 != 0))
				var col := Color("#3D4558")
				if seam:
					col = Color("#232836")
				elif grain > 0.85:
					col = Color("#505A72")
				elif grain < 0.25:
					col = Color("#2E3446")
				elif grain < 0.28 and ((sx * 3 + sy) % 11 == 0):
					col = Color("#4D657A")
				spk_img.set_pixel(sx, sy, col)
		grass_tex = ImageTexture.create_from_image(spk_img)
	elif ground_tex_path.is_empty() and zone_ref.zone_id in ["bogstilt", "route_rest_mirewatch"]:
		# Seamless 32x32 lush marsh moss & glistening dark-teal bayou peat
		var bog_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		var rng_b := RandomNumberGenerator.new()
		rng_b.seed = 20260744
		for sy in range(32):
			for sx in range(32):
				var puddle := sin(float(sx) * 0.39) * cos(float(sy) * 0.39)
				var grain := rng_b.randf()
				var col := Color("#385639")
				if puddle > 0.56:
					col = Color("#234946") if grain > 0.35 else Color("#346962")
				elif puddle > 0.42:
					col = Color("#2A4230")
				elif grain > 0.82:
					col = Color("#4E7044")
				elif grain < 0.22:
					col = Color("#273D29")
				bog_img.set_pixel(sx, sy, col)
		grass_tex = ImageTexture.create_from_image(bog_img)
	elif ground_tex_path.is_empty() and zone_ref.zone_id == "storm_glass_lattice":
		# Seamless 32x32 weathered storm-slate bedrock with fine mineral seams (smooth, cohesive pixel grain!)
		var st_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		var rng_st := RandomNumberGenerator.new()
		rng_st.seed = 20260755
		for sy in range(32):
			for sx in range(32):
				var wave := sin(float(sx) * 0.39 + 0.6) * cos(float(sy) * 0.39)
				var grain := rng_st.randf()
				var seam := (sy % 16 == 0 and (sx % 7 != 0)) or ((sx + (sy / 16) * 8) % 16 == 0 and (sy % 6 != 0))
				var col := Color("#334058")
				if seam:
					col = Color("#242E42") if grain > 0.22 else Color("#466D8A")
				elif wave > 0.42:
					col = Color("#3E4E6B")
				elif wave < -0.40:
					col = Color("#29344A")
				elif grain > 0.88:
					col = Color("#465878")
				elif grain < 0.18:
					col = Color("#283246")
				st_img.set_pixel(sx, sy, col)
		grass_tex = ImageTexture.create_from_image(st_img)
	elif ground_tex_path.is_empty() and zone_ref.zone_id in ["apex_distortion_spire", "umbra_crypt"]:
		# Seamless 32x32 deep carved obsidian-slate stone with subtle amethyst strata (cohesive, non-noisy!)
		var um_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		var rng_um := RandomNumberGenerator.new()
		rng_um.seed = 20260766
		for sy in range(32):
			for sx in range(32):
				var wave := sin(float(sx) * 0.39) * cos(float(sy) * 0.39 + 0.5)
				var grain := rng_um.randf()
				var seam := (sy % 16 == 0 and (sx % 5 != 0)) or ((sx + (sy / 16) * 8) % 16 == 0 and (sy % 5 != 0))
				var col := Color("#2B233A")
				if seam:
					col = Color("#1D1729") if grain > 0.24 else Color("#523370")
				elif wave > 0.40:
					col = Color("#362B4A")
				elif wave < -0.40:
					col = Color("#211B2E")
				elif grain > 0.88:
					col = Color("#3E3254")
				elif grain < 0.18:
					col = Color("#201A2C")
				um_img.set_pixel(sx, sy, col)
		grass_tex = ImageTexture.create_from_image(um_img)
	else:
		grass_tex = HD2DEnvironment.load_pixel_tex(ground_tex_path)
	if meadow_sh != null and grass_tex != null:
		var smat := ShaderMaterial.new()
		smat.shader = meadow_sh
		smat.set_shader_parameter("albedo_tex", grass_tex)
		if zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel", "drakeperch", "kpg_central_spire", "prism_shoreline"]:
			smat.set_shader_parameter("mineral_floor", 0.38 if zone_ref.zone_id == "prism_shoreline" else 0.70)
		smat.set_shader_parameter("base_tint", base_g_tint)
		smat.set_shader_parameter("sunlit_tint", sunlit_g_tint)
		smat.set_shader_parameter("moss_tint", moss_g_tint)
		smat.set_shader_parameter("uv_tile_scale", Vector2(w_m * 0.34, h_m * 0.34))
		smat.set_shader_parameter("roughness_val", 0.94)
		_ground_mat = smat
	else:
		var grass_mat := HD2DEnvironment.make_pixel_mat(
			ground_tex_path,
			base_g_tint,
			Vector3(w_m * 0.36, h_m * 0.36, 1.0),
			0.94
		).duplicate() as StandardMaterial3D
		_ground_mat = grass_mat
	var ground := MeshInstance3D.new()
	ground.name = "MultiToneMeadowGround"
	var pm := PlaneMesh.new()
	if zone_ref.zone_id == "tideglass_cove":
		# Trim coastal ground cleanly at the eastern harbor seawall (x = 44.0m) so the animated ocean bay shines unobstructed!
		pm.size = Vector2(56.0, h_m + 26.0)
		ground.position = Vector3(16.0, 0.0, cz)
	else:
		pm.size = Vector2(w_m + 26.0, h_m + 26.0)
		ground.position = Vector3(cx, 0.0, cz)
	ground.mesh = pm
	ground.material_override = _ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)

	# Biome-tailored stone paths & raised timber boardwalk decking!
	var road_tint := Color(0.86, 0.80, 0.69) if zone_ref.zone_id == "basalt_haven" else Color(0.80, 0.74, 0.62)
	var curb_tint := Color(0.64, 0.59, 0.50) if zone_ref.zone_id == "basalt_haven" else Color(0.50, 0.48, 0.46)
	if zone_ref.zone_id == "ochrebasin":
		road_tint = Color(0.92, 0.78, 0.56)
		curb_tint = Color(0.70, 0.50, 0.32)
	elif zone_ref.zone_id in ["sparkcrag_city", "amberlink_hub"]:
		road_tint = Color(0.74, 0.72, 0.68)
		curb_tint = Color(0.42, 0.40, 0.44)
	elif zone_ref.zone_id in ["tideglass_cove", "prism_shoreline", "splice_port"]:
		road_tint = Color(0.90, 0.85, 0.74)
		curb_tint = Color(0.74, 0.68, 0.56)
	elif zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel"]:
		road_tint = Color(0.46, 0.44, 0.48)
		curb_tint = Color(0.32, 0.28, 0.28)
	elif zone_ref.zone_id in ["frosthearth", "glacier_vault"]:
		road_tint = Color(0.68, 0.76, 0.86)
		curb_tint = Color(0.46, 0.56, 0.68)
	elif zone_ref.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]:
		road_tint = Color(0.56, 0.45, 0.41)
		curb_tint = Color(0.32, 0.23, 0.21)
	elif zone_ref.zone_id in ["bogstilt", "route_rest_mirewatch"]:
		road_tint = Color(0.62, 0.58, 0.46)
		curb_tint = Color(0.36, 0.38, 0.28)
	elif zone_ref.zone_id in ["drakeperch", "kpg_central_spire"]:
		road_tint = Color(0.74, 0.74, 0.66)
		curb_tint = Color(0.46, 0.48, 0.44)
	elif zone_ref.zone_id == "geyserwind_hall":
		road_tint = Color(0.62, 0.66, 0.70)
		curb_tint = Color(0.36, 0.40, 0.46)
	elif zone_ref.zone_id == "storm_glass_lattice":
		road_tint = Color(0.56, 0.64, 0.78)
		curb_tint = Color(0.34, 0.42, 0.58)
	elif zone_ref.zone_id in ["apex_distortion_spire", "umbra_crypt"]:
		road_tint = Color(0.46, 0.36, 0.58)
		curb_tint = Color(0.28, 0.20, 0.38)
	var road_mat := ShaderMaterial.new()
	road_mat.shader = preload("res://shaders/epoch_paving.gdshader")
	var district := 0
	match zone_ref.zone_id:
		"route_1", "ochrebasin", "canopy_basin", "fernhollow", "cycad_spire", "route_rest_canopy", "route_rest_mirewatch", "caldera_flats", "fernwood_canopy":
			district = 1
			road_tint = road_tint.lerp(Color("#B68957"), 0.55)
		"sparkcrag_city", "amberlink_hub", "splice_port", "storm_glass_lattice", "epoch_citadel", "apex_distortion_spire":
			district = 2
			road_tint = road_tint.lerp(Color("#506078"), 0.65)
		"frosthearth", "glacier_vault":
			district = 3
	road_mat.set_shader_parameter("district", district)
	road_mat.set_shader_parameter("salt",float(zone_ref.zone_id.hash()%359)*.12)
	# Leave value headroom under warm noon lighting for pale fossils and actors.
	road_mat.set_shader_parameter("stone", road_tint.darkened([0.16, 0.12, 0.21, 0.20][district]))
	road_mat.set_shader_parameter("inlay", Color("#48E2EA") if district == 2 else Color("#965420"))
	_road_mat = road_mat
	road_mat.set_shader_parameter("verge", curb_tint)
	var plank_tint := Color(0.86, 0.70, 0.48)
	var beam_tint := Color(0.36, 0.23, 0.13)
	match zone_ref.zone_id:
		"tideglass_cove":
			plank_tint = Color(0.86, 0.70, 0.48)
		"bogstilt":
			plank_tint = Color(0.62, 0.48, 0.30)
			beam_tint = Color(0.28, 0.20, 0.12)
		"fernhollow":
			plank_tint = Color(0.80, 0.60, 0.36)
			beam_tint = Color(0.38, 0.24, 0.14)
		"amberlink_hub":
			plank_tint = Color(0.56, 0.66, 0.76)
			beam_tint = Color(0.22, 0.28, 0.36)
		_:
			plank_tint = Color(0.76, 0.56, 0.36)
	var boardwalk_mat := ShaderMaterial.new()
	boardwalk_mat.shader = preload("res://shaders/epoch_boardwalk.gdshader")
	boardwalk_mat.set_shader_parameter("timber", plank_tint)
	var timber_beam_mat := HD2DEnvironment.make_interior_wood_mat(beam_tint, Vector3(1.5, 1.0, 1.0))

	var detail := zone_ref.detail_layer
	_road_cells.clear()
	_boardwalk_cells.clear()
	if detail != null:
		var road_cells: Dictionary = _road_cells
		var bw_cells: Dictionary = _boardwalk_cells
		for cell in detail.get_used_cells():
			var ac := detail.get_cell_atlas_coords(cell)
			if ac == OverworldZone2D.ATLAS_TILE_SKYBRIDGE and zone_ref.zone_id in ["tideglass_cove", "cycad_spire", "bogstilt", "fernhollow", "amberlink_hub", "splice_port", "prism_shoreline", "helix_atoll", "fernwood_canopy", "route_rest_mirewatch", "whaleback_viaduct", "bellwick", "glacier_vault"]:
				bw_cells[cell] = true
			elif ac == OverworldZone2D.ATLAS_TILE_ROAD or ac == OverworldZone2D.ATLAS_TILE_SKYBRIDGE or ac == OverworldZone2D.ATLAS_TILE_CONDUIT:
				# Keep wooden pier cells over Basalt Haven's NE cove free of cobblestone boxes,
				# and keep cells north of the NW Route 1 Arch (z <= 4) organic for our dithered winding dirt-and-stone trail!
				if zone_ref.zone_id == "basalt_haven" and (cell.x == 35 or cell.x == 36) and cell.y <= 5:
					continue
				if zone_ref.zone_id == "basalt_haven" and cell.x >= 8 and cell.x <= 13 and cell.y <= 4:
					continue
				road_cells[cell] = true

		if not road_cells.is_empty():
			var size := Vector2i(zone_ref.map_tiles_w, zone_ref.map_tiles_h)
			var mask := Image.create(size.x, size.y, false, Image.FORMAT_R8)
			for at: Vector2i in road_cells:
				if Rect2i(Vector2i.ZERO, size).has_point(at):
					mask.set_pixelv(at, Color.WHITE)
			road_mat.set_shader_parameter("footprint", ImageTexture.create_from_image(mask))
			var path := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(size)
			path.name = "DistrictPaving"
			path.mesh = plane
			path.position = Vector3(size.x * 0.5, 0.0625, size.y * 0.5)
			path.material_override = road_mat
			path.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(path)

		for ty_b in range(zone_ref.map_tiles_h):
			var bw_start := -1
			for tx_b in range(zone_ref.map_tiles_w + 1):
				var has_bw := bw_cells.has(Vector2i(tx_b, ty_b))
				if has_bw and bw_start < 0:
					bw_start = tx_b
				elif not has_bw and bw_start >= 0:
					var bw_len := tx_b - bw_start
					var bx := float(bw_start) + float(bw_len) * 0.5
					var bz := float(ty_b) + 0.5
					HD2DEnvironment.add_box(self, Vector3(float(bw_len) + 0.10, 0.14, 1.08), Vector3(bx, 0.07, bz), timber_beam_mat, true)
					HD2DEnvironment.add_box(self, Vector3(float(bw_len) + 0.02, 0.09, 1.02), Vector3(bx, 0.165, bz), boardwalk_mat, true)
					bw_start = -1

		# Soft pixel-art biome-matched edge blending decals along stone curb edges!
		var edge_decal_mode := "meadow"
		if zone_ref.zone_id == "ochrebasin":
			edge_decal_mode = "ochre"
		elif zone_ref.zone_id in ["sparkcrag_city", "rimwatch_camp", "geyserwind_hall", "epoch_citadel", "kpg_central_spire", "storm_glass_lattice", "apex_distortion_spire", "umbra_crypt"]:
			edge_decal_mode = "basalt"
		elif zone_ref.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]:
			edge_decal_mode = "volcanic"
		elif zone_ref.zone_id in ["frosthearth", "glacier_vault"]:
			edge_decal_mode = "snow"
		elif zone_ref.zone_id in ["bogstilt", "route_rest_mirewatch"]:
			edge_decal_mode = "marsh"
		preload("res://scripts/hd2d/epoch_banks.gd").new().draw(self, zone_ref, road_cells, bw_cells, edge_decal_mode)

	if zone_ref.zone_id == "basalt_haven":
		var mosaic := MeshInstance3D.new()
		var mpm := PlaneMesh.new()
		mpm.size = Vector2(4.65, 4.65)
		mosaic.mesh = mpm
		mosaic.position = Vector3(22.0, 0.070, 18.0)
		mosaic.material_override = HD2DEnvironment.make_ammonite_plaza_mosaic_mat()
		mosaic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mosaic)

	# Automatic 3D HD-2D Water / Magma / Ice / Void Surfaces from TileMap ATLAS_TILE_WATER
	if not (zone_ref.zone_id in ["basalt_haven", "route_1", "tideglass_cove"]):
		_build_tilemap_water_surfaces()


func _build_tilemap_water_surfaces() -> void:
	if zone_ref == null or zone_ref.ground_layer == null:
		return
	var water_cells: Dictionary = {}
	for cell in zone_ref.ground_layer.get_used_cells():
		if zone_ref.ground_layer.get_cell_atlas_coords(cell) == OverworldZone2D.ATLAS_TILE_WATER:
			water_cells[cell] = true
	if water_cells.is_empty():
		return
	var is_lava := zone_ref.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]
	var is_void := zone_ref.zone_id in ["apex_distortion_spire", "umbra_crypt"]
	var is_ice := zone_ref.zone_id in ["frosthearth", "glacier_vault"]
	var is_canal := zone_ref.zone_id == "amberlink_hub"
	var is_geyser := zone_ref.zone_id == "geyserwind_hall"
	var is_oasis := zone_ref.zone_id == "ochrebasin"
	var is_prism := zone_ref.zone_id in ["prism_shoreline", "splice_port", "helix_atoll"]
	var is_marsh := zone_ref.zone_id in ["bogstilt", "fernwood_canopy", "route_rest_canopy", "route_rest_mirewatch", "fernhollow", "cycad_spire"]

	# Build real animated HD-2D water shader material (fallback to crisp water_bw2.png) — zero flat untextured cyan boxes!
	var wmat: Material = null
	var sh := load(HD2DEnvironment.WATER_SHADER_PATH) as Shader
	var wtex := HD2DEnvironment.load_pixel_tex("res://assets/tiles/bw2/water_bw2.png")
	if sh != null and not is_lava:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		HD2DEnvironment.bind_river(sm,water_cells,zone_ref.map_tiles_w,zone_ref.map_tiles_h,is_prism or zone_ref.zone_id in ["tideglass_cove", "bellwick"])
		if is_void:
			sm.set_shader_parameter("deep_color", Color(0.10, 0.05, 0.22))
			sm.set_shader_parameter("shallow_color", Color(0.32, 0.14, 0.58))
			sm.set_shader_parameter("sky_reflect_color", Color(0.76, 0.52, 1.00))
			sm.set_shader_parameter("sparkle_strength", 0.78)
		elif zone_ref.zone_id == "glacier_vault":
			sm.set_shader_parameter("deep_color", Color("#0d2044"))
			sm.set_shader_parameter("shallow_color", Color("#197086"))
			sm.set_shader_parameter("sky_reflect_color", Color("#68d6ee"))
			sm.set_shader_parameter("sparkle_strength", 0.38)
		elif is_ice:
			sm.set_shader_parameter("deep_color", Color(0.16, 0.44, 0.68))
			sm.set_shader_parameter("shallow_color", Color(0.46, 0.80, 0.96))
			sm.set_shader_parameter("sky_reflect_color", Color(0.92, 0.98, 1.00))
			sm.set_shader_parameter("sparkle_strength", 0.86)
		elif is_canal:
			sm.set_shader_parameter("deep_color", Color(0.04, 0.30, 0.46))
			sm.set_shader_parameter("shallow_color", Color(0.14, 0.68, 0.84))
			sm.set_shader_parameter("sky_reflect_color", Color(0.76, 0.96, 1.00))
			sm.set_shader_parameter("sparkle_strength", 0.84)
		elif is_geyser:
			sm.set_shader_parameter("deep_color", Color(0.06, 0.38, 0.48))
			sm.set_shader_parameter("shallow_color", Color(0.22, 0.74, 0.78))
			sm.set_shader_parameter("sky_reflect_color", Color(0.94, 0.98, 0.92))
			sm.set_shader_parameter("sparkle_strength", 0.80)
		elif is_oasis:
			sm.set_shader_parameter("deep_color", Color(0.04, 0.34, 0.44))
			sm.set_shader_parameter("shallow_color", Color(0.16, 0.70, 0.72))
			sm.set_shader_parameter("sky_reflect_color", Color(0.92, 0.96, 0.84))
			sm.set_shader_parameter("sparkle_strength", 0.78)
		elif is_prism:
			sm.set_shader_parameter("deep_color", Color(0.05, 0.28, 0.42))
			sm.set_shader_parameter("shallow_color", Color(0.14, 0.62, 0.74))
			sm.set_shader_parameter("sky_reflect_color", Color(0.76, 0.96, 1.00))
			sm.set_shader_parameter("sparkle_strength", 0.82)
		elif is_marsh:
			sm.set_shader_parameter("deep_color", Color(0.05, 0.22, 0.28))
			sm.set_shader_parameter("shallow_color", Color(0.12, 0.44, 0.46))
			sm.set_shader_parameter("sky_reflect_color", Color(0.62, 0.86, 0.78))
			sm.set_shader_parameter("sparkle_strength", 0.58)
		else:
			sm.set_shader_parameter("deep_color", Color(0.05, 0.25, 0.39))
			sm.set_shader_parameter("shallow_color", Color(0.14, 0.50, 0.60))
			sm.set_shader_parameter("sky_reflect_color", Color(0.68, 0.86, 0.94))
			sm.set_shader_parameter("sparkle_strength", 0.68)
		wmat = sm
	else:
		if is_lava:
			wmat = _make_molten_magma_mat()
		else:
			var std_w := StandardMaterial3D.new()
			std_w.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			std_w.roughness = 0.26
			std_w.metallic = 0.12
			std_w.albedo_color = Color("#267C96")
			std_w.emission_enabled = true
			std_w.emission = Color("#3A96B0")
			std_w.emission_energy_multiplier = 0.22
			if wtex != null:
				std_w.albedo_texture = wtex
				std_w.uv1_triplanar = true
				std_w.uv1_scale = Vector3(0.45, 0.45, 0.45)
			wmat = std_w

	var rim_tint := Color(0.28, 0.22, 0.22) if is_lava else (
		Color(0.68, 0.78, 0.86) if is_ice else (
			Color(0.32, 0.24, 0.44) if is_void else Color(0.40, 0.46, 0.38)
		)
	)
	var rim_mat := HD2DEnvironment.make_pixel_mat(
		"res://assets/tiles/bw2/cliff_rock_bw2.png",
		rim_tint,
		Vector3(0.8, 0.8, 1.0),
		0.92,
		true
	)

	if not is_lava and wmat is ShaderMaterial:
		var surface := MeshInstance3D.new()
		var sheet := PlaneMesh.new()
		sheet.size = Vector2(zone_ref.map_tiles_w,zone_ref.map_tiles_h)
		surface.mesh = sheet
		surface.name = "RiverSurface"
		surface.position = Vector3(sheet.size.x/2,0.042,sheet.size.y/2)
		surface.material_override = wmat
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(surface)
	var reed_added: int = 0
	var pad_added: int = 0
	for ty in range(zone_ref.map_tiles_h):
		var run_start := -1
		for tx in range(zone_ref.map_tiles_w + 1):
			var is_w := water_cells.has(Vector2i(tx, ty))
			if is_w and run_start < 0:
				run_start = tx
			elif not is_w and run_start >= 0:
				var run_len := tx - run_start
				var wx := float(run_start) + float(run_len) * 0.5
				var wz := float(ty) + 0.5
				if is_lava or not wmat is ShaderMaterial:
					HD2DEnvironment.add_box(self, Vector3(float(run_len)+0.2,0.04,1.2),Vector3(wx,.010,wz),rim_mat,false)
					var wp := MeshInstance3D.new()
					var wpm := PlaneMesh.new()
					wpm.size = Vector2(float(run_len)+0.08,1.08)
					wp.mesh = wpm
					wp.position = Vector3(wx,.042,wz)
					wp.material_override = wmat
					wp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(wp)

				# Naturalize land-adjacent water shorelines with animated shore foam, reeds, lilypads & mossy pebbles!
				for cx_i in range(run_start, tx):
					var c_pos := Vector2i(cx_i, ty)
					if _boardwalk_cells.has(c_pos) or _road_cells.has(c_pos):
						continue
					var land_w := (cx_i > 0) and (not water_cells.has(Vector2i(cx_i - 1, ty)))
					var land_e := (cx_i < zone_ref.map_tiles_w - 1) and (not water_cells.has(Vector2i(cx_i + 1, ty)))
					var land_n := (ty > 0) and (not water_cells.has(Vector2i(cx_i, ty - 1)))
					var land_s := (ty < zone_ref.map_tiles_h - 1) and (not water_cells.has(Vector2i(cx_i, ty + 1)))
					var is_edge := land_w or land_e or land_n or land_s
					var h_hash := (cx_i * 73 + ty * 139) % 100
					var px := float(cx_i) + 0.5
					var pz := float(ty) + 0.5
					if is_edge and not is_lava and not is_void and reed_added < 34 and (h_hash < 22):
						var ox := -0.34 if land_w else (0.34 if land_e else 0.0)
						var oz := -0.34 if land_n else (0.34 if land_s else 0.0)
						if is_ice:
							add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(px + ox, 0.02, pz + oz), h_hash, 0.68, Color(0.74, 0.88, 0.96)))
						else:
							add_child(HD2DEnvironment.build_shore_reeds(Vector3(px + ox, 0.02, pz + oz), 0.86 + float(h_hash % 3) * 0.08, h_hash % 3, float(h_hash) * 0.15))
						reed_added += 1
					elif (not is_edge) and is_marsh and pad_added < 26 and (h_hash < 11):
						add_child(HD2DEnvironment.build_lily_pad_sprite(Vector3(px, 0.052, pz), (h_hash % 3 == 0), 0.85 + float(h_hash % 3) * 0.12))
						pad_added += 1
				run_start = -1


func _build_perimeter_cliffs_and_forest() -> void:
	var w_m := float(zone_ref.map_tiles_w)
	var h_m := float(zone_ref.map_tiles_h)
	var mid_x := w_m * 0.5

	# 0. Continuous outer horizon skirt extending far past camera edges (tailored per biome!)
	var outer_tex := "res://assets/tiles/bw2/lush_grass_hd2d.png"
	var outer_col := Color(0.32, 0.42, 0.27)
	if zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel", "kpg_central_spire"]:
		outer_tex = "res://assets/tiles/bw2/cliff_rock_bw2.png"
		outer_col = Color(0.20, 0.20, 0.24)
	elif zone_ref.zone_id in ["sparkcrag_city", "storm_glass_lattice"]:
		outer_tex = "res://assets/tiles/bw2/cliff_rock_bw2.png"
		outer_col = Color(0.16, 0.19, 0.26)
	elif zone_ref.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]:
		outer_tex = "res://assets/tiles/bw2/cliff_rock_bw2.png"
		outer_col = Color(0.28, 0.18, 0.16)
	elif zone_ref.zone_id in ["frosthearth", "glacier_vault"]:
		outer_tex = "res://assets/tiles/bw2/cliff_rock_bw2.png"
		outer_col = Color(0.68, 0.78, 0.88)
	elif zone_ref.zone_id in ["apex_distortion_spire", "umbra_crypt"]:
		outer_tex = "res://assets/tiles/bw2/cliff_rock_bw2.png"
		outer_col = Color(0.18, 0.12, 0.28)
	elif zone_ref.zone_id == "ochrebasin":
		outer_tex = "res://assets/tiles/bw2/cliff_rock_bw2.png"
		outer_col = Color(0.54, 0.37, 0.23)
	var outer_grass := HD2DEnvironment.make_pixel_mat(
		outer_tex,
		outer_col,
		Vector3(0.40, 0.40, 0.40),
		0.95,
		true
	)
	outer_grass.uv1_world_triplanar = true
	var skirt := MeshInstance3D.new()
	skirt.name = "OuterHorizonGroundSkirt"
	var sk_pm := PlaneMesh.new()
	if zone_ref.zone_id == "tideglass_cove":
		sk_pm.size = Vector2(70.0, h_m + 72.0)
		skirt.position = Vector3(8.5, -0.14, h_m * 0.5 - 8.0)
	else:
		sk_pm.size = Vector2(w_m + 72.0, h_m + 72.0)
		skirt.position = Vector3(mid_x, -0.14, h_m * 0.5 - 8.0)
	skirt.mesh = sk_pm
	skirt.material_override = outer_grass
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(skirt)

	# Collect real Warp positions so perimeter cliffs & treelines NEVER visually block any exit portal!
	var west_warp_zs: Array[float] = []
	var east_warp_zs: Array[float] = []
	var south_warp_xs: Array[float] = []
	var warps_node := zone_ref.get_node_or_null("Warps")
	if warps_node != null:
		for wch in warps_node.get_children():
			if wch is Node2D:
				var wp3 := _map_2d((wch as Node2D).position)
				if wp3.x <= 3.0:
					west_warp_zs.append(wp3.z)
				elif wp3.x >= w_m - 3.0:
					east_warp_zs.append(wp3.z)
				if wp3.z >= h_m - 3.0:
					south_warp_xs.append(wp3.x)

	# 1. Terraced, Beveled Basalt Cliff Clusters (customized per biome — warm ochre canyon, cracked storm basalt, open harbor!)
	var cliff_tint := Color(0.38, 0.40, 0.42)
	var moss_cap := true
	if zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel", "kpg_central_spire"]:
		cliff_tint = Color(0.26, 0.26, 0.30)
		moss_cap = false
	elif zone_ref.zone_id in ["sparkcrag_city", "storm_glass_lattice"]:
		cliff_tint = Color(0.23, 0.26, 0.35)
		moss_cap = false
	elif zone_ref.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]:
		cliff_tint = Color(0.34, 0.23, 0.20)
		moss_cap = false
	elif zone_ref.zone_id in ["frosthearth", "glacier_vault"]:
		cliff_tint = Color(0.62, 0.74, 0.86)
		moss_cap = false
	elif zone_ref.zone_id in ["apex_distortion_spire", "umbra_crypt"]:
		cliff_tint = Color(0.26, 0.18, 0.38)
		moss_cap = false
	elif zone_ref.zone_id == "ochrebasin":
		cliff_tint = Color(0.68, 0.45, 0.28)
		moss_cap = false
	elif zone_ref.zone_id in ["tideglass_cove", "prism_shoreline", "splice_port"]:
		cliff_tint = Color(0.56, 0.54, 0.46)
	# West Cliff Perimeter (leave west warp opening cleanly clear!)
	if zone_ref.zone_id in ["tideglass_cove", "cycad_spire", "rimwatch_camp"] or not west_warp_zs.is_empty():
		var wz_open := west_warp_zs[0] if not west_warp_zs.is_empty() else 18.5
		var top_len := maxf(4.0, wz_open - 2.8)
		var bot_start := wz_open + 2.8
		var bot_len := maxf(4.0, h_m - bot_start + 2.0)
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(-0.3, 0.0, top_len * 0.5), top_len, 2.85, 3.8, "east", 11, moss_cap, true, cliff_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(-0.3, 0.0, bot_start + bot_len * 0.5), bot_len, 2.75, 3.8, "east", 17, moss_cap, true, cliff_tint))
	else:
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(-0.3, 0.0, h_m * 0.22), h_m * 0.52 + 8.0, 2.75, 3.8, "east", 11, moss_cap, true, cliff_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(-0.3, 0.0, h_m * 0.76), h_m * 0.54 + 6.0, 2.65, 3.8, "east", 17, moss_cap, true, cliff_tint))

	# East Cliff Perimeter
	if zone_ref.zone_id == "basalt_haven":
		# Dramatic coastal sea-cliff framing the east side of the Fishing Cove (x=43.8, z=-10..+9)
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m + 0.1, 0.0, -0.8), 20.0, 3.15, 4.0, "west", 23, true, true, Color(0.34, 0.34, 0.39)))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m + 0.1, 0.0, 20.5), 24.5, 2.75, 3.8, "west", 29, true, true))
		# North Cliff Ridge with crisp NW Route 1 Arch opening (x=11.0m) + coastal headland bluff framing west edge of Cove!
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(3.6, 0.0, -0.3), 8.6, 2.85, 3.6, "south", 31, true, true))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(20.4, 0.0, -0.3), 12.6, 2.95, 3.6, "south", 37, true, true))
		# Sculpted West Cove Headland Bluff flanking the left side of the Fishing Cove water (x=25.8, z=-10..+1.5)
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(25.4, 0.0, -4.6), 11.4, 3.10, 3.8, "east", 41, true, true, Color(0.34, 0.34, 0.39)))
	elif zone_ref.zone_id == "tideglass_cove":
		# Open eastern coastal bay vista! Frame north bluff behind Reef Arena & distant rocky sea-stacks across the bay!
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(18.5, 0.0, -0.4), 38.0, 2.90, 3.8, "south", 31, true, true, cliff_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(56.0, 0.0, -7.2), 14.0, 4.20, 4.8, "south", 43, true, true, Color(0.46, 0.50, 0.52)))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(64.5, 0.0, 14.5), 11.0, 3.60, 4.4, "west", 47, true, true, Color(0.42, 0.48, 0.52)))
	elif zone_ref.zone_id == "rimwatch_camp":
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m + 0.3, 0.0, 8.2), 16.5, 3.25, 4.0, "west", 23, false, true, cliff_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m + 0.3, 0.0, 29.0), 14.5, 3.15, 4.0, "west", 29, false, true, cliff_tint))
		var left_rw := mid_x - 3.6
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(left_rw * 0.5, 0.0, -0.3), left_rw, 3.35, 3.8, "south", 31, false, true, cliff_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m - left_rw * 0.5, 0.0, -0.3), left_rw, 3.35, 3.8, "south", 37, false, true, cliff_tint))
	else:
		if not east_warp_zs.is_empty():
			var ez_open := east_warp_zs[0]
			var etop := maxf(4.0, ez_open - 2.8)
			var ebot_s := ez_open + 2.8
			var ebot := maxf(4.0, h_m - ebot_s + 2.0)
			add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m + 0.3, 0.0, etop * 0.5), etop, 2.75, 3.8, "west", 23, moss_cap, true, cliff_tint))
			add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m + 0.3, 0.0, ebot_s + ebot * 0.5), ebot, 2.65, 3.8, "west", 29, moss_cap, true, cliff_tint))
		else:
			add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m + 0.3, 0.0, h_m * 0.25), h_m * 0.55 + 8.0, 2.75, 3.8, "west", 23, moss_cap, true, cliff_tint))
			add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m + 0.3, 0.0, h_m * 0.78), h_m * 0.52 + 6.0, 2.65, 3.8, "west", 29, moss_cap, true, cliff_tint))
		var left_w := mid_x - 3.6
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(left_w * 0.5, 0.0, -0.3), left_w, 2.85, 3.6, "south", 31, moss_cap, true, cliff_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(w_m - left_w * 0.5, 0.0, -0.3), left_w, 2.85, 3.6, "south", 37, moss_cap, true, cliff_tint))

	# 2. Far-Horizon Terraced Ridges & Landmark Silhouettes
	var far_rock_tint := Color(0.22, 0.22, 0.28) if zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel", "apex_distortion_spire", "umbra_crypt"] else Color(0.28, 0.30, 0.38)
	if zone_ref.zone_id == "basalt_haven":
		# Continuous layered far-north basalt ridges spanning from top-left all the way across behind the cove to top-right!
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(6.5, 0.0, -9.8), 22.0, 5.4, 5.5, "south", 51, true, false, far_rock_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(21.5, 0.0, -11.5), 14.0, 4.8, 5.2, "south", 53, true, false, far_rock_tint))
		# Far rocky cove island headlands flanking an authentic 11m open harbor channel out to sea (x=30.8..41.8m wide open!)
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(26.2, 0.0, -9.8), 9.2, 3.8, 4.6, "south", 59, true, true, Color(0.30, 0.32, 0.40)))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(46.8, 0.0, -9.6), 10.0, 4.4, 5.0, "south", 61, true, true, Color(0.30, 0.32, 0.40)))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(53.5, 0.0, -9.2), 10.0, 5.4, 5.5, "south", 63, true, false, far_rock_tint))
		# Distant volcanic mesa peaks rising softly into the atmospheric fog
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(12.0, 0.0, -17.5), 26.0, 8.2, 6.8, "south", 67, false, false, Color(0.25, 0.28, 0.38)))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(49.5, 0.0, -17.0), 22.0, 7.6, 6.5, "south", 71, false, false, Color(0.25, 0.28, 0.38)))
		# Epoch Citadel silhouette rising dramatically far across the open northern sea (never blocking the harbor channel!)
		add_child(HD2DEnvironment.build_epoch_citadel_horizon(Vector3(46.5, 1.6, -30.0)))
	elif zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel", "kpg_central_spire"]:
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(mid_x - 14.5, 0.0, -8.5), 20.0, 7.4, 6.0, "south", 51, false, false, far_rock_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(mid_x + 14.5, 0.0, -8.8), 20.0, 7.8, 6.0, "south", 59, false, false, far_rock_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(mid_x, 0.0, -17.5), 36.0, 10.2, 7.0, "south", 67, false, false, Color(0.20, 0.19, 0.25)))
		add_child(HD2DEnvironment.build_epoch_citadel_horizon(Vector3(mid_x, 2.6, -18.5)))
	else:
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(mid_x - 13.5, 0.0, -8.5), 18.0, 6.4, 5.8, "south", 51, moss_cap, false, far_rock_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(mid_x + 13.5, 0.0, -9.2), 18.0, 7.2, 6.0, "south", 59, moss_cap, false, far_rock_tint))
		add_child(BasaltCliffCluster.spawn_cluster(Vector3(mid_x, 0.0, -16.0), 34.0, 8.8, 6.5, "south", 67, false, false, cliff_tint.darkened(0.25)))

	# 3. Continuous Dense Multi-Depth HD-2D Forest Canopy Treeline (biome-tailored!)
	var tree_styles: Array[String] = ["triassic_pine", "triassic_broadleaf", "cycad_palm", "triassic_pine", "triassic_broadleaf"]
	if zone_ref.zone_id in ["cycad_spire", "fernwood_canopy", "route_rest_canopy", "helix_atoll"]:
		tree_styles = ["cycad_palm", "triassic_broadleaf", "cycad_palm", "triassic_broadleaf", "cycad_palm"]
	elif zone_ref.zone_id in ["tideglass_cove", "prism_shoreline", "splice_port"]:
		tree_styles = ["cycad_palm", "triassic_broadleaf", "cycad_palm", "triassic_pine"]
	elif zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel", "kpg_central_spire", "glacier_vault", "frosthearth", "storm_glass_lattice", "apex_distortion_spire", "umbra_crypt"]:
		tree_styles = ["triassic_pine", "triassic_pine", "triassic_pine"]
	var t_seed: int = 100
	var biome_tree_tint := Color.WHITE
	if zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel", "kpg_central_spire"]:
		biome_tree_tint = Color(0.76, 0.74, 0.72)
	elif zone_ref.zone_id in ["frosthearth", "glacier_vault"]:
		biome_tree_tint = Color(0.84, 0.94, 1.0)
	elif zone_ref.zone_id in ["apex_distortion_spire", "umbra_crypt"]:
		biome_tree_tint = Color(0.68, 0.52, 0.88)
	elif zone_ref.zone_id in ["ashcradle", "caldera_flats", "caldera_arch"]:
		biome_tree_tint = Color(0.74, 0.62, 0.56)
	elif zone_ref.zone_id == "storm_glass_lattice":
		biome_tree_tint = Color(0.76, 0.86, 0.98)

	# North cliff-top treeline + deep background canopy row
	var n_step := 4 if zone_ref.zone_id == "rimwatch_camp" else 3
	for tx in range(-4, int(w_m) + 6, n_step):
		var skip_north := false
		if zone_ref.zone_id == "basalt_haven":
			skip_north = (absf(float(tx) - 11.0) <= 3.6) or (tx >= 26 and tx <= 42)
		elif zone_ref.zone_id == "tideglass_cove":
			skip_north = (tx >= 40)
		elif zone_ref.zone_id in ["sparkcrag_city", "amberlink_hub"]:
			# Keep northern metropolis horizon clear of dense forest so towering city skyscrapers own the skyline!
			skip_north = true
		else:
			skip_north = absf(float(tx) - mid_x) <= 4.4
		if not skip_north:
			var st_a := tree_styles[t_seed % tree_styles.size()]
			add_child(HD2DTree.spawn_tree(st_a, Vector3(float(tx) + sin(float(tx)) * 0.45, 2.75, 0.25), 1.18 if zone_ref.zone_id in ["cycad_spire", "fernwood_canopy"] else 1.06, t_seed, biome_tree_tint))
			t_seed += 1
			# Second dense background forest row behind cliff crest
			var st_b := tree_styles[(t_seed + 1) % tree_styles.size()]
			add_child(HD2DTree.spawn_tree(st_b, Vector3(float(tx) + 1.35, 2.75, -2.65), 1.30 if zone_ref.zone_id in ["cycad_spire", "fernwood_canopy"] else 1.20, t_seed, biome_tree_tint * Color(0.84, 0.90, 0.88), false))
			t_seed += 1

		# South perimeter treeline (keep all South warps cleanly unobstructed!)
		if tx >= 1 and tx <= int(w_m) - 1:
			if zone_ref.zone_id == "tideglass_cove" and tx >= 40:
				continue
			var near_south_warp := false
			for swx in south_warp_xs:
				if absf(float(tx) - swx) <= 3.6:
					near_south_warp = true
					break
			var south_clear_half := 6.0 if zone_ref.zone_id == "route_1" else 4.4
			if not near_south_warp and (zone_ref.zone_id == "basalt_haven" or absf(float(tx) - mid_x) > south_clear_half):
				var st_s := "cycad_palm" if (t_seed % 3 == 0 and biome_tree_tint == Color.WHITE) else tree_styles[t_seed % tree_styles.size()]
				_spawn_tracked_tree(st_s, Vector3(float(tx) + cos(float(tx)) * 0.35, 0.0, h_m - 0.85), 1.12 if zone_ref.zone_id == "cycad_spire" else 1.02, t_seed)
				t_seed += 1

	# West & East cliff-rim multi-depth forest canopy (leave Port Nautilus eastern harbor bay & all warps wide open!)
	var side_step := 4 if zone_ref.zone_id in ["rimwatch_camp", "epoch_citadel", "apex_distortion_spire", "umbra_crypt"] else 3
	for tz in range(-8, int(h_m) + 3, side_step):
		var skip_west_warp := zone_ref.zone_id in ["tideglass_cove", "cycad_spire", "rimwatch_camp"] and absf(float(tz) - 18.5) <= 2.4
		for wwz in west_warp_zs:
			if absf(float(tz) - wwz) <= 3.2:
				skip_west_warp = true
		if not skip_west_warp:
			var st_w1 := tree_styles[t_seed % tree_styles.size()]
			_spawn_tracked_tree(st_w1, Vector3(0.4 + sin(float(tz)) * 0.35, 2.72, float(tz)), 1.18 if zone_ref.zone_id in ["cycad_spire", "fernwood_canopy"] else 1.06, t_seed, biome_tree_tint)
			t_seed += 1
			var st_w2 := tree_styles[(t_seed + 2) % tree_styles.size()]
			add_child(HD2DTree.spawn_tree(st_w2, Vector3(-2.6, 2.72, float(tz) + 1.2), 1.24, t_seed, biome_tree_tint * Color(0.88, 0.93, 0.90), false))
			t_seed += 1

		if zone_ref.zone_id == "tideglass_cove":
			continue
		var skip_east_warp := zone_ref.zone_id == "rimwatch_camp" and absf(float(tz) - 18.5) <= 2.4
		for ewz in east_warp_zs:
			if absf(float(tz) - ewz) <= 3.2:
				skip_east_warp = true
		if not skip_east_warp:
			var st_e1 := tree_styles[t_seed % tree_styles.size()]
			var e_y := 3.10 if (zone_ref.zone_id == "basalt_haven" and tz < 8) else 2.72
			_spawn_tracked_tree(st_e1, Vector3(w_m - 0.1 + cos(float(tz)) * 0.35, e_y, float(tz)), 1.18 if zone_ref.zone_id in ["cycad_spire", "fernwood_canopy"] else 1.08, t_seed, biome_tree_tint)
			t_seed += 1
			var st_e2 := tree_styles[(t_seed + 1) % tree_styles.size()]
			add_child(HD2DTree.spawn_tree(st_e2, Vector3(w_m + 3.0, e_y, float(tz) + 1.3), 1.24, t_seed, biome_tree_tint * Color(0.88, 0.93, 0.90), false))
			t_seed += 1

	# Dense lush forest canopy crowning the Far-North Cove Headland & West/East Sea-Cliff Rims behind Basalt Haven's Fishing Pier!
	if zone_ref.zone_id == "basalt_haven":
		# West Cove Bluff canopy framing the upper-left cliff crest!
		for bz in [0.6, -1.8, -4.4, -7.0]:
			add_child(HD2DTree.spawn_tree(tree_styles[t_seed % tree_styles.size()], Vector3(26.1 + sin(bz) * 0.35, 3.05, bz), 1.08, t_seed))
			t_seed += 1
			add_child(HD2DTree.spawn_tree(tree_styles[(t_seed + 1) % tree_styles.size()], Vector3(23.5, 3.05, bz - 0.8), 1.22, t_seed, Color(0.88, 0.93, 0.92), false))
			t_seed += 1
		# East Sea-Cliff rim canopy framing the upper-right cliff crest cleanly in the Fishing Pier vista!
		for ez in [5.4, 2.2, -0.8, -3.8, -6.8]:
			add_child(HD2DTree.spawn_tree(tree_styles[t_seed % tree_styles.size()], Vector3(43.2 + cos(ez) * 0.3, 3.12, ez), 1.08, t_seed))
			t_seed += 1
		# Far Cove Island Headland forest (flanking the open harbor sea-channel x=31..42m so boats have a clear realistic outlet!)
		for fx in range(24, 50, 3):
			if fx >= 30 and fx <= 42:
				continue
			var st_f1 := tree_styles[t_seed % tree_styles.size()]
			add_child(HD2DTree.spawn_tree(st_f1, Vector3(float(fx) + sin(float(fx)) * 0.4, 3.72, -8.3 + cos(float(fx) * 0.6) * 0.45), 1.16, t_seed, Color(0.88, 0.93, 0.94), false))
			t_seed += 1
			var st_f2 := tree_styles[(t_seed + 2) % tree_styles.size()]
			add_child(HD2DTree.spawn_tree(st_f2, Vector3(float(fx) + 1.4, 3.85, -10.8), 1.28, t_seed, Color(0.82, 0.88, 0.92), false))
			t_seed += 1
		# Far NW & NE upper ridge forest silhouettes
		for rx in range(-2, 24, 4):
			add_child(HD2DTree.spawn_tree(tree_styles[t_seed % tree_styles.size()], Vector3(float(rx), 5.3, -8.8), 1.28, t_seed, Color(0.84, 0.90, 0.92), false))
			t_seed += 1


# Finished surveys light up the medical station at the point of departure.
func _mount_survey_beacon(at: Vector3) -> void:
	var town := "sparkcrag" if zone_ref.zone_id == "sparkcrag_city" else zone_ref.zone_id
	var stories := preload("res://scripts/expedition/atlas.gd")
	var affected: Array[String] = []
	for id in stories.TOWNS + stories.SPANS:
		if stories.SITES[id][1] == town:
			affected.append("farshore_" + id)
	if affected.is_empty():
		return
	var signal_coil := preload("res://scripts/expedition/survey_coil.gd").new()
	add_child(signal_coil)
	signal_coil.position = at + Vector3(1.62, 0.06, 0.03)
	signal_coil.build(false, true)
	signal_coil.visible = affected.any(func(k): return int(GameState.get_flag(k, 0)) >= 5)
	signal_coil.power(signal_coil.visible)
	signal_coil.set_process(signal_coil.visible)
	GameState.story_flag_changed.connect(signal_coil.on_survey.bind(affected))


# Sample the threshold and all four corners. A house on a raised walk needs
# a continuous sill, while waterfront pilings have to reach below the tide.
func _foundation(b:OverworldBuilding, center:Vector3) -> float:
	var size:=Vector2(clampf(b.footprint_size.x*PX_TO_M,4.,8.2),clampf(b.footprint_size.y*PX_TO_M,2.8,5.2))
	if b.building_preset=="med_bay":size=Vector2(5.65,4.16)
	var top:=_get_ground_surface_y(b.position)
	var wet:=false
	for sx in [-1.,0.,1.]:
		for sz in [-1.,0.,1.]:
			var v:=Vector2(center.x,center.z)+size*Vector2(sx,sz)*.48
			top=maxf(top,_get_ground_surface_y(v/PX_TO_M))
			if zone_ref.ground_layer and zone_ref.ground_layer.get_cell_atlas_coords(Vector2i(v.floor()))==OverworldZone2D.ATLAS_TILE_WATER:
				wet=true
	if not wet and top<.03:return 0.
	var base:=Node3D.new()
	base.name="Sill_"+b.building_id
	base.position=center
	add_child(base)
	var wood:=HD2DEnvironment.make_interior_wood_mat(Color("64432e"),Vector3(2.,1.,1.))
	var stone:=HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png",Color("998976"))
	var deep:=.21 if wet else top+.07
	HD2DEnvironment.add_box(base,Vector3(size.x+.04,deep,size.y+.04),Vector3.UP*(top-deep*.5),wood if wet else stone)
	if wet:
		for side in [-1.,1.]:
			for post in [-1.,0.,1.]:
				var at:=Vector3((size.x-.38)*post*.5,top,(size.y-.19)*side*.5)
				HD2DEnvironment.add_box(base,Vector3(.24,1.52,.24),at-Vector3.UP*.78,wood)
				HD2DEnvironment.add_box(base,Vector3(.29,.092,.29),at-Vector3.UP*.23,stone)
	if top>.15:
		HD2DEnvironment.add_box(base,Vector3(1.65,.16,.34),Vector3(0,top-.095,size.y*.5+.12),wood)
	return top


func update_street_cutaway(at:Vector2,eye:Vector3) -> void:
	for tower in _foreground_towers:
		var footprint:Rect2=_foreground_towers[tower]
		var margin:=34. if tower.visible else 41.
		var depth:=eye.z/PX_TO_M-at.y
		var t:=clampf((footprint.get_center().y-at.y)/maxf(1.,depth),0.,1.)
		var x:=lerpf(at.x,eye.x/PX_TO_M,t)
		var behind:=at.y<footprint.position.y+6. and eye.z/PX_TO_M>footprint.position.y
		var aligned:=absf(x-footprint.get_center().x)<footprint.size.x*.5+margin
		tower.visible=not (behind and aligned)


func _build_buildings_and_world_props() -> void:
	medbay_exteriors.clear()
	lab_exteriors.clear()
	_building_shelter_pts_2d.clear()
	_foreground_towers.clear()
	var medbay_ps: PackedScene = ResourceLoader.load("res://scenes/buildings/AmberCoreMedBayExterior.tscn") as PackedScene if ResourceLoader.exists("res://scenes/buildings/AmberCoreMedBayExterior.tscn") else null
	var lab_ps: PackedScene = ResourceLoader.load("res://scenes/buildings/ValenciusLabExterior.tscn") as PackedScene if ResourceLoader.exists("res://scenes/buildings/ValenciusLabExterior.tscn") else null
	var ysort := zone_ref.ysort_entities
	if ysort != null:
		for ch in ysort.get_children():
			if ch is OverworldBuilding:
				var b := ch as OverworldBuilding
				_building_shelter_pts_2d.append(b.position + Vector2(0.0, 14.0))
				# 1:1 Alignment: 3D building base centered directly on OverworldBuilding's solid 2D FootprintCollision!
				var bpos := _map_2d(b.position + Vector2(0.0, -b.footprint_size.y * 0.5))
				bpos.y = _foundation(b,bpos)
				if b.building_id == "epoch_citadel_grand_hub":
					var hall := preload("res://scripts/hd2d/citadel_art.gd").exterior(bpos)
					add_child(hall)
					_foreground_towers[hall] = Rect2(b.position - Vector2(b.footprint_size.x * 0.5, b.footprint_size.y), b.footprint_size)
				elif b.building_preset == "med_bay" and medbay_ps != null:
					var med_ext := medbay_ps.instantiate() as AmberCoreMedBayExterior
					med_ext.name = "HD2DAmberCoreMedBay_" + b.name
					med_ext.position = bpos
					med_ext.building_id = b.building_id
					med_ext.interior_scene_path = b.interior_scene_path
					med_ext.building_title = b.building_title
					med_ext.show_side_bench = false
					med_ext.show_side_signpost = true
					add_child(med_ext)
					ArchBuilder.add_gallery_front(med_ext,b,5.65,4.16)
					medbay_exteriors.append(med_ext)
					_mount_survey_beacon(bpos)
					# Sync 3D animated sliding glass doors cleanly to OverworldBuilding's proximity & warp hooks!
					var cap_med := med_ext
					b.door_opened.connect(func() -> void:
						if is_instance_valid(cap_med) and is_instance_valid(cap_med.door):
							cap_med.door.open_doors(false)
					)
					b.door_closed.connect(func() -> void:
						if is_instance_valid(cap_med) and is_instance_valid(cap_med.door):
							cap_med.door.close_doors(false)
					)
				elif b.building_preset == "paleo_lab" and lab_ps != null:
					var lab_ext := lab_ps.instantiate() as ValenciusLabExterior
					lab_ext.name = "HD2DValenciusLab_" + b.name
					lab_ext.position = bpos
					lab_ext.building_id = b.building_id
					lab_ext.interior_scene_path = b.interior_scene_path
					lab_ext.building_title = b.building_title
					lab_ext.show_greenhouse_wing = true
					lab_ext.show_mounted_plaque = true
					add_child(lab_ext)
					lab_exteriors.append(lab_ext)
					# Sync 3D animated Paleo-Tech LabDoor sliding glass doors to OverworldBuilding proximity & warp hooks!
					var cap_lab := lab_ext
					b.door_opened.connect(func() -> void:
						if is_instance_valid(cap_lab) and is_instance_valid(cap_lab.door):
							cap_lab.door.open_doors(false)
					)
					b.door_closed.connect(func() -> void:
						if is_instance_valid(cap_lab) and is_instance_valid(cap_lab.door):
							cap_lab.door.close_doors(false)
					)
				elif b is PrehistoricBuildingPrefab:
					var bpos_arch := bpos
					if zone_ref.zone_id == "rimwatch_camp" and b.building_id == "rimwatch_battle_tower":
						bpos_arch.y = 0.18
					var exterior := ArchBuilder.build_building_3d(b, bpos_arch, _arch_anim_registry)
					add_child(exterior)
					if b.prefab_kind.begins_with("skyscraper") or b.building_id == "tideglass_battle_dojo":
						_foreground_towers[exterior] = Rect2(b.position - Vector2(b.footprint_size.x * 0.5, b.footprint_size.y), b.footprint_size)
				elif zone_ref.zone_id in ["ochrebasin", "sparkcrag_city", "amberlink_hub"] and b.building_preset in ["trial_arena", "tech_mart", "custom"]:
					add_child(ArchBuilder.build_building_3d(b, bpos, _arch_anim_registry))
				else:
					var b3d := HD2DEnvironment.build_3d_building(b.building_preset, bpos, "", b, _arch_anim_registry)
					ArchBuilder.add_gallery_front(b3d,b,clampf(b.footprint_size.x*PX_TO_M,4.0,8.2),clampf(b.footprint_size.y*PX_TO_M,2.8,5.2))
					add_child(b3d)
			elif ch is DynamicLoreNPC:
				var lore := ch as DynamicLoreNPC
				if lore.prop_style == "lore_tablet":
					var tab_3d := HD2DEnvironment.build_3d_lore_tablet(_map_2d(lore.position), lore.lore_tablet_era)
					tab_3d.name = "HD2DLoreTablet_" + lore.name
					add_child(tab_3d)
					var track_flag := "lore_tablet_read_" + lore.get_effective_dialogue_id()
					if not GameState.get_flag(track_flag, false) or (not QuestManager.is_quest_completed(DynamicLoreNPC.TRACK_QUEST) and DynamicLoreNPC._count_discovered_lore_tablets() == 6):
						_add_tablet_beacon(tab_3d, lore)
				elif lore.prop_style == "signpost" and lore.name not in ["MedBayStoneSign", "ValenciusLabPlaque", "LabGreenhouseInteract"]:
					var did := lore.get_effective_dialogue_id()
					var sign_lbl := lore.npc_name.replace(" SIGN", "").strip_edges().to_upper()
					if sign_lbl.is_empty():
						sign_lbl = "BASALT HAVEN"
					if did in ["bellwick_turn", "bellwick_entry"]:
						sign_lbl = "BELLWICK"
					elif did == "bellwick_pier":
						sign_lbl = "RIB PIER"
					elif did == "bellwick_transcript":
						sign_lbl = "WHISTLES"
					elif did in ["north_arch_route1_sign", "route1_trail_sign"]:
						sign_lbl = "ROUTE 1"
					elif did == "ochrebasin_town_sign":
						sign_lbl = "OCHRE TOWN"
					elif did == "ochrebasin_excavation_sign":
						sign_lbl = "EXCAVATION GUILD"
					elif did == "ochrebasin_appraiser_sign":
						sign_lbl = "FOSSIL APPRAISER"
					elif did == "ochrebasin_stadium_sign":
						sign_lbl = "BASALT STADIUM"
					elif did == "ochrebasin_medbay_sign":
						sign_lbl = "MED-BAY"
					elif did == "ochrebasin_mart_sign":
						sign_lbl = "TECH-MART"
					elif did == "basalt_apricorn_smithy_sign":
						sign_lbl = "APRICORN SMITHY"
					elif did == "basalt_chonk_notice_sign" or did == "route1_chonk_flute_hint_sign":
						sign_lbl = "NOTICE"
					var sign_3d := HD2DEnvironment.build_3d_signpost(_map_2d(lore.position), sign_lbl)
					if did == "basalt_chonk_notice_sign" or did == "route1_chonk_flute_hint_sign":
						sign_3d.name = "HD2DChonkNoticeSign"
						sign_3d.scale = Vector3(0.76, 0.76, 0.76)
					add_child(sign_3d)
			elif ch is FossilDigSpot:
				var fdig := ch as FossilDigSpot
				var dpos := _map_2d(fdig.position)
				if fdig.use_underground_minigame:
					# Prominent sparkling Cracked Basalt Excavation Wall for FossilDigMiniGame!
					var wall_root := Node3D.new()
					wall_root.name = "HD2DCrackedBasaltDigWall_" + fdig.name
					wall_root.position = dpos
					add_child(wall_root)
					wall_root.add_child(HD2DEnvironment.build_hex_basalt_cluster(Vector3.ZERO, 1.05, true))
					wall_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(0.32, 0.14, 0.28), 0.56, true))
					var glint_light := OmniLight3D.new()
					glint_light.light_color = Color("#FFBE4A")
					glint_light.light_energy = 1.15
					glint_light.omni_range = 3.2
					glint_light.position = Vector3(0.0, 0.72, 0.45)
					wall_root.add_child(glint_light)
					var local := FossilExcavation.specimen_for(fdig.dig_wall_site_id)
					if not local.is_empty():
						glint_light.light_color = local.color
						var tag := Sprite3D.new()
						tag.name = "SurveyTag"
						tag.texture = FossilExcavation._build_fallback_item_texture(local)
						tag.pixel_size = 0.013
						tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
						tag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						tag.position = Vector3(0, 1.48, 0.17)
						wall_root.add_child(tag)
					wall_root.visible = fdig.can_excavate()
					fdig.fossil_excavated.connect(func(_id, _item): wall_root.hide())
				else:
					add_child(HD2DEnvironment.build_hex_basalt_cluster(dpos, 0.65, zone_ref.zone_id != "basalt_haven"))
			elif ch is OverworldPickup:
				var pk := ch as OverworldPickup
				var pk_root := _build_3d_amber_capsule(pk)
				add_child(pk_root)
			elif ch is RouteCampsiteSpot:
				var cs := ch as RouteCampsiteSpot
				var cs_root := _build_3d_route_campsite(cs)
				add_child(cs_root)
			elif ch is BreakableBasaltWall:
				var wpos := _map_2d((ch as Node2D).position)
				add_child(HD2DEnvironment.build_hex_basalt_cluster(wpos, 1.0, false))
			elif ch is HiddenGrottoEntrance:
				var opening := preload("res://scripts/hd2d/hollow_landscape.gd").mouth(ch.grotto_id)
				opening.position = _map_2d(ch.position) - Vector3(0, 0, 0.38)
				add_child(opening)
			elif ch is TownNoticeBoard:
				add_child(_build_3d_town_notice_board(ch as TownNoticeBoard))
			elif ch is ResearchBoardKiosk:
				add_child(_build_3d_research_kiosk(ch as ResearchBoardKiosk))
			elif ch is ConduitFerryTerminal:
				add_child(_build_3d_ferry_terminal(ch as ConduitFerryTerminal))
			elif ch is AnimatedBiomeProp:
				var abp_3d := _build_3d_animated_biome_prop(ch as AnimatedBiomeProp)
				if abp_3d != null:
					add_child(abp_3d)
			elif ch is BronzeBrazierProp:
				var bpos := _map_2d((ch as Node2D).position)
				bpos.y = _get_ground_surface_y((ch as Node2D).position)
				var br_3d := HD2DEnvironment.build_3d_stone_brazier(bpos, 0.96, true)
				br_3d.name = "HD2DBronzeBrazier_" + ch.name
				add_child(br_3d)
				HD2DEnvironment.add_ground_shadow_decal(self, Vector3(bpos.x, bpos.y + 0.015, bpos.z), Vector2(1.25, 0.95), 0.48)
			elif ch is LegendarySanctuaryShrine:
				add_child(_build_3d_legendary_sanctuary_shrine(ch as LegendarySanctuaryShrine))
			elif ch is RegiBrailleVault2D:
				add_child(_build_3d_regi_braille_vault(ch as RegiBrailleVault2D))
			elif ch is BattleFacilityEntrance:
				add_child(_build_3d_battle_facility_entrance(ch as BattleFacilityEntrance))
			elif ch is FuseCrucibleStation:
				add_child(_build_3d_fuse_crucible_station(ch as FuseCrucibleStation))
			elif ch is LegendaryFossilEncounter:
				add_child(_build_3d_legendary_fossil_encounter(ch as LegendaryFossilEncounter))
			elif ch is AmberHollow:
				add_child(_build_3d_amber_hollow(ch as AmberHollow))
			elif ch is ConduitGrappleAnchor:
				add_child(_build_3d_conduit_grapple_anchor(ch as ConduitGrappleAnchor))
			elif ch is ThermalLiquidZone:
				add_child(_build_3d_thermal_liquid_zone(ch as ThermalLiquidZone))
			elif ch is ProgressionGate:
				add_child(_build_3d_progression_gate(ch as ProgressionGate))

	# Also scan root children & Warps container for any shrines, hollows, liquid zones, or gates placed outside YSortEntities
	var extra_containers: Array[Node] = [zone_ref]
	var w_cont := zone_ref.get_node_or_null("Warps")
	if w_cont != null:
		extra_containers.append(w_cont)
	for cont in extra_containers:
		for ch2 in cont.get_children():
			if ch2 == ysort:
				continue
			if ch2 is LegendarySanctuaryShrine:
				add_child(_build_3d_legendary_sanctuary_shrine(ch2 as LegendarySanctuaryShrine))
			elif ch2 is RegiBrailleVault2D:
				add_child(_build_3d_regi_braille_vault(ch2 as RegiBrailleVault2D))
			elif ch2 is BattleFacilityEntrance:
				add_child(_build_3d_battle_facility_entrance(ch2 as BattleFacilityEntrance))
			elif ch2 is FuseCrucibleStation:
				add_child(_build_3d_fuse_crucible_station(ch2 as FuseCrucibleStation))
			elif ch2 is LegendaryFossilEncounter:
				add_child(_build_3d_legendary_fossil_encounter(ch2 as LegendaryFossilEncounter))
			elif ch2 is AmberHollow:
				add_child(_build_3d_amber_hollow(ch2 as AmberHollow))
			elif ch2 is ConduitGrappleAnchor:
				add_child(_build_3d_conduit_grapple_anchor(ch2 as ConduitGrappleAnchor))
			elif ch2 is ThermalLiquidZone:
				add_child(_build_3d_thermal_liquid_zone(ch2 as ThermalLiquidZone))
			elif ch2 is ProgressionGate:
				add_child(_build_3d_progression_gate(ch2 as ProgressionGate))

	var sky_glider := zone_ref.get_node_or_null("SkyGliderAmbient") as SkyGliderAmbient
	if sky_glider != null:
		_mount_3d_sky_gliders(sky_glider)

	# Staggered organic Obsidian & Glowing Amber-Conduit Streetlamps (aligned 1:1 with PropColliders!)
	var cx := float(zone_ref.map_tiles_w) * 0.5
	var cz := float(zone_ref.map_tiles_h) * 0.5
	var lamp_positions_3d: Array[Vector3] = []
	if zone_ref.zone_id == "basalt_haven":
		lamp_positions_3d = [
			Vector3(17.75, 0.0, 14.875),
			Vector3(26.375, 0.0, 15.375),
			Vector3(18.25, 0.0, 21.50),
			Vector3(25.875, 0.0, 20.625),
			Vector3(37.50, 0.0, 6.75),
		]
	elif zone_ref.zone_id == "ochrebasin":
		lamp_positions_3d = [
			Vector3(17.5, 0.0, 15.2),
			Vector3(27.5, 0.0, 15.2),
			Vector3(17.5, 0.0, 21.0),
			Vector3(26.5, 0.0, 21.0),
		]
	elif zone_ref.zone_id == "sparkcrag_city":
		lamp_positions_3d = [
			Vector3(22.4, 0.06, 13.6),
			Vector3(27.6, 0.06, 13.6),
			Vector3(19.4, 0.06, 15.2),
			Vector3(29.8, 0.06, 15.2),
			Vector3(19.4, 0.06, 21.2),
			Vector3(31.0, 0.06, 21.2),
			Vector3(22.4, 0.06, 26.8),
			Vector3(27.6, 0.06, 26.8),
			Vector3(13.8, 0.06, 15.4),
			Vector3(38.2, 0.06, 15.4),
		]
	elif zone_ref.zone_id == "amberlink_hub":
		lamp_positions_3d = [
			Vector3(20.4, 0.06, 14.8),
			Vector3(33.6, 0.06, 14.8),
			Vector3(20.4, 0.06, 22.8),
			Vector3(33.6, 0.06, 22.8),
			Vector3(14.6, 0.06, 15.6),
			Vector3(39.6, 0.06, 15.6),
		]
	elif zone_ref.zone_id == "fernhollow":
		lamp_positions_3d = [
			Vector3(12.6, 0.0, 16.2),
			Vector3(16.2, 0.0, 16.2),
			Vector3(31.6, 0.0, 16.2),
			Vector3(35.2, 0.0, 16.2),
			Vector3(20.5, 0.0, 21.4),
			Vector3(29.5, 0.0, 21.4),
		]
	elif zone_ref.zone_id == "tideglass_cove":
		lamp_positions_3d = [
			Vector3(21.4, 0.06, 16.2),
			Vector3(32.2, 0.06, 16.2),
			Vector3(21.4, 0.06, 22.8),
			Vector3(32.2, 0.06, 22.8),
			Vector3(41.4, 0.21, 13.0),
			Vector3(41.4, 0.21, 22.0),
			Vector3(41.4, 0.21, 29.5),
		]
	elif zone_ref.zone_id == "cycad_spire":
		lamp_positions_3d = [
			Vector3(22.2, 0.21, 16.8),
			Vector3(31.8, 0.21, 16.8),
			Vector3(22.2, 0.21, 24.4),
			Vector3(31.8, 0.21, 24.4),
			Vector3(15.6, 0.21, 16.4),
			Vector3(39.2, 0.21, 19.6),
		]
	elif zone_ref.zone_id == "rimwatch_camp":
		lamp_positions_3d = [
			Vector3(19.2, 0.06, 16.2),
			Vector3(32.8, 0.06, 16.2),
			Vector3(18.6, 0.06, 25.4),
			Vector3(33.4, 0.06, 25.4),
		]
	elif zone_ref.zone_id == "bogstilt":
		lamp_positions_3d = [
			Vector3(21.6, 0.21, 16.6),
			Vector3(30.4, 0.21, 16.6),
			Vector3(21.6, 0.21, 22.4),
			Vector3(30.4, 0.21, 22.4),
		]
	elif zone_ref.zone_id == "ashcradle":
		lamp_positions_3d = [
			Vector3(19.4, 0.06, 13.8),
			Vector3(30.6, 0.06, 13.8),
			Vector3(19.4, 0.06, 22.2),
			Vector3(30.6, 0.06, 22.2),
		]
	elif zone_ref.zone_id == "frosthearth":
		lamp_positions_3d = [
			Vector3(22.4, 0.06, 15.6),
			Vector3(31.6, 0.06, 15.6),
			Vector3(22.4, 0.06, 24.2),
			Vector3(31.6, 0.06, 24.2),
		]
	elif zone_ref.zone_id == "drakeperch":
		lamp_positions_3d = [
			Vector3(20.6, 0.06, 17.4),
			Vector3(33.4, 0.06, 17.4),
			Vector3(20.6, 0.06, 24.2),
			Vector3(33.4, 0.06, 24.2),
		]
	elif zone_ref.zone_id == "geyserwind_hall":
		lamp_positions_3d = [
			Vector3(20.8, 0.06, 17.4),
			Vector3(27.2, 0.06, 17.4),
			Vector3(20.8, 0.06, 23.0),
			Vector3(27.2, 0.06, 23.0),
		]
	else:
		lamp_positions_3d = [
			Vector3(cx - 4.0, 0.0, cz - 3.2),
			Vector3(cx + 4.0, 0.0, cz - 3.2),
			Vector3(cx - 4.0, 0.0, cz + 3.4),
			Vector3(cx + 4.0, 0.0, cz + 3.4),
		]
	for lp in lamp_positions_3d:
		add_child(HD2DEnvironment.build_3d_streetlamp(lp))

	if zone_ref.zone_id == "basalt_haven":
		# 1. COMPLETE OVERHAUL OF THE ANCIENT TRIASSIC ROUTE 1 GATE / ENTRANCE TRANSITION
		_build_route1_gate_overhaul()

		# 2. Naturalized North-East Coastal Cove Water + Open Harbor Sea-Channel + Sloped Pebble Shoreline + Fishing Pier!
		# Extended coastal cove bay stretching smoothly through the 11m open harbor mouth all the way out to the open northern ocean!
		HD2DEnvironment.build_water_plane(self, Vector2(30.0, 58.0), Vector3(36.2, 0.045, -22.2), Vector2(22.0, 42.0))
		# Sloped sandstone/pebble shoreline terraces split organically around the wooden pier entrance!
		add_child(HD2DEnvironment.build_sloped_pebble_bank(Vector3(31.2, 0.0, 6.02), 7.6, 0.0, 1))
		add_child(HD2DEnvironment.build_sloped_pebble_bank(Vector3(39.8, 0.0, 6.02), 5.6, 0.0, 2))
		# Animated pixel-art shoreline foam lapping against the south bank, east sea-cliff, west bluff & flanking harbor mouth headlands!
		add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(31.2, 0.068, 5.42), 7.6, 0.68, 0.0, 0.0))
		add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(39.8, 0.068, 5.42), 5.6, 0.68, 0.0, 1.4))
		add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(41.55, 0.068, -1.2), 14.0, 0.72, -90.0, 2.1))
		add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(27.85, 0.068, -1.6), 13.0, 0.72, 90.0, 3.0))
		add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(27.8, 0.068, -7.25), 5.2, 0.74, 180.0, 0.8))
		add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(44.2, 0.068, -7.25), 5.8, 0.74, 180.0, 1.9))
		# Solid weathered stone abutment anchoring the wooden pier mouth cleanly into the cobblestone plaza!
		var pier_sill_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.48, 0.44, 0.38), Vector3(1.5, 1.0, 1.0), 0.92, true)
		HD2DEnvironment.add_box(self, Vector3(2.55, 0.22, 0.62), Vector3(36.0, 0.06, 5.95), pier_sill_mat)
		# Scenic Basalt Haven waterfront flower planters flanking WaterfrontDockBench (replacing relocated Wheelworks!)
		var planter_wood := HD2DEnvironment.make_interior_wood_mat(Color(0.44, 0.28, 0.16), Vector3(1.5, 1.0, 1.0))
		var planter_soil := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.28, 0.20, 0.14), Vector3.ONE, 0.94, false)
		var bloom_amber := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#F2A83B"), Vector3.ONE, 0.85, false)
		var bloom_coral := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#E45B48"), Vector3.ONE, 0.85, false)
		var bloom_leaf := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#3E7C48"), Vector3.ONE, 0.88, false)
		for pl_pt: Vector2 in [Vector2(422.0, 124.0), Vector2(492.0, 124.0)]:
			var pp3 := _map_2d(pl_pt)
			var pr := Node3D.new()
			pr.name = "WaterfrontFlowerPlanter_%d" % int(pl_pt.x)
			pr.position = pp3
			add_child(pr)
			HD2DEnvironment.add_box(pr, Vector3(0.86, 0.36, 0.56), Vector3(0.0, 0.18, 0.0), planter_wood, true)
			HD2DEnvironment.add_box(pr, Vector3(0.74, 0.08, 0.44), Vector3(0.0, 0.35, 0.0), planter_soil, false)
			for fx in [-0.22, 0.0, 0.22]:
				HD2DEnvironment.add_box(pr, Vector3(0.16, 0.16, 0.16), Vector3(fx, 0.44, 0.0), bloom_leaf, false)
				HD2DEnvironment.add_box(pr, Vector3(0.11, 0.10, 0.11), Vector3(fx, 0.54, 0.0), bloom_amber if int(absf(fx * 100.0)) % 2 == 0 else bloom_coral, false)
		# Swaying shoreline reeds & cattails tucked naturally into pier corners & cliff bases!
		for rd in [
			[Vector3(34.35, 0.02, 5.45), 1.05, 0, 0.2], [Vector3(33.55, 0.02, 5.20), 0.92, 1, 1.1],
			[Vector3(37.65, 0.02, 5.42), 1.08, 1, 2.0], [Vector3(38.45, 0.02, 5.18), 0.95, 0, 2.8],
			[Vector3(41.15, 0.02, 4.95), 1.14, 0, 0.6], [Vector3(41.45, 0.02, 3.45), 1.04, 1, 1.7],
			[Vector3(41.35, 0.02, 0.65), 1.10, 0, 2.4], [Vector3(28.35, 0.02, 4.95), 1.12, 1, 0.9],
			[Vector3(28.15, 0.02, 2.55), 1.02, 0, 1.9], [Vector3(28.45, 0.02, -0.55), 1.08, 1, 2.9],
		]:
			add_child(HD2DEnvironment.build_shore_reeds(rd[0] as Vector3, float(rd[1]), int(rd[2]), float(rd[3])))
		# Crisp pixel-art water lily pads & blossoms drifting gently near west pier flank & cliff corners (leaving east boat berth clear!)
		for lp in [
			[Vector3(33.2, 0.072, 4.25), true, 1.08, 18.0], [Vector3(32.3, 0.072, 3.85), false, 0.92, 112.0],
			[Vector3(33.8, 0.072, 3.30), false, 0.86, 240.0],
			[Vector3(40.5, 0.072, 4.65), false, 0.88, 310.0],
			[Vector3(29.4, 0.072, 4.45), true, 1.02, 40.0], [Vector3(30.1, 0.072, 3.65), false, 0.90, 155.0],
			[Vector3(40.6, 0.072, 0.65), true, 1.00, 82.0], [Vector3(29.3, 0.072, 0.95), false, 0.95, 220.0],
		]:
			add_child(HD2DEnvironment.build_lily_pad_sprite(lp[0] as Vector3, bool(lp[1]), float(lp[2]), float(lp[3])))
		# Mossy stepping stones tucked around pier flanks & cliff bases!
		for ms in [
			[Vector3(34.15, 0.04, 5.12), 1.02, false], [Vector3(37.95, 0.04, 5.05), 0.96, true],
			[Vector3(41.10, 0.04, 4.20), 1.18, false], [Vector3(41.25, 0.04, 2.25), 1.08, true],
			[Vector3(28.40, 0.04, 4.10), 1.15, true], [Vector3(28.35, 0.04, 1.45), 1.05, false],
		]:
			add_child(HD2DEnvironment.build_mossy_stepping_stone(ms[0] as Vector3, float(ms[1]), bool(ms[2]), true))

		# Scenic Overlook railing split cleanly around the wooden fishing pier opening (x=35.0..37.0m)!
		for fx_ov in [28.85, 30.55, 32.25, 33.95, 37.85, 39.45]:
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(fx_ov, 0.0, 6.08), 1.62))
		# Weathered cedar fishing pier extending 4.1 tiles north out over the shimmering animated coastal cove!
		add_child(HD2DEnvironment.build_3d_wooden_pier(Vector3(36.0, 0.04, 6.08), 4.15, 2.05))
		add_child(HD2DEnvironment.build_3d_signpost(Vector3(34.5, 0.0, 6.6), "FISHING PIER"))

		# 3. Naturalized Western Garden Spring Pond (1:1 aligned to solid WaterColliders at tx 4..8, ty 13..16 -> x=6.5m, z=15.0m)!
		var pond_pos := Vector3(6.5, 0.04, 15.0)
		HD2DEnvironment.build_water_plane(self, Vector2(5.1, 4.0), pond_pos + Vector3(0.0, 0.032, 0.0), Vector2(7.0, 5.5))
		# Organic sloped sandstone/pebble perimeter banks & lapping foam framing all 4 sides of the spring pond!
		add_child(HD2DEnvironment.build_sloped_pebble_bank(pond_pos + Vector3(0.0, 0.0, -2.02), 5.3, 180.0, 11))
		add_child(HD2DEnvironment.build_sloped_pebble_bank(pond_pos + Vector3(0.0, 0.0, 2.02), 5.3, 0.0, 12))
		add_child(HD2DEnvironment.build_sloped_pebble_bank(pond_pos + Vector3(-2.55, 0.0, 0.0), 4.1, 90.0, 13))
		add_child(HD2DEnvironment.build_sloped_pebble_bank(pond_pos + Vector3(2.55, 0.0, 0.0), 4.1, -90.0, 14))
		add_child(HD2DEnvironment.build_shore_foam_strip(pond_pos + Vector3(0.0, 0.056, -1.62), 4.6, 0.52, 180.0, 0.3))
		add_child(HD2DEnvironment.build_shore_foam_strip(pond_pos + Vector3(0.0, 0.056, 1.62), 4.6, 0.52, 0.0, 1.5))
		# Pixel-art water lily pads, blossoms, swaying cattails & mossy stepping stones around the pond!
		for plp in [
			[Vector3(-1.35, 0.062, -0.55), true, 1.05, 25.0],
			[Vector3(1.05, 0.062, 0.65), true, 0.98, 145.0],
			[Vector3(-0.35, 0.062, 0.95), false, 0.92, 260.0],
			[Vector3(0.55, 0.062, -0.85), false, 0.88, 70.0],
		]:
			add_child(HD2DEnvironment.build_lily_pad_sprite(pond_pos + (plp[0] as Vector3), bool(plp[1]), float(plp[2]), float(plp[3])))
		for prd in [
			[Vector3(-2.15, 0.0, -1.45), 1.02, 0, 0.4], [Vector3(2.10, 0.0, -1.35), 0.96, 1, 1.6],
			[Vector3(-2.05, 0.0, 1.55), 0.98, 1, 2.3], [Vector3(2.05, 0.0, 1.45), 1.06, 0, 0.9],
		]:
			add_child(HD2DEnvironment.build_shore_reeds(pond_pos + (prd[0] as Vector3), float(prd[1]), int(prd[2]), float(prd[3])))
		add_child(HD2DEnvironment.build_mossy_stepping_stone(pond_pos + Vector3(-1.90, 0.02, 0.15), 1.05, false, true))
		add_child(HD2DEnvironment.build_mossy_stepping_stone(pond_pos + Vector3(1.95, 0.02, -0.25), 0.96, true, true))

		# 4. Asymmetric Hexagonal Basalt Outcrops (ZERO bare ground flames!) + 2 Grounded Carved Basalt Stone Braziers flanking Lab plaza!
		for bp in [
			Vector3(16.4, 0.0, 10.2), Vector3(23.2, 0.0, 6.2),
			Vector3(5.8, 0.0, 22.3), Vector3(41.0, 0.0, 26.8),
		]:
			add_child(HD2DEnvironment.build_hex_basalt_cluster(bp, 0.86, false))
		var br_positions: Array[Vector3] = [
			Vector3(18.6, 0.0, 13.6), Vector3(25.6, 0.0, 13.6),
		]
		for bri in range(br_positions.size()):
			var brazier := HD2DEnvironment.build_3d_stone_brazier(br_positions[bri], 0.92, true)
			brazier.name = "HD2DStoneBrazier_%d" % bri
			add_child(brazier)
		# Potted prehistoric ferns framing the Lab approach steps cleanly clear of signs & benches
		add_child(HD2DEnvironment.build_3d_potted_fern(Vector3(19.5, 0.0, 14.3), 0.72))
		add_child(HD2DEnvironment.build_3d_potted_fern(Vector3(24.5, 0.0, 14.3), 0.72))

		# 5. Staggered Organic Town Props: Benches (1:1 synced to ALL 5 Basalt Haven BenchInteractables!), Crates, Potted Ferns & Flower Beds!
		add_child(HD2DEnvironment.build_3d_park_bench(Vector3(27.6, 0.0, 15.6), 0.0))
		add_child(HD2DEnvironment.build_3d_park_bench(Vector3(18.875, 0.0, 20.625), 180.0))
		add_child(HD2DEnvironment.build_3d_park_bench(Vector3(24.25, 0.0, 21.125), 180.0))
		add_child(HD2DEnvironment.build_3d_park_bench(Vector3(32.875, 0.0, 7.375), 180.0))
		add_child(HD2DEnvironment.build_3d_park_bench(Vector3(28.5, 0.0, 8.0), 0.0))
		# Expedition Supply Crates tucked neatly beside West flank of Lab, Player's House & Pier!
		add_child(HD2DEnvironment.build_3d_supply_crates(Vector3(18.4, 0.0, 10.9), 12.0))
		# Firmly grounded on the front-west yard lawn beside Player's House foundation (never peeking high off the back corner!)
		add_child(HD2DEnvironment.build_3d_supply_crates(Vector3(8.38, 0.0, 25.18), 10.0))
		add_child(HD2DEnvironment.build_3d_supply_crates(Vector3(37.2, 0.0, 6.8), -22.0))
		# Asymmetric Potted Prehistoric Ferns & Mossy Carved Stone Steps
		add_child(HD2DEnvironment.build_3d_potted_fern(Vector3(17.0, 0.0, 20.4), 0.72))
		add_child(HD2DEnvironment.build_3d_potted_fern(Vector3(26.6, 0.0, 19.6), 0.76))
		add_child(HD2DEnvironment.build_3d_stone_steps(Vector3(11.0, 0.0, 6.2), 2.4, 3, 0.0))
		add_child(HD2DEnvironment.build_3d_stone_steps(Vector3(29.5, 0.0, 9.8), 2.2, 3, 0.0))
		# Cozy South Garden Fences (aligned 1:1 to PropColliders at y=434 -> z=27.1!) & Staggered Flower Beds!
		for fx2 in [6.8, 8.6, 14.4, 29.6, 36.2, 38.0]:
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(fx2, 0.0, 27.1), 1.65))
		for flp in [
			Vector3(14.1, 0.0, 22.6), Vector3(28.9, 0.0, 21.8),
			Vector3(16.1, 0.0, 15.6), Vector3(27.9, 0.0, 16.7),
			Vector3(30.3, 0.0, 15.0), Vector3(38.6, 0.0, 14.8),
		]:
			add_child(HD2DEnvironment.build_flower_bed(flp, Vector2(2.1, 1.0)))

		# 6. Clustered Organic HD-2D Pixel-Art Cycad Palms, Triassic Pines & Broadleafs (shared single source of truth — >= 2.5m tree spacing & >= 3.5m foraging clearances!)
		var town_trees := get_playable_decorative_trees("basalt_haven")
		for ti in range(town_trees.size()):
			var td: Dictionary = town_trees[ti]
			_spawn_tracked_tree(str(td["style"]), td["pos"] as Vector3, float(td["scale"]), 300 + ti)
		for fp in [
			Vector3(8.0, 0.0, 10.2), Vector3(29.2, 0.0, 23.0),
			Vector3(28.3, 0.0, 18.8), Vector3(37.6, 0.0, 25.3),
			Vector3(27.2, 0.0, 8.1), Vector3(15.2, 0.0, 14.2),
		]:
			add_child(HD2DEnvironment.build_3d_fern_or_tree(fp, false, 1.14))
		_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", Vector3(27.6, 0.0, 19.8), 1.16, true)
		_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", Vector3(18.6, 0.0, 8.8), 1.15, false)

		# Subtle non-colliding mossy rock accents tucked far off cobblestone roads & walkways!
		var town_debris: Array[Array] = [
			[Vector3(16.0, 0.0, 12.2), 0.62], [Vector3(26.8, 0.0, 12.8), 0.58],
			[Vector3(14.6, 0.0, 21.4), 0.60], [Vector3(14.4, 0.0, 14.4), 0.56],
		]
		for tdi in range(town_debris.size()):
			add_child(HD2DEnvironment.build_pixel_rock_debris(town_debris[tdi][0] as Vector3, tdi, float(town_debris[tdi][1]), Color(0.45, 0.43, 0.40)))

		# Warm golden-hour diagonal volumetric sunlight shafts framing Basalt Haven plaza flanks & von Valencius Lab!
		var shaft_a := HD2DEnvironment.build_volumetric_light_shaft(Vector3(17.8, 5.8, 17.6), 3.4, 8.2, Vector3(12.0, -24.0, -26.0), Color(1.0, 0.94, 0.76), 0.22)
		var shaft_b := HD2DEnvironment.build_volumetric_light_shaft(Vector3(25.4, 6.0, 16.4), 3.6, 8.4, Vector3(12.0, -24.0, -26.0), Color(1.0, 0.93, 0.74), 0.22)
		var shaft_c := HD2DEnvironment.build_volumetric_light_shaft(Vector3(21.8, 5.8, 12.8), 3.0, 7.6, Vector3(12.0, -24.0, -26.0), Color(1.0, 0.94, 0.78), 0.18)
		add_child(shaft_a)
		add_child(shaft_b)
		add_child(shaft_c)
		_volumetric_godrays.append(shaft_a)
		_volumetric_godrays.append(shaft_b)
		_volumetric_godrays.append(shaft_c)

		# Dapple open Basalt Haven green lawns with subtle non-colliding grass tufts, wild clover patches & pebbles!
		_build_basalt_haven_ground_details()

	elif zone_ref.zone_id == "route_1":
		# 1. Giant Fossil / Triassic Stone Arch framing Route 1's Northern Exit to Ochre Town!
		# (Interactive Route1TrailSign in route_1.tscn spawns the synced 3D "ROUTE 1" oak signpost!)
		add_child(HD2DEnvironment.build_fossil_ribcage_arch(Vector3(24.0, 0.0, 5.4), 5.6, 4.0))

		# 2. Naturalized Reflective Cyan Marsh Pool (sloped pebble bank + animated foam + reeds & lily pads!)
		var r1_pond := Vector3(32.5, 0.04, 28.5)
		HD2DEnvironment.build_water_plane(self, Vector2(5.2, 3.4), r1_pond + Vector3(0.0, 0.032, 0.0), Vector2(6.5, 4.5))
		add_child(HD2DEnvironment.build_sloped_pebble_bank(r1_pond + Vector3(0.0, 0.0, -1.72), 5.4, 180.0, 21))
		add_child(HD2DEnvironment.build_sloped_pebble_bank(r1_pond + Vector3(0.0, 0.0, 1.72), 5.4, 0.0, 22))
		add_child(HD2DEnvironment.build_sloped_pebble_bank(r1_pond + Vector3(-2.62, 0.0, 0.0), 3.5, 90.0, 23))
		add_child(HD2DEnvironment.build_sloped_pebble_bank(r1_pond + Vector3(2.62, 0.0, 0.0), 3.5, -90.0, 24))
		add_child(HD2DEnvironment.build_shore_foam_strip(r1_pond + Vector3(0.0, 0.056, 1.35), 4.6, 0.48, 0.0, 0.7))
		add_child(HD2DEnvironment.build_shore_reeds(r1_pond + Vector3(-2.1, 0.0, -1.2), 1.02, 0, 0.5))
		add_child(HD2DEnvironment.build_shore_reeds(r1_pond + Vector3(2.0, 0.0, 1.2), 1.06, 1, 1.8))
		add_child(HD2DEnvironment.build_lily_pad_sprite(r1_pond + Vector3(-0.8, 0.062, 0.35), true, 1.0, 42.0))
		add_child(HD2DEnvironment.build_lily_pad_sprite(r1_pond + Vector3(0.95, 0.062, -0.45), false, 0.92, 195.0))

		# 3. Hexagonal Basalt Outcrops + Glowing Amber Crystals framing the trail (pushed outward for wide, obstacle-free road!)
		for rbp in [
			Vector3(19.6, 0.0, 20.6), Vector3(29.2, 0.0, 21.8),
			Vector3(19.2, 0.0, 13.8), Vector3(29.0, 0.0, 13.8),
			Vector3(18.0, 0.0, 30.2), Vector3(29.6, 0.0, 25.0),
		]:
			add_child(HD2DEnvironment.build_hex_basalt_cluster(rbp, 0.90, true))
		for rac in [
			Vector3(20.0, 0.0, 19.6), Vector3(28.2, 0.0, 19.6),
			Vector3(20.2, 0.0, 25.4), Vector3(28.0, 0.0, 25.4),
		]:
			add_child(HD2DEnvironment.build_amber_crystal_cluster(rac, 0.86, true))

		# 4. Trailside Fences (widened cleanly outside main trail!), Flower Beds, Giant Cycad Palms & Layered Mesozoic Ferns
		for fz in [9.5, 13.5, 22.5, 27.5]:
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(20.8, 0.0, fz), 1.50))
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(27.2, 0.0, fz), 1.50))
		for rfl in [
			Vector3(20.0, 0.0, 26.2), Vector3(28.0, 0.0, 26.2),
			Vector3(20.2, 0.0, 17.4), Vector3(27.8, 0.0, 17.4),
		]:
			add_child(HD2DEnvironment.build_flower_bed(rfl, Vector2(2.0, 1.0)))
		var r1_trees := get_playable_decorative_trees("route_1")
		for rti in range(r1_trees.size()):
			var rtd: Dictionary = r1_trees[rti]
			_spawn_tracked_tree(str(rtd["style"]), rtd["pos"] as Vector3, float(rtd["scale"]), 400 + rti)
		_build_route1_meadow_details()
		for fp2 in [
			Vector3(19.8, 0.0, 24.0), Vector3(28.2, 0.0, 24.0),
			Vector3(20.0, 0.0, 15.8), Vector3(28.0, 0.0, 15.8),
		]:
			add_child(HD2DEnvironment.build_3d_fern_or_tree(fp2, false, 1.25))
		# Optional crisp Civitai pixel-art Mesozoic accents tucked cleanly outside Route 1 trail & bench
		_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", Vector3(20.6, 0.0, 21.0), 1.35, false)
		_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", Vector3(27.4, 0.0, 21.0), 1.35, true)
		_spawn_pixel_prop_billboard("res://assets/props/amber_crystal.png", Vector3(18.8, 0.0, 16.2), 1.38, false, Color.WHITE)
		_spawn_pixel_prop_billboard("res://assets/props/amber_crystal.png", Vector3(28.8, 0.0, 16.2), 1.38, true, Color.WHITE)

		# Subtle non-colliding mossy rock clusters tucked well outside Route 1's main thoroughfare!
		var r1_debris: Array[Array] = [
			[Vector3(19.6, 0.0, 23.2), 0.66], [Vector3(28.6, 0.0, 23.2), 0.64],
			[Vector3(19.8, 0.0, 15.2), 0.68], [Vector3(28.6, 0.0, 15.2), 0.66],
		]
		for rdi in range(r1_debris.size()):
			add_child(HD2DEnvironment.build_pixel_rock_debris(r1_debris[rdi][0] as Vector3, rdi + 10, float(r1_debris[rdi][1]), Color(0.44, 0.42, 0.38)))

	elif zone_ref.zone_id == "ochrebasin":
		# Split-Level Canyon Amphitheater & Desert Oasis Market for Ochre Town (44x32):
		#  - NW Canyon Mesa Steps + Fossil Ribcage Quarry Archway framing the northern pass
		#  - South-Central Turquoise Desert Oasis Palm Ring + Sandstone Market Canopy!
		add_child(HD2DEnvironment.build_fossil_ribcage_arch(Vector3(22.0, 0.0, 4.4), 5.2, 3.8))
		add_child(HD2DEnvironment.build_3d_stone_steps(Vector3(16.2, 0.0, 11.4), 3.4, 3, 0.0))
		# Oasis Palm Ring & Sandstone Lanterns encircling the South-Central Turquoise Oasis Pond (tx=19..24, ty=22..25)!
		for palm_o in [
			[Vector3(18.2, 0.0, 21.8), 1.06], [Vector3(25.6, 0.0, 21.8), 1.08],
			[Vector3(18.2, 0.0, 26.2), 1.02], [Vector3(25.6, 0.0, 26.2), 1.04],
		]:
			_spawn_tracked_tree("cycad_palm", palm_o[0] as Vector3, float(palm_o[1]), 640 + int((palm_o[0] as Vector3).x))
		for olp in [Vector3(18.8, 0.0, 20.6), Vector3(25.2, 0.0, 20.6)]:
			add_child(HD2DEnvironment.build_carved_stone_lantern(olp, 0.92, false))
		# Striped Terracotta & Cream Quarry Market Awning beside West Bazaar Terrace + Oasis Shoreline Stones!
		var mkt_post := HD2DEnvironment.make_interior_wood_mat(Color("#5C3A20"), Vector3.ONE)
		var stripe_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#C44A28"), Vector3(1.0, 1.0, 1.0), 0.86, false)
		var stripe_cream := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#E8D8B8"), Vector3(1.0, 1.0, 1.0), 0.86, false)
		for mx_p in [10.4, 13.6]:
			HD2DEnvironment.add_box(self, Vector3(0.16, 2.2, 0.16), Vector3(mx_p, 1.1, 18.8), mkt_post)
			HD2DEnvironment.add_box(self, Vector3(0.16, 2.0, 0.16), Vector3(mx_p, 1.0, 20.4), mkt_post)
		HD2DEnvironment.add_box(self, Vector3(3.6, 0.12, 0.14), Vector3(12.0, 2.18, 18.8), mkt_post)
		for si in range(7):
			var sx_s := 10.35 + float(si) * 0.55
			HD2DEnvironment.add_box(self, Vector3(0.54, 0.10, 1.96), Vector3(sx_s, 2.12, 19.6), stripe_red if (si % 2 == 0) else stripe_cream, true, Vector3(8.0, 0.0, 0.0))
		add_child(HD2DEnvironment.build_3d_supply_crates(Vector3(13.2, 0.0, 19.8), 14.0))
		# Oreburgh / Pewter Fossil Museum Forecourt Pedestals flanking Excavation Guildhouse & Apricorn Smithy Lanterns!
		var mus_plinth := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#8C7A64"), Vector3(1.4, 1.4, 1.0), 0.86, true)
		for mp_x in [6.4, 12.6]:
			HD2DEnvironment.add_box(self, Vector3(0.72, 0.88, 0.72), Vector3(mp_x, 0.44, 25.4), mus_plinth, true)
			add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(mp_x, 0.88, 25.4), 0.34, true))
		add_child(HD2DEnvironment.build_carved_stone_lantern(Vector3(35.2, 0.0, 15.2), 0.94, false))
		add_child(HD2DEnvironment.build_carved_stone_lantern(Vector3(41.2, 0.0, 15.2), 0.94, false))
		for orock in [Vector3(19.2, 0.0, 22.1), Vector3(24.8, 0.0, 22.1), Vector3(19.2, 0.0, 25.8), Vector3(24.8, 0.0, 25.8)]:
			add_child(HD2DEnvironment.build_mossy_basalt_boulder(orock, 0.78, int(orock.x) % 4))
		for obp in [
			Vector3(5.6, 0.0, 8.6), Vector3(38.6, 0.0, 8.2),
			Vector3(6.2, 0.0, 28.0), Vector3(39.2, 0.0, 28.0),
		]:
			add_child(HD2DEnvironment.build_hex_basalt_cluster(obp, 0.94, true))
			HD2DEnvironment.add_ground_shadow_decal(self, Vector3(obp.x, 0.018, obp.z + 0.25), Vector2(2.6, 1.8), 0.48)
		for rim_sh_x: float in [6.0, 14.0, 30.0, 38.0]:
			HD2DEnvironment.add_ground_shadow_decal(self, Vector3(rim_sh_x, 0.016, 2.4), Vector2(7.6, 3.2), 0.36)
		for ofl in [Vector3(16.4, 0.0, 14.8), Vector3(28.6, 0.0, 14.8), Vector3(31.4, 0.0, 25.8)]:
			add_child(HD2DEnvironment.build_flower_bed(ofl, Vector2(2.0, 1.0)))
		# Phase 3 Classic Pokémon Town Plaza Flow for Ochre Town:
		# Curbed central town garden planters aligned strictly inside clear road islands (zero lamppost overlap!),
		# warm carved sandstone lanterns framing Warden Monty's Trial Hall avenue, & timber garden picket edging!
		var curb_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#B69E7C"), Vector3(2.4, 1.0, 1.0), 0.88, true)
		for g_center: Vector3 in [Vector3(15.2, 0.0, 15.4), Vector3(21.4, 0.0, 14.4)]:
			HD2DEnvironment.add_box(self, Vector3(1.88, 0.16, 0.14), g_center + Vector3(0.0, 0.08, -0.62), curb_stone, true)
			HD2DEnvironment.add_box(self, Vector3(1.88, 0.16, 0.14), g_center + Vector3(0.0, 0.08, 0.62), curb_stone, true)
			HD2DEnvironment.add_box(self, Vector3(0.14, 0.16, 1.32), g_center + Vector3(-0.90, 0.08, 0.0), curb_stone, true)
			HD2DEnvironment.add_box(self, Vector3(0.14, 0.16, 1.32), g_center + Vector3(0.90, 0.08, 0.0), curb_stone, true)
			add_child(HD2DEnvironment.build_flower_bed(g_center, Vector2(1.62, 0.96)))
		# Warm carved sandstone lanterns & wooden picket garden rail framing the Warden Hall & Amber Spine Pass avenue!
		for av_lt in [Vector3(17.8, 0.0, 11.8), Vector3(24.2, 0.0, 11.8), Vector3(14.6, 0.0, 18.2), Vector3(26.8, 0.0, 18.4)]:
			add_child(HD2DEnvironment.build_carved_stone_lantern(av_lt, 0.88, false))
		for ob_fx in [13.2, 26.8]:
			add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(ob_fx, 0.0, 13.0), 1.55))
		add_child(HD2DEnvironment.build_3d_potted_fern(Vector3(18.5, 0.0, 12.2), 0.72))
		add_child(HD2DEnvironment.build_3d_potted_fern(Vector3(23.5, 0.0, 12.2), 0.72))
		var ob_trees := get_playable_decorative_trees("ochrebasin")
		for oti in range(ob_trees.size()):
			var otd: Dictionary = ob_trees[oti]
			_spawn_tracked_tree(str(otd["style"]), otd["pos"] as Vector3, float(otd["scale"]), 620 + oti)
		var ob_shaft := HD2DEnvironment.build_volumetric_light_shaft(Vector3(22.0, 5.4, 18.0), 3.0, 7.2, Vector3(12.0, -24.0, -26.0), Color(1.0, 0.90, 0.72), 0.12)
		add_child(ob_shaft)
		_volumetric_godrays.append(ob_shaft)

	elif zone_ref.zone_id == "fernhollow":
		# Twin-Bank River Crossing Village Setpieces + Meadow Ground Detail Scatter:
		#  - Raised timber handrail balustrades & warm stone bridge lanterns on BOTH river footbridges
		#  - Iconic Giant Mossy Stone & Timber River Arch spanning the emerald river at center (24.5, 14.0)!
		_build_fernhollow_ground_details()
		var br_post := HD2DEnvironment.make_interior_wood_mat(Color("#4E3019"), Vector3.ONE)
		var br_rail := HD2DEnvironment.make_interior_wood_mat(Color("#7C5028"), Vector3.ONE)
		for br_cx: float in [14.5, 33.5]:
			for side_x: float in [-1.52, 1.52]:
				for rz_p: float in [11.6, 13.6, 15.6]:
					HD2DEnvironment.add_box(self, Vector3(0.18, 0.66, 0.18), Vector3(br_cx + side_x, 0.44, rz_p), br_post)
				HD2DEnvironment.add_box(self, Vector3(0.10, 0.10, 4.2), Vector3(br_cx + side_x, 0.68, 13.6), br_rail)
			add_child(HD2DEnvironment.build_carved_stone_lantern(Vector3(br_cx - 1.9, 0.0, 16.4), 0.90, false))
			add_child(HD2DEnvironment.build_carved_stone_lantern(Vector3(br_cx + 1.9, 0.0, 16.4), 0.90, false))
		# Central Mossy River Stone-and-Timber Arch framing the shimmering emerald stream between both bridges!
		add_child(HD2DEnvironment.build_ruined_column(Vector3(21.4, 0.0, 12.2), 3.2, false))
		add_child(HD2DEnvironment.build_ruined_column(Vector3(27.6, 0.0, 12.2), 3.2, false))
		var arch_beam_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#6B7658"), Vector3(3.0, 1.0, 1.0), 0.88, true)
		HD2DEnvironment.add_box(self, Vector3(7.0, 0.48, 0.86), Vector3(24.5, 3.15, 12.2), arch_beam_m)
		for fp_fh in [Vector3(19.6, 0.0, 12.2), Vector3(29.4, 0.0, 12.2), Vector3(19.2, 0.0, 16.4), Vector3(29.8, 0.0, 16.4)]:
			add_child(HD2DEnvironment.build_3d_fern_or_tree(fp_fh, false, 1.18))
		# Cerulean / Ecruteak-Style Scenic Riverside Viewing Gazebo on the North Bank (29.8, 9.5)!
		var gz_c := Vector3(29.8, 0.0, 9.5)
		var gz_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#7C8470"), Vector3(2.0, 1.0, 1.0), 0.88, true)
		var gz_roof := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#3E6B48"), Vector3(2.0, 1.0, 1.0), 0.82, true)
		_add_pixel_cylinder(gz_c + Vector3(0.0, 0.14, 0.0), 1.65, 1.85, 0.28, gz_stone, 8)
		for gpx in [-1.05, 1.05]:
			for gpz in [-1.05, 1.05]:
				HD2DEnvironment.add_box(self, Vector3(0.20, 2.25, 0.20), gz_c + Vector3(gpx, 1.28, gpz), br_post, true)
		_add_pixel_cylinder(gz_c + Vector3(0.0, 2.82, 0.0), 0.24, 2.05, 1.05, gz_roof, 8)
		add_child(HD2DEnvironment.build_carved_stone_lantern(gz_c + Vector3(0.0, 0.28, 0.0), 0.78, true))
		var fh_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(24.5, 6.0, 14.5), 3.2, 7.6, Vector3(12.0, -24.0, -26.0), Color(0.92, 1.0, 0.78), 0.12)
		add_child(fh_sh)
		_volumetric_godrays.append(fh_sh)
	elif zone_ref.zone_id == "tideglass_cove":
		_build_tideglass_cove_setpieces()
	elif zone_ref.zone_id == "cycad_spire":
		_build_cycad_spire_setpieces()
	elif zone_ref.zone_id == "rimwatch_camp":
		_build_rimwatch_camp_setpieces()
	elif zone_ref.zone_id == "sparkcrag_city":
		_build_sparkcrag_city_metropolis_setpieces()
	elif zone_ref.zone_id == "amberlink_hub":
		_build_amberlink_hub_metropolis_setpieces()
	else:
		_build_extended_biome_hd2d_setpieces()


func _build_route1_gate_overhaul() -> void:
	## Complete Octopath Traveler x Pokemon HD-2D Overhaul of the Ancient Triassic Route 1 Gate:
	##   1. NorthGateArch (Route1Archway): weathered varied basalt masonry, ivy & drooping vines,
	##      carved bronze spiral medallions, raised faceted Amber Crest (#FFB347 light), perched PterosaurAmbientNode.
	##   2. StoneLanternLeft & StoneLanternRight (#FFE082 shadow-casting OmniLight3D + rising ember GPUParticles3D).
	##   3. Cobblestone -> Stepped Archway -> Dithered Winding Dirt-and-Stone Trail entering Route 1 (zero tile seams).
	##   4. Organic ground patches, Triassic ferns, yellow/orange wildflowers, left rustic split-rail fence,
	##      hanging cliff roots/vines, sunlit Route 1 canyon vista through arch, and GateAtmosphere sunbeams/motes.
	const ARCH_DIR := "res://assets/props/hd2d_architecture/"

	# 1. Ancient Triassic Stone Archway (NorthGateArch / Route1Archway)
	var gate_ps: PackedScene = ResourceLoader.load("res://scenes/props/NorthGateArch.tscn") as PackedScene if ResourceLoader.exists("res://scenes/props/NorthGateArch.tscn") else null
	north_gate_arch = gate_ps.instantiate() as NorthGateArch if gate_ps != null else NorthGateArch.new()
	north_gate_arch.name = "NorthGateArch"
	north_gate_arch.position = Vector3(11.0, 0.0, 4.8)
	north_gate_arch.arch_height_m = 4.38
	add_child(north_gate_arch)

	# 2. Twin Glowing Carved Stone Lanterns flanking the approach path (with shadows & firefly/ember GPUParticles3D!)
	var lantern_l := HD2DEnvironment.build_carved_stone_lantern(Vector3(8.15, 0.0, 6.3), 1.04, true)
	lantern_l.name = "StoneLanternLeft"
	add_child(lantern_l)
	var lantern_r := HD2DEnvironment.build_carved_stone_lantern(Vector3(13.85, 0.0, 6.3), 1.04, true)
	lantern_r.name = "StoneLanternRight"
	add_child(lantern_r)

	# Flanking mossy basalt boulders & weathered cliff-edge rocks
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(6.2, 0.0, 5.1), 1.16, 0))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(16.4, 0.0, 5.2), 1.18, 1))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(5.3, 0.0, 6.4), 0.80, 3))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(17.4, 0.0, 6.5), 0.78, 2))

	# 3. Cobblestone-to-Winding-Dirt Trail Continuity (zero harsh rectangular cutoff behind arch!)
	var trail_root := Node3D.new()
	trail_root.name = "Route1VistaThroughArch"
	add_child(trail_root)

	var trail_tex := HD2DEnvironment.load_pixel_tex(ARCH_DIR + "route1_gate_winding_trail.png")
	if trail_tex != null:
		var trail_mi := MeshInstance3D.new()
		trail_mi.name = "Route1WindingTrail"
		var tpm := PlaneMesh.new()
		tpm.size = Vector2(6.4, 13.8)
		trail_mi.mesh = tpm
		trail_mi.position = Vector3(11.0, 0.064, -1.55)
		var tmat := StandardMaterial3D.new()
		tmat.albedo_texture = trail_tex
		tmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmat.roughness = 0.94
		tmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		tmat.render_priority = 1
		trail_mi.material_override = tmat
		trail_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		trail_root.add_child(trail_mi)

	# Scattered weathered stepping flagstones easing the cobblestone -> stone steps -> archway transition
	for step_stone in [
		[Vector3(9.45, 0.068, 5.55), 0.88, false],
		[Vector3(12.55, 0.068, 5.45), 0.84, true],
		[Vector3(9.55, 0.068, 7.25), 0.78, true],
		[Vector3(12.35, 0.068, 7.15), 0.76, false],
		[Vector3(10.35, 0.068, 3.15), 0.82, false],
		[Vector3(11.65, 0.068, 1.45), 0.86, true],
		[Vector3(10.70, 0.068, -1.25), 0.82, false],
	]:
		trail_root.add_child(HD2DEnvironment.build_mossy_stepping_stone(step_stone[0] as Vector3, float(step_stone[1]), bool(step_stone[2]), false))

	# 4. Multi-Tonal Mossy Ground Patches, Fallen Twigs & Pebbles (breaks up flat green lawn around gate & vista!)
	var moss_patch_tex := HD2DEnvironment.load_pixel_tex(ARCH_DIR + "gate_mossy_ground_patch.png")
	if moss_patch_tex != null:
		var mmat := StandardMaterial3D.new()
		mmat.albedo_texture = moss_patch_tex
		mmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mmat.roughness = 0.96
		mmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mmat.render_priority = 0
		var patch_specs: Array[Array] = [
			[Vector3(7.2, 0.022, 7.8), 3.4, 15.0],
			[Vector3(14.8, 0.022, 7.4), 3.2, 110.0],
			[Vector3(6.8, 0.022, 10.6), 3.6, 205.0],
			[Vector3(14.2, 0.022, 10.4), 3.4, 290.0],
			[Vector3(8.4, 0.022, 2.2), 3.2, 48.0],
			[Vector3(13.6, 0.022, 2.0), 3.2, 162.0],
			[Vector3(9.4, 0.022, -2.6), 3.8, 84.0],
			[Vector3(12.8, 0.022, -3.2), 3.6, 232.0],
			[Vector3(11.0, 0.022, -5.8), 4.4, 30.0],
		]
		for ps in patch_specs:
			var pmi := MeshInstance3D.new()
			var ppm := PlaneMesh.new()
			var psz: float = float(ps[1])
			ppm.size = Vector2(psz, psz)
			pmi.mesh = ppm
			pmi.position = ps[0] as Vector3
			pmi.rotation_degrees = Vector3(0.0, float(ps[2]), 0.0)
			pmi.material_override = mmat
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			trail_root.add_child(pmi)

	# 5. Dense Natural Vegetation Layering: Triassic Ferns & Yellow/Orange Wildflowers
	var fern_tex := HD2DEnvironment.load_pixel_tex(ARCH_DIR + "gate_triassic_fern.png")
	var flower_tex := HD2DEnvironment.load_pixel_tex(ARCH_DIR + "gate_wildflower_cluster.png")
	if fern_tex != null:
		var fern_spots: Array[Array] = [
			# Foreground left & right approach
			[Vector3(6.8, 0.0, 7.2), 0.82, false],
			[Vector3(8.5, 0.0, 7.9), 0.72, true],
			[Vector3(6.3, 0.0, 9.6), 0.86, false],
			[Vector3(8.8, 0.0, 9.8), 0.68, true],
			[Vector3(14.6, 0.0, 6.8), 0.78, false],
			[Vector3(13.8, 0.0, 8.6), 0.76, true],
			[Vector3(15.4, 0.0, 8.2), 0.84, false],
			[Vector3(13.3, 0.0, 9.9), 0.70, false],
			# Through the arch flanking the sunlit Route 1 trail
			[Vector3(8.4, 0.0, 3.1), 0.88, false],
			[Vector3(13.6, 0.0, 3.0), 0.86, true],
			[Vector3(8.6, 0.0, 0.8), 0.92, true],
			[Vector3(13.5, 0.0, 0.6), 0.90, false],
			[Vector3(8.9, 0.0, -2.0), 0.96, false],
			[Vector3(13.1, 0.0, -2.2), 0.94, true],
			[Vector3(9.3, 0.0, -4.8), 0.92, true],
			[Vector3(12.7, 0.0, -5.0), 0.90, false],
		]
		for fs in fern_spots:
			trail_root.add_child(HD2DEnvironment.make_cutout_sprite(
				fern_tex, float(fs[1]), fs[0] as Vector3, bool(fs[2]), true, true, 0.45
			))

	if flower_tex != null:
		var flower_spots: Array[Array] = [
			# Warm golden-yellow & sunset-orange wildflowers around foreground, fence, lanterns & Route 1 sign
			[Vector3(7.4, 0.0, 6.9), 0.56, false],
			[Vector3(8.8, 0.0, 8.5), 0.52, true],
			[Vector3(7.1, 0.0, 9.4), 0.58, false],
			[Vector3(13.4, 0.0, 7.2), 0.54, true],
			[Vector3(12.3, 0.0, 8.4), 0.52, false],
			[Vector3(13.7, 0.0, 9.2), 0.56, true],
			[Vector3(14.5, 0.0, 8.0), 0.54, false],
			# Sunlit Route 1 clearing wildflowers visible through the arch
			[Vector3(8.8, 0.0, 2.3), 0.58, false],
			[Vector3(13.1, 0.0, 2.1), 0.56, true],
			[Vector3(9.1, 0.0, -0.8), 0.60, true],
			[Vector3(12.9, 0.0, -1.2), 0.58, false],
			[Vector3(9.6, 0.0, -3.6), 0.60, false],
		]
		for fls in flower_spots:
			trail_root.add_child(HD2DEnvironment.make_cutout_sprite(
				flower_tex, float(fls[1]), fls[0] as Vector3, bool(fls[2]), true, true, 0.45
			))

	# 6. Left Foreground Rustic Split-Rail Wooden Fence bordering the left grassy hillside
	var rail_tex := HD2DEnvironment.load_pixel_tex(ARCH_DIR + "gate_split_rail_fence.png")
	if rail_tex != null:
		var deep_sh := HD2DEnvironment.load_pixel_tex("res://assets/props/starter_contact_shadow.png")
		var fence_specs: Array[Array] = [
			["SplitRailFenceLeft_0", Vector3(6.65, 0.0, 8.25), -14.0, 0.88],
			["SplitRailFenceLeft_1", Vector3(8.18, 0.0, 8.72), -8.0, 0.86],
		]
		for fsp in fence_specs:
			var f_root := Node3D.new()
			f_root.name = str(fsp[0])
			f_root.position = fsp[1] as Vector3
			f_root.rotation_degrees = Vector3(0.0, float(fsp[2]), 0.0)
			var f_sp := HD2DEnvironment.make_cutout_sprite(rail_tex, float(fsp[3]), Vector3.ZERO, false, false, true, 0.46)
			f_sp.name = "SplitRailSprite"
			f_root.add_child(f_sp)
			var fsh := HD2DEnvironment.add_ground_shadow_decal(f_root, Vector3(0.0, 0.0, 0.08), Vector2(1.95, 0.52), 0.60)
			if deep_sh != null and fsh.material_override is StandardMaterial3D:
				(fsh.material_override as StandardMaterial3D).albedo_texture = deep_sh
				(fsh.material_override as StandardMaterial3D).render_priority = 2
			trail_root.add_child(f_root)

	# 7. Hanging Cliff Roots & Leafy Ivy Drapes cascading down the flanking north rocky bluffs
	var cliff_vine_tex := HD2DEnvironment.load_pixel_tex(ARCH_DIR + "gate_cliff_roots_vines.png")
	if cliff_vine_tex != null:
		for cv_spec in [
			[Vector3(6.6, 0.85, 1.48), 2.15, false],
			[Vector3(7.65, 0.92, 1.50), 2.05, true],
			[Vector3(14.35, 0.92, 1.50), 2.05, false],
			[Vector3(15.5, 0.88, 1.48), 2.20, true],
		]:
			var cv := HD2DEnvironment.make_cutout_sprite(
				cliff_vine_tex, float(cv_spec[1]), cv_spec[0] as Vector3, bool(cv_spec[2]), false, true, 0.48
			)
			trail_root.add_child(cv)

	# 8. Rich Sunlit Continuation of Route 1 Visible Through the Arch (cycad palms, conifers, swaying grass & depth haze!)
	var vista_trees: Array[Array] = [
		["cycad_palm", Vector3(8.0, 0.0, 0.15), 1.06, 941],
		["cycad_palm", Vector3(14.0, 0.0, -0.25), 1.08, 942],
		["triassic_broadleaf", Vector3(7.5, 0.0, -3.4), 1.14, 943],
		["cycad_palm", Vector3(13.7, 0.0, -3.9), 1.12, 944],
		["cycad_palm", Vector3(9.4, 0.0, -6.8), 1.06, 945],
		["triassic_pine", Vector3(12.9, 0.0, -7.0), 1.12, 946],
	]
	for vt in vista_trees:
		var vtr := HD2DTree.spawn_tree(str(vt[0]), vt[1] as Vector3, float(vt[2]), int(vt[3]), Color(0.98, 1.0, 0.92), false)
		trail_root.add_child(vtr)
		for sm in vtr.get_fade_materials():
			_fg_fade_mats.append(sm)

	# Subtle warm golden sunlit clearing dapple & atmospheric depth haze through the far canyon opening!
	var haze_mi := MeshInstance3D.new()
	haze_mi.name = "Route1ArchDepthHaze"
	var hqm := QuadMesh.new()
	hqm.size = Vector2(10.5, 5.8)
	haze_mi.mesh = hqm
	haze_mi.position = Vector3(11.0, 2.5, -8.35)
	var hmat := StandardMaterial3D.new()
	var hgrad := Gradient.new()
	hgrad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	hgrad.colors = PackedColorArray([
		Color(1.0, 0.95, 0.80, 0.24),
		Color(1.0, 0.94, 0.78, 0.12),
		Color(1.0, 0.94, 0.78, 0.0),
	])
	var htex := GradientTexture2D.new()
	htex.gradient = hgrad
	htex.width = 16
	htex.height = 64
	htex.fill = GradientTexture2D.FILL_LINEAR
	htex.fill_from = Vector2(0.5, 1.0)
	htex.fill_to = Vector2(0.5, 0.0)
	hmat.albedo_texture = htex
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	haze_mi.material_override = hmat
	haze_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail_root.add_child(haze_mi)

	# 9. GateAtmosphere: Warm Morning Sunbeams (#FFF2D1) & Floating Golden Pollen / Amber Dust Motes!
	gate_atmosphere = Node3D.new()
	gate_atmosphere.name = "GateAtmosphere"
	gate_atmosphere.position = Vector3(11.0, 0.0, 4.8)
	add_child(gate_atmosphere)

	var sunbeam_col := Color(1.0, 0.949, 0.820) # #FFF2D1
	for sb_spec in [
		[Vector3(-2.6, 5.2, 1.6), 2.1, 7.6, Vector3(14.0, -20.0, -28.0), 0.085],
		[Vector3(0.4, 5.6, -0.4), 2.5, 8.2, Vector3(12.0, -22.0, -26.0), 0.095],
		[Vector3(3.1, 5.0, 2.2), 1.9, 7.0, Vector3(14.0, -18.0, -26.0), 0.075],
	]:
		var shaft := HD2DEnvironment.build_volumetric_light_shaft(
			sb_spec[0] as Vector3, float(sb_spec[1]), float(sb_spec[2]),
			sb_spec[3] as Vector3, sunbeam_col, float(sb_spec[4])
		)
		gate_atmosphere.add_child(shaft)
		_volumetric_godrays.append(shaft)

	var gate_motes := GPUParticles3D.new()
	gate_motes.name = "GateSunbeamMotes"
	gate_motes.amount = 28
	gate_motes.lifetime = 4.6
	gate_motes.preprocess = 2.5
	gate_motes.position = Vector3(0.0, 2.1, 1.2)
	var m_pmat := ParticleProcessMaterial.new()
	m_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m_pmat.emission_box_extents = Vector3(4.8, 2.1, 4.4)
	m_pmat.direction = Vector3(0.45, 0.35, 0.12)
	m_pmat.spread = 35.0
	m_pmat.initial_velocity_min = 0.14
	m_pmat.initial_velocity_max = 0.36
	m_pmat.gravity = Vector3(0.04, 0.02, 0.0)
	m_pmat.scale_min = 0.60
	m_pmat.scale_max = 1.15
	var mg := Gradient.new()
	mg.offsets = PackedFloat32Array([0.0, 0.25, 0.78, 1.0])
	mg.colors = PackedColorArray([
		Color(1.0, 0.94, 0.68, 0.0),
		Color(1.0, 0.92, 0.62, 0.84),
		Color(1.0, 0.82, 0.42, 0.68),
		Color(1.0, 0.74, 0.30, 0.0),
	])
	var mgtex := GradientTexture1D.new()
	mgtex.gradient = mg
	m_pmat.color_ramp = mgtex
	gate_motes.process_material = m_pmat

	var mqm := QuadMesh.new()
	mqm.size = Vector2(0.068, 0.068)
	var mqmat := StandardMaterial3D.new()
	mqmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mqmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mqmat.vertex_color_use_as_albedo = true
	mqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mqmat.emission_enabled = true
	mqmat.emission = Color(1.0, 0.90, 0.56)
	mqmat.emission_energy_multiplier = 1.25
	mqm.material = mqmat
	gate_motes.draw_pass_1 = mqm
	gate_atmosphere.add_child(gate_motes)

	# Tune Basalt Haven morning directional sun (#FFF2D1) angled from upper-left for warm dithered shadows!
	if is_instance_valid(_sun_light):
		_sun_light.light_color = sunbeam_col
		_sun_light.rotation_degrees = Vector3(-38.0, -40.0, 0.0)


static func get_playable_decorative_trees(zone_id: String) -> Array[Dictionary]:
	## Single source of truth for playable-bounds decorative trees in Basalt Haven & Route 1.
	## Shared by HD2DOverworldStage, OverworldZone2D (PropColliders), and BootValidator spacing checks!
	## Every tree is guaranteed >= 2.5m from all other playable trees and >= 3.5m from all foraging alcoves.
	match zone_id:
		"basalt_haven":
			return [
				{ "style": "cycad_palm", "pos": Vector3(3.4, 0.0, 5.4), "scale": 1.04 },
				{ "style": "triassic_broadleaf", "pos": Vector3(15.75, 0.0, 8.75), "scale": 0.96 },
				{ "style": "triassic_pine", "pos": Vector3(26.3, 0.0, 7.2), "scale": 1.00 },
				{ "style": "cycad_palm", "pos": Vector3(5.6, 0.0, 19.9), "scale": 1.06 },
				{ "style": "triassic_broadleaf", "pos": Vector3(28.5, 0.0, 28.2), "scale": 1.02 },
				{ "style": "cycad_palm", "pos": Vector3(4.2, 0.0, 26.8), "scale": 1.05 },
				{ "style": "triassic_pine", "pos": Vector3(39.2, 0.0, 25.4), "scale": 1.00 },
			]
		"route_1":
			return [
				{ "style": "triassic_pine", "pos": Vector3(11.6, 0.0, 29.8), "scale": 1.12 },
				{ "style": "cycad_palm", "pos": Vector3(30.4, 0.0, 22.2), "scale": 1.15 },
				{ "style": "triassic_broadleaf", "pos": Vector3(10.8, 0.0, 15.6), "scale": 1.10 },
				{ "style": "cycad_palm", "pos": Vector3(36.0, 0.0, 6.4), "scale": 1.15 },
				{ "style": "cycad_palm", "pos": Vector3(16.8, 0.0, 31.6), "scale": 1.12 },
				{ "style": "triassic_pine", "pos": Vector3(32.2, 0.0, 17.8), "scale": 1.12 },
			]
		"ochrebasin":
			return [
				{ "style": "cycad_palm", "pos": Vector3(5.6, 0.0, 13.5), "scale": 1.06 },
				{ "style": "triassic_broadleaf", "pos": Vector3(39.8, 0.0, 7.2), "scale": 1.04 },
				{ "style": "triassic_pine", "pos": Vector3(6.2, 0.0, 24.0), "scale": 1.04 },
				{ "style": "cycad_palm", "pos": Vector3(37.8, 0.0, 24.0), "scale": 1.06 },
			]
	return []


static func get_zone_clearance_obstacles(zone_id: String) -> Dictionary:
	## Obstacle footprints (in world meters, XZ Rect2) used by BootValidator to verify >= 3.5m foraging clearances!
	match zone_id:
		"basalt_haven":
			return {
				"playable_bounds": Rect2(2.0, 2.0, 40.0, 27.8),
				"buildings": [
					Rect2(19.0, 10.15, 6.0, 4.2),    # ValenciusLab main body
					Rect2(24.75, 8.75, 2.65, 3.25),  # Lab East Greenhouse wing
					Rect2(3.0, 6.75, 4.5, 3.125),    # NeighborCottageNW (Mira's Cottage)
					Rect2(30.25, 11.375, 4.5, 3.125),# NeighborCottageNE (Elder Marlo's House)
					Rect2(36.75, 10.125, 4.5, 3.125),# CoveViewCottage
					Rect2(36.75, 17.25, 4.5, 3.125), # CartographerCottageE
					Rect2(17.5, 23.0, 4.5, 3.125),   # VillageGreenCottage (Baker Bramble's House)
					Rect2(8.6, 22.85, 4.8, 3.8),     # PlayerHouse
					Rect2(31.6, 24.225, 4.8, 3.8),   # RivalVexHouse
				],
				"fences": [
					Rect2(28.0, 5.85, 12.3, 0.45),  # North-East Overlook Railings
					Rect2(6.0, 26.85, 3.4, 0.50),   # South Garden Fence W1
					Rect2(13.6, 26.85, 1.6, 0.50),  # South Garden Fence W2
					Rect2(28.8, 26.85, 1.6, 0.50),  # South Garden Fence E1
					Rect2(35.4, 26.85, 3.4, 0.50),  # South Garden Fence E2
				],
				"water": [
					Rect2(3.95, 13.0, 5.1, 4.0),    # Western Spring Pond
					Rect2(27.5, 0.0, 14.5, 5.8),    # North-East Coastal Cove
				],
			}
		"route_1":
			return {
				"playable_bounds": Rect2(2.5, 2.5, 43.0, 31.0),
				"buildings": [
					Rect2(33.5, 28.0, 5.0, 4.0),    # FossilNurseryBuilding
				],
				"fences": [
					Rect2(20.375, 9.25, 1.65, 0.50),
					Rect2(25.975, 9.25, 1.65, 0.50),
					Rect2(20.375, 13.25, 1.65, 0.50),
					Rect2(25.975, 13.25, 1.65, 0.50),
					Rect2(20.375, 22.25, 1.65, 0.50),
					Rect2(25.975, 22.25, 1.65, 0.50),
					Rect2(20.375, 27.25, 1.65, 0.50),
					Rect2(25.975, 27.25, 1.65, 0.50),
				],
				"water": [
					Rect2(29.9, 26.8, 5.2, 3.4),    # Route 1 Marsh Pool
				],
			}
	return {}


func _build_berry_trees() -> void:
	## Mirrors every BerrySoilPatch / BerryTree in YSortEntities across all 5 Gen 3/4 growth stages
	## (Empty Loamy Soil -> Seed Mound -> Sprout -> Flowering Sapling -> Full Ripe Tree) with
	## TEXTURE_FILTER_NEAREST, shaded=true, cast_shadow=ON, damp soil tinting, water pour droplets,
	## escalating Gen 8 shake tremors, '!' warning cues, and Canopy Ambush creature drop VFX!
	_berry_tree_pairs.clear()
	var ysort := zone_ref.ysort_entities
	if ysort == null:
		return

	var t_idx := 0
	for ch in ysort.get_children():
		if not (ch is BerrySoilPatch):
			continue
		var bt := ch as BerrySoilPatch
		var pos3 := _map_2d(bt.position)

		# Dedicated pixel-art mossy foraging alcove clearing pad & tilled volcanic loam bed (ZERO CylinderMesh!)
		var pad_sp := Sprite3D.new()
		pad_sp.name = "ForagingAlcovePad_" + bt.name
		pad_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		pad_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		pad_sp.shaded = true
		pad_sp.double_sided = true
		pad_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad_sp.position = pos3 + Vector3(0.0, 0.042, 0.0)
		pad_sp.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		pad_sp.pixel_size = 2.35 / 48.0
		add_child(pad_sp)
		HD2DEnvironment.add_ground_shadow_decal(self, pos3 + Vector3(0.0, 0.022, 0.0), Vector2(1.45, 1.05), 0.36)

		# Crisp Pixel-Art Sprite3D reflecting all 5 Growth Stages (Empty Soil .. Full Ripe Tree)
		var sp := Sprite3D.new()
		sp.name = "HD2DBerryPlot_" + bt.name
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sp.shaded = true
		sp.double_sided = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.position = pos3 + Vector3(0.0, 0.032, 0.0)
		add_child(sp)
		_sync_berry_sprite_3d(sp, bt, pad_sp)

		var entry := {
			"tree2d": bt,
			"sprite3d": sp,
			"alcove_pad": pad_sp,
			"phase": float(t_idx) * 1.37,
			"shake_t": 0.0,
			"shake_amp": 1.0,
			"base_x": pos3.x,
		}
		_berry_tree_pairs.append(entry)

		var cap_sp := sp
		var cap_bt := bt
		var cap_pad := pad_sp
		var cap_entry := entry
		var cap_pos3 := pos3
		bt.plot_stage_changed.connect(func(_stg: int, _wet: bool) -> void:
			if is_instance_valid(cap_sp) and is_instance_valid(cap_bt):
				_sync_berry_sprite_3d(cap_sp, cap_bt, cap_pad)
		)
		bt.visual_state_changed.connect(func(_now_ripe: bool) -> void:
			if is_instance_valid(cap_sp) and is_instance_valid(cap_bt):
				_sync_berry_sprite_3d(cap_sp, cap_bt, cap_pad)
		)
		bt.plot_watered.connect(func(_pid: String) -> void:
			if is_instance_valid(cap_sp) and is_instance_valid(cap_bt):
				_sync_berry_sprite_3d(cap_sp, cap_bt, cap_pad)
				_spawn_3d_water_pour_vfx(cap_pos3 + Vector3(0.0, 1.15, 0.0))
		)
		bt.tree_shaken.connect(func(is_ripe_harvest: bool, intensity: float) -> void:
			cap_entry["shake_t"] = 0.45 if is_ripe_harvest else 0.22
			cap_entry["shake_amp"] = clampf(intensity, 0.8, 2.2)
			if is_ripe_harvest and is_instance_valid(cap_sp) and is_instance_valid(cap_bt):
				_spawn_3d_berry_burst(cap_sp.position + Vector3(0.0, 1.15, 0.0), cap_bt.get_berry_color())
		)
		bt.shake_warning_cue.connect(func(_pid: String, shake_n: int) -> void:
			if shake_n >= 3:
				_spawn_3d_tree_alert_bubble(cap_pos3 + Vector3(0.0, 2.35, 0.0))
		)
		bt.canopy_ambush_triggered.connect(func(_pid: String, ambush_sp: String, _pile: int) -> void:
			_spawn_3d_tree_alert_bubble(cap_pos3 + Vector3(0.0, 2.45, 0.0))
			_spawn_3d_canopy_ambush_drop(cap_pos3, ambush_sp)
		)
		t_idx += 1


func _attach_or_update_fg_fade_material(sp: Sprite3D, tex: Texture2D, sway_amp: float = 0.0, occlude_strength: float = 0.90) -> void:
	if not is_instance_valid(sp) or tex == null:
		return
	var sm := sp.material_override as ShaderMaterial
	if sm == null:
		if ResourceLoader.exists(HD2DTree.SWAY_SHADER_PATH):
			var sh := ResourceLoader.load(HD2DTree.SWAY_SHADER_PATH) as Shader
			if sh != null:
				sm = ShaderMaterial.new()
				sm.shader = sh
				sm.set_shader_parameter("tint_color", Color.WHITE)
				sm.set_shader_parameter("sway_speed", 1.55)
				sm.set_shader_parameter("sway_strength", sway_amp)
				sm.set_shader_parameter("phase_offset", sp.position.x * 0.4 + sp.position.z * 0.3)
				sm.set_shader_parameter("anchor_bottom", 1.0)
				sm.set_shader_parameter("occlude_fade_strength", occlude_strength)
				sp.material_override = sm
				_fg_fade_mats.append(sm)
	if sm != null:
		sm.set_shader_parameter("albedo_tex", tex)


func _sync_berry_sprite_3d(sp: Sprite3D, bt: BerrySoilPatch, pad_sp: Sprite3D) -> void:
	var tex := bt.get_current_stage_texture()
	sp.texture = tex
	var th := maxf(1.0, float(tex.get_height())) if tex != null else 40.0
	var stg := bt.get_plot_stage()
	var h_m: float = 1.98 if stg == GameState.BerryPlotStage.RIPE else (1.52 if stg == GameState.BerryPlotStage.SAPLING else (1.08 if stg == GameState.BerryPlotStage.SPROUT else (1.14 if stg == GameState.BerryPlotStage.EMPTY else 0.78)))
	sp.pixel_size = h_m / th
	sp.offset = Vector2(0.0, th * (0.36 if stg == GameState.BerryPlotStage.EMPTY else 0.45))
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if stg >= GameState.BerryPlotStage.SEED else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_attach_or_update_fg_fade_material(sp, tex, 0.025 if stg >= GameState.BerryPlotStage.SAPLING else 0.0, 0.90)
	if is_instance_valid(pad_sp):
		var wet := bt.is_plot_watered()
		var mulched := bt.is_plot_mulched()
		var mode := "wet_mulched" if (wet and mulched) else ("wet" if wet else ("mulched" if mulched else "dry"))
		pad_sp.texture = HD2DEnvironment.get_foraging_alcove_pad_tex(mode)
		pad_sp.pixel_size = (1.62 if stg == GameState.BerryPlotStage.EMPTY else 2.35) / 48.0


func _build_honey_trees() -> void:
	## Mirrors every Gen 4 Amber-Honey Tree (HoneyTree) with a crisp TEXTURE_FILTER_NEAREST Sprite3D,
	## dedicated Golden-Moss Foraging Alcove clearing pad, shaded=true, cast_shadow=ON, dripping golden amber
	## sap particles when Slathered, and 1.2s rhythmic sway + rustle particles + bobbing '!' cue when Attracted!
	_honey_tree_pairs.clear()
	var ysort := zone_ref.ysort_entities
	if ysort == null:
		return
	for ch in ysort.get_children():
		if not (ch is HoneyTree):
			continue
		var ht := ch as HoneyTree
		var pos3 := _map_2d(ht.position)
		# Dedicated Golden-Moss Foraging Alcove clearing pad ringing the Honey Tree trunk!
		var h_pad := Sprite3D.new()
		h_pad.name = "HoneyAlcovePad_" + ht.name
		h_pad.texture = HD2DEnvironment.get_foraging_alcove_pad_tex("honey_gold")
		h_pad.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		h_pad.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		h_pad.shaded = true
		h_pad.double_sided = true
		h_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		h_pad.position = pos3 + Vector3(0.0, 0.042, 0.0)
		h_pad.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		h_pad.pixel_size = 2.65 / 48.0
		add_child(h_pad)
		HD2DEnvironment.add_ground_shadow_decal(self, pos3 + Vector3(0.0, 0.022, 0.0), Vector2(1.9, 1.35), 0.44)

		var sp := Sprite3D.new()
		sp.name = "HD2DHoneyTree_" + ht.name
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		sp.shaded = true
		sp.double_sided = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.position = pos3 + Vector3(0.0, 0.032, 0.0)
		add_child(sp)

		# Subtle warm dripping amber-sap particles when Slathered or Attracted!
		var drips := CPUParticles3D.new()
		drips.position = pos3 + Vector3(0.0, 1.02, 0.18)
		drips.amount = 8
		drips.lifetime = 0.95
		drips.direction = Vector3(0.0, -1.0, 0.0)
		drips.spread = 22.0
		drips.gravity = Vector3(0.0, -3.2, 0.0)
		drips.initial_velocity_min = 0.2
		drips.initial_velocity_max = 0.6
		var dqm := QuadMesh.new()
		dqm.size = Vector2(0.11, 0.14)
		var dmat := StandardMaterial3D.new()
		dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		dmat.albedo_color = Color(1.0, 0.78, 0.18, 0.92)
		dmat.emission_enabled = true
		dmat.emission = Color(1.0, 0.72, 0.14)
		dmat.emission_energy_multiplier = 1.15
		dqm.material = dmat
		drips.mesh = dqm
		add_child(drips)

		# Subtle bobbing '!' cue when Attracted & player is nearby!
		var alert_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color(1.0, 0.68, 0.16))
		alert_cue.position = pos3 + Vector3(0.0, 2.92, 0.0)
		alert_cue.visible = false
		add_child(alert_cue)

		_sync_honey_tree_3d(sp, ht, drips, alert_cue)
		var entry := {
			"tree2d": ht,
			"sprite3d": sp,
			"drip_particles": drips,
			"alert_cue": alert_cue,
			"sway_t": 0.0,
			"base_x": pos3.x,
			"base_pos3": pos3,
		}
		_honey_tree_pairs.append(entry)

		var cap_sp := sp
		var cap_ht := ht
		var cap_dr := drips
		var cap_al := alert_cue
		var cap_en := entry
		var cap_p3 := pos3
		ht.honey_state_changed.connect(func(_tid: String, _nst: int) -> void:
			if is_instance_valid(cap_sp) and is_instance_valid(cap_ht):
				_sync_honey_tree_3d(cap_sp, cap_ht, cap_dr, cap_al)
		)
		ht.honey_slathered.connect(func(_tid: String, _bid: String) -> void:
			if is_instance_valid(cap_sp) and is_instance_valid(cap_ht):
				_sync_honey_tree_3d(cap_sp, cap_ht, cap_dr, cap_al)
				_spawn_3d_berry_burst(cap_p3 + Vector3(0.0, 1.15, 0.0), Color(1.0, 0.74, 0.18))
		)
		ht.honey_tree_swayed.connect(func(_tid: String) -> void:
			cap_en["sway_t"] = 0.42
			_spawn_3d_berry_burst(cap_p3 + Vector3(0.0, 2.0, 0.0), Color(0.92, 0.78, 0.24))
		)
		ht.honey_encounter_triggered.connect(func(_tid: String, sp_id: String, _tier: String) -> void:
			_spawn_3d_tree_alert_bubble(cap_p3 + Vector3(0.0, 3.05, 0.0))
			_spawn_3d_canopy_ambush_drop(cap_p3, sp_id)
		)


func _sync_honey_tree_3d(sp: Sprite3D, ht: HoneyTree, drips: CPUParticles3D, alert_cue: Sprite3D) -> void:
	var tex := ht.get_current_texture()
	sp.texture = tex
	var th := maxf(1.0, float(tex.get_height())) if tex != null else 52.0
	sp.pixel_size = 2.85 / th
	sp.offset = Vector2(0.0, th * 0.47)
	_attach_or_update_fg_fade_material(sp, tex, 0.02, 0.92)
	var st := ht.get_honey_state()
	if is_instance_valid(drips):
		drips.emitting = (st >= GameState.HoneyTreeState.SLATHERED)
	if is_instance_valid(alert_cue):
		alert_cue.visible = (st == GameState.HoneyTreeState.ATTRACTED)


func _spawn_3d_water_pour_vfx(world_pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = world_pos
	p.one_shot = true
	p.explosiveness = 0.45
	p.amount = 20
	p.lifetime = 0.52
	p.direction = Vector3(0.0, -1.0, 0.0)
	p.spread = 38.0
	p.gravity = Vector3(0.0, -8.5, 0.0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	var qm := QuadMesh.new()
	qm.size = Vector2(0.13, 0.17)
	var qmat := StandardMaterial3D.new()
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.albedo_color = Color(0.34, 0.86, 1.0, 0.92)
	qmat.emission_enabled = true
	qmat.emission = Color(0.24, 0.80, 1.0)
	qmat.emission_energy_multiplier = 0.85
	qm.material = qmat
	p.mesh = qm
	add_child(p)
	p.emitting = true
	if is_inside_tree() and get_tree() != null:
		get_tree().create_timer(p.lifetime + 0.15).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)


func _spawn_3d_tree_alert_bubble(world_pos: Vector3) -> void:
	var bub := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color(1.0, 0.28, 0.20))
	bub.position = world_pos
	add_child(bub)
	if is_inside_tree() and get_tree() != null:
		var tw := create_tween()
		tw.tween_property(bub, "position:y", world_pos.y + 0.26, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.55)
		tw.tween_callback(bub.queue_free)


func _spawn_3d_canopy_ambush_drop(tree_pos3: Vector3, species_id: String) -> void:
	var tex := BW2SpriteAtlas.get_species_texture(species_id)
	if tex == null:
		return
	var bb := HD2DSpriteBillboard.new()
	bb.name = "CanopyAmbushDrop_" + species_id
	bb.set_creature_texture(tex, 1.32, false, true, species_id)
	bb.position = tree_pos3 + Vector3(0.0, 2.35, 0.65)
	add_child(bb)
	if is_inside_tree():
		var tw := create_tween()
		tw.tween_property(bb, "position:y", 0.0, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.55)
		tw.tween_callback(bb.queue_free)


func _build_3d_benches() -> void:
	## Mirrors BenchInteractable nodes in non-Basalt Haven HD-2D zones (e.g. Route 1 trailside rest bench)
	## as crisp 3D wooden park benches. Basalt Haven already builds its 4 plaza/overlook benches 1:1.
	if zone_ref == null or zone_ref.ysort_entities == null:
		return
	for ch in zone_ref.ysort_entities.get_children():
		if not (ch is BenchInteractable):
			continue
		if zone_ref.zone_id == "basalt_haven" and not str(ch.name).begins_with("ClinicSeat_"):
			continue
		var bn := ch as BenchInteractable
		var pos3 := _map_2d(bn.position)
		var rot_deg: float = 0.0
		if bn.seat_facing.y < -0.5:
			rot_deg = 180.0
		elif bn.seat_facing.x > 0.5:
			rot_deg = 90.0
		elif bn.seat_facing.x < -0.5:
			rot_deg = -90.0
		add_child(HD2DEnvironment.build_3d_park_bench(pos3, rot_deg))


func _spawn_3d_berry_burst(world_pos: Vector3, berry_col: Color) -> void:
	var p := CPUParticles3D.new()
	p.position = world_pos
	p.one_shot = true
	p.explosiveness = 0.88
	p.amount = 14
	p.lifetime = 0.58
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 75.0
	p.gravity = Vector3(0.0, -7.5, 0.0)
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.2
	var qm := QuadMesh.new()
	qm.size = Vector2(0.18, 0.18)
	var qmat := StandardMaterial3D.new()
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.albedo_color = berry_col
	qmat.emission_enabled = true
	qmat.emission = berry_col
	qmat.emission_energy_multiplier = 0.9
	qm.material = qmat
	p.mesh = qm
	add_child(p)
	p.emitting = true
	if is_inside_tree() and get_tree() != null:
		get_tree().create_timer(p.lifetime + 0.15).timeout.connect(p.queue_free, CONNECT_ONE_SHOT)


func _build_tall_grass_fields() -> void:
	# Grounded Octopath earthy forest tall-grass tuft texture (muted emerald-sage with crisp dark outline!)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_out := Color(0.06, 0.12, 0.07, 1.0)
	var c_dark := Color(0.14, 0.28, 0.14, 1.0)
	var c_mid := Color(0.22, 0.42, 0.20, 1.0)
	var c_hi := Color(0.34, 0.56, 0.26, 1.0)
	var c_tip := Color(0.50, 0.68, 0.34, 1.0)
	var blades: Array[Array] = [
		[1, 15, 8, -1], [4, 15, 12, -1], [7, 15, 14, 0], [10, 15, 13, 0], [13, 15, 10, 1],
	]
	for b in blades:
		var bx: int = int(b[0])
		var by: int = int(b[1])
		var bh: int = int(b[2])
		var lean: int = int(b[3])
		for step in range(bh):
			var py: int = clampi(by - step, 0, 15)
			var px: int = clampi(bx + (lean if step >= bh / 2 else 0), 0, 15)
			var col := c_out if step == 0 else (c_dark if step < 3 else (c_mid if step < 7 else (c_hi if step < bh - 2 else c_tip)))
			img.set_pixel(px, py, col)
			if step < bh - 2 and px + 1 < 16:
				img.set_pixel(px + 1, py, c_dark if step < 4 else c_mid)
	var tuft_tex := ImageTexture.create_from_image(img)
	var sway_sh := load(HD2DEnvironment.FOLIAGE_SWAY_SHADER_PATH) as Shader
	_tall_grass_sway_mat = null
	if sway_sh != null:
		_tall_grass_sway_mat = ShaderMaterial.new()
		_tall_grass_sway_mat.shader = sway_sh
		_tall_grass_sway_mat.set_shader_parameter("albedo_tex", tuft_tex)
		_tall_grass_sway_mat.set_shader_parameter("tint_color", Color.WHITE)
		_tall_grass_sway_mat.set_shader_parameter("sun_tip_tint", Color(1.14, 1.16, 0.92))
		_tall_grass_sway_mat.set_shader_parameter("sway_speed", 2.05)
		_tall_grass_sway_mat.set_shader_parameter("sway_strength", 0.105)
		_tall_grass_sway_mat.set_shader_parameter("anchor_bottom", 1.0)
		_tall_grass_sway_mat.set_shader_parameter("billboard_y", 1.0)
		_tall_grass_sway_mat.set_shader_parameter("occlude_fade_strength", 0.0)
		_tall_grass_sway_mat.set_shader_parameter("brush_part_strength", 0.28)
		_fg_fade_mats.append(_tall_grass_sway_mat)

	var grass_quad := QuadMesh.new()
	grass_quad.size = Vector2(0.72, 0.70)
	grass_quad.center_offset = Vector3(0.0, 0.35, 0.0)

	_tall_grass_tufts.clear()
	_grass_zones_2d.clear()
	var ysort := zone_ref.ysort_entities
	if ysort == null:
		return
	for ch in ysort.get_children():
		if not (ch is HabitatEncounterZone):
			continue
		var hz := ch as HabitatEncounterZone
		var col := hz.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if col == null or not (col.shape is RectangleShape2D):
			continue
		var r2_size: Vector2 = (col.shape as RectangleShape2D).size
		var r2_center: Vector2 = hz.position + col.position
		_grass_zones_2d.append(Rect2(r2_center - r2_size * 0.5, r2_size))

		var sz: Vector2 = r2_size * PX_TO_M
		var center_3d := _map_2d(r2_center)
		var patch := MeshInstance3D.new()
		var patch_mesh := PlaneMesh.new()
		patch_mesh.size = sz
		var soil_mat := ShaderMaterial.new()
		soil_mat.shader = preload("res://shaders/epoch_understory.gdshader")
		soil_mat.set_shader_parameter("span", sz)
		patch.mesh = patch_mesh
		patch.position = center_3d + Vector3.UP * 0.0375
		patch.material_override = soil_mat
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(r2_center)
		var x0 := center_3d.x - sz.x * 0.47
		var z0 := center_3d.z - sz.y * 0.47
		var cols := maxi(4, int(sz.x / 0.72))
		var rows := maxi(4, int(sz.y / 0.72))
		for rz in range(rows):
			for cx in range(cols):
				var jx := rng.randf_range(-0.206, 0.206)
				var jz := rng.randf_range(-0.193, 0.193)
				var px := x0 + float(cx) * (sz.x * 0.94 / float(maxi(1, cols - 1))) + jx
				var pz := z0 + float(rz) * (sz.y * 0.94 / float(maxi(1, rows - 1))) + jz
				if _tall_grass_sway_mat != null:
					var gm := MeshInstance3D.new()
					gm.mesh = grass_quad
					gm.scale = Vector3(rng.randf_range(0.91, 1.32), rng.randf_range(0.75, 1.12), 1.0)
					gm.material_override = _tall_grass_sway_mat
					gm.position = Vector3(px, 0.02, pz)
					gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					add_child(gm)
				else:
					var sp := Sprite3D.new()
					sp.texture = tuft_tex
					sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
					sp.shaded = true
					sp.double_sided = true
					sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					sp.pixel_size = 0.044
					sp.offset = Vector2(0.0, 7.6)
					sp.position = Vector3(px, 0.02, pz)
					sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
					add_child(sp)
					_tall_grass_tufts.append({ "node": sp, "phase": float(cx * 3 + rz * 5) * 0.45 })


func _build_grass_rustle_particles() -> void:
	# Vibrant emerald leaf-burst CPUParticles3D triggered whenever the player walks through Tall Grass!
	_grass_leaf_burst = CPUParticles3D.new()
	_grass_leaf_burst.name = "TallGrassLeafBurst"
	_grass_leaf_burst.emitting = false
	_grass_leaf_burst.one_shot = true
	_grass_leaf_burst.explosiveness = 0.85
	_grass_leaf_burst.amount = 10
	_grass_leaf_burst.lifetime = 0.48
	_grass_leaf_burst.direction = Vector3(0.0, 1.0, 0.0)
	_grass_leaf_burst.spread = 65.0
	_grass_leaf_burst.gravity = Vector3(0.0, -6.0, 0.0)
	_grass_leaf_burst.initial_velocity_min = 1.4
	_grass_leaf_burst.initial_velocity_max = 2.6
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.12)
	var qmat := StandardMaterial3D.new()
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.albedo_color = Color(0.42, 0.94, 0.34)
	qmat.emission_enabled = true
	qmat.emission = Color(0.32, 0.88, 0.28)
	qmat.emission_energy_multiplier = 0.7
	qm.material = qmat
	_grass_leaf_burst.mesh = qm
	add_child(_grass_leaf_burst)


func _build_dynamic_actors() -> void:
	# 1. Shaded Sprite3D Player (strictly synced to active GameState / TrainerSettings avatar!)
	player_billboard = HD2DSpriteBillboard.new()
	player_billboard.name = "HD2DPlayer"
	var role := OverworldPlayer.resolve_active_player_role(false)
	player_billboard.set_character_role(role, 1.36)
	player_billboard.enable_occlusion_silhouette(true)
	player_billboard.set_meta("active_avatar_role", role)
	add_child(player_billboard)
	_player_bike_mode = false
	_build_bike_dust_particles()

	# Warm nighttime personal ambient lantern (+18% wider radius so player & follower stay crisp on dark cobblestones!)
	_player_lantern_light = OmniLight3D.new()
	_player_lantern_light.name = "PlayerAmbientLantern3D"
	_player_lantern_light.light_color = Color("#FFCB72")
	_player_lantern_light.light_energy = 0.0
	_player_lantern_light.omni_range = PLAYER_LANTERN_BASE_RANGE_M * PLAYER_LANTERN_RADIUS_BOOST
	_player_lantern_light.omni_attenuation = 1.28
	_player_lantern_light.position = Vector3(0.0, 1.08, 0.28)
	_player_lantern_light.visible = false
	player_billboard.add_child(_player_lantern_light)

	# 2. Shaded Sprite3D Follower Dinosaur (96x96 cutout with playful hop + Fire-type dusk/night tail glow!)
	follower_billboard = HD2DSpriteBillboard.new()
	follower_billboard.name = "HD2DFollower"
	add_child(follower_billboard)
	_attach_follower_fire_glow_3d()
	_sync_follower_texture()

	# 3. Shaded Sprite3D NPCs & Trainers with crisp Pokémon '!' Exclamation Popups
	_npc_pairs.clear()
	_route1_vex_pairs.clear()
	_birch_rescue_pairs.clear()
	_rival_walkup_pairs.clear()
	_chonk_pairs.clear()
	_chonk_roadblock_pairs.clear()
	var ysort := zone_ref.ysort_entities
	if ysort != null:
		var n_idx := 0
		for ch in ysort.get_children():
			if ch is OverworldTrainer:
				var tr := ch as OverworldTrainer
				var bb := HD2DSpriteBillboard.new()
				bb.name = "HD2DTrainer_" + tr.name
				bb.set_character_role(tr.get_resolved_archetype_id(), 1.36, Residents.identity(tr, zone_ref.zone_id))
				bb.position = _map_2d(tr.position)
				bb.set_facing_dir(tr.facing_dir)
				add_child(bb)

				# Iconic crisp Pokémon '!' exclamation popup floating above undefeated trainers!
				var excl := Label3D.new()
				excl.name = "TrainerExclBadge"
				excl.text = "!"
				excl.position = Vector3(0.0, 1.88, 0.0)
				excl.font_size = 42
				excl.pixel_size = 0.011
				excl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				excl.modulate = Color(1.0, 0.24, 0.20)
				excl.outline_modulate = Color(1.0, 0.98, 0.94)
				excl.outline_size = 12
				excl.no_depth_test = true
				excl.render_priority = 13
				bb.add_child(excl)

				_npc_pairs.append({
					"node2d": tr,
					"billboard": bb,
					"is_trainer": true,
					"excl_label": excl,
					"base_facing": tr.facing_dir,
					"glance_phase": float(n_idx) * 1.7,
				})
				n_idx += 1
			elif ch is DynamicLoreNPC:
				var lore := ch as DynamicLoreNPC
				if lore.prop_style == "npc":
					var bb := HD2DSpriteBillboard.new()
					bb.name = "HD2DNPC_" + lore.name
					var raw_hint := lore.character_role_hint.strip_edges().to_lower()
					var hint := raw_hint if (not raw_hint.is_empty() and BW2CharacterSprite.SHEET_BY_ROLE.has(raw_hint)) else lore.get_resolved_archetype_id()
					bb.set_character_role(hint, 1.36, Residents.identity(lore, zone_ref.zone_id))
					bb.position = _map_2d(lore.position)
					bb.visible = lore.visible
					add_child(bb)

					# Sleek HD-2D obsidian-and-amber AmbientBarkBubble (ONLY for NPCs with a valid DialogueDatabase bark; NEVER on signs/props!)
					var bark_bubble: AmbientBarkBubble = null
					if lore.allows_ambient_bark():
						bark_bubble = AmbientBarkBubble.new()
						bark_bubble.name = "AmbientBark_" + lore.name
						bark_bubble.configure(lore.get_effective_dialogue_id(), 1.82, float(n_idx) * 2.1)
						bb.add_child(bark_bubble)

					_npc_pairs.append({
						"node2d": lore,
						"billboard": bb,
						"is_trainer": false,
						"excl_label": null,
						"bark_bubble": bark_bubble,
						"base_facing": Vector2.DOWN,
						"glance_phase": float(n_idx) * 2.1,
					})
					n_idx += 1
			elif ch is TriCoreQuestNPC:
				var tcq := ch as TriCoreQuestNPC
				var tc_bb := HD2DSpriteBillboard.new()
				tc_bb.name = "HD2DTriCore_" + tcq.name
				var tc_role := "rival" if tcq.npc_role == "rival_vex_tricore" else "professor"
				if not tc_bb.set_character_role(tc_role, 1.42):
					tc_bb.set_character_role("scientist", 1.42)
				var tc3 := _map_2d(tcq.position)
				tc3.y = _get_ground_surface_y(tcq.position)
				tc_bb.position = tc3
				tc_bb.visible = tcq.visible
				tc_bb.set_facing_dir(Vector2.DOWN)
				add_child(tc_bb)
				_npc_pairs.append({
					"node2d": tcq,
					"billboard": tc_bb,
					"is_trainer": false,
					"excl_label": null,
					"bark_bubble": null,
					"base_facing": Vector2.DOWN,
					"glance_phase": float(n_idx) * 2.0,
				})
				n_idx += 1
			elif ch is FishingAnglerNPC:
				var ang := ch as FishingAnglerNPC
				var bb := HD2DSpriteBillboard.new()
				bb.name = "HD2DAngler_" + ang.name
				if not bb.set_character_role("reef_diver", 1.36, "angler:" + ang.angler_role):
					bb.set_character_role("trial_guide", 1.36)
				bb.position = _map_2d(ang.position)
				add_child(bb)

				# Subtle bobbing '?' rod-gift bubble above Angler until Old Paleo-Rod is obtained!
				var q_bubble := HD2DEnvironment.make_floating_glyph_bubble_3d("?", Color(1.0, 0.80, 0.24))
				q_bubble.position = Vector3(0.0, 1.84, 0.0)
				q_bubble.visible = ang.should_show_gift_cue()
				bb.add_child(q_bubble)

				var ang_bark: AmbientBarkBubble = null
				var ang_did := ang.get_effective_dialogue_id()
				if DialogueDatabase.allows_ambient_bark(ang_did):
					ang_bark = AmbientBarkBubble.new()
					ang_bark.name = "AmbientBark_" + ang.name
					ang_bark.configure(ang_did, 1.88, float(n_idx) * 1.9)
					bb.add_child(ang_bark)

				_npc_pairs.append({
					"node2d": ang,
					"billboard": bb,
					"is_trainer": false,
					"is_angler": true,
					"excl_label": null,
					"gift_cue": q_bubble,
					"bark_bubble": ang_bark,
					"base_facing": ang.facing_dir,
					"glance_phase": float(n_idx) * 1.9,
				})
				n_idx += 1
			elif ch is AmbientTownCreature:
				var crit := ch as AmbientTownCreature
				# Enforce building/roof spawn exclusion, ground elevation & follower uniqueness before creating the 3D billboard!
				crit.validate_and_relocate_spawn(zone_ref)
				crit.enforce_follower_uniqueness(zone_ref)
				var tex := BW2SpriteAtlas.get_species_texture(crit.species_id)
				if tex != null:
					var cbb := HD2DSpriteBillboard.new()
					cbb.name = "HD2DAmbientCritter_" + crit.name
					cbb.set_creature_texture(tex, crit.sprite_height_m, false, true, crit.species_id)
					if is_instance_valid(cbb.sprite):
						cbb.sprite.flip_h = crit.facing_flip_h
					var base_p3 := _map_2d(crit.position)
					base_p3.y = _get_ground_surface_y(crit.position)
					cbb.position = base_p3
					var sp_low := crit.species_id.strip_edges().to_lower()
					var is_hoverer := sp_low in ["microrapt", "cycadwing", "archaeopteryx", "aerodactyl", "pidgey", "starly"]
					if is_hoverer:
						# Slightly smaller, soft dark contact shadow directly beneath hovering winged dinos (e.g. Microrapt)
						cbb.set_contact_shadow_style(Vector2(0.84, 0.78), 0.80, 0.10)
					else:
						cbb.set_contact_shadow_style(Vector2(1.12, 0.90), 0.68, 0.0)
					add_child(cbb)
					_ambient_creature_pairs.append({
						"node2d": crit,
						"billboard": cbb,
						"base_pos": base_p3,
						"behavior": crit.behavior,
						"is_hoverer": is_hoverer,
						"phase": float(n_idx) * 1.35,
						"last_species": crit.species_id,
					})
					n_idx += 1
			elif ch is Route1SprocketAmbush:
				var amb := ch as Route1SprocketAmbush
				var amb_root := Node3D.new()
				amb_root.name = "HD2DSprocketAmbush_" + amb.name
				amb_root.position = _map_2d(amb.position)
				amb_root.visible = amb.is_ambush_visible()
				add_child(amb_root)

				# Stolen Society Loot Crate with peeking golden Amber-Drive Sprocket
				var crate_sp := Sprite3D.new()
				crate_sp.name = "SyndicateSprocketCrate3D"
				var ctex := HD2DEnvironment.load_pixel_tex("res://assets/props/syndicate_sprocket_crate.png")
				if ctex != null:
					crate_sp.texture = ctex
				crate_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				crate_sp.pixel_size = 0.022
				crate_sp.centered = true
				crate_sp.offset = Vector2(0.0, 24.0)
				crate_sp.shaded = true
				crate_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
				crate_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				crate_sp.position = Vector3(0.0, 0.02, -0.08)
				amb_root.add_child(crate_sp)

				var ga := HD2DSpriteBillboard.new()
				ga.name = "SyndicateGruntA"
				ga.set_character_role("grunt", 1.38, "ambush_a")
				ga.position = Vector3(-0.92, 0.0, 0.14)
				ga.set_facing_dir(Vector2.RIGHT)
				amb_root.add_child(ga)

				var gb := HD2DSpriteBillboard.new()
				gb.name = "SyndicateGruntB"
				gb.set_character_role("grunt", 1.38, "ambush_b")
				gb.position = Vector3(0.92, 0.0, 0.14)
				gb.set_facing_dir(Vector2.DOWN)
				amb_root.add_child(gb)

				var amb_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color(1.0, 0.42, 0.22))
				var amb_ind := NPCInteractionIndicator.wrap_indicator(amb_root, amb_cue, 1.92, 0.08, 5.0, float(n_idx))

				_sprocket_ambush_pairs.append({
					"node2d": amb,
					"root": amb_root,
					"grunt_a": ga,
					"grunt_b": gb,
					"alert_cue": amb_cue,
					"indicator": amb_ind,
				})
				n_idx += 1
			elif ch is Route1RivalVexEncounter:
				var vex_enc := ch as Route1RivalVexEncounter
				var vex_root := Node3D.new()
				vex_root.name = "HD2DRoute1RivalVex_" + vex_enc.name
				vex_root.position = _map_2d(vex_enc.position)
				vex_root.visible = vex_enc.is_encounter_active()
				add_child(vex_root)

				var vbb := HD2DSpriteBillboard.new()
				vbb.name = "Route1RivalVexBillboard"
				if not vbb.set_character_role("rival", 1.44):
					vbb.set_character_role("ace_trainer", 1.44)
				vbb.position = Vector3.ZERO
				vbb.set_facing_dir(Vector2.DOWN)
				vex_root.add_child(vbb)

				var v_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color("#FFB84D"))
				var v_ind := NPCInteractionIndicator.wrap_indicator(vex_root, v_cue, 1.94, 0.08, 5.5, float(n_idx))

				_route1_vex_pairs.append({
					"node2d": vex_enc,
					"root": vex_root,
					"billboard": vbb,
					"indicator": v_ind,
				})
				n_idx += 1
			elif ch is Route1BirchRescueEncounter:
				var birch_enc := ch as Route1BirchRescueEncounter
				var b_root := Node3D.new()
				b_root.name = "HD2DBirchRescue_" + birch_enc.name
				b_root.position = Vector3.ZERO
				b_root.visible = birch_enc.is_rescue_active()
				add_child(b_root)

				# Live 3D Prof. von Valencius billboard fleeing the agitated Velorix!
				var prof_bb := HD2DSpriteBillboard.new()
				prof_bb.name = "BirchRescueProfBillboard"
				if not prof_bb.set_character_role("professor", 1.42):
					prof_bb.set_character_role("scientist", 1.42)
				prof_bb.position = _map_2d(birch_enc.prof_2d_pos)
				prof_bb.set_facing_dir(birch_enc.prof_facing)
				b_root.add_child(prof_bb)

				# Live 3D chasing wild Velorix sprite (crisp TEXTURE_FILTER_NEAREST + soft shadow)
				var chaser_root := Node3D.new()
				chaser_root.name = "BirchRescueVelorix3D"
				chaser_root.position = _map_2d(birch_enc.chaser_2d_pos)
				b_root.add_child(chaser_root)

				HD2DEnvironment.add_ground_shadow_decal(chaser_root, Vector3(0.0, 0.015, 0.0), Vector2(1.05, 0.72), 0.44)

				var chaser_sp := Sprite3D.new()
				chaser_sp.name = "BirchRescueVelorixSprite3D"
				var vtex := BW2SpriteAtlas.get_species_texture(Route1BirchRescueEncounter.CHASER_SPECIES_ID)
				if vtex != null:
					chaser_sp.texture = vtex
					var vh := maxf(1.0, float(vtex.get_height()))
					chaser_sp.pixel_size = 1.08 / vh
					chaser_sp.offset = Vector2(0.0, vh * 0.5)
				chaser_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				chaser_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				chaser_sp.shaded = true
				chaser_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
				chaser_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				chaser_sp.position = Vector3(0.0, 0.02, 0.0)
				chaser_root.add_child(chaser_sp)

				var b_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color("#FF5244"))
				var b_ind := NPCInteractionIndicator.wrap_indicator(prof_bb, b_cue, 1.96, 0.09, 6.2, float(n_idx))

				_birch_rescue_pairs.append({
					"node2d": birch_enc,
					"root": b_root,
					"prof_bb": prof_bb,
					"chaser_root": chaser_root,
					"chaser_sp": chaser_sp,
					"indicator": b_ind,
				})
				n_idx += 1
			elif ch is RivalVexOverworldEncounter:
				var rv_enc := ch as RivalVexOverworldEncounter
				var rv_root := Node3D.new()
				rv_root.name = "HD2DRivalVexEncounter_" + rv_enc.name
				rv_root.position = _map_2d(rv_enc.actor_2d_pos)
				rv_root.visible = rv_enc.is_actor_visible()
				add_child(rv_root)

				var rv_bb := HD2DSpriteBillboard.new()
				rv_bb.name = "RivalVexWalkupBillboard"
				if not rv_bb.set_character_role("rival", 1.44):
					rv_bb.set_character_role("ace_trainer", 1.44)
				rv_bb.position = Vector3.ZERO
				rv_bb.set_facing_dir(rv_enc.actor_facing)
				rv_root.add_child(rv_bb)

				var rv_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color("#FFB84D"))
				var rv_ind := NPCInteractionIndicator.wrap_indicator(rv_root, rv_cue, 1.94, 0.08, 5.5, float(n_idx))

				_rival_walkup_pairs.append({
					"node2d": rv_enc,
					"root": rv_root,
					"billboard": rv_bb,
					"indicator": rv_ind,
				})
				n_idx += 1
			elif ch is PaleoBikeQuest:
				var pbq := ch as PaleoBikeQuest
				var pbq_root := Node3D.new()
				pbq_root.name = "HD2DSyndicateBikeHeist_" + pbq.name
				pbq_root.position = _map_2d(pbq.position)
				pbq_root.visible = pbq.is_showdown_visible()
				add_child(pbq_root)

				var stolen_sp := Sprite3D.new()
				stolen_sp.name = "StolenPaleoBike3D"
				var btex := HD2DEnvironment.load_pixel_tex("res://assets/props/paleo_bike_display.png")
				if btex != null:
					stolen_sp.texture = btex
				stolen_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				stolen_sp.pixel_size = 0.0175
				stolen_sp.centered = true
				stolen_sp.offset = Vector2(0.0, 32.0)
				stolen_sp.shaded = true
				stolen_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
				stolen_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				stolen_sp.position = Vector3(0.0, 0.04, -0.18)
				pbq_root.add_child(stolen_sp)

				var hga := HD2DSpriteBillboard.new()
				hga.name = "HeistShowdownGruntA"
				hga.set_character_role("grunt", 1.38, "bike_a")
				hga.position = Vector3(-1.14, 0.0, 0.16)
				hga.set_facing_dir(Vector2.LEFT)
				pbq_root.add_child(hga)

				var hgb := HD2DSpriteBillboard.new()
				hgb.name = "HeistShowdownGruntB"
				hgb.set_character_role("grunt", 1.38, "bike_b")
				hgb.position = Vector3(1.14, 0.0, 0.16)
				hgb.set_facing_dir(Vector2.LEFT)
				pbq_root.add_child(hgb)

				var heist_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color(1.0, 0.36, 0.22))
				var heist_ind := NPCInteractionIndicator.wrap_indicator(pbq_root, heist_cue, 1.94, 0.08, 5.2, float(n_idx))

				_bike_heist_pairs.append({
					"node2d": pbq,
					"root": pbq_root,
					"grunt_a": hga,
					"grunt_b": hgb,
					"bike_sp": stolen_sp,
					"indicator": heist_ind,
				})
				n_idx += 1
			elif ch is WheelwrightNPC:
				var cog := ch as WheelwrightNPC
				var cpos3 := _map_2d(cog.position)
				# Build the handcrafted HD-2D Basalt Wheelworks stall (parked Amber-Drive Paleo-Bike display prop + timber workbench + warm canopy & lantern!)
				_build_3d_wheelworks_stall(cpos3)

				var cbb := HD2DSpriteBillboard.new()
				cbb.name = "HD2DWheelwright_" + cog.name
				if not cbb.set_character_role("master_cog", 1.40):
					cbb.set_character_role("ranger", 1.40)
				cbb.position = cpos3
				add_child(cbb)

				var c_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color(1.0, 0.76, 0.24))
				var c_ind := NPCInteractionIndicator.wrap_indicator(cbb, c_cue, 1.88, 0.08, 4.6, float(n_idx) * 1.7)
				c_ind.update_indicator(0.016, 0.0, cog.should_show_gift_cue(), cog.is_dialogue_open(), true)

				var cap_cpos3 := cpos3
				if not cog.heist_cutscene_started.is_connected(_on_wheelworks_heist_dash_in):
					cog.heist_cutscene_started.connect(func() -> void: _on_wheelworks_heist_dash_in(cap_cpos3))
				if not cog.heist_bike_snatched.is_connected(_on_wheelworks_heist_snatch_bike):
					cog.heist_bike_snatched.connect(_on_wheelworks_heist_snatch_bike)
				if not cog.heist_grunts_fled.is_connected(_on_wheelworks_heist_flee_east):
					cog.heist_grunts_fled.connect(_on_wheelworks_heist_flee_east)
				if not cog.paleo_bike_unlocked.is_connected(_on_wheelworks_bike_restored):
					cog.paleo_bike_unlocked.connect(_on_wheelworks_bike_restored)

				_npc_pairs.append({
					"node2d": cog,
					"billboard": cbb,
					"is_trainer": false,
					"is_wheelwright": true,
					"excl_label": null,
					"gift_cue": c_cue,
					"indicator": c_ind,
					"bark_bubble": null,
					"base_facing": cog.facing_dir,
					"glance_phase": float(n_idx) * 1.7,
				})
				n_idx += 1
			elif ch is FieldObstacle:
				var fobs := ch as FieldObstacle
				if fobs.obstacle_kind in ["mud_slope", "amber_ramp"]:
					_build_3d_bike_obstacle(fobs)
			elif ch is BicycleMechanicNPC:
				var mech := ch as BicycleMechanicNPC
				var mbb := HD2DSpriteBillboard.new()
				mbb.name = "HD2DBikeMechanic_" + mech.name
				if not mbb.set_character_role("apricorn_artisan", 1.38, "basalt_bike_mechanic"):
					mbb.set_character_role("master_cog", 1.38)
				mbb.position = _map_2d(mech.position)
				add_child(mbb)

				var m_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("?", Color(1.0, 0.72, 0.24))
				var m_ind := NPCInteractionIndicator.wrap_indicator(mbb, m_cue, 1.84, 0.08, 4.4, float(n_idx) * 1.8)

				_npc_pairs.append({
					"node2d": mech,
					"billboard": mbb,
					"is_trainer": false,
					"is_bike_mechanic": true,
					"excl_label": null,
					"gift_cue": m_cue,
					"indicator": m_ind,
					"bark_bubble": null,
					"base_facing": mech.facing_dir,
					"glance_phase": float(n_idx) * 1.8,
				})
				n_idx += 1
			elif ch is BerryGardenerNPC:
				var grd := ch as BerryGardenerNPC
				var gbb := HD2DSpriteBillboard.new()
				gbb.name = "HD2DGardener_" + grd.name
				if not gbb.set_character_role("villager_botanist", 1.36, "basalt_botanist"):
					gbb.set_character_role("nursery_caretaker", 1.36)
				gbb.position = _map_2d(grd.position)
				add_child(gbb)

				var g_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("?", Color(0.42, 0.90, 0.48))
				var g_ind := NPCInteractionIndicator.wrap_indicator(gbb, g_cue, 1.84, 0.08, 4.4, float(n_idx) * 2.3)

				_npc_pairs.append({
					"node2d": grd,
					"billboard": gbb,
					"is_trainer": false,
					"is_gardener": true,
					"excl_label": null,
					"gift_cue": g_cue,
					"indicator": g_ind,
					"bark_bubble": null,
					"base_facing": grd.facing_dir,
					"glance_phase": float(n_idx) * 2.3,
				})
				n_idx += 1
			elif ch is ExpeditionHubNpc:
				var exp_npc := ch as ExpeditionHubNpc
				var ebb := HD2DSpriteBillboard.new()
				ebb.name = "HD2DExpeditionScout_" + exp_npc.name
				if not ebb.set_character_role("ruin_maniac", 1.40, "expedition:" + exp_npc.npc_name):
					ebb.set_character_role("scout_female", 1.40)
				ebb.position = _map_2d(exp_npc.position)
				add_child(ebb)

				var e_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("!", Color(0.24, 0.92, 1.0))
				var e_ind := NPCInteractionIndicator.wrap_indicator(ebb, e_cue, 1.88, 0.08, 4.4, float(n_idx) * 1.9)

				_npc_pairs.append({
					"node2d": exp_npc,
					"billboard": ebb,
					"is_trainer": false,
					"excl_label": null,
					"gift_cue": e_cue,
					"indicator": e_ind,
					"bark_bubble": null,
					"base_facing": Vector2.DOWN,
					"glance_phase": float(n_idx) * 1.9,
				})
				n_idx += 1
			elif ch is BerryStallNPC:
				var st := ch as BerryStallNPC
				st.draw_2d_stall = false
				var st_pos3 := _map_2d(st.position)
				add_child(HD2DEnvironment.build_3d_berry_stall(st_pos3, 0.0))

				var sbb := HD2DSpriteBillboard.new()
				sbb.name = "HD2DBotanist_" + st.name
				if not sbb.set_character_role("villager_botanist", 1.38, "seed_merchant:" + st.stall_id + ":" + zone_ref.zone_id):
					sbb.set_character_role("nursery_caretaker", 1.38)
				# Elevated cleanly on wooden duckboard behind berry baskets so her face & apron sit squarely in the raised stall opening!
				sbb.position = st_pos3 + Vector3(0.0, 0.28, -0.32)
				add_child(sbb)

				var st_cue := HD2DEnvironment.make_floating_glyph_bubble_3d("?", Color(1.0, 0.78, 0.24))
				var st_ind := NPCInteractionIndicator.wrap_indicator(sbb, st_cue, 1.62, 0.05, 4.4, float(n_idx) * 2.5)
				st_cue.position.z = 0.16

				var st_bark: AmbientBarkBubble = null
				var st_did := st.get_effective_dialogue_id()
				if DialogueDatabase.allows_ambient_bark(st_did):
					st_bark = AmbientBarkBubble.new()
					st_bark.name = "AmbientBark_" + st.name
					st_bark.configure(st_did, 2.04, float(n_idx) * 2.5)
					sbb.add_child(st_bark)

				_npc_pairs.append({
					"node2d": st,
					"billboard": sbb,
					"is_trainer": false,
					"is_berry_stall": true,
					"stall_offset": Vector3(0.0, 0.28, -0.32),
					"excl_label": null,
					"gift_cue": st_cue,
					"indicator": st_ind,
					"bark_bubble": st_bark,
					"base_facing": st.facing_dir,
					"glance_phase": float(n_idx) * 2.5,
				})
				n_idx += 1
			elif ch.name == "RimwatchTrainingSpecialist" and ch is Node2D:
				var sp_n2 := ch as Node2D
				var sp_bb := HD2DSpriteBillboard.new()
				sp_bb.name = "HD2DRimwatchSpecialist"
				if not sp_bb.set_character_role("grand_warden_aurelius", 1.42):
					sp_bb.set_character_role("ace_trainer", 1.42)
				var sp3 := _map_2d(sp_n2.position)
				sp3.y = _get_ground_surface_y(sp_n2.position)
				sp_bb.position = sp3
				sp_bb.set_facing_dir(Vector2.DOWN)
				add_child(sp_bb)
				_npc_pairs.append({
					"node2d": sp_n2,
					"billboard": sp_bb,
					"is_trainer": false,
					"excl_label": null,
					"bark_bubble": null,
					"base_facing": Vector2.DOWN,
					"glance_phase": float(n_idx) * 2.1,
				})
				n_idx += 1
			elif ch.is_in_group("gag_npcs") and ch is Node2D:
				var gn2 := ch as Node2D
				var gbb := HD2DSpriteBillboard.new()
				gbb.name = "HD2DGagNPC_" + gn2.name
				var gid := str(gn2.get("gag_id"))
				var grole := str(gn2.get("sprite_role"))
				if gid == "mirror_match_doppelganger":
					grole = OverworldPlayer.resolve_active_player_role(false)
				if not gbb.set_character_role(grole, 1.38, "gag:" + gid):
					gbb.set_character_role("paleo_tech_guy", 1.38)
				if gid == "mirror_match_doppelganger" and is_instance_valid(gbb.sprite):
					gbb.sprite.modulate = Color(0.76, 0.80, 0.94, 0.92)
				var g3 := _map_2d(gn2.position)
				g3.y = _get_ground_surface_y(gn2.position)
				gbb.position = g3
				gbb.set_facing_dir(Vector2.DOWN)
				add_child(gbb)
				_npc_pairs.append({
					"node2d": gn2,
					"billboard": gbb,
					"is_trainer": false,
					"excl_label": null,
					"bark_bubble": null,
					"base_facing": Vector2.DOWN,
					"glance_phase": float(n_idx) * 1.85,
				})
				n_idx += 1
			elif ch.is_in_group("gag_props") and ch is Node2D:
				var gp2 := ch as Node2D
				var v3 := _map_2d(gp2.position)
				v3.y = _get_ground_surface_y(gp2.position)
				add_child(_build_3d_lucky_vending_machine(v3, gp2.name))
			elif ch is ChonkRoadblock:
				var crb := ch as ChonkRoadblock
				var crb_pos := _map_2d(crb.position)
				crb_pos.y = _get_ground_surface_y(crb.position)
				var crb_entry := _build_3d_chonk_roadblock(crb, crb_pos)
				if not crb_entry.is_empty():
					var crb_root := crb_entry["root"] as Node3D
					add_child(crb_root)
					crb.link_3d_visual(crb_root)
					_chonk_roadblock_pairs.append(crb_entry)
			elif ch is ChonkEncounter:
				var ce := ch as ChonkEncounter
				var cbb := HD2DSpriteBillboard.new()
				cbb.name = "HD2DChonk_" + ce.name
				var ctex := BW2SpriteAtlas.get_species_texture("chonk_2_0")
				if ctex != null:
					cbb.set_creature_texture(ctex, 1.38, false, true, "chonk_2_0")
				var c3 := _map_2d(ce.position)
				c3.y = _get_ground_surface_y(ce.position)
				cbb.position = c3
				cbb.visible = ce.visible
				add_child(cbb)
				_chonk_pairs.append({
					"node2d": ce,
					"billboard": cbb,
				})
			elif ch is AmberEpochGagInteractable:
				var ag := ch as AmberEpochGagInteractable
				var ag3 := _map_2d(ag.position)
				ag3.y = _get_ground_surface_y(ag.position)
				match ag.get_visual_kind():
					"sign":
						var f11_sign := HD2DEnvironment.build_3d_signpost(ag3, "F11")
						f11_sign.name = "HD2DGag_" + ag.name
						f11_sign.scale = Vector3(0.86, 0.86, 0.86)
						add_child(f11_sign)
					"review_board":
						var yelp_sign := HD2DEnvironment.build_3d_signpost(ag3, "1-STAR")
						yelp_sign.name = "HD2DGag_" + ag.name
						yelp_sign.scale = Vector3(0.88, 0.88, 0.88)
						add_child(yelp_sign)
					"rock":
						var rock_root := Node3D.new()
						rock_root.name = "HD2DGag_" + ag.name
						rock_root.position = ag3
						var rmesh := MeshInstance3D.new()
						var sph := SphereMesh.new()
						sph.radius = 0.56
						sph.height = 0.94
						sph.radial_segments = 8
						sph.rings = 5
						rmesh.mesh = sph
						rmesh.position = Vector3(0.0, 0.42, 0.0)
						rmesh.material_override = Pixel3DMaterials.get_material("boulder_magnetic_basalt", Color.WHITE, Vector3(2.0, 2.0, 2.0))
						rock_root.add_child(rmesh)
						add_child(rock_root)
					_:
						var ag_bb := HD2DSpriteBillboard.new()
						ag_bb.name = "HD2DGag_" + ag.name
						if not ag_bb.set_character_role(ag.get_npc_role_hint(), 1.36, "gag:" + zone_ref.zone_id + ":" + str(ag.name)):
							ag_bb.set_character_role("scout_male", 1.36)
						ag_bb.position = ag3
						ag_bb.set_facing_dir(Vector2.DOWN)
						add_child(ag_bb)
						_npc_pairs.append({
							"node2d": ag,
							"billboard": ag_bb,
							"is_trainer": ag.gag_type == AmberEpochGagInteractable.GagType.PREHISTORIC_JOEY,
							"excl_label": null,
							"bark_bubble": null,
							"base_facing": Vector2.DOWN,
							"glance_phase": float(n_idx) * 1.9,
						})
						n_idx += 1
			elif ch is AmbushItemBall2D:
				var ab2 := ch as AmbushItemBall2D
				var ab3_pos := _map_2d(ab2.position)
				ab3_pos.y = _get_ground_surface_y(ab2.position)
				var ball_ps := load("res://scenes/world/mechanics/AmbushItemBall.tscn") as PackedScene
				var ball_3d: AmbushItemBall = (ball_ps.instantiate() as AmbushItemBall) if ball_ps != null else AmbushItemBall.new()
				ball_3d.name = "HD2DAmbushBall_" + ab2.name
				ball_3d.ambush_id = ab2.ambush_id
				ball_3d.species_id = ab2.species_id
				ball_3d.level = ab2.level
				ball_3d.habitat = ab2.habitat
				ball_3d.perform_scene_change = ab2.perform_scene_change
				ball_3d.position = ab3_pos
				add_child(ball_3d)
				ab2.link_3d_ball(ball_3d)
			elif ch is OverworldHomageEvent2D:
				var he2 := ch as OverworldHomageEvent2D
				var he3_pos := _map_2d(he2.position)
				he3_pos.y = _get_ground_surface_y(he2.position)
				var hr := _build_3d_homage_event(he2, he3_pos)
				if hr != null:
					add_child(hr)
					he2.link_3d_visual(hr)
			elif ch is RotomMonitorEncounter:
				var rm := ch as RotomMonitorEncounter
				var rm3 := _map_2d(rm.position)
				rm3.y = _get_ground_surface_y(rm.position)
				var rm_entry := _build_3d_rotom_monitor(rm, rm3)
				if not rm_entry.is_empty():
					add_child(rm_entry["root"] as Node3D)
					_rotom_monitor_pairs.append(rm_entry)
			elif ch is ShinyAmbreeEncounter:
				var sa := ch as ShinyAmbreeEncounter
				var sa3 := _map_2d(sa.position)
				sa3.y = _get_ground_surface_y(sa.position)
				var sa_entry := _build_3d_shiny_ambree(sa, sa3)
				if not sa_entry.is_empty():
					add_child(sa_entry["root"] as Node3D)
					_shiny_ambree_pairs.append(sa_entry)
			elif ch is OverworldSuperbossNPC:
				var sb_npc := ch as OverworldSuperbossNPC
				var sb3 := _map_2d(sb_npc.position)
				sb3.y = _get_ground_surface_y(sb_npc.position)
				var sb_root := _build_3d_superboss_npc(sb_npc, sb3)
				if sb_root != null:
					add_child(sb_root)
			elif ch is SunPlumeCovenantInteractable:
				var sp_actor := ch as SunPlumeCovenantInteractable
				var sp3 := _map_2d(sp_actor.position)
				sp3.y = _get_ground_surface_y(sp_actor.position)
				var sp_root := _build_3d_sun_plume_actor(sp_actor, sp3)
				if sp_root != null:
					add_child(sp_root)


func _build_3d_superboss_npc(sb_npc: OverworldSuperbossNPC, pos3: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DSuperboss_" + sb_npc.name
	root.position = pos3
	var tex := sb_npc.get_overworld_texture()
	if tex != null:
		var sp := Sprite3D.new()
		sp.name = "SuperbossSprite3D"
		sp.texture = tex
		sp.pixel_size = 1.48 / maxf(24.0, float(tex.get_height()))
		sp.centered = true
		sp.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = false
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(sp)
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.015, 0.0), Vector2(0.95, 0.65), 0.44)
	# Crisp floating Champion Star badge above head (turns emerald once defeated)
	var bimg := Image.create(11, 11, false, Image.FORMAT_RGBA8)
	bimg.fill(Color(0, 0, 0, 0))
	var outline := Color("#1A130D")
	var fill := Color("#FFFFFF")
	for y in range(11):
		for x in range(11):
			var md := absi(x - 5) + absi(y - 5)
			if md == 4 or (absi(x - 5) <= 1 and absi(y - 5) <= 4 and (absi(x - 5) == 1 or absi(y - 5) == 4)):
				bimg.set_pixel(x, y, outline)
			elif md <= 3:
				bimg.set_pixel(x, y, fill)
	var badge := Sprite3D.new()
	badge.name = "ChampionStarBadge3D"
	badge.texture = ImageTexture.create_from_image(bimg)
	badge.pixel_size = 0.032
	badge.position = Vector3(0.0, 1.88, 0.06)
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	badge.shaded = false
	badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(badge)
	sb_npc.link_3d_badge(badge)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.9, 0.25), Color("#FFD868"), 0.85, 3.2)
	return root


func _build_3d_sun_plume_actor(actor: SunPlumeCovenantInteractable, pos3: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DSunPlume_" + actor.name
	root.position = pos3
	if actor.role_kind == "itzel":
		var tex := actor.get_overworld_texture()
		if tex != null:
			var sp := Sprite3D.new()
			sp.name = "ItzelSprite3D"
			sp.set_meta("no_contact_shadow", true)
			sp.texture = tex
			sp.pixel_size = 1.46 / maxf(24.0, float(tex.get_height()))
			sp.centered = true
			sp.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sp.shaded = false
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(sp)
		HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.015, 0.0), Vector2(0.95, 0.65), 0.44)
		HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 1.0, 0.3), Color("#FFD868"), 0.95, 3.6)
		return root

	# Sculpted 3D Mesoamerican Obsidian & Hammered-Gold Ancient Sun-Dial Obelisk!
	var obs_mat := StandardMaterial3D.new()
	obs_mat.albedo_color = Color("#7A6C82")
	obs_mat.roughness = 0.86
	obs_mat.uv1_scale = Vector3(1.5, 1.5, 1.0)
	obs_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png"):
		obs_mat.albedo_texture = ResourceLoader.load("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png") as Texture2D
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color("#BE862C")
	gold_mat.metallic = 0.56
	gold_mat.roughness = 0.38
	gold_mat.emission_enabled = true
	gold_mat.emission = Color("#D89A32")
	gold_mat.emission_energy_multiplier = 0.08
	var jade_mat := StandardMaterial3D.new()
	jade_mat.albedo_color = Color("#1FA88C")
	jade_mat.roughness = 0.34
	jade_mat.emission_enabled = true
	jade_mat.emission = Color("#28D8B4")
	jade_mat.emission_energy_multiplier = 0.38

	# Stepped plinth (dark obsidian top + perimeter hammered-gold cornice) + tapered obelisk shaft
	var rim := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(1.62, 0.08, 1.62)
	rim.mesh = rm
	rim.position = Vector3(0.0, 0.34, 0.0)
	rim.material_override = gold_mat
	root.add_child(rim)

	var plinth := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(1.52, 0.42, 1.52)
	plinth.mesh = pm
	plinth.position = Vector3(0.0, 0.21, 0.0)
	plinth.material_override = obs_mat
	root.add_child(plinth)

	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.86, 1.95, 0.86)
	shaft.mesh = sm
	shaft.position = Vector3(0.0, 1.38, 0.0)
	shaft.material_override = obs_mat
	root.add_child(shaft)

	for gy: float in [0.85, 1.35, 1.85]:
		var glyph := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.90, 0.12, 0.90)
		glyph.mesh = gm
		glyph.position = Vector3(0.0, gy, 0.0)
		glyph.material_override = jade_mat
		root.add_child(glyph)

	# Glowing Sun-Calendar Medallion crowning the Ancient Sun-Dial Obelisk!
	var dial_tex_p := "res://assets/tiles/legendary_domains/altar_solar_amber_ziggurat.png"
	if ResourceLoader.exists(dial_tex_p):
		var dtex := ResourceLoader.load(dial_tex_p) as Texture2D
		if dtex != null:
			var dsp := Sprite3D.new()
			dsp.name = "SunDialCrown3D"
			dsp.set_meta("no_contact_shadow", true)
			dsp.texture = dtex
			dsp.pixel_size = 1.18 / maxf(1.0, float(dtex.get_height()))
			dsp.position = Vector3(0.0, 2.86, 0.05)
			dsp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			dsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			dsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			dsp.shaded = false
			dsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(dsp)
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.015, 0.0), Vector2(1.8, 1.4), 0.48)
	HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 2.8, 0.5), Color("#FFD24C"), 2.1, 6.4)
	return root


func show_fishing_bobber(water_world_2d: Vector2) -> void:
	hide_fishing_bobber()
	_fishing_bobber_3d = HD2DEnvironment.make_fishing_bobber_3d()
	_fishing_bobber_base = _map_2d(water_world_2d) + Vector3(0.0, 0.02, 0.0)
	_fishing_bobber_3d.position = _fishing_bobber_base
	_fishing_biting = false
	add_child(_fishing_bobber_3d)


func set_fishing_bite_state(biting: bool) -> void:
	_fishing_biting = biting
	if is_instance_valid(_fishing_bite_alert_3d):
		_fishing_bite_alert_3d.visible = biting


func hide_fishing_bobber() -> void:
	_fishing_biting = false
	if is_instance_valid(_fishing_bite_alert_3d):
		_fishing_bite_alert_3d.visible = false
	if is_instance_valid(_fishing_bobber_3d):
		_fishing_bobber_3d.queue_free()
		_fishing_bobber_3d = null


func _build_3d_rotom_monitor(rm: RotomMonitorEncounter, pos3: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.name = "HD2DRotomMonitor_" + rm.name
	root.position = pos3
	var casing_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#20222E"), Vector3.ONE, 0.72, true)
	var bronze_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#A67C46"), Vector3.ONE, 0.50, true)
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = Color("#63E2FF")
	screen_mat.emission_enabled = true
	screen_mat.emission = Color("#63E2FF")
	screen_mat.emission_energy_multiplier = 1.65
	screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	HD2DEnvironment.add_box(root, Vector3(0.86, 0.56, 0.54), Vector3(0.0, 0.28, 0.0), casing_mat)
	HD2DEnvironment.add_box(root, Vector3(0.90, 0.06, 0.58), Vector3(0.0, 0.58, 0.0), bronze_mat)
	HD2DEnvironment.add_box(root, Vector3(0.76, 0.58, 0.44), Vector3(0.0, 0.88, -0.02), casing_mat)
	HD2DEnvironment.add_quad_screen(root, Vector2(0.58, 0.40), Vector3(0.0, 0.90, 0.21), screen_mat)
	var lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.95, 0.45), Color("#63E2FF"), 1.05, 3.6)
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.015, 0.0), Vector2(1.05, 0.72), 0.44)
	return { "node2d": rm, "root": root, "screen_mat": screen_mat, "light": lt }


func _build_3d_shiny_ambree(sa: ShinyAmbreeEncounter, pos3: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.name = "HD2DShinyAmbree_" + sa.name
	root.position = pos3
	root.visible = sa.visible
	var bb := HD2DSpriteBillboard.new()
	bb.name = "ShinyAmbreeBillboard"
	var tex := ShinyVisuals.load_dedicated_shiny_texture("ambree")
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture("ambree")
	if tex != null:
		bb.set_creature_texture(tex, 1.08, false, true, "ambree")
		if is_instance_valid(bb.sprite):
			bb.sprite.modulate = Color("#DCE6FF")
	root.add_child(bb)
	var spk := Sprite3D.new()
	spk.name = "ShinyAmbreeStar3D"
	spk.texture = MesozoicUIStyle.make_amber_spark4_icon(11)
	spk.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spk.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spk.shaded = false
	spk.modulate = Color("#FFE45C")
	spk.pixel_size = 0.036
	spk.position = Vector3(0.28, 1.05, 0.08)
	root.add_child(spk)
	var lt := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.72, 0.12), Color("#FFE478"), 0.85, 3.2)
	return { "node2d": sa, "root": root, "billboard": bb, "sparkle": spk, "light": lt }


func _build_3d_homage_event(he2: OverworldHomageEvent2D, pos3: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DHomage_" + he2.name
	root.position = pos3
	root.visible = he2.should_be_visible()

	match he2.event_kind:
		OverworldHomageEvent2D.EventKind.RED_GYARADOS:
			# Churning Deep Lagoon Area3D + crimson-tinted Sprite3D Gyarados + splash/ripple particles
			var area := Area3D.new()
			area.name = "RedGyaradosLagoonArea3D"
			var acol := CollisionShape3D.new()
			var ashp := SphereShape3D.new()
			ashp.radius = 1.65
			acol.shape = ashp
			area.add_child(acol)
			root.add_child(area)

			var g_sp := Sprite3D.new()
			g_sp.name = "RedGyaradosSprite3D"
			var g_tex := ShinyVisuals.load_dedicated_shiny_texture("gyarados")
			if g_tex == null:
				g_tex = PortedDexLoader.get_base_sprite("gyarados")
			g_sp.texture = g_tex
			g_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			g_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			g_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			g_sp.shaded = false
			g_sp.modulate = Color(1.12, 0.86, 0.86, 1.0)
			g_sp.pixel_size = 0.026
			g_sp.position = Vector3(0.0, 1.08, 0.0)
			root.add_child(g_sp)

			# Churning water foam ring + splash particles
			var ring_m := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.82
			tm.outer_radius = 1.06
			tm.rings = 24
			ring_m.mesh = tm
			ring_m.position = Vector3(0.0, 0.06, 0.0)
			var rmat := StandardMaterial3D.new()
			rmat.albedo_color = Color("#8CEEFF", 0.78)
			rmat.emission_enabled = true
			rmat.emission = Color("#46D8FF")
			rmat.emission_energy_multiplier = 1.25
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ring_m.material_override = rmat
			root.add_child(ring_m)

			var splash := GPUParticles3D.new()
			splash.name = "LagoonSplashParticles"
			splash.position = Vector3(0.0, 0.16, 0.0)
			splash.amount = 28
			splash.lifetime = 0.95
			var spm := ParticleProcessMaterial.new()
			spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			spm.emission_ring_radius = 1.05
			spm.emission_ring_inner_radius = 0.45
			spm.emission_ring_height = 0.12
			spm.direction = Vector3(0.0, 1.0, 0.0)
			spm.spread = 32.0
			spm.initial_velocity_min = 1.15
			spm.initial_velocity_max = 2.35
			spm.gravity = Vector3(0.0, -4.8, 0.0)
			splash.process_material = spm
			var qm := QuadMesh.new()
			qm.size = Vector2(0.16, 0.16)
			var pmat := StandardMaterial3D.new()
			pmat.albedo_texture = ClassicHomagePayloads.make_water_ripple_tex()
			pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			qm.material = pmat
			splash.draw_pass_1 = qm
			root.add_child(splash)

		OverworldHomageEvent2D.EventKind.ALDER_COTTAGE:
			# Crisp HD-2D pixel-art coastal timber-and-thatch cottage cutout (zero blocky BoxMesh/PrismMesh!)
			var cot_sp := Sprite3D.new()
			cot_sp.name = "AlderCottageHD2DFacade"
			cot_sp.texture = OverworldHomageEvent2D._make_alder_cottage_pixel_tex()
			cot_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			cot_sp.pixel_size = 0.076
			cot_sp.centered = true
			cot_sp.offset = Vector2(0.0, 21.0)
			cot_sp.shaded = false
			cot_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			cot_sp.position = Vector3(0.0, 0.02, -0.76)
			root.add_child(cot_sp)

			var cot_shadow := MeshInstance3D.new()
			var csm := CylinderMesh.new()
			csm.top_radius = 1.95
			csm.bottom_radius = 1.95
			csm.height = 0.02
			csm.radial_segments = 16
			cot_shadow.mesh = csm
			cot_shadow.scale = Vector3(1.0, 1.0, 0.55)
			cot_shadow.position = Vector3(0.0, 0.015, -0.30)
			var cs_mat := StandardMaterial3D.new()
			cs_mat.albedo_color = Color(0.04, 0.03, 0.06, 0.36)
			cs_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cs_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cot_shadow.material_override = cs_mat
			root.add_child(cot_shadow)

			var cot_glow := OmniLight3D.new()
			cot_glow.light_color = Color("#FFCF78")
			cot_glow.light_energy = 0.75
			cot_glow.omni_range = 4.2
			cot_glow.position = Vector3(0.0, 1.25, 0.25)
			root.add_child(cot_glow)

			var alder_bb := HD2DSpriteBillboard.new()
			alder_bb.name = "AlderCottageSprite3D"
			if not alder_bb.set_character_role("alder", 1.40):
				alder_bb.set_character_role("warden_taro", 1.38)
			alder_bb.position = Vector3(-0.97, 0.04, 0.07)
			alder_bb.set_facing_dir(Vector2.DOWN)
			root.add_child(alder_bb)

		OverworldHomageEvent2D.EventKind.PALEODEX_BOATMAN:
			var bm_bb := HD2DSpriteBillboard.new()
			bm_bb.name = "HarborBoatmanSprite3D"
			if not bm_bb.set_character_role("angler", 1.38, "bridge_master"):
				bm_bb.set_character_role("ranger", 1.38)
			bm_bb.position = Vector3(0.0, 0.0, 0.0)
			bm_bb.set_facing_dir(Vector2.DOWN)
			root.add_child(bm_bb)

		OverworldHomageEvent2D.EventKind.SLEEPING_SNORLAX:
			var sn_sp := Sprite3D.new()
			sn_sp.name = "RoadblockChonkSprite3D"
			var ov_tex := load("res://assets/pokemon/chonk/chonk_2_0_overworld.png") as Texture2D
			if ov_tex != null:
				sn_sp.texture = ov_tex
				sn_sp.hframes = 4
				sn_sp.vframes = 1
				sn_sp.frame = 0
				sn_sp.centered = true
				sn_sp.offset = Vector2(0.0, 29.0)
				sn_sp.pixel_size = 0.036
				sn_sp.position = Vector3(0.0, 0.02, 0.0)
			else:
				sn_sp.texture = BW2SpriteAtlas.get_species_texture("chonk_2_0")
				sn_sp.pixel_size = 0.025
				sn_sp.position = Vector3(0.0, 0.88, 0.0)
			sn_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sn_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sn_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sn_sp.shaded = false
			root.add_child(sn_sp)
			var sn_sh := _make_ground_oval_shadow_3d(Vector2(2.35, 1.55), 0.42)
			sn_sh.name = "ContactShadow3D"
			root.add_child(sn_sh)

		OverworldHomageEvent2D.EventKind.AMBER_FLUTE_PICKUP:
			var fl_sh := _make_ground_oval_shadow_3d(Vector2(0.72, 0.46), 0.38)
			fl_sh.name = "AmberFluteShadow3D"
			root.add_child(fl_sh)
			var fl_sp := Sprite3D.new()
			fl_sp.name = "AmberFluteSprite3D"
			fl_sp.texture = ClassicHomagePayloads.make_flute_sprite_tex()
			fl_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			fl_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			fl_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			fl_sp.shaded = false
			fl_sp.pixel_size = 0.024
			fl_sp.position = Vector3(0.0, 0.46, 0.0)
			root.add_child(fl_sp)
			var fl_lt := OmniLight3D.new()
			fl_lt.light_color = Color("#FFD468")
			fl_lt.light_energy = 0.78
			fl_lt.omni_range = 2.2
			fl_lt.position = Vector3(0.0, 0.56, 0.14)
			root.add_child(fl_lt)

		OverworldHomageEvent2D.EventKind.ODD_KEYSTONE_PICKUP:
			var ks_sh := _make_ground_oval_shadow_3d(Vector2(0.76, 0.50), 0.42)
			ks_sh.name = "OddKeystoneShadow3D"
			root.add_child(ks_sh)
			var ks_sp := Sprite3D.new()
			ks_sp.name = "OddKeystoneSprite3D"
			ks_sp.texture = ClassicHomagePayloads.make_keystone_sprite_tex()
			ks_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			ks_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			ks_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			ks_sp.shaded = false
			ks_sp.pixel_size = 0.025
			ks_sp.position = Vector3(0.0, 0.42, 0.0)
			root.add_child(ks_sp)
			var ks_lt := OmniLight3D.new()
			ks_lt.light_color = Color("#C472FF")
			ks_lt.light_energy = 0.85
			ks_lt.omni_range = 2.4
			ks_lt.position = Vector3(0.0, 0.52, 0.14)
			root.add_child(ks_lt)

	return root


static var _chonk_shadow_tex: ImageTexture = null


func _make_ground_oval_shadow_3d(size_xz: Vector2 = Vector2(2.35, 1.55), alpha: float = 0.42) -> Sprite3D:
	if _chonk_shadow_tex == null:
		var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for y in range(24):
			for x in range(32):
				var dx := (float(x) - 15.5) / 14.5
				var dy := (float(y) - 11.5) / 10.5
				var d := dx * dx + dy * dy
				if d <= 0.62:
					img.set_pixel(x, y, Color(0.04, 0.03, 0.07, 1.0))
				elif d <= 0.96:
					img.set_pixel(x, y, Color(0.04, 0.03, 0.07, 0.55))
		_chonk_shadow_tex = ImageTexture.create_from_image(img)
	var sh := Sprite3D.new()
	sh.texture = _chonk_shadow_tex
	sh.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sh.axis = Vector3.AXIS_Y
	sh.shaded = false
	sh.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	sh.modulate = Color(1.0, 1.0, 1.0, alpha)
	sh.pixel_size = 1.0 / 32.0
	sh.scale = Vector3(size_xz.x, 1.0, size_xz.y * (32.0 / 24.0))
	sh.position = Vector3(0.0, 0.025, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return sh


func _build_3d_chonk_roadblock(crb: ChonkRoadblock, pos3: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.name = "HD2DChonkRoadblock_" + crb.name
	root.position = pos3
	root.visible = crb.should_be_visible()

	var sh := _make_ground_oval_shadow_3d(Vector2(2.45, 1.65), 0.42)
	sh.name = "ContactShadow3D"
	root.add_child(sh)

	var sp := Sprite3D.new()
	sp.name = "RoadblockChonkSprite3D"
	var ov_tex := load(ChonkRoadblock.OVERWORLD_SHEET_PATH) as Texture2D
	if ov_tex != null:
		sp.texture = ov_tex
		sp.hframes = ChonkRoadblock.FRAME_COUNT
		sp.vframes = 1
		sp.frame = 0
		sp.centered = true
		sp.offset = Vector2(0.0, 29.0)
		sp.pixel_size = 0.038
	else:
		sp.texture = BW2SpriteAtlas.get_species_texture("chonk_2_0")
		sp.pixel_size = 0.026
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	sp.position = Vector3(0.0, 0.02, 0.0)
	root.add_child(sp)

	var zzz := Sprite3D.new()
	zzz.name = "SnoreZzz3D"
	zzz.texture = ChonkRoadblock.get_pixel_zzz_3d_texture()
	zzz.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	zzz.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	zzz.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	zzz.shaded = false
	zzz.pixel_size = 0.028
	zzz.position = Vector3(0.56, 1.55, 0.05)
	root.add_child(zzz)

	return {
		"node2d": crb,
		"root": root,
		"sprite3d": sp,
		"shadow3d": sh,
		"zzz3d": zzz,
	}


func get_ambient_bark_bubbles() -> Array[AmbientBarkBubble]:
	var out: Array[AmbientBarkBubble] = []
	for entry in _npc_pairs:
		var b := entry.get("bark_bubble") as AmbientBarkBubble
		if is_instance_valid(b):
			out.append(b)
	return out


func get_ambient_bark_for_node(target_node: Node) -> AmbientBarkBubble:
	for entry in _npc_pairs:
		if entry.get("node2d") == target_node:
			return entry.get("bark_bubble") as AmbientBarkBubble
	return null


func _sync_follower_texture() -> void:
	if not is_instance_valid(follower_billboard) or zone_ref == null or not is_instance_valid(zone_ref.follower):
		return
	var f := zone_ref.follower
	follower_billboard.visible = f.visible and not f.is_recalled_in_orb and not f.species_id.is_empty()
	if not follower_billboard.visible:
		return
	var lead_shiny: bool = bool(f.is_shiny)
	if not lead_shiny and GameState != null:
		var lead_m := GameState.get_first_non_egg_party_member(false)
		if not lead_m.is_empty() and str(lead_m.get("species_id", "")).strip_edges().to_lower() == f.species_id.strip_edges().to_lower():
			lead_shiny = bool(lead_m.get("is_shiny", false))
	if f.species_id != _last_follower_species or lead_shiny != _last_follower_shiny:
		_last_follower_species = f.species_id
		_last_follower_shiny = lead_shiny
		var tex := BW2SpriteAtlas.get_species_texture(f.species_id)
		if tex != null:
			follower_billboard.set_creature_texture(tex, 1.32, false, true, f.species_id)
			follower_billboard.set_contact_shadow_style(Vector2(1.08, 0.88), 0.70, 0.0)
			if follower_billboard.sprite != null:
				ShinyVisuals.apply_to_sprite_3d(follower_billboard.sprite, f.species_id, lead_shiny, false)


func _build_wild_creatures_and_phenomena() -> void:
	## Mounts HD-2D 3D rigs for all visible OverworldWildCreature tall-grass spawns,
	## Pokémon: Let's Go! Overworld Shiny sparkle auras + spatial audio chimes,
	## and Gen 5 BW2 Shaking Grass phenomenon tiles!
	_wild_creature_pairs.clear()
	_clear_shaking_grass_rig()
	if zone_ref == null or not is_instance_valid(zone_ref.wild_spawner):
		return
	var spawner := zone_ref.wild_spawner
	if not spawner.wild_creature_spawned.is_connected(_mount_wild_creature_3d):
		spawner.wild_creature_spawned.connect(_mount_wild_creature_3d)
	if not spawner.wild_creature_despawned.is_connected(_unmount_wild_creature_3d):
		spawner.wild_creature_despawned.connect(_unmount_wild_creature_3d)
	if not spawner.shaking_grass_spawned.is_connected(_mount_shaking_grass_3d):
		spawner.shaking_grass_spawned.connect(_mount_shaking_grass_3d)
	if not spawner.shaking_grass_cleared.is_connected(_clear_shaking_grass_rig):
		spawner.shaking_grass_cleared.connect(_clear_shaking_grass_rig)

	for c in spawner.get_active_wild_creatures():
		_mount_wild_creature_3d(c)
	var sg := spawner.get_active_shaking_grass()
	if is_instance_valid(sg):
		_mount_shaking_grass_3d(sg)


func _make_grass_blade_particles_3d(is_phenomenon: bool = false) -> GPUParticles3D:
	var gpu := GPUParticles3D.new()
	gpu.name = "ShakingGrassBladesGPU" if is_phenomenon else "WildGrassRustleGPU"
	gpu.amount = 24 if is_phenomenon else 8
	gpu.lifetime = 0.78 if is_phenomenon else 0.48
	gpu.one_shot = false
	gpu.local_coords = false
	gpu.emitting = is_phenomenon

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(0.54, 0.18, 0.54) if is_phenomenon else Vector3(0.28, 0.08, 0.28)
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 52.0 if is_phenomenon else 48.0
	proc.gravity = Vector3(0.0, -5.6, 0.0)
	proc.initial_velocity_min = 2.4 if is_phenomenon else 0.85
	proc.initial_velocity_max = 4.2 if is_phenomenon else 1.55
	proc.angular_velocity_min = -220.0
	proc.angular_velocity_max = 220.0
	proc.scale_min = 0.88 if is_phenomenon else 0.75
	proc.scale_max = 1.45 if is_phenomenon else 0.95
	gpu.process_material = proc

	var qm := QuadMesh.new()
	qm.size = Vector2(0.32, 0.32) if is_phenomenon else Vector2(0.18, 0.18)
	var mat := StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var blade_tex: Texture2D = ResourceLoader.load("res://assets/vfx/grass_blade_px.png") as Texture2D if ResourceLoader.exists("res://assets/vfx/grass_blade_px.png") else null
	if blade_tex != null:
		mat.albedo_texture = blade_tex
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.96)
	else:
		mat.albedo_color = Color(0.42, 0.92, 0.36, 0.94)
	qm.material = mat
	gpu.draw_pass_1 = qm
	return gpu


func _mount_wild_creature_3d(creature: OverworldWildCreature) -> void:
	if not is_instance_valid(creature):
		return
	for existing in _wild_creature_pairs:
		if existing.get("node2d") == creature:
			return

	var rig := Node3D.new()
	rig.name = "HD2DWildRig_%s" % creature.name
	rig.position = _map_2d(creature.position)
	add_child(rig)

	var bb := HD2DSpriteBillboard.new()
	bb.name = "WildBillboard"
	rig.add_child(bb)
	var ded_sh_w: Texture2D = ShinyVisuals.load_dedicated_shiny_texture(creature.species_id) if creature.is_shiny else null
	var tex: Texture2D = ded_sh_w
	if tex == null:
		tex = FusionSpriteBuilder._resolve_base_texture(creature.species_id)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(creature.species_id)
	if tex != null:
		var base_h := 1.48 if creature.is_shiny else 1.32
		if creature.is_alpha:
			base_h *= BalanceConfig.get_active().alpha_sprite_scale # 1.35x Alpha/Apex scale!
		bb.set_creature_texture(tex, base_h, false, true, creature.species_id)
		if bb.sprite != null:
			ShinyVisuals.apply_to_sprite_3d(bb.sprite, creature.species_id, creature.is_shiny, false)

	var leaf_gpu := _make_grass_blade_particles_3d(false)
	leaf_gpu.position = Vector3(0.0, 0.16, 0.0)
	rig.add_child(leaf_gpu)

	# Curious / Territorial '!' emote alert icon above creature
	var alert_sp := Sprite3D.new()
	alert_sp.name = "WildAlertEmote3D"
	var alert_tex: Texture2D = ResourceLoader.load("res://assets/vfx/curious_alert_px.png") as Texture2D if ResourceLoader.exists("res://assets/vfx/curious_alert_px.png") else null
	if alert_tex != null:
		alert_sp.texture = alert_tex
	alert_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alert_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	alert_sp.shaded = false
	alert_sp.no_depth_test = true
	alert_sp.render_priority = 13
	alert_sp.pixel_size = 0.036
	alert_sp.position = Vector3(0.0, 1.72, 0.0)
	alert_sp.visible = false
	rig.add_child(alert_sp)

	var shiny_gpu: GPUParticles3D = null
	var shiny_light: OmniLight3D = null
	var alpha_gpu: GPUParticles3D = null
	var alpha_light: OmniLight3D = null
	var spawn_sfx: AudioStreamPlayer3D = null
	var twinkle_sfx: AudioStreamPlayer3D = null

	if creature.is_alpha:
		# Overworld Alpha / Apex pulsing crimson-amber aura glow + glowing crimson eyes!
		alpha_gpu = ShinyVisuals.make_alpha_aura_particles_3d(0.76)
		alpha_gpu.position = Vector3(0.0, 0.75, 0.0)
		rig.add_child(alpha_gpu)
		var alpha_eyes := ShinyVisuals.make_alpha_crimson_eyes_3d(0.036)
		alpha_eyes.position = Vector3(0.0, 1.32, 0.16)
		rig.add_child(alpha_eyes)
		alpha_light = HD2DEnvironment.add_omni_glow(rig, Vector3(0.0, 1.12, 0.0), ShinyVisuals.ALPHA_GLOW_COLOR, 2.0, 3.8)

	if creature.is_shiny:
		# Pokémon: Let's Go! Continuous Overworld Golden 4-Point Star Sparkle Aura + Warm Halo!
		shiny_gpu = ShinyVisuals.make_shiny_sparkle_particles_3d(false, 0.72)
		shiny_gpu.position = Vector3(0.0, 0.88, 0.0)
		rig.add_child(shiny_gpu)

		shiny_light = HD2DEnvironment.add_omni_glow(rig, Vector3(0.0, 1.05, 0.0), Color(1.0, 0.86, 0.30), 2.1, 3.8)

		# Spatial AudioStreamPlayer3D for immediate Shiny Spawn Chime + subtle stereo shimmer!
		spawn_sfx = AudioStreamPlayer3D.new()
		spawn_sfx.name = "ShinySpawnChime3D"
		spawn_sfx.unit_size = 6.0
		spawn_sfx.max_distance = 24.0
		spawn_sfx.volume_db = 0.0
		if AudioManager != null:
			var chime_stream := AudioManager.get_sfx_stream("shiny_chime")
			if chime_stream != null:
				spawn_sfx.stream = chime_stream
		rig.add_child(spawn_sfx)
		var in_hearing_range := true
		if is_instance_valid(zone_ref.player):
			in_hearing_range = zone_ref.player.global_position.distance_to(creature.position) <= 320.0
		if in_hearing_range:
			creature.spawn_chime_played = true
			if spawn_sfx.stream != null and DisplayServer.get_name() != "headless":
				spawn_sfx.play()
			if AudioManager != null:
				AudioManager.play_shiny_chime(-3.5)

		# Spatial AudioStreamPlayer3D for rhythmic 2.5s ambient sparkle twinkle!
		twinkle_sfx = AudioStreamPlayer3D.new()
		twinkle_sfx.name = "ShinyTwinkle3D"
		twinkle_sfx.unit_size = 5.0
		twinkle_sfx.max_distance = 20.0
		twinkle_sfx.volume_db = -3.5
		if AudioManager != null:
			var tw_stream := AudioManager.get_sfx_stream("shiny_twinkle")
			if tw_stream != null:
				twinkle_sfx.stream = tw_stream
		rig.add_child(twinkle_sfx)

	_wild_creature_pairs.append({
		"node2d": creature,
		"rig": rig,
		"billboard": bb,
		"leaf_gpu": leaf_gpu,
		"alert_sp": alert_sp,
		"shiny_gpu": shiny_gpu,
		"shiny_light": shiny_light,
		"alpha_gpu": alpha_gpu,
		"alpha_light": alpha_light,
		"spawn_sfx": spawn_sfx,
		"twinkle_sfx": twinkle_sfx,
		"twinkle_timer": 2.5,
	})


func _unmount_wild_creature_3d(creature: OverworldWildCreature) -> void:
	for i in range(_wild_creature_pairs.size() - 1, -1, -1):
		var entry := _wild_creature_pairs[i]
		var raw_c: Variant = entry.get("node2d")
		if (not is_instance_valid(raw_c)) or raw_c == creature:
			var raw_rig: Variant = entry.get("rig")
			if is_instance_valid(raw_rig):
				(raw_rig as Node3D).queue_free()
			_wild_creature_pairs.remove_at(i)


func _mount_shaking_grass_3d(sg: ShakingGrassNode) -> void:
	_clear_shaking_grass_rig()
	if not is_instance_valid(sg):
		return
	var root := Node3D.new()
	root.name = "HD2DShakingGrassRig"
	root.position = _map_2d(sg.position)
	add_child(root)

	# Build crisp 5-tuft pixel-art emerald Shaking Grass cluster (vibrant highlighted blades!)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c_out := Color(0.05, 0.14, 0.06, 1.0)
	var c_dark := Color(0.16, 0.42, 0.16, 1.0)
	var c_mid := Color(0.32, 0.72, 0.24, 1.0)
	var c_hi := Color(0.64, 0.94, 0.36, 1.0)
	var blades: Array[Array] = [
		[1, 15, 10, -1], [4, 15, 13, -1], [7, 15, 15, 0], [10, 15, 14, 1], [13, 15, 11, 1],
	]
	for b in blades:
		var bx: int = int(b[0])
		var by: int = int(b[1])
		var bh: int = int(b[2])
		var lean: int = int(b[3])
		for step in range(bh):
			var py: int = clampi(by - step, 0, 15)
			var px: int = clampi(bx + (lean if step >= bh / 2 else 0), 0, 15)
			var col := c_out if step == 0 else (c_dark if step < 3 else (c_mid if step < bh - 3 else c_hi))
			img.set_pixel(px, py, col)
			if step < bh - 2 and px + 1 < 16:
				img.set_pixel(px + 1, py, c_dark if step < 4 else c_mid)
	var sg_tex := ImageTexture.create_from_image(img)

	var tufts: Array[Dictionary] = []
	var offsets: Array[Vector3] = [
		Vector3(0.0, 0.02, 0.0),
		Vector3(-0.34, 0.02, -0.18),
		Vector3(0.34, 0.02, -0.14),
		Vector3(-0.26, 0.02, 0.26),
		Vector3(0.28, 0.02, 0.24),
	]
	for i in range(offsets.size()):
		var sp := Sprite3D.new()
		sp.texture = sg_tex
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.shaded = true
		sp.double_sided = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.pixel_size = 0.078 if i == 0 else 0.068
		sp.offset = Vector2(0.0, 7.8)
		sp.position = offsets[i]
		root.add_child(sp)
		tufts.append({ "node": sp, "base_pos": offsets[i], "phase": float(i) * 1.15 })

	# Animated flying pixel-art grass blades GPUParticles3D + bright emerald-gold phenomenon glow!
	var blades_gpu := _make_grass_blade_particles_3d(true)
	blades_gpu.position = Vector3(0.0, 0.56, 0.0)
	root.add_child(blades_gpu)

	var glint_light := HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.88, 0.0), Color(0.76, 1.0, 0.44), 1.65, 3.2)

	# Spatial rhythmic rustling-leaves AudioStreamPlayer3D loop!
	var rustle_sfx := AudioStreamPlayer3D.new()
	rustle_sfx.name = "ShakingGrassRustle3D"
	rustle_sfx.unit_size = 4.5
	rustle_sfx.max_distance = 16.0
	rustle_sfx.volume_db = -2.0
	if AudioManager != null:
		var r_stream := AudioManager.get_sfx_stream("shaking_grass_rustle")
		if r_stream != null:
			rustle_sfx.stream = r_stream
	root.add_child(rustle_sfx)
	sg.rustle_audio_active = true
	if rustle_sfx.stream != null and DisplayServer.get_name() != "headless":
		rustle_sfx.play()

	_shaking_grass_rig = {
		"node2d": sg,
		"root": root,
		"tufts": tufts,
		"blades_gpu": blades_gpu,
		"glint_light": glint_light,
		"rustle_sfx": rustle_sfx,
		"rustle_loop_t": 0.0,
	}


func _clear_shaking_grass_rig() -> void:
	if not _shaking_grass_rig.is_empty():
		var root := _shaking_grass_rig.get("root") as Node3D
		if is_instance_valid(root):
			root.queue_free()
		_shaking_grass_rig.clear()


func get_wild_creature_rig_for(creature: OverworldWildCreature) -> Dictionary:
	for entry in _wild_creature_pairs:
		if entry.get("node2d") == creature:
			return entry
	return {}


func get_active_shaking_grass_rig() -> Dictionary:
	return _shaking_grass_rig


func project_2d_pos_to_screen(pos_2d: Vector2, height_m: float = 1.55) -> Vector2:
	if not is_instance_valid(camera):
		return Vector2(192.0, 110.0)
	var p3 := _map_2d(pos_2d) + Vector3(0.0, height_m, 0.0)
	if camera.is_position_behind(p3):
		return Vector2(-999.0, -999.0)
	return camera.unproject_position(p3)


func _sync_wild_creatures_and_phenomena(delta: float) -> void:
	# 1. Sync visible roaming tall-grass creatures + Let's Go! Shiny 2.5s ambient twinkle
	for i in range(_wild_creature_pairs.size() - 1, -1, -1):
		var entry := _wild_creature_pairs[i]
		var raw_c: Variant = entry.get("node2d")
		var raw_rig: Variant = entry.get("rig")
		if not is_instance_valid(raw_c) or not is_instance_valid(raw_rig):
			if is_instance_valid(raw_rig):
				(raw_rig as Node3D).queue_free()
			_wild_creature_pairs.remove_at(i)
			continue
		var c := raw_c as OverworldWildCreature
		var rig := raw_rig as Node3D
		var p3 := _map_2d(c.position)
		var hop_y := absf(sin(c.hop_phase)) * (0.18 if c.is_moving else 0.04)
		rig.position = Vector3(p3.x, 0.0, p3.z)
		var bb := entry.get("billboard") as HD2DSpriteBillboard
		if is_instance_valid(bb):
			bb.position.y = hop_y
			if bb.sprite != null:
				var should_flip := c.facing_dir.x < -0.15
				bb.sprite.flip_h = should_flip
				if bb.sprite.material_override is ShaderMaterial:
					(bb.sprite.material_override as ShaderMaterial).set_shader_parameter("flip_x", 1.0 if should_flip else 0.0)
		var lgpu := entry.get("leaf_gpu") as GPUParticles3D
		if is_instance_valid(lgpu):
			lgpu.emitting = c.is_moving
		var al := entry.get("alert_sp") as Sprite3D
		if is_instance_valid(al):
			al.visible = c.is_alerted
			if al.visible:
				al.position.y = 1.54 + absf(sin(_anim_t * 10.0)) * 0.10
		if c.is_alpha:
			var al_l := entry.get("alpha_light") as OmniLight3D
			if is_instance_valid(al_l):
				al_l.light_energy = 1.75 + 0.55 * sin(_anim_t * 5.8)
		if c.is_shiny:
			var sl := entry.get("shiny_light") as OmniLight3D
			if is_instance_valid(sl):
				sl.light_energy = 1.45 + 0.35 * sin(_anim_t * 4.2)
			var tw_t: float = float(entry.get("twinkle_timer", 2.5)) - delta
			if tw_t <= 0.0:
				tw_t = 2.5
				c.twinkle_count += 1
				var tw_sfx := entry.get("twinkle_sfx") as AudioStreamPlayer3D
				if is_instance_valid(tw_sfx) and tw_sfx.stream != null and DisplayServer.get_name() != "headless":
					tw_sfx.play()
			entry["twinkle_timer"] = tw_t

	# 2. Animate active Gen 5 BW2 Shaking Grass Phenomenon (vigorous side-to-side shake + rustle loop)
	if not _shaking_grass_rig.is_empty():
		var raw_sg: Variant = _shaking_grass_rig.get("node2d")
		var raw_root: Variant = _shaking_grass_rig.get("root")
		if not is_instance_valid(raw_sg) or not is_instance_valid(raw_root):
			_clear_shaking_grass_rig()
		else:
			var sg := raw_sg as ShakingGrassNode
			if not sg.is_active:
				_clear_shaking_grass_rig()
				return
			var tufts: Array = _shaking_grass_rig.get("tufts", []) as Array
			for t_entry in tufts:
				var sp := (t_entry as Dictionary).get("node") as Sprite3D
				var base_p := (t_entry as Dictionary).get("base_pos", Vector3.ZERO) as Vector3
				var ph: float = float((t_entry as Dictionary).get("phase", 0.0))
				if is_instance_valid(sp):
					var shake := sin(_anim_t * 32.0 + ph)
					sp.position.x = base_p.x + shake * 0.14
					sp.position.y = base_p.y + absf(shake) * 0.08
					sp.rotation.z = shake * 0.24
			var gl := _shaking_grass_rig.get("glint_light") as OmniLight3D
			if is_instance_valid(gl):
				gl.light_energy = 0.85 + 0.40 * absf(sin(_anim_t * 6.5))
			var r_sfx := _shaking_grass_rig.get("rustle_sfx") as AudioStreamPlayer3D
			var r_t: float = float(_shaking_grass_rig.get("rustle_loop_t", 0.0)) + delta
			if r_t >= 1.15:
				r_t = 0.0
				if is_instance_valid(r_sfx) and r_sfx.stream != null and not r_sfx.playing and DisplayServer.get_name() != "headless":
					r_sfx.play()
			_shaking_grass_rig["rustle_loop_t"] = r_t


func _snap_camera_to_player() -> void:
	if not is_instance_valid(camera) or not is_instance_valid(player_billboard):
		return
	var pitch := deg_to_rad(_cam_pitch_deg)
	var offset := Vector3(0.0, sin(pitch) * _cam_dist, cos(pitch) * _cam_dist)
	var focus_lift := 0.95 if (zone_ref != null and zone_ref.zone_id in ["sparkcrag_city", "amberlink_hub"]) else 0.0
	var focus := player_billboard.position + Vector3(0.0, 0.55 + focus_lift, 0.0)
	camera.position = focus + offset
	camera.look_at(focus, Vector3.UP)


func _build_bike_dust_particles() -> void:
	## Subtle pixel-art dust-puff trail (GPUParticles3D) emitted behind the Bicycle rear wheel!
	_bike_dust_gpu = GPUParticles3D.new()
	_bike_dust_gpu.name = "BikeDustTrailGPU"
	_bike_dust_gpu.amount = 18
	_bike_dust_gpu.lifetime = 0.42
	_bike_dust_gpu.emitting = false
	_bike_dust_gpu.visibility_aabb = AABB(Vector3(-4.0, -1.0, -4.0), Vector3(8.0, 4.0, 8.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.14
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 58.0
	pm.gravity = Vector3(0.0, 0.45, 0.0)
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 0.95
	pm.scale_min = 0.55
	pm.scale_max = 1.15
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	grad.colors = PackedColorArray([
		Color(0.95, 0.90, 0.78, 0.85),
		Color(0.86, 0.80, 0.66, 0.55),
		Color(0.78, 0.72, 0.58, 0.0),
	])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp
	_bike_dust_gpu.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.36, 0.36)
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists("res://assets/vfx/bike_dust_puff.png"):
		mat.albedo_texture = ResourceLoader.load("res://assets/vfx/bike_dust_puff.png") as Texture2D
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = mat
	_bike_dust_gpu.draw_pass_1 = qm
	add_child(_bike_dust_gpu)


func get_bike_dust_particles() -> GPUParticles3D:
	return _bike_dust_gpu


func _build_night_fireflies() -> void:
	## Drifting warm firefly & amber ember motes (GPUParticles3D) floating over grass, berry trees & water
	## during Dusk & Night; fade smoothly out at Dawn!
	if zone_ref == null:
		return
	var w_m := float(zone_ref.map_tiles_w)
	var h_m := float(zone_ref.map_tiles_h)
	_night_fireflies = GPUParticles3D.new()
	_night_fireflies.name = "NightFireflyMotesGPU"
	_night_fireflies.position = Vector3(w_m * 0.5, 1.35, h_m * 0.5)
	_night_fireflies.amount = 72
	_night_fireflies.lifetime = 4.6
	_night_fireflies.preprocess = 1.8
	_night_fireflies.visibility_aabb = AABB(Vector3(-w_m * 0.6, -2.0, -h_m * 0.6), Vector3(w_m * 1.2, 6.0, h_m * 1.2))

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(w_m * 0.44, 1.05, h_m * 0.44)
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 110.0
	pmat.gravity = Vector3(0.0, 0.06, 0.0)
	pmat.initial_velocity_min = 0.12
	pmat.initial_velocity_max = 0.38
	pmat.scale_min = 0.75
	pmat.scale_max = 1.45
	pmat.turbulence_enabled = true
	pmat.turbulence_noise_strength = 0.45
	pmat.turbulence_noise_scale = 2.4
	_night_fireflies.process_material = pmat

	var qm := QuadMesh.new()
	qm.size = Vector2(0.11, 0.11)
	_night_firefly_mat = StandardMaterial3D.new()
	_night_firefly_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_night_firefly_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_night_firefly_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_night_firefly_mat.albedo_color = Color(1.0, 0.86, 0.36, 0.92)
	_night_firefly_mat.emission_enabled = true
	_night_firefly_mat.emission = Color("#FFB84D")
	_night_firefly_mat.emission_energy_multiplier = 1.85
	_night_firefly_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = _night_firefly_mat
	_night_fireflies.draw_pass_1 = qm
	add_child(_night_fireflies)
	_sync_time_of_day_visuals()


func _build_layered_ambient_particles() -> void:
	## 2-Layer HD-2D Parallax Ambient Particle System (Mid-Ground Biome Motes + Foreground Close-Plane Drift):
	## Golden pollen/petals, rising volcanic embers, coastal sea-mist, alpine snowflakes, or glowing rune sparks!
	if zone_ref == null:
		return
	if is_instance_valid(_ambient_parallax_root):
		_ambient_parallax_root.queue_free()
	_ambient_parallax_root = Node3D.new()
	_ambient_parallax_root.name = "LayeredParallaxAmbientParticles"
	add_child(_ambient_parallax_root)

	var zid := zone_ref.zone_id.strip_edges().to_lower()
	var mode := "pollen"
	var col := Color(1.0, 0.93, 0.62, 0.80)
	var emi_e := 1.65
	if zid in ["ashcradle", "caldera_flats", "caldera_arch", "rimwatch_camp"]:
		mode = "embers"
		col = Color(1.0, 0.54, 0.16, 0.92)
		emi_e = 2.45
	elif zid in ["frosthearth", "glacier_vault"]:
		mode = "snow"
		col = Color(0.92, 0.97, 1.0, 0.88)
		emi_e = 1.20
	elif zid in ["tideglass_cove", "prism_shoreline", "splice_port", "bogstilt", "route_rest_mirewatch", "helix_atoll"]:
		mode = "mist"
		col = Color(0.84, 0.96, 1.0, 0.62)
		emi_e = 1.35
	elif zid in ["storm_glass_lattice", "epoch_citadel", "apex_distortion_spire", "umbra_crypt", "kpg_central_spire"]:
		mode = "pollen"
		col = Color(0.68, 0.86, 1.0, 0.84)
		emi_e = 2.15

	var mote_tex := LightingManager.get_pixel_mote_texture(mode)
	var aabb := AABB(Vector3(-16.0, -3.0, -16.0), Vector3(32.0, 14.0, 32.0))
	for li in range(2):
		var is_fg := (li == 1)
		var gpu := GPUParticles3D.new()
		gpu.name = "ForegroundParallaxMotesGPU" if is_fg else "MidgroundAmbientMotesGPU"
		gpu.amount = 24 if is_fg else 52
		gpu.lifetime = 5.2 if is_fg else 4.4
		gpu.preprocess = 2.4
		gpu.visibility_aabb = aabb
		gpu.position = Vector3(0.0, 2.2 if is_fg else 1.5, 4.2 if is_fg else 0.0)

		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pmat.emission_box_extents = Vector3(9.5 if is_fg else 13.5, 1.8 if is_fg else 2.2, 3.8 if is_fg else 9.5)
		pmat.turbulence_enabled = true
		pmat.turbulence_noise_strength = 0.35 if mode == "mist" else 0.55
		pmat.turbulence_noise_scale = 2.0
		match mode:
			"embers":
				pmat.direction = Vector3(0.24, 1.0, 0.05).normalized()
				pmat.spread = 32.0
				pmat.gravity = Vector3(0.0, 0.36, 0.0)
				pmat.initial_velocity_min = 0.45
				pmat.initial_velocity_max = 1.15
			"snow":
				pmat.direction = Vector3(-0.22, -1.0, 0.08).normalized()
				pmat.spread = 22.0
				pmat.gravity = Vector3(0.0, -0.35, 0.0)
				pmat.initial_velocity_min = 0.65
				pmat.initial_velocity_max = 1.35
			"mist":
				pmat.direction = Vector3(0.65, 0.08, -0.15).normalized()
				pmat.spread = 28.0
				pmat.gravity = Vector3(0.0, 0.02, 0.0)
				pmat.initial_velocity_min = 0.30
				pmat.initial_velocity_max = 0.72
			_:
				pmat.direction = Vector3(0.32, 0.14, 0.08).normalized()
				pmat.spread = 54.0
				pmat.gravity = Vector3(0.0, 0.04, 0.0)
				pmat.initial_velocity_min = 0.18
				pmat.initial_velocity_max = 0.52
		pmat.scale_min = 1.15 if is_fg else 0.75
		pmat.scale_max = 1.75 if is_fg else 1.25
		gpu.process_material = pmat

		var qm := QuadMesh.new()
		var base_sz := 0.28 if mode == "mist" else 0.13
		qm.size = Vector2(base_sz, base_sz) * (1.28 if is_fg else 1.0)
		var smat := StandardMaterial3D.new()
		smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		smat.albedo_texture = mote_tex
		smat.albedo_color = Color(col.r, col.g, col.b, col.a * (0.62 if is_fg else 0.90))
		smat.emission_enabled = true
		smat.emission = Color(col.r, col.g, col.b)
		smat.emission_energy_multiplier = emi_e * (0.85 if is_fg else 1.0)
		qm.material = smat
		gpu.draw_pass_1 = qm
		_ambient_parallax_root.add_child(gpu)


func _make_pixel_weather_tex(kind: String) -> ImageTexture:
	## Crisp TEXTURE_FILTER_NEAREST procedural pixel-art particle textures for Ash, Rain, Splash Rings & Amber Shards!
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	match kind:
		"ash":
			var c_a := Color(0.74, 0.72, 0.70, 0.90)
			var c_b := Color(0.52, 0.50, 0.48, 0.85)
			for p in [Vector2i(6, 6), Vector2i(7, 6), Vector2i(8, 7), Vector2i(6, 7), Vector2i(7, 8), Vector2i(9, 7)]:
				img.set_pixel(p.x, p.y, c_a if (p.x + p.y) % 2 == 0 else c_b)
		"ember":
			var c_hi := Color(1.0, 0.86, 0.34, 1.0)
			var c_mid := Color(1.0, 0.38, 0.14, 0.95)
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					if absi(dx) + absi(dy) <= 2:
						img.set_pixel(8 + dx, 8 + dy, c_hi if (absi(dx) + absi(dy) <= 1) else c_mid)
		"rain":
			# Angled pixel rain streak (1px-2px crisp cyan-silver streak)
			for i in range(1, 15):
				var rx := clampi(11 - int(i * 0.35), 1, 14)
				var alpha := clampf(1.0 - absf(float(i) - 7.5) / 8.0, 0.25, 0.92)
				img.set_pixel(rx, i, Color(0.76, 0.93, 1.0, alpha))
				if i >= 4 and i <= 11:
					img.set_pixel(clampi(rx + 1, 0, 15), i, Color(0.92, 0.98, 1.0, alpha * 0.72))
		"splash":
			# Concentric crisp pixel splash ring on cobblestones!
			for y in range(16):
				for x in range(16):
					var d := Vector2(float(x) - 7.5, float(y) - 7.5).length()
					if d >= 4.4 and d <= 6.2:
						img.set_pixel(x, y, Color(0.84, 0.96, 1.0, 0.80))
					elif d >= 1.6 and d <= 2.6:
						img.set_pixel(x, y, Color(0.94, 0.99, 1.0, 0.65))
		"amber_shard":
			# Wind-swept golden amber crystal shard + crackling cyan rim
			var g_hi := Color(1.0, 0.92, 0.48, 1.0)
			var g_mid := Color(1.0, 0.66, 0.14, 0.96)
			var g_cy := Color(0.32, 0.94, 1.0, 0.90)
			for i in range(2, 14):
				var sx := clampi(13 - i, 1, 14)
				img.set_pixel(sx, i, g_hi if (i >= 5 and i <= 10) else g_mid)
				if sx + 1 < 15:
					img.set_pixel(sx + 1, i, g_mid)
				if i in [4, 11] and sx > 1:
					img.set_pixel(sx - 1, i, g_cy)
	return ImageTexture.create_from_image(img)


func _build_dynamic_weather_vfx() -> void:
	## Dynamic GPUParticles3D weather systems (Volcanic Ashfall, Tropical Rain + Ground Splashes,
	## Amber Storm Shards + Storm Rain) plus glossy reflective rain puddle decals on cobblestones!
	if zone_ref == null:
		return
	_weather_vfx_root = Node3D.new()
	_weather_vfx_root.name = "DynamicWeatherVFXRoot"
	add_child(_weather_vfx_root)

	var aabb := AABB(Vector3(-18.0, -4.0, -18.0), Vector3(36.0, 18.0, 36.0))

	# 1A. Volcanic Ashfall — drifting grey pixel ash flakes
	_weather_ash_gpu = GPUParticles3D.new()
	_weather_ash_gpu.name = "WeatherAshfallFlakesGPU"
	_weather_ash_gpu.position = Vector3(0.0, 4.4, 0.0)
	_weather_ash_gpu.amount = 290
	_weather_ash_gpu.lifetime = 4.2
	_weather_ash_gpu.preprocess = 2.6
	_weather_ash_gpu.visibility_aabb = aabb
	var ash_pm := ParticleProcessMaterial.new()
	ash_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	ash_pm.emission_box_extents = Vector3(11.8, 3.6, 9.8)
	ash_pm.direction = Vector3(-0.45, -1.0, 0.15).normalized()
	ash_pm.spread = 24.0
	ash_pm.gravity = Vector3(-0.45, -0.75, 0.12)
	ash_pm.initial_velocity_min = 0.85
	ash_pm.initial_velocity_max = 1.95
	ash_pm.scale_min = 0.85
	ash_pm.scale_max = 1.60
	ash_pm.turbulence_enabled = true
	ash_pm.turbulence_noise_strength = 0.65
	_weather_ash_gpu.process_material = ash_pm
	var ash_qm := QuadMesh.new()
	ash_qm.size = Vector2(0.24, 0.24)
	var ash_mat := StandardMaterial3D.new()
	ash_mat.albedo_texture = _make_pixel_weather_tex("ash")
	ash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	ash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ash_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ash_mat.albedo_color = Color(0.92, 0.88, 0.84, 0.92)
	ash_qm.material = ash_mat
	_weather_ash_gpu.draw_pass_1 = ash_qm
	_weather_vfx_root.add_child(_weather_ash_gpu)

	# 1B. Volcanic Ashfall — occasional glowing crimson-amber ember sparks
	_weather_ember_gpu = GPUParticles3D.new()
	_weather_ember_gpu.name = "WeatherAshfallEmbersGPU"
	_weather_ember_gpu.position = Vector3(0.0, 2.8, 0.0)
	_weather_ember_gpu.amount = 105
	_weather_ember_gpu.lifetime = 3.0
	_weather_ember_gpu.preprocess = 1.8
	_weather_ember_gpu.visibility_aabb = aabb
	var emb_pm := ParticleProcessMaterial.new()
	emb_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	emb_pm.emission_box_extents = Vector3(11.8, 2.8, 9.8)
	emb_pm.direction = Vector3(-0.65, 0.35, 0.18).normalized()
	emb_pm.spread = 32.0
	emb_pm.gravity = Vector3(-0.35, 0.25, 0.08)
	emb_pm.initial_velocity_min = 1.1
	emb_pm.initial_velocity_max = 2.6
	emb_pm.scale_min = 0.90
	emb_pm.scale_max = 1.55
	_weather_ember_gpu.process_material = emb_pm
	var emb_qm := QuadMesh.new()
	emb_qm.size = Vector2(0.20, 0.20)
	var emb_mat := StandardMaterial3D.new()
	emb_mat.albedo_texture = _make_pixel_weather_tex("ember")
	emb_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	emb_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	emb_mat.emission_enabled = true
	emb_mat.emission = Color("#FF6A22")
	emb_mat.emission_energy_multiplier = 2.10
	emb_qm.material = emb_mat
	_weather_ember_gpu.draw_pass_1 = emb_qm
	_weather_vfx_root.add_child(_weather_ember_gpu)

	# 2A. Tropical Rain — crisp angled pixel-art rain streaks
	_weather_rain_gpu = GPUParticles3D.new()
	_weather_rain_gpu.name = "WeatherTropicalRainGPU"
	_weather_rain_gpu.position = Vector3(0.0, 8.2, 0.0)
	_weather_rain_gpu.amount = 340
	_weather_rain_gpu.lifetime = 0.80
	_weather_rain_gpu.preprocess = 0.8
	_weather_rain_gpu.visibility_aabb = aabb
	var rain_pm := ParticleProcessMaterial.new()
	rain_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	rain_pm.emission_box_extents = Vector3(13.0, 1.4, 11.0)
	rain_pm.direction = Vector3(-0.32, -1.0, 0.08).normalized()
	rain_pm.spread = 3.0
	rain_pm.gravity = Vector3(-1.1, -5.2, 0.0)
	rain_pm.initial_velocity_min = 10.8
	rain_pm.initial_velocity_max = 14.2
	_weather_rain_gpu.process_material = rain_pm
	var rain_qm := QuadMesh.new()
	rain_qm.size = Vector2(0.11, 0.78)
	var rain_mat := StandardMaterial3D.new()
	rain_mat.albedo_texture = _make_pixel_weather_tex("rain")
	rain_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rain_mat.albedo_color = Color(0.84, 0.96, 1.0, 0.68)
	rain_qm.material = rain_mat
	_weather_rain_gpu.draw_pass_1 = rain_qm
	_weather_vfx_root.add_child(_weather_rain_gpu)

	# 2B. Tropical Rain — subtle translucent ground splash ripple rings on wet cobblestones!
	_weather_splash_gpu = GPUParticles3D.new()
	_weather_splash_gpu.name = "WeatherRainSplashesGPU"
	_weather_splash_gpu.position = Vector3(0.0, 0.11, 0.0)
	_weather_splash_gpu.amount = 68
	_weather_splash_gpu.lifetime = 0.36
	_weather_splash_gpu.preprocess = 0.3
	_weather_splash_gpu.visibility_aabb = aabb
	var spl_pm := ParticleProcessMaterial.new()
	spl_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spl_pm.emission_box_extents = Vector3(11.5, 0.02, 9.5)
	spl_pm.direction = Vector3(0.0, 1.0, 0.0)
	spl_pm.gravity = Vector3.ZERO
	spl_pm.initial_velocity_min = 0.0
	spl_pm.initial_velocity_max = 0.04
	spl_pm.scale_min = 0.55
	spl_pm.scale_max = 1.10
	var spl_grad := Gradient.new()
	spl_grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	spl_grad.colors = PackedColorArray([Color(0.86, 0.97, 1.0, 0.55), Color(0.82, 0.95, 1.0, 0.34), Color(0.82, 0.95, 1.0, 0.0)])
	var spl_ramp := GradientTexture1D.new()
	spl_ramp.gradient = spl_grad
	spl_pm.color_ramp = spl_ramp
	_weather_splash_gpu.process_material = spl_pm
	var spl_qm := PlaneMesh.new()
	spl_qm.size = Vector2(0.28, 0.28)
	var spl_mat := StandardMaterial3D.new()
	spl_mat.albedo_texture = _make_pixel_weather_tex("splash")
	spl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spl_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spl_mat.vertex_color_use_as_albedo = true
	spl_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spl_mat.albedo_color = Color(0.88, 0.98, 1.0, 0.72)
	spl_qm.material = spl_mat
	_weather_splash_gpu.draw_pass_1 = spl_qm
	_weather_vfx_root.add_child(_weather_splash_gpu)

	# 3A. Amber Storm — fast-driving wind-swept golden amber shards & crackling static motes!
	_weather_storm_shards_gpu = GPUParticles3D.new()
	_weather_storm_shards_gpu.name = "WeatherAmberStormShardsGPU"
	_weather_storm_shards_gpu.position = Vector3(3.5, 3.6, 0.0)
	_weather_storm_shards_gpu.amount = 190
	_weather_storm_shards_gpu.lifetime = 1.65
	_weather_storm_shards_gpu.preprocess = 1.2
	_weather_storm_shards_gpu.visibility_aabb = aabb
	var sh_pm := ParticleProcessMaterial.new()
	sh_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sh_pm.emission_box_extents = Vector3(13.0, 3.6, 11.0)
	sh_pm.direction = Vector3(-1.0, -0.45, 0.16).normalized()
	sh_pm.spread = 14.0
	sh_pm.gravity = Vector3(-2.6, -1.2, 0.25)
	sh_pm.initial_velocity_min = 6.2
	sh_pm.initial_velocity_max = 10.8
	sh_pm.scale_min = 0.85
	sh_pm.scale_max = 1.55
	_weather_storm_shards_gpu.process_material = sh_pm
	var sh_qm := QuadMesh.new()
	sh_qm.size = Vector2(0.32, 0.32)
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = _make_pixel_weather_tex("amber_shard")
	sh_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sh_mat.emission_enabled = true
	sh_mat.emission = Color("#FFB830")
	sh_mat.emission_energy_multiplier = 2.15
	sh_qm.material = sh_mat
	_weather_storm_shards_gpu.draw_pass_1 = sh_qm
	_weather_vfx_root.add_child(_weather_storm_shards_gpu)

	# 3B. Amber Storm — fast slanted storm rain streaks
	_weather_storm_rain_gpu = GPUParticles3D.new()
	_weather_storm_rain_gpu.name = "WeatherAmberStormRainGPU"
	_weather_storm_rain_gpu.position = Vector3(3.0, 8.4, 0.0)
	_weather_storm_rain_gpu.amount = 290
	_weather_storm_rain_gpu.lifetime = 0.66
	_weather_storm_rain_gpu.preprocess = 0.6
	_weather_storm_rain_gpu.visibility_aabb = aabb
	var srain_pm := ParticleProcessMaterial.new()
	srain_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	srain_pm.emission_box_extents = Vector3(14.0, 1.4, 11.0)
	srain_pm.direction = Vector3(-0.62, -1.0, 0.12).normalized()
	srain_pm.spread = 3.5
	srain_pm.gravity = Vector3(-2.8, -6.8, 0.0)
	srain_pm.initial_velocity_min = 14.0
	srain_pm.initial_velocity_max = 18.0
	_weather_storm_rain_gpu.process_material = srain_pm
	var srain_qm := QuadMesh.new()
	srain_qm.size = Vector2(0.11, 0.84)
	var srain_mat := StandardMaterial3D.new()
	srain_mat.albedo_texture = _make_pixel_weather_tex("rain")
	srain_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	srain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	srain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	srain_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	srain_mat.albedo_color = Color(0.95, 0.88, 0.72, 0.62)
	srain_qm.material = srain_mat
	_weather_storm_rain_gpu.draw_pass_1 = srain_qm
	_weather_vfx_root.add_child(_weather_storm_rain_gpu)

	# 4. Glacial Ridge Alpine Snowfall — gentle drifting 16-bit pixel snowflakes (NEVER rain streaks over snow!)
	_weather_snow_gpu = GPUParticles3D.new()
	_weather_snow_gpu.name = "WeatherGlacialSnowGPU"
	_weather_snow_gpu.position = Vector3(0.0, 6.2, 0.0)
	_weather_snow_gpu.amount = 240
	_weather_snow_gpu.lifetime = 4.6
	_weather_snow_gpu.preprocess = 2.4
	_weather_snow_gpu.visibility_aabb = aabb
	var snow_pm := ParticleProcessMaterial.new()
	snow_pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	snow_pm.emission_box_extents = Vector3(13.0, 2.2, 11.0)
	snow_pm.direction = Vector3(-0.28, -1.0, 0.14).normalized()
	snow_pm.spread = 22.0
	snow_pm.gravity = Vector3(-0.22, -0.58, 0.08)
	snow_pm.initial_velocity_min = 0.75
	snow_pm.initial_velocity_max = 1.65
	snow_pm.scale_min = 0.65
	snow_pm.scale_max = 1.25
	snow_pm.turbulence_enabled = true
	snow_pm.turbulence_noise_strength = 0.75
	_weather_snow_gpu.process_material = snow_pm
	var snow_qm := QuadMesh.new()
	snow_qm.size = Vector2(0.11, 0.11)
	var snow_mat := StandardMaterial3D.new()
	snow_mat.albedo_texture = _make_pixel_snow_tex()
	snow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	snow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	snow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	snow_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	snow_mat.albedo_color = Color(0.95, 0.99, 1.0, 0.94)
	snow_qm.material = snow_mat
	_weather_snow_gpu.draw_pass_1 = snow_qm
	_weather_vfx_root.add_child(_weather_snow_gpu)

	# Glossy rain puddles along Basalt Haven plaza cobblestones catching lantern & sky reflections during rain!
	_rain_puddles.clear()
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.albedo_color = Color(0.32, 0.48, 0.56, 0.48)
	puddle_mat.roughness = 0.12
	puddle_mat.metallic = 0.42
	puddle_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var puddle_spots: Array[Array] = [
		[Vector3(24.6, 0.072, 16.5), Vector2(1.45, 0.92)],
		[Vector3(29.2, 0.072, 15.8), Vector2(1.65, 1.05)],
		[Vector3(21.4, 0.072, 14.2), Vector2(1.30, 0.82)],
		[Vector3(32.0, 0.072, 16.8), Vector2(1.50, 0.96)],
		[Vector3(19.5, 0.072, 18.8), Vector2(1.38, 0.88)],
	]
	if zone_ref.zone_id == "basalt_haven":
		for ps in puddle_spots:
			var pmi := MeshInstance3D.new()
			var cmesh := CylinderMesh.new()
			cmesh.top_radius = 0.5
			cmesh.bottom_radius = 0.5
			cmesh.height = 0.01
			cmesh.radial_segments = 12
			pmi.mesh = cmesh
			var sz2: Vector2 = ps[1] as Vector2
			pmi.scale = Vector3(sz2.x, 1.0, sz2.y)
			pmi.position = ps[0] as Vector3
			pmi.material_override = puddle_mat
			pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pmi.visible = false
			add_child(pmi)
			_rain_puddles.append(pmi)

	_sync_time_of_day_visuals()


func _sync_time_of_day_visuals() -> void:
	var st: Dictionary = {}
	if TimeOfDayManager != null:
		if _use_dynamic_tod and is_instance_valid(_world_env) and is_instance_valid(_sun_light):
			st = TimeOfDayManager.apply_to_world_and_sun(_world_env, _sun_light)
		else:
			st = TimeOfDayManager.sample_lighting_state()

	# Layer Dynamic Weather smoothly ON TOP of TimeOfDayManager (never clobbering Dawn/Dusk/Night!)
	var w_ov: Dictionary = {}
	if WeatherManager != null:
		if _use_dynamic_tod and is_instance_valid(_world_env) and is_instance_valid(_sun_light):
			w_ov = WeatherManager.apply_weather_to_world_and_sun(_world_env, _sun_light)
			# Applied after the clock and weather reset the preset each frame.
			_world_env.environment.fog_density *= 0.55
			_world_env.environment.ambient_light_energy *= 0.78
			_sun_light.light_energy *= 1.12
		else:
			w_ov = WeatherManager.get_blended_lighting_overlay()

	# Keep weather & layered parallax ambient GPUParticles3D centered smoothly on the active player plane!
	if is_instance_valid(_weather_vfx_root):
		if is_instance_valid(player_billboard):
			_weather_vfx_root.position = Vector3(player_billboard.position.x, 0.0, player_billboard.position.z)
		elif zone_ref != null:
			_weather_vfx_root.position = Vector3(float(zone_ref.map_tiles_w) * 0.5, 0.0, float(zone_ref.map_tiles_h) * 0.5)
	if is_instance_valid(_ambient_parallax_root):
		if is_instance_valid(player_billboard):
			_ambient_parallax_root.position = Vector3(player_billboard.position.x, 0.0, player_billboard.position.z)
		elif zone_ref != null:
			_ambient_parallax_root.position = Vector3(float(zone_ref.map_tiles_w) * 0.5, 0.0, float(zone_ref.map_tiles_h) * 0.5)

	var muted: bool = WeatherManager != null and WeatherManager.is_interior_muted
	var is_snow_zone: bool = zone_ref != null and zone_ref.zone_id in ["frosthearth", "glacier_vault"]
	var ash_w: float = 0.0 if muted else float(w_ov.get("ash_weight", 0.0))
	var rain_w: float = 0.0 if (muted or is_snow_zone) else float(w_ov.get("rain_weight", 0.0))
	var storm_w: float = 0.0 if muted else float(w_ov.get("storm_weight", 0.0))
	var snow_on: bool = (not muted) and is_snow_zone

	if is_instance_valid(_weather_ash_gpu):
		_weather_ash_gpu.emitting = ash_w > 0.05
		_weather_ash_gpu.visible = ash_w > 0.02
	if is_instance_valid(_weather_ember_gpu):
		_weather_ember_gpu.emitting = ash_w > 0.05
		_weather_ember_gpu.visible = ash_w > 0.02
	if is_instance_valid(_weather_rain_gpu):
		_weather_rain_gpu.emitting = (rain_w > 0.05 and storm_w < 0.5)
		_weather_rain_gpu.visible = (rain_w > 0.02 and storm_w < 0.5)
	if is_instance_valid(_weather_splash_gpu):
		_weather_splash_gpu.emitting = (rain_w > 0.05 or (storm_w > 0.20 and not is_snow_zone))
		_weather_splash_gpu.visible = (rain_w > 0.02 or (storm_w > 0.10 and not is_snow_zone))
	if is_instance_valid(_weather_storm_shards_gpu):
		_weather_storm_shards_gpu.emitting = storm_w > 0.05
		_weather_storm_shards_gpu.visible = storm_w > 0.02
	if is_instance_valid(_weather_storm_rain_gpu):
		_weather_storm_rain_gpu.emitting = (storm_w > 0.05 and not is_snow_zone)
		_weather_storm_rain_gpu.visible = (storm_w > 0.02 and not is_snow_zone)
	if is_instance_valid(_weather_snow_gpu):
		_weather_snow_gpu.emitting = snow_on
		_weather_snow_gpu.visible = snow_on

	# Lower ground & cobblestone roughness cleanly (0.35-0.45) in Tropical Rain / Amber Storm for wet lantern reflections!
	var gr_ov: float = -1.0 if (muted or is_snow_zone) else float(w_ov.get("ground_roughness", -1.0))
	if _road_mat != null:
		_road_mat.set_shader_parameter("wetness", 1.0 if gr_ov >= 0.0 else 0.0)
	if _ground_mat != null:
		var target_r := clampf(gr_ov + 0.08, 0.42, 0.94) if gr_ov >= 0.0 else 0.94
		if _ground_mat is ShaderMaterial:
			(_ground_mat as ShaderMaterial).set_shader_parameter("roughness_val", target_r)
		elif _ground_mat is StandardMaterial3D:
			(_ground_mat as StandardMaterial3D).roughness = target_r
	var show_puddles := (not muted) and (rain_w > 0.25 or storm_w > 0.25)
	for pm_n in _rain_puddles:
		if is_instance_valid(pm_n):
			pm_n.visible = show_puddles

	# Awning / shelter acoustic attenuation check during rain
	if WeatherManager != null and not muted and is_instance_valid(zone_ref) and is_instance_valid(zone_ref.player):
		var sheltered := false
		for sp2 in _building_shelter_pts_2d:
			if zone_ref.player.global_position.distance_to(sp2) <= 28.0:
				sheltered = true
				break
		WeatherManager.set_under_shelter(sheltered)

	var ff_alpha: float = float(st.get("firefly_alpha", 0.0)) * (1.0 - maxf(rain_w * 0.75, storm_w * 0.85))
	if is_instance_valid(_night_fireflies):
		_night_fireflies.emitting = ff_alpha > 0.04
		_night_fireflies.visible = ff_alpha > 0.01
		if _night_firefly_mat != null:
			_night_firefly_mat.albedo_color = Color(1.0, 0.86, 0.36, clampf(ff_alpha * 0.92, 0.0, 0.95))
			_night_firefly_mat.emission_energy_multiplier = lerpf(0.0, 1.95, ff_alpha)

	var day_fac: float = float(st.get("daylight_factor", 1.0)) * (1.0 - maxf(rain_w, storm_w) * 0.85)
	var is_volcanic_or_crystal := zone_ref != null and zone_ref.zone_id in ["ashcradle", "caldera_flats", "caldera_arch", "storm_glass_lattice", "apex_distortion_spire", "umbra_crypt"]
	for shaft in _volumetric_godrays:
		if is_instance_valid(shaft):
			shaft.visible = true if is_volcanic_or_crystal else (day_fac > 0.14)
	if is_instance_valid(north_gate_arch):
		north_gate_arch.set_dusk_factor(1.0 - day_fac)

	_sync_player_and_follower_night_lights(day_fac)
	_sync_overworld_sprite_rim_lighting(st, day_fac)


func _sync_overworld_sprite_rim_lighting(st: Dictionary, day_fac: float) -> void:
	## Grounds EVERY Overworld character, NPC, follower, and creature into the live biome & time-of-day
	## lighting (sunlight, moonlight, molten lava under-glow, campfires, lanterns, crystals — zero sticker look!).
	var zid := zone_ref.zone_id.strip_edges().to_lower() if zone_ref != null else ""
	var night_w := clampf(1.0 - day_fac, 0.0, 1.0)
	var sun_col: Color = st.get("sun_color", Color(1.0, 0.95, 0.84)) as Color
	var amb_col: Color = st.get("ambient_color", Color(0.84, 0.88, 0.96)) as Color

	var env_tint := Color(1.0, 0.98, 0.94).lerp(Color(0.58, 0.68, 0.96), night_w)
	var env_mix := lerpf(0.16, 0.44, night_w)
	var sun_rim_col := sun_col.lerp(Color("#88A8FF"), night_w)
	var sun_rim_str := lerpf(0.56, 0.62, night_w)
	var sun_rim_dir := Vector2(0.72, -0.70) if day_fac >= 0.35 else Vector2(-0.62, -0.78)
	var loc_rim_col := Color("#FFB048")
	var loc_rim_str := 0.56 * night_w
	var loc_rim_dir := Vector2(-0.35, 0.85)
	var sh_tint := Color(0.06, 0.08, 0.16, 1.0).lerp(Color(0.03, 0.05, 0.14, 1.0), night_w)

	if zid in ["ashcradle", "caldera_flats", "caldera_arch", "rimwatch_camp"]:
		# Molten magma under-glow + moody volcanic ambient grounding (eliminates white sticker look at night!)
		env_tint = Color(0.94, 0.74, 0.64).lerp(Color(0.74, 0.52, 0.56), night_w)
		env_mix = lerpf(0.28, 0.48, night_w)
		sun_rim_col = Color("#FFB868").lerp(Color("#8CA6FF"), night_w)
		sun_rim_str = 0.58
		loc_rim_col = Color("#FF6A1E")
		loc_rim_str = lerpf(0.78, 1.15, night_w)
		loc_rim_dir = Vector2(0.0, 1.0) # Blazing upward lava bounce!
		sh_tint = Color(0.10, 0.04, 0.08, 1.0)
	elif zid in ["frosthearth", "glacier_vault"]:
		env_tint = Color(0.86, 0.94, 1.0).lerp(Color(0.54, 0.72, 0.98), night_w)
		env_mix = lerpf(0.20, 0.44, night_w)
		sun_rim_col = Color("#D6F4FF")
		sun_rim_str = 0.64
		loc_rim_col = Color("#7CEEFF")
		loc_rim_str = 0.42
		loc_rim_dir = Vector2(0.0, 1.0)
	elif zid in ["storm_glass_lattice", "apex_distortion_spire", "umbra_crypt"]:
		env_tint = Color(0.74, 0.82, 0.98)
		env_mix = 0.38
		sun_rim_col = Color("#8CEEFF") if zid == "storm_glass_lattice" else Color("#CE90FF")
		sun_rim_str = 0.68
		loc_rim_col = Color("#46D8FF") if zid == "storm_glass_lattice" else Color("#B858FF")
		loc_rim_str = 0.62
		loc_rim_dir = Vector2(0.0, 1.0)
	elif zid in ["tideglass_cove", "prism_shoreline", "splice_port", "helix_atoll"]:
		env_tint = Color(0.95, 0.99, 1.0).lerp(Color(0.54, 0.70, 0.94), night_w)
		env_mix = lerpf(0.16, 0.42, night_w)
		sun_rim_col = Color("#FFF4D2").lerp(Color("#8AB4FF"), night_w)
		sun_rim_str = 0.60
		loc_rim_col = Color("#5CE6FF").lerp(Color("#FFB85C"), night_w)
		loc_rim_str = lerpf(0.34, 0.58, night_w)
		loc_rim_dir = Vector2(0.55, 0.82)
	elif zid in ["fernwood_canopy", "route_rest_canopy", "bogstilt", "route_rest_mirewatch"]:
		env_tint = Color(0.86, 0.96, 0.84).lerp(Color(0.46, 0.64, 0.72), night_w)
		env_mix = lerpf(0.22, 0.44, night_w)
		sun_rim_col = Color("#D8FFA8").lerp(Color("#84C4FF"), night_w)
		sun_rim_str = 0.56
	else:
		# Subtle ambient hue influence for Basalt Haven / Route 1 / Ochre Town
		env_tint = env_tint.lerp(amb_col, 0.16)

	# Ground 100% of ALL HD2DSpriteBillboard actors in this stage (including cameos, Champions, Wardens, wild creatures & NPCs!)
	if is_inside_tree():
		for node_bb in get_tree().get_nodes_in_group("hd2d_sprite_billboards"):
			if node_bb is HD2DSpriteBillboard and is_ancestor_of(node_bb):
				(node_bb as HD2DSpriteBillboard).apply_environment_lighting(env_tint, env_mix, sun_rim_col, sun_rim_str, sun_rim_dir, loc_rim_col, loc_rim_str, loc_rim_dir, sh_tint)
	else:
		if is_instance_valid(player_billboard):
			player_billboard.apply_environment_lighting(env_tint, env_mix, sun_rim_col, sun_rim_str, sun_rim_dir, loc_rim_col, loc_rim_str, loc_rim_dir, sh_tint)
		if is_instance_valid(follower_billboard):
			follower_billboard.apply_environment_lighting(env_tint, env_mix, sun_rim_col, sun_rim_str, sun_rim_dir, loc_rim_col, loc_rim_str, loc_rim_dir, sh_tint)


static func _get_fire_halo_tex_3d() -> ImageTexture:
	if _fire_halo_tex_3d != null:
		return _fire_halo_tex_3d
	var sz: int = 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c: float = (float(sz) - 1.0) * 0.5
	var r_max: float = float(sz) * 0.48
	for y in range(sz):
		for x in range(sz):
			var d: float = Vector2(float(x) - c, float(y) - c).length() / r_max
			if d >= 1.0:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			else:
				# Crisp layered pixel-art ember glow rings (no fuzzy blur artifacts)
				var a: float = 0.0
				var col := Color("#FF8822")
				if d <= 0.28:
					col = Color("#FFF0A6")
					a = 0.88
				elif d <= 0.52:
					col = Color("#FFB240")
					a = 0.52
				elif d <= 0.78:
					col = Color("#FF7D20")
					a = 0.24
				else:
					col = Color("#E85814")
					a = 0.09
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	_fire_halo_tex_3d = ImageTexture.create_from_image(img)
	return _fire_halo_tex_3d


func _attach_follower_fire_glow_3d() -> void:
	if not is_instance_valid(follower_billboard):
		return
	_follower_fire_light = OmniLight3D.new()
	_follower_fire_light.name = "FireFollowerGlowLight3D"
	_follower_fire_light.light_color = Color("#FF922E")
	_follower_fire_light.light_energy = 0.0
	_follower_fire_light.omni_range = 2.95
	_follower_fire_light.omni_attenuation = 1.32
	_follower_fire_light.position = Vector3(-0.34, 0.58, 0.22)
	_follower_fire_light.visible = false
	follower_billboard.add_child(_follower_fire_light)

	_follower_fire_halo = Sprite3D.new()
	_follower_fire_halo.name = "FireFollowerHalo3D"
	_follower_fire_halo.texture = _get_fire_halo_tex_3d()
	_follower_fire_halo.pixel_size = 0.032
	_follower_fire_halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_follower_fire_halo.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_follower_fire_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_follower_fire_halo.position = Vector3(-0.32, 0.54, -0.06)
	_follower_fire_halo.visible = false
	_follower_fire_halo_mat = StandardMaterial3D.new()
	_follower_fire_halo_mat.albedo_texture = _follower_fire_halo.texture
	_follower_fire_halo_mat.albedo_color = Color(1.0, 0.88, 0.56, 0.0)
	_follower_fire_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_follower_fire_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_follower_fire_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_follower_fire_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_follower_fire_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_follower_fire_halo_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_follower_fire_halo_mat.render_priority = 6
	_follower_fire_halo.material_override = _follower_fire_halo_mat
	follower_billboard.add_child(_follower_fire_halo)


func _sync_player_and_follower_night_lights(day_fac: float) -> void:
	var dusk_w: float = clampf(1.0 - day_fac, 0.0, 1.0)
	if TimeOfDayManager != null and TimeOfDayManager.is_dusk_lights_on:
		dusk_w = maxf(dusk_w, 0.72)

	# 1. Player ambient nighttime lantern (+18% wider radius so player & nearby follower read clearly on dark stone)
	if is_instance_valid(_player_lantern_light):
		var show_p_light: bool = dusk_w > 0.04 and is_instance_valid(player_billboard) and player_billboard.visible
		_player_lantern_light.visible = show_p_light
		if show_p_light:
			_player_lantern_light.omni_range = PLAYER_LANTERN_BASE_RANGE_M * PLAYER_LANTERN_RADIUS_BOOST
			_player_lantern_light.light_energy = (1.28 + sin(_anim_t * 2.5) * 0.06) * dusk_w
		else:
			_player_lantern_light.light_energy = 0.0

	# 2. Fire-type follower warm tail-flame glow (e.g., Kindlony!) activating smoothly during dusk/night
	var is_fire_fol: bool = false
	if zone_ref != null and is_instance_valid(zone_ref.follower):
		is_fire_fol = zone_ref.follower.is_fire_type_follower() and (not zone_ref.follower.is_recalled_in_orb)
	var show_f_glow: bool = is_fire_fol and dusk_w > 0.04 and is_instance_valid(follower_billboard) and follower_billboard.visible
	var tail_side: float = 1.0 if (is_instance_valid(follower_billboard) and is_instance_valid(follower_billboard.sprite) and follower_billboard.sprite.flip_h) else -1.0

	if is_instance_valid(_follower_fire_light):
		_follower_fire_light.visible = show_f_glow
		if show_f_glow:
			_follower_fire_light.position = Vector3(0.32 * tail_side, 0.58, 0.24)
			_follower_fire_light.light_energy = (1.55 + sin(_anim_t * 6.4) * 0.14) * dusk_w
		else:
			_follower_fire_light.light_energy = 0.0
	if is_instance_valid(_follower_fire_halo):
		_follower_fire_halo.visible = show_f_glow
		if show_f_glow:
			var pulse_s: float = 1.0 + sin(_anim_t * 6.4) * 0.07
			_follower_fire_halo.position = Vector3(0.28 * tail_side, 0.52, -0.05)
			_follower_fire_halo.scale = Vector3(pulse_s, pulse_s, 1.0)
			if _follower_fire_halo_mat != null:
				_follower_fire_halo_mat.albedo_color = Color(1.0, 0.86, 0.50, clampf(0.66 * dusk_w, 0.0, 0.72))
	if is_instance_valid(follower_billboard) and is_instance_valid(follower_billboard.sprite):
		var target_mod: Color = Color.WHITE.lerp(Color(1.30, 1.12, 0.96, 1.0), dusk_w * 0.72) if show_f_glow else Color.WHITE
		follower_billboard.base_modulate = target_mod
		follower_billboard.sprite.modulate = target_mod


func _process(delta: float) -> void:
	if zone_ref == null:
		return
	_anim_t += delta
	_leaf_burst_cd = maxf(0.0, _leaf_burst_cd - delta)
	_sync_time_of_day_visuals()

	# Gentle wind sway across tall grass tufts
	for idx in range(0, _tall_grass_tufts.size(), 2):
		var entry := _tall_grass_tufts[idx]
		var sp := entry["node"] as Sprite3D
		if is_instance_valid(sp):
			var sw := sin(_anim_t * 2.6 + float(entry["phase"])) * 0.055
			sp.rotation.z = sw

	# Idle wind sway & escalating Gen 8 shake tremors on 3D HD-2D Berry Plots & Trees
	for b_entry in _berry_tree_pairs:
		var b_sp := b_entry["sprite3d"] as Sprite3D
		var b_node := b_entry["tree2d"] as BerrySoilPatch
		if not is_instance_valid(b_sp) or not is_instance_valid(b_node):
			continue
		var sh_t: float = float(b_entry["shake_t"])
		var sh_amp: float = float(b_entry.get("shake_amp", 1.0))
		if sh_t > 0.0:
			sh_t = maxf(0.0, sh_t - delta)
			b_entry["shake_t"] = sh_t
			var decay := sh_t / 0.45
			b_sp.position.x = float(b_entry["base_x"]) + sin(_anim_t * 54.0) * (0.10 * sh_amp) * decay
			b_sp.rotation.z = sin(_anim_t * 48.0) * (0.11 * sh_amp) * decay
		else:
			b_sp.position.x = float(b_entry["base_x"])
			var stg := b_node.get_plot_stage()
			var sway_f := 0.030 if stg == GameState.BerryPlotStage.RIPE else (0.018 if stg >= GameState.BerryPlotStage.SPROUT else 0.0)
			b_sp.rotation.z = sin(_anim_t * 1.9 + float(b_entry["phase"])) * sway_f

	# Animate Gen 4 Amber-Honey Trees (rhythmic 1.2s shaking & nearby '!' alert cue!)
	for h_entry in _honey_tree_pairs:
		var h_sp := h_entry["sprite3d"] as Sprite3D
		var h_node := h_entry["tree2d"] as HoneyTree
		var h_al := h_entry["alert_cue"] as Sprite3D
		if not is_instance_valid(h_sp) or not is_instance_valid(h_node):
			continue
		var sw_t: float = float(h_entry["sway_t"])
		if sw_t > 0.0:
			sw_t = maxf(0.0, sw_t - delta)
			h_entry["sway_t"] = sw_t
			var hdec := sw_t / 0.42
			h_sp.position.x = float(h_entry["base_x"]) + sin(_anim_t * 46.0) * 0.11 * hdec
			h_sp.rotation.z = sin(_anim_t * 42.0) * 0.095 * hdec
		else:
			h_sp.position.x = float(h_entry["base_x"])
			h_sp.rotation.z = sin(_anim_t * 1.4) * 0.014
		if is_instance_valid(h_al):
			var is_att := h_node.get_honey_state() == GameState.HoneyTreeState.ATTRACTED
			var near_p := true
			if is_instance_valid(player_billboard):
				near_p = (h_entry["base_pos3"] as Vector3).distance_to(player_billboard.position) <= 10.5
			h_al.visible = is_att and near_p
			if h_al.visible:
				h_al.position.y = 2.92 + absf(sin(_anim_t * 5.8)) * 0.14

	# Animate 3D fishing bobber & expanding water ripple ring when casting!
	if is_instance_valid(_fishing_bobber_3d):
		var bob_y: float = (-0.16 + sin(_anim_t * 42.0) * 0.06) if _fishing_biting else (sin(_anim_t * 4.0) * 0.035)
		_fishing_bobber_3d.position = _fishing_bobber_base + Vector3(0.0, bob_y, 0.0)
		var rip := _fishing_bobber_3d.get_node_or_null("RippleRing") as MeshInstance3D
		if is_instance_valid(rip):
			var cyc := fmod(_anim_t * (2.6 if _fishing_biting else 0.95), 1.0)
			var sc := 0.55 + cyc * (1.85 if _fishing_biting else 1.25)
			rip.scale = Vector3(sc, sc, sc)
			var rmat := rip.material_override as StandardMaterial3D
			if rmat != null:
				rmat.albedo_color = Color(1.0, 1.0, 1.0, clampf(1.0 - cyc, 0.0, 1.0))

	_sync_all_actors(delta)
	_sync_wild_creatures_and_phenomena(delta)
	for svp in _synced_visibility_props:
		var n2 := svp.get("node2d") as Node2D
		var n3 := svp.get("node3d") as Node3D
		if is_instance_valid(n2) and is_instance_valid(n3):
			n3.visible = n2.visible

	# Drive live true-3D building animations (interactive door-open light spill, rain/dusk window flicker, swaying banners, crystal conduits)
	var is_dusk_rain: bool = false
	if TimeOfDayManager != null and TimeOfDayManager.is_dusk_lights_on:
		is_dusk_rain = true
	if WeatherManager != null and not WeatherManager.is_interior_muted:
		var wov_a := WeatherManager.get_blended_lighting_overlay()
		if float(wov_a.get("rain_weight", 0.0)) > 0.12 or float(wov_a.get("storm_weight", 0.0)) > 0.12:
			is_dusk_rain = true
	if zone_ref.zone_id == "rimwatch_camp":
		is_dusk_rain = true
	ArchBuilder.update_animations(_arch_anim_registry, _anim_t, delta, is_dusk_rain)

	# Gently bob & rock harbor buoys and moored wooden sailboats in coastal waves!
	for bp_v in _living_bobbing_props:
		var bnd := bp_v.get("node") as Node3D
		if not is_instance_valid(bnd):
			continue
		var ph_b := float(bp_v.get("phase", 0.0))
		var spd_b := float(bp_v.get("speed", 1.8))
		bnd.position.y = float(bp_v.get("base_y", 0.06)) + sin(_anim_t * spd_b + ph_b) * float(bp_v.get("bob_amp", 0.06))
		bnd.rotation.z = sin(_anim_t * (spd_b * 0.82) + ph_b * 1.3) * float(bp_v.get("roll_amp", 0.06))
		bnd.rotation.x = cos(_anim_t * (spd_b * 0.65) + ph_b) * float(bp_v.get("pitch_amp", 0.04))


func _sync_all_actors(delta: float) -> void:
	var player_moving := false
	if is_instance_valid(zone_ref.player) and is_instance_valid(player_billboard):
		var p := zone_ref.player
		var p3 := _map_2d(p.position)
		p3.y = _get_ground_surface_y(p.position)
		if p.is_sitting:
			# The bench is one tilted cutout. Put the sitter's knees in
			# front of its seat without moving the physical interaction point.
			p3.y += 0.26
			p3.z += 0.32 if p.facing_dir.y >= -0.5 else 0.0
		player_billboard.position = p3
		# Drive foreground canopy Bayer dither-fade cleanly around player & active alerts!
		var focus_p := p3 + Vector3(0.0, 0.90, 0.0)
		for fm in _fg_fade_mats:
			if is_instance_valid(fm):
				fm.set_shader_parameter("focus_world_pos", focus_p)
		var want_bike := p.is_riding_bike
		var want_role := p.field_role()
		var cur_role := str(player_billboard.get_meta("active_avatar_role", ""))
		if want_bike != _player_bike_mode or want_role != cur_role:
			_player_bike_mode = want_bike
			player_billboard.set_character_role(want_role, 1.54 if want_bike else 1.36)
			player_billboard.set_meta("active_avatar_role", want_role)
		if p.bike_hop_height_m > 0.001:
			player_billboard.position.y = p3.y + p.bike_hop_height_m
		if is_instance_valid(player_billboard.shadow_decal):
			player_billboard.shadow_decal.position.y = 0.016 - p.bike_hop_height_m
		player_billboard.scale.y = 0.86 if (p.is_sneaking and not p.is_riding_bike) else 1.0
		player_moving = (not p.is_sitting) and p.velocity.length() > (8.0 if p.is_riding_bike else 4.0)
		var is_running := player_moving and (p.is_riding_bike or p.velocity.length() > p.move_speed * 1.15)
		player_billboard.update_walk(p.facing_dir, player_moving, is_running, delta, p.wheel_phase if want_bike else -1.0)
		if is_instance_valid(_bike_dust_gpu):
			var back_dir := Vector3(-p.facing_dir.x, 0.0, -p.facing_dir.y)
			if back_dir.length_squared() < 0.01:
				back_dir = Vector3(0.0, 0.0, 1.0)
			else:
				back_dir = back_dir.normalized()
			_bike_dust_gpu.position = Vector3(p3.x, p3.y + 0.14, p3.z) + back_dir * 0.42
			_bike_dust_gpu.emitting = p.is_riding_bike and player_moving and (not p.is_acro_hopping)

		# Trigger gentle upbeat Route 1 transition fanfare when stepping north through the Triassic Archway!
		if zone_ref.zone_id == "basalt_haven":
			if p3.x >= 9.0 and p3.x <= 13.0 and p3.z <= 4.75 and p3.z >= 1.0:
				if not _gate_arch_chime_played:
					_gate_arch_chime_played = true
					if AudioManager != null and AudioManager.has_method("play_route_fanfare"):
						AudioManager.call("play_route_fanfare")
			elif p3.z >= 6.4:
				_gate_arch_chime_played = false

		# Bold '!' bite alert icon popping directly above the player's head during the 0.9s hook window!
		if is_instance_valid(_fishing_bite_alert_3d) and _fishing_bite_alert_3d.visible:
			_fishing_bite_alert_3d.position = p3 + Vector3(0.0, 1.92 + absf(sin(_anim_t * 14.0)) * 0.14, 0.0)

		# Floating [E] keycap above whichever nearby interactable the player can interact with
		if is_instance_valid(_e_keycap_3d):
			var raw_int: Variant = p.get_current_interactable() if p.has_method("get_current_interactable") else null
			var target_int: Node2D = (raw_int as Node2D) if (is_instance_valid(raw_int) and raw_int is Node2D) else null
			var ui_blocks_e: bool = (GameState != null and GameState.is_pause_menu_open) or MesozoicUIStyle.is_any_dialogue_open()
			var show_e: bool = is_instance_valid(target_int) and (not p.is_sitting) and (not p.is_sleeping) and (not p.movement_locked) and (not ui_blocks_e)
			_e_keycap_3d.visible = show_e
			if show_e:
				var tp3 := _map_2d(target_int.global_position)
				var base_h: float = 2.95 if (target_int is RegiBrailleVault2D and (target_int as RegiBrailleVault2D).vault_kind == "regi_vault") else (2.25 if (target_int is RegiBrailleVault2D) else (2.48 if (target_int is HoneyTree) else (2.42 if (target_int is BerryStallNPC) else (1.95 if (target_int is BerrySoilPatch) else (1.15 if (target_int is BenchInteractable) else (2.78 if (target_int is FishingAnglerNPC and (target_int as FishingAnglerNPC).should_show_gift_cue()) else 1.72))))))
				_e_keycap_3d.position = Vector3(tp3.x, base_h + sin(_anim_t * 5.2) * 0.08, tp3.z)

		# Fire emerald rustling leaf burst + authentic grass rustle SFX when walking through tall grass!
		if player_moving and _leaf_burst_cd <= 0.0 and is_instance_valid(_grass_leaf_burst):
			for g_rect in _grass_zones_2d:
				if g_rect.has_point(p.position):
					_grass_leaf_burst.position = p3 + Vector3(0.0, 0.25, 0.0)
					_grass_leaf_burst.restart()
					_grass_leaf_burst.emitting = true
					if AudioManager != null:
						AudioManager.play_sfx("grass_rustle", 0.08, -6.0)
					_leaf_burst_cd = 0.28
					break

		if is_instance_valid(camera):
			var pitch := deg_to_rad(_cam_pitch_deg)
			var eff_dist: float = _cam_dist + p.bench_camera_zoom_offset
			var offset := Vector3(0.0, sin(pitch) * eff_dist, cos(pitch) * eff_dist)
			var focus_lift := 0.95 if (zone_ref != null and zone_ref.zone_id in ["sparkcrag_city", "amberlink_hub"]) else 0.0
			var focus := Vector3(p3.x, 0.55 + focus_lift + (0.12 if p.is_sitting else 0.0), p3.z)
			if _is_wheelworks_heist_framing_active():
				# Offset cutscene focus slightly downward (+Z) and right (+X) so Master Cog,
				# both Preservation Society Grunts, and the red Paleo-Bike sit cleanly ABOVE the bottom dialogue box!
				focus += Vector3(0.72, 0.0, 0.88)
			camera.position = camera.position.lerp(focus + offset, clampf(delta * 8.0, 0.0, 1.0)) if delta > 0.0 else (focus + offset)
			camera.look_at(focus, Vector3.UP)
			# A high-rise between the camera and the street can fill the
			# entire view. Cut it away only when looking through its footprint.
			update_street_cutaway(p.position,camera.global_position)

	if is_instance_valid(zone_ref.follower) and is_instance_valid(follower_billboard):
		_sync_follower_texture()
		if follower_billboard.visible:
			var fpos := _map_2d(zone_ref.follower.position)
			var dx := fpos.x - follower_billboard.position.x
			if absf(dx) > 0.01 and follower_billboard.sprite != null:
				follower_billboard.sprite.flip_h = dx < 0.0
			var hop: float = absf(sin(_anim_t * 3.2)) * 0.04 if zone_ref.follower.is_bench_resting else (absf(sin(_anim_t * 7.2)) * (0.11 if player_moving else 0.025))
			var fol_surface_y := _get_ground_surface_y(zone_ref.follower.position)
			follower_billboard.position = Vector3(fpos.x, fol_surface_y, fpos.z)
			if zone_ref.follower.is_playing_idle_antic():
				var ainfo := zone_ref.follower.get_active_idle_antic()
				var aid := str(ainfo.get("id", "sit"))
				var at := float(ainfo.get("anim_t", _anim_t))
				var a_em := str(ainfo.get("emote", "♪"))
				match aid:
					"sit":
						hop = 0.0
						if follower_billboard.sprite != null:
							follower_billboard.sprite.scale = Vector3(1.08, 0.84, 1.0)
							follower_billboard.sprite.rotation.z = 0.0
					"bounce":
						hop = absf(sin(at * 5.8)) * 0.24
						if follower_billboard.sprite != null:
							follower_billboard.sprite.scale = Vector3.ONE
							follower_billboard.sprite.rotation.z = 0.0
					"yawn":
						hop = 0.02
						var stretch := 1.0 + sin(at * 2.2) * 0.10
						if follower_billboard.sprite != null:
							follower_billboard.sprite.scale = Vector3(2.0 - stretch, stretch, 1.0)
							follower_billboard.sprite.rotation.z = 0.0
					"scratch":
						hop = absf(sin(at * 8.0)) * 0.06
						if follower_billboard.sprite != null:
							follower_billboard.sprite.scale = Vector3.ONE
							follower_billboard.sprite.rotation.z = sin(at * 14.0) * 0.11
				_sync_follower_antic_bubble_3d(true, a_em, at)
			else:
				if follower_billboard.sprite != null:
					follower_billboard.sprite.scale = Vector3.ONE
					follower_billboard.sprite.rotation.z = 0.0
				_sync_follower_antic_bubble_3d(false, "", 0.0)
			follower_billboard.set_vertical_hop(hop)

	for entry in _npc_pairs:
		var raw_n2: Variant = entry.get("node2d", null)
		var raw_bb: Variant = entry.get("billboard", null)
		if not is_instance_valid(raw_n2) or not is_instance_valid(raw_bb):
			continue
		var n2 := raw_n2 as Node2D
		var bb := raw_bb as HD2DSpriteBillboard
		if n2 is DynamicLoreNPC:
			(n2 as DynamicLoreNPC).refresh_story_visibility()
		elif n2 is TriCoreQuestNPC:
			(n2 as TriCoreQuestNPC).refresh_visibility()
		var n2_vis := n2.visible
		bb.visible = n2_vis
		if not n2_vis:
			var hid_bark := entry.get("bark_bubble", null) as AmbientBarkBubble
			if is_instance_valid(hid_bark):
				hid_bark.visible = false
			var hid_ind := entry.get("indicator", null) as NPCInteractionIndicator
			if is_instance_valid(hid_ind):
				hid_ind.update_indicator(delta, _anim_t, false, true)
			continue
		var phase: float = float(entry["glance_phase"])
		var n3 := _map_2d(n2.position)
		# Living subtle breathing hop while keeping contact shadow anchored on cobblestones/grass!
		var idle_bob := absf(sin(_anim_t * 2.2 + phase)) * 0.035
		var st_off: Vector3 = entry.get("stall_offset", Vector3.ZERO) as Vector3
		var npc_surface_y := _get_ground_surface_y(n2.position) if absf(st_off.y) < 0.01 else st_off.y
		bb.position = Vector3(n3.x + st_off.x, npc_surface_y, n3.z + st_off.z)
		bb.set_vertical_hop(idle_bob)

		var is_tr := bool(entry["is_trainer"])
		if is_tr:
			var tr := n2 as OverworldTrainer
			if "facing_dir" in n2:
				var fv: Variant = n2.get("facing_dir")
				if fv is Vector2:
					var tr_moving: bool = tr != null and (tr.is_walking_up or tr.is_patrolling)
					bb.update_walk(fv as Vector2, tr_moving, false, delta)
			var raw_excl: Variant = entry.get("excl_label", null)
			var excl: Label3D = (raw_excl as Label3D) if is_instance_valid(raw_excl) else null
			if is_instance_valid(excl):
				var defeated := GameState != null and GameState.is_trainer_defeated(tr.trainer_id)
				var dist_m := 99.0
				if is_instance_valid(player_billboard):
					dist_m = n3.distance_to(player_billboard.position)
				var dlg_open_tr := NPCInteractionIndicator.is_npc_dialogue_active(n2, zone_ref.player)
				# Crisp Pokémon '!' exclamation popup fades out immediately while dialogue is open!
				excl.visible = (not defeated) and (not dlg_open_tr) and dist_m <= 11.5
				if excl.visible:
					excl.position.y = 1.88 + absf(sin(_anim_t * 6.0 + phase)) * 0.14
		else:
			var gift_showing := false
			var dlg_open_npc := NPCInteractionIndicator.is_npc_dialogue_active(n2, zone_ref.player)
			var ind_ctrl := entry.get("indicator", null) as NPCInteractionIndicator
			if bool(entry.get("is_angler", false)):
				var q_cue := entry.get("gift_cue") as Sprite3D
				if is_instance_valid(q_cue) and n2 is FishingAnglerNPC:
					var show_q := (n2 as FishingAnglerNPC).should_show_gift_cue() and (not dlg_open_npc)
					q_cue.visible = show_q
					gift_showing = show_q
					if show_q:
						q_cue.position.y = 1.84 + sin(_anim_t * 4.4 + phase) * 0.08
			elif bool(entry.get("is_wheelwright", false)) and n2 is WheelwrightNPC:
				var unresolved_c := (n2 as WheelwrightNPC).get_quest_phase() in ["pitch_1m_gag", "turn_in_bike"]
				if is_instance_valid(ind_ctrl):
					gift_showing = ind_ctrl.update_indicator(delta, _anim_t, unresolved_c, dlg_open_npc)
				else:
					var c_cue := entry.get("gift_cue") as Sprite3D
					if is_instance_valid(c_cue):
						c_cue.visible = unresolved_c and (not dlg_open_npc)
						gift_showing = c_cue.visible
			elif bool(entry.get("is_bike_mechanic", false)) and n2 is BicycleMechanicNPC:
				var unresolved_m := (n2 as BicycleMechanicNPC).should_show_gift_cue()
				if is_instance_valid(ind_ctrl):
					gift_showing = ind_ctrl.update_indicator(delta, _anim_t, unresolved_m, dlg_open_npc)
			elif bool(entry.get("is_gardener", false)) and n2 is BerryGardenerNPC:
				var unresolved_g := (n2 as BerryGardenerNPC).should_show_gift_cue()
				if is_instance_valid(ind_ctrl):
					gift_showing = ind_ctrl.update_indicator(delta, _anim_t, unresolved_g, dlg_open_npc)
			elif bool(entry.get("is_berry_stall", false)) and n2 is BerryStallNPC:
				var unresolved_s := (n2 as BerryStallNPC).should_show_gift_cue()
				if is_instance_valid(ind_ctrl):
					gift_showing = ind_ctrl.update_indicator(delta, _anim_t, unresolved_s, dlg_open_npc)
			var bark: AmbientBarkBubble = entry.get("bark_bubble") as AmbientBarkBubble
			if is_instance_valid(bark):
				var suppress_bark: bool = gift_showing or dlg_open_npc or (GameState != null and GameState.is_pause_menu_open)
				var p_pos3 := player_billboard.position if is_instance_valid(player_billboard) else Vector3(999.0, 0.0, 999.0)
				bark.update_proximity(delta, p_pos3, bb.position, _anim_t, suppress_bark)
			# Live walking TownWalkerNPCs & gently strolling DynamicLoreNPCs sync exact 2D movement & stride cleanly into 3D HD-2D!
			if n2 is TownWalkerNPC:
				var walker := n2 as TownWalkerNPC
				var wp3 := _map_2d(walker.position)
				wp3.y = _get_ground_surface_y(walker.position)
				bb.position = wp3
				bb.update_walk(walker.facing_dir, walker.is_walking, walker.is_running_playfully, delta)
			elif n2 is DynamicLoreNPC and (n2 as DynamicLoreNPC).has_idle_movement_active():
				var lore_n := n2 as DynamicLoreNPC
				var lp3 := _map_2d(lore_n.position)
				lp3.y = _get_ground_surface_y(lore_n.position)
				bb.position = lp3
				bb.update_walk(lore_n.current_facing, lore_n.is_walking, false, delta)
			# Townsfolk periodically glance around or turn toward nearby player (shopkeeper stays facing customers!)
			elif bool(entry.get("is_berry_stall", false)):
				bb.set_facing_dir(Vector2.DOWN)
			elif is_instance_valid(zone_ref.player) and n2.position.distance_to(zone_ref.player.position) <= 56.0:
				var toward := (zone_ref.player.position - n2.position).normalized()
				bb.set_facing_dir(toward)
			else:
				var step_idx := int(floor((_anim_t + phase) * 0.45)) % 4
				var dirs: Array[Vector2] = [Vector2.DOWN, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]
				bb.set_facing_dir(dirs[step_idx])

	for amb_entry: Dictionary in _sprocket_ambush_pairs:
		var amb_node := amb_entry.get("node2d") as Route1SprocketAmbush
		var amb_root := amb_entry.get("root") as Node3D
		if not is_instance_valid(amb_node) or not is_instance_valid(amb_root):
			continue
		amb_node.refresh_spawn_state()
		var show_amb := amb_node.is_ambush_visible()
		amb_root.visible = show_amb
		var amb_ind := amb_entry.get("indicator") as NPCInteractionIndicator
		if is_instance_valid(amb_ind):
			var dlg_open_amb := NPCInteractionIndicator.is_npc_dialogue_active(amb_node, zone_ref.player)
			amb_ind.update_indicator(delta, _anim_t, show_amb, dlg_open_amb)

	for vex_entry: Dictionary in _route1_vex_pairs:
		var v_node := vex_entry.get("node2d") as Route1RivalVexEncounter
		var v_root := vex_entry.get("root") as Node3D
		if not is_instance_valid(v_node) or not is_instance_valid(v_root):
			continue
		v_node.refresh_spawn_state()
		var show_v := v_node.is_encounter_active()
		v_root.visible = show_v
		v_root.position = _map_2d(v_node.position)
		var v_bb := vex_entry.get("billboard") as HD2DSpriteBillboard
		if is_instance_valid(v_bb) and show_v:
			v_bb.update_walk(v_node.actor_facing, v_node.actor_is_walking, false, delta)
		var v_ind := vex_entry.get("indicator") as NPCInteractionIndicator
		if is_instance_valid(v_ind):
			var dlg_open_v := NPCInteractionIndicator.is_npc_dialogue_active(v_node, zone_ref.player)
			v_ind.update_indicator(delta, _anim_t, show_v and not v_node.actor_is_walking, dlg_open_v)

	for b_entry: Dictionary in _birch_rescue_pairs:
		var b_node := b_entry.get("node2d") as Route1BirchRescueEncounter
		var b_root := b_entry.get("root") as Node3D
		if not is_instance_valid(b_node) or not is_instance_valid(b_root):
			continue
		b_node.refresh_spawn_state()
		var show_b := b_node.is_rescue_active()
		b_root.visible = show_b
		if not show_b:
			continue
		var p_bb := b_entry.get("prof_bb") as HD2DSpriteBillboard
		if is_instance_valid(p_bb):
			p_bb.position = _map_2d(b_node.prof_2d_pos)
			p_bb.update_walk(b_node.prof_facing, b_node.prof_is_walking, b_node.prof_is_walking, delta)
		var c_root := b_entry.get("chaser_root") as Node3D
		var c_sp := b_entry.get("chaser_sp") as Sprite3D
		var show_chaser := b_node.is_chaser_visible()
		if is_instance_valid(c_root):
			c_root.visible = show_chaser
			c_root.position = _map_2d(b_node.chaser_2d_pos)
		if is_instance_valid(c_sp):
			c_sp.position.y = 0.02 + b_node.chaser_hop_px * PX_TO_M
			c_sp.flip_h = b_node.chaser_facing.x > 0.0
		var b_ind := b_entry.get("indicator") as NPCInteractionIndicator
		if is_instance_valid(b_ind):
			var dlg_open_b := NPCInteractionIndicator.is_npc_dialogue_active(b_node, zone_ref.player)
			b_ind.update_indicator(delta, _anim_t, show_chaser, dlg_open_b)

	for rv_entry: Dictionary in _rival_walkup_pairs:
		var rv_node := rv_entry.get("node2d") as RivalVexOverworldEncounter
		var rv_root := rv_entry.get("root") as Node3D
		if not is_instance_valid(rv_node) or not is_instance_valid(rv_root):
			continue
		rv_node.refresh_spawn_state()
		var show_rv := rv_node.is_actor_visible()
		rv_root.visible = show_rv
		rv_root.position = _map_2d(rv_node.actor_2d_pos)
		var rv_bb := rv_entry.get("billboard") as HD2DSpriteBillboard
		if is_instance_valid(rv_bb) and show_rv:
			rv_bb.update_walk(rv_node.actor_facing, rv_node.actor_is_walking, rv_node.actor_is_running, delta)
		var rv_ind := rv_entry.get("indicator") as NPCInteractionIndicator
		if is_instance_valid(rv_ind):
			var dlg_open_rv := NPCInteractionIndicator.is_npc_dialogue_active(rv_node, zone_ref.player)
			rv_ind.update_indicator(delta, _anim_t, rv_node.should_show_alert_cue(), dlg_open_rv)

	for pk_entry: Dictionary in _amber_capsule_pairs:
		var pk_node: Variant = pk_entry.get("node2d")
		var pk_root := pk_entry.get("root") as Node3D
		if not is_instance_valid(pk_root):
			continue
		if pk_node == null or not is_instance_valid(pk_node):
			pk_root.visible = false
			continue
		pk_root.visible = (pk_node as Node2D).visible
		var sp_c := pk_entry.get("sprite") as Sprite3D
		if is_instance_valid(sp_c):
			var ph_c: float = float(pk_entry.get("phase", 0.0))
			sp_c.position.y = float(pk_entry.get("base_y", 0.28)) + sin(_anim_t * 3.2 + ph_c) * 0.055

	for cs_entry: Dictionary in _campsite_pairs:
		var cs_flame := cs_entry.get("flame_sp") as Sprite3D
		var cs_light := cs_entry.get("fire_light") as OmniLight3D
		var ph_cs: float = float(cs_entry.get("phase", 0.0))
		if is_instance_valid(cs_flame):
			var sc_f := 1.0 + sin(_anim_t * 9.5 + ph_cs) * 0.09
			cs_flame.scale = Vector3(1.0 + (1.0 - sc_f) * 0.35, sc_f, 1.0)
		if is_instance_valid(cs_light):
			cs_light.light_energy = 1.65 + sin(_anim_t * 8.2 + ph_cs) * 0.22
		var p_bbs: Array = cs_entry.get("party_bbs", []) as Array
		for pbi in range(p_bbs.size()):
			var pbd: Dictionary = p_bbs[pbi] as Dictionary
			var pbb := pbd.get("bb") as HD2DSpriteBillboard
			if is_instance_valid(pbb):
				var bp3: Vector3 = pbd["base_pos"] as Vector3
				var hop_y := maxf(0.0, sin(_anim_t * 3.4 + float(pbi) * 1.9)) * 0.09
				pbb.position = bp3 + Vector3(sin(_anim_t * 1.1 + float(pbi) * 2.1) * 0.06, hop_y, 0.0)

	for heist_entry: Dictionary in _bike_heist_pairs:
		var pbq_node := heist_entry.get("node2d") as PaleoBikeQuest
		var pbq_root := heist_entry.get("root") as Node3D
		if not is_instance_valid(pbq_node) or not is_instance_valid(pbq_root):
			continue
		pbq_node.refresh_spawn_state()
		var show_pbq := pbq_node.is_showdown_visible()
		pbq_root.visible = show_pbq
		var pbq_ind := heist_entry.get("indicator") as NPCInteractionIndicator
		var dlg_open_pbq := NPCInteractionIndicator.is_npc_dialogue_active(pbq_node, zone_ref.player)
		if is_instance_valid(pbq_ind):
			pbq_ind.update_indicator(delta, _anim_t, show_pbq, dlg_open_pbq)
		if show_pbq and dlg_open_pbq:
			_orient_heist_grunts_toward_player(
				heist_entry.get("grunt_a") as HD2DSpriteBillboard,
				heist_entry.get("grunt_b") as HD2DSpriteBillboard,
				pbq_root
			)

	if is_instance_valid(_wheelworks_display_bike) and not is_instance_valid(_heist_cutscene_root):
		_wheelworks_display_bike.visible = not PaleoBikeQuest.is_display_bike_stolen()

	for ac_entry: Dictionary in _ambient_creature_pairs:
		var ac_node := ac_entry.get("node2d") as AmbientTownCreature
		var ac_bb := ac_entry.get("billboard") as HD2DSpriteBillboard
		if not is_instance_valid(ac_bb):
			continue
		if is_instance_valid(ac_node) and str(ac_entry.get("last_species", "")) != ac_node.species_id:
			var new_tex := BW2SpriteAtlas.get_species_texture(ac_node.species_id)
			if new_tex != null:
				ac_bb.set_creature_texture(new_tex, ac_node.sprite_height_m, false, true, ac_node.species_id)
			ac_entry["last_species"] = ac_node.species_id
		var bp: Vector3 = _map_2d(ac_node.position) if is_instance_valid(ac_node) else (ac_entry["base_pos"] as Vector3)
		bp.y = _get_ground_surface_y(ac_node.position) if is_instance_valid(ac_node) else bp.y
		ac_entry["base_pos"] = bp
		var beh: String = ac_node.behavior if is_instance_valid(ac_node) else str(ac_entry["behavior"])
		var is_hoverer: bool = bool(ac_entry.get("is_hoverer", false))
		var ph: float = float(ac_entry["phase"])
		if is_instance_valid(ac_node) and ac_node is TownAmbientDino:
			var td := ac_node as TownAmbientDino
			if is_instance_valid(ac_bb.sprite):
				ac_bb.sprite.flip_h = td.facing_flip_h
			if td.is_moving:
				ac_bb.position = bp
				ac_bb.scale = Vector3.ONE
				var hop_h := absf(sin(_anim_t * (10.5 if td.play_dart_mode else 7.2) + ph)) * (0.24 if td.play_dart_mode else 0.14)
				ac_bb.set_vertical_hop(hop_h)
				continue
		match beh:
			"nap":
				# Soft peaceful breathing squish while snoozing in the sunbeam
				var br := 1.0 + sin(_anim_t * 2.2 + ph) * 0.045
				ac_bb.scale = Vector3(1.0 + (1.0 - br) * 0.5, br, 1.0)
				ac_bb.position = bp
				ac_bb.set_vertical_hop(0.0)
			"sniff":
				# Playful little hop or gentle hover-bob while keeping contact shadow anchored on the ground!
				var hop := (0.04 + sin(_anim_t * 3.6 + ph) * 0.035) if is_hoverer else (maxf(0.0, sin(_anim_t * 4.2 + ph)) * 0.10)
				ac_bb.position = Vector3(bp.x + sin(_anim_t * 1.4 + ph) * 0.08, bp.y, bp.z)
				ac_bb.scale = Vector3.ONE
				ac_bb.set_vertical_hop(hop)
			"perch":
				# Gentle bob & occasional playful look-around flip with shadow grounded on surface
				var bob := absf(sin(_anim_t * 3.1 + ph)) * 0.06
				ac_bb.position = bp
				ac_bb.set_vertical_hop(bob)
				if is_instance_valid(ac_bb.sprite):
					ac_bb.sprite.flip_h = int(floor((_anim_t + ph) * 0.45)) % 2 == 1
			_:
				ac_bb.position = bp
				ac_bb.set_vertical_hop(absf(sin(_anim_t * 2.8 + ph)) * 0.05)

	for ch_entry in _chonk_pairs:
		var ch_node := ch_entry.get("node2d") as ChonkEncounter
		var ch_bb := ch_entry.get("billboard") as HD2DSpriteBillboard
		if not is_instance_valid(ch_node) or not is_instance_valid(ch_bb):
			continue
		ch_bb.visible = ch_node.visible
		if ch_bb.visible:
			var cp3 := _map_2d(ch_node.position)
			cp3.y = _get_ground_surface_y(ch_node.position)
			ch_bb.position = cp3
			var sq := ch_node.get_current_squish()
			ch_bb.scale = Vector3(1.0 + sq, 1.0 - sq, 1.0)

	for rb_entry in _chonk_roadblock_pairs:
		var rb_node := rb_entry.get("node2d") as ChonkRoadblock
		var rb_root := rb_entry.get("root") as Node3D
		var rb_sp := rb_entry.get("sprite3d") as Sprite3D
		var rb_zzz := rb_entry.get("zzz3d") as Sprite3D
		if not is_instance_valid(rb_node) or not is_instance_valid(rb_root):
			continue
		var st: Dictionary = rb_node.get_visual_state_for_3d()
		rb_root.visible = bool(st.get("visible", false))
		if rb_root.visible and is_instance_valid(rb_sp):
			rb_sp.frame = clampi(int(st.get("frame", 0)), 0, 3)
			var sx: float = float(st.get("scale_x", 1.0))
			var sy: float = float(st.get("scale_y", 1.0))
			rb_sp.scale = Vector3(sx, sy, 1.0)
			# Animate vertical hop via offset.y so ContactShadow3D stays planted on the floor!
			var hop_px: float = float(st.get("bounce_y_px", 0.0))
			rb_sp.offset = Vector2(0.0, 29.0 + hop_px)
		if is_instance_valid(rb_zzz):
			var snoring: bool = bool(st.get("snoring", false))
			rb_zzz.visible = rb_root.visible and snoring
			if rb_zzz.visible:
				rb_zzz.position = Vector3(0.56, 1.55 + sin(_anim_t * 2.5) * 0.14, 0.05)

	for rm_entry in _rotom_monitor_pairs:
		var rm_node := rm_entry.get("node2d") as RotomMonitorEncounter
		var smat := rm_entry.get("screen_mat") as StandardMaterial3D
		var rlt := rm_entry.get("light") as OmniLight3D
		if not is_instance_valid(rm_node):
			continue
		var uncaught := GameState == null or not GameState.has_flag(rm_node.capture_flag)
		if smat != null:
			if uncaught:
				var flick := 1.15 + 0.55 * absf(sin(_anim_t * 14.0))
				smat.albedo_color = Color("#63E2FF")
				smat.emission_enabled = true
				smat.emission_energy_multiplier = flick
			else:
				smat.albedo_color = Color("#1A1E28")
				smat.emission_enabled = false
		if is_instance_valid(rlt):
			rlt.visible = uncaught
			if uncaught:
				rlt.light_energy = 0.75 + 0.45 * absf(sin(_anim_t * 14.0))

	for sa_entry in _shiny_ambree_pairs:
		var sa_node := sa_entry.get("node2d") as ShinyAmbreeEncounter
		var sa_root := sa_entry.get("root") as Node3D
		var sa_spk := sa_entry.get("sparkle") as Sprite3D
		var sa_bb := sa_entry.get("billboard") as HD2DSpriteBillboard
		if not is_instance_valid(sa_node) or not is_instance_valid(sa_root):
			continue
		sa_root.visible = sa_node.visible
		if sa_root.visible:
			if is_instance_valid(sa_spk):
				sa_spk.visible = int(floor(_anim_t * 4.5)) % 2 == 0
				sa_spk.position = Vector3(cos(_anim_t * 2.4) * 0.34, 0.96 + sin(_anim_t * 3.8) * 0.12, 0.10)
			if is_instance_valid(sa_bb):
				sa_bb.set_vertical_hop(absf(sin(_anim_t * 3.4)) * 0.06)

	for gi in range(_wheelworks_gears.size()):
		var g_nd := _wheelworks_gears[gi]
		if is_instance_valid(g_nd):
			var dir_s: float = 1.0 if (gi % 2 == 0) else -1.35
			g_nd.rotation.z = _anim_t * 1.85 * dir_s

	for wh_idx in range(_living_wind_hubs.size()):
		var wh := _living_wind_hubs[wh_idx]
		if is_instance_valid(wh):
			wh.rotation.z = -_anim_t * (1.25 + float(wh_idx % 2) * 0.25)

	for gl_entry: Dictionary in _living_glow_lights:
		var lt := gl_entry.get("light") as OmniLight3D
		if is_instance_valid(lt):
			var base_e: float = float(gl_entry.get("base_e", 0.8))
			var ph: float = float(gl_entry.get("phase", 0.0))
			lt.light_energy = base_e * (0.86 + 0.14 * sin(_anim_t * 4.2 + ph))

	for sg_entry: Dictionary in _living_glider_pairs:
		var sky2d := sg_entry.get("sky2d") as SkyGliderAmbient
		var birds: Array = sg_entry.get("birds", []) as Array
		var shads: Array = sg_entry.get("shadows", []) as Array
		if not is_instance_valid(sky2d):
			continue
		for bi in range(mini(sky2d.gliders.size(), birds.size())):
			var g_d: Dictionary = sky2d.gliders[bi] as Dictionary
			var gp2: Vector2 = g_d["pos"] as Vector2
			var gp3 := _map_2d(gp2)
			var wing_s: float = sin(float(g_d["wing_t"]))
			var bnode := birds[bi] as Node3D
			if is_instance_valid(bnode):
				bnode.position = Vector3(gp3.x, 5.4 + wing_s * 0.18, gp3.z - 1.2)
				bnode.scale = Vector3(1.0, 1.0 + wing_s * 0.14, 1.0)
			if bi < shads.size() and is_instance_valid(shads[bi]):
				var snode := shads[bi] as Node3D
				snode.position = Vector3(gp3.x + 1.4, 0.08, gp3.z + 1.8)


func _build_3d_wheelworks_stall(cpos3: Vector3) -> void:
	## Handcrafted Kinetic HD-2D Basalt Wheelworks Tinkerer's Garage Pavilion:
	##  - Showroom Floor (East): Raised oak display platform + brass spotlight showcasing the Amber-Drive
	##    Paleo-Bike, flanked by rack-mounted spare frames & colorful painted wheel rims.
	##  - Tinkerer's Workbench Zone (West): Wooden tool pegboard (wrenches, sprockets, Acro-Hop blueprints),
	##    cast-iron anvil/vice, copper oil can, and interlocking spinning amber-gear contraption emitting
	##    warm golden sparks (GPUParticles3D)!
	##  - Exterior Polish: Swinging wooden Bike-Wheel Sign (sway shader), out-front wooden bike rack & crates.
	var root := Node3D.new()
	root.name = "BasaltWheelworksStall3D"
	root.position = cpos3
	add_child(root)

	var cobble_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.78, 0.72, 0.62), Vector3(3.6, 1.8, 1.0), 0.92, true)
	var wood_dk := HD2DEnvironment.make_interior_wood_mat(Color(0.30, 0.19, 0.11), Vector3(2.0, 1.5, 1.0))
	var wood_md := HD2DEnvironment.make_interior_wood_mat(Color(0.56, 0.37, 0.21), Vector3(2.2, 1.2, 1.0))
	var wood_lt := HD2DEnvironment.make_pixel_mat("res://assets/interiors/house_soft_oak_floor.png", Color(0.92, 0.86, 0.78), Vector3(1.6, 1.2, 1.0), 0.88, true)
	var awning_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#B84432"), Vector3(1.5, 1.0, 1.0), 0.85, false)
	var awning_gold := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#D89E38"), Vector3(1.5, 1.0, 1.0), 0.78, false)
	var brass_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.84, 0.66, 0.30), Vector3(1.5, 1.5, 1.0), 0.45, true)
	brass_mat.metallic = 0.38
	var iron_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.24, 0.26, 0.30), Vector3.ONE, 0.52, true)
	iron_mat.metallic = 0.44
	var copper_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.82, 0.46, 0.22), Vector3.ONE, 0.38, true)
	copper_mat.metallic = 0.42
	var lantern_glow := HD2DEnvironment.make_emissive_mat(Color("#FFC858"), 1.35)

	# 1. Grounded Workshop Cobblestone Apron
	HD2DEnvironment.add_box(root, Vector3(5.4, 0.04, 2.25), Vector3(0.06, 0.02, -0.02), cobble_mat, false)

	# 2. Timber Rear Workshop Wall, Canopy Frame & Warm Striped Awning behind Master Cog (front stays wide open!)
	for px in [-2.18, 0.0, 2.22]:
		HD2DEnvironment.add_box(root, Vector3(0.14, 2.26, 0.14), Vector3(px, 1.13, -0.88), wood_dk)
	HD2DEnvironment.add_box(root, Vector3(4.56, 0.14, 0.16), Vector3(0.02, 2.22, -0.88), wood_dk)
	# Timber Back Wall Panels housing Pegboard, Blueprints & Hanging Wheel Rims!
	HD2DEnvironment.add_box(root, Vector3(4.42, 1.82, 0.10), Vector3(0.02, 0.96, -0.92), wood_md)
	HD2DEnvironment.add_box(root, Vector3(4.48, 0.10, 0.14), Vector3(0.02, 1.88, -0.90), wood_dk)
	for si in range(7):
		var sx: float = -1.96 + float(si) * 0.65
		var smat := awning_red if (si % 2 == 0) else awning_gold
		var slab := HD2DEnvironment.add_box(root, Vector3(0.64, 0.09, 1.18), Vector3(sx, 2.28, -0.46), smat)
		slab.rotation_degrees.x = 16.0
		HD2DEnvironment.add_box(root, Vector3(0.64, 0.14, 0.06), Vector3(sx, 2.06, 0.10), smat)

	# Swinging Wooden Bike-Wheel Hanging Sign mounted on front-right eaves (sway shader, ZERO Label3D!)
	var sign_q := HD2DEnvironment.make_swaying_prop_quad(
		"res://assets/props/wheelworks_bike_sign.png",
		Vector2(0.86, 0.72),
		Vector3(2.44, 1.76, -0.18),
		true,
		0.4,
		0.036
	)
	sign_q.name = "WheelworksHangingBikeSign"
	root.add_child(sign_q)
	HD2DEnvironment.add_box(root, Vector3(0.44, 0.07, 0.07), Vector3(2.34, 2.12, -0.18), iron_mat)

	# 3. Tinkerer's Workbench Zone (West side: -1.48m) — Pegboard, Anvil/Vice, Oil Can & Spinning Amber Gears!
	# Tool Pegboard with Wrenches, Sprockets, Acro-Hop Blueprint & Painted Wheel Rims mounted on back wall!
	var peg_mat := StandardMaterial3D.new()
	var peg_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/wheelworks_pegboard_tools.png")
	if peg_tex != null:
		peg_mat.albedo_texture = peg_tex
	peg_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	peg_mat.roughness = 0.86
	HD2DEnvironment.add_quad_screen(root, Vector2(1.86, 1.04), Vector3(-1.12, 1.34, -0.855), peg_mat)

	HD2DEnvironment.add_box(root, Vector3(1.36, 0.68, 0.74), Vector3(-1.44, 0.34, -0.22), wood_md)
	HD2DEnvironment.add_box(root, Vector3(1.44, 0.08, 0.82), Vector3(-1.44, 0.72, -0.22), wood_dk)
	# Cast-Iron Anvil & Bench Vice + Copper Oil Can on workbench!
	HD2DEnvironment.add_box(root, Vector3(0.26, 0.12, 0.18), Vector3(-1.76, 0.82, -0.16), iron_mat)
	HD2DEnvironment.add_box(root, Vector3(0.36, 0.09, 0.16), Vector3(-1.76, 0.92, -0.16), iron_mat)
	HD2DEnvironment.add_box(root, Vector3(0.12, 0.18, 0.12), Vector3(-1.38, 0.85, -0.06), copper_mat)
	# Warm Workshop Brass Lantern perched on the bench corner
	HD2DEnvironment.add_box(root, Vector3(0.16, 0.24, 0.16), Vector3(-0.96, 0.88, -0.18), lantern_glow, false)
	HD2DEnvironment.add_box(root, Vector3(0.20, 0.05, 0.20), Vector3(-0.96, 1.01, -0.18), brass_mat)

	# Interlocking Spinning Amber-Gear Contraption mounted on workbench + Golden Spark GPUParticles3D!
	var gear_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/wheelworks_amber_gear.png")
	if gear_tex != null:
		for g_spec in [[Vector3(-1.26, 1.04, -0.34), 0.44], [Vector3(-1.56, 1.24, -0.32), 0.32]]:
			var g_sp := Sprite3D.new()
			g_sp.name = "WheelworksAmberGear"
			g_sp.texture = gear_tex
			g_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			g_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			g_sp.shaded = true
			g_sp.pixel_size = float(g_spec[1]) / 32.0
			g_sp.position = g_spec[0] as Vector3
			root.add_child(g_sp)
			_wheelworks_gears.append(g_sp)
	var spark_gpu := GPUParticles3D.new()
	spark_gpu.name = "WheelworksSparksGPU"
	spark_gpu.position = Vector3(-1.40, 1.12, -0.26)
	spark_gpu.amount = 10
	spark_gpu.lifetime = 0.85
	spark_gpu.preprocess = 0.6
	spark_gpu.emitting = true
	spark_gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	spm.emission_sphere_radius = 0.08
	spm.direction = Vector3(0.2, 0.85, 0.25)
	spm.spread = 48.0
	spm.gravity = Vector3(0.0, -1.8, 0.0)
	spm.initial_velocity_min = 0.65
	spm.initial_velocity_max = 1.25
	spm.scale_min = 0.55
	spm.scale_max = 1.0
	var sgrad := Gradient.new()
	sgrad.colors = PackedColorArray([Color("#FFF2A8"), Color("#FFB020"), Color(1.0, 0.48, 0.12, 0.0)])
	var sct := GradientTexture1D.new()
	sct.gradient = sgrad
	spm.color_ramp = sct
	spark_gpu.process_material = spm
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.07, 0.07)
	var sqmat := StandardMaterial3D.new()
	sqmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sqmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sqmat.vertex_color_use_as_albedo = true
	sqm.material = sqmat
	spark_gpu.draw_pass_1 = sqm
	root.add_child(spark_gpu)

	# Stacked Shipping Crates outside the West post (-2.56m)
	HD2DEnvironment.add_box(root, Vector3(0.56, 0.46, 0.52), Vector3(-2.54, 0.23, -0.36), wood_md)
	HD2DEnvironment.add_box(root, Vector3(0.60, 0.06, 0.56), Vector3(-2.54, 0.47, -0.36), wood_dk)
	HD2DEnvironment.add_box(root, Vector3(0.42, 0.34, 0.40), Vector3(-2.48, 0.66, -0.40), wood_dk, true, Vector3(0.0, 14.0, 0.0))

	# 4. Showroom Floor (East side: +1.48m) — Raised Oak Display Dais + Warm Spotlight + Paleo-Bike + Spare Frame Rack!
	var dais_cyl := MeshInstance3D.new()
	var dc := CylinderMesh.new()
	dc.top_radius = 0.88
	dc.bottom_radius = 0.94
	dc.height = 0.14
	dc.radial_segments = 16
	dais_cyl.mesh = dc
	dais_cyl.position = Vector3(1.48, 0.09, -0.02)
	dais_cyl.material_override = wood_lt
	root.add_child(dais_cyl)
	var rim_cyl := MeshInstance3D.new()
	var rc := CylinderMesh.new()
	rc.top_radius = 0.93
	rc.bottom_radius = 0.96
	rc.height = 0.05
	rc.radial_segments = 16
	rim_cyl.mesh = rc
	rim_cyl.position = Vector3(1.48, 0.14, -0.02)
	rim_cyl.material_override = brass_mat
	root.add_child(rim_cyl)
	HD2DEnvironment.add_omni_glow(root, Vector3(1.48, 1.85, 0.12), Color("#FFD684"), 1.05, 4.4)
	HD2DEnvironment.add_omni_glow(root, Vector3(-0.25, 1.65, 0.42), Color("#FFC662"), 0.78, 4.6)

	var bike_sp := Sprite3D.new()
	bike_sp.name = "ParkedPaleoBikeDisplay"
	var bike_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/paleo_bike_display.png")
	if bike_tex != null:
		bike_sp.texture = bike_tex
	bike_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bike_sp.pixel_size = 0.0175
	bike_sp.centered = true
	bike_sp.offset = Vector2(0.0, 32.0)
	bike_sp.shaded = true
	bike_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	bike_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	bike_sp.position = Vector3(1.48, 0.16, -0.02)
	bike_sp.rotation_degrees = Vector3(0.0, -14.0, 0.0)
	bike_sp.visible = not PaleoBikeQuest.is_display_bike_stolen()
	root.add_child(bike_sp)
	_wheelworks_display_bike = bike_sp

	# Out-front Wooden Bike Rack shifted cleanly east (+4.12m) so Grunt B has open cobbles & zero silhouette overlap!
	HD2DEnvironment.add_box(root, Vector3(0.92, 0.08, 0.48), Vector3(4.12, 0.04, 0.24), wood_dk)
	for brx in [3.76, 4.00, 4.24, 4.48]:
		HD2DEnvironment.add_box(root, Vector3(0.06, 0.46, 0.06), Vector3(brx, 0.25, 0.12), iron_mat)
		HD2DEnvironment.add_box(root, Vector3(0.06, 0.46, 0.06), Vector3(brx, 0.25, 0.36), iron_mat)
		HD2DEnvironment.add_box(root, Vector3(0.06, 0.06, 0.28), Vector3(brx, 0.48, 0.24), iron_mat)
	# Mounted Crimson & Teal Spare Wheel Rims on Back-East Showroom Wall
	HD2DEnvironment.add_quad_screen(root, Vector2(1.42, 0.84), Vector3(1.36, 1.34, -0.855), peg_mat)


func _is_wheelworks_heist_framing_active() -> bool:
	if is_instance_valid(_heist_cutscene_root) and _heist_cutscene_root.visible:
		return true
	if is_instance_valid(zone_ref) and is_instance_valid(zone_ref.ysort_entities):
		for ch in zone_ref.ysort_entities.get_children():
			if ch is WheelwrightNPC and (ch as WheelwrightNPC).is_dialogue_open():
				return true
			if ch is PaleoBikeQuest and (ch as PaleoBikeQuest).is_dialogue_open():
				return true
	return false


func get_heist_cutscene_screen_bounds() -> Dictionary:
	## Projects the feet/base of both Preservation Society Grunts and the snatched Paleo-Bike into logical 384x240
	## viewport coordinates so automated QA can assert zero lower-body clipping against the y=166 dialogue box!
	var res := { "active": false, "max_foot_y": 0.0, "grunt_a_y": 0.0, "grunt_b_y": 0.0, "bike_y": 0.0 }
	if not is_instance_valid(_heist_cutscene_root) or not is_instance_valid(camera):
		return res
	var vp := get_viewport()
	var vp_sz := vp.get_visible_rect().size if vp != null else Vector2(384.0, 240.0)
	var sy := 240.0 / maxf(1.0, vp_sz.y)
	var ga_y := camera.unproject_position(_heist_cutscene_ga.global_position).y * sy if is_instance_valid(_heist_cutscene_ga) else 0.0
	var gb_y := camera.unproject_position(_heist_cutscene_gb.global_position).y * sy if is_instance_valid(_heist_cutscene_gb) else 0.0
	var bk_y := camera.unproject_position(_heist_cutscene_bike.global_position).y * sy if is_instance_valid(_heist_cutscene_bike) else 0.0
	res["active"] = true
	res["grunt_a_y"] = ga_y
	res["grunt_b_y"] = gb_y
	res["bike_y"] = bk_y
	res["max_foot_y"] = maxf(ga_y, maxf(gb_y, bk_y))
	return res


func _orient_heist_grunts_toward_player(ga: HD2DSpriteBillboard, gb: HD2DSpriteBillboard, anchor_root: Node3D) -> void:
	## Angles and faces both Preservation Society Grunts toward the player's approach vector so the
	## confrontation silhouettes read naturally without overlapping Master Cog or the Paleo-Bike.
	var p3: Vector3
	if is_instance_valid(zone_ref) and is_instance_valid(zone_ref.player):
		p3 = _map_2d(zone_ref.player.global_position)
	elif is_instance_valid(player_billboard):
		p3 = player_billboard.position
	elif is_instance_valid(anchor_root):
		p3 = anchor_root.position + Vector3(-4.5, 0.0, 0.8)
	else:
		return

	var base_root_pos := anchor_root.position if is_instance_valid(anchor_root) else Vector3.ZERO
	var grunts: Array[HD2DSpriteBillboard] = [ga, gb]
	for idx in range(grunts.size()):
		var g := grunts[idx]
		if not is_instance_valid(g):
			continue
		var g_world := base_root_pos + g.position
		var to_p := Vector2(p3.x - g_world.x, p3.z - g_world.z)
		if to_p.length_squared() < 0.04:
			to_p = Vector2(-1.0, 0.35)
		g.set_facing_dir(to_p)
		if is_instance_valid(g.sprite):
			# Gentle 3/4 confrontation yaw toward the player's approach vector (preserves crisp pixel nearest!)
			g.sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			var yaw_raw := rad_to_deg(atan2(to_p.x, maxf(2.1, absf(to_p.y) + 2.2))) * 0.42
			var flank_bias := -3.5 if idx == 1 else 2.0
			g.sprite.rotation_degrees = Vector3(0.0, clampf(yaw_raw + flank_bias, -20.0, 20.0), 0.0)


func _on_wheelworks_heist_dash_in(cpos3: Vector3, instant: bool = false) -> void:
	## Step 2 Live Cutscene: Two Preservation Society Grunts dash onto the Wheelworks dais with a dramatic '!'!
	## Shifted cleanly north (-Z) & spaced outward from Master Cog and the Paleo-Bike so all silhouettes
	## stay crisp, non-overlapping, and 100% clear above the bottom dialogue box!
	if is_instance_valid(_heist_cutscene_root):
		_heist_cutscene_root.queue_free()
	_heist_cutscene_root = Node3D.new()
	_heist_cutscene_root.name = "AmberSyndicateHeistCutscene3D"
	_heist_cutscene_root.position = cpos3 + Vector3(1.86, 0.0, -0.28)
	add_child(_heist_cutscene_root)

	_heist_cutscene_ga = HD2DSpriteBillboard.new()
	_heist_cutscene_ga.name = "HeistCutsceneGruntA"
	_heist_cutscene_ga.set_character_role("grunt", 1.38, "bike_a")
	_heist_cutscene_ga.position = Vector3(-0.84, 0.0, -0.06) if instant else Vector3(3.4, 0.0, -0.06)
	_heist_cutscene_ga.set_facing_dir(Vector2.LEFT)
	_heist_cutscene_root.add_child(_heist_cutscene_ga)

	_heist_cutscene_gb = HD2DSpriteBillboard.new()
	_heist_cutscene_gb.name = "HeistCutsceneGruntB"
	_heist_cutscene_gb.set_character_role("grunt", 1.38, "bike_b")
	_heist_cutscene_gb.position = Vector3(1.52, 0.0, 0.02) if instant else Vector3(4.2, 0.0, 0.02)
	_heist_cutscene_gb.set_facing_dir(Vector2.LEFT)
	_heist_cutscene_root.add_child(_heist_cutscene_gb)

	_heist_cutscene_bike = Sprite3D.new()
	_heist_cutscene_bike.name = "SnatchedPaleoBikeSprite3D"
	var btex := HD2DEnvironment.load_pixel_tex("res://assets/props/paleo_bike_display.png")
	if btex != null:
		_heist_cutscene_bike.texture = btex
	_heist_cutscene_bike.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_heist_cutscene_bike.pixel_size = 0.0195
	_heist_cutscene_bike.centered = true
	_heist_cutscene_bike.offset = Vector2(0.0, 32.0)
	_heist_cutscene_bike.shaded = true
	_heist_cutscene_bike.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_heist_cutscene_bike.position = Vector3(0.34, 0.08, 0.24)
	_heist_cutscene_bike.rotation_degrees = Vector3(0.0, -8.0, 0.0)
	_heist_cutscene_bike.visible = false
	_heist_cutscene_root.add_child(_heist_cutscene_bike)

	if instant:
		_orient_heist_grunts_toward_player(_heist_cutscene_ga, _heist_cutscene_gb, _heist_cutscene_root)
	elif is_inside_tree():
		var tw := create_tween().set_parallel(true)
		# Flank both Grunts clearly outward from Master Cog and the red 1,000,000G Paleo-Bike
		# so zero silhouettes overlap and the Paleo-Bike reads cleanly in the open center gap!
		tw.tween_property(_heist_cutscene_ga, "position", Vector3(-0.84, 0.0, -0.06), 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(_heist_cutscene_gb, "position", Vector3(1.52, 0.0, 0.02), 0.38).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.chain().tween_callback(func() -> void:
			_orient_heist_grunts_toward_player(_heist_cutscene_ga, _heist_cutscene_gb, _heist_cutscene_root)
		)


func _on_wheelworks_heist_snatch_bike() -> void:
	if is_instance_valid(_wheelworks_display_bike):
		_wheelworks_display_bike.visible = false
	if is_instance_valid(_heist_cutscene_bike):
		_heist_cutscene_bike.visible = true
	_orient_heist_grunts_toward_player(_heist_cutscene_ga, _heist_cutscene_gb, _heist_cutscene_root)


func _on_wheelworks_heist_flee_east() -> void:
	if is_instance_valid(_wheelworks_display_bike):
		_wheelworks_display_bike.visible = false
	if is_instance_valid(_heist_cutscene_root) and is_inside_tree():
		if is_instance_valid(_heist_cutscene_ga):
			if is_instance_valid(_heist_cutscene_ga.sprite):
				_heist_cutscene_ga.sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				_heist_cutscene_ga.sprite.rotation_degrees = Vector3.ZERO
			_heist_cutscene_ga.set_facing_dir(Vector2.RIGHT)
		if is_instance_valid(_heist_cutscene_gb):
			if is_instance_valid(_heist_cutscene_gb.sprite):
				_heist_cutscene_gb.sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				_heist_cutscene_gb.sprite.rotation_degrees = Vector3.ZERO
			_heist_cutscene_gb.set_facing_dir(Vector2.RIGHT)
		var tw := create_tween()
		tw.tween_property(_heist_cutscene_root, "position:x", _heist_cutscene_root.position.x + 8.5, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			if is_instance_valid(_heist_cutscene_root):
				_heist_cutscene_root.queue_free()
				_heist_cutscene_root = null
		)


func _on_wheelworks_bike_restored() -> void:
	if is_instance_valid(_wheelworks_display_bike):
		_wheelworks_display_bike.visible = true


func pose_heist_confrontation_3d(cpos3: Vector3) -> void:
	## Deterministic visual staging for Fernhollow Paleo-Bike heist confrontation:
	## flanks Preservation Society Grunt A & Grunt B cleanly outward from Master Cog and the Paleo-Bike,
	## facing/angling toward the player's approach vector and framed cleanly above the dialogue box!
	_on_wheelworks_heist_dash_in(cpos3, true)
	_on_wheelworks_heist_snatch_bike()


func _build_3d_bike_obstacle(obs: FieldObstacle) -> void:
	## Grounded HD-2D Bike-Only Muddy Slope or Amber Jump Ramp (unlocked with Paleo-Bike!).
	var op3 := _map_2d(obs.position)
	var r := Node3D.new()
	r.name = "HD2DBikeObstacle_" + obs.name
	r.position = op3
	add_child(r)
	if obs.obstacle_kind == "mud_slope":
		var mud_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.36, 0.24, 0.14), Vector3(1.8, 1.4, 1.0), 0.72, true)
		var slope := HD2DEnvironment.add_box(r, Vector3(1.35, 0.14, 1.05), Vector3(0.0, 0.12, 0.0), mud_m, true)
		slope.rotation_degrees.x = 16.0
	else:
		var wood_m := HD2DEnvironment.make_interior_wood_mat(Color(0.58, 0.38, 0.20), Vector3(1.5, 1.0, 1.0))
		var amber_stripe := HD2DEnvironment.make_emissive_mat(Color("#FFB84D"), 1.05)
		var ramp := HD2DEnvironment.add_box(r, Vector3(1.28, 0.12, 0.96), Vector3(0.0, 0.18, 0.0), wood_m, true)
		ramp.rotation_degrees.x = -18.0
		var chevron := HD2DEnvironment.add_box(r, Vector3(0.82, 0.04, 0.18), Vector3(0.0, 0.26, 0.0), amber_stripe, false)
		chevron.rotation_degrees.x = -18.0


func _spawn_tracked_tree(style: String, world_pos: Vector3, base_scale: float, seed_idx: int, custom_tint: Color = Color.WHITE, with_shadows: bool = true) -> HD2DTree:
	var tr := HD2DTree.spawn_tree(style, world_pos, base_scale, seed_idx, custom_tint, with_shadows)
	add_child(tr)
	for sm in tr.get_fade_materials():
		_fg_fade_mats.append(sm)
	return tr


func _build_route1_meadow_details() -> void:
	## Breaks up Route 1's meadow with winding packed-dirt foot-trails and 70+ non-colliding
	## micro-detail Sprite3D & ground decal props (prehistoric ferns, yellow/white wildflowers,
	## clover tufts, flat basalt pebbles & fallen twigs) — zero collision impact!
	var detail_root := Node3D.new()
	detail_root.name = "Route1MeadowScatterAndTrails"
	add_child(detail_root)

	# 1. Soft Winding Packed-Dirt Foot-Trails branching from central road to Grass, Berries, Nursery & Honey Tree!
	var dirt_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_dirt_trail_patch.png")
	if dirt_tex != null:
		var trail_curves: Array[Array] = [
			# West branch: central road -> Scout Toby / Oran-Sap Berry Cycad -> West Tall Grass clearing
			[Vector2(22.4, 25.4), Vector2(20.6, 25.0), Vector2(18.8, 24.4), Vector2(17.1, 24.1), Vector2(15.4, 23.6)],
			# West-North branch: trailside bench -> Soil Plot 01 -> Fossil Hunter Rex / North Marsh Grass
			[Vector2(21.8, 17.6), Vector2(19.6, 17.8), Vector2(17.6, 18.2), Vector2(16.0, 17.0), Vector2(14.8, 15.2)],
			# East branch: central road -> Ranger Mira -> East Tall Grass & Honey Tree clearing
			[Vector2(25.8, 17.4), Vector2(27.8, 17.0), Vector2(29.8, 16.4), Vector2(31.8, 15.4), Vector2(33.4, 14.0)],
			# East-North branch: road -> Cinder-Pecha Berry Cycad -> Honey Tree
			[Vector2(26.2, 12.6), Vector2(28.4, 11.8), Vector2(30.4, 11.4), Vector2(32.8, 12.2)],
			# South-East branch: central road -> Nursery Bench -> Fossil Nursery porch
			[Vector2(25.6, 29.4), Vector2(27.6, 29.8), Vector2(29.8, 30.2), Vector2(32.0, 30.4), Vector2(34.2, 30.2)],
		]
		var di := 0
		for curve in trail_curves:
			for pt_v in curve:
				var pt: Vector2 = pt_v as Vector2
				var dsp := Sprite3D.new()
				dsp.name = "DirtTrailPatch_%d" % di
				dsp.texture = dirt_tex
				dsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				dsp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
				dsp.shaded = true
				dsp.double_sided = true
				dsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				dsp.rotation_degrees = Vector3(-90.0, float((di * 47) % 360), 0.0)
				dsp.pixel_size = (2.15 + float(di % 3) * 0.22) / 48.0
				dsp.position = Vector3(pt.x, 0.032 + float(di % 3) * 0.001, pt.y)
				detail_root.add_child(dsp)
				di += 1

	# 2. Layered Non-Colliding Meadow Micro-Scatter (small ferns, yellow/white wildflowers, pebbles & twigs!)
	var fern_a := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_ferns_a.png")
	var fern_b := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_ferns_b.png")
	var flw_a := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_wildflowers_a.png")
	var flw_b := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_wildflowers_b.png")
	var peb_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_pebbles_twigs.png")

	var scatter_idx := 0
	for gx in range(5, 43, 3):
		for gz in range(5, 32, 3):
			var h := absi((gx * 73856093) ^ (gz * 19349663) ^ 4219)
			if (h % 3) == 0:
				continue
			var sx := float(gx) + (float((h >> 3) % 100) / 100.0 - 0.5) * 2.1
			var sz := float(gz) + (float((h >> 9) % 100) / 100.0 - 0.5) * 2.1
			# Keep paved cobblestone tiles (main road + crossroads), pond water, and Fossil Nursery footprint cleanly clear!
			if absf(sx - 24.0) < 2.2:
				continue
			if sx > 29.0 and sx < 36.0 and sz > 26.0 and sz < 32.0:
				continue
			if is_instance_valid(zone_ref.detail_layer):
				var on_paved := false
				for ox in [-0.55, 0.0, 0.55]:
					for oz in [-0.55, 0.0, 0.55]:
						var cell := Vector2i(int(floor(sx + ox)), int(floor(sz + oz)))
						if zone_ref.detail_layer.get_cell_source_id(cell) != -1:
							var ac := zone_ref.detail_layer.get_cell_atlas_coords(cell)
							if ac == OverworldZone2D.ATLAS_TILE_ROAD or ac == OverworldZone2D.ATLAS_TILE_SKYBRIDGE or ac == OverworldZone2D.ATLAS_TILE_CONDUIT:
								on_paved = true
								break
					if on_paved:
						break
				if on_paved:
					continue
			var kind := h % 5
			if kind == 4 and peb_tex != null:
				# Flat pebbles & fallen twigs horizontal decal
				var psp := Sprite3D.new()
				psp.name = "MeadowPebbles_%d" % scatter_idx
				psp.texture = peb_tex
				psp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				psp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
				psp.shaded = true
				psp.double_sided = true
				psp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				psp.rotation_degrees = Vector3(-90.0, float((h % 8) * 45), 0.0)
				psp.pixel_size = 0.85 / 32.0
				psp.position = Vector3(sx, 0.036, sz)
				detail_root.add_child(psp)
			else:
				var tex: Texture2D = fern_a if kind == 0 else (fern_b if kind == 1 else (flw_a if kind == 2 else flw_b))
				if tex == null:
					continue
				var sp := Sprite3D.new()
				sp.name = "MeadowMicroFlora_%d" % scatter_idx
				sp.texture = tex
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
				sp.shaded = true
				sp.double_sided = true
				sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sp.flip_h = ((h >> 5) % 2 == 1)
				var is_fern := (kind <= 1)
				var target_h := (0.48 + float(h % 4) * 0.06) if is_fern else (0.34 + float(h % 3) * 0.05)
				var th := maxf(1.0, float(tex.get_height()))
				sp.pixel_size = target_h / th
				sp.offset = Vector2(0.0, th * 0.46)
				sp.position = Vector3(sx, 0.015, sz)
				detail_root.add_child(sp)
			scatter_idx += 1


func _build_fernhollow_ground_details() -> void:
	## Breaks up Fernhollow's smooth sunlit lawn with non-colliding, subtly desaturated HD-2D pixel-art
	## grass tufts, small prehistoric fern clusters, and flat mossy pebbles along cobblestone road
	## borders, building foundations, and open meadow pockets so characters remain the highest-contrast focal points.
	var detail_root := Node3D.new()
	detail_root.name = "FernhollowGroundDetails"
	add_child(detail_root)

	var tuft_a := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_grass_tuft_a.png")
	var tuft_b := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_grass_tuft_b.png")
	var fern_a := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_ferns_a.png")
	var fern_b := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_ferns_b.png")
	var moss_peb := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_mossy_pebbles.png")
	var twig_peb := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_pebbles_twigs.png")
	if tuft_a == null and fern_a == null and moss_peb == null:
		return

	# Collect solid building & stall footprints so decorative scatter hugs foundations without ever clipping inside!
	var exclude_rects: Array[Rect2] = []
	var foundation_spots: Array[Dictionary] = []
	var ysort := zone_ref.ysort_entities if is_instance_valid(zone_ref) else null
	if ysort != null:
		for ch in ysort.get_children():
			if ch is OverworldBuilding:
				var b := ch as OverworldBuilding
				var bpos := _map_2d(b.position + Vector2(0.0, -b.footprint_size.y * 0.5))
				var is_med := (b.building_preset == "med_bay")
				var hx := 3.05 if is_med else maxf(2.45, b.footprint_size.x / 32.0 + 0.50)
				var hz_back := 2.05 if is_med else maxf(1.80, b.footprint_size.y / 32.0 + 0.42)
				var hz_front := 2.38 if is_med else maxf(1.90, b.footprint_size.y / 32.0 + 0.45)
				exclude_rects.append(Rect2(bpos.x - hx, bpos.z - hz_back, hx * 2.0, hz_back + hz_front))

				# Curated foundation border points (left/right walls, back corners, and outer front corners — doorways clear!)
				var fpts: Array[Array] = [
					[Vector2(bpos.x - hx - 0.32, bpos.z + hz_front * 0.62), "fern"],
					[Vector2(bpos.x - hx - 0.44, bpos.z + 0.35), "tuft"],
					[Vector2(bpos.x - hx - 0.38, bpos.z - 0.45), "fern"],
					[Vector2(bpos.x - hx - 0.28, bpos.z - hz_back * 0.78), "pebble"],
					[Vector2(bpos.x - hx * 0.52, bpos.z - hz_back - 0.34), "tuft"],
					[Vector2(bpos.x + hx * 0.52, bpos.z - hz_back - 0.34), "fern"],
					[Vector2(bpos.x + hx + 0.32, bpos.z + hz_front * 0.62), "fern"],
					[Vector2(bpos.x + hx + 0.44, bpos.z + 0.32), "tuft"],
					[Vector2(bpos.x + hx + 0.38, bpos.z - 0.42), "fern"],
					[Vector2(bpos.x + hx + 0.30, bpos.z - hz_back * 0.74), "pebble"],
					[Vector2(bpos.x - hx + 0.18, bpos.z + hz_front + 0.28), "pebble"],
					[Vector2(bpos.x + hx - 0.18, bpos.z + hz_front + 0.28), "tuft"],
				]
				for fp in fpts:
					foundation_spots.append({ "pt": fp[0] as Vector2, "kind": str(fp[1]) })
			elif ch is WheelwrightNPC:
				var cpos3 := _map_2d((ch as Node2D).position)
				# Keep Wheelworks stall apron, Master Cog, heist dais, and shifted east bike rack clean
				exclude_rects.append(Rect2(cpos3.x - 2.95, cpos3.z - 1.25, 7.85, 2.75))
				for wpt in [
					[Vector2(cpos3.x - 3.18, cpos3.z + 0.28), "fern"],
					[Vector2(cpos3.x - 3.05, cpos3.z - 0.85), "tuft"],
					[Vector2(cpos3.x - 1.75, cpos3.z - 1.48), "fern"],
					[Vector2(cpos3.x - 0.45, cpos3.z - 1.54), "tuft"],
					[Vector2(cpos3.x + 0.65, cpos3.z - 1.50), "pebble"],
					[Vector2(cpos3.x + 2.05, cpos3.z - 1.46), "fern"],
				]:
					foundation_spots.append({ "pt": wpt[0] as Vector2, "kind": str(wpt[1]) })

	var placed_pts: Array[Vector2] = []

	var is_clear_spot := func(pt: Vector2, min_sep: float, allow_near_road: bool) -> bool:
		if pt.x < 3.0 or pt.y < 3.0 or pt.x > float(zone_ref.map_tiles_w) - 3.0 or pt.y > float(zone_ref.map_tiles_h) - 3.0:
			return false
		var check_r := 0.34 if allow_near_road else 0.72
		for ox in [-check_r, 0.0, check_r]:
			for oz in [-check_r, 0.0, check_r]:
				var c := Vector2i(int(floor(pt.x + ox)), int(floor(pt.y + oz)))
				if _road_cells.has(c) or _boardwalk_cells.has(c):
					return false
				if zone_ref.ground_layer != null and zone_ref.ground_layer.get_cell_atlas_coords(c) == OverworldZone2D.ATLAS_TILE_WATER:
					return false
		for er in exclude_rects:
			if er.has_point(pt):
				return false
		var min_sq := min_sep * min_sep
		for prev in placed_pts:
			if prev.distance_squared_to(pt) < min_sq:
				return false
		return true

	var spawn_ground_prop := func(pt: Vector2, kind: String, seed_v: int) -> void:
		var idx := detail_root.get_child_count()
		if kind == "pebble":
			var ptex: Texture2D = moss_peb if (moss_peb != null and (seed_v % 3 != 0 or twig_peb == null)) else twig_peb
			if ptex == null:
				return
			var psp := Sprite3D.new()
			psp.name = "FernhollowPebbles_%d" % idx
			psp.texture = ptex
			psp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			psp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			psp.shaded = true
			psp.double_sided = true
			psp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			psp.rotation_degrees = Vector3(-90.0, float((seed_v % 8) * 45), 0.0)
			var pw := maxf(1.0, float(ptex.get_width()))
			psp.pixel_size = (0.72 + float(seed_v % 3) * 0.09) / pw
			psp.modulate = Color(0.88, 0.89, 0.84, 0.95)
			psp.position = Vector3(pt.x, 0.036 + float(idx % 3) * 0.001, pt.y)
			detail_root.add_child(psp)
		else:
			var is_fern := (kind == "fern")
			var ftex: Texture2D = null
			if is_fern:
				ftex = fern_a if (seed_v % 2 == 0 or fern_b == null) else fern_b
			else:
				ftex = tuft_a if (seed_v % 2 == 0 or tuft_b == null) else tuft_b
			if ftex == null:
				return
			var sp := Sprite3D.new()
			sp.name = ("FernhollowFern_%d" if is_fern else "FernhollowTuft_%d") % idx
			sp.texture = ftex
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			sp.shaded = true
			sp.double_sided = true
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sp.flip_h = ((seed_v >> 3) % 2 == 1)
			var target_h := (0.46 + float(seed_v % 3) * 0.06) if is_fern else (0.36 + float(seed_v % 3) * 0.05)
			var th := maxf(1.0, float(ftex.get_height()))
			sp.pixel_size = target_h / th
			sp.offset = Vector2(0.0, th * 0.45)
			# Slightly desaturated olive-sage tint so player, follower dinosaur & NPCs stay the boldest focal points
			sp.modulate = Color(0.78, 0.84, 0.74) if is_fern else Color(0.85, 0.90, 0.79)
			sp.position = Vector3(pt.x, 0.014, pt.y)
			detail_root.add_child(sp)
		placed_pts.append(pt)

	# 1. Building & Stall Foundation Framing (Med-Bay, Trial #2 Arena, Dojo, Wheelworks)
	for fi in range(foundation_spots.size()):
		var fsd: Dictionary = foundation_spots[fi]
		var fpt: Vector2 = fsd["pt"] as Vector2
		if is_clear_spot.call(fpt, 0.68, true):
			spawn_ground_prop.call(fpt, str(fsd["kind"]), 1700 + fi * 31)

	# 2. Cobblestone Path Border Tufts, Small Ferns & Mossy Pebbles
	var edge_dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for cell_v in _road_cells.keys():
		var cell: Vector2i = cell_v as Vector2i
		for dir_v: Vector2i in edge_dirs:
			var nb: Vector2i = cell + dir_v
			if _road_cells.has(nb):
				continue
			var h: int = absi((cell.x * 73856093) ^ (cell.y * 19349663) ^ (dir_v.x * 83492791) ^ (dir_v.y * 2971215073) ^ 9137)
			if (h % 4) == 0:
				continue
			var jitter_perp := (float((h >> 4) % 100) / 100.0 - 0.5) * 0.52
			var push_out := 0.58 + float((h >> 10) % 4) * 0.13
			var px := float(cell.x) + 0.5 + float(dir_v.x) * push_out + float(dir_v.y) * jitter_perp
			var pz := float(cell.y) + 0.5 + float(dir_v.y) * push_out + float(dir_v.x) * jitter_perp
			var bpt := Vector2(px, pz)
			if not is_clear_spot.call(bpt, 0.76, true):
				continue
			var roll := h % 10
			var kind := "tuft" if roll < 5 else ("fern" if roll < 8 else "pebble")
			spawn_ground_prop.call(bpt, kind, h)

	# 3. Gentle Open-Lawn Grass Tufts, Ferns & Mossy Pebbles breaking up large smooth grass fields
	for gx in range(4, zone_ref.map_tiles_w - 3, 2):
		for gz in range(4, zone_ref.map_tiles_h - 3, 2):
			var h2: int = absi((gx * 49979687) ^ (gz * 15485863) ^ 6113)
			if (h2 % 5) >= 3:
				continue
			var lx := float(gx) + (float((h2 >> 3) % 100) / 100.0 - 0.5) * 1.45
			var lz := float(gz) + (float((h2 >> 10) % 100) / 100.0 - 0.5) * 1.45
			var lpt := Vector2(lx, lz)
			if not is_clear_spot.call(lpt, 1.22, false):
				continue
			var lroll := h2 % 12
			var lkind := "tuft" if lroll < 7 else ("fern" if lroll < 10 else "pebble")
			spawn_ground_prop.call(lpt, lkind, h2)


func _build_basalt_haven_ground_details() -> void:
	## Dapples Basalt Haven's open green lawns with low-contrast, non-colliding HD-2D pixel-art
	## grass tufts, wild clover patches, and tiny mossy pebbles — breaking up flat geometric green
	## spaces (especially around the left basalt boulder cluster, right potted plant, house yard & plaza borders).
	var detail_root := Node3D.new()
	detail_root.name = "BasaltHavenGroundDetails"
	add_child(detail_root)

	var tuft_a := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_grass_tuft_a.png")
	var tuft_b := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_grass_tuft_b.png")
	var clover_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_clover_patch.png")
	var moss_peb := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_mossy_pebbles.png")
	var twig_peb := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_pebbles_twigs.png")
	if tuft_a == null and clover_tex == null and moss_peb == null:
		return

	# Exclude building footprints, water pond, NE coastal cove, and flower beds so scatter stays organic
	var exclude_rects: Array[Rect2] = [
		Rect2(3.4, 12.2, 6.4, 5.6),    # Western garden spring pond + pebble banks
		Rect2(27.0, 0.0, 18.0, 6.6),   # NE coastal cove & fishing pier bank
		Rect2(7.5, 24.4, 1.7, 1.5),    # Player's House front-west crates & barrel footprint
		Rect2(4.9, 21.5, 1.8, 1.6),    # Left basalt boulder cluster core
		Rect2(13.0, 21.9, 2.2, 1.4),   # Right yard flower bed core
	]
	var ysort := zone_ref.ysort_entities if is_instance_valid(zone_ref) else null
	if ysort != null:
		for ch in ysort.get_children():
			if ch is OverworldBuilding:
				var b := ch as OverworldBuilding
				var bpos := _map_2d(b.position + Vector2(0.0, -b.footprint_size.y * 0.5))
				var hx := maxf(2.55, b.footprint_size.x / 32.0 + 0.55)
				var hz := maxf(1.95, b.footprint_size.y / 32.0 + 0.50)
				exclude_rects.append(Rect2(bpos.x - hx, bpos.z - hz, hx * 2.0, hz * 2.0))

	var placed_pts: Array[Vector2] = []

	var is_clear_spot := func(pt: Vector2, min_sep: float, allow_near_road: bool) -> bool:
		if pt.x < 3.0 or pt.y < 3.0 or pt.x > float(zone_ref.map_tiles_w) - 3.0 or pt.y > float(zone_ref.map_tiles_h) - 2.5:
			return false
		var check_r := 0.34 if allow_near_road else 0.72
		for ox in [-check_r, 0.0, check_r]:
			for oz in [-check_r, 0.0, check_r]:
				var c := Vector2i(int(floor(pt.x + ox)), int(floor(pt.y + oz)))
				if _road_cells.has(c):
					return false
		for er in exclude_rects:
			if er.has_point(pt):
				return false
		var min_sq := min_sep * min_sep
		for prev in placed_pts:
			if prev.distance_squared_to(pt) < min_sq:
				return false
		return true

	var spawn_bh_prop := func(pt: Vector2, kind: String, seed_v: int) -> void:
		var idx := detail_root.get_child_count()
		if kind == "clover" and clover_tex != null:
			var csp := Sprite3D.new()
			csp.name = "BasaltHavenClover_%d" % idx
			csp.texture = clover_tex
			csp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			csp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			csp.shaded = true
			csp.double_sided = true
			csp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			csp.rotation_degrees = Vector3(-90.0, float((seed_v % 8) * 45), 0.0)
			var cw := maxf(1.0, float(clover_tex.get_width()))
			csp.pixel_size = (0.78 + float(seed_v % 3) * 0.10) / cw
			csp.modulate = Color(0.85, 0.90, 0.79, 0.92)
			csp.position = Vector3(pt.x, 0.032 + float(idx % 3) * 0.001, pt.y)
			detail_root.add_child(csp)
		elif kind == "pebble":
			var ptex: Texture2D = moss_peb if (moss_peb != null and (seed_v % 3 != 0 or twig_peb == null)) else twig_peb
			if ptex == null:
				return
			var psp := Sprite3D.new()
			psp.name = "BasaltHavenPebbles_%d" % idx
			psp.texture = ptex
			psp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			psp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			psp.shaded = true
			psp.double_sided = true
			psp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			psp.rotation_degrees = Vector3(-90.0, float((seed_v % 8) * 45), 0.0)
			var pw := maxf(1.0, float(ptex.get_width()))
			psp.pixel_size = (0.62 + float(seed_v % 3) * 0.09) / pw
			psp.modulate = Color(0.86, 0.87, 0.82, 0.92)
			psp.position = Vector3(pt.x, 0.035 + float(idx % 3) * 0.001, pt.y)
			detail_root.add_child(psp)
		else:
			var ttex: Texture2D = tuft_a if (seed_v % 2 == 0 or tuft_b == null) else tuft_b
			if ttex == null:
				return
			var sp := Sprite3D.new()
			sp.name = "BasaltHavenTuft_%d" % idx
			sp.texture = ttex
			sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sp.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			sp.shaded = true
			sp.double_sided = true
			sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sp.flip_h = ((seed_v >> 3) % 2 == 1)
			var target_h := 0.32 + float(seed_v % 3) * 0.045
			var th := maxf(1.0, float(ttex.get_height()))
			sp.pixel_size = target_h / th
			sp.offset = Vector2(0.0, th * 0.45)
			sp.modulate = Color(0.84, 0.89, 0.78)
			sp.position = Vector3(pt.x, 0.014, pt.y)
			detail_root.add_child(sp)
		placed_pts.append(pt)

	# 1. Curated Front-Yard Lawn Clusters (Left basalt boulder lawn + Right potted-plant & flower-bed lawn!)
	var hero_yard_spots: Array[Array] = [
		# Left open lawn around basalt boulder cluster (5.8, 22.3), crates (8.38, 25.18) & south-left fence
		[Vector2(6.95, 22.95), "clover"],
		[Vector2(4.65, 23.65), "tuft"],
		[Vector2(6.15, 24.15), "pebble"],
		[Vector2(7.45, 23.85), "tuft"],
		[Vector2(5.25, 24.95), "clover"],
		[Vector2(6.55, 25.10), "tuft"],
		[Vector2(5.45, 26.25), "tuft"],
		[Vector2(7.85, 26.45), "pebble"],
		[Vector2(4.45, 21.85), "tuft"],
		[Vector2(7.35, 21.55), "clover"],
		# Right open lawn around terracotta potted plant (17.0, 20.4), flower bed (14.1, 22.6) & east yard fence
		[Vector2(15.65, 20.55), "clover"],
		[Vector2(16.25, 21.35), "tuft"],
		[Vector2(17.75, 21.15), "pebble"],
		[Vector2(15.35, 21.85), "tuft"],
		[Vector2(16.65, 22.45), "clover"],
		[Vector2(15.85, 23.35), "tuft"],
		[Vector2(14.85, 23.75), "pebble"],
		[Vector2(16.95, 23.65), "tuft"],
		[Vector2(13.65, 26.55), "clover"],
		[Vector2(15.35, 26.45), "tuft"],
		[Vector2(16.25, 26.65), "pebble"],
	]
	for hi in range(hero_yard_spots.size()):
		var hpt: Vector2 = hero_yard_spots[hi][0] as Vector2
		if is_clear_spot.call(hpt, 0.72, true):
			spawn_bh_prop.call(hpt, str(hero_yard_spots[hi][1]), 3100 + hi * 29)

	# 2. Cobblestone Path Border Tufts, Clover & Tiny Pebbles
	var edge_dirs: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]
	for cell_v in _road_cells.keys():
		var cell: Vector2i = cell_v as Vector2i
		for dir_v: Vector2i in edge_dirs:
			var nb: Vector2i = cell + dir_v
			if _road_cells.has(nb):
				continue
			var h: int = absi((cell.x * 73856093) ^ (cell.y * 19349663) ^ (dir_v.x * 83492791) ^ (dir_v.y * 2971215073) ^ 4271)
			if (h % 3) == 0:
				continue
			var jitter_perp := (float((h >> 4) % 100) / 100.0 - 0.5) * 0.50
			var push_out := 0.58 + float((h >> 10) % 4) * 0.12
			var bpt := Vector2(
				float(cell.x) + 0.5 + float(dir_v.x) * push_out + float(dir_v.y) * jitter_perp,
				float(cell.y) + 0.5 + float(dir_v.y) * push_out + float(dir_v.x) * jitter_perp
			)
			if not is_clear_spot.call(bpt, 0.88, true):
				continue
			var roll := h % 10
			var kind := "tuft" if roll < 5 else ("clover" if roll < 8 else "pebble")
			spawn_bh_prop.call(bpt, kind, h)

	# 3. Gentle Open-Lawn Dapple Pass across all remaining green lawn clearings
	for gx in range(4, zone_ref.map_tiles_w - 3, 2):
		for gz in range(6, zone_ref.map_tiles_h - 3, 2):
			var h2: int = absi((gx * 49979687) ^ (gz * 15485863) ^ 8231)
			if (h2 % 5) >= 3:
				continue
			var lpt := Vector2(
				float(gx) + (float((h2 >> 3) % 100) / 100.0 - 0.5) * 1.40,
				float(gz) + (float((h2 >> 10) % 100) / 100.0 - 0.5) * 1.40
			)
			if not is_clear_spot.call(lpt, 1.32, false):
				continue
			var lroll := h2 % 12
			var lkind := "tuft" if lroll < 6 else ("clover" if lroll < 10 else "pebble")
			spawn_bh_prop.call(lpt, lkind, h2)


static var _cached_capsule_tex: ImageTexture = null
static var _cached_tent_tex: ImageTexture = null
static var _cached_storm_glass_tex: ImageTexture = null
static var _cached_campfire_tex: ImageTexture = null


static var _cached_overworld_item_tex: Dictionary = {}


static func _load_overworld_hd2d_item_spec(item_id: String) -> Dictionary:
	## Maps any OverworldPickup item_id to a bespoke 32x32 / 48x48 HD-2D pixel-art billboard
	## sprite + warm category accent light (zero 3D primitive geometry!).
	var id_l := item_id.strip_edges().to_lower()
	var path := "res://assets/sprites/items/overworld_hd2d/item_ball_amber.png"
	var glow_col := Color("#FFB84D")
	var px_sz := 0.023
	var base_y := 0.34
	if id_l.begins_with("tm_"):
		path = "res://assets/sprites/items/overworld_hd2d/item_tm_capsule.png"
		glow_col = Color("#5AE8FF")
		px_sz = 0.021
		base_y = 0.48
	elif id_l.contains("fossil") or id_l.contains("amber_mosquito") or id_l == "old_amber":
		path = "res://assets/sprites/items/overworld_hd2d/item_fossil_amber.png"
		glow_col = Color("#FFAA3B")
		px_sz = 0.024
		base_y = 0.36
	elif id_l.contains("berry") or id_l.contains("honey") or id_l.contains("mulch") or id_l.contains("herb") or id_l.contains("mint"):
		path = "res://assets/sprites/items/overworld_hd2d/item_berry_basket.png"
		glow_col = Color("#8CE668")
		px_sz = 0.025
		base_y = 0.38
	elif id_l.contains("potion") or id_l.contains("revive") or id_l.contains("heal") or id_l.contains("restore") or id_l.contains("elixir") or id_l.contains("nectar") or id_l.contains("tonic") or id_l.contains("candy") or id_l in ["antidote", "fresh_water", "soda_pop", "amber_lemonade", "hp_up", "protein", "iron", "calcium", "zinc", "carbos"]:
		path = "res://assets/sprites/items/overworld_hd2d/item_potion_flask.png"
		glow_col = Color("#72F0A8")
		px_sz = 0.024
		base_y = 0.38
	elif id_l.contains("ball") or id_l.contains("orb"):
		if id_l == "poke_ball":
			path = "res://assets/sprites/items/overworld_hd2d/item_ball_pokeball.png"
			glow_col = Color("#FF7868")
		elif id_l.contains("great"):
			path = "res://assets/sprites/items/overworld_hd2d/item_ball_great.png"
			glow_col = Color("#5EA8FF")
		elif id_l.contains("ultra"):
			path = "res://assets/sprites/items/overworld_hd2d/item_ball_ultra.png"
			glow_col = Color("#FFD658")
		else:
			path = "res://assets/sprites/items/overworld_hd2d/item_ball_amber.png"
			glow_col = Color("#FFB84D")
	elif id_l.contains("relic") or id_l.contains("charm") or id_l.contains("splicer") or id_l.contains("plate") or id_l.contains("stone") or id_l.contains("shard") or id_l.contains("heart") or id_l.contains("core") or id_l.contains("sash") or id_l.contains("band") or id_l.contains("specs") or id_l.contains("scarf") or id_l.contains("vest") or id_l.contains("boots") or id_l.contains("helmet") or id_l in ["leftovers", "life_orb", "eviolite", "scope_lens", "ability_capsule", "ability_patch"]:
		# Use the item's dedicated 32x32 HD-2D icon if available, else the ornate astrolabe reliquary!
		var direct_ico := HD2DMenuIcons.get_item_icon_path(id_l)
		if not direct_ico.is_empty():
			path = direct_ico
		else:
			path = "res://assets/sprites/items/overworld_hd2d/item_key_reliquary.png"
		glow_col = Color("#FFD464")
		px_sz = 0.024
		base_y = 0.38

	var tex: Texture2D = null
	if _cached_overworld_item_tex.has(path):
		tex = _cached_overworld_item_tex[path] as Texture2D
	else:
		tex = HD2DEnvironment.load_pixel_tex(path)
		if tex == null:
			tex = _make_amber_capsule_texture()
		_cached_overworld_item_tex[path] = tex
	return { "texture": tex, "glow": glow_col, "pixel_size": px_sz, "base_y": base_y }


func _build_3d_amber_capsule(pk: OverworldPickup) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DAmberCapsule_" + pk.name
	root.position = _map_2d(pk.position)
	root.visible = pk.visible

	# Soft two-tone pixel contact shadow grounding the HD-2D item sprite cleanly into the terrain
	var sh_sp := _make_ground_oval_shadow_3d(Vector2(0.76, 0.52), 0.44)
	sh_sp.name = "ItemContactShadow3D"
	root.add_child(sh_sp)

	var spec := _load_overworld_hd2d_item_spec(pk.item_id)
	var base_y: float = float(spec["base_y"])

	var cap_sp := Sprite3D.new()
	cap_sp.name = "AmberCapsuleSprite"
	cap_sp.set_meta("no_contact_shadow", true)
	cap_sp.texture = spec["texture"] as Texture2D
	cap_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cap_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	cap_sp.alpha_scissor_threshold = 0.45
	cap_sp.shaded = false
	cap_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	cap_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cap_sp.pixel_size = float(spec["pixel_size"])
	cap_sp.position = Vector3(0.0, base_y, 0.0)
	root.add_child(cap_sp)

	var glow := OmniLight3D.new()
	glow.light_color = spec["glow"] as Color
	glow.light_energy = 0.82
	glow.omni_range = 2.15
	glow.position = Vector3(0.0, base_y + 0.14, 0.14)
	root.add_child(glow)

	_amber_capsule_pairs.append({
		"node2d": pk,
		"root": root,
		"sprite": cap_sp,
		"base_y": base_y,
		"phase": float(_amber_capsule_pairs.size()) * 1.65,
	})
	return root


func _build_3d_route_campsite(cs: RouteCampsiteSpot) -> Node3D:
	## Cozy HD-2D Route Campsite Clearing: expedition canvas tent, stone fire-ring,
	## crackling layered pixel campfire + warm flickering OmniLight3D, sitting logs,
	## and up to 3 of the player's active party creatures idling/hopping around the fire!
	var root := Node3D.new()
	root.name = "HD2DRouteCampsite_" + cs.name
	root.position = _map_2d(cs.position)

	var is_rimwatch := zone_ref != null and zone_ref.zone_id == "rimwatch_camp"
	if is_rimwatch:
		root.position.y = 0.064
	else:
		# 1. Warm compacted dirt clearing pad
		var pad_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color(0.54, 0.44, 0.34), Vector3(1.8, 1.8, 1.0), 0.94, true)
		HD2DEnvironment.add_box(root, Vector3(3.8, 0.04, 3.0), Vector3(0.0, 0.02, 0.0), pad_mat, false)

		# 2. Pixel-Art Prehistoric Expedition Canvas Tent behind the fire (skipped in Rimwatch which has true 3D tents!)
		var tent_sp := Sprite3D.new()
		tent_sp.name = "CampExpeditionTent3D"
		tent_sp.texture = _make_campsite_tent_texture()
		tent_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		tent_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		tent_sp.alpha_scissor_threshold = 0.50
		tent_sp.shaded = true
		tent_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		tent_sp.pixel_size = 0.042
		tent_sp.offset = Vector2(0.0, 23.0)
		tent_sp.position = Vector3(-1.25, 0.03, -0.95)
		root.add_child(tent_sp)

	# 3. Hand-Crafted HD-2D Expedition Stone-Ring Tripod Kettle Campfire + Refined Walnut Sitting Logs!
	var log_mat := HD2DEnvironment.make_walnut_cabinet_mat(Color(0.86, 0.74, 0.62))
	if not is_rimwatch:
		# Refined carved sitting logs flanking the route campfire
		HD2DEnvironment.add_box(root, Vector3(0.95, 0.22, 0.28), Vector3(1.22, 0.11, 0.26), log_mat)
		HD2DEnvironment.add_box(root, Vector3(0.95, 0.22, 0.28), Vector3(-0.08, 0.11, 1.08), log_mat)

	var cf_scale := 1.42 if is_rimwatch else 1.08
	var flame_sp := HD2DEnvironment.make_ow_prop_sprite(root, "campfire_tripod_kettle.png", Vector3(0.0, 0.02, 0.04), 1.48 * cf_scale, 1.76 * cf_scale, -10.0, false, "CampfireFlame3D")
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.015, 0.06), Vector2(1.48 * cf_scale, 0.96 * cf_scale), 0.48)

	var fire_light := OmniLight3D.new()
	fire_light.name = "CampfireWarmLight"
	fire_light.light_color = Color("#FF9E3C")
	fire_light.light_energy = 1.15
	fire_light.omni_range = 5.2
	fire_light.position = Vector3(0.0, 0.85, 0.35)
	root.add_child(fire_light)

	# 4. Active Party Creatures Idling & Playing Around the Campfire!
	var party_bbs: Array[Dictionary] = []
	var offsets: Array[Vector3] = [
		Vector3(0.95, 0.0, -0.62),
		Vector3(-1.05, 0.0, 0.56),
		Vector3(0.68, 0.0, 0.84),
	]
	if GameState != null:
		var spawned := 0
		for pm in GameState.party:
			if spawned >= 3:
				break
			if not (pm is Dictionary) or bool((pm as Dictionary).get("is_egg", false)):
				continue
			var sp_id := str((pm as Dictionary).get("species_id", "kindlony")).strip_edges().to_lower()
			var pbb := HD2DSpriteBillboard.new()
			pbb.name = "CampPartyMon_%d_%s" % [spawned, sp_id]
			var sp_tex := BW2SpriteAtlas.get_species_texture(sp_id)
			if sp_tex != null:
				pbb.set_creature_texture(sp_tex, 0.92, offsets[spawned].x > 0.0, true, sp_id)
			pbb.position = offsets[spawned]
			root.add_child(pbb)
			party_bbs.append({ "bb": pbb, "base_pos": offsets[spawned] })
			spawned += 1

	_campsite_pairs.append({
		"node2d": cs,
		"root": root,
		"flame_sp": flame_sp,
		"fire_light": fire_light,
		"party_bbs": party_bbs,
		"phase": float(_campsite_pairs.size()) * 1.3,
	})
	return root


static func _make_amber_capsule_texture() -> Texture2D:
	if _cached_capsule_tex != null:
		return _cached_capsule_tex
	var loaded := HD2DEnvironment.load_pixel_tex("res://assets/sprites/items/overworld_hd2d/item_ball_amber.png")
	if loaded != null:
		return loaded
	var w := 16
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#1E1610")
	var amber_hi := Color("#FFE684")
	var amber_mid := Color("#F49D2A")
	var amber_sh := Color("#B85A18")
	var bronze := Color("#4A3A2B")
	var ivory := Color("#F2E6CE")
	var center := Vector2(7.5, 7.5)
	for y in range(h):
		for x in range(w):
			var d := Vector2(float(x), float(y)).distance_to(center)
			if d > 6.6:
				continue
			if d >= 5.6:
				img.set_pixel(x, y, outline)
			elif y == 7 or y == 8:
				if absf(float(x) - 7.5) <= 1.8:
					img.set_pixel(x, y, amber_hi if y == 7 else ivory)
				else:
					img.set_pixel(x, y, bronze)
			elif y < 7:
				if x <= 6 and y <= 4:
					img.set_pixel(x, y, amber_hi)
				elif x >= 10:
					img.set_pixel(x, y, amber_sh)
				else:
					img.set_pixel(x, y, amber_mid)
			else:
				img.set_pixel(x, y, ivory if x < 10 else Color("#C8B89A"))
	_cached_capsule_tex = ImageTexture.create_from_image(img)
	return _cached_capsule_tex


static func _make_campsite_tent_texture() -> ImageTexture:
	## Handcrafted 64x48 pixel-art weathered safari/expedition canvas ridge tent with timber poles,
	## brass finials, stitched olive-tan panels, rolled entry flaps, warm interior lantern glow, and guy-ropes!
	if _cached_tent_tex != null:
		return _cached_tent_tex
	var w := 64
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#1B1714")
	var wood_hi := Color("#8A5B36")
	var wood_dk := Color("#4B2E1B")
	var brass := Color("#E8BC52")
	var canvas_hi := Color("#D8C398")
	var canvas_mid := Color("#B89E72")
	var canvas_sh := Color("#88704C")
	var trim_sage := Color("#4C664A")
	var trim_dk := Color("#304430")
	var flap_col := Color("#9A7E54")
	var interior_dk := Color("#1E1A18")
	var lantern_hi := Color("#FFE684")
	var lantern_mid := Color("#F49E32")
	var rope_col := Color("#7C684C")

	# Top ridge pole & brass finials
	for x in range(28, 37):
		img.set_pixel(x, 6, wood_hi if x < 34 else wood_dk)
		img.set_pixel(x, 7, outline)
	img.set_pixel(32, 4, brass)
	img.set_pixel(32, 5, brass)

	# Curved expedition canvas dome/ridge roof & walls (y=8..44)
	for y in range(8, 45):
		var frac := float(y - 8) / 36.0
		# Soft organic bowed canvas curve (wider & dome-like, never a flat harsh triangle!)
		var curve := pow(frac, 0.72)
		var half_w := int(round(5.0 + curve * 22.0))
		if y >= 34:
			half_w = 27 - int(round(float(y - 34) * 0.12))
		var x0 := 32 - half_w
		var x1 := 32 + half_w
		for x in range(x0, x1 + 1):
			if x == x0 or x == x1 or y == 44 or y == 8:
				img.set_pixel(x, y, outline)
			elif y == 42 or y == 43:
				# Moss-resistant weathered sage canvas base skirt
				img.set_pixel(x, y, trim_sage if x < 36 else trim_dk)
			elif y == 21 or y == 22:
				# Stitched sage canvas reinforcement band
				img.set_pixel(x, y, trim_sage if (x % 3 != 0) else trim_dk)
			elif y >= 18 and absi(x - 32) <= int(round(2.0 + float(y - 18) * 0.34)):
				# Open shadowed doorway with cozy glowing lantern hanging inside!
				var dx: int = absi(x - 32)
				var door_edge := int(round(2.0 + float(y - 18) * 0.34))
				if dx >= door_edge - 1:
					img.set_pixel(x, y, flap_col if x < 32 else canvas_sh)
				else:
					var ld := Vector2(float(x - 32), float(y - 31)).length()
					if ld <= 2.1:
						img.set_pixel(x, y, lantern_hi)
					elif ld <= 4.2:
						img.set_pixel(x, y, lantern_mid)
					elif ld <= 7.0 and y >= 24:
						img.set_pixel(x, y, Color("#563622"))
					else:
						img.set_pixel(x, y, interior_dk)
			else:
				# Subtle vertical canvas panel seams & sunlit/shaded dither
				var on_seam := (x == 21 or x == 43 or x == 32)
				if on_seam:
					img.set_pixel(x, y, canvas_sh)
				elif x < 31:
					img.set_pixel(x, y, canvas_hi if ((x + y) % 6 != 0) else canvas_mid)
				elif x < 44:
					img.set_pixel(x, y, canvas_mid if ((x + y) % 5 != 0) else canvas_sh)
				else:
					img.set_pixel(x, y, canvas_sh)

	# Front vertical wooden ridge pole peek above doorway
	for y in range(8, 19):
		img.set_pixel(32, y, wood_hi)
		img.set_pixel(33, y, wood_dk)

	# Angled guy-ropes & tiny wooden ground stakes flanking left & right
	for i in range(6):
		img.set_pixel(5 - i / 2, 38 + i, rope_col)
		img.set_pixel(58 + i / 2, 38 + i, rope_col)
	for sy in range(42, 46):
		img.set_pixel(2, sy, wood_dk)
		img.set_pixel(3, sy, wood_hi)
		img.set_pixel(60, sy, wood_hi)
		img.set_pixel(61, sy, wood_dk)

	_cached_tent_tex = ImageTexture.create_from_image(img)
	return _cached_tent_tex


static func _make_storm_glass_crystal_texture() -> ImageTexture:
	## Handcrafted 48x56 pixel-art faceted cyan & golden-amber Storm-Glass crystal cluster
	## nestled in a dark cracked basalt cradle with crisp dark outlines & internal crystal bevels!
	if _cached_storm_glass_tex != null:
		return _cached_storm_glass_tex
	var w := 48
	var h := 56
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color("#121520")
	var rock_dk := Color("#222634")
	var rock_mid := Color("#383E52")
	var rock_hi := Color("#525A72")
	var cy_dk := Color("#1E6F9E")
	var cy_mid := Color("#3DBAE6")
	var cy_hi := Color("#9EF2FF")
	var cy_sp := Color("#E8FFFF")
	var am_dk := Color("#9A5218")
	var am_mid := Color("#E08826")
	var am_hi := Color("#FFD258")
	var am_sp := Color("#FFF3B8")

	var draw_spire := func(cx_b: float, cy_b: float, tip_x: float, tip_y: float, half_w: float, dk: Color, mid: Color, hi: Color, sp: Color) -> void:
		var min_y := maxi(2, int(floor(minf(tip_y, cy_b))) - 1)
		var max_y := mini(h - 3, int(ceil(maxf(tip_y, cy_b))))
		var span_y := maxf(1.0, cy_b - tip_y)
		for y in range(min_y, max_y + 1):
			var t := clampf((float(y) - tip_y) / span_y, 0.0, 1.0)
			var mid_x := lerpf(tip_x, cx_b, t)
			# Pointed crystalline prism taper (diamond tip -> hexagonal body)
			var cur_hw := half_w * (t * 3.2 if t < 0.26 else (0.83 + (t - 0.26) * 0.24))
			var x0 := maxi(1, int(floor(mid_x - cur_hw)))
			var x1 := mini(w - 2, int(ceil(mid_x + cur_hw)))
			for x in range(x0, x1 + 1):
				var dx := float(x) - mid_x
				var rel := dx / maxf(0.5, cur_hw)
				if x == x0 or x == x1 or y == min_y:
					img.set_pixel(x, y, outline)
				elif rel < -0.35:
					img.set_pixel(x, y, sp if (t > 0.14 and t < 0.55 and rel > -0.78) else hi)
				elif rel < 0.22:
					img.set_pixel(x, y, hi if t < 0.24 else mid)
				else:
					img.set_pixel(x, y, dk if (rel > 0.52 or t > 0.78) else mid)

	# Draw back small shard, tall main cyan crystal spire, and angled golden-amber twin spire
	draw_spire.call(16.0, 44.0, 11.0, 22.0, 4.2, cy_dk, cy_mid, cy_hi, cy_sp)
	draw_spire.call(22.0, 45.0, 19.0, 5.0, 6.8, cy_dk, cy_mid, cy_hi, cy_sp)
	draw_spire.call(31.0, 45.0, 36.0, 16.0, 5.8, am_dk, am_mid, am_hi, am_sp)

	# Grounded cracked dark basalt rock cradle at base (y=40..53)
	for y in range(40, 54):
		var dy := (float(y) - 47.0) / 6.5
		for x in range(5, 43):
			var dx := (float(x) - 24.0) / 18.0
			var ridge := sin(float(x) * 0.45) * 0.12
			var d := dx * dx + dy * dy + ridge
			if d <= 1.0:
				if d > 0.84 or y == 53:
					img.set_pixel(x, y, outline)
				elif y < 44 and dx < 0.25:
					img.set_pixel(x, y, rock_hi if ((x + y) % 3 != 0) else rock_mid)
				elif y > 49 or dx > 0.35:
					img.set_pixel(x, y, rock_dk)
				else:
					img.set_pixel(x, y, rock_mid if ((x + y) % 4 != 0) else rock_dk)

	_cached_storm_glass_tex = ImageTexture.create_from_image(img)
	return _cached_storm_glass_tex


static func _make_campfire_flame_texture() -> ImageTexture:
	if _cached_campfire_tex != null:
		return _cached_campfire_tex
	var w := 20
	var h := 22
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var log_c := Color("#5C371E")
	var log_d := Color("#2E1A10")
	for y in range(16, 21):
		for x in range(3, 17):
			img.set_pixel(x, y, log_d if (y == 16 or y == 20 or x == 3 or x == 16) else log_c)
	for y in range(2, 18):
		var t := float(18 - y) / 16.0
		var hw := int(round((1.0 - t * 0.82) * 6.0))
		for x in range(10 - hw, 10 + hw + 1):
			var dx := absf(float(x - 10))
			if dx >= float(hw):
				img.set_pixel(x, y, Color("#6A1E0C"))
			elif dx <= float(hw) * 0.42 and y >= 8:
				img.set_pixel(x, y, Color("#FFF2A4"))
			elif dx <= float(hw) * 0.72 and y >= 5:
				img.set_pixel(x, y, Color("#FF9C2E"))
			else:
				img.set_pixel(x, y, Color("#E84A24"))
	_cached_campfire_tex = ImageTexture.create_from_image(img)
	return _cached_campfire_tex


func _build_3d_modular_building_standee(b: OverworldBuilding, bpos: Vector3) -> Node3D:
	## Delegates directly to HD2DArchitectureBuilder so ZERO flat Sprite3D building cutouts exist anywhere!
	return ArchBuilder.build_building_3d(b, bpos, _arch_anim_registry)


func _build_3d_research_kiosk(rk: ResearchBoardKiosk) -> Node3D:
	## Handcrafted 3D Carved-Basalt & Amber-Bronze Research Quest Kiosk (ZERO floating Label3D).
	var root := Node3D.new()
	root.name = "HD2DResearchKiosk_" + rk.name
	var p3 := _map_2d(rk.position)
	p3.y = _get_ground_surface_y(rk.position)
	root.position = p3
	var basalt := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#282B34"), Vector3.ONE, 0.88, true)
	var bronze := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#986A38"), Vector3.ONE, 0.48, true)
	bronze.metallic = 0.38
	var screen_glow := HD2DEnvironment.make_emissive_mat(Color("#3EC6DE"), 0.78)
	var amber_glow := HD2DEnvironment.make_emissive_mat(Color("#F4A236"), 1.35)
	HD2DEnvironment.add_box(root, Vector3(1.12, 0.24, 0.72), Vector3(0.0, 0.12, 0.0), basalt)
	HD2DEnvironment.add_box(root, Vector3(0.88, 1.32, 0.44), Vector3(0.0, 0.88, 0.0), basalt)
	HD2DEnvironment.add_box(root, Vector3(0.96, 0.96, 0.48), Vector3(0.0, 1.04, 0.02), bronze)
	HD2DEnvironment.add_box(root, Vector3(0.74, 0.68, 0.10), Vector3(0.0, 1.06, 0.24), screen_glow, false)
	HD2DEnvironment.add_box(root, Vector3(0.74, 0.05, 0.12), Vector3(0.0, 1.22, 0.25), basalt, false)
	HD2DEnvironment.add_box(root, Vector3(0.74, 0.05, 0.12), Vector3(0.0, 0.94, 0.25), basalt, false)
	HD2DEnvironment.add_box(root, Vector3(1.16, 0.16, 0.66), Vector3(0.0, 1.62, 0.04), bronze)
	HD2DEnvironment.add_box(root, Vector3(0.24, 0.18, 0.24), Vector3(0.0, 1.76, 0.04), amber_glow, false)
	var lt := OmniLight3D.new()
	lt.light_color = Color("#6CEEFF")
	lt.light_energy = 0.85
	lt.omni_range = 3.4
	lt.position = Vector3(0.0, 1.25, 0.52)
	root.add_child(lt)
	_living_glow_lights.append({ "light": lt, "base_e": 0.85, "phase": rk.position.x * 0.04 })
	return root


func _build_3d_ferry_terminal(ft: ConduitFerryTerminal) -> Node3D:
	## Handcrafted 3D Timber Harbor Ferry Terminal Bell-Post & Maritime Signal Lantern on Ferry Pier!
	var root := Node3D.new()
	root.name = "HD2DFerryTerminal_" + ft.name
	var p3 := _map_2d(ft.position)
	p3.y = _get_ground_surface_y(ft.position)
	root.position = p3
	var wood := HD2DEnvironment.make_interior_wood_mat(Color("#52341D"), Vector3.ONE)
	var brass := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#D29E40"), Vector3.ONE, 0.42, true)
	brass.metallic = 0.48
	var blue_cap := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", Color("#266A8E"), Vector3.ONE, 0.78, true)
	var lamp := HD2DEnvironment.make_emissive_mat(Color("#FFE074"), 1.85)
	HD2DEnvironment.add_box(root, Vector3(0.86, 0.24, 0.86), Vector3(0.0, 0.12, 0.0), wood)
	HD2DEnvironment.add_box(root, Vector3(0.22, 1.78, 0.22), Vector3(-0.32, 1.02, 0.0), wood)
	HD2DEnvironment.add_box(root, Vector3(0.22, 1.78, 0.22), Vector3(0.32, 1.02, 0.0), wood)
	HD2DEnvironment.add_box(root, Vector3(0.96, 0.16, 0.48), Vector3(0.0, 1.94, 0.0), blue_cap)
	# Brass harbor ferry bell & maritime signal lantern
	HD2DEnvironment.add_box(root, Vector3(0.26, 0.26, 0.26), Vector3(0.0, 1.56, 0.04), brass)
	HD2DEnvironment.add_box(root, Vector3(0.24, 0.28, 0.24), Vector3(0.0, 2.14, 0.0), lamp, false)
	var flt := OmniLight3D.new()
	flt.light_color = Color("#FFDA6E")
	flt.light_energy = 1.25
	flt.omni_range = 4.6
	flt.position = Vector3(0.0, 2.18, 0.35)
	root.add_child(flt)
	_living_glow_lights.append({ "light": flt, "base_e": 1.25, "phase": ft.position.y * 0.05 })
	return root


func _build_3d_town_notice_board(nb: TownNoticeBoard) -> Node3D:
	## Handcrafted 3D HD-2D Carved-Basalt & Aged-Bronze Town Notice Board with pinned flyers & lantern!
	var root := Node3D.new()
	root.name = "HD2DTownNoticeBoard_" + nb.name
	root.position = _map_2d(nb.position)
	var basalt_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#262830"), Vector3.ONE, 0.88, true)
	var bronze_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#8C6239"), Vector3.ONE, 0.55, true)
	bronze_mat.metallic = 0.35
	var board_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#1A1B20"), Vector3.ONE, 0.90, false)
	var paper_a := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#F0E1BE"), Vector3.ONE, 0.92, false)
	var paper_b := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#E6C892"), Vector3.ONE, 0.92, false)
	var amber_glow := HD2DEnvironment.make_emissive_mat(Color("#F4A236"), 1.6)

	HD2DEnvironment.add_box(root, Vector3(0.18, 0.95, 0.18), Vector3(-0.66, 0.48, 0.0), basalt_mat)
	HD2DEnvironment.add_box(root, Vector3(0.18, 0.95, 0.18), Vector3(0.66, 0.48, 0.0), basalt_mat)
	HD2DEnvironment.add_box(root, Vector3(1.66, 1.12, 0.16), Vector3(0.0, 1.24, 0.0), bronze_mat)
	HD2DEnvironment.add_box(root, Vector3(1.44, 0.90, 0.19), Vector3(0.0, 1.24, 0.01), board_mat)
	# Pinned parchment flyers on the noticeboard
	HD2DEnvironment.add_box(root, Vector3(0.42, 0.54, 0.04), Vector3(-0.36, 1.26, 0.11), paper_a)
	HD2DEnvironment.add_box(root, Vector3(0.46, 0.48, 0.04), Vector3(0.24, 1.28, 0.11), paper_b)
	# Pitched bronze roof cap + warm top amber lamp
	HD2DEnvironment.add_box(root, Vector3(1.88, 0.18, 0.46), Vector3(0.0, 1.88, 0.04), bronze_mat)
	HD2DEnvironment.add_box(root, Vector3(0.24, 0.18, 0.24), Vector3(0.0, 2.02, 0.10), amber_glow)
	var lt := OmniLight3D.new()
	lt.light_color = Color("#FFBA48")
	lt.light_energy = 0.95
	lt.omni_range = 3.2
	lt.position = Vector3(0.0, 2.05, 0.35)
	root.add_child(lt)
	_living_glow_lights.append({ "light": lt, "base_e": 0.95, "phase": nb.position.x * 0.05 })
	return root


func _build_3d_animated_biome_prop(abp: AnimatedBiomeProp) -> Node3D:
	## Mirrors AnimatedBiomeProp (wind-wheels, storm-glass glints, campfire embers, garden planters,
	## fossil crates, Apricorn/ore barrels, market crates, swaying ferns & warm lantern halos) in 3D HD-2D!
	# The generator's wheel is bolted to the roof in HD-2D. Its 2D marker
	# would otherwise put a second rotor across the sign and front door.
	if abp.name=="SparkcragWindWheelGen":
		return null
	var pos3 := _map_2d(abp.position)
	pos3.y = _get_ground_surface_y(abp.position)
	var root := Node3D.new()
	root.name = "HD2DBiomeProp_" + abp.name
	root.position = pos3
	var s := abp.prop_scale

	match abp.prop_kind:
		"wind_wheel":
			var basalt_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#2C2E38"), Vector3.ONE, 0.88, true)
			var wood_m := HD2DEnvironment.make_interior_wood_mat(Color("#6A4626"), Vector3.ONE)
			var bronze_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#8C6239"), Vector3.ONE, 0.50, true)
			bronze_m.metallic = 0.40
			var sail_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#E8D8B5"), Vector3.ONE, 0.86, false)
			var amber_m := HD2DEnvironment.make_emissive_mat(Color("#F4A236"), 1.4)
			# Grounded stone pedestal + tall timber mast
			HD2DEnvironment.add_box(root, Vector3(0.88 * s, 0.44 * s, 0.88 * s), Vector3(0.0, 0.22 * s, 0.0), basalt_m)
			HD2DEnvironment.add_box(root, Vector3(0.30 * s, 2.55 * s, 0.30 * s), Vector3(0.0, 1.52 * s, 0.0), wood_m)
			HD2DEnvironment.add_box(root, Vector3(0.46 * s, 0.16 * s, 0.46 * s), Vector3(0.0, 1.40 * s, 0.0), bronze_m)
			# Spinning 4-blade hub mounted facing south toward camera
			var hub := Node3D.new()
			hub.name = "WindWheelHub"
			hub.position = Vector3(0.0, 2.55 * s, 0.22 * s)
			root.add_child(hub)
			HD2DEnvironment.add_box(hub, Vector3(0.32 * s, 0.32 * s, 0.22 * s), Vector3.ZERO, bronze_m)
			HD2DEnvironment.add_box(hub, Vector3(0.16 * s, 0.16 * s, 0.26 * s), Vector3.ZERO, amber_m)
			for i in range(4):
				var arm := Node3D.new()
				arm.rotation_degrees = Vector3(0.0, 0.0, float(i) * 90.0)
				hub.add_child(arm)
				HD2DEnvironment.add_box(arm, Vector3(0.10 * s, 1.38 * s, 0.08 * s), Vector3(0.0, 0.72 * s, 0.0), wood_m)
				HD2DEnvironment.add_box(arm, Vector3(0.36 * s, 1.04 * s, 0.05 * s), Vector3(0.20 * s, 0.82 * s, 0.02), sail_m)
			_living_wind_hubs.append(hub)
			HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.02, 0.06), Vector2(1.55 * s, 1.20 * s), 0.52)
			# Subtle electric-amber ground glow pool under Galvona wind-wheel pedestal
			if zone_ref != null and zone_ref.zone_id == "sparkcrag_city":
				var wglow := MeshInstance3D.new()
				var wqm := PlaneMesh.new()
				wqm.size = Vector2(2.6 * s, 2.6 * s)
				wglow.mesh = wqm
				wglow.position = Vector3(0.0, 0.025, 0.0)
				var wgmat := StandardMaterial3D.new()
				wgmat.albedo_texture = OverworldVisualPolisher2D.get_radial_light_texture()
				wgmat.albedo_color = Color(1.0, 0.74, 0.28, 0.32)
				wgmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				wgmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				wgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				wglow.material_override = wgmat
				wglow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(wglow)
			var wlt := OmniLight3D.new()
			wlt.light_color = Color("#FFB840")
			wlt.light_energy = 1.25
			wlt.omni_range = 4.6
			wlt.position = Vector3(0.0, 2.3 * s, 0.55)
			root.add_child(wlt)
			_living_glow_lights.append({ "light": wlt, "base_e": 1.25, "phase": abp.phase_offset })
			return root

		"storm_glass_glint":
			HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.02, 0.05), Vector2(1.42 * s, 1.10 * s), 0.58)
			# Subtle electric-amber & cyan storm-glass halo pool on the dark basalt floor
			var cglow := MeshInstance3D.new()
			var cqm := PlaneMesh.new()
			cqm.size = Vector2(2.6 * s, 2.6 * s)
			cglow.mesh = cqm
			cglow.position = Vector3(0.0, 0.026, 0.0)
			var cgmat := StandardMaterial3D.new()
			cgmat.albedo_texture = OverworldVisualPolisher2D.get_radial_light_texture()
			cgmat.albedo_color = Color(0.98, 0.76, 0.34, 0.34) if (zone_ref != null and zone_ref.zone_id == "sparkcrag_city") else Color(0.36, 0.88, 1.0, 0.34)
			cgmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cgmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			cgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			cglow.material_override = cgmat
			cglow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(cglow)
			# Crisp handcrafted pixel-art faceted cyan & amber Storm-Glass Crystal Cluster Sprite3D (zero glowing white boxes!)
			var sg_sp := Sprite3D.new()
			sg_sp.name = "StormGlassCrystalCluster"
			sg_sp.texture = _make_storm_glass_crystal_texture()
			sg_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sg_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			sg_sp.alpha_scissor_threshold = 0.50
			sg_sp.shaded = false
			sg_sp.double_sided = true
			sg_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			sg_sp.pixel_size = (1.62 * s) / 56.0
			sg_sp.offset = Vector2(0.0, 27.0)
			sg_sp.position = Vector3(0.0, 0.02, 0.0)
			sg_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(sg_sp)
			var clt := OmniLight3D.new()
			clt.light_color = Color("#FFCA62") if zone_ref != null and zone_ref.zone_id == "sparkcrag_city" else Color("#5AE8FF")
			clt.light_energy = 1.15
			clt.omni_range = 4.6
			clt.position = Vector3(0.0, 1.10 * s, 0.28)
			root.add_child(clt)
			_living_glow_lights.append({ "light": clt, "base_e": 1.15, "phase": abp.phase_offset })
			return root

		"campfire_embers":
			HD2DEnvironment.make_ow_prop_sprite(root, "campfire_tripod_kettle.png", Vector3(0.0, 0.0, 0.04), 1.56 * s, 1.84 * s, -10.0, false, "CampfireTripodSprite")
			HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.0, 0.06), Vector2(1.56 * s, 1.02 * s), 0.48)
			var flt := OmniLight3D.new()
			flt.light_color = Color("#FF9E32")
			flt.light_energy = 1.45
			flt.omni_range = 4.6
			flt.position = Vector3(0.0, 0.72 * s, 0.25)
			root.add_child(flt)
			_living_glow_lights.append({ "light": flt, "base_e": 1.45, "phase": abp.phase_offset })
			return root

		"garden_planter":
			var flip_g := (int(round(pos3.x * 3.0 + pos3.z)) % 2 == 1)
			HD2DEnvironment.make_ow_prop_sprite(root, "garden_planter_stone.png", Vector3(0.0, 0.0, 0.04), 1.78 * s, 1.24 * s, -12.0, flip_g, "GardenPlanterSprite")
			HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.0, 0.08), Vector2(1.82 * s, 0.96 * s), 0.46)
			return root

		"fossil_crates", "market_crates", "apricorn_ore_barrels":
			var flip_cr := (int(round(pos3.x * 5.0 + pos3.z * 3.0)) % 2 == 1)
			HD2DEnvironment.make_ow_prop_sprite(root, "supply_crates_barrel.png", Vector3(0.0, 0.0, 0.04), 1.64 * s, 1.32 * s, -10.0, flip_cr, "SupplyCratesBarrelSprite")
			HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.0, 0.10), Vector2(1.66 * s, 0.90 * s), 0.48)
			return root

		"swaying_fern":
			var ftex := HD2DEnvironment.load_pixel_tex("res://assets/tiles/bw2/bw2_fern_prop.png")
			if ftex == null:
				root.free()
				return null
			var fsp := Sprite3D.new()
			fsp.texture = ftex
			fsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			fsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			fsp.shaded = true
			fsp.pixel_size = 1.15 / maxf(1.0, ftex.get_size().y) * s
			fsp.position = Vector3(0.0, 0.52 * s, 0.0)
			fsp.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
			root.add_child(fsp)
			return root

		"warm_window_halo":
			var wlt2 := OmniLight3D.new()
			wlt2.light_color = abp.glow_color
			wlt2.light_energy = 0.62
			wlt2.omni_range = 3.4
			wlt2.position = Vector3(0.0, 1.25, 0.45)
			root.add_child(wlt2)
			_living_glow_lights.append({ "light": wlt2, "base_e": 0.62, "phase": abp.phase_offset })
			return root

		"shore_foam":
			root.free()
			return HD2DEnvironment.build_shore_foam_strip(Vector3(pos3.x, 0.072, pos3.z), 4.2 * s, 0.68, 90.0, abp.phase_offset)

		"harbor_buoy":
			# Hand-crafted HD-2D Bobbing Striped Red-and-White Maritime Bell Beacon Buoy (zero brick cubes!)
			var buoy_x := maxf(pos3.x, 53.2) if (zone_ref != null and zone_ref.zone_id == "tideglass_cove") else pos3.x
			root.position = Vector3(buoy_x, 0.02, pos3.z)
			HD2DEnvironment.make_ow_prop_sprite(root, "harbor_buoy_beacon.png", Vector3.ZERO, 1.24 * s, 1.62 * s, -8.0, false, "HarborBuoySprite")
			var blt := OmniLight3D.new()
			blt.light_color = Color("#FFCA4A")
			blt.light_energy = 0.85
			blt.omni_range = 3.4
			blt.position = Vector3(0.0, 1.42 * s, 0.22)
			root.add_child(blt)
			_living_glow_lights.append({ "light": blt, "base_e": 0.85, "phase": abp.phase_offset })
			_living_bobbing_props.append({
				"node": root,
				"base_y": 0.02,
				"bob_amp": 0.075,
				"roll_amp": 0.09,
				"pitch_amp": 0.06,
				"speed": 2.1,
				"phase": abp.phase_offset + pos3.z * 0.25,
			})
			return root

		"harbor_boat":
			# Authentic Pokémon-Style Multi-Deck Harbor Ferry & Sleek Coastal Yacht (zero flat rectangular barges!)
			root.free()
			var zid_b := zone_ref.zone_id if zone_ref != null else ""
			var boat_name := abp.name
			var ph_boat := abp.phase_offset + pos3.z * 0.31
			if zid_b == "tideglass_cove":
				if boat_name == "TideglassBoatN":
					# Basalt Haven Harbor Ferry docked broadside along the Main Ferry Pier with flush boarding gangplank!
					return HD2DMaritimeVessels.build_harbor_ferry(
						Vector3(48.2, 0.06, 11.45),
						-5.0,
						_arch_anim_registry,
						_living_bobbing_props,
						ph_boat,
						true,
						Vector3(46.05, 0.212, 13.65)
					)
				elif boat_name == "TideglassBoatC":
					# Sleek Coastal Harbor Yacht docked in the main foreground slip right south of the Main Pier!
					return HD2DMaritimeVessels.build_coastal_yacht(
						Vector3(48.3, 0.06, 18.65),
						11.0,
						_arch_anim_registry,
						_living_bobbing_props,
						ph_boat,
						false
					)
				else:
					# Secondary Slip Coastal Cruiser docked beside the southern Lookout Quay!
					return HD2DMaritimeVessels.build_coastal_yacht(
						Vector3(48.4, 0.06, 24.35),
						-8.0,
						_arch_anim_registry,
						_living_bobbing_props,
						ph_boat,
						true
					)
			if zid_b == "basalt_haven":
				# Moored cleanly parallel along the east side of the Basalt Haven Fishing Pier (x=38.55, z=3.05, bow facing north out the open harbor channel — zero clipping!)
				var haven_boat := HD2DMaritimeVessels.build_coastal_yacht(
					Vector3(38.55, 0.06, 3.05),
					90.0,
					_arch_anim_registry,
					_living_bobbing_props,
					ph_boat,
					false
				)
				haven_boat.scale = Vector3.ONE * 0.76
				return haven_boat
			var cruiser := HD2DMaritimeVessels.build_coastal_yacht(
				Vector3(pos3.x, 0.06, pos3.z),
				-12.0 + fmod(pos3.z * 7.0, 24.0),
				_arch_anim_registry,
				_living_bobbing_props,
				ph_boat,
				false
			)
			cruiser.scale = Vector3.ONE * clampf(0.84 * s, 0.72, 1.0)
			return cruiser

		"canopy_spores":
			var sp_gpu := GPUParticles3D.new()
			sp_gpu.name = "CanopySporesGPU"
			sp_gpu.amount = 28
			sp_gpu.lifetime = 3.8
			sp_gpu.preprocess = 1.6
			sp_gpu.visibility_aabb = AABB(Vector3(-4.0, -1.0, -4.0), Vector3(8.0, 6.0, 8.0))
			var spm := ParticleProcessMaterial.new()
			spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			spm.emission_box_extents = Vector3(2.2, 1.4, 2.2)
			spm.direction = Vector3(0.25, 0.65, 0.10).normalized()
			spm.spread = 85.0
			spm.gravity = Vector3(0.0, 0.08, 0.0)
			spm.initial_velocity_min = 0.12
			spm.initial_velocity_max = 0.32
			spm.scale_min = 0.75
			spm.scale_max = 1.35
			sp_gpu.process_material = spm
			var sqm := QuadMesh.new()
			sqm.size = Vector2(0.14, 0.14)
			var smat := StandardMaterial3D.new()
			smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.albedo_color = Color(0.76, 1.0, 0.54, 0.88)
			smat.emission_enabled = true
			smat.emission = Color("#A8F864")
			smat.emission_energy_multiplier = 1.65
			smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sqm.material = smat
			sp_gpu.draw_pass_1 = sqm
			sp_gpu.position = Vector3(0.0, 1.65, 0.0)
			root.add_child(sp_gpu)
			return root

		"drying_herb_rack":
			var rack_w := HD2DEnvironment.make_interior_wood_mat(Color("#5A3B22"), Vector3.ONE)
			var herb_g := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#3E8A44"), Vector3.ONE, 0.88, false)
			var herb_y := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#DCA438"), Vector3.ONE, 0.88, false)
			var herb_r := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#C44A3A"), Vector3.ONE, 0.88, false)
			HD2DEnvironment.add_box(root, Vector3(0.12 * s, 1.32 * s, 0.12 * s), Vector3(-0.68 * s, 0.66 * s, 0.0), rack_w)
			HD2DEnvironment.add_box(root, Vector3(0.12 * s, 1.32 * s, 0.12 * s), Vector3(0.68 * s, 0.66 * s, 0.0), rack_w)
			HD2DEnvironment.add_box(root, Vector3(1.56 * s, 0.10 * s, 0.12 * s), Vector3(0.0, 1.24 * s, 0.0), rack_w)
			for hi in range(4):
				var hx := (-0.45 + float(hi) * 0.30) * s
				var hm := herb_g if (hi % 3 == 0) else (herb_y if (hi % 3 == 1) else herb_r)
				HD2DEnvironment.add_box(root, Vector3(0.20 * s, 0.56 * s, 0.16 * s), Vector3(hx, 0.88 * s, 0.0), hm)
			return root

		"chimney_smoke":
			root.free()
			return HD2DEnvironment.build_chimney_smoke_gpu(Vector3(pos3.x, 3.65, pos3.z))

		"hot_spring_steam":
			root.free()
			return HD2DEnvironment.build_chimney_smoke_gpu(Vector3(pos3.x, 0.45, pos3.z))

		_:
			root.free()
			return null


# ==============================================================================
# Handcrafted HD-2D 3D Biome Setpieces & Ground Detail (Nautilus / Cycad / Rimwatch)
# ==============================================================================

func _build_3d_palisade_segment(pos: Vector3, count: int = 5, rot_y_deg: float = 0.0) -> Node3D:
	## Rugged pointed-log expedition wooden palisade fence segment for Camp Cretacea!
	var seg := Node3D.new()
	seg.position = pos
	seg.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	var log_m := HD2DEnvironment.make_interior_wood_mat(Color("#54361F"), Vector3(1.0, 1.5, 1.0))
	var tip_m := HD2DEnvironment.make_interior_wood_mat(Color("#7C5836"), Vector3.ONE)
	var band_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#32343C"), Vector3.ONE, 0.52, true)
	band_m.metallic = 0.40
	var spacing := 0.34
	var start_x := -float(count - 1) * spacing * 0.5
	for i in range(count):
		var px := start_x + float(i) * spacing
		var h := 1.18 + float((i * 7) % 3) * 0.10
		HD2DEnvironment.add_box(seg, Vector3(0.28, h, 0.28), Vector3(px, h * 0.5, 0.0), log_m)
		HD2DEnvironment.add_box(seg, Vector3(0.18, 0.20, 0.18), Vector3(px, h + 0.08, 0.0), tip_m)
	HD2DEnvironment.add_box(seg, Vector3(float(count) * spacing + 0.12, 0.10, 0.34), Vector3(0.0, 0.72, 0.0), band_m)
	HD2DEnvironment.add_box(seg, Vector3(float(count) * spacing + 0.12, 0.10, 0.34), Vector3(0.0, 0.30, 0.0), band_m)
	return seg


func _build_3d_mooring_bollard(pos: Vector3, scale_mult: float = 1.0) -> Node3D:
	## Crisp pixel-art dark cast-iron/basalt harbor mooring bollard with coiled nautical rope base!
	var b := Node3D.new()
	b.name = "MooringBollard3D"
	b.add_to_group("hd2d_mooring_bollard")
	b.position = pos
	var s := scale_mult
	var iron_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#2B2F38"), Vector3.ONE, 0.46, true)
	iron_m.metallic = 0.54
	var cap_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#3E4452"), Vector3.ONE, 0.36, true)
	cap_m.metallic = 0.62
	var rope_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color("#C9A56C"), Vector3(2.4, 2.4, 1.0), 0.94, false)
	var rope_dk := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color("#987746"), Vector3(2.4, 2.4, 1.0), 0.95, false)

	var add_cyl_part := func(tr: float, br: float, h: float, segs: int, p: Vector3, m: Material, sh: bool = true) -> void:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = tr
		cm.bottom_radius = br
		cm.height = h
		cm.radial_segments = segs
		mi.mesh = cm
		mi.material_override = m
		mi.position = p
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(mi)

	# Anchored cast-iron base plate sitting flush on stone quay / pier deck
	add_cyl_part.call(0.18 * s, 0.20 * s, 0.055 * s, 8, Vector3(0.0, 0.028 * s, 0.0), iron_m, true)
	# Stacked coiled nautical hemp rope rings around bollard foot
	add_cyl_part.call(0.165 * s, 0.175 * s, 0.052 * s, 10, Vector3(0.0, 0.075 * s, 0.0), rope_m, true)
	add_cyl_part.call(0.145 * s, 0.155 * s, 0.048 * s, 10, Vector3(0.0, 0.122 * s, 0.0), rope_dk, false)
	add_cyl_part.call(0.132 * s, 0.140 * s, 0.042 * s, 10, Vector3(0.0, 0.162 * s, 0.0), rope_m, false)
	# Short curled rope loop resting beside base plate
	add_cyl_part.call(0.095 * s, 0.105 * s, 0.036 * s, 8, Vector3(-0.14 * s, 0.022 * s, 0.12 * s), rope_m, false)
	# Stout cast-iron post body, mooring cross-horn & flared mushroom head
	add_cyl_part.call(0.095 * s, 0.112 * s, 0.34 * s, 8, Vector3(0.0, 0.21 * s, 0.0), iron_m, true)
	HD2DEnvironment.add_box(b, Vector3(0.07 * s, 0.065 * s, 0.29 * s), Vector3(0.0, 0.31 * s, 0.0), cap_m, true)
	add_cyl_part.call(0.142 * s, 0.105 * s, 0.085 * s, 8, Vector3(0.0, 0.405 * s, 0.0), cap_m, true)
	return b


func _build_3d_pier_piling(pos: Vector3, top_y: float = 0.18, phase: float = 0.0) -> Node3D:
	## Sturdy vertical weathered wooden piling beneath pier edges with wet waterline band & animated foam ring!
	var p := Node3D.new()
	p.name = "PierPiling3D"
	p.add_to_group("hd2d_pier_piling")
	p.position = Vector3(pos.x, 0.0, pos.z)
	var wood_top := HD2DEnvironment.make_interior_wood_mat(Color("#54361E"), Vector3(1.2, 1.8, 1.0))
	var wood_wet := HD2DEnvironment.make_interior_wood_mat(Color("#2D1E14"), Vector3(1.2, 1.5, 1.0))
	var iron_band := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#323640"), Vector3.ONE, 0.50, true)
	iron_band.metallic = 0.45

	var add_c := func(tr: float, br: float, h: float, py: float, m: Material, sh: bool = true) -> void:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = tr
		cm.bottom_radius = br
		cm.height = h
		cm.radial_segments = 8
		mi.mesh = cm
		mi.material_override = m
		mi.position = Vector3(0.0, py, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.add_child(mi)

	var bot_y := -0.42
	var mid_y := 0.08
	add_c.call(0.135, 0.148, mid_y - bot_y, (bot_y + mid_y) * 0.5, wood_wet, false)
	add_c.call(0.128, 0.136, maxf(0.08, top_y - mid_y), (mid_y + top_y) * 0.5, wood_top, true)
	add_c.call(0.140, 0.140, 0.055, top_y - 0.05, iron_band, false)
	p.add_child(HD2DEnvironment.build_piling_ripple_ring(Vector3(0.0, 0.066, 0.0), 0.52, phase))
	return p


func _build_tideglass_cove_setpieces() -> void:
	## Coastal Harbor City HD-2D 3D Setpieces:
	##  - Shimmering eastern turquoise ocean bay + FLUSH carved limestone seawall with clean pier openings
	##  - Cast-iron mooring bollards with coiled ropes + vertical pier pilings + white-foam water trim
	##  - Organic mossy coastal boulder & fern northern shoreline + coastal palms, plazas & flowerbeds
	# 1. Vast Animated Coastal Bay Water extending far past eastern & northern edges (ZERO edge cutoffs!)
	HD2DEnvironment.build_water_plane(self, Vector2(44.0, 66.0), Vector3(65.8, 0.048, 17.5), Vector2(30.0, 44.0))

	# 2. FLUSH Carved Limestone Seawall bordering eastern boardwalk (top cap y = 0.208m == boardwalk y = 0.210m!)
	#    Cut cleanly open at BOTH wooden piers (North Boarding Pier z = 13..16, South Ferry Pier z = 26..29)!
	var seawall_base_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#767267"), Vector3(1.5, 1.0, 4.0), 0.94, true)
	var seawall_cap_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#B8AE98"), Vector3(1.4, 1.0, 4.2), 0.88, true)
	var seam_wood_mat := HD2DEnvironment.make_interior_wood_mat(Color("#5C3D22"), Vector3(1.0, 2.2, 1.0))

	# Three flush stone quay segments (zero raised lip above boardwalk planks, zero blockage at pier openings!)
	var quay_segments: Array[Array] = [
		[6.0, 13.0],   # North quay (north of Boarding Pier)
		[16.0, 26.0],  # Central quay (between Boarding Pier & Southern Ferry Pier)
		[29.0, 31.0],  # South quay (south of Southern Ferry Pier)
	]
	for seg_arr in quay_segments:
		var z0 := float(seg_arr[0])
		var z1 := float(seg_arr[1])
		var seg_len := z1 - z0
		var cz := (z0 + z1) * 0.5
		# Submerged & waterline mossy stonework footing
		HD2DEnvironment.add_box(self, Vector3(0.44, 0.25, seg_len), Vector3(44.20, 0.02, cz), seawall_base_mat, true)
		# Flush carved stone quay coping cap: y = 0.144..0.208m (completely flush with 0.210m boardwalk deck!)
		HD2DEnvironment.add_box(self, Vector3(0.38, 0.064, seg_len), Vector3(44.17, 0.176, cz), seawall_cap_mat, true)
		# Clean white-foam shoreline water trim hugging the stone seawall face!
		add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(44.58, 0.068, cz), seg_len + 0.18, 0.56, 90.0, cz * 0.35))

	# Flush boardwalk-to-pier wooden transition curb strips at both open pier mouths (z = 13..16 and z = 26..29)
	HD2DEnvironment.add_box(self, Vector3(0.14, 0.02, 2.98), Vector3(44.00, 0.201, 14.5), seam_wood_mat, false)
	HD2DEnvironment.add_box(self, Vector3(0.14, 0.02, 2.98), Vector3(44.00, 0.201, 27.5), seam_wood_mat, false)

	# 3. Crisp Cast-Iron Mooring Bollards with Coiled Ropes + Vertical Wooden Pier Pilings + Pier Shore Foam!
	for bz: float in [6.8, 9.6, 12.45, 16.55, 19.4, 22.4, 25.45, 29.55, 30.72]:
		add_child(_build_3d_mooring_bollard(Vector3(44.17, 0.208, bz), 0.96))
	# Pier outer corner bollards (framing the open pier deck cleanly without blocking boarding!)
	for pier_b in [
		Vector3(46.78, 0.210, 13.22), Vector3(46.78, 0.210, 15.78),
		Vector3(47.78, 0.210, 26.22), Vector3(47.78, 0.210, 28.78),
	]:
		add_child(_build_3d_mooring_bollard(pier_b, 0.92))

	# Sturdy vertical wooden pilings descending cleanly beneath BOTH piers + animated water-foam collars!
	var piling_idx := 0
	for n_px: float in [44.52, 45.68, 46.84]:
		add_child(_build_3d_pier_piling(Vector3(n_px, 0.0, 13.06), 0.17, float(piling_idx) * 0.65))
		piling_idx += 1
		add_child(_build_3d_pier_piling(Vector3(n_px, 0.0, 15.94), 0.17, float(piling_idx) * 0.65))
		piling_idx += 1
	add_child(_build_3d_pier_piling(Vector3(46.88, 0.0, 14.50), 0.17, 2.1))
	for s_px: float in [44.52, 45.66, 46.76, 47.84]:
		add_child(_build_3d_pier_piling(Vector3(s_px, 0.0, 26.06), 0.17, float(piling_idx) * 0.65))
		piling_idx += 1
		add_child(_build_3d_pier_piling(Vector3(s_px, 0.0, 28.94), 0.17, float(piling_idx) * 0.65))
		piling_idx += 1
	add_child(_build_3d_pier_piling(Vector3(47.88, 0.0, 27.50), 0.17, 3.3))

	# Clean white-foam shoreline water trim wrapping all exposed wooden pier edges!
	add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(45.58, 0.068, 12.82), 3.10, 0.46, 0.0, 0.4))
	add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(45.58, 0.068, 16.18), 3.10, 0.46, 0.0, 1.3))
	add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(47.18, 0.068, 14.50), 3.25, 0.52, 90.0, 0.9))
	add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(46.08, 0.068, 25.82), 4.05, 0.46, 0.0, 1.8))
	add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(46.08, 0.068, 29.18), 4.05, 0.46, 0.0, 2.5))
	add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(48.18, 0.068, 27.50), 3.25, 0.52, 90.0, 2.1))

	# 3b. Naturalized Northern Cove Shoreline (softening straight grass-to-water cut right into the cliff base z = 1.9..6.2!)
	add_child(HD2DEnvironment.build_sloped_pebble_bank(Vector3(44.14, 0.012, 3.95), 4.6, 90.0, 75))
	add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(44.86, 0.068, 3.95), 4.8, 0.66, 90.0, 0.25))
	# Clustered mossy coastal boulders + shoreline stepping stones eliminating the straight edge all the way to the cliff wall!
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(44.08, 0.0, 2.08), 1.36, 1))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(43.48, 0.0, 2.62), 1.24, 3))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(44.28, 0.0, 3.12), 1.26, 0))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(43.45, 0.0, 3.65), 1.18, 2))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(44.38, 0.0, 4.15), 1.12, 1))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(43.55, 0.0, 4.85), 0.98, 3))
	add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(44.40, 0.0, 5.55), 0.84, 0))
	add_child(HD2DEnvironment.build_mossy_stepping_stone(Vector3(45.18, 0.03, 4.45), 1.02, false, true))
	add_child(HD2DEnvironment.build_mossy_stepping_stone(Vector3(45.12, 0.03, 2.55), 0.95, true, true))
	add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(43.80, 0.0, 5.95), 43, 0.84, Color(0.50, 0.56, 0.48)))
	# Crisp pixel coastal ferns & swaying shore reeds nestled beside the mossy boulders!
	for nf in [
		[Vector3(42.85, 0.0, 2.35), 1.14],
		[Vector3(42.75, 0.0, 3.35), 1.16],
		[Vector3(42.20, 0.0, 3.85), 1.08],
		[Vector3(42.70, 0.0, 4.45), 1.02],
		[Vector3(42.95, 0.0, 5.35), 0.92],
		[Vector3(41.90, 0.0, 5.05), 0.96],
	]:
		add_child(HD2DEnvironment.build_3d_fern_or_tree(nf[0] as Vector3, false, float(nf[1])))
	add_child(HD2DEnvironment.build_shore_reeds(Vector3(44.78, 0.02, 2.38), 1.10, 1, 0.95))
	add_child(HD2DEnvironment.build_shore_reeds(Vector3(44.72, 0.02, 3.45), 1.08, 0, 0.35))
	add_child(HD2DEnvironment.build_shore_reeds(Vector3(44.62, 0.02, 4.35), 0.98, 1, 1.25))
	add_child(HD2DEnvironment.build_shore_reeds(Vector3(44.22, 0.02, 5.25), 0.92, 2, 2.15))

	# 4. Central Tiered Sea-Glass Fountain Plaza (animated water shader + pixel-art jet spire!) + Smooth Cylindrical Stone Lighthouse!
	_build_pixel_water_fountain(Vector3(26.5, 0.06, 19.0), Color("#24A8CC"), Color("#7CF6FF"), Color("#C8BFA8"), false)

	# Smooth 16-Segment Cylindrical Coastal Stone Lighthouse Beacon overlooking the northern harbor quay (39.0, 7.8)!
	var lh_white := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#EAE4D6"), Vector3(3.0, 1.4, 1.0), 0.88, true)
	var lh_red := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#B53930"), Vector3(3.0, 1.2, 1.0), 0.84, true)
	var lh_dark := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#2C323B"), Vector3(2.0, 1.0, 1.0), 0.68, true)
	var lh_glow := HD2DEnvironment.make_emissive_mat(Color("#FFE484"), 1.65)
	var lh_pos := Vector3(39.0, 0.0, 7.8)
	_add_pixel_cylinder(lh_pos + Vector3(0.0, 0.28, 0.0), 1.42, 1.54, 0.56, lh_dark, 16)
	_add_pixel_cylinder(lh_pos + Vector3(0.0, 1.28, 0.0), 1.18, 1.32, 1.48, lh_white, 16)
	_add_pixel_cylinder(lh_pos + Vector3(0.0, 2.66, 0.0), 1.06, 1.18, 1.32, lh_red, 16)
	_add_pixel_cylinder(lh_pos + Vector3(0.0, 3.98, 0.0), 0.94, 1.06, 1.32, lh_white, 16)
	_add_pixel_cylinder(lh_pos + Vector3(0.0, 4.74, 0.0), 1.24, 1.24, 0.22, lh_dark, 16)
	_add_pixel_cylinder(lh_pos + Vector3(0.0, 5.32, 0.0), 0.74, 0.74, 0.96, lh_glow, 16)
	_add_pixel_cylinder(lh_pos + Vector3(0.0, 6.08, 0.0), 0.08, 1.06, 0.68, lh_red, 16)
	var lh_lt := OmniLight3D.new()
	lh_lt.light_color = Color("#FFDE7A")
	lh_lt.light_energy = 2.4
	lh_lt.omni_range = 10.5
	lh_lt.position = lh_pos + Vector3(0.0, 5.5, 0.0)
	add_child(lh_lt)
	_living_glow_lights.append({ "light": lh_lt, "base_e": 2.4, "phase": 0.95 })

	# Stepped Coastal Stone Stairs leading up to Reef Arena + Harbour Benches, Crates & Flowerbeds!
	add_child(HD2DEnvironment.build_3d_stone_steps(Vector3(28.5, 0.0, 10.6), 3.4, 3, 0.0))
	for bp in [
		[Vector3(22.1, 0.06, 16.4), 0.0],
		[Vector3(30.9, 0.06, 16.4), 0.0],
		[Vector3(41.8, 0.21, 18.2), -90.0],
		[Vector3(41.8, 0.21, 24.0), -90.0],
	]:
		add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))
	for flp in [
		Vector3(21.4, 0.0, 14.0), Vector3(33.2, 0.0, 13.0),
		Vector3(16.4, 0.0, 23.0), Vector3(33.0, 0.0, 24.4),
		Vector3(17.8, 0.0, 30.2), Vector3(34.2, 0.0, 30.8),
	]:
		add_child(HD2DEnvironment.build_flower_bed(flp, Vector2(2.2, 1.05)))
	for crp in [
		[Vector3(39.4, 0.0, 11.4), 14.0], [Vector3(40.2, 0.0, 21.8), -18.0],
		[Vector3(15.2, 0.0, 17.0), 10.0], [Vector3(31.2, 0.0, 31.2), -12.0],
	]:
		add_child(HD2DEnvironment.build_3d_supply_crates(crp[0] as Vector3, float(crp[1])))
	# Slateport-Style Striped Coastal Harbor Market Canopy Stall along NE Quay!
	var sl_post := HD2DEnvironment.make_interior_wood_mat(Color("#54361E"), Vector3.ONE)
	var sl_blue := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#266894"), Vector3(1.0, 1.0, 1.0), 0.84, false)
	var sl_cream := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#EAE0C8"), Vector3(1.0, 1.0, 1.0), 0.84, false)
	for st_z in [19.4, 21.2]:
		HD2DEnvironment.add_box(self, Vector3(0.14, 2.1, 0.14), Vector3(36.2, 1.05, st_z), sl_post)
		HD2DEnvironment.add_box(self, Vector3(0.14, 1.95, 0.14), Vector3(38.4, 0.98, st_z), sl_post)
	for s_i in range(5):
		HD2DEnvironment.add_box(self, Vector3(0.46, 0.09, 2.15), Vector3(36.35 + float(s_i) * 0.48, 2.08, 20.3), sl_blue if s_i % 2 == 0 else sl_cream, true, Vector3(0.0, 0.0, -7.0))
	for hl_z in [9.4, 17.2, 24.4, 30.2]:
		add_child(HD2DEnvironment.build_carved_stone_lantern(Vector3(41.2, 0.21, hl_z), 0.90, false))
	for fnc_x in [14.5, 16.3, 30.4, 32.2]:
		add_child(HD2DEnvironment.build_3d_fence_segment(Vector3(fnc_x, 0.0, 31.6), 1.65))

	# 5. Coastal Palms, Reef Rocks & Subtle Ground Clutter (zero bare green lawns!)
	var palm_spots: Array[Array] = [
		[Vector3(6.2, 0.0, 11.2), 1.15], [Vector3(21.8, 0.0, 6.8), 1.12],
		[Vector3(34.6, 0.0, 7.6), 1.18], [Vector3(6.4, 0.0, 26.8), 1.10],
		[Vector3(15.4, 0.0, 31.8), 1.08], [Vector3(33.8, 0.0, 32.2), 1.14],
	]
	for pi in range(palm_spots.size()):
		_spawn_tracked_tree("cycad_palm", palm_spots[pi][0] as Vector3, float(palm_spots[pi][1]), 820 + pi)
	for rp in [
		[Vector3(45.6, 0.02, 7.2), 1.15], [Vector3(48.8, 0.02, 20.6), 1.25],
		[Vector3(45.8, 0.02, 33.4), 1.10], [Vector3(23.2, 0.0, 11.4), 0.72],
		[Vector3(15.8, 0.0, 25.0), 0.74], [Vector3(32.8, 0.0, 26.8), 0.68],
	]:
		add_child(HD2DEnvironment.build_pixel_rock_debris(rp[0] as Vector3, int(rp[0].x), float(rp[1]), Color(0.56, 0.56, 0.52)))
	for gt_p in [
		Vector3(16.2, 0.0, 11.4), Vector3(24.2, 0.0, 9.6), Vector3(36.4, 0.0, 10.6),
		Vector3(15.8, 0.0, 21.8), Vector3(14.8, 0.0, 29.0), Vector3(33.2, 0.0, 23.6),
		Vector3(36.4, 0.0, 23.2), Vector3(30.6, 0.0, 32.4),
	]:
		add_child(HD2DEnvironment.build_3d_fern_or_tree(gt_p, false, 0.94))

	for sh_p in [Vector3(26.5, 5.8, 18.8), Vector3(38.5, 6.2, 9.5), Vector3(44.0, 6.0, 20.8)]:
		var sh := HD2DEnvironment.build_volumetric_light_shaft(sh_p, 3.0, 7.6, Vector3(12.0, -24.0, -26.0), Color(1.0, 0.95, 0.80), 0.17)
		add_child(sh)
		_volumetric_godrays.append(sh)


func _build_cycad_spire_setpieces() -> void:
	## Fortree-Style Spiral Giant-Tree Canopy Skybridge Village Setpieces:
	##  - Colossal Hollow Mother-Cycad Trunk Hub centered at (27.0, 20.5) with glowing amber sap rings & overhanging frond crown!
	##  - Elevated timber canopy balustrades & stepped ramps ascending toward NE Canopy Arena Peak & NW Fuse Crucible!
	##  - Giant prehistoric cycad palms, lush ferns & dappled emerald-gold sunbeams
	var post_m := HD2DEnvironment.make_interior_wood_mat(Color("#462B16"), Vector3.ONE)
	var rail_m := HD2DEnvironment.make_interior_wood_mat(Color("#6A4424"), Vector3.ONE)
	var bark_m := HD2DEnvironment.make_interior_wood_mat(Color("#54361C"), Vector3(2.2, 1.8, 1.0))
	var sap_m := HD2DEnvironment.make_emissive_mat(Color("#FFA838"), 1.35)

	# 1. Colossal Living Ancient Mother-Cycad Tree Centerpiece at (27.0, 20.5) (ZERO square wood boxes!)
	var trunk_c := Vector3(27.0, 0.0, 20.5)
	_add_pixel_floor_mosaic(trunk_c + Vector3(0.0, 0.14, 0.0), 4.6, "bayou_ring")
	_spawn_tracked_tree("cycad_palm", trunk_c + Vector3(0.0, 0.16, -0.1), 2.15, 905)
	for c_fr in [
		Vector3(-1.35, 0.16, 0.85), Vector3(1.35, 0.16, 0.85),
		Vector3(-1.25, 0.16, -0.85), Vector3(1.25, 0.16, -0.85),
	]:
		add_child(HD2DEnvironment.build_3d_fern_or_tree(trunk_c + c_fr, false, 1.18))
	add_child(HD2DEnvironment.build_amber_crystal_cluster(trunk_c + Vector3(-1.05, 0.16, 0.45), 0.72, true))
	add_child(HD2DEnvironment.build_amber_crystal_cluster(trunk_c + Vector3(1.05, 0.16, 0.45), 0.72, true))
	var trunk_lt := OmniLight3D.new()
	trunk_lt.light_color = Color("#FFBE54")
	trunk_lt.light_energy = 1.65
	trunk_lt.omni_range = 7.2
	trunk_lt.position = trunk_c + Vector3(0.0, 2.4, 0.0)
	add_child(trunk_lt)

	# 2. Carved Timber Handrail Posts framing central circular canopy ring & NE Arena approach!
	for rp_p in [
		Vector3(22.2, 0.42, 16.4), Vector3(31.8, 0.42, 16.4),
		Vector3(22.2, 0.42, 24.8), Vector3(31.8, 0.42, 24.8),
		Vector3(36.0, 0.42, 19.2), Vector3(41.2, 0.42, 19.2),
	]:
		HD2DEnvironment.add_box(self, Vector3(0.18, 0.62, 0.18), rp_p, post_m)
	HD2DEnvironment.add_box(self, Vector3(5.2, 0.09, 0.10), Vector3(38.6, 0.66, 19.2), rail_m)
	add_child(HD2DEnvironment.build_3d_stone_steps(Vector3(38.5, 0.0, 11.6), 3.4, 3, 0.0))

	# 3. Towering Giant 3D-Layered Prehistoric Cycad Palms & Jungle Ferns framing the canopy!
	var giant_trees: Array[Array] = [
		["cycad_palm", Vector3(5.8, 0.0, 9.2), 1.38],
		["triassic_broadleaf", Vector3(22.4, 0.0, 7.6), 1.32],
		["cycad_palm", Vector3(31.6, 0.0, 7.4), 1.40],
		["triassic_broadleaf", Vector3(47.4, 0.0, 8.8), 1.35],
		["cycad_palm", Vector3(5.8, 0.0, 26.8), 1.34],
		["cycad_palm", Vector3(48.2, 0.0, 24.8), 1.36],
		["triassic_broadleaf", Vector3(13.2, 0.0, 32.0), 1.28],
		["cycad_palm", Vector3(33.4, 0.0, 32.2), 1.32],
		["cycad_palm", Vector3(46.8, 0.0, 31.8), 1.30],
	]
	for gi in range(giant_trees.size()):
		_spawn_tracked_tree(str(giant_trees[gi][0]), giant_trees[gi][1] as Vector3, float(giant_trees[gi][2]), 910 + gi)

	for fp in [
		[Vector3(16.2, 0.0, 12.6), 1.35], [Vector3(32.4, 0.0, 11.4), 1.38],
		[Vector3(15.2, 0.0, 23.2), 1.32], [Vector3(36.2, 0.0, 23.6), 1.34],
		[Vector3(23.8, 0.0, 28.8), 1.28], [Vector3(33.8, 0.0, 29.4), 1.30],
	]:
		add_child(HD2DEnvironment.build_3d_fern_or_tree(fp[0] as Vector3, false, float(fp[1])))
	for bp in [
		[Vector3(24.3, 0.21, 17.4), 0.0],
		[Vector3(29.7, 0.21, 17.4), 0.0],
	]:
		add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))
	add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(15.2, 0.0, 11.2), 0.80, true))
	add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(7.4, 0.0, 12.6), 0.74, true))

	for sh_d in [
		[Vector3(27.0, 6.2, 20.2), Color(0.92, 1.0, 0.72), 0.14],
		[Vector3(13.5, 5.6, 12.5), Color(0.76, 1.0, 0.86), 0.13],
		[Vector3(38.5, 6.0, 11.0), Color(1.0, 0.96, 0.74), 0.14],
		[Vector3(23.0, 5.5, 26.0), Color(0.86, 1.0, 0.74), 0.12],
	]:
		var sh := HD2DEnvironment.build_volumetric_light_shaft(sh_d[0] as Vector3, 2.6, 7.4, Vector3(12.0, -24.0, -26.0), sh_d[1] as Color, float(sh_d[2]))
		add_child(sh)
		_volumetric_godrays.append(sh)


func _build_rimwatch_camp_setpieces() -> void:
	## Horseshoe Crater-Rim Expedition Basecamp HD-2D 3D Setpieces:
	##  - Elevated Northern Battle Ridge terrace beneath Battle Tower + basalt ceremonial stairs
	##  - Cozy central Kindle Campfire gathering ring + tall expedition banner flagpoles & perimeter palisades
	##  - Rugged volcanic basalt outcrops & expedition supply depots hugging the wide horseshoe camp arc!
	var ridge_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#34343C"), Vector3(4.0, 2.4, 1.0), 0.90, true)
	var ridge_trim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#8C6239"), Vector3(2.0, 1.0, 1.0), 0.56, true)

	# 1. Elevated Northern Battle Ridge Terrace Platform + Ceremonial Steps descending into Main Camp!
	HD2DEnvironment.add_box(self, Vector3(16.0, 0.22, 6.4), Vector3(26.0, 0.08, 8.6), ridge_mat)
	HD2DEnvironment.add_box(self, Vector3(16.2, 0.08, 0.24), Vector3(26.0, 0.18, 11.8), ridge_trim)
	add_child(HD2DEnvironment.build_3d_stone_steps(Vector3(26.0, 0.0, 12.2), 4.2, 4, 0.0))

	# 2. Roaring Basalt Braziers + Tall Expedition Banner Flagpoles framing the Horseshoe Rim!
	for br_p in [
		Vector3(22.4, 0.18, 11.4), Vector3(29.6, 0.18, 11.4),
		Vector3(20.6, 0.06, 21.4), Vector3(31.4, 0.06, 21.4),
	]:
		add_child(HD2DEnvironment.build_3d_stone_brazier(br_p, 1.04, true))
	var pole_m := HD2DEnvironment.make_interior_wood_mat(Color("#4E321B"), Vector3.ONE)
	var flag_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#D85A26"), Vector3(1.0, 1.0, 1.0), 0.78, false)
	for fp_r in [Vector3(16.8, 0.0, 12.6), Vector3(35.2, 0.0, 12.6), Vector3(17.8, 0.0, 29.8), Vector3(34.2, 0.0, 29.8)]:
		HD2DEnvironment.add_box(self, Vector3(0.14, 3.2, 0.14), fp_r + Vector3(0.0, 1.6, 0.0), pole_m, true)
		HD2DEnvironment.add_box(self, Vector3(1.15, 0.62, 0.08), fp_r + Vector3(0.58, 2.72, 0.0), flag_m, false)

	# 3. Cozy Central Kindle Campfire Gathering Ring (log benches & warm flickering OmniLight3D)
	var log_bench_m := HD2DEnvironment.make_interior_wood_mat(Color("#5C3A20"), Vector3(1.6, 1.0, 1.0))
	var camp_c := Vector3(26.0, 0.06, 21.5)
	for lb in [
		[Vector3(-2.35, 0.24, -0.35), Vector3(0.0, 76.0, 0.0)],
		[Vector3(2.35, 0.24, -0.35), Vector3(0.0, -76.0, 0.0)],
		[Vector3(0.0, 0.24, 2.25), Vector3(0.0, 0.0, 0.0)],
	]:
		HD2DEnvironment.add_box(self, Vector3(1.65, 0.34, 0.44), camp_c + (lb[0] as Vector3), log_bench_m, true, lb[1] as Vector3)
	var camp_main_lt := OmniLight3D.new()
	camp_main_lt.name = "RimwatchCentralCampfireLight"
	camp_main_lt.light_color = Color("#FF9A32")
	camp_main_lt.light_energy = 2.55
	camp_main_lt.omni_range = 9.6
	camp_main_lt.omni_attenuation = 1.25
	camp_main_lt.position = camp_c + Vector3(0.0, 1.15, 0.15)
	add_child(camp_main_lt)
	_living_glow_lights.append({ "light": camp_main_lt, "base_e": 2.55, "phase": 0.42 })

	# 4. Outer Horseshoe Wooden Expedition Palisade Perimeter (hugging rim behind tents!)
	for pal_d in [
		[Vector3(16.8, 0.0, 9.6), 5, 0.0], [Vector3(35.2, 0.0, 9.6), 5, 0.0],
		[Vector3(5.2, 0.0, 12.6), 5, 0.0], [Vector3(46.8, 0.0, 12.6), 5, 0.0],
		[Vector3(5.4, 0.0, 23.6), 5, 0.0], [Vector3(46.6, 0.0, 23.6), 5, 0.0],
		[Vector3(26.0, 0.0, 32.0), 10, 0.0],
	]:
		add_child(_build_3d_palisade_segment(pal_d[0] as Vector3, int(pal_d[1]), float(pal_d[2])))

	# 5. Expedition Supply Crates, Basalt Outcrops & Amber Crystal Seams
	for cr_d in [
		[Vector3(15.4, 0.0, 28.8), 18.0], [Vector3(36.6, 0.0, 28.6), -14.0],
		[Vector3(22.4, 0.0, 30.2), 8.0], [Vector3(29.8, 0.0, 30.2), -10.0],
	]:
		add_child(HD2DEnvironment.build_3d_supply_crates(cr_d[0] as Vector3, float(cr_d[1])))
	for hex_p in [
		[Vector3(6.8, 0.0, 8.2), 1.10], [Vector3(45.2, 0.0, 8.2), 1.12],
		[Vector3(6.4, 0.0, 30.4), 1.06], [Vector3(45.6, 0.0, 30.4), 1.06],
	]:
		add_child(HD2DEnvironment.build_hex_basalt_cluster(hex_p[0] as Vector3, float(hex_p[1]), true))
	for amb_p in [Vector3(19.2, 0.0, 10.6), Vector3(32.8, 0.0, 10.6), Vector3(20.6, 0.0, 29.8), Vector3(31.4, 0.0, 29.8)]:
		add_child(HD2DEnvironment.build_amber_crystal_cluster(amb_p, 0.76, true))

	# 6. Battle Frontier / Indigo Plateau Champion's Victory Bell Shrine crowning the West Battle Ridge (19.5, 11.2)!
	var bell_c := Vector3(19.5, 0.18, 11.2)
	var bell_gold := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#E6B84C"), Vector3(1.2, 1.2, 1.0), 0.34, true)
	_add_pixel_cylinder(bell_c + Vector3(0.0, 0.16, 0.0), 1.35, 1.55, 0.32, ridge_mat, 8)
	HD2DEnvironment.add_box(self, Vector3(0.24, 2.45, 0.24), bell_c + Vector3(-0.92, 1.38, 0.0), ridge_trim, true)
	HD2DEnvironment.add_box(self, Vector3(0.24, 2.45, 0.24), bell_c + Vector3(0.92, 1.38, 0.0), ridge_trim, true)
	HD2DEnvironment.add_box(self, Vector3(2.35, 0.28, 0.42), bell_c + Vector3(0.0, 2.66, 0.0), ridge_trim, true)
	_add_pixel_cylinder(bell_c + Vector3(0.0, 1.85, 0.0), 0.34, 0.62, 0.88, bell_gold, 12)
	var bell_lt := OmniLight3D.new()
	bell_lt.light_color = Color("#FFD466")
	bell_lt.light_energy = 1.65
	bell_lt.omni_range = 6.0
	bell_lt.position = bell_c + Vector3(0.0, 2.0, 0.4)
	add_child(bell_lt)
	_living_glow_lights.append({ "light": bell_lt, "base_e": 1.65, "phase": 0.85 })

	for sh_r in [Vector3(26.0, 6.2, 10.6), Vector3(26.0, 5.8, 21.8)]:
		var sh := HD2DEnvironment.build_volumetric_light_shaft(sh_r, 3.0, 7.6, Vector3(12.0, -24.0, -26.0), Color(1.0, 0.84, 0.56), 0.11)
		add_child(sh)
		_volumetric_godrays.append(sh)


func _build_sparkcrag_city_metropolis_setpieces() -> void:
	## Full Pokémon-Metropolis HD-2D Urban Skyline & Streetscape for Galvona City:
	##  - Towering 5-to-8 story background skyscrapers & connecting bronze skybridges framing the horizon
	##  - Central Grand Plaza Ammonite Stone Mosaic, urban street planters, potted ferns & park benches
	##  - Glowing crimson-amber plaza strips leading cleanly up to Preservation Society Headquarters!
	var bronze_bridge := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#9E743C"), Vector3(3.0, 1.0, 1.0), 0.46, true)
	var bridge_glass := HD2DEnvironment.make_emissive_mat(Color("#FFDA7E"), 0.56)

	# 1. Dramatic Multi-Tier Northern & Side Skyscraper Skyline Ring (Castelia / Saffron / Veilstone scale!)
	var skyline_specs: Array[Array] = [
		["slate",     Vector3(3.5, 2.2, -4.6),  5.8, 4.2, 5],
		["amber",     Vector3(10.8, 2.2, -5.4), 6.2, 4.4, 6],
		["glass",     Vector3(18.2, 2.2, -6.0), 5.6, 4.2, 7],
		["amber",     Vector3(26.4, 2.2, -6.8), 6.4, 4.4, 6],
		["syndicate", Vector3(34.2, 2.2, -5.6), 6.6, 4.6, 8],
		["glass",     Vector3(42.0, 2.2, -5.2), 5.8, 4.2, 6],
		["slate",     Vector3(48.8, 2.2, -4.6), 5.6, 4.0, 5],
		# Flanking distant west & east metropolis high-rises framing side vistas
		["amber",     Vector3(-4.4, 2.4, 8.5),  5.2, 4.4, 5],
		["glass",     Vector3(-4.4, 2.4, 20.0), 5.0, 4.2, 6],
		["slate",     Vector3(54.4, 2.4, 8.5),  5.2, 4.4, 5],
		["amber",     Vector3(54.4, 2.4, 21.0), 5.2, 4.2, 6],
	]
	for sk in skyline_specs:
		add_child(ArchBuilder.build_skyline_skyscraper(
			str(sk[0]), sk[1] as Vector3, float(sk[2]), float(sk[3]), int(sk[4]), _arch_anim_registry
		))

	# Elevated Paleo-Tech Bronze & Glass Skybridges spanning cleanly between northern skyline towers!
	for sb in [
		[Vector3(14.5, 7.6, -5.6), 4.6],
		[Vector3(30.3, 8.4, -6.2), 4.8],
		[Vector3(38.1, 7.4, -5.4), 4.4],
	]:
		var sbp := sb[0] as Vector3
		var sbw := float(sb[1])
		HD2DEnvironment.add_box(self, Vector3(sbw, 0.34, 1.35), sbp, bronze_bridge, false)
		HD2DEnvironment.add_box(self, Vector3(sbw - 0.12, 0.72, 1.12), sbp + Vector3(0.0, 0.52, 0.0), bridge_glass, false)
		HD2DEnvironment.add_box(self, Vector3(sbw + 0.10, 0.24, 1.42), sbp + Vector3(0.0, 0.96, 0.0), bronze_bridge, false)

	# 2. Central Grand Metropolis Plaza Medallion flush atop cobblestones at (25.0, 18.0)
	var mosaic := MeshInstance3D.new()
	var mpm := PlaneMesh.new()
	mpm.size = Vector2(5.2, 5.2)
	mosaic.mesh = mpm
	mosaic.position = Vector3(25.0, 0.072, 18.0)
	var inductor := ShaderMaterial.new()
	inductor.shader = preload("res://shaders/galvona_inductor.gdshader")
	mosaic.material_override = inductor
	mosaic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mosaic)

	# Crimson-Gold Ceremonial Plaza Runner guiding eyes from Grand Plaza straight into Preservation Society HQ!
	var hq_runner_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#7C2228"), Vector3(1.4, 3.0, 1.0), 0.86, false)
	var hq_trim_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#C49042"), Vector3(1.0, 3.0, 1.0), 0.48, false)
	HD2DEnvironment.add_box(self, Vector3(2.85, 0.024, 4.20), Vector3(32.25, 0.068, 12.85), hq_trim_mat, false)
	HD2DEnvironment.add_box(self, Vector3(2.45, 0.028, 4.10), Vector3(32.25, 0.070, 12.85), hq_runner_mat, false)

	# Subtle Recessed Bronze-and-Stone Boulevard Median Curbs (clean metropolitan lane guides!)
	var med_bronze := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#765C36"), Vector3(2.4, 1.0, 1.0), 0.62, false)
	for ave_x in [14.5, 36.0]:
		HD2DEnvironment.add_box(self, Vector3(4.8, 0.018, 0.28), Vector3(ave_x, 0.066, 17.5), med_bronze, false)
	for ave_z in [24.2, 28.8]:
		HD2DEnvironment.add_box(self, Vector3(0.28, 0.018, 2.8), Vector3(25.0, 0.066, ave_z), med_bronze, false)
	# Castelia / Saffron Iconic Metropolis Touches: Grand Bronze Avenue Welcome Arch (South) & Bronze Plaza Bollards!
	var arch_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#4A4C58"), Vector3(2.0, 2.0, 1.0), 0.78, true)
	for ax_s in [22.4, 27.6]:
		HD2DEnvironment.add_box(self, Vector3(0.68, 3.35, 0.68), Vector3(ax_s, 1.68, 30.8), arch_stone, true)
		HD2DEnvironment.add_box(self, Vector3(0.84, 0.22, 0.84), Vector3(ax_s, 3.42, 30.8), bronze_bridge, true)
	HD2DEnvironment.add_box(self, Vector3(6.2, 0.42, 0.62), Vector3(25.0, 3.42, 30.8), bronze_bridge, true)
	HD2DEnvironment.add_box(self, Vector3(4.8, 0.16, 0.66), Vector3(25.0, 3.42, 30.8), bridge_glass, false)
	# Crisp sculpted bronze plaza bollards framing Grand Plaza corners (zero extra GPUParticles3D / OmniLight3D overhead!)
	for lp_sc in [
		Vector3(19.6, 0.06, 14.6), Vector3(30.4, 0.06, 14.6),
		Vector3(19.6, 0.06, 21.4), Vector3(30.4, 0.06, 21.4),
	]:
		HD2DEnvironment.add_box(self, Vector3(0.38, 0.92, 0.38), lp_sc + Vector3(0.0, 0.46, 0.0), arch_stone, false)
		HD2DEnvironment.add_box(self, Vector3(0.46, 0.16, 0.46), lp_sc + Vector3(0.0, 0.96, 0.0), bronze_bridge, false)
		HD2DEnvironment.add_box(self, Vector3(0.28, 0.22, 0.28), lp_sc + Vector3(0.0, 1.12, 0.0), bridge_glass, false)

	# 3. Urban Street Planters, Potted Ferns, City Benches & Boulevard Greenery (all clear of walkways!)
	for flp in [
		Vector3(21.0, 0.0, 14.0), Vector3(29.0, 0.0, 14.0),
		Vector3(21.0, 0.0, 22.0), Vector3(29.0, 0.0, 22.0),
		Vector3(14.5, 0.0, 20.5), Vector3(36.5, 0.0, 20.5),
	]:
		add_child(HD2DEnvironment.build_flower_bed(flp, Vector2(2.0, 1.0)))
	for pfp in [
		Vector3(29.6, 0.06, 10.6), Vector3(34.9, 0.06, 10.6),
		Vector3(22.2, 0.06, 20.4), Vector3(27.8, 0.06, 20.4),
		Vector3(18.6, 0.06, 10.6), Vector3(22.4, 0.06, 10.6),
	]:
		add_child(HD2DEnvironment.build_3d_potted_fern(pfp, 0.76))
	for bp in [
		[Vector3(21.6, 0.06, 16.0), 0.0],
		[Vector3(28.6, 0.06, 20.6), 180.0],
	]:
		add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))

	# Golden metropolitan sunlight shafts slanting cleanly between the downtown towers!
	for sh_p in [Vector3(25.0, 7.2, 16.0), Vector3(32.5, 7.6, 12.5)]:
		var sh := HD2DEnvironment.build_volumetric_light_shaft(sh_p, 3.0, 8.2, Vector3(12.0, -24.0, -26.0), Color(1.0, 0.94, 0.80), 0.095)
		add_child(sh)
		_volumetric_godrays.append(sh)


func _build_amberlink_hub_metropolis_setpieces() -> void:
	## Twin-Canal Futuristic Skyrail Metropolis for Central Station!
	##  - Northern high-rise skyline towers + 4 bronze-lit canal skybridge balustrades
	##  - Central Glowing Cyan Conduit Ring Fountain Core (NO Ammonite Medallion!)
	var skyline_specs: Array[Array] = [
		["amber", Vector3(4.5, 2.2, -4.8),  5.8, 4.2, 5],
		["glass", Vector3(12.2, 2.2, -5.6), 6.0, 4.4, 7],
		["slate", Vector3(20.0, 2.2, -6.2), 6.2, 4.4, 6],
		["glass", Vector3(28.2, 2.2, -6.4), 6.4, 4.4, 7],
		["amber", Vector3(36.4, 2.2, -5.6), 6.0, 4.4, 6],
		["slate", Vector3(44.2, 2.2, -5.0), 5.8, 4.2, 5],
		["glass", Vector3(-4.2, 2.4, 14.0), 5.2, 4.2, 5],
		["amber", Vector3(56.2, 2.4, 14.0), 5.2, 4.2, 6],
	]
	for sk in skyline_specs:
		add_child(ArchBuilder.build_skyline_skyscraper(
			str(sk[0]), sk[1] as Vector3, float(sk[2]), float(sk[3]), int(sk[4]), _arch_anim_registry
		))

	# 1. Central Glowing Cyan Conduit Ring Fountain Core (real animated water shader + pixel crystal spire!)
	var slate_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#3A4858"), Vector3(2.0, 1.0, 1.0), 0.72, true)
	var bronze_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#B48844"), Vector3(2.0, 1.0, 1.0), 0.42, true)
	var cyan_m := HD2DEnvironment.make_emissive_mat(Color("#3EE8FF"), 1.05)
	_build_pixel_water_fountain(Vector3(26.0, 0.06, 18.0), Color("#1892C4"), Color("#54EEFF"), Color("#4A5A6C"), true)

	# 2. Glowing Bronze Skyrail Bridge Balustrades flanking all 4 Twin-Canal Bridges!
	for br_x: float in [17.5, 37.5]:
		for br_z_pair in [[15.8, 19.2], [25.8, 28.2]]:
			for bz_s in br_z_pair:
				HD2DEnvironment.add_box(self, Vector3(4.6, 0.12, 0.14), Vector3(br_x, 0.72, float(bz_s)), bronze_m)
				HD2DEnvironment.add_box(self, Vector3(4.4, 0.08, 0.08), Vector3(br_x, 0.52, float(bz_s)), cyan_m, false)
				for px_b: float in [br_x - 2.1, br_x, br_x + 2.1]:
					HD2DEnvironment.add_box(self, Vector3(0.18, 0.68, 0.18), Vector3(px_b, 0.44, float(bz_s)), slate_m)

	# 3. Urban Planters, Benches, Northern Skyrail Gantry Arch (behind fountain) & Sleek Southern Flanking Pylons (unobstructed fountain sightline!)
	for gx in [23.2, 28.8]:
		HD2DEnvironment.add_box(self, Vector3(0.46, 3.6, 0.46), Vector3(gx, 1.8, 13.4), slate_m, true)
	HD2DEnvironment.add_box(self, Vector3(6.2, 0.34, 0.48), Vector3(26.0, 3.65, 13.4), bronze_m, true)
	HD2DEnvironment.add_box(self, Vector3(5.2, 0.14, 0.52), Vector3(26.0, 3.65, 13.4), cyan_m, false)
	for gx_s in [23.2, 28.8]:
		HD2DEnvironment.add_box(self, Vector3(0.46, 1.35, 0.46), Vector3(gx_s, 0.68, 24.4), slate_m, true)
		HD2DEnvironment.add_box(self, Vector3(0.54, 0.12, 0.54), Vector3(gx_s, 1.38, 24.4), bronze_m, true)
		HD2DEnvironment.add_box(self, Vector3(0.32, 0.24, 0.32), Vector3(gx_s, 1.54, 24.4), cyan_m, false)
	for flp in [Vector3(21.2, 0.0, 14.0), Vector3(30.8, 0.0, 14.0), Vector3(21.2, 0.0, 22.4), Vector3(30.8, 0.0, 22.4)]:
		add_child(HD2DEnvironment.build_flower_bed(flp, Vector2(2.0, 1.0)))
	for bp in [[Vector3(22.2, 0.06, 20.6), 0.0], [Vector3(29.8, 0.06, 20.6), 0.0]]:
		add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))
	var sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(26.0, 7.2, 18.0), 3.2, 8.2, Vector3(12.0, -24.0, -26.0), Color(0.76, 0.96, 1.0), 0.10)
	add_child(sh)
	_volumetric_godrays.append(sh)


func _mount_3d_sky_gliders(sky2d: SkyGliderAmbient) -> void:
	var birds: Array[Node3D] = []
	var shadows: Array[MeshInstance3D] = []
	var btex := _make_sky_glider_3d_tex(sky2d.glider_kind)
	var shad_mat := StandardMaterial3D.new()
	shad_mat.albedo_color = Color(0.02, 0.04, 0.07, 0.24)
	shad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in range(sky2d.gliders.size()):
		var bsp := Sprite3D.new()
		bsp.name = "HD2DSkyGlider_%d" % i
		bsp.texture = btex
		bsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		bsp.pixel_size = 0.065 if sky2d.glider_kind == "pterosaur" else 0.052
		bsp.rotation_degrees = Vector3(-76.0, 0.0, 0.0)
		add_child(bsp)
		birds.append(bsp)

		var sh_mi := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(1.4, 0.9) if sky2d.glider_kind == "pterosaur" else Vector2(0.95, 0.65)
		sh_mi.mesh = plane
		sh_mi.material_override = shad_mat
		add_child(sh_mi)
		shadows.append(sh_mi)

	_living_glider_pairs.append({ "sky2d": sky2d, "birds": birds, "shadows": shadows })


static func _make_sky_glider_3d_tex(kind: String) -> ImageTexture:
	var w := 28
	var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color("#2B2226") if kind == "pterosaur" else Color("#EFECE0")
	var acc := Color("#5A3E34") if kind == "pterosaur" else Color("#8E9CAE")
	for y in range(2, h - 2):
		var dy := absf(float(y - 12))
		var x_lo := int(round(4.0 + dy * 0.45))
		var x_hi := int(round(24.0 - dy * 1.1))
		if dy < 2.2:
			x_lo = 3
			x_hi = 25
		for x in range(maxi(1, x_lo), mini(w - 1, x_hi)):
			img.set_pixel(x, y, acc if dy > 6.5 else col)
	return ImageTexture.create_from_image(img)


func _build_3d_lucky_vending_machine(world_pos: Vector3, prop_name: String) -> Node3D:
	## Hand-crafted HD-2D Retro Japanese-Style Beverage & Berry Vending Machine!
	var root := Node3D.new()
	root.name = "HD2DVending_" + prop_name
	root.position = world_pos
	HD2DEnvironment.make_ow_prop_sprite(root, "vending_machine_retro.png", Vector3(0.0, 0.0, 0.06), 1.24, 1.98, -8.0, false, "VendingFrontFacade")
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.0, 0.08), Vector2(1.36, 0.88), 0.50)
	var light := OmniLight3D.new()
	light.light_color = Color("#FFDA8C")
	light.light_energy = 0.62
	light.omni_range = 2.8
	light.position = Vector3(0.0, 1.38, 0.56)
	root.add_child(light)
	return root


func _sync_follower_antic_bubble_3d(active: bool, emote_kind: String, anim_t: float) -> void:
	if not is_instance_valid(follower_billboard):
		return
	if not active:
		if is_instance_valid(_follower_antic_bubble_3d):
			_follower_antic_bubble_3d.visible = false
		return
	if not is_instance_valid(_follower_antic_bubble_3d):
		_follower_antic_bubble_3d = Sprite3D.new()
		_follower_antic_bubble_3d.name = "FollowerIdleAnticEmote3D"
		_follower_antic_bubble_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_follower_antic_bubble_3d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_follower_antic_bubble_3d.pixel_size = 0.048
		_follower_antic_bubble_3d.shaded = false
		_follower_antic_bubble_3d.no_depth_test = true
		_follower_antic_bubble_3d.render_priority = 16
		follower_billboard.add_child(_follower_antic_bubble_3d)
	if emote_kind != _follower_antic_last_emote or _follower_antic_bubble_3d.texture == null:
		_follower_antic_last_emote = emote_kind
		_follower_antic_bubble_3d.texture = OverworldFollowerDinosaur.get_pixel_antic_emote_texture(emote_kind)
	_follower_antic_bubble_3d.visible = true
	_follower_antic_bubble_3d.position = Vector3(0.0, 1.52 + sin(anim_t * 3.8) * 0.08, 0.15)


# ==============================================================================
# EXTENDED HD-2D OVERWORLD PROP BUILDERS & BIOME SETPIECES (ALL 28 ZONES)
# ==============================================================================

func _build_solar_stair_gate(root: Node3D) -> void:
	var stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/legendary_shrines/floor_solar_ziggurat.png", Color("#625273"), Vector3(1.4,1.4,1),0.82,true)
	var gold := HD2DEnvironment.make_interior_wood_mat(Color("#b97722"))
	var jade := HD2DEnvironment.make_emissive_mat(Color("#37d9a3"), 0.6)
	root.add_child(HD2DEnvironment.build_3d_stone_steps(Vector3.ZERO, 2.12, 4))
	for side in [-1.0, 1.0]:
		var x := float(side) * 1.16
		HD2DEnvironment.add_box(root, Vector3(0.47, 2.66, 0.53), Vector3(x, 1.33, -0.44), stone)
		HD2DEnvironment.add_box(root, Vector3(0.22, 2.21, 0.05), Vector3(x, 1.36, -0.16), gold)
		for y: float in [0.25, 1.28, 2.36]:
			HD2DEnvironment.add_box(root, Vector3(0.6, 0.17, 0.64), Vector3(x, y, -0.44), gold)
			HD2DEnvironment.add_box(root, Vector3(0.29, 0.22, 0.12), Vector3(x, y, -0.10), jade)
	for i in range(3):
		HD2DEnvironment.add_box(root, Vector3(3.42 - 0.52*i, 0.21, 0.75), Vector3(0, 2.58 + 0.21*i, -0.44), stone if i == 1 else gold)
	var dial := HD2DEnvironment.make_cutout_sprite(preload("res://assets/tiles/legendary_domains/altar_solar_amber_ziggurat.png"), 1.42, Vector3(0,2.21,0.02))
	root.add_child(dial)
	root.add_child(HD2DEnvironment.build_3d_signpost(Vector3(1.52,0,0.43), "SUN"))
	HD2DEnvironment.add_omni_glow(root, Vector3(0,2.22,0.18), Color("#ffb546"),0.68,4.5)


func _build_habitat_entrance(root: Node3D, kind: String, accent: Color) -> void:
	var left := Vector3(-1.08,0.0,-0.25)
	var right := Vector3(1.05,0.0,-0.12)
	match kind:
		"lagoon","mire":
			root.add_child(HD2DEnvironment.build_3d_wooden_pier(Vector3(0,0,0.65), 2.15, 1.68))
			root.add_child(HD2DEnvironment.build_3d_fern_or_tree(left,false,0.72))
		"tower","vault","ruins":
			root.add_child(HD2DEnvironment.build_3d_stone_steps(Vector3.ZERO, 1.85, 4))
			root.add_child(HD2DEnvironment.build_ruined_column(left,2.55,true))
			root.add_child(HD2DEnvironment.build_ruined_column(right,1.34,true))
		"grove":
			root.add_child(HD2DEnvironment.build_3d_fern_or_tree(left,true,0.82))
			root.add_child(HD2DEnvironment.build_3d_fern_or_tree(right,false,0.93))
		"foundry","turbine","lab":
			root.add_child(HD2DEnvironment.build_3d_supply_crates(left))
			root.add_child(HD2DEnvironment.build_3d_streetlamp(right))
			root.add_child(HD2DEnvironment.build_3d_stone_steps(Vector3.ZERO,1.65,3))
		"ice":
			var ice := load("res://assets/tiles/legendary_shrines/ice_monolith_faceted.png") as Texture2D
			root.add_child(HD2DEnvironment.make_cutout_sprite(ice, 2.64, left))
			root.add_child(HD2DEnvironment.make_cutout_sprite(ice, 1.58, right, true))
		_:
			root.add_child(HD2DEnvironment.build_mossy_basalt_boulder(left, 0.77))
			root.add_child(HD2DEnvironment.build_mossy_basalt_boulder(right, 0.56, 1))
			var arch := load("res://assets/props/fossil_arch.png") as Texture2D
			root.add_child(HD2DEnvironment.make_cutout_sprite(arch, 2.3, Vector3(0,0,-0.65)))
			if kind == "crater":
				root.add_child(HD2DEnvironment.build_chimney_smoke_gpu(left + Vector3.UP,0.52))
	var signs := {"lagoon":"TIDE", "mire":"MARSH", "tower":"SUMMIT", "vault":"VAULT",
		"ruins":"RUINS", "grove":"GROVE", "foundry":"FORGE", "turbine":"POWER",
		"lab":"LAB", "ice":"ICE", "crater":"CRATER"}
	root.add_child(HD2DEnvironment.build_3d_signpost(Vector3(0.85,0,0.54), str(signs.get(kind, "TRAIL"))))
	var lamp := OmniLight3D.new()
	lamp.light_color = accent
	lamp.light_energy = 1.4
	lamp.omni_range = 3.6
	lamp.position = Vector3(0.0,1.1,0.3)
	root.add_child(lamp)
	_living_glow_lights.append({"light":lamp,"base_e":1.4,"phase":root.position.x})


func _build_3d_legendary_sanctuary_shrine(shrine: LegendarySanctuaryShrine) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DLegendaryShrine_" + shrine.name
	var pos := _map_2d(shrine.position)
	pos.y = _get_ground_surface_y(shrine.position)
	root.position = pos

	var captured := GameState != null and GameState.is_legendary_captured(shrine.sanctuary_id)
	var accent: Color = shrine.accent_color.darkened(0.45) if captured else shrine.accent_color
	var sec: Color = shrine.secondary_color

	var id := shrine.Habitat.species_at(shrine.chamber_scene_path)
	if id == "quetzalquaza":
		_build_solar_stair_gate(root)
		return root
	if not id.is_empty():
		_build_habitat_entrance(root, shrine.Habitat.blueprint(id).trail, accent)
		return root

	var basalt_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.30, 0.28, 0.36), Vector3(1.8, 1.8, 1.0), 0.86, true)
	var bronze_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#B68542"), Vector3(1.0, 1.0, 1.0), 0.48, false)
	bronze_mat.metallic = 0.48

	# Sculpted circular stepped shrine dais (zero boxy slabs!)
	for tier: Array in [[1.62, 0.16, 0.08], [1.34, 0.14, 0.22]]:
		var dc := MeshInstance3D.new()
		var dcm := CylinderMesh.new()
		dcm.top_radius = float(tier[0])
		dcm.bottom_radius = float(tier[0]) + 0.10
		dcm.height = float(tier[1])
		dcm.radial_segments = 16
		dc.mesh = dcm
		dc.position = Vector3(0.0, float(tier[2]), -0.10)
		dc.material_override = basalt_mat
		dc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(dc)

	# Fluted ancient stone gateway columns + carved bronze capitals
	for sx: float in [-0.94, 0.94]:
		var col := MeshInstance3D.new()
		var ccm := CylinderMesh.new()
		ccm.top_radius = 0.22
		ccm.bottom_radius = 0.27
		ccm.height = 2.35
		ccm.radial_segments = 10
		col.mesh = ccm
		col.position = Vector3(sx, 1.42, -0.18)
		col.material_override = basalt_mat
		col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(col)
		var cap := MeshInstance3D.new()
		var kcm := CylinderMesh.new()
		kcm.top_radius = 0.32
		kcm.bottom_radius = 0.24
		kcm.height = 0.18
		kcm.radial_segments = 10
		cap.mesh = kcm
		cap.position = Vector3(sx, 2.60, -0.18)
		cap.material_override = bronze_mat
		root.add_child(cap)

	# Curved arch lintel & gilded crest
	HD2DEnvironment.add_box(root, Vector3(2.45, 0.30, 0.56), Vector3(0.0, 2.78, -0.18), basalt_mat, true)
	HD2DEnvironment.add_box(root, Vector3(2.15, 0.10, 0.62), Vector3(0.0, 2.96, -0.18), bronze_mat, false)

	# Handcrafted 48x64 16-bit Pixel-Art Swirling Astral Rift Gateway Texture (ZERO flat solid rectangle or plain torus!)
	var back_veil := MeshInstance3D.new()
	var bpm := PlaneMesh.new()
	bpm.size = Vector2(1.56, 2.22)
	back_veil.mesh = bpm
	back_veil.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	back_veil.position = Vector3(0.0, 1.42, -0.18)
	var vortex_tex := _make_shrine_portal_vortex_tex(accent, sec, captured)
	var bmat := StandardMaterial3D.new()
	bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bmat.albedo_texture = vortex_tex
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.emission_enabled = true
	bmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	bmat.emission_texture = vortex_tex
	bmat.emission = Color.WHITE
	bmat.emission_energy_multiplier = 0.55 if captured else 1.22
	back_veil.material_override = bmat
	back_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(back_veil)

	# Flanking miniature carved stone shrine braziers anchoring the dais cleanly into the ground!
	for b_sx: float in [-1.22, 1.22]:
		var mini_br := HD2DEnvironment.build_3d_stone_brazier(Vector3(b_sx, 0.0, 0.42), 0.62, not captured)
		root.add_child(mini_br)

	if not captured:
		var orb := MeshInstance3D.new()
		var om := SphereMesh.new()
		om.radius = 0.18
		om.height = 0.36
		om.radial_segments = 10
		om.rings = 6
		orb.mesh = om
		orb.position = Vector3(0.0, 3.30, -0.18)
		var omat := StandardMaterial3D.new()
		omat.albedo_color = sec
		omat.emission_enabled = true
		omat.emission = sec
		omat.emission_energy_multiplier = 1.45
		orb.material_override = omat
		root.add_child(orb)
		_living_bobbing_props.append({ "node": orb, "base_y": 3.30, "bob_amp": 0.12, "roll_amp": 0.0, "pitch_amp": 0.0, "speed": 2.4, "phase": pos.x * 0.3 })

	var lt := OmniLight3D.new()
	lt.light_color = accent
	lt.light_energy = 0.65 if captured else 1.65
	lt.omni_range = 5.4
	lt.position = Vector3(0.0, 1.65, 0.55)
	root.add_child(lt)
	_living_glow_lights.append({ "light": lt, "base_e": lt.light_energy, "phase": pos.x * 0.25 })
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(pos.x, pos.y + 0.015, pos.z + 0.1), Vector2(3.4, 2.5), 0.50)
	return root


func _get_regi_vault_biome_profile(vault: RegiBrailleVault2D) -> Dictionary:
	## Matches every Ancient Braille Vault's stone masonry, turf cap, ground blend skirt,
	## creeping vines, boulders, ferns, wildflowers, and crystal clusters directly to its home zone!
	var sid := vault.regi_species_id.strip_edges().to_lower()
	if vault.vault_kind == "sealed_chamber_stele":
		return {
			"rock_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",
			"rock_tint": Color("#6A7466"),
			"door_tex": "res://assets/tiles/bw2/stone_ruin_bw2.png",
			"door_tint": Color("#626C60"),
			"cap_tex": "res://assets/tiles/bw2/lush_grass_hd2d.png",
			"cap_tint": Color("#6B8B50"),
			"has_cap": true,
			"skirt_tint": Color("#5C7A46"),
			"boulder_tint": Color("#6E786A"),
			"vines": true, "vine_tint": Color("#6C9B52"),
			"ferns": true, "flowers": true,
			"crystals": false, "crystal_tint": Color("#78F0FF"),
			"lava_seam": false, "timber_deck": false,
		}
	match sid:
		"regipyre": # Ashcradle — Volcanic Caldera Basalt & Molten Magma Veins
			return {
				"rock_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"rock_tint": Color("#543A34"),
				"door_tex": "res://assets/tiles/bw2/ancient_basalt_arena.png",
				"door_tint": Color("#46302B"),
				"cap_tex": "res://assets/tiles/bw2/lava_fissure_hd2d.png",
				"cap_tint": Color("#C85C32"),
				"has_cap": false,
				"skirt_tint": Color("#46312C"),
				"boulder_tint": Color("#5A3E36"),
				"vines": false, "vine_tint": Color.WHITE,
				"ferns": false, "flowers": false,
				"crystals": true, "crystal_tint": Color("#FF7834"),
				"lava_seam": true, "timber_deck": false,
			}
		"regitide": # Tideglass Cove — Weathered Coastal Limestone, Sea-Moss & Turquoise Sea-Glass
			return {
				"rock_tex": "res://assets/tiles/bw2/stone_ruin_bw2.png",
				"rock_tint": Color("#8A8B7A"),
				"door_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"door_tint": Color("#747A72"),
				"cap_tex": "res://assets/tiles/bw2/lush_grass_hd2d.png",
				"cap_tint": Color("#6C8A52"),
				"has_cap": true,
				"skirt_tint": Color("#5E804C"),
				"boulder_tint": Color("#868A7C"),
				"vines": true, "vine_tint": Color("#5B8E6C"),
				"ferns": true, "flowers": true,
				"crystals": true, "crystal_tint": Color("#4AE6FF"),
				"lava_seam": false, "timber_deck": false,
			}
		"regiflora": # Fernhollow — Deep Moss-Carpeted Jade Forest Crypt + Hanging Ivy & Ferns
			return {
				"rock_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",
				"rock_tint": Color("#5A7456"),
				"door_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"door_tint": Color("#4E664B"),
				"cap_tex": "res://assets/tiles/bw2/lush_grass_hd2d.png",
				"cap_tint": Color("#5C8644"),
				"has_cap": true,
				"skirt_tint": Color("#4B743E"),
				"boulder_tint": Color("#5C7858"),
				"vines": true, "vine_tint": Color("#5A9B4C"),
				"ferns": true, "flowers": true,
				"crystals": false, "crystal_tint": Color("#64FF94"),
				"lava_seam": false, "timber_deck": false,
			}
		"regibrawl": # Rimwatch Camp — Dark Crater Basalt & Amber-Quartz Outcrops
			return {
				"rock_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",
				"rock_tint": Color("#4D4A54"),
				"door_tex": "res://assets/tiles/bw2/ancient_basalt_arena.png",
				"door_tint": Color("#403D46"),
				"cap_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"cap_tint": Color("#5C504A"),
				"has_cap": false,
				"skirt_tint": Color("#383640"),
				"boulder_tint": Color("#524E58"),
				"vines": false, "vine_tint": Color.WHITE,
				"ferns": false, "flowers": false,
				"crystals": true, "crystal_tint": Color("#FF9444"),
				"lava_seam": false, "timber_deck": false,
			}
		"regivenom": # Bogstilt — Flooded Bayou Cypress Timber & Mossy Swamp Slate + Toxic Crystals
			return {
				"rock_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",
				"rock_tint": Color("#4E6056"),
				"door_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"door_tint": Color("#42524C"),
				"cap_tex": "res://assets/tiles/bw2/lush_grass_hd2d.png",
				"cap_tint": Color("#4C7456"),
				"has_cap": true,
				"skirt_tint": Color("#5C462E"),
				"boulder_tint": Color("#506458"),
				"vines": true, "vine_tint": Color("#548862"),
				"ferns": true, "flowers": false,
				"crystals": true, "crystal_tint": Color("#C464FF"),
				"lava_seam": false, "timber_deck": true,
			}
		"regiterra": # Ochre Basin — Sun-Baked Terracotta Canyon Sandstone & Ochre Dust
			return {
				"rock_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"rock_tint": Color("#B67B4C"),
				"door_tex": "res://assets/tiles/bw2/temple_wall_bw2.png",
				"door_tint": Color("#A46D42"),
				"cap_tex": "res://assets/tiles/bw2/terracotta_roof_hd2d.png",
				"cap_tint": Color("#C2844E"),
				"has_cap": false,
				"skirt_tint": Color("#9E683B"),
				"boulder_tint": Color("#BA7E4C"),
				"vines": false, "vine_tint": Color.WHITE,
				"ferns": false, "flowers": false,
				"crystals": true, "crystal_tint": Color("#FFCC54"),
				"lava_seam": false, "timber_deck": false,
			}
		"regigale": # Storm Crest Highlands — Rain-Washed Indigo Storm-Slate & Luminous Storm-Glass
			return {
				"rock_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"rock_tint": Color("#5C7290"),
				"door_tex": "res://assets/tiles/bw2/stone_ruin_bw2.png",
				"door_tint": Color("#506684"),
				"cap_tex": "res://assets/tiles/bw2/stone_ruin_bw2.png",
				"cap_tint": Color("#6E88A8"),
				"has_cap": false,
				"skirt_tint": Color("#425674"),
				"boulder_tint": Color("#627896"),
				"vines": false, "vine_tint": Color.WHITE,
				"ferns": false, "flowers": false,
				"crystals": true, "crystal_tint": Color("#86EEFF"),
				"lava_seam": false, "timber_deck": false,
			}
		"regipsyche": # Geyserwind Hall — Geothermal Summit Mineral-Slate & Luminous Lagoon Quartz
			return {
				"rock_tex": "res://assets/tiles/bw2/temple_wall_bw2.png",
				"rock_tint": Color("#627680"),
				"door_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",
				"door_tint": Color("#546874"),
				"cap_tex": "res://assets/tiles/bw2/stone_ruin_bw2.png",
				"cap_tint": Color("#748E96"),
				"has_cap": false,
				"skirt_tint": Color("#465A64"),
				"boulder_tint": Color("#667C86"),
				"vines": false, "vine_tint": Color.WHITE,
				"ferns": false, "flowers": false,
				"crystals": true, "crystal_tint": Color("#E87CFF"),
				"lava_seam": false, "timber_deck": false,
			}
		"regichitin": # Cycad Spire — Deep Primeval Canopy Moss-Stone & Glowing Golden Hive-Amber
			return {
				"rock_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"rock_tint": Color("#526646"),
				"door_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",
				"door_tint": Color("#4A5C40"),
				"cap_tex": "res://assets/tiles/bw2/lush_grass_hd2d.png",
				"cap_tint": Color("#4B7C3C"),
				"has_cap": true,
				"skirt_tint": Color("#426836"),
				"boulder_tint": Color("#586C4A"),
				"vines": true, "vine_tint": Color("#5A9244"),
				"ferns": true, "flowers": false,
				"crystals": true, "crystal_tint": Color("#FFE054"),
				"lava_seam": false, "timber_deck": false,
			}
		"regiwraith": # Caldera Flats — Soot-Blackened Volcanic Ash-Stone & Spectral Lantern Wisps
			return {
				"rock_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"rock_tint": Color("#4C3E42"),
				"door_tex": "res://assets/tiles/bw2/ancient_basalt_arena.png",
				"door_tint": Color("#3E3238"),
				"cap_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",
				"cap_tint": Color("#46424C"),
				"has_cap": false,
				"skirt_tint": Color("#3A2E32"),
				"boulder_tint": Color("#52444A"),
				"vines": false, "vine_tint": Color.WHITE,
				"ferns": false, "flowers": false,
				"crystals": true, "crystal_tint": Color("#66F2FF"),
				"lava_seam": false, "timber_deck": false,
			}
		"regiumbra": # Drakeperch — Wet High-Altitude Fortress Limestone & Cliff Moss + Eclipse Quartz
			return {
				"rock_tex": "res://assets/tiles/bw2/mossy_cobble_hd2d.png",
				"rock_tint": Color("#4E5A54"),
				"door_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"door_tint": Color("#404B48"),
				"cap_tex": "res://assets/tiles/bw2/lush_grass_hd2d.png",
				"cap_tint": Color("#485E4A"),
				"has_cap": true,
				"skirt_tint": Color("#3E4A46"),
				"boulder_tint": Color("#525E5A"),
				"vines": true, "vine_tint": Color("#46644E"),
				"ferns": false, "flowers": false,
				"crystals": true, "crystal_tint": Color("#E05482"),
				"lava_seam": false, "timber_deck": false,
			}
		"regifae": # Route 1 Clearing — Sunlit Meadow Barrow Stone, Wildflowers & Rose-Quartz
			return {
				"rock_tex": "res://assets/tiles/bw2/stone_ruin_bw2.png",
				"rock_tint": Color("#767A68"),
				"door_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"door_tint": Color("#6A7060"),
				"cap_tex": "res://assets/tiles/bw2/lush_grass_hd2d.png",
				"cap_tint": Color("#74924E"),
				"has_cap": true,
				"skirt_tint": Color("#628246"),
				"boulder_tint": Color("#787E6C"),
				"vines": true, "vine_tint": Color("#6AA052"),
				"ferns": true, "flowers": true,
				"crystals": true, "crystal_tint": Color("#FF9AE0"),
				"lava_seam": false, "timber_deck": false,
			}
		_:
			return {
				"rock_tex": "res://assets/tiles/bw2/cliff_rock_bw2.png",
				"rock_tint": vault.get_stone_tint().lightened(0.24),
				"door_tex": "res://assets/tiles/bw2/stone_ruin_bw2.png",
				"door_tint": vault.get_stone_tint().lightened(0.18),
				"cap_tex": "res://assets/tiles/bw2/lush_grass_hd2d.png",
				"cap_tint": Color("#5C804A"),
				"has_cap": true,
				"skirt_tint": Color("#4C6A42"),
				"boulder_tint": vault.get_stone_tint().lightened(0.24),
				"vines": true, "vine_tint": Color("#588E4A"),
				"ferns": true, "flowers": false,
				"crystals": false, "crystal_tint": vault.get_accent_color(),
				"lava_seam": false, "timber_deck": false,
			}


func _add_vault_deco_sprite(parent: Node3D, tex_path: String, local_pos: Vector3, target_h: float, tint: Color = Color.WHITE, flip_h: bool = false, rot_z_deg: float = 0.0) -> Sprite3D:
	if not ResourceLoader.exists(tex_path):
		return null
	var tex := ResourceLoader.load(tex_path) as Texture2D
	if tex == null:
		return null
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = true
	sp.transparent = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.pixel_size = target_h / maxf(1.0, float(tex.get_height()))
	sp.position = local_pos
	sp.modulate = tint
	sp.flip_h = flip_h
	sp.rotation_degrees = Vector3(0.0, 0.0, rot_z_deg)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(sp)
	return sp


func _build_3d_regi_braille_vault(vault: RegiBrailleVault2D) -> Node3D:
	## Biome-Blended Hoenn / Crown Tundra 3D HD-2D Ancient Braille Monolith Ruin & Sealed Chamber Stele!
	## Uses each zone's native rock/masonry textures, organic turf/moss caps, ground-hugging mossy/sand/timber
	## transition skirts, draping cliff vines, weathered pixel-art boulders, ferns, wildflowers, and crystals,
	## plus transparent carved-in-stone Braille inlays so every ruin looks naturally grown into the world!
	var root := Node3D.new()
	root.name = "HD2DRegiBrailleVault_" + vault.name
	var pos := _map_2d(vault.position)
	pos.y = _get_ground_surface_y(vault.position)
	root.position = pos

	var accent: Color = vault.get_accent_color()
	var sec: Color = vault.get_secondary_color()
	var stone_tint: Color = vault.get_stone_tint()
	var opened: bool = vault.is_unsealed()
	var caught: bool = vault.is_caught()
	var bp := _get_regi_vault_biome_profile(vault)

	var rock_mat := HD2DEnvironment.make_pixel_mat(str(bp["rock_tex"]), bp["rock_tint"] as Color, Vector3(1.6, 1.6, 1.0), 0.90, true)
	var monolith_mat := HD2DEnvironment.make_pixel_mat(str(bp["door_tex"]), bp["door_tint"] as Color, Vector3(1.4, 1.4, 1.0), 0.88, true)
	var cap_mat := HD2DEnvironment.make_pixel_mat(str(bp["cap_tex"]), bp["cap_tint"] as Color, Vector3(1.5, 1.5, 1.0), 0.92, true)
	var b_tint: Color = bp["boulder_tint"] as Color

	# Organic soft-edged ground-blending patch (dissolves any hard geometric foot-edge into the terrain!)
	var ground_patch_path := "res://assets/props/hd2d_architecture/gate_mossy_ground_patch.png"
	if not bool(bp["timber_deck"]) and ResourceLoader.exists(ground_patch_path):
		var gp_tex := ResourceLoader.load(ground_patch_path) as Texture2D
		if gp_tex != null:
			var gp_mi := MeshInstance3D.new()
			var gp_pm := PlaneMesh.new()
			gp_pm.size = Vector2(2.6, 2.2) if vault.vault_kind == "sealed_chamber_stele" else Vector2(4.4, 3.6)
			gp_mi.mesh = gp_pm
			gp_mi.position = Vector3(0.0, 0.022, -0.04)
			var gp_mat := StandardMaterial3D.new()
			gp_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			gp_mat.albedo_texture = gp_tex
			gp_mat.albedo_color = bp["skirt_tint"] as Color
			gp_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gp_mat.roughness = 0.95
			gp_mi.material_override = gp_mat
			gp_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(gp_mi)

	# Mode A: Ancient Sealed Chamber Braille Cipher Stele (Basalt Haven — weathered meadow boundary stone!)
	if vault.vault_kind == "sealed_chamber_stele":
		# Low worn sunken stone footing
		var footing := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.62
		fm.bottom_radius = 0.78
		fm.height = 0.14
		fm.radial_segments = 7
		footing.mesh = fm
		footing.position = Vector3(0.0, 0.06, 0.0)
		footing.material_override = rock_mat
		footing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(footing)

		# Weathered slightly tapered standing basalt boundary stele
		var shaft := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.30
		sm.bottom_radius = 0.44
		sm.height = 1.66
		sm.radial_segments = 6
		shaft.mesh = sm
		shaft.position = Vector3(0.0, 0.88, -0.04)
		shaft.rotation_degrees = Vector3(0.0, 15.0, -2.0)
		shaft.material_override = monolith_mat
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(shaft)

		# Mossy meadow turf tuft crowning the weathered stele
		var moss_top := MeshInstance3D.new()
		var mtm := CylinderMesh.new()
		mtm.top_radius = 0.24
		mtm.bottom_radius = 0.34
		mtm.height = 0.12
		mtm.radial_segments = 6
		moss_top.mesh = mtm
		moss_top.position = Vector3(-0.02, 1.72, -0.04)
		moss_top.material_override = cap_mat
		root.add_child(moss_top)

		# Carved-in-stone transparent Braille inlay directly on the front rock face
		var stele_plaque := MeshInstance3D.new()
		var spm := PlaneMesh.new()
		spm.size = Vector2(0.76, 0.36)
		stele_plaque.mesh = spm
		stele_plaque.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		stele_plaque.position = Vector3(0.0, 1.06, 0.36)
		var stex := RegiBrailleVault2D.build_lintel_visor_texture(vault.get_visor_dots(), accent, sec, stone_tint, true, false)
		var spmat := StandardMaterial3D.new()
		spmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spmat.albedo_texture = stex
		spmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spmat.emission_enabled = true
		spmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		spmat.emission_texture = stex
		spmat.emission = Color.WHITE
		spmat.emission_energy_multiplier = 1.25
		stele_plaque.material_override = spmat
		root.add_child(stele_plaque)

		# Natural weathered boulders, meadow ferns & wildflowers hugging the stele's base!
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_a.png", Vector3(-0.62, 0.28, 0.18), 0.56, b_tint, false)
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_b.png", Vector3(0.60, 0.24, 0.12), 0.48, b_tint, true)
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_triassic_fern.png", Vector3(-0.78, 0.30, -0.18), 0.62, Color("#8CC278"), false)
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_wildflower_cluster.png", Vector3(0.72, 0.24, 0.36), 0.46, Color.WHITE, false)
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_wildflower_cluster.png", Vector3(-0.42, 0.22, 0.44), 0.40, Color.WHITE, true)

		var slt := OmniLight3D.new()
		slt.light_color = accent
		slt.light_energy = 0.85
		slt.omni_range = 3.8
		slt.position = Vector3(0.0, 1.25, 0.65)
		root.add_child(slt)
		_living_glow_lights.append({ "light": slt, "base_e": 0.85, "phase": pos.x * 0.2 })
		HD2DEnvironment.add_ground_shadow_decal(self, Vector3(pos.x, pos.y + 0.014, pos.z + 0.04), Vector2(2.2, 1.8), 0.36)
		vault.link_3d_visuals(root, null, null, slt)
		return root

	# Mode B: Full Biome-Blended Cliffside Cave Mouth & Recessed Braille Vault!
	# Sculpted directly into a natural rocky hillside/cavern mound so it fuses seamlessly
	# into the map's side/corner cliff perimeter with a real shadowed cave tunnel inside!
	var cavern_dark_mat := StandardMaterial3D.new()
	cavern_dark_mat.albedo_color = Color(0.04, 0.04, 0.06, 1.0)
	cavern_dark_mat.roughness = 1.0
	cavern_dark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var cavern_wall_mat := HD2DEnvironment.make_pixel_mat(str(bp["rock_tex"]), (bp["rock_tint"] as Color).darkened(0.55), Vector3(1.4, 1.4, 1.0), 0.96, true)

	# 1. Natural ground-hugging cavern threshold (cypress timber pier frame in Bogstilt, worn rocky path elsewhere)
	if bool(bp["timber_deck"]):
		var deck_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color("#6B5234"), Vector3(1.4, 1.4, 1.0), 0.88, true)
		HD2DEnvironment.add_box(root, Vector3(3.30, 0.10, 2.30), Vector3(0.0, 0.04, -0.18), deck_mat, true)
		var post_mat := HD2DEnvironment.make_interior_wood_mat(Color("#382818"), Vector3(1.0, 1.0, 1.0))
		for px_p: float in [-1.52, 1.52]:
			for pz_p: float in [-1.18, 0.88]:
				HD2DEnvironment.add_box(root, Vector3(0.18, 0.36, 0.18), Vector3(px_p, 0.18, pz_p), post_mat, true)
	else:
		# Flat weathered stone cave-mouth threshold embedded flush with terrain
		var thresh := MeshInstance3D.new()
		var thm := CylinderMesh.new()
		thm.top_radius = 1.38
		thm.bottom_radius = 1.66
		thm.height = 0.07
		thm.radial_segments = 8
		thresh.mesh = thm
		thresh.position = Vector3(0.0, 0.03, 0.04)
		thresh.material_override = rock_mat
		thresh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(thresh)

	# 2. Layered Rocky Hillside Cave Mound (fuses directly into the cliff perimeter behind & beside the cave!)
	# Main stepped rock massif forming the hillside cave shell (front face at z=-0.72, cleanly behind the recessed portal!)
	HD2DEnvironment.add_box(root, Vector3(3.96, 2.18, 1.52), Vector3(0.0, 1.09, -1.48), rock_mat, true)
	HD2DEnvironment.add_box(root, Vector3(3.26, 0.62, 1.88), Vector3(0.0, 2.38, -1.04), rock_mat, true)
	# Irregular natural cliff-buttress rock columns framing the left & right flanks of the cave mouth
	var cliff_buttresses: Array = [
		[-1.82, -0.44, 1.48, 0.42, 0.62, 8.0],
		[-1.42, -0.16, 1.92, 0.38, 0.56, 4.0],
		[-1.62, -1.04, 2.34, 0.48, 0.68, 5.0],
		[ 1.82, -0.44, 1.48, 0.42, 0.62, -8.0],
		[ 1.42, -0.16, 1.92, 0.38, 0.56, -4.0],
		[ 1.62, -1.04, 2.34, 0.48, 0.68, -5.0],
	]
	for spec_raw in cliff_buttresses:
		var sp := spec_raw as Array
		var crag := MeshInstance3D.new()
		var ccm := CylinderMesh.new()
		ccm.top_radius = float(sp[3])
		ccm.bottom_radius = float(sp[4])
		ccm.height = float(sp[2])
		ccm.radial_segments = 5
		crag.mesh = ccm
		crag.position = Vector3(float(sp[0]), float(sp[2]) * 0.48, float(sp[1]))
		crag.rotation_degrees = Vector3(0.0, float(sp[0]) * 29.0, float(sp[5]))
		crag.material_override = rock_mat
		crag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(crag)

	# 3. Overhanging Rocky Cave Brow & Natural Hillside Turf/Moss Cap!
	HD2DEnvironment.add_box(root, Vector3(2.86, 0.52, 1.18), Vector3(0.0, 2.16, -0.26), rock_mat, true)
	if bool(bp["has_cap"]):
		# Thick natural grass/moss cliff-top capping the cave mound like a real hillside!
		HD2DEnvironment.add_box(root, Vector3(3.86, 0.22, 1.56), Vector3(0.0, 2.74, -1.08), cap_mat, true)
		HD2DEnvironment.add_box(root, Vector3(2.94, 0.18, 1.16), Vector3(0.0, 2.48, -0.28), cap_mat, true)
		var hill_crown := MeshInstance3D.new()
		var hcm := CylinderMesh.new()
		hcm.top_radius = 1.05
		hcm.bottom_radius = 1.65
		hcm.height = 0.28
		hcm.radial_segments = 7
		hill_crown.mesh = hcm
		hill_crown.position = Vector3(0.0, 2.94, -1.16)
		hill_crown.material_override = cap_mat
		root.add_child(hill_crown)
	else:
		# Weathered rocky canyon/volcanic/highland crag ridge crowning the cave
		HD2DEnvironment.add_box(root, Vector3(3.38, 0.30, 1.38), Vector3(0.0, 2.74, -1.08), monolith_mat, true)
		HD2DEnvironment.add_box(root, Vector3(2.42, 0.22, 0.96), Vector3(0.0, 2.48, -0.32), monolith_mat, true)

	# 4. Deep Shadowed Recessed Cave Tunnel Interior (left/right inner tunnel rock walls + dark cavern ceiling + void backdrop!)
	HD2DEnvironment.add_box(root, Vector3(0.32, 1.92, 0.96), Vector3(-0.92, 0.96, -0.32), cavern_wall_mat, true)
	HD2DEnvironment.add_box(root, Vector3(0.32, 1.92, 0.96), Vector3(0.92, 0.96, -0.32), cavern_wall_mat, true)
	HD2DEnvironment.add_box(root, Vector3(1.84, 0.24, 0.96), Vector3(0.0, 1.88, -0.32), cavern_wall_mat, true)
	# Dark cave floor leading straight inside the cavern mouth
	var cave_floor := MeshInstance3D.new()
	var cfm := PlaneMesh.new()
	cfm.size = Vector2(1.76, 1.12)
	cave_floor.mesh = cfm
	cave_floor.position = Vector3(0.0, 0.068, -0.24)
	cave_floor.material_override = cavern_wall_mat
	root.add_child(cave_floor)
	# Deep shadow backing plane inside the cave tunnel cleanly behind the portal
	var cave_back := MeshInstance3D.new()
	var cbm := PlaneMesh.new()
	cbm.size = Vector2(1.66, 1.92)
	cave_back.mesh = cbm
	cave_back.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	cave_back.position = Vector3(0.0, 0.98, -0.69)
	cave_back.material_override = cavern_dark_mat
	root.add_child(cave_back)

	# Glowing volcanic magma crack pooling naturally on the cavern threshold floor in Kilnwick!
	if bool(bp["lava_seam"]):
		var lava_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/lava_fissure_hd2d.png", Color("#FF7A28"), Vector3(1.4, 1.4, 1.0), 0.7, false, Color("#FF5A18"), 1.35)
		var lseam := MeshInstance3D.new()
		var lsm := PlaneMesh.new()
		lsm.size = Vector2(1.95, 0.34)
		lseam.mesh = lsm
		lseam.position = Vector3(0.0, 0.038, 0.44)
		lseam.material_override = lava_mat
		root.add_child(lseam)

	# 5. Transparent Carved-In-Stone 7-Dot Elemental Braille Visor Inlay right on the overhanging cave brow!
	var lintel_plaque := MeshInstance3D.new()
	var lpm := PlaneMesh.new()
	lpm.size = Vector2(1.42, 0.56)
	lintel_plaque.mesh = lpm
	lintel_plaque.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lintel_plaque.position = Vector3(0.0, 2.16, 0.35)
	var ltex := RegiBrailleVault2D.build_lintel_visor_texture(vault.get_visor_dots(), accent, sec, stone_tint, opened, caught)
	var lpmat := StandardMaterial3D.new()
	lpmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lpmat.albedo_texture = ltex
	lpmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lpmat.emission_enabled = true
	lpmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	lpmat.emission_texture = ltex
	lpmat.emission = Color.WHITE
	lpmat.emission_energy_multiplier = 1.48 if opened else 1.18
	lintel_plaque.material_override = lpmat
	root.add_child(lintel_plaque)

	# 6. Glowing Open Elemental Cavern Passage (recessed inside the shadowed cave mouth, cleanly in front of back rock!)
	var open_portal := MeshInstance3D.new()
	open_portal.name = "VaultOpenPortal"
	var opm := PlaneMesh.new()
	opm.size = Vector2(1.48, 1.76)
	open_portal.mesh = opm
	open_portal.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	open_portal.position = Vector3(0.0, 0.96, -0.52)
	var vtex := _make_shrine_portal_vortex_tex(Color("#FFD868") if caught else accent, sec, caught)
	var opmat := StandardMaterial3D.new()
	opmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	opmat.albedo_texture = vtex
	opmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	opmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	opmat.emission_enabled = true
	opmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	opmat.emission_texture = vtex
	opmat.emission = Color.WHITE
	opmat.emission_energy_multiplier = 0.85 if caught else 1.55
	open_portal.material_override = opmat
	open_portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	open_portal.visible = opened
	root.add_child(open_portal)

	# 7. Recessed Carved Braille Stone Seal Slab inside the dark cave mouth (slides into cavern floor when unsealed!)
	var seal_root := Node3D.new()
	seal_root.name = "VaultSealSlab"
	seal_root.visible = not opened
	root.add_child(seal_root)
	HD2DEnvironment.add_box(seal_root, Vector3(1.52, 1.82, 0.24), Vector3(0.0, 0.96, -0.34), monolith_mat, true)
	var door_band := MeshInstance3D.new()
	var dbm := PlaneMesh.new()
	dbm.size = Vector2(1.26, 0.62)
	door_band.mesh = dbm
	door_band.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	door_band.position = Vector3(0.0, 1.06, -0.20)
	var dbtex := RegiBrailleVault2D.build_door_seal_texture(accent, sec, stone_tint)
	var dbmat := StandardMaterial3D.new()
	dbmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	dbmat.albedo_texture = dbtex
	dbmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dbmat.emission_enabled = true
	dbmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	dbmat.emission_texture = dbtex
	dbmat.emission = Color.WHITE
	dbmat.emission_energy_multiplier = 1.32
	door_band.material_override = dbmat
	seal_root.add_child(door_band)

	# 8. Natural Cliffside Environmental Blending Dressing: Boulders, Hanging Vines, Ferns, Wildflowers & Crystals!
	_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_a.png", Vector3(-1.62, 0.36, 0.36), 0.78, b_tint, false)
	_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_b.png", Vector3(1.60, 0.32, 0.32), 0.70, b_tint, true)
	_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_b.png", Vector3(-1.98, 0.24, -0.04), 0.54, b_tint.darkened(0.08), false)
	_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_a.png", Vector3(1.96, 0.24, -0.06), 0.54, b_tint.darkened(0.08), true)

	# Half-buried weathered Braille marker stone leaning beside the cave mouth
	var tab_path := "res://assets/tiles/legendary_domains/prop_braille_tablet.png"
	if ResourceLoader.exists(tab_path):
		var tab_tex := ResourceLoader.load(tab_path) as Texture2D
		if tab_tex != null:
			var tsp := Sprite3D.new()
			tsp.texture = tab_tex
			tsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			tsp.shaded = true
			tsp.transparent = true
			tsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			tsp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			tsp.pixel_size = 0.72 / maxf(1.0, float(tab_tex.get_height()))
			tsp.position = Vector3(-1.18, 0.40, 0.48)
			tsp.modulate = (bp["rock_tint"] as Color).lerp(Color.WHITE, 0.36)
			root.add_child(tsp)

	# Creeping cliff roots & hanging vines draping across the cave mouth brow!
	if bool(bp["vines"]):
		var vt: Color = bp["vine_tint"] as Color
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_cliff_roots_vines.png", Vector3(-1.08, 1.98, 0.36), 0.96, vt, false)
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_cliff_roots_vines.png", Vector3(1.06, 2.02, 0.36), 0.90, vt, true)
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_cliff_roots_vines.png", Vector3(0.0, 2.44, 0.28), 0.62, vt, false)

	# Lush prehistoric ferns sprouting around the cave entrance & hillside top
	if bool(bp["ferns"]):
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_triassic_fern.png", Vector3(-1.88, 0.36, 0.56), 0.74, Color("#8CC278"), false)
		_add_vault_deco_sprite(root, "res://assets/props/mesozoic_fern.png", Vector3(1.82, 0.34, 0.54), 0.70, Color("#86BC72"), true)
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_triassic_fern.png", Vector3(0.84, 2.74, -0.32), 0.56, Color("#84BC6E"), true)
		_add_vault_deco_sprite(root, "res://assets/props/mesozoic_fern.png", Vector3(-0.92, 2.70, -0.44), 0.52, Color("#80B66A"), false)

	# Wildflower meadow tufts for Route 1, Fernhollow, and Port Nautilus
	if bool(bp["flowers"]):
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_wildflower_cluster.png", Vector3(-1.32, 0.22, 0.68), 0.44, Color.WHITE, false)
		_add_vault_deco_sprite(root, "res://assets/props/hd2d_architecture/gate_wildflower_cluster.png", Vector3(1.28, 0.22, 0.66), 0.42, Color.WHITE, true)

	# Grounded elemental crystal outcrops glowing beside the rocky cave entrance
	if bool(bp["crystals"]):
		var ct: Color = bp["crystal_tint"] as Color
		_add_vault_deco_sprite(root, "res://assets/props/grounded_amber_crystal_cluster.png", Vector3(1.22, 0.34, 0.46), 0.68, ct, false)
		_add_vault_deco_sprite(root, "res://assets/props/grounded_amber_crystal_cluster.png", Vector3(-1.74, 0.26, 0.10), 0.52, ct.darkened(0.08), true)

	# 9. Warm/Elemental Light Spilling Out From Inside The Cave Mouth + Grounded Shadow
	var lt := OmniLight3D.new()
	lt.light_color = Color("#FFD868") if caught else (accent if opened else accent.darkened(0.18))
	lt.light_energy = 0.90 if caught else (2.15 if opened else 0.95)
	lt.omni_range = 5.4
	lt.position = Vector3(0.0, 1.25, 0.18)
	root.add_child(lt)
	_living_glow_lights.append({ "light": lt, "base_e": lt.light_energy, "phase": pos.x * 0.25 })
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(pos.x, pos.y + 0.014, pos.z + 0.02), Vector2(4.2, 3.1), 0.46)
	vault.link_3d_visuals(root, seal_root, open_portal, lt)
	return root


func _build_3d_battle_facility_entrance(fac: BattleFacilityEntrance) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DBattleFacility_" + fac.name
	var pos := _map_2d(fac.position)
	pos.y = _get_ground_surface_y(fac.position)
	root.position = pos

	var wall_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.32, 0.30, 0.36), Vector3(1.8, 1.5, 1.0), 0.86, true)
	var bronze_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", fac.accent_color.lerp(Color("#D4A44C"), 0.45), Vector3(1.0, 1.0, 1.0), 0.48, false, fac.accent_color, 0.45)

	HD2DEnvironment.add_box(root, Vector3(3.4, 0.18, 2.0), Vector3(0.0, 0.09, 0.0), wall_mat, true)
	HD2DEnvironment.add_box(root, Vector3(0.56, 2.65, 0.64), Vector3(-1.18, 1.40, -0.15), wall_mat, true)
	HD2DEnvironment.add_box(root, Vector3(0.56, 2.65, 0.64), Vector3(1.18, 1.40, -0.15), wall_mat, true)
	HD2DEnvironment.add_box(root, Vector3(3.15, 0.48, 0.78), Vector3(0.0, 2.82, -0.15), wall_mat, true)
	HD2DEnvironment.add_box(root, Vector3(2.70, 0.16, 0.84), Vector3(0.0, 3.10, -0.15), bronze_mat, false)

	var door := MeshInstance3D.new()
	var dpm := PlaneMesh.new()
	dpm.size = Vector2(1.70, 2.25)
	door.mesh = dpm
	door.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	door.position = Vector3(0.0, 1.32, -0.12)
	var dmat := StandardMaterial3D.new()
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = Color(fac.secondary_color.r, fac.secondary_color.g, fac.secondary_color.b, 0.48)
	dmat.emission_enabled = true
	dmat.emission = fac.secondary_color
	dmat.emission_energy_multiplier = 1.65
	door.material_override = dmat
	root.add_child(door)

	root.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(-1.68, 0.0, 0.55), 0.78, true))
	root.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(1.68, 0.0, 0.55), 0.78, true))
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(pos.x, pos.y + 0.015, pos.z + 0.1), Vector2(3.8, 2.4), 0.52)
	return root


func _build_3d_fuse_crucible_station(st: FuseCrucibleStation) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DFuseCrucible_" + st.name
	var pos := _map_2d(st.position)
	pos.y = _get_ground_surface_y(st.position)
	root.position = pos

	var base_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.28, 0.30, 0.38), Vector3(1.6, 1.6, 1.0), 0.82, true)
	var brass_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#C8963E"), Vector3(1.0, 1.0, 1.0), 0.42, false)
	brass_mat.metallic = 0.52

	# Sculpted circular Paleo-Tech Crucible Pedestal + Astrolabe Halo Ring
	for tier: Array in [[1.18, 0.18, 0.09, base_mat], [0.84, 0.72, 0.48, base_mat], [0.92, 0.10, 0.88, brass_mat]]:
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(tier[0])
		cm.bottom_radius = float(tier[0]) + 0.08
		cm.height = float(tier[1])
		cm.radial_segments = 12
		c.mesh = cm
		c.position = Vector3(0.0, float(tier[2]), 0.0)
		c.material_override = tier[3] as Material
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(c)

	var ring := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.56
	rtm.outer_radius = 0.63
	rtm.rings = 24
	rtm.ring_segments = 8
	ring.mesh = rtm
	ring.position = Vector3(0.0, 1.54, 0.0)
	ring.rotation_degrees = Vector3(24.0, 0.0, 16.0)
	ring.material_override = brass_mat
	root.add_child(ring)

	var core := MeshInstance3D.new()
	var om := CylinderMesh.new()
	om.top_radius = 0.02
	om.bottom_radius = 0.24
	om.height = 0.46
	om.radial_segments = 6
	core.mesh = om
	core.position = Vector3(0.0, 1.56, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = st.secondary_color
	cmat.emission_enabled = true
	cmat.emission = st.secondary_color
	cmat.emission_energy_multiplier = 1.35
	core.material_override = cmat
	root.add_child(core)
	_living_bobbing_props.append({ "node": core, "base_y": 1.56, "bob_amp": 0.10, "roll_amp": 0.32, "pitch_amp": 0.22, "speed": 2.4, "phase": 0.6 })

	var lt := OmniLight3D.new()
	lt.light_color = st.secondary_color.lerp(st.accent_color, 0.4)
	lt.light_energy = 1.55
	lt.omni_range = 4.8
	lt.position = Vector3(0.0, 1.65, 0.45)
	root.add_child(lt)
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(pos.x, pos.y + 0.015, pos.z), Vector2(2.6, 2.0), 0.48)
	return root


func _build_3d_legendary_fossil_encounter(lfe: LegendaryFossilEncounter) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DLegendaryFossil_" + lfe.name
	var pos := _map_2d(lfe.position)
	pos.y = _get_ground_surface_y(lfe.position)
	root.position = pos
	root.visible = lfe.visible

	var dais_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.34, 0.30, 0.28), Vector3(1.5, 1.5, 1.0), 0.88, true)
	HD2DEnvironment.add_box(root, Vector3(2.2, 0.22, 1.6), Vector3(0.0, 0.11, 0.0), dais_mat, true)
	root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(-0.78, 0.16, -0.32), 0.62, true))
	root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(0.78, 0.16, -0.32), 0.62, true))

	var sp_id := lfe.species_id if not lfe.species_id.is_empty() else lfe.fossil_id
	var sp3 := Sprite3D.new()
	sp3.texture = lfe.boss_texture if lfe.boss_texture != null else BW2SpriteAtlas.get_species_texture(sp_id)
	sp3.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp3.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp3.shaded = true
	sp3.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if sp3.texture != null:
		var th := maxf(1.0, float(sp3.texture.get_height()))
		sp3.pixel_size = 2.0 / th
		sp3.offset = Vector2(0.0, th * 0.48)
	sp3.position = Vector3(0.0, 0.35, 0.0)
	root.add_child(sp3)
	_living_bobbing_props.append({ "node": sp3, "base_y": 0.35, "bob_amp": 0.10, "roll_amp": 0.0, "pitch_amp": 0.0, "speed": 2.2, "phase": 0.2 })

	var lt := OmniLight3D.new()
	lt.light_color = lfe.primary_color
	lt.light_energy = 1.9
	lt.omni_range = 5.2
	lt.position = Vector3(0.0, 1.55, 0.65)
	root.add_child(lt)
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.23, 0.0), Vector2(1.9, 1.3), 0.50)
	_synced_visibility_props.append({ "node2d": lfe, "node3d": root })
	return root


func _build_3d_amber_hollow(ah: AmberHollow) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DAmberHollow_" + ah.name
	var pos := _map_2d(ah.position)
	pos.y = _get_ground_surface_y(ah.position)
	root.position = pos

	var rock_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.32, 0.36, 0.28), Vector3(1.5, 1.5, 1.0), 0.92, true)
	HD2DEnvironment.add_box(root, Vector3(0.45, 1.65, 0.55), Vector3(-0.68, 0.82, 0.0), rock_mat, true)
	HD2DEnvironment.add_box(root, Vector3(0.45, 1.65, 0.55), Vector3(0.68, 0.82, 0.0), rock_mat, true)
	HD2DEnvironment.add_box(root, Vector3(1.95, 0.42, 0.65), Vector3(0.0, 1.72, 0.0), rock_mat, true)
	root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(0.0, 0.05, 0.08), 0.68, true))

	var lt := OmniLight3D.new()
	lt.light_color = Color("#FFBE3B")
	lt.light_energy = 1.45
	lt.omni_range = 4.2
	lt.position = Vector3(0.0, 0.95, 0.45)
	root.add_child(lt)
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(pos.x, pos.y + 0.015, pos.z), Vector2(2.1, 1.4), 0.45)
	return root


func _build_3d_conduit_grapple_anchor(anchor: ConduitGrappleAnchor) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DGrappleAnchor_" + anchor.name
	var pos := _map_2d(anchor.position)
	pos.y = _get_ground_surface_y(anchor.position)
	root.position = pos

	var stone_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.28, 0.30, 0.38), Vector3(1.2, 1.2, 1.0), 0.84, true)
	var bronze_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#B98438"), Vector3(1.0, 1.0, 1.0), 0.46, false)
	bronze_mat.metallic = 0.55

	# Sculpted octagonal basalt plinth + tapered carved obelisk + bronze collar + glowing crystal tip
	var base := MeshInstance3D.new()
	var bcm := CylinderMesh.new()
	bcm.top_radius = 0.34
	bcm.bottom_radius = 0.42
	bcm.height = 0.24
	bcm.radial_segments = 8
	base.mesh = bcm
	base.position = Vector3(0.0, 0.12, 0.0)
	base.material_override = stone_mat
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(base)

	var shaft := MeshInstance3D.new()
	var scm := CylinderMesh.new()
	scm.top_radius = 0.16
	scm.bottom_radius = 0.24
	scm.height = 0.92
	scm.radial_segments = 8
	shaft.mesh = scm
	shaft.position = Vector3(0.0, 0.68, 0.0)
	shaft.material_override = stone_mat
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(shaft)

	var collar := MeshInstance3D.new()
	var ktm := TorusMesh.new()
	ktm.inner_radius = 0.17
	ktm.outer_radius = 0.24
	ktm.rings = 16
	ktm.ring_segments = 6
	collar.mesh = ktm
	collar.position = Vector3(0.0, 1.12, 0.0)
	collar.material_override = bronze_mat
	root.add_child(collar)

	var crystal := MeshInstance3D.new()
	var crm := CylinderMesh.new()
	crm.top_radius = 0.01
	crm.bottom_radius = 0.14
	crm.height = 0.34
	crm.radial_segments = 6
	crystal.mesh = crm
	crystal.position = Vector3(0.0, 1.38, 0.0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color("#5CE6FF")
	cmat.emission_enabled = true
	cmat.emission = Color("#3ED4FF")
	cmat.emission_energy_multiplier = 1.25
	crystal.material_override = cmat
	root.add_child(crystal)
	_living_bobbing_props.append({ "node": crystal, "base_y": 1.38, "bob_amp": 0.06, "roll_amp": 0.0, "pitch_amp": 0.0, "speed": 2.8, "phase": pos.x * 0.4 })

	var lt := OmniLight3D.new()
	lt.light_color = Color("#4CE4FF")
	lt.light_energy = 1.05
	lt.omni_range = 3.4
	lt.position = Vector3(0.0, 1.48, 0.0)
	root.add_child(lt)
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(pos.x, pos.y + 0.015, pos.z), Vector2(1.05, 0.85), 0.44)
	return root


func _build_3d_thermal_liquid_zone(tz: ThermalLiquidZone) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DThermalLiquid_" + tz.name
	var pos := _map_2d(tz.position)
	root.position = pos
	var sz_m := Vector2(maxf(1.5, tz.zone_size.x * PX_TO_M), maxf(1.5, tz.zone_size.y * PX_TO_M))
	var is_lava := tz.liquid_type == "lava"

	var rim_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color(0.28, 0.21, 0.20) if is_lava else Color(0.44, 0.48, 0.42), Vector3(0.6, 0.6, 1.0), 0.92, true)
	HD2DEnvironment.add_box(root, Vector3(sz_m.x + 0.35, 0.04, sz_m.y + 0.35), Vector3(0.0, 0.012, 0.0), rim_mat, false)

	var surf := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = sz_m
	surf.mesh = pm
	surf.position = Vector3(0.0, 0.042, 0.0)
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.24
	if is_lava:
		var lava_tex := HD2DEnvironment.load_pixel_tex("res://assets/tiles/legendary_shrines/magma_lake_seamless.png")
		if lava_tex == null:
			lava_tex = HD2DEnvironment.load_pixel_tex("res://assets/tiles/bw2/lava_fissure_hd2d.png")
		mat.albedo_color = Color(1.0, 0.88, 0.76) if lava_tex != null else Color("#E85A1C")
		mat.emission_enabled = true
		mat.emission = Color("#FF7224")
		mat.emission_energy_multiplier = 1.35 if lava_tex != null else 1.65
		if lava_tex != null:
			mat.albedo_texture = lava_tex
			mat.emission_texture = lava_tex
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.42, 0.42, 0.42)
	else:
		var water_tex := HD2DEnvironment.load_pixel_tex("res://assets/tiles/bw2/bw2_water_pond.png")
		mat.albedo_color = Color(0.76, 0.96, 1.0) if water_tex != null else Color("#248AA8")
		mat.emission_enabled = true
		mat.emission = Color("#3CC4E4")
		mat.emission_energy_multiplier = 0.22
		if water_tex != null:
			mat.albedo_texture = water_tex
			mat.uv1_triplanar = true
			mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	surf.material_override = mat
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(surf)

	if is_lava:
		var lt := OmniLight3D.new()
		lt.light_color = Color("#FF6E24")
		lt.light_energy = 1.45
		lt.omni_range = maxf(sz_m.x, sz_m.y) * 0.9 + 2.5
		lt.position = Vector3(0.0, 1.1, 0.0)
		root.add_child(lt)
	return root


func _build_3d_progression_gate(gate: ProgressionGate) -> Node3D:
	var root := Node3D.new()
	root.name = "HD2DProgressionGate_" + gate.name
	var pos := _map_2d(gate.position)
	pos.y = _get_ground_surface_y(gate.position)
	root.position = pos
	root.visible = gate.visible

	var col := gate.get_node_or_null("CollisionShape2D") as CollisionShape2D
	var w_px := 64.0
	if col != null and col.shape is RectangleShape2D:
		w_px = (col.shape as RectangleShape2D).size.x
	var w_m := maxf(2.0, w_px * PX_TO_M)
	var stone_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.42, 0.38, 0.44), Vector3(1.2, 1.8, 1.0), 0.84, true)
	var bronze_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#B6863E"), Vector3(1.0, 1.0, 1.0), 0.42, true)
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color("#FFD468")
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color("#FF9E2C")
	crystal_mat.emission_energy_multiplier = 0.95
	crystal_mat.roughness = 0.22

	for side_x: float in [-w_m * 0.5, w_m * 0.5]:
		HD2DEnvironment.add_box(root, Vector3(0.56, 0.22, 0.56), Vector3(side_x, 0.11, 0.0), stone_mat, true)
		HD2DEnvironment.add_box(root, Vector3(0.42, 1.65, 0.42), Vector3(side_x, 1.04, 0.0), stone_mat, true)
		HD2DEnvironment.add_box(root, Vector3(0.52, 0.14, 0.52), Vector3(side_x, 1.92, 0.0), bronze_mat, true)
		var gem := HD2DEnvironment.add_box(root, Vector3(0.24, 0.24, 0.24), Vector3(side_x, 2.16, 0.0), crystal_mat, false)
		gem.rotation_degrees = Vector3(0.0, 45.0, 45.0)

	# Sleek dual-rail amber energy bars + faint translucent shimmer + central Accord Lock Emblem!
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color("#FFCC66")
	rail_mat.emission_enabled = true
	rail_mat.emission = Color("#FF9428")
	rail_mat.emission_energy_multiplier = 0.82
	rail_mat.roughness = 0.20
	for rail_y: float in [0.54, 1.18]:
		HD2DEnvironment.add_box(root, Vector3(w_m - 0.36, 0.085, 0.085), Vector3(0.0, rail_y, 0.0), rail_mat, false)

	var veil := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(w_m - 0.42, 0.56, 0.04)
	veil.mesh = vm
	veil.position = Vector3(0.0, 0.86, 0.0)
	var vmat := StandardMaterial3D.new()
	vmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vmat.albedo_color = Color(1.0, 0.68, 0.22, 0.18)
	vmat.emission_enabled = true
	vmat.emission = Color("#FF9428")
	vmat.emission_energy_multiplier = 0.42
	veil.material_override = vmat
	root.add_child(veil)

	var lock_ring := HD2DEnvironment.add_box(root, Vector3(0.42, 0.42, 0.14), Vector3(0.0, 0.86, 0.0), bronze_mat, true)
	lock_ring.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	var lock_core := HD2DEnvironment.add_box(root, Vector3(0.22, 0.22, 0.18), Vector3(0.0, 0.86, 0.0), crystal_mat, false)
	lock_core.rotation_degrees = Vector3(0.0, 0.0, 45.0)
	_synced_visibility_props.append({ "node2d": gate, "node3d": root })
	return root


func _add_plaza_ammonite_medallion(center_pos: Vector3, size_m: float = 4.6) -> void:
	var mosaic := MeshInstance3D.new()
	var mpm := PlaneMesh.new()
	mpm.size = Vector2(size_m, size_m)
	mosaic.mesh = mpm
	mosaic.position = Vector3(center_pos.x, 0.072, center_pos.z)
	mosaic.material_override = HD2DEnvironment.make_ammonite_plaza_mosaic_mat()
	mosaic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mosaic)


func _build_extended_biome_hd2d_setpieces() -> void:
	## Rich, biome-authentic HD-2D plaza focal landmarks, architectural ruins, braziers, lanterns,
	## benches, flowerbeds, crystal spires, crates, mossy stones & volumetric godrays for EVERY
	## town, route, summit & Fusion Archipelago zone — bringing the entire region up to flagship polish!
	if zone_ref == null:
		return
	var cx := float(zone_ref.map_tiles_w) * 0.5
	var cz := float(zone_ref.map_tiles_h) * 0.5
	match zone_ref.zone_id:
		"bogstilt":
			# Pacifidlog-Style Flooded Cypress Bayou Stilt-Water Village (52x36) —
			# Carved Bayou Ring Deck + Tall Ornate Marsh Lantern Shrine + Cypress Pilings & Firefly Glow!
			var hub_c := Vector3(26.0, 0.21, 18.0)
			_add_pixel_floor_mosaic(hub_c + Vector3(0.0, 0.015, 0.0), 4.2, "bayou_ring")
			add_child(HD2DEnvironment.build_carved_stone_lantern(hub_c, 1.42, true))
			add_child(HD2DEnvironment.build_3d_fern_or_tree(hub_c + Vector3(-1.35, 0.0, -0.55), false, 0.92))
			add_child(HD2DEnvironment.build_3d_fern_or_tree(hub_c + Vector3(1.35, 0.0, -0.55), false, 0.92))
			var bog_lt := OmniLight3D.new()
			bog_lt.light_color = Color("#D8FF72")
			bog_lt.light_energy = 1.9
			bog_lt.omni_range = 8.4
			bog_lt.position = hub_c + Vector3(0.0, 2.3, 0.0)
			add_child(bog_lt)
			_living_glow_lights.append({ "light": bog_lt, "base_e": 1.9, "phase": 0.62 })
			for lp in [Vector3(21.4, 0.21, 16.4), Vector3(30.6, 0.21, 16.4), Vector3(21.4, 0.21, 22.6), Vector3(30.6, 0.21, 22.6)]:
				add_child(HD2DEnvironment.build_carved_stone_lantern(lp, 0.92, false))
			var pil_i := 0
			for pil_p in [
				Vector3(14.0, 0.0, 15.2), Vector3(21.0, 0.0, 15.8), Vector3(31.2, 0.0, 15.8),
				Vector3(38.0, 0.0, 18.0), Vector3(14.0, 0.0, 20.8), Vector3(21.0, 0.0, 23.2),
				Vector3(31.2, 0.0, 23.2), Vector3(24.0, 0.0, 28.0), Vector3(32.0, 0.0, 28.0),
			]:
				add_child(_build_3d_pier_piling(pil_p, 0.19, float(pil_i) * 0.6))
				pil_i += 1
			for bp in [[Vector3(22.8, 0.21, 21.8), 90.0]]:
				add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))
			for cr in [[Vector3(29.8, 0.21, 22.2), 12.0]]:
				add_child(HD2DEnvironment.build_3d_supply_crates(cr[0] as Vector3, float(cr[1])))
			for sh_p in [Vector3(26.0, 6.2, 18.8), Vector3(19.5, 5.8, 22.0)]:
				var sh := HD2DEnvironment.build_volumetric_light_shaft(sh_p, 2.8, 7.2, Vector3(14.0, -22.0, -24.0), Color("#E8FFB8"), 0.11)
				add_child(sh)
				_volumetric_godrays.append(sh)

		"ashcradle":
			# Crescent Magma-Moat Volcanic Forge Town (50x36) —
			# Cracked Obsidian Magma Forge Hearth Mosaic + Sculpted Iron Anvil + Jagged Basalt Moat Rim Rocks!
			var obs_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#262228"), Vector3(1.8, 1.2, 1.0), 0.72, true)
			var iron_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#56525C"), Vector3(1.4, 1.0, 1.0), 0.42, true)
			var forge_c := Vector3(25.0, 0.06, 17.6)
			_add_pixel_floor_mosaic(forge_c + Vector3(0.0, 0.014, 0.0), 4.6, "forge_hearth")
			# Sculpted Blacksmith Anvil atop dark octagonal obsidian forge plinth + rising forge embers!
			_add_pixel_cylinder(forge_c + Vector3(0.0, 0.24, 0.0), 1.05, 1.25, 0.48, obs_m, 8)
			HD2DEnvironment.add_box(self, Vector3(1.05, 0.56, 0.76), forge_c + Vector3(0.0, 0.76, 0.0), obs_m, true)
			HD2DEnvironment.add_box(self, Vector3(1.92, 0.40, 0.76), forge_c + Vector3(0.0, 1.18, 0.0), iron_m, true)
			HD2DEnvironment.add_box(self, Vector3(0.64, 0.24, 0.48), forge_c + Vector3(-1.12, 1.24, 0.0), iron_m, true)
			add_child(HD2DEnvironment.build_chimney_smoke_gpu(forge_c + Vector3(0.0, 1.45, 0.0), 1.05, false))
			var forge_lt := OmniLight3D.new()
			forge_lt.light_color = Color("#FF7A28")
			forge_lt.light_energy = 2.4
			forge_lt.omni_range = 9.2
			forge_lt.position = forge_c + Vector3(0.0, 1.8, 0.0)
			add_child(forge_lt)
			_living_glow_lights.append({ "light": forge_lt, "base_e": 2.4, "phase": 0.18 })
			# Roaring forge braziers framing the central Forge Island & all 3 magma-moat bridgeheads!
			for bpos in [
				Vector3(21.4, 0.06, 15.0), Vector3(28.6, 0.06, 15.0),
				Vector3(21.4, 0.06, 20.6), Vector3(28.6, 0.06, 20.6),
				Vector3(22.6, 0.06, 23.6), Vector3(27.4, 0.06, 23.6),
			]:
				add_child(HD2DEnvironment.build_3d_stone_brazier(bpos, 1.0, true))
			# Jagged volcanic basalt rock clusters softening the magma moat corners & edges!
			for mr_p in [
				Vector3(15.2, 0.0, 11.4), Vector3(17.8, 0.0, 11.4), Vector3(32.2, 0.0, 11.4), Vector3(34.8, 0.0, 11.4),
				Vector3(15.2, 0.0, 26.4), Vector3(34.8, 0.0, 26.4), Vector3(18.2, 0.0, 23.8), Vector3(31.8, 0.0, 23.8),
			]:
				add_child(HD2DEnvironment.build_hex_basalt_cluster(mr_p, 0.74, true))
			for bp in [[Vector3(20.2, 0.06, 17.4), 90.0], [Vector3(30.6, 0.06, 19.6), -90.0]]:
				add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))
			for hbp in [Vector3(7.2, 0.0, 9.6), Vector3(43.2, 0.0, 8.8), Vector3(7.4, 0.0, 29.8), Vector3(43.4, 0.0, 29.8)]:
				add_child(HD2DEnvironment.build_hex_basalt_cluster(hbp, 0.96, true))
			for acp in [Vector3(19.6, 0.0, 13.4), Vector3(30.4, 0.0, 13.4)]:
				add_child(HD2DEnvironment.build_amber_crystal_cluster(acp, 0.88, true))
			# Lavaridge-Style Steaming Outdoor Geothermal Hot-Spring Bath on NW Terrace behind HotSpringMedBay!
			var bath_c := Vector3(8.4, 0.0, 11.4)
			var bath_rim := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#6A6058"), Vector3(2.0, 1.2, 1.0), 0.88, true)
			var bath_wood := HD2DEnvironment.make_interior_wood_mat(Color("#7C5630"), Vector3(2.0, 1.0, 1.0))
			_add_pixel_cylinder(bath_c + Vector3(0.0, 0.16, 0.0), 2.55, 2.75, 0.32, bath_rim, 14)
			HD2DEnvironment.build_water_plane(self, Vector2(4.2, 3.6), bath_c + Vector3(0.0, 0.24, 0.0), Vector2(3.0, 3.0))
			HD2DEnvironment.add_box(self, Vector3(5.2, 1.05, 0.14), bath_c + Vector3(0.0, 0.52, -2.15), bath_wood, true)
			add_child(HD2DEnvironment.build_chimney_smoke_gpu(bath_c + Vector3(-0.6, 0.45, 0.0), 1.05, true))
			add_child(HD2DEnvironment.build_chimney_smoke_gpu(bath_c + Vector3(0.8, 0.45, 0.2), 0.95, true))
			add_child(HD2DEnvironment.build_carved_stone_lantern(bath_c + Vector3(2.4, 0.0, 1.4), 0.88, false))
			# Warm molten bounce light over Kilnwick's basalt plaza so night stonework glows softly from surrounding magma!
			HD2DEnvironment.add_omni_glow(self, Vector3(25.0, 4.2, 18.0), Color("#FF7430"), 1.35, 18.0)
			var ash_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(24.0, 6.4, 17.6), 3.4, 8.2, Vector3(14.0, -22.0, -24.0), Color("#FF9C4A"), 0.16)
			add_child(ash_sh)
			_volumetric_godrays.append(ash_sh)

		"frosthearth":
			# Nordic Frozen-Lake & Circular Bonfire-Ring Village (52x36) —
			# Handcrafted Pixel-Art Alpine Bonfire Hearth (ZERO glowing yellow cube!) + Glacial Crystal Lake Rim!
			var bon_c := Vector3(27.0, 0.06, 19.5)
			_add_pixel_floor_mosaic(bon_c + Vector3(0.0, 0.014, 0.0), 4.0, "hearth_ring")
			_build_pixel_bonfire_hearth(bon_c)
			for bp in [
				[Vector3(24.0, 0.06, 17.2), 45.0], [Vector3(30.0, 0.06, 17.2), -45.0],
				[Vector3(24.0, 0.06, 21.8), 135.0], [Vector3(30.0, 0.06, 21.8), -135.0],
			]:
				add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))
			for bpos in [Vector3(22.8, 0.06, 15.2), Vector3(31.2, 0.06, 15.2), Vector3(34.8, 0.06, 12.0), Vector3(40.6, 0.06, 12.0)]:
				add_child(HD2DEnvironment.build_3d_stone_brazier(bpos, 0.98, true))
			for tp in [
				Vector3(4.8, 0.0, 15.6), Vector3(19.8, 0.0, 4.6), Vector3(21.6, 0.0, 12.8),
				Vector3(46.2, 0.0, 10.8), Vector3(8.2, 0.0, 29.8), Vector3(45.6, 0.0, 30.8),
			]:
				_spawn_tracked_tree("triassic_pine", tp, 0.98, 740 + int(tp.x), Color(0.76, 0.90, 1.00))
			for icp in [Vector3(16.8, 0.0, 13.8), Vector3(20.6, 0.0, 9.6), Vector3(34.6, 0.0, 10.2), Vector3(41.8, 0.0, 10.2)]:
				add_child(HD2DEnvironment.build_amber_crystal_cluster(icp, 0.90, false))
				var il := OmniLight3D.new()
				il.light_color = Color("#7CE4FF")
				il.light_energy = 1.15
				il.omni_range = 4.8
				il.position = icp + Vector3(0.0, 1.2, 0.0)
				add_child(il)
			# Anistar-Style Crystalline Amber Sundial Monument on the Whitecap Village Glacial Lake Shore (21.8, 12.2)!
			var sd_c := Vector3(21.8, 0.0, 12.2)
			var sd_stone := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#B8D4E8"), Vector3(2.0, 1.0, 1.0), 0.62, true)
			var sd_prism := StandardMaterial3D.new()
			sd_prism.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sd_prism.albedo_color = Color("#FF9ED8")
			sd_prism.emission_enabled = true
			sd_prism.emission = Color("#D872FF")
			sd_prism.emission_energy_multiplier = 1.55
			sd_prism.roughness = 0.18
			_add_pixel_cylinder(sd_c + Vector3(0.0, 0.18, 0.0), 1.45, 1.72, 0.36, sd_stone, 12)
			var sd_gnomon := _add_pixel_cylinder(sd_c + Vector3(0.0, 1.75, 0.0), 0.14, 0.72, 2.85, sd_prism, 6)
			sd_gnomon.rotation_degrees = Vector3(18.0, 22.0, 0.0)
			var sd_ring := _add_pixel_cylinder(sd_c + Vector3(0.0, 1.35, 0.0), 0.96, 0.96, 0.12, sd_prism, 12)
			sd_ring.rotation_degrees = Vector3(68.0, 22.0, 0.0)
			var sd_lt := OmniLight3D.new()
			sd_lt.light_color = Color("#E696FF")
			sd_lt.light_energy = 1.85
			sd_lt.omni_range = 7.2
			sd_lt.position = sd_c + Vector3(0.0, 2.1, 0.0)
			add_child(sd_lt)
			_living_glow_lights.append({ "light": sd_lt, "base_e": 1.85, "phase": 0.55 })
			var frost_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(27.0, 6.6, 19.2), 3.2, 7.6, Vector3(12.0, -24.0, -24.0), Color("#D8F4FF"), 0.11)
			add_child(frost_sh)
			_volumetric_godrays.append(frost_sh)

		"geyserwind_hall":
			# Grand Imperial 8-Column Processional Colonnade & Twin Steaming Turquoise Geyser Lagoons (48x34)!
			# 1. Handcrafted Circular Pixel-Art Accord Star Compass Stone Mosaic (NO flat black diamond!)
			_add_pixel_floor_mosaic(Vector3(24.0, 0.074, 20.0), 4.8, "accord_compass")
			# 2. Eight Towering Fluted Imperial Temple Columns lining the Grand Processional Avenue!
			for col_z: float in [12.5, 16.5, 23.5, 27.5]:
				for col_x: float in [20.2, 27.8]:
					var cpos := Vector3(col_x, 0.0, col_z)
					add_child(HD2DEnvironment.build_ruined_column(cpos, 3.15, false))
					HD2DEnvironment.add_ground_shadow_decal(self, Vector3(col_x, 0.016, col_z), Vector2(1.7, 1.3), 0.50)
			# 3. Six Roaring Ceremonial Bronze Braziers lining the avenue & causeways!
			for bpos in [
				Vector3(21.0, 0.06, 11.2), Vector3(27.0, 0.06, 11.2),
				Vector3(20.6, 0.06, 18.2), Vector3(27.4, 0.06, 18.2),
				Vector3(20.6, 0.06, 22.0), Vector3(27.4, 0.06, 22.0),
			]:
				add_child(HD2DEnvironment.build_3d_stone_brazier(bpos, 1.05, true))
			# 4. Steaming Basalt Geyser Vents erupting directly out of all 4 Turquoise Geyser Lagoon basins!
			for vp in [Vector3(16.5, 0.0, 14.0), Vector3(31.5, 0.0, 14.0), Vector3(16.5, 0.0, 24.0), Vector3(31.5, 0.0, 24.0)]:
				add_child(HD2DEnvironment.build_hex_basalt_cluster(vp, 0.96, true))
				add_child(HD2DEnvironment.build_chimney_smoke_gpu(vp + Vector3(0.0, 0.72, 0.0), 1.32, true))
			var gw_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(24.0, 7.0, 19.6), 3.4, 8.2, Vector3(12.0, -22.0, -24.0), Color("#FFE4A4"), 0.13)
			add_child(gw_sh)
			_volumetric_godrays.append(gw_sh)

		"drakeperch":
			# Fortified Twin-Arena Cliff-Citadel (54x36) —
			# Colossal Fossil Ribcage Arch + Handcrafted Circular Pixel-Art Dragon-Crest Stone Mosaic (NO flat yellow X!)
			add_child(HD2DEnvironment.build_fossil_ribcage_arch(Vector3(27.0, 0.0, 11.6), 5.6, 4.35))
			add_child(HD2DEnvironment.build_3d_stone_steps(Vector3(27.0, 0.0, 14.8), 4.2, 4, 0.0))
			var bat_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color("#3C3842"), Vector3(2.4, 1.0, 1.0), 0.88, true)
			for wx_b in [18.6, 35.4]:
				HD2DEnvironment.add_box(self, Vector3(6.2, 0.88, 0.46), Vector3(wx_b, 0.44, 13.6), bat_m, true)
				for merl in [-2.4, -0.8, 0.8, 2.4]:
					HD2DEnvironment.add_box(self, Vector3(0.72, 0.36, 0.50), Vector3(wx_b + merl, 1.04, 13.6), bat_m, true)
			_add_pixel_floor_mosaic(Vector3(27.0, 0.074, 20.5), 4.8, "dragon_crest")
			for bpos in [
				Vector3(23.2, 0.06, 16.8), Vector3(30.8, 0.06, 16.8),
				Vector3(21.4, 0.06, 23.4), Vector3(32.6, 0.06, 23.4),
			]:
				add_child(HD2DEnvironment.build_3d_stone_brazier(bpos, 1.04, true))
			for cpos in [Vector3(20.0, 0.0, 15.8), Vector3(34.0, 0.0, 15.8)]:
				add_child(HD2DEnvironment.build_ruined_column(cpos, 2.75, true))
			# Blackthorn / Opelucid Twin Bronze Dragon-Crest Pillar Statues flanking the Sovereign Stairs!
			var drg_gold := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#D8A642"), Vector3(1.2, 1.2, 1.0), 0.38, true)
			for ds_x in [23.5, 30.5]:
				var ds_p := Vector3(ds_x, 0.0, 14.8)
				_add_pixel_cylinder(ds_p + Vector3(0.0, 0.25, 0.0), 0.72, 0.88, 0.50, bat_m, 8)
				_add_pixel_cylinder(ds_p + Vector3(0.0, 1.35, 0.0), 0.24, 0.48, 1.75, drg_gold, 6)
				HD2DEnvironment.add_box(self, Vector3(0.86, 0.28, 0.36), ds_p + Vector3(0.0, 2.18, 0.0), drg_gold, true)
				var ds_lt := OmniLight3D.new()
				ds_lt.light_color = Color("#FFAE38")
				ds_lt.light_energy = 1.4
				ds_lt.omni_range = 5.4
				ds_lt.position = ds_p + Vector3(0.0, 2.55, 0.0)
				add_child(ds_lt)
				_living_glow_lights.append({ "light": ds_lt, "base_e": 1.4, "phase": ds_x * 0.1 })
			for bp in [[Vector3(21.0, 0.06, 20.2), 90.0], [Vector3(33.0, 0.06, 20.2), -90.0]]:
				add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))
			for cr in [[Vector3(17.6, 0.0, 22.8), 14.0], [Vector3(36.4, 0.0, 22.8), -16.0]]:
				add_child(HD2DEnvironment.build_3d_supply_crates(cr[0] as Vector3, float(cr[1])))
			var dp_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(27.0, 6.8, 18.8), 3.2, 8.0, Vector3(12.0, -24.0, -24.0), Color("#FFE2A8"), 0.11)
			add_child(dp_sh)
			_volumetric_godrays.append(dp_sh)

		"epoch_citadel", "kpg_central_spire":
			_add_pixel_floor_mosaic(Vector3(cx, 0.074, cz + 1.0), 5.0, "accord_compass")
			for bpos in [
				Vector3(cx - 5.2, 0.0, cz - 5.4), Vector3(cx + 5.2, 0.0, cz - 5.4),
				Vector3(cx - 5.2, 0.0, cz + 4.4), Vector3(cx + 5.2, 0.0, cz + 4.4),
			]:
				add_child(HD2DEnvironment.build_3d_stone_brazier(bpos, 1.06, true))
			for cpos in [
				Vector3(cx - 7.6, 0.0, cz - 4.0), Vector3(cx + 7.6, 0.0, cz - 4.0),
				Vector3(cx - 7.6, 0.0, cz + 3.8), Vector3(cx + 7.6, 0.0, cz + 3.8),
			]:
				add_child(HD2DEnvironment.build_ruined_column(cpos, 2.95, true))
				HD2DEnvironment.add_ground_shadow_decal(self, Vector3(cpos.x, 0.016, cpos.z), Vector2(1.7, 1.25), 0.50)
			for acp in [Vector3(cx - 8.6, 0.0, cz + 0.2), Vector3(cx + 8.6, 0.0, cz + 0.2)]:
				add_child(HD2DEnvironment.build_amber_crystal_cluster(acp, 1.04, true))
			add_child(HD2DEnvironment.build_fossil_ribcage_arch(Vector3(cx, 0.0, 5.2), 5.4, 4.0))
			for sh_p in [Vector3(cx, 7.2, cz), Vector3(cx - 4.2, 6.6, cz - 2.4)]:
				var sh := HD2DEnvironment.build_volumetric_light_shaft(sh_p, 3.0, 8.2, Vector3(12.0, -22.0, -24.0), Color("#FFE2A0"), 0.12)
				add_child(sh)
				_volumetric_godrays.append(sh)

		"storm_glass_lattice":
			_add_pixel_floor_mosaic(Vector3(cx, 0.074, cz), 4.8, "storm_lattice")
			for spos in [
				Vector3(cx - 9.5, 0.0, cz - 6.0), Vector3(cx + 9.5, 0.0, cz - 6.0),
				Vector3(cx - 9.8, 0.0, cz + 6.5), Vector3(cx + 9.8, 0.0, cz + 6.5),
				Vector3(cx - 6.4, 0.0, cz + 1.0), Vector3(cx + 6.4, 0.0, cz + 1.0),
			]:
				add_child(HD2DEnvironment.build_amber_crystal_cluster(spos, 1.12, true))
				var sl := OmniLight3D.new()
				sl.light_color = Color("#58DCFF")
				sl.light_energy = 1.25
				sl.omni_range = 5.8
				sl.position = spos + Vector3(0.0, 1.5, 0.0)
				add_child(sl)
			for cpos in [Vector3(cx - 7.4, 0.0, cz - 3.6), Vector3(cx + 7.4, 0.0, cz - 3.6)]:
				add_child(HD2DEnvironment.build_ruined_column(cpos, 2.70, true))
			var sg_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(cx, 7.0, cz - 1.0), 3.0, 8.2, Vector3(12.0, -20.0, -24.0), Color("#8CEEFF"), 0.12)
			add_child(sg_sh)
			_volumetric_godrays.append(sg_sh)

		"apex_distortion_spire", "umbra_crypt":
			_add_pixel_floor_mosaic(Vector3(cx, 0.074, cz), 4.8, "void_rift")
			for dpos in [
				Vector3(cx - 9.6, 0.0, cz - 6.2), Vector3(cx + 9.6, 0.0, cz - 6.2),
				Vector3(cx - 10.0, 0.0, cz + 6.0), Vector3(cx + 10.0, 0.0, cz + 6.0),
			]:
				add_child(HD2DEnvironment.build_hex_basalt_cluster(dpos, 1.12, false))
				var vl := OmniLight3D.new()
				vl.light_color = Color("#B454FF")
				vl.light_energy = 1.55
				vl.omni_range = 7.0
				vl.position = dpos + Vector3(0.0, 2.0, 0.0)
				add_child(vl)
				_living_glow_lights.append({ "light": vl, "base_e": 1.55, "phase": dpos.x * 0.2 })
			for cpos in [Vector3(cx - 6.2, 0.0, cz - 3.8), Vector3(cx + 6.2, 0.0, cz - 3.8), Vector3(cx - 6.2, 0.0, cz + 3.8), Vector3(cx + 6.2, 0.0, cz + 3.8)]:
				add_child(HD2DEnvironment.build_ruined_column(cpos, 2.85, true))
			var vd_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(cx, 7.0, cz - 1.0), 3.0, 8.0, Vector3(12.0, -22.0, -22.0), Color("#C680FF"), 0.12)
			add_child(vd_sh)
			_volumetric_godrays.append(vd_sh)

		"caldera_flats", "caldera_arch":
			_add_pixel_floor_mosaic(Vector3(cx, 0.074, cz + 1.0), 4.8, "forge_hearth")
			for cpos in [
				Vector3(cx - 7.8, 0.0, cz - 4.8), Vector3(cx + 7.8, 0.0, cz - 4.8),
				Vector3(cx - 7.8, 0.0, cz + 4.8), Vector3(cx + 7.8, 0.0, cz + 4.8),
			]:
				add_child(HD2DEnvironment.build_3d_stone_brazier(cpos, 1.02, true))
			for hbp in [
				Vector3(cx - 9.8, 0.0, cz - 1.0), Vector3(cx + 9.8, 0.0, cz - 1.0),
				Vector3(cx - 6.4, 0.0, cz - 6.8), Vector3(cx + 6.4, 0.0, cz - 6.8),
			]:
				add_child(HD2DEnvironment.build_hex_basalt_cluster(hbp, 1.02, true))
				add_child(HD2DEnvironment.build_chimney_smoke_gpu(hbp + Vector3(0.0, 0.55, 0.0), 0.95, true))
			for acp in [Vector3(cx - 5.4, 0.0, cz + 3.6), Vector3(cx + 5.4, 0.0, cz + 3.6)]:
				add_child(HD2DEnvironment.build_amber_crystal_cluster(acp, 0.94, true))
			for rdi in range(6):
				add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(cx - 8.0 + float(rdi) * 3.2, 0.0, cz + 6.4 if rdi % 2 == 0 else cz - 5.8), 32 + rdi, 0.80, Color(0.46, 0.34, 0.28)))
			var cf_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(cx, 6.4, cz), 3.0, 7.6, Vector3(14.0, -24.0, -24.0), Color("#FFB86C"), 0.11)
			add_child(cf_sh)
			_volumetric_godrays.append(cf_sh)

		"glacier_vault":
			_add_pixel_floor_mosaic(Vector3(cx, 0.074, cz), 4.8, "glacial_star")
			for gpos in [
				Vector3(cx - 9.2, 0.0, cz - 5.6), Vector3(cx + 9.2, 0.0, cz - 5.6),
				Vector3(cx - 9.2, 0.0, cz + 5.6), Vector3(cx + 9.2, 0.0, cz + 5.6),
			]:
				add_child(HD2DEnvironment.build_hex_basalt_cluster(gpos, 0.96, false))
				var gl := OmniLight3D.new()
				gl.light_color = Color("#8EE6FF")
				gl.light_energy = 1.20
				gl.omni_range = 6.0
				gl.position = gpos + Vector3(0.0, 1.8, 0.0)
				add_child(gl)
			for icp in [Vector3(cx - 5.8, 0.0, cz - 2.6), Vector3(cx + 5.8, 0.0, cz - 2.6), Vector3(cx - 5.8, 0.0, cz + 3.6), Vector3(cx + 5.8, 0.0, cz + 3.6)]:
				add_child(HD2DEnvironment.build_amber_crystal_cluster(icp, 0.92, false))
			var gv_sh := HD2DEnvironment.build_volumetric_light_shaft(Vector3(cx, 6.8, cz - 1.0), 3.0, 7.8, Vector3(12.0, -22.0, -24.0), Color("#C2F0FF"), 0.11)
			add_child(gv_sh)
			_volumetric_godrays.append(gv_sh)

		"fernwood_canopy", "route_rest_canopy", "helix_atoll", "prism_shoreline", "splice_port", "route_rest_mirewatch":
			var is_coastal := zone_ref.zone_id in ["splice_port", "prism_shoreline", "helix_atoll"]
			var med_z := cz + (1.2 if zone_ref.zone_id == "splice_port" else 0.0)
			_add_pixel_floor_mosaic(Vector3(cx, 0.074, med_z), 4.6, "coral_compass" if is_coastal else "bayou_ring")
			if zone_ref.zone_id == "splice_port":
				# Sevii / Battle Resort Harbor Pier Pilings, Mooring Bollards, Shore Foam & Coastal Palms!
				for sp_z in [17.5, 20.5, 23.5]:
					add_child(_build_3d_pier_piling(Vector3(5.6, 0.0, sp_z), 0.19, sp_z * 0.4))
					add_child(_build_3d_mooring_bollard(Vector3(6.2, 0.21, sp_z), 0.92))
				add_child(HD2DEnvironment.build_shore_foam_strip(Vector3(5.2, 0.068, 22.0), 14.0, 0.56, 90.0, 0.8))
				for sp_palm in [Vector3(10.2, 0.0, 7.6), Vector3(39.6, 0.0, 7.6), Vector3(38.8, 0.0, 26.6), Vector3(29.6, 0.0, 27.4)]:
					_spawn_tracked_tree("cycad_palm", sp_palm, 1.12, 950 + int(sp_palm.x))
				for sp_lt in [Vector3(20.6, 0.06, 13.6), Vector3(29.4, 0.06, 13.6), Vector3(20.6, 0.06, 21.8), Vector3(29.4, 0.06, 21.8)]:
					add_child(HD2DEnvironment.build_carved_stone_lantern(sp_lt, 0.96, false))
			for flp in [
				Vector3(cx - 6.2, 0.0, cz - 4.2), Vector3(cx + 6.2, 0.0, cz - 4.2),
				Vector3(cx - 6.2, 0.0, cz + 4.4), Vector3(cx + 6.2, 0.0, cz + 4.4),
			]:
				add_child(HD2DEnvironment.build_flower_bed(flp, Vector2(2.1, 1.0)))
			for bp in [[Vector3(cx - 4.6, 0.06, cz + 2.8), 0.0], [Vector3(cx + 4.6, 0.06, cz + 2.8), 0.0]]:
				add_child(HD2DEnvironment.build_3d_park_bench(bp[0] as Vector3, float(bp[1])))
			for fpos in [
				Vector3(cx - 7.8, 0.0, cz - 5.6), Vector3(cx + 7.8, 0.0, cz - 5.6),
				Vector3(cx - 8.2, 0.0, cz + 2.4), Vector3(cx + 8.2, 0.0, cz + 2.4),
			]:
				add_child(HD2DEnvironment.build_3d_fern_or_tree(fpos, false, 1.18))
			for bpos in [Vector3(cx - 8.6, 0.0, cz - 1.6), Vector3(cx + 8.6, 0.0, cz - 1.6)]:
				if is_coastal:
					add_child(HD2DEnvironment.build_3d_supply_crates(bpos, 14.0 if bpos.x < cx else -16.0))
					add_child(HD2DEnvironment.build_carved_stone_lantern(bpos + Vector3(0.0, 0.0, -2.4), 0.94, false))
				else:
					add_child(HD2DEnvironment.build_mossy_basalt_boulder(bpos, 1.02, 1 if bpos.x < cx else 2))
					add_child(HD2DEnvironment.build_carved_stone_lantern(bpos + Vector3(0.0, 0.0, -2.6), 0.94, false))
			for sp_p in [Vector3(cx - 3.6, 0.066, cz - 3.0), Vector3(cx + 3.6, 0.066, cz - 3.0), Vector3(cx - 3.6, 0.066, cz + 4.8), Vector3(cx + 3.6, 0.066, cz + 4.8)]:
				add_child(HD2DEnvironment.build_mossy_stepping_stone(sp_p, 0.84, sp_p.x > cx, true))
			for sh_p in [Vector3(cx, 5.8, cz - 1.5), Vector3(cx + 4.0, 5.6, cz + 2.0)]:
				var shaft := HD2DEnvironment.build_volumetric_light_shaft(sh_p, 2.8, 7.2, Vector3(12.0, -24.0, -26.0), Color(1.0, 0.95, 0.80), 0.12)
				add_child(shaft)
				_volumetric_godrays.append(shaft)


func _add_pixel_cylinder(pos: Vector3, top_r: float, bot_r: float, h: float, mat: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	return mi


func _make_molten_magma_mat() -> StandardMaterial3D:
	## Handcrafted 16-bit pixel-art molten volcanic magma texture: cooled dark obsidian crust plates
	## with glowing crimson-orange-gold fractures so ONLY the molten cracks glow (zero flat orange blocks!).
	const S := 64
	var alb := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var emi := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var crust_dark := Color("#1E1518")
	var crust_mid := Color("#332022")
	var magma_red := Color("#B82B16")
	var magma_orange := Color("#EE661C")
	var magma_gold := Color("#FFBE42")
	for y in range(S):
		for x in range(S):
			var fx := float(x) / float(S) * TAU
			var fy := float(y) / float(S) * TAU
			var v1 := sin(fx * 2.0 + cos(fy * 2.0) * 1.4) + cos(fy * 3.0 - sin(fx * 2.0) * 1.2)
			var v2 := sin((fx + fy) * 2.0 + sin(fx * 3.0 - fy) * 0.9)
			var crack := absf(v1 * 0.55 + v2 * 0.45)
			var dither := ((x * 3 + y * 5) & 3) == 0
			if crack < 0.16:
				alb.set_pixel(x, y, magma_gold if not dither else magma_orange)
				emi.set_pixel(x, y, magma_gold if not dither else magma_orange)
			elif crack < 0.34:
				alb.set_pixel(x, y, magma_orange if not dither else magma_red)
				emi.set_pixel(x, y, magma_orange * 0.85)
			elif crack < 0.52:
				alb.set_pixel(x, y, magma_red)
				emi.set_pixel(x, y, magma_red * 0.55)
			else:
				alb.set_pixel(x, y, crust_mid if dither else crust_dark)
				emi.set_pixel(x, y, Color(0.06, 0.02, 0.01, 1.0))
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = ImageTexture.create_from_image(alb)
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_texture = ImageTexture.create_from_image(emi)
	mat.emission = Color.WHITE
	mat.emission_energy_multiplier = 2.25
	mat.roughness = 0.72
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.42, 0.42, 0.42)
	return mat


func _add_pixel_floor_mosaic(pos: Vector3, size_m: float, style: String) -> void:
	## Handcrafted 96x96 pixel-art circular stone floor mosaics (TEXTURE_FILTER_NEAREST) so each city's
	## central plaza has a unique weathered masonry emblem matching Basalt Haven's flagship pixel art!
	const S := 96
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var half := float(S) * 0.5
	var ink := Color("#1C1820")
	var stone_a := Color("#464852")
	var stone_b := Color("#32343D")
	var trim_a := Color("#C9963C")
	var trim_b := Color("#8C6224")
	if style == "hearth_ring":
		stone_a = Color("#6A7482")
		stone_b = Color("#4C5664")
		trim_a = Color("#A8B4C4")
	elif style == "bayou_ring":
		stone_a = Color("#6B4E32")
		stone_b = Color("#4E3620")
		trim_a = Color("#86A856")
	elif style == "forge_hearth":
		stone_a = Color("#2C2428")
		stone_b = Color("#1D171A")
		trim_a = Color("#E86622")
	elif style == "storm_lattice":
		stone_a = Color("#243044")
		stone_b = Color("#1A2334")
		trim_a = Color("#54E4FF")
		trim_b = Color("#2688B4")
	elif style == "void_rift":
		stone_a = Color("#241936")
		stone_b = Color("#181026")
		trim_a = Color("#B85EFF")
		trim_b = Color("#6C28A8")
	elif style == "glacial_star":
		stone_a = Color("#5C829E")
		stone_b = Color("#426480")
		trim_a = Color("#BCEFFF")
		trim_b = Color("#66B4D8")
	elif style == "coral_compass":
		stone_a = Color("#C4B696")
		stone_b = Color("#A89A7A")
		trim_a = Color("#34C6CC")
		trim_b = Color("#1D7E8E")
	for y in range(S):
		for x in range(S):
			var dx := float(x) + 0.5 - half
			var dy := float(y) + 0.5 - half
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			# Outline follows the town craft. The underlying crest stays legible
			# inside a petalled, toothed, faceted or compass-shaped stone apron.
			var border := r
			var phase := float(zone_ref.zone_id.hash() % 7) * 0.09
			match style:
				"glacial_star":
					border += 11.0 * absf(sin(3.0 * ang))
				"hearth_ring", "forge_hearth":
					border += 6.0 if cos(ang * 12.0 + phase) < 0.0 else 0.0
				"bayou_ring":
					border += 5.6 * (1.0 - cos(ang * 7.0 + phase))
				"coral_compass", "accord_compass":
					border = absf(dx) + absf(dy) - minf(absf(dx), absf(dy)) * phase
				"storm_lattice", "void_rift":
					border = 1.13 * maxf(absf(dx), absf(dx) * 0.5 + absf(dy) * 0.866)
				"dragon_crest":
					border += 7.0 * absf(sin(ang))
			if border > 45.5:
				continue
			var col := stone_a if (((x / 4) + (y / 4)) % 2 == 0) else stone_b
			if border > 43.0:
				col = ink
			elif border > 38.5:
				var seg := int(floor((ang + PI) / (TAU / 16.0)))
				col = ink if (absf(fmod(ang + PI, TAU / 16.0)) < 0.05) else (trim_a if (seg % 2 == 0) else trim_b)
			elif border > 36.5:
				col = ink
			elif style == "accord_compass":
				# 3-Pointed Accord Star Compass (Ignition red, Conduit cyan, Extinction gold!)
				var ax := absf(dx)
				var ay := absf(dy)
				var diag := absf(ax - ay)
				if r < 9.0:
					col = Color("#E64A2E") if r < 6.5 else ink
				elif (ax < 3.5 and ay < 32.0):
					col = Color("#F2C448") if ax < 2.2 else ink
				elif (ay < 3.5 and ax < 32.0):
					col = Color("#3ED8F4") if ay < 2.2 else ink
				elif diag < 2.8 and r < 26.0:
					col = trim_a
				elif absf(r - 24.0) < 1.8:
					col = trim_b
			elif style == "dragon_crest":
				# Twin-wing Cretaceous Dragon Emblem in gold & crimson on carved dark obsidian
				var ax := absf(dx)
				var ay := dy
				var wing := (ax > 6.0 and ax < 30.0 and absf(ay + ax * 0.42 - 4.0) < 4.5) or (ax > 9.0 and ax < 26.0 and absf(ay - ax * 0.25 - 6.0) < 3.8)
				if r < 10.0 and ax < 6.0:
					col = Color("#C43628") if r < 8.0 else ink
				elif wing:
					col = Color("#E8B044") if ((x + y) % 2 == 0) else Color("#C88A28")
				elif absf(r - 27.0) < 1.6:
					col = trim_b
			elif style == "forge_hearth":
				var vein := absf(sin(ang * 6.0 + r * 0.22))
				if r < 14.0:
					col = Color("#FF8826") if r < 9.0 else Color("#C43818")
				elif vein < 0.14 and r < 34.0:
					col = Color("#EE5E1C")
			elif style == "hearth_ring":
				if r < 18.0:
					col = Color("#2C2424") if ((x + y) % 3 != 0) else Color("#4E3830")
				elif absf(r - 22.0) < 2.0:
					col = ink
			elif style == "bayou_ring":
				if absf(r - 24.0) < 2.0:
					col = trim_a
				elif absf(r - 12.0) < 1.6:
					col = Color("#D6C070")
			elif style == "storm_lattice":
				# Electric Storm-Glass Hex Circuit & Cyan Lightning Core
				var hex := maxf(absf(dx), absf(dx) * 0.5 + absf(dy) * 0.866)
				if r < 8.5:
					col = Color("#62F2FF") if r < 6.0 else ink
				elif absf(hex - 22.0) < 2.2 or absf(hex - 31.0) < 1.6:
					col = Color("#54E4FF") if ((x + y) % 2 == 0) else Color("#F4C044")
				elif (absf(dx) < 2.0 or absf(dy) < 2.0) and r < 31.0:
					col = Color("#38A8CC")
			elif style == "void_rift":
				# Cosmic Distortion Spiral & 6-Point Astral Rift Seal
				var spiral := absf(sin(ang * 3.0 + r * 0.19))
				if r < 9.5:
					col = Color("#E074FF") if r < 6.5 else Color("#4C1472")
				elif absf(r - 26.0) < 2.0:
					col = Color("#C864FF") if (int(floor((ang + PI) * 6.0)) % 2 == 0) else Color("#F4B242")
				elif spiral < 0.18 and r < 34.0:
					col = Color("#9844E4")
			elif style == "glacial_star":
				# 8-Pointed Crystalline Alpine Frost Seal
				var ax := absf(dx)
				var ay := absf(dy)
				var diag := absf(ax - ay)
				if r < 7.5:
					col = Color("#E6FCFF")
				elif (ax < 2.4 or ay < 2.4 or diag < 2.4) and r < 33.0:
					col = Color("#B8F2FF") if r < 22.0 else Color("#6ED4F0")
				elif absf(r - 20.0) < 1.6:
					col = Color("#D8F8FF")
			elif style == "coral_compass":
				# Coastal Limestone Nautical Compass Rose with Turquoise Sea-Glass Inlays
				var ax := absf(dx)
				var ay := absf(dy)
				var diag := absf(ax - ay)
				if r < 6.5:
					col = Color("#D8A642") if r < 4.5 else ink
				elif (ax < 3.0 and ay < 32.0) or (ay < 3.0 and ax < 32.0):
					col = Color("#30C8D4") if ((x + y) % 2 == 0) else Color("#E2B648")
				elif diag < 2.2 and r < 24.0:
					col = Color("#9E7838")
				elif absf(r - 25.0) < 1.6:
					col = ink
			var wear := 0.038 * sin(dx * 1.78 + dy * 5.73) + 0.052 * cos(dx * 0.24 - dy * 0.51)
			img.set_pixel(x, y, col.lerp(Color("#877b65"), 0.16 + wear))
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.roughness = 0.88
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size_m, size_m)
	mi.mesh = pm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_pixel_water_fountain(pos: Vector3, water_deep: Color, crystal_col: Color, stone_tint: Color, is_conduit: bool) -> void:
	## True 3D Sculpted Octagonal Carved-Stone Plaza Fountain Basin + Live Animated hd2d_water.gdshader Pool
	## crowned by our hand-crafted HD-2D 2-Tier Sculpted Stone Spire & Cascading Water Arcs!
	var root := Node3D.new()
	root.name = "HD2DWaterFountain"
	root.position = pos
	add_child(root)

	var stone_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", stone_tint, Vector3(2.2, 1.0, 1.0), 0.84, true)
	var cap_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", stone_tint.lightened(0.14), Vector3(2.2, 1.0, 1.0), 0.78, true)
	var trim_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", stone_tint.darkened(0.18), Vector3(1.6, 1.0, 1.0), 0.86, true)

	# 1. Stepped Octagonal Carved-Stone Base Plinth (flat cardinal N/S/E/W faces!)
	var base_mi := MeshInstance3D.new()
	var base_cyl := CylinderMesh.new()
	base_cyl.top_radius = 1.72
	base_cyl.bottom_radius = 1.80
	base_cyl.height = 0.22
	base_cyl.radial_segments = 8
	base_mi.mesh = base_cyl
	base_mi.position = Vector3(0.0, 0.11, 0.0)
	base_mi.rotation_degrees.y = 22.5
	base_mi.material_override = trim_mat
	root.add_child(base_mi)

	# 2. Hollow 8-Sided Carved Stone Parapet Rim Walls + Beveled Stone Coping Cap
	var oct_r := 1.50
	var seg_len := 1.24
	for si in range(8):
		var ang := deg_to_rad(float(si) * 45.0)
		var wx := sin(ang) * oct_r
		var wz := cos(ang) * oct_r
		var wall_mi := HD2DEnvironment.add_box(root, Vector3(seg_len, 0.44, 0.24), Vector3(wx, 0.40, wz), stone_mat)
		wall_mi.rotation_degrees.y = float(si) * 45.0
		var cap_mi := HD2DEnvironment.add_box(root, Vector3(seg_len + 0.08, 0.10, 0.32), Vector3(wx, 0.65, wz), cap_mat)
		cap_mi.rotation_degrees.y = float(si) * 45.0

	# 3. Live Animated Octagonal Water Surface using hd2d_water.gdshader (real sparkles & ripples!)
	var water_mi := MeshInstance3D.new()
	var water_cyl := CylinderMesh.new()
	water_cyl.top_radius = 1.48
	water_cyl.bottom_radius = 1.48
	water_cyl.height = 0.06
	water_cyl.radial_segments = 8
	water_mi.mesh = water_cyl
	water_mi.position = Vector3(0.0, 0.49, 0.0)
	water_mi.rotation_degrees.y = 22.5
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wsh := load(HD2DEnvironment.WATER_SHADER_PATH) as Shader
	if wsh != null:
		var wsm := ShaderMaterial.new()
		wsm.shader = wsh
		wsm.set_shader_parameter("deep_color", water_deep.darkened(0.32))
		wsm.set_shader_parameter("shallow_color", water_deep.lightened(0.18))
		wsm.set_shader_parameter("sky_reflect_color", crystal_col.lightened(0.28))
		wsm.set_shader_parameter("sparkle_strength", 0.82)
		water_mi.material_override = wsm
	else:
		water_mi.material_override = HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/water_bw2.png", water_deep, Vector3(2.2, 2.2, 1.0), 0.14)
	root.add_child(water_mi)

	# 4. Crisp Hand-Crafted HD-2D 2-Tier Sculpted Stone Spire & Cascading Water Arcs rising cleanly from the pool!
	HD2DEnvironment.make_ow_prop_sprite(root, "water_fountain_spire.png", Vector3(0.0, 0.46, 0.04), 1.98, 2.55, -10.0, false, "WaterFountainSpireSprite")
	if is_conduit:
		# Subtle glowing cyan conduit halo ring inside Obsidian Spire City's fountain pool
		var ring_mi := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 1.02
		rm.outer_radius = 1.14
		rm.rings = 16
		rm.ring_segments = 6
		ring_mi.mesh = rm
		ring_mi.position = Vector3(0.0, 0.54, 0.0)
		ring_mi.material_override = HD2DEnvironment.make_emissive_mat(crystal_col, 0.95)
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring_mi)

	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.01, 0.06), Vector2(3.85, 3.25), 0.44)
	var flt := OmniLight3D.new()
	flt.light_color = crystal_col
	flt.light_energy = 1.40
	flt.omni_range = 7.4
	flt.position = Vector3(0.0, 2.05, 0.45)
	root.add_child(flt)
	_living_glow_lights.append({ "light": flt, "base_e": 1.40, "phase": 0.4 })


static func _make_pixel_fountain_plume_tex(accent: Color, is_conduit: bool) -> ImageTexture:
	const W := 32
	const H := 36
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ink := Color("#16202C")
	var hi := Color("#EAFBFF")
	var mid := accent
	var dark := accent.darkened(0.35)
	for y in range(H):
		for x in range(W):
			var dx := absf(float(x) - 15.5)
			var dy := float(y)
			if is_conduit:
				# Faceted glowing diamond conduit core + curved turquoise energy arcs
				var diamond := (dx / 6.5 + absf(dy - 14.0) / 11.5)
				if diamond <= 1.0:
					img.set_pixel(x, y, ink if diamond > 0.82 else (hi if dx < 2.2 and dy < 14.0 else (mid if x < 16 else dark)))
				elif absf(dx - (5.0 + sin(dy * 0.22) * 5.0)) < 1.3 and dy > 10.0 and dy < 32.0:
					img.set_pixel(x, y, hi if ((x + y) % 2 == 0) else mid)
			else:
				# Graceful cascading Sea-Glass fountain plume arcs + crystal crown
				var jet := dx < 2.2 and dy >= 4.0 and dy <= 33.0
				var arc_y := 5.0 + (dx * dx) * 0.14
				var in_arc := dx >= 2.0 and dx <= 13.5 and absf(dy - arc_y) < 1.9 and dy < 33.0
				var crown := (dx / 4.5 + absf(dy - 9.0) / 6.5) <= 1.0
				if crown:
					img.set_pixel(x, y, ink if (dx / 4.5 + absf(dy - 9.0) / 6.5) > 0.78 else (hi if dx < 1.8 else mid))
				elif jet or in_arc:
					img.set_pixel(x, y, hi if ((x + y) % 2 == 0) else mid)
	return ImageTexture.create_from_image(img)


func _build_pixel_bonfire_hearth(pos: Vector3) -> void:
	## Hand-crafted HD-2D Expedition Stone-Ring Tripod Kettle Bonfire Hearth + rising smoke particles!
	var root := Node3D.new()
	root.name = "HD2DBonfireHearth"
	root.position = pos
	add_child(root)
	HD2DEnvironment.make_ow_prop_sprite(root, "campfire_tripod_kettle.png", Vector3(0.0, 0.0, 0.08), 2.35, 2.75, -10.0, false, "BonfireTripodSprite")
	HD2DEnvironment.add_ground_shadow_decal(root, Vector3(0.0, 0.0, 0.08), Vector2(2.35, 1.52), 0.50)
	add_child(HD2DEnvironment.build_chimney_smoke_gpu(pos + Vector3(0.0, 1.85, 0.0), 1.25, false))
	var bon_lt := OmniLight3D.new()
	bon_lt.light_color = Color("#FF9B38")
	bon_lt.light_energy = 2.75
	bon_lt.omni_range = 10.5
	bon_lt.position = pos + Vector3(0.0, 1.65, 0.0)
	add_child(bon_lt)
	_living_glow_lights.append({ "light": bon_lt, "base_e": 2.75, "phase": 0.55 })


static func _make_pixel_snow_tex() -> ImageTexture:
	const S := 7
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color("#FFFFFF")
	var mid := Color("#CBEFFF")
	var soft := Color(0.75, 0.93, 1.0, 0.72)
	# Crisp 7x7 delicate pixel snowflake star (center + cardinal arms + soft diagonal tips)
	img.set_pixel(3, 3, hi)
	for pt: Vector2i in [Vector2i(3, 2), Vector2i(3, 4), Vector2i(2, 3), Vector2i(4, 3)]:
		img.set_pixel(pt.x, pt.y, hi)
	for pt: Vector2i in [Vector2i(3, 1), Vector2i(3, 5), Vector2i(1, 3), Vector2i(5, 3)]:
		img.set_pixel(pt.x, pt.y, mid)
	for pt: Vector2i in [Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4)]:
		img.set_pixel(pt.x, pt.y, soft)
	return ImageTexture.create_from_image(img)


static func _make_shrine_portal_vortex_tex(accent: Color, sec: Color, captured: bool) -> ImageTexture:
	## Crisp 48x64 16-bit Pixel-Art Swirling Astral Portal Texture replacing flat solid shrine boxes!
	const W := 48
	const H := 64
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(W) * 0.5
	var cy := float(H) * 0.52
	var void_col := Color(accent.r * 0.14, accent.g * 0.12, accent.b * 0.22, 0.96)
	var mid_col := accent.darkened(0.28 if captured else 0.05)
	var hi_col := sec.darkened(0.45 if captured else 0.0)
	var ink := Color("#161220")
	for y in range(H):
		for x in range(W):
			# Graceful pointed gothic arch mask
			var nx := (float(x) + 0.5 - cx) / (float(W) * 0.48)
			var ny := (float(y) + 0.5 - cy) / (float(H) * 0.46)
			if y < 20:
				var arch_d := nx * nx + ((float(y) - 20.0) / 19.0) * ((float(y) - 20.0) / 19.0)
				if arch_d > 1.0:
					continue
			if x <= 1 or x >= W - 2 or y >= H - 2:
				img.set_pixel(x, y, ink)
				continue
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var spiral := sin(ang * 3.0 - r * 0.34)
			var col := void_col
			if r < 6.0:
				col = Color("#FFF8E8") if (not captured and r < 3.2) else hi_col
			elif absf(r - 14.5) < 1.4:
				# Carved inner pixel rune ring
				var rune_dash := int(floor((ang + PI) * 8.0)) % 2 == 0
				col = hi_col if rune_dash else mid_col
			elif absf(r - 20.0) < 1.1:
				col = mid_col
			elif spiral > 0.38 and r < 22.0:
				col = mid_col if ((x + y) % 2 == 0) else hi_col.darkened(0.22)
			elif ((x * 37 + y * 91) % 73) == 0 and r > 7.0:
				col = hi_col # Twinkling pixel starlight inside the void
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)







