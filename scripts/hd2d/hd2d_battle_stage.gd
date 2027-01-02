class_name HD2DBattleStage
extends Node3D

## True 3D HD-2D PB Ranked Real-Time 1v1 & 2v2 Battle Arena Stage.
## Features:
##  - 1.4x Expanded Playable Arena (14.6m x 9.2m ring) giving 2v2 Doubles true breathing room
##    and keeping sideline trainers comfortably framed inside the viewport
##  - True HD-2D Telephoto Camera (fov = 34 deg, ~37 deg pitch) framing the elevated terrace,
##    ruins, and spectators cleanly BELOW the slim top HUD bars, with far-only bokeh DoF
##  - High-Density Tiled Pixel Terrain (TEXTURE_FILTER_NEAREST, matching Sprite3D texel density)
##    paired with a crisp carved/inlaid arena boundary ring decal (zero stretched low-res circles!)
##  - 7 Distinct Location-Specific Battle Arenas via apply_arena_theme(theme_id)
##  - Centralized LightingManager story-driven lighting presets (7 atmospheric presets + storm lightning)

const RING_W_M: float = 34.4
const RING_D_M: float = 19.6
const SCAR_LIFETIME_SEC: float = 15.0
const SCAR_FADE_SEC: float = 3.0

var camera: Camera3D = null
var battle_camera: BattleCamera = null
var player_fighters: Array[BattleFighterNode] = []
var enemy_fighters: Array[BattleFighterNode] = []
var player_trainer_bb: HD2DSpriteBillboard = null
var enemy_trainer_bb: HD2DSpriteBillboard = null
var location_set := ""
var use_outdoor_clock := true
var active_arena_theme: String = "meadow_clearing"
var active_lighting_preset: String = "DAYLIGHT_MORNING"
var active_time_phase: String = "day"
var active_overworld_weather: String = "clear"
var arena_mode: String = "natural" # "natural" (zero bleachers/crowd) | "stadium" (official Gym/E4/Champion/Tower/Dojo)
var show_spectators: bool = false
var is_trainer_stadium_mode: bool = false
var spectator_manager: StadiumSpectatorManager = null
var active_player_trainer_role: String = "player_male"
var active_player_sheet_path: String = ""
var active_enemy_trainer_role: String = ""
var active_enemy_sheet_path: String = ""
var active_floor_texture_path: String = ""
var has_center_sand_patch: bool = false
var bare_outdoor_flame_count: int = 0
# Logical floor positions shared by the battle rigs, ground planes and move endpoints.
const NEAR_MARK := Vector2(-3.00, 2.10)
const FAR_MARK := Vector2(3.50, -2.55)
const NEAR_PAIR := [Vector2(-4.85, 1.26), Vector2(-2.05, 2.48)]
const FAR_PAIR := [Vector2(2.00, -2.90), Vector2(5.15, -1.74)]
var classic_turn_based_staging: bool = false
var _classic_pads_root: Node3D = null
var _classic_player_pad: MeshInstance3D = null
var _classic_enemy_pad: MeshInstance3D = null
var _last_light_cfg: Dictionary = {}

# Backwards-compatible billboard aliases pointing to slot 0 on each side
var player_billboard: HD2DSpriteBillboard:
	get:
		return player_fighters[0].billboard if not player_fighters.is_empty() and is_instance_valid(player_fighters[0]) else null
var enemy_billboard: HD2DSpriteBillboard:
	get:
		return enemy_fighters[0].billboard if not enemy_fighters.is_empty() and is_instance_valid(enemy_fighters[0]) else null

var _pb_engine: PBRankedArenaEngine = null
var _arena_root: Node3D = null
var _sun_light: DirectionalLight3D = null
var _sun_base_energy: float = 1.46
var _sun_base_color: Color = Color(1.0, 0.96, 0.88)
var _lightning_enabled: bool = false
var _lightning_amber_tint: bool = false
var _lightning_cd: float = 3.8
var _lightning_flash_t: float = 0.0
var _weather_vfx_root: Node3D = null
var _clash_sprite: Sprite3D = null
var _clash_light: OmniLight3D = null
var _sd_rim_light: OmniLight3D = null
var _vfx_root: Node3D = null
var _scar_root: Node3D = null
var _scar_nodes: Array[MeshInstance3D] = []
var _scar_entries: Array[Dictionary] = [] # { "node": MeshInstance3D, "mat": StandardMaterial3D, "kind": String, "t": float, "dur": float }
var _afterimage_nodes: Array[Dictionary] = []
var _attack_nodes: Dictionary = {} # uid -> Node3D
var _decoy_nodes: Dictionary = {}  # uid -> HD2DSpriteBillboard
var _burst_nodes: Array[Dictionary] = []
var _active_telegraphs: Array[Dictionary] = [] # { "root": Node3D, "fill": MeshInstance3D, "ring_mat": StandardMaterial3D, "fill_mat": StandardMaterial3D, "warn": Sprite3D, "attacker": BattleFighterNode, "kind": String, "t": float, "dur": float, "unblockable": bool, "len": float, "rad": float }
var _telegraph_stripe_tex_unblockable: ImageTexture = null
var _telegraph_stripe_tex_heavy: ImageTexture = null
var _telegraph_warn_icon_tex: ImageTexture = null
var _shake_amp: float = 0.0
var _impact_zoom: float = 0.0
var _anim_t: float = 0.0
var _sig_mood_tween: Tween = null
var _last_cinematic_sig_id: String = ""

# Unified 1v3 Story Trio Fusion Boss Colossal 3-Headed Kaiju Rig
const TRIO_KAIJU_HEIGHT_M: float = 5.05
var unified_trio_rig: Node3D = null
var _trio_billboard_root: Node3D = null
var _trio_torso_sprite: Sprite3D = null
var _trio_head_slots: Array[Dictionary] = [] # [{ "pivot", "sprite", "lock_anchor", "glow_light", "base_pos", "base_glow", "droop_rot", "droop_y", "cur_droop_t" }]
var _trio_unified_shadow: MeshInstance3D = null
var _trio_unified_ring: MeshInstance3D = null
var _trio_core_light: OmniLight3D = null
var _trio_hit_flash_t: float = 0.0
var _trio_lunge_x: float = 0.0


func setup_stage(
	habitat_id: String,
	engine: PBRankedArenaEngine,
	lighting_preset_override: String = "",
	arena_theme_override: String = ""
) -> void:
	_pb_engine = engine
	var resolved := LightingManager.resolve_zone_atmosphere(
		GameState.current_zone_id if GameState != null else "",
		habitat_id,
		{
			"lighting_preset": lighting_preset_override,
			"arena_theme": arena_theme_override,
		}
	)

	# Dynamic Midpoint-Tracking Broadcast BattleCamera (zooms in for melee clashes, pulls back for long-range/2v2!)
	if not is_instance_valid(battle_camera):
		battle_camera = BattleCamera.new()
		battle_camera.name = "HD2DBattleCamera"
		add_child(battle_camera)
	camera = battle_camera
	battle_camera.reset_default_framing()
	camera.make_current()
	if PixelArtEnforcer != null:
		PixelArtEnforcer.attach_landscape_pass(self, .55)

	_arena_root = get_node_or_null("ArenaThemeGeometry") as Node3D
	if _arena_root == null:
		_arena_root = Node3D.new()
		_arena_root.name = "ArenaThemeGeometry"
		add_child(_arena_root)

	apply_arena_theme(str(resolved["arena_theme"]), str(resolved["lighting_preset"]))

	# Pre-build CharacterBody3D BattleFighterNode rigs: 2 player slots (1v1/2v2) and 3 enemy slots (1v1/2v2/Story 1v3 Trio Boss)
	if player_fighters.is_empty():
		for si in range(2):
			var pf := BattleFighterNode.new(0, si)
			pf.name = "HD2DPlayerFighter_%d" % si
			pf.visible = (si == 0)
			add_child(pf)
			player_fighters.append(pf)

	if enemy_fighters.is_empty():
		for si in range(3):
			var ef := BattleFighterNode.new(1, si)
			ef.name = "HD2DEnemyFighter_%d" % si
			ef.visible = (si == 0)
			add_child(ef)
			enemy_fighters.append(ef)
	_sync_fighter_footstep_themes()

	# Crisp Pixel-Art Mid-Air Beam Clash Starburst Sprite3D + Dynamic Lights
	if not is_instance_valid(_clash_sprite):
		_clash_sprite = Sprite3D.new()
		_clash_sprite.name = "BeamClashPixelCore"
		_clash_sprite.texture = PixelBattleVFX.get_hit_burst_texture(Color(1.0, 0.86, 0.34))
		_clash_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_clash_sprite.shaded = false
		_clash_sprite.double_sided = true
		_clash_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_clash_sprite.pixel_size = 0.062
		_clash_sprite.render_priority = 6
		_clash_sprite.visible = false
		add_child(_clash_sprite)

	if not is_instance_valid(_clash_light):
		_clash_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 1.1, 0.0), Color(1.0, 0.84, 0.36), 0.0, 8.5)
	if not is_instance_valid(_sd_rim_light):
		_sd_rim_light = HD2DEnvironment.add_omni_glow(self, Vector3(0.0, 4.0, 0.0), Color(1.0, 0.24, 0.16), 0.0, 14.0)

	if not is_instance_valid(_vfx_root):
		_vfx_root = Node3D.new()
		_vfx_root.name = "HD2DBattleVFX"
		add_child(_vfx_root)
	if not is_instance_valid(_scar_root):
		_scar_root = Node3D.new()
		_scar_root.name = "HD2DBattleScars"
		add_child(_scar_root)

	# Sideline Trainers on NW / NE Coaching Boxes right outside the spacious perimeter rim (always in frame for callouts!)
	if not is_instance_valid(player_trainer_bb):
		player_trainer_bb = HD2DSpriteBillboard.new()
		player_trainer_bb.name = "ArenaPlayerTrainer"
		active_player_trainer_role = OverworldPlayer.resolve_active_player_role(false)
		active_player_sheet_path = BW2CharacterSprite.resolve_sheet_path(active_player_trainer_role)
		player_trainer_bb.set_character_role(active_player_trainer_role, 1.72)
		player_trainer_bb.set_facing_dir(Vector2.RIGHT)
		player_trainer_bb.position = Vector3(-10.2, 0.08, -7.25)
		add_child(player_trainer_bb)

	if not is_instance_valid(enemy_trainer_bb):
		enemy_trainer_bb = HD2DSpriteBillboard.new()
		enemy_trainer_bb.name = "ArenaEnemyTrainer"
		active_enemy_trainer_role = "vex"
		active_enemy_sheet_path = BW2CharacterSprite.resolve_sheet_path(active_enemy_trainer_role)
		enemy_trainer_bb.set_character_role(active_enemy_trainer_role, 1.72)
		enemy_trainer_bb.set_facing_dir(Vector2.LEFT)
		enemy_trainer_bb.position = Vector3(10.2, 0.08, -7.25)
		enemy_trainer_bb.visible = false
		add_child(enemy_trainer_bb)


func apply_arena_theme(theme_id: String, lighting_preset_id: String = "") -> void:
	## Modular Location-Specific Battle Arena + Story Lighting Swapper!
	## Supports all 7 themes: meadow_clearing, triassic_stadium, volcanic_cavern,
	## jurassic_canopy, storm_glass_deck, kpg_crater, epoch_observatory.
	var clean_theme := theme_id.strip_edges().to_lower()
	if not LightingManager.VALID_ARENA_THEMES.has(clean_theme):
		var mapped_atmo: Dictionary = LightingManager.resolve_zone_atmosphere("", clean_theme, { "habitat": clean_theme })
		clean_theme = str(mapped_atmo.get("arena_theme", "meadow_clearing"))
	if not LightingManager.VALID_ARENA_THEMES.has(clean_theme):
		clean_theme = "meadow_clearing"
	active_arena_theme = clean_theme

	var clean_light := lighting_preset_id.strip_edges().to_upper()
	if not LightingManager.LIGHTING_PRESETS.has(clean_light):
		match clean_theme:
			"triassic_stadium":
				clean_light = "AFTERNOON_GOLDEN"
			"volcanic_cavern":
				clean_light = "CAVERN_VOLCANIC"
			"jurassic_canopy":
				clean_light = "CANOPY_DAPPLED"
			"storm_glass_deck":
				clean_light = "EVENING_STORM"
			"kpg_crater":
				clean_light = "NIGHT_ECLIPSE"
			"epoch_observatory":
				clean_light = "NIGHT_CITADEL"
			_:
				clean_light = "DAYLIGHT_MORNING"
	active_lighting_preset = clean_light

	# Apply Centralized Story-Driven Lighting Preset with Far-Only Telephoto DoF tuned for 2.25x stadium scale!
	var light_res := LightingManager.apply_preset_to_stage(
		self,
		active_lighting_preset,
		34.0,
		14.0,
		0.048,
		true,
		Vector3(18.0, 3.6, 12.0)
	)
	_sun_light = light_res.get("sun") as DirectionalLight3D
	var world_env_node := light_res.get("world_env") as WorldEnvironment
	var p_cfg: Dictionary = light_res.get("preset", {}) as Dictionary
	_last_light_cfg = p_cfg.duplicate(true)
	_sun_base_energy = float(p_cfg.get("sun_energy", 1.46))
	_sun_base_color = p_cfg.get("sun_color", Color(1.0, 0.96, 0.88)) as Color
	_lightning_enabled = bool(p_cfg.get("lightning", false))
	_lightning_amber_tint = false
	_lightning_cd = 3.2
	_lightning_flash_t = 0.0

	# Sync outdoor battle arenas cleanly to the live overworld TimeOfDayManager phase (unless story preset overrides!)
	var is_outdoor_theme := active_arena_theme in ["meadow_clearing", "waterfront_shoreline", "triassic_stadium", "jurassic_canopy"]
	var is_story_override := active_lighting_preset in ["CAVERN_VOLCANIC", "EVENING_STORM", "NIGHT_ECLIPSE", "NIGHT_CITADEL"]
	if use_outdoor_clock and is_outdoor_theme and not is_story_override and TimeOfDayManager != null:
		sync_outdoor_time_of_day(TimeOfDayManager.current_phase, -1.0, world_env_node)

	if _arena_root == null:
		_arena_root = Node3D.new()
		_arena_root.name = "ArenaThemeGeometry"
		add_child(_arena_root)
	spectator_manager = null
	for ch in _arena_root.get_children():
		_arena_root.remove_child(ch)
		ch.queue_free()

	var venue := preload("res://scripts/hd2d/battle_venue.gd")
	if not venue.has_own_floor(location_set):
		_build_themed_arena_diorama(active_arena_theme, p_cfg)
	venue.dress(_arena_root, location_set)
	if active_arena_theme in ["meadow_clearing","jurassic_canopy","waterfront_shoreline"] and not venue.has_own_floor(location_set) and not show_spectators:
		venue.border_plants(_arena_root, location_set)
	_sync_fighter_footstep_themes()
	_sync_battle_sprite_rim_lighting()
	if classic_turn_based_staging:
		_sync_classic_battle_pads()


func _sync_battle_sprite_rim_lighting() -> void:
	## Grounds every Battle fighter & sideline trainer into the active arena's lighting
	## (molten orange caldera under-glow, stadium sun-rim, storm-glass cyan, or moonlit indigo)!
	var env_tint := Color(1.0, 0.98, 0.94)
	var env_mix := 0.14
	var sun_col := Color("#FFEAB8")
	var sun_str := 0.48
	var sun_dir := Vector2(0.70, -0.70)
	var loc_col := Color("#FF6A20")
	var loc_str := 0.0
	var loc_dir := Vector2(0.0, 1.0)
	var sh_tint := Color(0.06, 0.08, 0.16, 1.0)
	match active_arena_theme:
		"volcanic_cavern":
			env_tint = Color(0.96, 0.86, 0.78)
			env_mix = 0.22
			sun_col = Color("#FFD282")
			sun_str = 0.56
			loc_col = Color("#FF641E")
			loc_str = 0.62
			loc_dir = Vector2(0.0, 1.0)
			sh_tint = Color(0.12, 0.04, 0.08, 1.0)
		"kpg_crater":
			env_tint = Color(0.92, 0.68, 0.78)
			env_mix = 0.34
			sun_col = Color("#FF7442")
			sun_str = 0.72
			loc_col = Color("#FF4628")
			loc_str = 1.05
			loc_dir = Vector2(0.0, 1.0)
			sh_tint = Color(0.10, 0.03, 0.10, 1.0)
		"storm_glass_deck":
			env_tint = Color(0.76, 0.88, 1.0)
			env_mix = 0.30
			sun_col = Color("#98DCFF")
			sun_str = 0.68
			loc_col = Color("#3CE4FF")
			loc_str = 0.76
			loc_dir = Vector2(0.0, 1.0)
			sh_tint = Color(0.04, 0.08, 0.18, 1.0)
		"epoch_observatory":
			env_tint = Color(0.76, 0.80, 0.98)
			env_mix = 0.32
			sun_col = Color("#FFE294")
			sun_str = 0.68
			loc_col = Color("#88A4FF")
			loc_str = 0.56
			loc_dir = Vector2(-0.5, -0.8)
			sh_tint = Color(0.04, 0.05, 0.16, 1.0)
		"jurassic_canopy":
			env_tint = Color(0.88, 0.98, 0.84)
			env_mix = 0.22
			sun_col = Color("#E4FFAE")
			sun_str = 0.58
			loc_col = Color("#74EC84")
			loc_str = 0.32
			loc_dir = Vector2(0.0, 1.0)
		"waterfront_shoreline":
			env_tint = Color(0.92, 0.98, 1.0)
			env_mix = 0.18
			sun_col = Color("#FFF4D4")
			sun_str = 0.60
			loc_col = Color("#58E4FF")
			loc_str = 0.42
			loc_dir = Vector2(0.0, 1.0)
		_: # triassic_stadium / meadow_clearing
			env_tint = Color(1.0, 0.96, 0.88)
			env_mix = 0.16
			sun_col = Color("#FFE49C")
			sun_str = 0.54
			loc_col = Color("#FFB84C")
			loc_str = 0.26
			loc_dir = Vector2(0.0, 1.0)

	for pf in player_fighters:
		if is_instance_valid(pf) and is_instance_valid(pf.billboard):
			pf.billboard.apply_environment_lighting(env_tint, env_mix, sun_col, sun_str, sun_dir, loc_col, loc_str, loc_dir, sh_tint)
	for ef in enemy_fighters:
		if is_instance_valid(ef) and is_instance_valid(ef.billboard):
			ef.billboard.apply_environment_lighting(env_tint, env_mix, sun_col, sun_str, sun_dir, loc_col, loc_str, loc_dir, sh_tint)
	if is_instance_valid(player_trainer_bb):
		player_trainer_bb.apply_environment_lighting(env_tint, env_mix, sun_col, sun_str, sun_dir, loc_col, loc_str * 0.72, loc_dir, sh_tint)
	if is_instance_valid(enemy_trainer_bb):
		enemy_trainer_bb.apply_environment_lighting(env_tint, env_mix, sun_col, sun_str, sun_dir, loc_col, loc_str * 0.72, loc_dir, sh_tint)


func _sync_fighter_footstep_themes() -> void:
	for pf in player_fighters:
		if is_instance_valid(pf) and pf.has_method("set_arena_footstep_theme"):
			pf.set_arena_footstep_theme(active_arena_theme)
	for ef in enemy_fighters:
		if is_instance_valid(ef) and ef.has_method("set_arena_footstep_theme"):
			ef.set_arena_footstep_theme(active_arena_theme)


func sync_outdoor_time_of_day(phase_name: String = "", hours: float = -1.0, world_env_override: WorldEnvironment = null) -> void:
	if TimeOfDayManager == null:
		return
	var we := world_env_override if is_instance_valid(world_env_override) else (get_node_or_null("HD2DWorldEnvironment") as WorldEnvironment)
	var sun := _sun_light if is_instance_valid(_sun_light) else (get_node_or_null("HD2DSunLight") as DirectionalLight3D)
	var st := TimeOfDayManager.apply_to_world_and_sun(we, sun, hours)
	active_time_phase = str(st.get("phase", phase_name if not phase_name.is_empty() else "day"))
	_sun_base_energy = float(st.get("sun_energy", _sun_base_energy))
	_sun_base_color = st.get("sun_color", _sun_base_color) as Color


func apply_overworld_weather(weather_id: String) -> void:
	## Layers dynamic WeatherManager outdoor atmosphere, 3D pixel particles & amber-storm lightning
	## cleanly on top of the active HD-2D Battle Stage!
	var clean: String = WeatherManager.sanitize_weather(weather_id) if WeatherManager != null else weather_id.strip_edges().to_lower()
	active_overworld_weather = clean

	if is_instance_valid(_weather_vfx_root):
		_weather_vfx_root.queue_free()
		_weather_vfx_root = null

	if WeatherManager != null and clean != "clear":
		var we := get_node_or_null("HD2DWorldEnvironment") as WorldEnvironment
		var sun := _sun_light if is_instance_valid(_sun_light) else (get_node_or_null("HD2DSunLight") as DirectionalLight3D)
		WeatherManager.apply_weather_to_world_and_sun(we, sun, true, clean)
		if is_instance_valid(sun):
			_sun_base_energy = sun.light_energy
			_sun_base_color = sun.light_color

	if clean == "amber_storm":
		_lightning_enabled = true
		_lightning_amber_tint = true
		_lightning_cd = 2.6
	if clean == "clear":
		return

	_weather_vfx_root = Node3D.new()
	_weather_vfx_root.name = "BattleWeatherVFX"
	add_child(_weather_vfx_root)

	var make_tex := func(kind: String) -> ImageTexture:
		var img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		match kind:
			"ash":
				for y in range(2, 6):
					for x in range(2, 6):
						img.set_pixel(x, y, Color("#D6CEC8") if (x + y) % 2 == 0 else Color("#9C9490"))
			"ember":
				for y in range(2, 6):
					for x in range(2, 6):
						img.set_pixel(x, y, Color("#FFD666") if (x == 3 and y == 3) else Color("#FF5C22"))
			"rain":
				for y in range(0, 8):
					img.set_pixel(3, y, Color(0.76, 0.93, 1.0, 0.82))
					img.set_pixel(4, y, Color(0.92, 0.98, 1.0, 0.94))
			"amber_shard":
				for pt in [Vector2i(4, 1), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(3, 4), Vector2i(4, 4), Vector2i(4, 5)]:
					img.set_pixel(pt.x, pt.y, Color("#FFE278") if pt.y <= 2 else Color("#FFA624"))
				img.set_pixel(5, 3, Color("#60F4FF"))
		return ImageTexture.create_from_image(img)

	var spawn_gpu := func(node_name: String, amount: int, lifetime: float, box: Vector3, pos: Vector3, dir: Vector3, spd_min: float, spd_max: float, grav: Vector3, qsize: Vector2, tex: ImageTexture, emissive: bool, emit_e: float) -> void:
		var gp := GPUParticles3D.new()
		gp.name = node_name
		gp.position = pos
		gp.amount = amount
		gp.lifetime = lifetime
		gp.preprocess = lifetime * 0.75
		gp.visibility_aabb = AABB(Vector3(-28.0, -8.0, -22.0), Vector3(56.0, 22.0, 44.0))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = box
		pm.direction = dir
		pm.spread = 14.0
		pm.initial_velocity_min = spd_min
		pm.initial_velocity_max = spd_max
		pm.gravity = grav
		pm.scale_min = 0.80
		pm.scale_max = 1.25
		gp.process_material = pm
		var qm := QuadMesh.new()
		qm.size = qsize
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if emissive:
			mat.emission_enabled = true
			mat.emission_texture = tex
			mat.emission_energy_multiplier = emit_e
		qm.material = mat
		gp.draw_pass_1 = qm
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_weather_vfx_root.add_child(gp)

	match clean:
		"volcanic_ashfall":
			spawn_gpu.call("BattleAshFlakes", 180, 4.4, Vector3(19.0, 3.5, 12.0), Vector3(0.0, 6.2, 0.0), Vector3(-0.35, -1.0, 0.14), 0.75, 1.55, Vector3(-0.30, -0.35, 0.08), Vector2(0.15, 0.15), make_tex.call("ash"), false, 0.0)
			spawn_gpu.call("BattleAshEmbers", 70, 3.0, Vector3(17.5, 2.8, 10.5), Vector3(0.0, 2.6, 0.0), Vector3(-0.45, 0.35, 0.15), 0.9, 2.0, Vector3(-0.20, 0.12, 0.05), Vector2(0.14, 0.14), make_tex.call("ember"), true, 1.45)
		"tropical_rain":
			spawn_gpu.call("BattleTropicalRain", 320, 1.15, Vector3(20.0, 3.0, 12.5), Vector3(0.0, 9.0, 0.0), Vector3(-0.24, -1.0, 0.08), 11.0, 15.0, Vector3(-1.4, -7.0, 0.0), Vector2(0.08, 0.62), make_tex.call("rain"), false, 0.0)
		"amber_storm":
			spawn_gpu.call("BattleAmberShards", 140, 2.0, Vector3(19.0, 3.2, 12.0), Vector3(0.0, 4.4, 0.0), Vector3(-0.92, -0.35, 0.18), 4.8, 7.8, Vector3(-2.4, -0.8, 0.2), Vector2(0.18, 0.18), make_tex.call("amber_shard"), true, 1.55)
			spawn_gpu.call("BattleStormRain", 300, 0.98, Vector3(20.0, 3.0, 12.5), Vector3(0.0, 9.0, 0.0), Vector3(-0.56, -1.0, 0.12), 13.0, 17.5, Vector3(-3.8, -8.5, 0.0), Vector2(0.08, 0.66), make_tex.call("rain"), true, 1.15)


func set_arena_presentation(allow_spectators: bool, mode_name: String = "") -> void:
	show_spectators = allow_spectators
	is_trainer_stadium_mode = allow_spectators
	if mode_name.strip_edges().is_empty():
		arena_mode = "stadium" if allow_spectators else "natural"
	else:
		arena_mode = mode_name.strip_edges().to_lower()


func get_spectator_count() -> int:
	if not show_spectators or not is_instance_valid(spectator_manager):
		return 0
	return spectator_manager.get_spectator_count()


func trigger_crowd_cheer(intensity: float = 1.0, reason: String = "hit") -> bool:
	## Synchronized cheer-hop + subtle SFX_AMBIENT crowd roar (STRICTLY active only in official stadium matches!).
	if not show_spectators or not is_instance_valid(spectator_manager):
		return false
	spectator_manager.trigger_cheer(intensity, reason)
	return true


func _get_excluded_spectator_sheet_paths() -> Array[String]:
	var excl: Array[String] = []
	if not active_player_sheet_path.is_empty():
		excl.append(active_player_sheet_path)
	if not active_enemy_sheet_path.is_empty():
		excl.append(active_enemy_sheet_path)
	return excl


func get_trainer_sprite_audit() -> Dictionary:
	var p_path := active_player_sheet_path.to_lower()
	var e_path := active_enemy_sheet_path.to_lower() if (is_instance_valid(enemy_trainer_bb) and enemy_trainer_bb.visible) else ""
	var crowd_paths: Array[String] = []
	if show_spectators and is_instance_valid(spectator_manager):
		crowd_paths = spectator_manager.get_used_npc_sheet_paths()
	var player_enemy_dup := (not p_path.is_empty()) and (not e_path.is_empty()) and p_path == e_path
	var crowd_matches_player := (not p_path.is_empty()) and crowd_paths.has(p_path)
	var crowd_matches_enemy := (not e_path.is_empty()) and crowd_paths.has(e_path)
	return {
		"player_role": active_player_trainer_role,
		"player_sheet": p_path,
		"enemy_role": active_enemy_trainer_role,
		"enemy_sheet": e_path,
		"crowd_sheets": crowd_paths,
		"player_enemy_duplicate": player_enemy_dup,
		"crowd_matches_player": crowd_matches_player,
		"crowd_matches_enemy": crowd_matches_enemy,
		"has_any_duplicate": player_enemy_dup or crowd_matches_player or crowd_matches_enemy,
	}


func setup_trainers(is_trainer_battle: bool, enemy_role_hint: String = "", allow_stadium_spectators: bool = false) -> void:
	var prev_stadium := show_spectators
	set_arena_presentation(allow_stadium_spectators)

	# 1. Always sync Player sideline sprite to active GameState / TrainerSettings avatar!
	active_player_trainer_role = OverworldPlayer.resolve_active_player_role(false)
	active_player_sheet_path = BW2CharacterSprite.resolve_sheet_path(active_player_trainer_role)
	if is_instance_valid(player_trainer_bb):
		player_trainer_bb.set_character_role(active_player_trainer_role, 1.72)
		player_trainer_bb.set_facing_dir(Vector2.RIGHT)
		WardrobeUI.apply_to_battle_stage(self)

	# 2. Assign distinct Opponent trainer sprite (strictly guaranteed never to clone Player!)
	if is_instance_valid(enemy_trainer_bb):
		enemy_trainer_bb.visible = is_trainer_battle
		if is_trainer_battle:
			var hint := enemy_role_hint.strip_edges() if not enemy_role_hint.strip_edges().is_empty() else "vex"
			var resolved_e := BW2CharacterSprite.resolve_sheet_path(hint)
			if resolved_e.to_lower() == active_player_sheet_path.to_lower():
				hint = "vex" if active_player_trainer_role != "vex" else "ranger"
				resolved_e = BW2CharacterSprite.resolve_sheet_path(hint)
			active_enemy_trainer_role = hint
			active_enemy_sheet_path = resolved_e
			if not enemy_trainer_bb.set_character_role(hint, 1.72):
				active_enemy_trainer_role = "vex"
				active_enemy_sheet_path = BW2CharacterSprite.resolve_sheet_path("vex")
				enemy_trainer_bb.set_character_role("vex", 1.72)
			enemy_trainer_bb.set_facing_dir(Vector2.LEFT)
		else:
			active_enemy_trainer_role = ""
			active_enemy_sheet_path = ""

	# 3. Rebuild outer scenery when switching Stadium <-> Natural, OR refresh stadium spectator crowd
	#    with strict [player_sheet, enemy_sheet] exclusions so ZERO crowd members clone either combatant!
	if prev_stadium != show_spectators and _arena_root != null:
		spectator_manager = null
		for ch in _arena_root.get_children():
			_arena_root.remove_child(ch)
			ch.queue_free()
		_build_themed_arena_diorama(active_arena_theme, _last_light_cfg)
	elif show_spectators and is_instance_valid(spectator_manager):
		spectator_manager.build_crowd(active_arena_theme, 2026, _get_excluded_spectator_sheet_paths())


func clear_battle_scars() -> void:
	for entry in _scar_entries:
		var s := entry.get("node") as MeshInstance3D
		if is_instance_valid(s):
			s.queue_free()
	_scar_entries.clear()
	for s in _scar_nodes:
		if is_instance_valid(s):
			s.queue_free()
	_scar_nodes.clear()


func get_active_scar_count() -> int:
	return _scar_entries.size()


func get_scar_entries() -> Array[Dictionary]:
	return _scar_entries


static func resolve_scar_kind(element_type: String, scar_kind_override: String = "auto") -> String:
	var ov := scar_kind_override.strip_edges().to_lower()
	if ov in ["crack", "scorch", "water_splash"]:
		return ov
	match element_type.strip_edges().to_lower():
		"fire", "electric", "dragon", "dark", "psychic", "primal":
			return "scorch"
		"water", "ice", "poison", "grass":
			return "water_splash"
		_:
			return "crack"


func stamp_battle_scar(xz: Vector2, radius: float = 1.05, accent_col: Color = Color(1.0, 0.56, 0.16), scar_kind: String = "auto") -> void:
	if _scar_root == null:
		return
	while _scar_entries.size() >= 22:
		var old_e: Dictionary = _scar_entries.pop_front() as Dictionary
		var old_s := old_e.get("node") as MeshInstance3D
		if is_instance_valid(old_s):
			old_s.queue_free()
		_scar_nodes.erase(old_s)

	var kind := scar_kind.strip_edges().to_lower()
	if not (kind in ["crack", "scorch", "water_splash"]):
		kind = "scorch" if (accent_col.r > 0.72 and accent_col.b < 0.45) else ("water_splash" if accent_col.b > 0.65 else "crack")

	var img := Image.create(36, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(36):
		for x in range(36):
			var dx := (float(x) - 17.5) / 15.8
			var dy := (float(y) - 17.5) / 15.8
			var d := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var jag := 0.14 * sin(ang * 7.0) + 0.08 * cos(ang * 11.0)
			if kind == "scorch":
				if d < 0.42 + jag * 0.45:
					img.set_pixel(x, y, Color(0.05, 0.04, 0.05, 0.78))
				elif d < 0.74 + jag * 0.85:
					var is_ember_vein := absf(sin(ang * 5.0 + d * 4.0)) > 0.90
					if is_ember_vein:
						img.set_pixel(x, y, Color(minf(1.0, accent_col.r * 1.05), accent_col.g * 0.68, accent_col.b * 0.25, 0.76))
					else:
						img.set_pixel(x, y, Color(0.09, 0.07, 0.08, 0.50))
				elif d < 0.92 + jag * 0.4 and ((x * 13 + y * 7) % 11 == 0):
					img.set_pixel(x, y, Color(0.11, 0.09, 0.09, 0.36))
			elif kind == "water_splash":
				var puddle_r := 0.66 + 0.16 * sin(ang * 5.0) + 0.07 * cos(ang * 9.0)
				if d < puddle_r:
					var rim := d > puddle_r - 0.10
					var spec := (dx < -0.10 and dy < -0.10 and d > 0.22 and d < 0.42)
					if spec:
						img.set_pixel(x, y, Color(0.76, 0.94, 1.0, 0.58))
					elif rim:
						img.set_pixel(x, y, Color(accent_col.r * 0.75, accent_col.g * 0.90, minf(1.0, accent_col.b * 1.15), 0.62))
					else:
						img.set_pixel(x, y, Color(accent_col.r * 0.32, accent_col.g * 0.56, accent_col.b * 0.78, 0.48))
				elif d < 0.94 and absf(sin(ang * 6.0)) > 0.92 and d > 0.78:
					img.set_pixel(x, y, Color(accent_col.r * 0.58, accent_col.g * 0.82, minf(1.0, accent_col.b * 1.1), 0.54))
			else:
				# Deep jagged impact crater & radiating stone cracks
				if d < 0.28 + jag * 0.35:
					img.set_pixel(x, y, Color(0.07, 0.06, 0.06, 0.74))
				elif d < 0.86 + jag * 0.75:
					var star_crack := absf(sin(ang * 4.5 + d * 2.2)) > 0.91 or absf(cos(ang * 3.0 - d * 1.6)) > 0.94
					if star_crack:
						img.set_pixel(x, y, Color(0.06, 0.05, 0.05, 0.78))
					elif d < 0.54 + jag * 0.45:
						img.set_pixel(x, y, Color(0.24, 0.21, 0.18, 0.46))

	var mi := MeshInstance3D.new()
	mi.name = "BattleImpactScar_%s" % kind
	var qm := QuadMesh.new()
	var sc_r := clampf(radius * 1.32, 0.85, 2.40)
	qm.size = Vector2(sc_r * 2.0, sc_r * 1.72)
	mi.mesh = qm
	mi.rotation_degrees = Vector3(-90.0, randf_range(0.0, 360.0), 0.0)
	mi.position = Vector3(xz.x, 0.026 + float(_scar_entries.size()) * 0.0005, xz.y)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = ImageTexture.create_from_image(img)
	smat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.render_priority = -1
	mi.material_override = smat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scar_root.add_child(mi)
	_scar_nodes.append(mi)
	_scar_entries.append({
		"node": mi,
		"mat": smat,
		"kind": kind,
		"t": 0.0,
		"dur": SCAR_LIFETIME_SEC,
	})


func play_ability_proc(fighter: BattleFighterNode, ability_id: String, accent: Color, opponent_xz: Vector2) -> void:
	if not is_instance_valid(_vfx_root) or not is_instance_valid(fighter) or not fighter.play_ability_proc(accent):
		return
	var origin := fighter.arena_pos_xz
	match PixelBattleVFX.get_ability_proc_style(ability_id):
		"field":
			var style := "terrain_pulse" if str(AbilityManager.get_ability_data(ability_id).get("category", "")) == "terrain_setter" else "weather_call"
			spawn_status_choreography(style, origin, origin, accent)
		"absorb":
			spawn_status_choreography("barrier_hex", origin, origin, accent)
			_spawn_ability_siphon(fighter, accent)
		"debuff":
			spawn_status_choreography("terrain_pulse", origin, origin, accent)
			spawn_status_choreography("aura_down", origin, opponent_xz, accent)
		"brace":
			spawn_status_choreography("barrier_hex", origin, origin, accent)
		"restore":
			spawn_status_choreography("heal_rise", origin, origin, accent)
		_:
			spawn_status_choreography("aura_up", origin, origin, accent)
	# A low light keeps the brief spill on the ground beneath the pixel effects.
	var spill := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(origin.x, 0.38, origin.y), accent, 1.05, 3.15)
	_burst_nodes.append({ "node": spill, "t": 0.0, "dur": 0.32, "is_light": true, "base_energy": 1.05 })


func _spawn_ability_siphon(fighter: BattleFighterNode, accent: Color) -> void:
	var tex := PixelBattleVFX.get_status_particle_texture("spark", accent)
	var center := Vector3(fighter.arena_pos_xz.x, fighter.get_vfx_center_y(), fighter.arena_pos_xz.y)
	for i in range(6):
		var theta := TAU * float(i) / 6.0
		var mote := Sprite3D.new()
		mote.texture = tex
		mote.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mote.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		mote.pixel_size = 0.017
		mote.position = center + Vector3(cos(theta), sin(theta) * 0.65, sin(theta) * 0.4)
		_vfx_root.add_child(mote)
		var tw := mote.create_tween().set_parallel(true)
		tw.tween_property(mote, "position", center, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(mote, "modulate:a", 0.0, 0.25)
		tw.chain().tween_callback(mote.queue_free)


func spawn_dodge_afterimage(fighter: BattleFighterNode, tint: Color = Color(0.28, 0.92, 1.0), offset_xz: Vector2 = Vector2.ZERO, alpha_scale: float = 0.68, dur: float = 0.36) -> void:
	if _vfx_root == null or not is_instance_valid(fighter) or not is_instance_valid(fighter.billboard) or fighter.billboard.sprite == null:
		return
	if not fighter.is_alive() or not fighter.visible or (TrainerSettings != null and not TrainerSettings.battle_animations_enabled):
		return
	var src_sp := fighter.billboard.sprite
	if src_sp.texture == null:
		return
	var ghost := Sprite3D.new()
	ghost.texture = src_sp.texture
	ghost.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	ghost.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	ghost.shaded = false
	ghost.double_sided = true
	ghost.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	ghost.flip_h = src_sp.flip_h
	ghost.pixel_size = src_sp.pixel_size
	ghost.offset = src_sp.offset
	ghost.scale = src_sp.scale
	ghost.hframes = src_sp.hframes
	ghost.vframes = src_sp.vframes
	ghost.frame = src_sp.frame
	ghost.modulate = Color(tint.r, tint.g, tint.b, alpha_scale)
	ghost.position = _vfx_root.to_local(src_sp.global_position) + Vector3(offset_xz.x, 0.025, offset_xz.y)
	_vfx_root.add_child(ghost)
	_afterimage_nodes.append({ "node": ghost, "t": 0.0, "dur": dur, "alpha": alpha_scale, "fighter": weakref(fighter), "generation": fighter.visual_generation })


func spawn_dodge_afterimage_trail(fighter: BattleFighterNode, dir_xz: Vector2, tint: Color = Color(0.28, 0.92, 1.0), ghost_count: int = 3) -> void:
	## Spawns `ghost_count` (3) staggered fading pixel afterimage ghosts along the dash vector.
	if _vfx_root == null or not is_instance_valid(fighter):
		return
	var dash_dir := dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector2.RIGHT
	var generation := fighter.visual_generation
	for gi in range(maxi(1, ghost_count)):
		var step_frac := float(gi)
		var pos_off := dash_dir * (step_frac * 0.42)
		var alpha := clampf(0.72 - step_frac * 0.16, 0.24, 0.78)
		var life := 0.38 + step_frac * 0.08
		if gi == 0 or not is_inside_tree():
			spawn_dodge_afterimage(fighter, tint, pos_off, alpha, life)
		else:
			var delay := step_frac * 0.045
			var tw := create_tween()
			tw.tween_interval(delay)
			tw.tween_callback(func() -> void:
				if is_instance_valid(fighter) and fighter.visual_generation == generation:
					spawn_dodge_afterimage(fighter, tint, Vector2.ZERO, alpha, life)
			)


func _find_nearest_fighter_at(xz: Vector2, max_dist: float = 3.2) -> BattleFighterNode:
	var best: BattleFighterNode = null
	var best_d := max_dist
	for arr in [player_fighters, enemy_fighters]:
		for f in arr:
			if not is_instance_valid(f) or not f.is_alive():
				continue
			var d := xz.distance_to(Vector2(f.global_position.x, f.global_position.z))
			if d < best_d:
				best_d = d
				best = f
	return best


func spawn_parry_shield_flash(xz: Vector2, color: Color = Color("#FFD84D")) -> void:
	## Hand-crafted 4-frame HD-2D crystalline hex shield burst + sparks on Perfect Parry (GRD).
	if _vfx_root == null or (TrainerSettings != null and not TrainerSettings.battle_animations_enabled):
		return
	var shield_tex := PixelBattleVFX.get_hd2d_status_sheet("barrier_hex")
	var follow_f := _find_nearest_fighter_at(xz)
	if is_instance_valid(follow_f):
		follow_f.play_ability_proc(color)
		follow_f.billboard.trigger_flash(color.lightened(0.4), 0.10)
	if shield_tex != null and is_inside_tree():
		var col := Color.WHITE.lerp(color.lightened(0.25), 0.35)
		col.a = 0.78
		_spawn_animated_vfx_sheet_3d(shield_tex, Vector3(xz.x, 1.14, xz.y), 0.046, 0.36, col, false, Vector3.INF, 12, 0, 3, true, follow_f, Vector3(0.0, 1.14, 0.0))
	spawn_impact_burst(xz, color, 1.05, "Electric", Vector2.ZERO, true)


func spawn_primal_shockwave(xz: Vector2, color: Color = Color("#F4A236")) -> void:
	## Hand-crafted 4-frame HD-2D Legendary Amber Epoch Nova + ground impact on Primal Awakening (PRML).
	if _vfx_root == null:
		return
	var nova_tex := PixelBattleVFX.get_hd2d_status_sheet("legendary")
	var follow_f := _find_nearest_fighter_at(xz)
	if nova_tex != null:
		var col := Color.WHITE.lerp(color.lightened(0.35), 0.22)
		col.a = 0.92
		_spawn_animated_vfx_sheet_3d(nova_tex, Vector3(xz.x, 1.22, xz.y), 0.052, 0.52, col, false, Vector3.INF, 12, 0, 3, true, follow_f, Vector3(0.0, 1.22, 0.0))
	spawn_impact_burst(xz, color, 1.45, "dragon", Vector2.ZERO, true)


func _ensure_telegraph_textures() -> void:
	## Procedural crisp nearest-neighbor pixel-art hazard stripe & unblockable '!' diamond badge textures.
	if _telegraph_stripe_tex_unblockable == null:
		var img_u := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in range(32):
			for x in range(32):
				var border := (x <= 1 or x >= 30 or y <= 1 or y >= 30)
				var stripe := (((x + y) / 4) % 2) == 0
				if border:
					img_u.set_pixel(x, y, Color(1.0, 0.34, 0.24, 0.96))
				elif stripe:
					img_u.set_pixel(x, y, Color(0.95, 0.16, 0.14, 0.56))
				else:
					img_u.set_pixel(x, y, Color(0.45, 0.06, 0.08, 0.28))
		_telegraph_stripe_tex_unblockable = ImageTexture.create_from_image(img_u)
	if _telegraph_stripe_tex_heavy == null:
		var img_h := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in range(32):
			for x in range(32):
				var border := (x <= 1 or x >= 30 or y <= 1 or y >= 30)
				var stripe := (((x + y) / 4) % 2) == 0
				if border:
					img_h.set_pixel(x, y, Color(1.0, 0.80, 0.26, 0.94))
				elif stripe:
					img_h.set_pixel(x, y, Color(0.96, 0.62, 0.16, 0.48))
				else:
					img_h.set_pixel(x, y, Color(0.40, 0.22, 0.06, 0.24))
		_telegraph_stripe_tex_heavy = ImageTexture.create_from_image(img_h)
	if _telegraph_warn_icon_tex == null:
		# Crisp 16x16 nearest-neighbor crimson/gold warning diamond with bold '!' glyph
		var wimg := Image.create(16, 16, false, Image.FORMAT_RGBA8)
		wimg.fill(Color(0.0, 0.0, 0.0, 0.0))
		for y in range(16):
			for x in range(16):
				var dx := absi(x - 7)
				var dy := absi(y - 7)
				var manh := dx + dy
				if manh == 7:
					wimg.set_pixel(x, y, Color(0.08, 0.02, 0.03, 1.0))
				elif manh == 6:
					wimg.set_pixel(x, y, Color(1.0, 0.84, 0.30, 1.0))
				elif manh < 6:
					wimg.set_pixel(x, y, Color(0.86, 0.14, 0.14, 0.98))
		# Bold golden-ivory '!' centered in the diamond
		for yy in range(4, 9):
			wimg.set_pixel(7, yy, Color(1.0, 0.98, 0.86, 1.0))
			wimg.set_pixel(8, yy, Color(1.0, 0.86, 0.34, 1.0))
		wimg.set_pixel(7, 10, Color(1.0, 0.98, 0.86, 1.0))
		wimg.set_pixel(8, 10, Color(1.0, 0.86, 0.34, 1.0))
		_telegraph_warn_icon_tex = ImageTexture.create_from_image(wimg)


func spawn_ground_telegraph(
	attacker: BattleFighterNode,
	move_data: MoveVFXData,
	attack_kind: String,
	origin_xz: Vector2,
	aim_dir: Vector2,
	target_xz: Vector2,
	windup_sec: float,
	is_unblockable: bool
) -> void:
	## Spawns crisp 3D HD-2D ground telegraph lanes / AoE rings with live fill-bar windup progress
	## and overhead '!' diamond signifier for unblockable (Perfect-Parry-only) heavy attacks!
	if _vfx_root == null or not is_instance_valid(attacker):
		return
	_ensure_telegraph_textures()

	# Replace any prior telegraph belonging to the same attacker so visuals never stack
	for ti in range(_active_telegraphs.size() - 1, -1, -1):
		var old_t := _active_telegraphs[ti]
		if old_t.get("attacker") == attacker:
			var old_r := old_t.get("root") as Node3D
			if is_instance_valid(old_r):
				old_r.queue_free()
			_active_telegraphs.remove_at(ti)

	var dur := maxf(0.18, windup_sec)
	var base_col := Color("#FF3828") if is_unblockable else Color("#FFB830")
	if not is_unblockable and move_data != null:
		var mcol := MoveDatabase.TYPE_COLORS.get(move_data.element_type, base_col) as Color
		base_col = base_col.lerp(mcol, 0.35)
	var stripe_tex := _telegraph_stripe_tex_unblockable if is_unblockable else _telegraph_stripe_tex_heavy

	var root := Node3D.new()
	root.name = "GroundTelegraph_%s" % attack_kind
	_vfx_root.add_child(root)

	var fill_node: MeshInstance3D = null
	var fill_mat := StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fill_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	fill_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, 0.42)
	fill_mat.emission_enabled = true
	fill_mat.emission = base_col
	fill_mat.emission_energy_multiplier = 2.0 if is_unblockable else 1.5
	fill_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var frame_mat := StandardMaterial3D.new()
	frame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frame_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	frame_mat.albedo_texture = stripe_tex
	frame_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.92)
	frame_mat.emission_enabled = true
	frame_mat.emission = base_col
	frame_mat.emission_energy_multiplier = 1.65 if is_unblockable else 1.25
	frame_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var lane_len: float = 6.0
	var blast_rad: float = 2.65
	if attack_kind in ["spread", "aoe", "ring"]:
		var is_dbl := is_instance_valid(_pb_engine) and _pb_engine.is_doubles()
		blast_rad = 3.85 if is_dbl else 3.35
		root.position = Vector3(origin_xz.x, 0.068, origin_xz.y)

		var disc := PlaneMesh.new()
		disc.size = Vector2.ONE * blast_rad * 2.0
		frame_mat.albedo_texture = PixelBattleVFX.get_telegraph_disc_texture(true)
		frame_mat.albedo_color = Color(base_col.r, base_col.g, base_col.b, 0.92)
		var rim := MeshInstance3D.new()
		rim.mesh = disc
		rim.material_override = frame_mat
		rim.position.y = 0.02
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rim)

		fill_node = MeshInstance3D.new()
		fill_node.mesh = disc
		fill_mat.albedo_texture = PixelBattleVFX.get_telegraph_disc_texture(false)
		fill_node.material_override = fill_mat
		fill_node.scale = Vector3(0.12, 1.0, 0.12)
		fill_node.position.y = 0.008
		fill_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fill_node)
	else:
		var dir2 := aim_dir.normalized() if aim_dir.length_squared() > 0.001 else (Vector2.RIGHT if attacker.is_player() else Vector2.LEFT)
		var raw_dist := origin_xz.distance_to(target_xz)
		lane_len = clampf(raw_dist + 2.4, 4.5, 11.8) if attack_kind == "beam" else clampf(raw_dist + 1.4, 3.8, 7.6)
		var lane_w: float = 1.48 if attack_kind == "beam" else 1.24
		var yaw := -atan2(dir2.y, dir2.x)
		root.position = Vector3(origin_xz.x, 0.068, origin_xz.y)
		root.rotation.y = yaw

		var lane_bg := MeshInstance3D.new()
		var p_bg := PlaneMesh.new()
		p_bg.size = Vector2(lane_len, lane_w)
		lane_bg.mesh = p_bg
		lane_bg.material_override = frame_mat
		lane_bg.position = Vector3(lane_len * 0.5, 0.0, 0.0)
		lane_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lane_bg)

		fill_node = MeshInstance3D.new()
		var p_fill := PlaneMesh.new()
		p_fill.size = Vector2(lane_len, lane_w * 0.78)
		fill_node.mesh = p_fill
		fill_node.material_override = fill_mat
		fill_node.position = Vector3(lane_len * 0.06, 0.012, 0.0)
		fill_node.scale = Vector3(0.12, 1.0, 1.0)
		fill_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(fill_node)

	# Crisp overhead pixel-art '!' warning diamond on unblockable / heavy attacks
	var warn_sp: Sprite3D = null
	if is_unblockable:
		warn_sp = Sprite3D.new()
		warn_sp.name = "UnblockableWarnDiamond"
		warn_sp.texture = _telegraph_warn_icon_tex
		warn_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		warn_sp.shaded = false
		warn_sp.double_sided = true
		warn_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		warn_sp.no_depth_test = true
		warn_sp.pixel_size = 0.052
		warn_sp.render_priority = 16
		warn_sp.position = Vector3(0.0, 2.34, 0.0)
		warn_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(warn_sp)

	_active_telegraphs.append({
		"root": root,
		"fill": fill_node,
		"frame_mat": frame_mat,
		"fill_mat": fill_mat,
		"warn": warn_sp,
		"attacker": attacker,
		"kind": attack_kind,
		"t": 0.0,
		"dur": dur,
		"unblockable": is_unblockable,
		"len": lane_len,
		"rad": blast_rad,
	})


func _update_ground_telegraphs(delta: float) -> void:
	for i in range(_active_telegraphs.size() - 1, -1, -1):
		var entry := _active_telegraphs[i]
		var root := entry.get("root") as Node3D
		var att := entry.get("attacker") as BattleFighterNode
		var t := float(entry.get("t", 0.0)) + delta
		var dur := maxf(0.10, float(entry.get("dur", 0.28)))
		entry["t"] = t
		var interrupted := (
			not is_instance_valid(root)
			or not is_instance_valid(att)
			or not att.is_alive()
			or att.fighter_state in [BattleFighterNode.FighterState.STAGGERED, BattleFighterNode.FighterState.DODGING, BattleFighterNode.FighterState.SLEEPING, BattleFighterNode.FighterState.FAINTED]
		)
		if interrupted or t >= dur + 0.08:
			if is_instance_valid(root):
				root.queue_free()
			_active_telegraphs.remove_at(i)
			continue

		var ratio := clampf(t / dur, 0.0, 1.0)
		var fill_nd := entry.get("fill") as MeshInstance3D
		var kind := str(entry.get("kind", "beam"))
		if is_instance_valid(fill_nd):
			if kind in ["spread", "aoe", "ring"]:
				var sc := lerpf(0.14, 1.0, ease(ratio, -1.6))
				fill_nd.scale = Vector3(sc, 1.0, sc)
			else:
				var lane_len := float(entry.get("len", 6.0))
				var prog_x := lerpf(0.10, 1.0, ease(ratio, -1.6))
				fill_nd.scale = Vector3(prog_x, 1.0, 1.0)
				fill_nd.position.x = lane_len * 0.5 * prog_x
		var frame_mat := entry.get("frame_mat") as StandardMaterial3D
		var fill_mat := entry.get("fill_mat") as StandardMaterial3D
		var pulse := 0.85 + 0.35 * sin(_anim_t * (38.0 if bool(entry.get("unblockable", false)) else 26.0))
		var fade := clampf(1.0 - maxf(0.0, t - dur) / 0.08, 0.0, 1.0)
		if is_instance_valid(frame_mat):
			if kind not in ["spread", "aoe", "ring"]:
				frame_mat.uv1_offset.x -= delta * 2.4
			frame_mat.albedo_color.a = 0.90 * fade
			frame_mat.emission_energy_multiplier = (1.65 if bool(entry.get("unblockable", false)) else 1.25) * pulse
		if is_instance_valid(fill_mat):
			fill_mat.albedo_color.a = lerpf(0.32, 0.68, ratio) * fade
		var warn_sp := entry.get("warn") as Sprite3D
		if is_instance_valid(warn_sp):
			var wsc := 1.0 + 0.16 * sin(_anim_t * 32.0)
			warn_sp.scale = Vector3(wsc, wsc, 1.0)
			warn_sp.position.y = 2.38 + sin(_anim_t * 24.0) * 0.08
			warn_sp.modulate.a = fade


func spawn_tag_in_surge(xz: Vector2, is_advantage: bool = false) -> void:
	## Crisp expanding cyan-gold momentum shockwave ring on Bench Tag-In swaps!
	if _vfx_root == null:
		return
	var col := Color("#FFE055") if is_advantage else Color("#4CE6FF")
	var col2 := Color("#4CE6FF") if is_advantage else Color("#A6F4FF")
	for ri in range(2):
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.72
		torus.outer_radius = 0.92
		torus.rings = 22
		torus.ring_segments = 8
		ring.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		var rc := col if ri == 0 else col2
		mat.albedo_color = Color(rc.r, rc.g, rc.b, 0.92)
		mat.emission_enabled = true
		mat.emission = rc
		mat.emission_energy_multiplier = 2.6 if is_advantage else 2.0
		ring.material_override = mat
		ring.position = Vector3(xz.x, 0.12 + float(ri) * 0.22, xz.y)
		ring.scale = Vector3(0.45, 0.22, 0.45)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vfx_root.add_child(ring)
		if is_inside_tree():
			var dur := 0.34 + float(ri) * 0.08
			var target_s := (3.6 if is_advantage else 2.8) - float(ri) * 0.55
			var tw := create_tween()
			tw.set_parallel(true)
			tw.tween_property(ring, "scale", Vector3(target_s, 0.24, target_s), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(a: float) -> void:
				if is_instance_valid(mat):
					mat.albedo_color.a = a
			, 0.92, 0.0, dur)
			tw.chain().tween_callback(func() -> void:
				if is_instance_valid(ring):
					ring.queue_free()
			)
	spawn_impact_burst(xz, col, 1.22 if is_advantage else 0.88, "Electric", Vector2.ZERO, is_advantage)


func project_fighter_screen_pos(xz: Vector2, y_off: float = 1.45) -> Vector2:
	if not is_instance_valid(camera):
		return Vector2(192.0, 96.0)
	var world_pt := Vector3(xz.x, y_off, xz.y)
	if camera.is_position_behind(world_pt):
		return Vector2(192.0, 96.0)
	var vp_pos := camera.unproject_position(world_pt)
	var vp_sz := get_viewport().get_visible_rect().size
	if vp_sz.x > 1.0 and vp_sz.y > 1.0:
		return Vector2(vp_pos.x * (384.0 / vp_sz.x), vp_pos.y * (240.0 / vp_sz.y))
	return vp_pos


func project_trainer_screen_pos(is_player: bool) -> Vector2:
	var tb := player_trainer_bb if is_player else enemy_trainer_bb
	if not is_instance_valid(tb) or not tb.visible:
		return Vector2(68.0 if is_player else 316.0, 74.0)
	var raw := project_fighter_screen_pos(Vector2(tb.position.x, tb.position.z), tb.position.y + 1.85)
	return Vector2(clampf(raw.x, 38.0, 346.0), clampf(raw.y, 46.0, 148.0))


func get_fighter_rigs(is_player_side: bool, count: int) -> Array[BattleFighterNode]:
	var src := player_fighters if is_player_side else enemy_fighters
	var out: Array[BattleFighterNode] = []
	for i in range(src.size()):
		var f := src[i]
		if i < count:
			f.visible = true
			out.append(f)
		else:
			f.visible = false
	return out


func sync_fighter_visuals(p_tex: Texture2D, e_tex: Texture2D) -> void:
	if not player_fighters.is_empty() and is_instance_valid(player_fighters[0]) and p_tex != null:
		player_fighters[0].set_sprite_texture(p_tex, 2.24)
	if not enemy_fighters.is_empty() and is_instance_valid(enemy_fighters[0]) and e_tex != null:
		enemy_fighters[0].set_sprite_texture(e_tex, 2.24)


func set_classic_turn_based_staging(enabled: bool) -> void:
	## Switches the 3D HD-2D stage cleanly between Classic Pokémon Diagonal Turn-Based Presentation
	## (over-the-shoulder diagonal camera, biome-matched battle ground pads, back-sprite perspective)
	## and the standard PB Ranked Real-Time Side Broadcast Arena!
	classic_turn_based_staging = enabled
	for pf in player_fighters:
		if is_instance_valid(pf):
			pf.classic_turn_mode = enabled
			if not enabled:
				pf.is_using_back_sprite = false
				pf.is_dedicated_shiny_back = false
	for ef in enemy_fighters:
		if is_instance_valid(ef):
			ef.classic_turn_mode = enabled
	_sync_classic_battle_pads()
	_sync_classic_trainer_positions()
	if is_instance_valid(battle_camera):
		# Snap camera immediately on first frame so Classic Turn-Based opens crisp without swooping!
		var focused_p := _pb_engine.get_focused_player_fighter() if is_instance_valid(_pb_engine) else null
		var targeted_e := _pb_engine.get_targeted_enemy_fighter() if is_instance_valid(_pb_engine) else null
		_update_battle_camera(0.0, focused_p, targeted_e)


func _sync_classic_trainer_positions() -> void:
	var is_trio: bool = is_instance_valid(_pb_engine) and _pb_engine.is_story_trio_boss()
	if classic_turn_based_staging:
		if is_instance_valid(player_trainer_bb):
			# Step player trainer cleanly off-camera after send-out like classic Pokémon battles
			player_trainer_bb.visible = false
		if is_instance_valid(enemy_trainer_bb):
			if is_trio:
				# Hide sideline trainer during colossal 1v3 Kaiju boss so it never clips into the Chimera torso!
				enemy_trainer_bb.visible = false
			elif enemy_trainer_bb.visible:
				enemy_trainer_bb.position = Vector3(7.1 if is_instance_valid(_pb_engine) and _pb_engine.is_doubles() else 6.05, 0.08, -4.65)
	else:
		if is_instance_valid(player_trainer_bb):
			player_trainer_bb.visible = true
			player_trainer_bb.position = Vector3(-10.2, 0.08, -7.25)
		if is_instance_valid(enemy_trainer_bb):
			if not active_enemy_trainer_role.is_empty():
				enemy_trainer_bb.visible = true
			enemy_trainer_bb.position = Vector3(10.2, 0.08, -7.25)


func _make_classic_ground_pad_texture(base_col: Color, rim_col: Color) -> ImageTexture:
	var w := 96
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	var rx := float(w) * 0.46
	var ry := float(h) * 0.44
	for y in range(h):
		for x in range(w):
			var dx := (float(x) + 0.5 - cx) / rx
			var dy := (float(y) + 0.5 - cy) / ry
			var d := dx * dx + dy * dy
			# Worn circular impressions with an interrupted mineral lip.
			# Let the local field texture show through each pad.
			var theta := atan2(dy,dx)
			var edge := sqrt(d) + .017*sin(theta*9.) + .008*cos(theta*21.)
			if edge > 1.:continue
			var chip := .5 + .5*sin(theta*17. + 1.9*cos(theta*11.))
			var lip := smoothstep(.77,.81,edge)*(1.-smoothstep(.83,.9,edge))
			var col := base_col.darkened(.27).lerp(rim_col,lip*.73)
			col.a = (.49-.24*edge+.26*lip*chip)*(1.-smoothstep(.87,1.,edge))
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


func _sync_classic_battle_pads() -> void:
	if not classic_turn_based_staging:
		if is_instance_valid(_classic_pads_root):
			_classic_pads_root.visible = false
		return
	if not is_instance_valid(_classic_pads_root):
		_classic_pads_root = Node3D.new()
		_classic_pads_root.name = "ClassicPokemonBattlePads"
		add_child(_classic_pads_root)
		for idx in range(2):
			var mi := MeshInstance3D.new()
			mi.name = "ClassicPlayerPad" if idx == 0 else "ClassicEnemyPad"
			var pm := PlaneMesh.new()
			pm.size = Vector2(5.2, 2.7) if idx == 0 else Vector2(4.6, 2.4)
			mi.mesh = pm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_classic_pads_root.add_child(mi)
			if idx == 0:
				_classic_player_pad = mi
			else:
				_classic_enemy_pad = mi

	var is_dbl: bool = is_instance_valid(_pb_engine) and _pb_engine.is_doubles()
	var is_trio: bool = is_instance_valid(_pb_engine) and _pb_engine.is_story_trio_boss()
	var base_c := Color("#6E9450")
	var rim_c := Color("#A8C87A")
	match active_arena_theme:
		"jurassic_canopy":
			base_c = Color("#4F7E44"); rim_c = Color("#92C46E")
		"volcanic_cavern", "volcanic_caldera":
			base_c = Color("#5A3E36"); rim_c = Color("#D8723E")
		"kpg_crater":
			base_c = Color("#48384A"); rim_c = Color("#D86A42")
		"glacial_ridge", "ice_cavern":
			base_c = Color("#6B9BB8"); rim_c = Color("#B8E6FA")
		"waterfront_shoreline", "coral_atoll":
			base_c = Color("#4A849A"); rim_c = Color("#8BD4E8")
		"storm_glass_deck":
			base_c = Color("#344B62"); rim_c = Color("#52D4F4")
		"epoch_observatory":
			base_c = Color("#3C4264"); rim_c = Color("#B4A2F0")
		"triassic_stadium":
			base_c = Color("#645C4E"); rim_c = Color("#DCB86E")
		"amber_cavern", "ancient_ruins":
			base_c = Color("#7A6444"); rim_c = Color("#DFB468")
	var pad_tex := _make_classic_ground_pad_texture(base_c, rim_c)
	for idx in range(2):
		var mi: MeshInstance3D = _classic_player_pad if idx == 0 else _classic_enemy_pad
		if not is_instance_valid(mi):
			continue
		if idx == 1 and is_trio:
			# 1v3 Story Trio Boss already stands inside its giant crimson-gold arena boss ring!
			mi.visible = false
			continue
		mi.visible = true
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = pad_tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.render_priority = -1
		mi.material_override = mat
		var pm := mi.mesh as PlaneMesh
		if pm != null:
			if is_dbl:
				pm.size = Vector2(6.95, 3.2) if idx == 0 else Vector2(7.2, 3.0)
			else:
				pm.size = Vector2(4.65, 1.94) if idx == 0 else Vector2(4.85, 2.58)
		var mark := NEAR_MARK if idx == 0 else FAR_MARK
		if is_dbl:
			var pair := NEAR_PAIR if idx == 0 else FAR_PAIR
			mark = (pair[0] + pair[1]) * 0.5
		elif is_trio:
			mark = Vector2(-2.85, 1.55)
		mi.position = Vector3(mark.x, 0.025, mark.y)
	_classic_pads_root.visible = true


func sync_all_fighter_visuals(
	p_textures: Array[Texture2D],
	e_textures: Array[Texture2D],
	p_species_ids: Array[String] = [],
	e_species_ids: Array[String] = [],
	p_back_flags: Array[bool] = [],
	p_shiny_back_flags: Array[bool] = []
) -> void:
	var is_dbl: bool = (_pb_engine != null and _pb_engine.is_doubles())
	var is_trio: bool = (_pb_engine != null and _pb_engine.is_story_trio_boss())
	var base_h_m: float = 2.02 if is_dbl else 2.24
	# Leave space for three target cards plus the player's HP plate.
	var classic_guardian := classic_turn_based_staging and is_instance_valid(_pb_engine) and is_instance_valid(_pb_engine.triple_boss_controller) and _pb_engine.triple_boss_controller.is_active()
	for i in range(mini(player_fighters.size(), p_textures.size())):
		if is_instance_valid(player_fighters[i]) and p_textures[i] != null:
			var sp_id: String = p_species_ids[i].to_lower() if i < p_species_ids.size() else (player_fighters[i].battler.species_id.to_lower() if is_instance_valid(player_fighters[i].battler) else "")
			var is_mega_sp := sp_id.ends_with("_mega") or sp_id.contains("_mega_")
			var mega_scale := 1.18 if sp_id == "rayquaza_mega" else (1.08 if is_mega_sp else (0.85 if (is_dbl and sp_id == "cycylo") else 1.0))
			var classic_fg_boost := (1.06 if is_dbl else (1.12 if is_trio else 1.18)) if classic_turn_based_staging else 1.0
			var h_m: float = base_h_m * mega_scale * classic_fg_boost
			if classic_guardian:
				h_m = minf(h_m, 2.32)
			player_fighters[i].classic_turn_mode = classic_turn_based_staging
			player_fighters[i].is_using_back_sprite = bool(p_back_flags[i]) if i < p_back_flags.size() else false
			player_fighters[i].is_dedicated_shiny_back = bool(p_shiny_back_flags[i]) if i < p_shiny_back_flags.size() else false
			player_fighters[i].set_sprite_texture(p_textures[i], h_m)
			player_fighters[i].set_arena_footstep_theme(active_arena_theme)
	for i in range(mini(enemy_fighters.size(), e_textures.size())):
		if is_instance_valid(enemy_fighters[i]) and e_textures[i] != null:
			var sp_id: String = e_species_ids[i].to_lower() if i < e_species_ids.size() else (enemy_fighters[i].battler.species_id.to_lower() if is_instance_valid(enemy_fighters[i].battler) else "")
			var is_triple_boss: bool = (_pb_engine != null and is_instance_valid(_pb_engine.triple_boss_controller) and _pb_engine.triple_boss_controller.is_active())
			var is_mega_sp_e := sp_id.ends_with("_mega") or sp_id.contains("_mega_")
			var mega_scale_e := 1.18 if sp_id == "rayquaza_mega" else (1.08 if is_mega_sp_e else (0.85 if (is_dbl and sp_id == "cycylo") else 1.0))
			var h_m: float = (2.52 if i == 1 else 2.08) if is_trio else (2.92 if (is_triple_boss and i == 0) else (base_h_m * mega_scale_e))
			if classic_guardian:
				h_m = minf(h_m, 2.40)
			if classic_turn_based_staging and not is_trio and not is_triple_boss:
				h_m *= 1.09 if is_dbl else 1.14
			enemy_fighters[i].set_sprite_texture(e_textures[i], h_m)
			enemy_fighters[i].set_arena_footstep_theme(active_arena_theme)


func add_shake(amount: float, duration: float = 0.12, kick_dir: Vector2 = Vector2.ZERO) -> void:
	if is_instance_valid(battle_camera):
		battle_camera.trigger_micro_shake(amount, duration, kick_dir)
	if TrainerSettings != null and (not TrainerSettings.screen_shake_enabled or TrainerSettings.calm_camera):
		_shake_amp = 0.0
		return
	_shake_amp = maxf(_shake_amp, amount)


func add_impact_zoom(amount: float = 0.45) -> void:
	if is_instance_valid(battle_camera):
		battle_camera.add_impact_zoom(amount)
	if TrainerSettings != null and TrainerSettings.calm_camera:
		_impact_zoom = 0.0
		return
	_impact_zoom = maxf(_impact_zoom, clampf(amount, 0.0, 0.9))


func trigger_camera_zoom_beat(amount: float = 0.55, hold_sec: float = 0.08) -> void:
	if is_instance_valid(battle_camera):
		battle_camera.trigger_zoom_beat(amount, hold_sec)
	if TrainerSettings != null and TrainerSettings.calm_camera:
		_impact_zoom = 0.0
		return
	_impact_zoom = maxf(_impact_zoom, clampf(amount, 0.0, 1.1))


func set_catch_camera_focus(active: bool, target_xz: Vector2 = Vector2.ZERO) -> void:
	if is_instance_valid(battle_camera):
		battle_camera.set_catch_camera_focus(active, target_xz)


func is_catch_camera_focused() -> bool:
	return is_instance_valid(battle_camera) and battle_camera.is_catch_camera_focused()


func spawn_shiny_star_burst(xz: Vector2) -> GPUParticles3D:
	## Dramatic golden-cyan 4-point + 8-point pixel-art star sparkle ring burst for Shiny encounter start & send-out!
	if _vfx_root == null:
		return null
	var gpu := ShinyVisuals.make_shiny_sparkle_particles_3d(true, 0.94)
	gpu.position = Vector3(xz.x, 1.05, xz.y)
	_vfx_root.add_child(gpu)
	var gpu8 := ShinyVisuals.make_shiny_star8_particles_3d(true, 1.18)
	gpu8.position = Vector3(xz.x, 1.15, xz.y)
	_vfx_root.add_child(gpu8)
	# Crisp expanding halo of 8 pixel-art 4pt/8pt Billboard stars for instant readable pop on frame 1!
	var star_ring := Node3D.new()
	star_ring.name = "BattleShinyStarRing"
	star_ring.position = Vector3(xz.x, 1.20, xz.y + 0.15)
	_vfx_root.add_child(star_ring)
	var t4 := ShinyVisuals.get_star_particle_texture()
	var t8 := ShinyVisuals.get_star_8pt_particle_texture()
	for si in range(8):
		var ang := (float(si) / 8.0) * TAU + 0.20
		var sp := Sprite3D.new()
		sp.texture = t8 if (si % 2 == 0) else t4
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.render_priority = 12
		sp.pixel_size = 0.036 if (si % 2 == 0) else 0.030
		sp.modulate = Color(1.0, 0.96, 0.72, 1.0) if (si % 3 != 1) else Color(0.68, 0.97, 1.0, 1.0)
		var dv := Vector3(cos(ang) * 1.15, sin(ang) * 0.82 + 0.15, 0.25)
		sp.position = dv * 0.45
		star_ring.add_child(sp)
		var stw := sp.create_tween()
		stw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		stw.tween_property(sp, "position", dv * 1.65, 0.62)
		stw.parallel().tween_property(sp, "scale", Vector3.ONE * 1.25, 0.24)
		stw.chain().tween_property(sp, "modulate:a", 0.0, 0.28)
	var glow := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(xz.x, 1.25, xz.y), Color(1.0, 0.88, 0.34), 2.4, 4.8)
	var tw := glow.create_tween()
	tw.tween_property(glow, "light_energy", 0.0, 0.72)
	tw.tween_callback(glow.queue_free)
	var ptw := gpu.create_tween()
	ptw.tween_interval(1.25)
	ptw.tween_callback(func() -> void:
		if is_instance_valid(gpu): gpu.queue_free()
		if is_instance_valid(gpu8): gpu8.queue_free()
		if is_instance_valid(star_ring): star_ring.queue_free()
	)
	return gpu


func _spawn_animated_vfx_sheet_3d(
	sheet_tex: Texture2D,
	start_pos: Vector3,
	pixel_size_val: float = 0.038,
	total_dur: float = 0.36,
	tint: Color = Color.WHITE,
	flip_h: bool = false,
	end_pos: Vector3 = Vector3.INF,
	render_prio: int = 12,
	start_frame: int = 0,
	end_frame: int = 3,
	overlay_front: bool = true,
	follow_node: Node3D = null,
	follow_offset: Vector3 = Vector3(0.0, 1.16, 0.0)
) -> Sprite3D:
	if _vfx_root == null or sheet_tex == null or not is_inside_tree():
		return null
	var sp := Sprite3D.new()
	sp.texture = sheet_tex
	sp.hframes = 4
	sp.vframes = 1
	sp.frame = clampi(start_frame, 0, 3)
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = overlay_front
	sp.pixel_size = pixel_size_val
	sp.render_priority = render_prio
	sp.modulate = tint
	sp.flip_h = flip_h
	if is_instance_valid(follow_node):
		sp.position = Vector3(follow_node.global_position.x, 0.0, follow_node.global_position.z) + follow_offset
	else:
		sp.position = start_pos
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vfx_root.add_child(sp)

	var f0 := clampi(start_frame, 0, 3)
	var f1 := clampi(end_frame, f0, 3)
	var frame_count := maxi(1, f1 - f0 + 1)
	var step_dur := maxf(0.045, total_dur / float(frame_count))
	var tw := sp.create_tween()
	sp.scale = Vector3(0.90, 0.90, 0.90)
	tw.tween_property(sp, "scale", Vector3(1.08, 1.08, 1.08), minf(0.11, total_dur * 0.40)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not is_instance_valid(follow_node) and end_pos != Vector3.INF:
		tw.parallel().tween_property(sp, "position", end_pos, total_dur * 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(u: float) -> void:
		if not is_instance_valid(sp):
			return
		if is_instance_valid(follow_node):
			sp.position = Vector3(follow_node.global_position.x, 0.0, follow_node.global_position.z) + follow_offset
		var idx := clampi(f0 + int(floor(u * float(frame_count))), f0, f1)
		sp.frame = idx
		if u > 0.78:
			sp.modulate.a = clampf((1.0 - u) / 0.22, 0.0, 1.0) * tint.a
	, 0.0, 1.0, step_dur * float(frame_count))
	tw.tween_callback(sp.queue_free)
	return sp


func spawn_impact_burst(xz: Vector2, color: Color, radius: float = 0.75, element_type: String = "", impulse_dir: Vector2 = Vector2.ZERO, is_heavy_or_crit: bool = false) -> void:
	if _vfx_root == null:
		return
	var elem := element_type.strip_edges().to_lower()
	var full_anim := (TrainerSettings == null or TrainerSettings.battle_animations_enabled)
	var sheet_tex := PixelBattleVFX.get_hd2d_element_sheet(elem, color)
	if sheet_tex != null and is_inside_tree():
		var px_sz := clampf(0.032 * radius * (1.22 if is_heavy_or_crit else 1.0), 0.026, 0.052)
		var tint := PixelBattleVFX.get_hd2d_element_tint(elem, color, false)
		var flip := impulse_dir.x < -0.15
		var f_start := 0 if is_heavy_or_crit else 1
		var dur := (0.28 if not full_anim else 0.36) if is_heavy_or_crit else 0.28
		var follow_f := _find_nearest_fighter_at(xz, 1.65)
		var cy := follow_f.get_vfx_center_y() if is_instance_valid(follow_f) else 1.06
		_spawn_animated_vfx_sheet_3d(sheet_tex, Vector3(xz.x, cy, xz.y), px_sz, dur, tint, flip, Vector3.INF, 12, f_start, 3, true, follow_f, Vector3(0.0, cy, 0.0))
	else:
		var sp := Sprite3D.new()
		sp.texture = PixelBattleVFX.get_hit_burst_texture(color, elem)
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.shaded = false
		sp.double_sided = true
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.pixel_size = clampf(0.044 * radius * (1.20 if is_heavy_or_crit else 1.0), 0.030, 0.082)
		sp.render_priority = 6
		sp.position = Vector3(xz.x, 0.96, xz.y + 0.30)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vfx_root.add_child(sp)
		_burst_nodes.append({ "node": sp, "t": 0.0, "dur": 0.22 if not full_anim else 0.28, "is_sprite": true, "spin_dir": 1.0 if (int(round(xz.x * 10.0)) % 2 == 0) else -1.0 })

	# Dynamic real-time Octopath OmniLight3D impact flash illuminating floor, walls & fighters!
	var flash_l := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(xz.x, 1.12, xz.y), color, clampf(2.6 * radius + (1.8 if is_heavy_or_crit else 1.2), 2.2, 5.0), 6.5)
	_burst_nodes.append({ "node": flash_l, "t": 0.0, "dur": 0.28, "is_light": true, "base_energy": flash_l.light_energy })
	if not full_anim:
		return

	# Layered element-shaped 8x8 pixel hit-sparks with directional spray on crits & signature strikes!
	var base_cnt := 14 if elem in ["fire", "electric", "dragon", "primal", "ice", "fairy"] else 11
	var spark_cnt := int(round(float(base_cnt) * 1.45)) if is_heavy_or_crit else base_cnt
	var sparks := PixelBattleVFX.spawn_pixel_spark_particles(_vfx_root, Vector3(xz.x, 0.96, xz.y), color, spark_cnt, elem)
	if impulse_dir.length_squared() > 0.01:
		var nd := impulse_dir.normalized()
		sparks.direction = Vector3(nd.x, 0.42, nd.y).normalized()
		sparks.spread = 42.0 if is_heavy_or_crit else 58.0
		sparks.initial_velocity_min *= 1.18 if is_heavy_or_crit else 1.05
		sparks.initial_velocity_max *= 1.34 if is_heavy_or_crit else 1.14
	if elem in ["fire", "dragon", "ghost", "amber"]:
		sparks.gravity = Vector3(0.0, 2.35, 0.0) # Rising ember & spirit sparks!
	elif elem == "electric":
		sparks.gravity = Vector3(0.0, 0.0, 0.0) # Snappy crackling zero-G arcs!
		sparks.initial_velocity_max *= 1.32
		sparks.lifetime = 0.28
	elif elem in ["rock", "ground", "steel"]:
		sparks.gravity = Vector3(0.0, -7.2, 0.0) # Heavy tumbling stone/metal shards!
	elif elem in ["grass", "bug", "fairy"]:
		sparks.gravity = Vector3(0.0, -0.45, 0.0) # Fluttering leaves, spores & fairy motes!
		sparks.lifetime = 0.54
	elif elem in ["water", "ice", "poison"]:
		sparks.gravity = Vector3(0.0, -4.2, 0.0) # Crisp glossy droplets & frost flakes!
	_burst_nodes.append({ "node": sparks, "t": 0.0, "dur": 0.56 if elem in ["grass", "bug", "fairy"] else 0.44, "is_sprite": false })

	# Ground elemental shock / frost / ripple / rune ring (always on elemental hits & any heavy/crit strike!)
	if is_heavy_or_crit or elem in ["water", "ice", "electric", "ground", "rock", "fire", "primal", "psychic", "dragon", "fairy", "ghost", "dark", "amber"]:
		var ring := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var r_sz := 2.25 if is_heavy_or_crit else 1.85
		qm.size = Vector2(r_sz, r_sz)
		ring.mesh = qm
		ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		ring.position = Vector3(xz.x, 0.055, xz.y)
		var rmat := StandardMaterial3D.new()
		var rtex := PixelBattleVFX.get_spread_ring_texture(color, elem)
		rmat.albedo_texture = rtex
		rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.emission_enabled = true
		rmat.emission_texture = rtex
		rmat.emission_energy_multiplier = 1.45
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vfx_root.add_child(ring)
		_burst_nodes.append({ "node": ring, "t": 0.0, "dur": 0.36, "is_ring": true, "mat": rmat })


func spawn_status_choreography(style: String, origin_xz: Vector2, target_xz: Vector2, col: Color, element_type: String = "", hazard_id: String = "") -> void:
	## Fluid 16-bit HD-2D 3D pixel-art choreographies for ALL Status / Utility / Field moves:
	##   - aura_up       : swirling ground halo + 6 rising pixel ▲ chevrons
	##   - aura_down     : contracting crimson/elemental ring + 5 descending pixel ▼ chevrons
	##   - heal_rise     : soft golden-emerald light shaft + 7 rising pixel + crosses
	##   - barrier_hex   : expanding hexagonal crystalline shield dome + orbiting sparkles
	##   - weather_call  : vertical sky-summon light shaft + drifting weather motes
	##   - terrain_pulse : arena-sweeping expanding pixel terrain wave ring
	##   - hazard_drop   : 5 parabolic arcing pixel hazards lobbed onto opponent court
	if _vfx_root == null:
		return
	var elem := element_type.strip_edges().to_lower()
	var anchor := target_xz if style in ["aura_down", "hazard_drop"] else origin_xz
	var follow_fighter: BattleFighterNode = null
	if style != "terrain_pulse" and style != "hazard_drop":
		follow_fighter = _find_nearest_fighter_at(anchor, 3.0)
		if is_instance_valid(follow_fighter):
			anchor = Vector2(follow_fighter.global_position.x, follow_fighter.global_position.z)
	var center_y: float = follow_fighter.get_vfx_center_y() if is_instance_valid(follow_fighter) else 1.04
	var r_scale: float = follow_fighter.get_vfx_radius_scale() if is_instance_valid(follow_fighter) else 1.0

	# Ground halo ring matched to style & element
	var ring_col := col
	if style == "heal_rise":
		ring_col = Color("#5CE880")
	elif style == "barrier_hex":
		ring_col = Color("#58D8FF")
	elif style == "aura_up":
		ring_col = Color("#42F094").lerp(col, 0.25)
	elif style == "aura_down":
		ring_col = Color("#FF4E46").lerp(col, 0.22)
	var ring_m := MeshInstance3D.new()
	var qm := QuadMesh.new()
	var ring_sz := 4.8 if style == "terrain_pulse" else (2.4 if style == "weather_call" else 1.95 * r_scale)
	qm.size = Vector2(ring_sz, ring_sz)
	ring_m.mesh = qm
	ring_m.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ring_m.position = Vector3(anchor.x, 0.06, anchor.y)
	var rmat := StandardMaterial3D.new()
	var rtex := PixelBattleVFX.get_spread_ring_texture(ring_col, elem)
	rmat.albedo_texture = rtex
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.emission_enabled = true
	rmat.emission_texture = rtex
	rmat.emission_energy_multiplier = 1.45
	ring_m.material_override = rmat
	ring_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vfx_root.add_child(ring_m)
	_burst_nodes.append({
		"node": ring_m,
		"t": 0.0,
		"dur": 0.56 if style == "terrain_pulse" else 0.44,
		"is_ring": true,
		"is_contracting": (style == "aura_down"),
		"mat": rmat,
		"follow_node": follow_fighter,
	})

	# Soft OmniLight3D elemental wash
	var lgt := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(anchor.x, center_y, anchor.y), ring_col, 2.5, 5.5)
	_burst_nodes.append({ "node": lgt, "t": 0.0, "dur": 0.48, "is_light": true, "base_energy": 2.5, "follow_node": follow_fighter, "follow_y": center_y })

	if TrainerSettings != null and not TrainerSettings.battle_animations_enabled:
		return

	match style:
		"aura_up", "heal_rise":
			var aura_sheet := PixelBattleVFX.get_hd2d_status_sheet(style)
			if aura_sheet != null and is_inside_tree():
				var aura_y := center_y + 0.14
				_spawn_animated_vfx_sheet_3d(aura_sheet, Vector3(anchor.x, aura_y, anchor.y), clampf(0.042 * r_scale, 0.038, 0.062), 0.52, Color(1.0, 1.0, 1.0, 0.72), false, Vector3.INF, 11, 0, 3, true, follow_fighter, Vector3(0.0, aura_y, 0.0))
			var ico_kind := "heal_plus" if style == "heal_rise" else "buff_up"
			var ico_tex := PixelBattleVFX.get_status_particle_texture(ico_kind, ring_col)
			var cnt := 7 if style == "heal_rise" else 6
			for i in range(cnt):
				var sp := Sprite3D.new()
				sp.texture = ico_tex
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.shaded = false
				sp.double_sided = true
				sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				sp.no_depth_test = true
				sp.pixel_size = 0.032
				sp.render_priority = 14
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var ang := (float(i) / float(cnt)) * TAU
				var rad := (0.62 + float(i % 2) * 0.24) * r_scale
				var start_p := Vector3(anchor.x + cos(ang) * rad, 0.26 + float(i % 3) * 0.16, anchor.y + sin(ang) * rad * 0.65)
				sp.position = start_p
				_vfx_root.add_child(sp)
				_burst_nodes.append({
					"node": sp,
					"t": 0.0,
					"dur": 0.58 + float(i % 3) * 0.06,
					"is_float_icon": true,
					"start_pos": start_p,
					"vel": Vector3(cos(ang) * 0.18, 2.35, sin(ang) * 0.12),
					"orbit_speed": 2.6,
					"orbit_center": Vector3(anchor.x, 0.0, anchor.y),
					"orbit_rad": rad,
					"orbit_ang": ang,
					"follow_node": follow_fighter,
				})
		"aura_down":
			var debuff_sheet := PixelBattleVFX.get_hd2d_status_sheet("aura_down")
			if debuff_sheet != null and is_inside_tree():
				_spawn_animated_vfx_sheet_3d(debuff_sheet, Vector3(anchor.x, center_y, anchor.y), clampf(0.038 * r_scale, 0.034, 0.056), 0.46, Color(1.0, 0.78, 0.86, 0.80), false, Vector3.INF, 11, 0, 3, true, follow_fighter, Vector3(0.0, center_y, 0.0))
			var dn_tex := PixelBattleVFX.get_status_particle_texture("debuff_down", Color("#FF4A42"))
			for i in range(5):
				var sp := Sprite3D.new()
				sp.texture = dn_tex
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.shaded = false
				sp.double_sided = true
				sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				sp.no_depth_test = true
				sp.pixel_size = 0.032
				sp.render_priority = 14
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var ang := (float(i) / 5.0) * TAU
				var rad := 0.72 * r_scale
				var rel_start := Vector3(cos(ang) * rad, 1.85 + float(i % 2) * 0.22, sin(ang) * rad * 0.55)
				var start_p := Vector3(anchor.x, 0.0, anchor.y) + rel_start
				sp.position = start_p
				_vfx_root.add_child(sp)
				_burst_nodes.append({
					"node": sp,
					"t": 0.0,
					"dur": 0.52,
					"is_float_icon": true,
					"start_pos": start_p,
					"rel_start": rel_start,
					"vel": Vector3(-cos(ang) * 0.25, -2.45, -sin(ang) * 0.15),
					"follow_node": follow_fighter,
				})
		"barrier_hex":
			var shield_sheet := PixelBattleVFX.get_hd2d_status_sheet("barrier_hex")
			if shield_sheet != null and is_inside_tree():
				_spawn_animated_vfx_sheet_3d(shield_sheet, Vector3(anchor.x, center_y, anchor.y), clampf(0.052 * r_scale, 0.046, 0.074), 0.54, Color(0.95, 0.99, 1.0, 0.60), false, Vector3.INF, 12, 0, 3, true, follow_fighter, Vector3(0.0, center_y, 0.0))
			else:
				var bsp := Sprite3D.new()
				bsp.texture = PixelBattleVFX.get_guard_hex_texture(origin_xz.x <= 0.0)
				bsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				bsp.shaded = false
				bsp.double_sided = true
				bsp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				bsp.pixel_size = 0.044
				bsp.render_priority = 8
				bsp.position = Vector3(origin_xz.x, 1.02, origin_xz.y + 0.36)
				bsp.modulate = ring_col.lightened(0.18)
				bsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_vfx_root.add_child(bsp)
				_burst_nodes.append({ "node": bsp, "t": 0.0, "dur": 0.44, "is_sprite": true })
		"weather_call":
			# Hand-crafted 4-frame mythic HD-2D sky-summon burst + rising elemental sparks (zero raw CylinderMesh!)
			var sky_sheet := PixelBattleVFX.get_hd2d_status_sheet("legendary")
			if sky_sheet != null and is_inside_tree():
				_spawn_animated_vfx_sheet_3d(sky_sheet, Vector3(anchor.x, 1.65, anchor.y), 0.048, 0.56, Color.WHITE.lerp(ring_col.lightened(0.35), 0.35), false, Vector3(anchor.x, 2.35, anchor.y), 12, 0, 3, true)
			var spks := PixelBattleVFX.spawn_pixel_spark_particles(_vfx_root, Vector3(origin_xz.x, 1.35, origin_xz.y), ring_col, 16, elem)
			spks.gravity = Vector3(0.0, 2.6, 0.0)
			_burst_nodes.append({ "node": spks, "t": 0.0, "dur": 0.55, "is_sprite": false })
		"hazard_drop":
			var h_kind := "hazard_rock"
			var hl := hazard_id.strip_edges().to_lower()
			if hl.contains("toxic"):
				h_kind = "hazard_toxic"
			elif hl.contains("web"):
				h_kind = "hazard_web"
			elif hl.contains("spike"):
				h_kind = "hazard_spike"
			var h_tex := PixelBattleVFX.get_status_particle_texture(h_kind, col)
			for i in range(5):
				var sp := Sprite3D.new()
				sp.texture = h_tex
				sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sp.shaded = false
				sp.double_sided = true
				sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				sp.pixel_size = 0.034
				sp.render_priority = 8
				sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var spread_off := Vector2((float(i) - 2.0) * 0.48, ((float(i % 2) - 0.5) * 0.85))
				var p0 := Vector3(origin_xz.x, 1.05, origin_xz.y)
				var p1 := Vector3(target_xz.x + spread_off.x, 0.24, target_xz.y + spread_off.y)
				sp.position = p0
				_vfx_root.add_child(sp)
				_burst_nodes.append({
					"node": sp,
					"t": 0.0,
					"dur": 0.44 + float(i) * 0.04,
					"is_arc_drop": true,
					"p0": p0,
					"p1": p1,
					"arc_h": 1.65 + float(i % 2) * 0.35,
				})
		_:
			var spks2 := PixelBattleVFX.spawn_pixel_spark_particles(_vfx_root, Vector3(anchor.x, 0.72, anchor.y), ring_col, 14, elem)
			spks2.gravity = Vector3(0.0, 1.2, 0.0)
			_burst_nodes.append({ "node": spks2, "t": 0.0, "dur": 0.50, "is_sprite": false })


func spawn_move_signature_vfx(
	action_style: String,
	origin_xz: Vector2,
	target_xz: Vector2,
	dir_xz: Vector2,
	color: Color,
	element_type: String = "",
	move_id: String = ""
) -> void:
	## Distinct, clearly animated 3D HD-2D nearest-neighbor pixel-art move VFX so every attack
	## (Bite, Claw, Slash, Beam, Elemental Projectile, Ground Burst, Kinetic Slam) is instantly readable!
	if _vfx_root == null or not is_inside_tree():
		return
	var st := action_style.strip_edges().to_lower()
	var elem := element_type.strip_edges().to_lower()
	var full_anim := (TrainerSettings == null or TrainerSettings.battle_animations_enabled)
	var d_vec := target_xz - origin_xz
	if d_vec.length_squared() < 0.04:
		d_vec = dir_xz if dir_xz.length_squared() > 0.01 else Vector2(1.0, 0.0)
	var d_norm := d_vec.normalized()

	match st:
		"bite", "claw", "slash", "slam":
			# Hand-crafted 4-frame HD-2D animated combat sprite sheet directly across the target!
			var act_sheet := PixelBattleVFX.get_hd2d_action_sheet(st)
			var flip_act := d_norm.x < 0.0
			var act_tint := Color.WHITE
			if st in ["claw", "slash"] and not elem.is_empty() and elem != "normal":
				act_tint = Color.WHITE.lerp(color.lightened(0.32), 0.34)
			var p_start := Vector3(target_xz.x - d_norm.x * 0.28, 1.12, target_xz.y + 0.42)
			var p_end := Vector3(target_xz.x + d_norm.x * 0.16, 1.00, target_xz.y + 0.42)
			if st == "bite":
				p_start = Vector3(target_xz.x, 1.14, target_xz.y + 0.44)
				p_end = Vector3(target_xz.x, 1.02, target_xz.y + 0.44)
			if act_sheet != null:
				var px_sz := 0.038 if st in ["bite", "claw"] else 0.036
				_spawn_animated_vfx_sheet_3d(act_sheet, p_start, px_sz, 0.36, act_tint, flip_act, p_end, 12, 0, 3, true)
			if full_anim:
				# Crisp elemental hit sparks & flash without obscuring the crisp physical animation
				var spks := PixelBattleVFX.spawn_pixel_spark_particles(_vfx_root, Vector3(target_xz.x, 1.02, target_xz.y + 0.32), color, 14, elem)
				_burst_nodes.append({ "node": spks, "t": 0.0, "dur": 0.42, "is_sprite": false })
				var fl := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(target_xz.x, 1.15, target_xz.y + 0.2), color, 3.2, 6.0)
				_burst_nodes.append({ "node": fl, "t": 0.0, "dur": 0.26, "is_light": true, "base_energy": fl.light_energy })

		"beam":
			# Seamless scrolling hand-crafted HD-2D elemental beam torrent stretching caster -> target!
			var dist_m := clampf(origin_xz.distance_to(target_xz), 1.4, 14.0)
			var mid_xz := (origin_xz + target_xz) * 0.5
			var beam_mi := MeshInstance3D.new()
			beam_mi.name = "MoveBeamVFX"
			var qm := QuadMesh.new()
			qm.size = Vector2(dist_m, 1.36)
			beam_mi.mesh = qm
			var yaw := atan2(-d_norm.y, d_norm.x)
			beam_mi.position = Vector3(mid_xz.x, 1.08, mid_xz.y + 0.24)
			beam_mi.rotation = Vector3(-0.32, yaw, 0.0)
			var bmat := StandardMaterial3D.new()
			var btex := PixelBattleVFX.get_hd2d_beam_texture(elem, color)
			if btex == null:
				btex = PixelBattleVFX.get_beam_texture(color, elem)
			var btint := PixelBattleVFX.get_hd2d_element_tint(elem, color, true)
			bmat.albedo_texture = btex
			bmat.albedo_color = btint
			bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
			bmat.no_depth_test = true
			bmat.render_priority = 11
			bmat.uv1_scale = Vector3(clampf(dist_m * 0.36, 1.0, 3.5), 1.0, 1.0)
			bmat.emission_enabled = true
			bmat.emission_texture = btex
			bmat.emission_energy_multiplier = 1.45
			beam_mi.material_override = bmat
			beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam_mi.scale = Vector3(0.15, 0.35, 1.0)
			_vfx_root.add_child(beam_mi)
			var tw := beam_mi.create_tween()
			tw.tween_property(beam_mi, "scale", Vector3(1.04, 1.12, 1.0), 0.11).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_method(func(u: float) -> void:
				if is_instance_valid(bmat):
					bmat.uv1_offset.x = -u * 2.4
			, 0.0, 1.0, 0.28)
			tw.tween_property(beam_mi, "scale:y", 0.05, 0.12)
			tw.tween_callback(beam_mi.queue_free)
			var el_sheet := PixelBattleVFX.get_hd2d_element_sheet(elem, color)
			var el_tint := PixelBattleVFX.get_hd2d_element_tint(elem, color, false)
			if el_sheet != null:
				_spawn_animated_vfx_sheet_3d(el_sheet, Vector3(origin_xz.x + d_norm.x * 0.45, 1.08, origin_xz.y + 0.36), 0.024, 0.32, el_tint, d_norm.x < 0.0, Vector3.INF, 10, 0, 2)
			if full_anim:
				spawn_impact_burst(target_xz, color, 1.05, elem, d_norm, true)

		"projectile", "barrage":
			# 1 to 3 animated hand-crafted HD-2D elemental projectiles (Frames 0->1 in flight, 2->3 impact burst!)
			var count := 3 if st == "barrage" else (2 if elem in ["fire", "water", "grass", "electric"] else 1)
			var ptex := PixelBattleVFX.get_hd2d_element_sheet(elem, color)
			var ptint := PixelBattleVFX.get_hd2d_element_tint(elem, color, false)
			var is_hd2d_sheet := (ptex != null)
			if not is_hd2d_sheet:
				ptex = PixelBattleVFX.get_projectile_texture(color, elem, move_id)
			var perp := Vector2(-d_norm.y, d_norm.x)
			for i in range(count):
				var psp := Sprite3D.new()
				psp.name = "MoveProjVFX_%d" % i
				psp.texture = ptex
				if is_hd2d_sheet:
					psp.hframes = 4
					psp.vframes = 1
					psp.frame = 0
					psp.modulate = ptint
					psp.flip_h = (d_norm.x < 0.0)
				psp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				psp.shaded = false
				psp.double_sided = true
				psp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				psp.no_depth_test = true
				psp.pixel_size = (0.028 if count == 1 else 0.024) if is_hd2d_sheet else (0.044 if count == 1 else 0.036)
				psp.render_priority = 12
				psp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var lat := (float(i) - float(count - 1) * 0.5) * 0.42
				var p_start := Vector3(origin_xz.x + d_norm.x * 0.45 + perp.x * lat, 1.08 + float(i % 2) * 0.14, origin_xz.y + d_norm.y * 0.45 + perp.y * lat + 0.34)
				var p_end := Vector3(target_xz.x + perp.x * lat * 0.35, 1.00, target_xz.y + perp.y * lat * 0.35 + 0.34)
				psp.position = p_start
				psp.visible = (i == 0)
				_vfx_root.add_child(psp)
				var delay := float(i) * 0.06
				var travel := 0.24
				var tw := psp.create_tween()
				if delay > 0.0:
					tw.tween_interval(delay)
					tw.tween_callback(func() -> void:
						if is_instance_valid(psp):
							psp.visible = true
					)
				tw.tween_method(func(u: float) -> void:
					if not is_instance_valid(psp):
						return
					var p := p_start.lerp(p_end, u)
					p.y += sin(u * PI) * (0.48 if elem in ["rock", "ground", "grass"] else 0.22)
					psp.position = p
					psp.scale = Vector3.ONE * lerpf(0.88, 1.18, sin(u * PI))
					if is_hd2d_sheet:
						psp.frame = 0 if u < 0.45 else 1
				, 0.0, 1.0, travel)
				var cap_idx := i
				tw.tween_callback(func() -> void:
					if cap_idx == 0 and is_instance_valid(self):
						spawn_impact_burst(target_xz, color, 0.96, elem, d_norm, true)
					if is_instance_valid(psp):
						psp.queue_free()
				)

		"aoe_area":
			# PB Ranked radial AoE eruption right around the CASTER (origin_xz), NEVER teleporting onto the enemy!
			var aoe_sheet := PixelBattleVFX.get_hd2d_element_sheet(elem, color)
			var aoe_tint := PixelBattleVFX.get_hd2d_element_tint(elem, color, false)
			var is_dbl_aoe := is_instance_valid(_pb_engine) and _pb_engine.is_doubles()
			var aoe_rad := 3.85 if is_dbl_aoe else 3.35
			# Expanding ground shockwave / seismic ring centered on caster matching the exact PB Ranked hitbox area!
			var aoe_ring := MeshInstance3D.new()
			var aoe_qm := QuadMesh.new()
			aoe_qm.size = Vector2(aoe_rad * 1.12, aoe_rad * 1.12)
			aoe_ring.mesh = aoe_qm
			aoe_ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			aoe_ring.position = Vector3(origin_xz.x, 0.062, origin_xz.y)
			var aoe_rmat := StandardMaterial3D.new()
			var aoe_rtex := PixelBattleVFX.get_spread_ring_texture(color, elem, move_id)
			aoe_rmat.albedo_texture = aoe_rtex
			aoe_rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			aoe_rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			aoe_rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			aoe_rmat.emission_enabled = true
			aoe_rmat.emission_texture = aoe_rtex
			aoe_rmat.emission_energy_multiplier = 1.55
			aoe_rmat.render_priority = 3
			aoe_ring.material_override = aoe_rmat
			aoe_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			aoe_ring.scale = Vector3(0.28, 1.0, 0.28)
			_vfx_root.add_child(aoe_ring)
			_burst_nodes.append({ "node": aoe_ring, "t": 0.0, "dur": 0.48, "is_ring": true, "mat": aoe_rmat })

			# Radial ring of 6 hand-crafted HD-2D 4-frame elemental eruptions around the caster's AoE zone!
			if aoe_sheet != null:
				var ring_r := aoe_rad * 0.56
				for ri in range(6):
					var ang := (float(ri) / 6.0) * TAU + 0.28
					var ox := origin_xz.x + cos(ang) * ring_r
					var oz := origin_xz.y + sin(ang) * ring_r * 0.80
					var flip_e := cos(ang) < 0.0
					var prio := 10 if sin(ang) < 0.0 else 12
					_spawn_animated_vfx_sheet_3d(aoe_sheet, Vector3(ox, 1.06, oz), 0.036, 0.46, aoe_tint, flip_e, Vector3.INF, prio, 0, 3, true)
			var aoe_fl := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(origin_xz.x, 1.25, origin_xz.y), color, 3.8, 7.8)
			_burst_nodes.append({ "node": aoe_fl, "t": 0.0, "dur": 0.36, "is_light": true, "base_energy": aoe_fl.light_energy })
			if full_anim:
				var aoe_spks := PixelBattleVFX.spawn_pixel_spark_particles(_vfx_root, Vector3(origin_xz.x, 0.90, origin_xz.y), color, 20, elem)
				aoe_spks.spread = 180.0
				aoe_spks.initial_velocity_min = 2.6
				aoe_spks.initial_velocity_max = 5.4
				_burst_nodes.append({ "node": aoe_spks, "t": 0.0, "dur": 0.50, "is_sprite": false })

		_:
			# Full 4-frame elemental nova / quake / bolt eruption directly on target!
			var burst_sheet := PixelBattleVFX.get_hd2d_element_sheet(elem, color)
			var burst_follow := _find_nearest_fighter_at(target_xz, 2.0)
			var burst_y := burst_follow.get_vfx_center_y() if is_instance_valid(burst_follow) else 1.14
			if burst_sheet != null:
				_spawn_animated_vfx_sheet_3d(burst_sheet, Vector3(target_xz.x, burst_y, target_xz.y), 0.044, 0.44, PixelBattleVFX.get_hd2d_element_tint(elem, color, false), d_norm.x < 0.0, Vector3.INF, 12, 0, 3, true, burst_follow, Vector3(0.0, burst_y, 0.0))
				var fl2 := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(target_xz.x, 1.18, target_xz.y + 0.20), color, 3.6, 6.5)
				_burst_nodes.append({ "node": fl2, "t": 0.0, "dur": 0.30, "is_light": true, "base_energy": fl2.light_energy })
				if full_anim:
					var spks3 := PixelBattleVFX.spawn_pixel_spark_particles(_vfx_root, Vector3(target_xz.x, 1.04, target_xz.y + 0.32), color, 16, elem)
					_burst_nodes.append({ "node": spks3, "t": 0.0, "dur": 0.46, "is_sprite": false })
			else:
				spawn_impact_burst(origin_xz, color.lightened(0.24), 0.55, elem, d_norm, false)
				spawn_impact_burst(target_xz, color, 1.08, elem, d_norm, true)


# ==============================================================================
# CINEMATIC 3D HD-2D LEGENDARY & ICONIC SIGNATURE MOVE CHOREOGRAPHY ENGINE
# ==============================================================================
const CINEMATIC_SIG_PROFILES: Dictionary = {
	# 1. Temporal Rift (Dialga, Ambrix, Iron Crown)
	"roar_of_time":               { "arch": "temporal_rift", "c1": "#E8FCFF", "c2": "#4CC8FF", "c3": "#F4C244", "elem": "dragon", "dim": 0.48, "scar": "crack" },
	"roar_of_time_dark":          { "arch": "temporal_rift", "c1": "#FFE0D8", "c2": "#FF4838", "c3": "#54D8FF", "elem": "dragon", "dim": 0.42, "scar": "scorch" },
	"epoch_stasis":               { "arch": "temporal_rift", "c1": "#FFF8D0", "c2": "#FFB838", "c3": "#58F2D8", "elem": "psychic", "dim": 0.52, "scar": "crack" },
	"tachyon_cutter":             { "arch": "temporal_rift", "c1": "#F2FFFF", "c2": "#64D8FF", "c3": "#3868E8", "elem": "steel", "dim": 0.62, "scar": "crack" },

	# 2. Spatial Rend & Sacred Dimensional Blades (Palkia, Hoopa, Zacian, Keldeo, Swords of Justice, Iron Leaves/Boulder, Sceptile/Weavile/Kingler)
	"spacial_rend":               { "arch": "spatial_rend", "c1": "#FFF0FA", "c2": "#FF56C8", "c3": "#8A38F0", "elem": "psychic", "dim": 0.46, "scar": "scorch" },
	"hyperspace_hole":            { "arch": "spatial_rend", "c1": "#FFF6C8", "c2": "#D46BFF", "c3": "#FFCC38", "elem": "psychic", "dim": 0.48, "scar": "scorch" },
	"hyperspace_fury":            { "arch": "spatial_rend", "c1": "#FFE8C8", "c2": "#B838FF", "c3": "#FF4868", "elem": "dark", "dim": 0.44, "scar": "scorch" },
	"behemoth_blade":             { "arch": "spatial_rend", "c1": "#F4FFFF", "c2": "#56CCFF", "c3": "#FFE268", "elem": "steel", "dim": 0.52, "scar": "crack" },
	"secret_sword":               { "arch": "spatial_rend", "c1": "#F4FFFF", "c2": "#58E4FF", "c3": "#2480E8", "elem": "water", "dim": 0.58, "scar": "water_splash" },
	"sacred_sword":               { "arch": "spatial_rend", "c1": "#F4FFFF", "c2": "#6CE8FF", "c3": "#FFE068", "elem": "steel", "dim": 0.62, "scar": "crack" },
	"psyblade":                   { "arch": "spatial_rend", "c1": "#FFF0FA", "c2": "#FF64C8", "c3": "#48E4B8", "elem": "psychic", "dim": 0.58, "scar": "scorch" },
	"mighty_cleave":              { "arch": "spatial_rend", "c1": "#F2FFFF", "c2": "#70F4FF", "c3": "#D4A448", "elem": "rock", "dim": 0.56, "scar": "crack" },
	"leaf_blade":                 { "arch": "spatial_rend", "c1": "#F0FFF2", "c2": "#48E874", "c3": "#1A9642", "elem": "grass", "dim": 0.72, "scar": "crack" },
	"night_slash":                { "arch": "spatial_rend", "c1": "#EED8FF", "c2": "#8A4CE8", "c3": "#2C144A", "elem": "dark", "dim": 0.68, "scar": "scorch" },
	"crabhammer":                 { "arch": "spatial_rend", "c1": "#F0FFFF", "c2": "#46B8FF", "c3": "#1864C8", "elem": "water", "dim": 0.72, "scar": "water_splash" },
	"bone_sabre_cleave":          { "arch": "spatial_rend", "c1": "#FFE4EC", "c2": "#E83858", "c3": "#8824C8", "elem": "dark", "dim": 0.52, "scar": "crack" },

	# 3. Abyssal Shadow Dive (Giratina, Marshadow, Darkrai, Calyrex-Shadow, Zoroark, Pecharunt, Urshifu-Single, Ochregeist)
	"shadow_force":               { "arch": "abyssal_shadow_dive", "c1": "#F4DCFF", "c2": "#9C42FF", "c3": "#FF3854", "elem": "ghost", "dim": 0.36, "scar": "scorch", "vanish": true },
	"spectral_thief":             { "arch": "abyssal_shadow_dive", "c1": "#E8E0FF", "c2": "#8A5CFF", "c3": "#48F0B8", "elem": "ghost", "dim": 0.44, "scar": "scorch", "vanish": true },
	"dark_void":                  { "arch": "abyssal_shadow_dive", "c1": "#FFDCE8", "c2": "#7A34D8", "c3": "#E82848", "elem": "dark", "dim": 0.36, "scar": "scorch" },
	"astral_barrage":             { "arch": "abyssal_shadow_dive", "c1": "#E8F4FF", "c2": "#7C54FF", "c3": "#4CE4FF", "elem": "ghost", "dim": 0.42, "scar": "scorch" },
	"night_daze":                 { "arch": "abyssal_shadow_dive", "c1": "#FFDCE8", "c2": "#A834D8", "c3": "#E62854", "elem": "dark", "dim": 0.48, "scar": "scorch" },
	"malignant_chain":            { "arch": "abyssal_shadow_dive", "c1": "#F8E8FF", "c2": "#C458FF", "c3": "#581888", "elem": "poison", "dim": 0.48, "scar": "scorch" },
	"amber_requiem":              { "arch": "abyssal_shadow_dive", "c1": "#FFF2D0", "c2": "#C86EFF", "c3": "#F0A038", "elem": "ghost", "dim": 0.48, "scar": "scorch" },
	"wicked_blow":                { "arch": "abyssal_shadow_dive", "c1": "#FFD8E0", "c2": "#C8284C", "c3": "#341028", "elem": "dark", "dim": 0.46, "scar": "crack" },

	# 4. Celestial Judgment & Prismatic Sky-Pillars (Arceus, Terapagos, Necrozma, Lunala, Eternatus, Jirachi, Latios, Magearna, Genesect, Zygarde)
	"judgment":                   { "arch": "celestial_judgment", "c1": "#FFFDF0", "c2": "#FFE054", "c3": "#68E4FF", "elem": "psychic", "dim": 0.40, "scar": "scorch", "multitype": true },
	"tera_starstorm":             { "arch": "celestial_judgment", "c1": "#FFFFFF", "c2": "#68F4FF", "c3": "#FF84E8", "elem": "psychic", "dim": 0.42, "scar": "scorch" },
	"prismatic_laser":            { "arch": "celestial_judgment", "c1": "#FFFFFF", "c2": "#FF74E8", "c3": "#54E8FF", "elem": "psychic", "dim": 0.38, "scar": "scorch" },
	"light_that_burns_the_sky":   { "arch": "celestial_judgment", "c1": "#FFFCE0", "c2": "#FFD844", "c3": "#FF8830", "elem": "psychic", "dim": 0.34, "scar": "scorch" },
	"photon_geyser":              { "arch": "celestial_judgment", "c1": "#FFFCE8", "c2": "#74E8FF", "c3": "#C468FF", "elem": "psychic", "dim": 0.42, "scar": "scorch" },
	"doom_desire":                { "arch": "celestial_judgment", "c1": "#FFFCE6", "c2": "#FFE468", "c3": "#9CD8FF", "elem": "steel", "dim": 0.44, "scar": "scorch" },
	"luster_purge":               { "arch": "celestial_judgment", "c1": "#F6FFFF", "c2": "#A4F0FF", "c3": "#4888E8", "elem": "psychic", "dim": 0.50, "scar": "scorch" },
	"fleur_cannon":               { "arch": "celestial_judgment", "c1": "#FFF6FC", "c2": "#FF94DA", "c3": "#F4C448", "elem": "fairy", "dim": 0.48, "scar": "scorch" },
	"moongeist_beam":             { "arch": "celestial_judgment", "c1": "#F4E8FF", "c2": "#9C54FF", "c3": "#44C4FF", "elem": "ghost", "dim": 0.38, "scar": "scorch" },
	"eternabeam":                 { "arch": "celestial_judgment", "c1": "#FFE8FA", "c2": "#E038FF", "c3": "#FF2868", "elem": "dragon", "dim": 0.36, "scar": "scorch" },
	"dynamax_cannon":             { "arch": "celestial_judgment", "c1": "#FFE8F6", "c2": "#FF46B8", "c3": "#7828C8", "elem": "dragon", "dim": 0.42, "scar": "scorch" },
	"techno_blast":               { "arch": "celestial_judgment", "c1": "#F6F0FF", "c2": "#B47CFF", "c3": "#48D8FF", "elem": "electric", "dim": 0.48, "scar": "scorch" },
	"core_enforcer":              { "arch": "celestial_judgment", "c1": "#ECFFF4", "c2": "#48F090", "c3": "#38C8FF", "elem": "dragon", "dim": 0.44, "scar": "scorch" },

	# 5. Tectonic Cataclysm (Groudon, Zygarde, Diancie, Treasures of Ruin, Regigigas, Pyrodon, Chonk 2.0, Snorlax, Tyranitar, Bouffalant)
	"precipice_blades":           { "arch": "tectonic_cataclysm", "c1": "#FFF0C8", "c2": "#FF5618", "c3": "#C88838", "elem": "ground", "dim": 0.46, "scar": "crack", "aoe_ring": true },
	"thousand_arrows":            { "arch": "tectonic_cataclysm", "c1": "#ECFFF0", "c2": "#54E888", "c3": "#C8A448", "elem": "ground", "dim": 0.50, "scar": "crack" },
	"thousand_waves":             { "arch": "tectonic_cataclysm", "c1": "#E8FFF0", "c2": "#48E488", "c3": "#209858", "elem": "ground", "dim": 0.52, "scar": "crack" },
	"lands_wrath":                { "arch": "tectonic_cataclysm", "c1": "#F2FFF4", "c2": "#62E87A", "c3": "#D4A438", "elem": "ground", "dim": 0.50, "scar": "crack" },
	"ruination":                  { "arch": "tectonic_cataclysm", "c1": "#F4E4FF", "c2": "#A848FF", "c3": "#FF4868", "elem": "dark", "dim": 0.44, "scar": "crack" },
	"diamond_storm":              { "arch": "tectonic_cataclysm", "c1": "#FFFFFF", "c2": "#FFA8EC", "c3": "#88E4FF", "elem": "ice", "dim": 0.50, "scar": "crack", "aoe_ring": true },
	"caldera_collapse":           { "arch": "tectonic_cataclysm", "c1": "#FFF0C0", "c2": "#FF4818", "c3": "#B82810", "elem": "fire", "dim": 0.44, "scar": "scorch" },
	"crush_grip":                 { "arch": "tectonic_cataclysm", "c1": "#FFF6D4", "c2": "#F4C244", "c3": "#C87828", "elem": "rock", "dim": 0.52, "scar": "crack" },
	"tectonic_belly_flop":        { "arch": "tectonic_cataclysm", "c1": "#FFF4D0", "c2": "#E8B84B", "c3": "#C87828", "elem": "ground", "dim": 0.56, "scar": "crack" },
	"stone_edge":                 { "arch": "tectonic_cataclysm", "c1": "#FFF2D4", "c2": "#D8B468", "c3": "#8C6834", "elem": "rock", "dim": 0.68, "scar": "crack" },
	"head_charge":                { "arch": "tectonic_cataclysm", "c1": "#FFF4DA", "c2": "#F2D2A4", "c3": "#B88444", "elem": "rock", "dim": 0.68, "scar": "crack" },
	"giga_impact":                { "arch": "tectonic_cataclysm", "c1": "#FFFCE0", "c2": "#FFD668", "c3": "#E86820", "elem": "fire", "dim": 0.52, "scar": "crack" },

	# 6. Abyssal Maelstrom (Kyogre, Blastoise, Volcanion, Walking Wake, Urshifu-Rapid, Swampert, Enhydrug)
	"origin_pulse":               { "arch": "abyssal_maelstrom", "c1": "#F4FEFF", "c2": "#3CD4FF", "c3": "#125CE0", "elem": "water", "dim": 0.46, "scar": "water_splash", "aoe_ring": true },
	"hydro_cannon":               { "arch": "abyssal_maelstrom", "c1": "#F0FFFF", "c2": "#28A8FF", "c3": "#1044A8", "elem": "water", "dim": 0.50, "scar": "water_splash" },
	"steam_eruption":             { "arch": "abyssal_maelstrom", "c1": "#F4FFFF", "c2": "#7CE4FF", "c3": "#FF6848", "elem": "water", "dim": 0.48, "scar": "water_splash" },
	"hydro_steam":                { "arch": "abyssal_maelstrom", "c1": "#F0FFFF", "c2": "#54E4FF", "c3": "#1888D8", "elem": "water", "dim": 0.54, "scar": "water_splash" },
	"surging_strikes":            { "arch": "abyssal_maelstrom", "c1": "#F0FFFF", "c2": "#38B8FF", "c3": "#1054C8", "elem": "water", "dim": 0.54, "scar": "water_splash" },
	"muddy_water":                { "arch": "abyssal_maelstrom", "c1": "#E8F4F8", "c2": "#5494B8", "c3": "#386478", "elem": "water", "dim": 0.64, "scar": "water_splash", "aoe_ring": true },
	"heart_wave_splash":          { "arch": "abyssal_maelstrom", "c1": "#FFF0F8", "c2": "#FF8EC6", "c3": "#48C8FF", "elem": "water", "dim": 0.56, "scar": "water_splash" },

	# 7. Sky Ascension Meteor Dive (Rayquaza, Solgaleo, Koraidon, Miraidon, Victini, Pikachu, Zamazenta, Metagross, Garchomp, Dragonite)
	"dragon_ascent":              { "arch": "sky_ascension_meteor", "c1": "#FFFCE6", "c2": "#34F084", "c3": "#FFE048", "elem": "dragon", "dim": 0.42, "scar": "crack", "vanish": true },
	"sunsteel_strike":            { "arch": "sky_ascension_meteor", "c1": "#FFFCE4", "c2": "#FFB834", "c3": "#FF5618", "elem": "fire", "dim": 0.44, "scar": "scorch" },
	"collision_course":           { "arch": "sky_ascension_meteor", "c1": "#FFF0D8", "c2": "#FF5430", "c3": "#FFCC38", "elem": "fire", "dim": 0.46, "scar": "crack" },
	"electro_drift":              { "arch": "sky_ascension_meteor", "c1": "#F0FFFF", "c2": "#54E0FF", "c3": "#9C54FF", "elem": "electric", "dim": 0.46, "scar": "scorch" },
	"volt_tackle":                { "arch": "sky_ascension_meteor", "c1": "#FFFCE0", "c2": "#FFEE38", "c3": "#FF9818", "elem": "electric", "dim": 0.50, "scar": "scorch" },
	"v_create":                   { "arch": "sky_ascension_meteor", "c1": "#FFF8D0", "c2": "#FF5218", "c3": "#FFE038", "elem": "fire", "dim": 0.42, "scar": "scorch" },
	"behemoth_bash":              { "arch": "sky_ascension_meteor", "c1": "#FFE8EE", "c2": "#FF4870", "c3": "#FFD854", "elem": "steel", "dim": 0.50, "scar": "crack" },
	"meteor_mash":                { "arch": "sky_ascension_meteor", "c1": "#F4F8FF", "c2": "#90C4FF", "c3": "#FFD868", "elem": "steel", "dim": 0.60, "scar": "crack" },
	"dragon_rush":                { "arch": "sky_ascension_meteor", "c1": "#ECE8FF", "c2": "#6C58FF", "c3": "#FF4888", "elem": "dragon", "dim": 0.58, "scar": "crack" },
	"extreme_speed":              { "arch": "sky_ascension_meteor", "c1": "#FFFFFF", "c2": "#FFE888", "c3": "#70D8FF", "elem": "flying", "dim": 0.68, "scar": "crack" },

	# 8. Sacred Phoenix Inferno (Ho-Oh, Reshiram, Charizard, Heatran, Victini, Gouging Fire, Volcarona, Amber Epoch Fire Legends)
	"sacred_fire":                { "arch": "sacred_phoenix_inferno", "c1": "#FFF6C8", "c2": "#FF6420", "c3": "#E62028", "elem": "fire", "dim": 0.46, "scar": "scorch" },
	"sacred_fire_plus":           { "arch": "sacred_phoenix_inferno", "c1": "#FFF6C8", "c2": "#FF4824", "c3": "#C81448", "elem": "fire", "dim": 0.42, "scar": "scorch" },
	"blue_flare":                 { "arch": "sacred_phoenix_inferno", "c1": "#F0FFFF", "c2": "#44C8FF", "c3": "#1858E8", "elem": "fire", "dim": 0.44, "scar": "scorch" },
	"fusion_flare":               { "arch": "sacred_phoenix_inferno", "c1": "#FFF8D8", "c2": "#FF7828", "c3": "#D82814", "elem": "fire", "dim": 0.46, "scar": "scorch" },
	"blast_burn":                 { "arch": "sacred_phoenix_inferno", "c1": "#FFF4C4", "c2": "#FF4618", "c3": "#A81410", "elem": "fire", "dim": 0.46, "scar": "scorch" },
	"magma_storm":                { "arch": "sacred_phoenix_inferno", "c1": "#FFF0C4", "c2": "#FF4C18", "c3": "#981C10", "elem": "fire", "dim": 0.48, "scar": "scorch" },
	"searing_shot":               { "arch": "sacred_phoenix_inferno", "c1": "#FFF0C0", "c2": "#FF6820", "c3": "#D82818", "elem": "fire", "dim": 0.50, "scar": "scorch" },
	"burning_bulwark":            { "arch": "sacred_phoenix_inferno", "c1": "#FFF3B0", "c2": "#FF7B00", "c3": "#D92638", "elem": "fire", "dim": 0.56, "scar": "scorch", "self_centered": true },
	"fiery_dance":                { "arch": "sacred_phoenix_inferno", "c1": "#FFF4CC", "c2": "#FF7424", "c3": "#FFD848", "elem": "fire", "dim": 0.62, "scar": "scorch" },
	"primordial_tri_flare":       { "arch": "sacred_phoenix_inferno", "c1": "#FFFCE0", "c2": "#FF6820", "c3": "#48E4FF", "elem": "fire", "dim": 0.40, "scar": "scorch" },
	"impact_winter":              { "arch": "sacred_phoenix_inferno", "c1": "#FFE4DC", "c2": "#FF4830", "c3": "#9B48FF", "elem": "fire", "dim": 0.42, "scar": "scorch" },
	"bio_plasma_scream":          { "arch": "sacred_phoenix_inferno", "c1": "#FFF0CC", "c2": "#FF5A1F", "c3": "#C82858", "elem": "fire", "dim": 0.48, "scar": "scorch" },

	# 9. Storm Cage Thunder (Regieleki, Zekrom, Raging Bolt, Zeraora, Thundurus, Fulguiraptor)
	"thunder_cage":               { "arch": "storm_cage_thunder", "c1": "#FFFCE0", "c2": "#FFE838", "c3": "#3CE4FF", "elem": "electric", "dim": 0.46, "scar": "scorch" },
	"bolt_strike":                { "arch": "storm_cage_thunder", "c1": "#F0FFFF", "c2": "#4CE0FF", "c3": "#FFE438", "elem": "electric", "dim": 0.44, "scar": "scorch" },
	"fusion_bolt":                { "arch": "storm_cage_thunder", "c1": "#F0FFFF", "c2": "#54E4FF", "c3": "#1864D8", "elem": "electric", "dim": 0.48, "scar": "scorch" },
	"thunderclap":                { "arch": "storm_cage_thunder", "c1": "#FFFCE4", "c2": "#FFE842", "c3": "#58C8FF", "elem": "electric", "dim": 0.50, "scar": "scorch" },
	"plasma_fists":               { "arch": "storm_cage_thunder", "c1": "#F0FFFF", "c2": "#54F0FF", "c3": "#FFE438", "elem": "electric", "dim": 0.50, "scar": "scorch" },
	"wildbolt_storm":             { "arch": "storm_cage_thunder", "c1": "#FFFCE0", "c2": "#FFE644", "c3": "#38A8FF", "elem": "electric", "dim": 0.48, "scar": "scorch" },
	"voltaic_ambush":             { "arch": "storm_cage_thunder", "c1": "#FFFCE0", "c2": "#FFE438", "c3": "#48E4FF", "elem": "electric", "dim": 0.50, "scar": "scorch" },

	# 10. Glacial Cathedral (Kyurem, Calyrex-Ice, Lapras, Glaciomast, Crystal Onix)
	"glaciate":                   { "arch": "glacial_cathedral", "c1": "#FFFFFF", "c2": "#7CEEFF", "c3": "#2C78E8", "elem": "ice", "dim": 0.50, "scar": "water_splash" },
	"freeze_shock":               { "arch": "glacial_cathedral", "c1": "#FFFFFF", "c2": "#68E8FF", "c3": "#FFE448", "elem": "ice", "dim": 0.44, "scar": "water_splash" },
	"ice_burn":                   { "arch": "glacial_cathedral", "c1": "#FFFFFF", "c2": "#80F0FF", "c3": "#FF6830", "elem": "ice", "dim": 0.44, "scar": "water_splash" },
	"glacial_lance":              { "arch": "glacial_cathedral", "c1": "#FFFFFF", "c2": "#88F4FF", "c3": "#286CE8", "elem": "ice", "dim": 0.44, "scar": "water_splash" },
	"sheer_cold":                 { "arch": "glacial_cathedral", "c1": "#FFFFFF", "c2": "#7CF4FF", "c3": "#2878D8", "elem": "ice", "dim": 0.46, "scar": "water_splash" },
	"permafrost_maelstrom":       { "arch": "glacial_cathedral", "c1": "#FFFFFF", "c2": "#74E8FF", "c3": "#1E58C8", "elem": "ice", "dim": 0.46, "scar": "water_splash" },
	"crystal_avalanche":          { "arch": "glacial_cathedral", "c1": "#FFFFFF", "c2": "#90E0EF", "c3": "#3A86FF", "elem": "ice", "dim": 0.52, "scar": "crack" },

	# 11. Draconic Cataclysm (Regidrago, Yveltal, Hydreigon, Haxorus, Amber Epoch Apex Dragons)
	"dragon_energy":              { "arch": "draconic_cataclysm", "c1": "#FFE4EC", "c2": "#FF3864", "c3": "#6C1C88", "elem": "dragon", "dim": 0.42, "scar": "scorch" },
	"draco_meteor":               { "arch": "draconic_cataclysm", "c1": "#FFF2D8", "c2": "#FF7438", "c3": "#8848FF", "elem": "dragon", "dim": 0.46, "scar": "crack" },
	"oblivion_wing":              { "arch": "draconic_cataclysm", "c1": "#FFE0E4", "c2": "#E63946", "c3": "#241028", "elem": "dark", "dim": 0.42, "scar": "scorch" },
	"outrage":                    { "arch": "draconic_cataclysm", "c1": "#FFE8DC", "c2": "#FF5638", "c3": "#7C38E8", "elem": "dragon", "dim": 0.56, "scar": "crack" },
	"extinction_fang":            { "arch": "draconic_cataclysm", "c1": "#FFF0D0", "c2": "#FF5428", "c3": "#A82848", "elem": "dragon", "dim": 0.48, "scar": "crack" },
	"geyserwind_tempest":         { "arch": "draconic_cataclysm", "c1": "#F2FFFF", "c2": "#58E8C8", "c3": "#F4B438", "elem": "flying", "dim": 0.48, "scar": "crack" },
	"primal_covenant":            { "arch": "draconic_cataclysm", "c1": "#FFFCE0", "c2": "#FFE066", "c3": "#FF6828", "elem": "dragon", "dim": 0.40, "scar": "scorch" },
	"bio_titan_barrage":          { "arch": "draconic_cataclysm", "c1": "#E8FFF0", "c2": "#68FF9E", "c3": "#B83888", "elem": "dragon", "dim": 0.46, "scar": "scorch" },

	# 12. Psychic Supernova & Aura Orbs (Mewtwo, Deoxys, Lucario, Latias, Shadow Lugia, Alakazam, Porygon-Z)
	"psystrike":                  { "arch": "psychic_supernova", "c1": "#FFF0FC", "c2": "#D858FF", "c3": "#6C28D8", "elem": "psychic", "dim": 0.46, "scar": "scorch" },
	"psystrike_barrier":          { "arch": "psychic_supernova", "c1": "#F4DCFF", "c2": "#B458FF", "c3": "#68C4FF", "elem": "psychic", "dim": 0.46, "scar": "scorch" },
	"psycho_boost":               { "arch": "psychic_supernova", "c1": "#FFFCE0", "c2": "#FF4CA8", "c3": "#FFD84A", "elem": "psychic", "dim": 0.44, "scar": "scorch" },
	"aura_sphere":                { "arch": "psychic_supernova", "c1": "#F0FFFF", "c2": "#48C8FF", "c3": "#2858E8", "elem": "psychic", "dim": 0.58, "scar": "scorch" },
	"mist_ball":                  { "arch": "psychic_supernova", "c1": "#FFF6FC", "c2": "#FF9CE8", "c3": "#B458C8", "elem": "psychic", "dim": 0.54, "scar": "scorch" },
	"psyshock":                   { "arch": "psychic_supernova", "c1": "#FFF0FC", "c2": "#E068FF", "c3": "#8848E8", "elem": "psychic", "dim": 0.64, "scar": "scorch" },
	"tri_attack":                 { "arch": "psychic_supernova", "c1": "#FFF8D8", "c2": "#FF6838", "c3": "#48D8FF", "elem": "electric", "dim": 0.62, "scar": "scorch" },
	"shadow_blast":               { "arch": "psychic_supernova", "c1": "#F0DCFF", "c2": "#9E34E8", "c3": "#2C1048", "elem": "dark", "dim": 0.44, "scar": "scorch" },
	"psychic_overload":           { "arch": "psychic_supernova", "c1": "#F4E0FF", "c2": "#9D4EDD", "c3": "#FF64C8", "elem": "psychic", "dim": 0.48, "scar": "scorch" },

	# 13. Verdant Storm & Harmonic Vortex (Lugia, Xerneas, Venusaur, Shaymin, Ogerpon, Meloetta, Zarude, Cresselia, Tapus, Forces of Nature, Manaphy, Sylvasaur, Aetherwing)
	"aeroblast":                  { "arch": "verdant_storm_harmony", "c1": "#F4FFFF", "c2": "#8CE4FF", "c3": "#3878E8", "elem": "flying", "dim": 0.48, "scar": "crack" },
	"frenzy_plant":               { "arch": "verdant_storm_harmony", "c1": "#F0FFF2", "c2": "#3CE462", "c3": "#146828", "elem": "grass", "dim": 0.50, "scar": "crack" },
	"seed_flare":                 { "arch": "verdant_storm_harmony", "c1": "#F6FFF0", "c2": "#68F078", "c3": "#FF9CE0", "elem": "grass", "dim": 0.50, "scar": "water_splash" },
	"ivy_cudgel":                 { "arch": "verdant_storm_harmony", "c1": "#F2FFF4", "c2": "#54E878", "c3": "#FFE048", "elem": "grass", "dim": 0.54, "scar": "crack" },
	"jungle_healing":             { "arch": "verdant_storm_harmony", "c1": "#F0FFF4", "c2": "#58F088", "c3": "#FFE878", "elem": "grass", "dim": 0.62, "scar": "", "self_centered": true, "heal_sheet": true },
	"geomancy":                   { "arch": "verdant_storm_harmony", "c1": "#FFF6FF", "c2": "#FF8CE8", "c3": "#68E8FF", "elem": "fairy", "dim": 0.48, "scar": "", "self_centered": true, "buff_sheet": true },
	"relic_song":                 { "arch": "verdant_storm_harmony", "c1": "#FFF8EE", "c2": "#FF88D4", "c3": "#58E898", "elem": "fairy", "dim": 0.54, "scar": "" },
	"lunar_dance":                { "arch": "verdant_storm_harmony", "c1": "#FFF8FF", "c2": "#FFD6F8", "c3": "#88B8FF", "elem": "fairy", "dim": 0.50, "scar": "", "self_centered": true, "heal_sheet": true },
	"heart_swap":                 { "arch": "verdant_storm_harmony", "c1": "#FFF2FA", "c2": "#FF88D4", "c3": "#68D4FF", "elem": "fairy", "dim": 0.56, "scar": "" },
	"tail_glow":                  { "arch": "verdant_storm_harmony", "c1": "#FAFFE8", "c2": "#A8FF64", "c3": "#FFE848", "elem": "grass", "dim": 0.58, "scar": "", "self_centered": true, "buff_sheet": true },
	"natures_madness":            { "arch": "verdant_storm_harmony", "c1": "#FFFCE0", "c2": "#FFE048", "c3": "#FF78C8", "elem": "fairy", "dim": 0.48, "scar": "scorch" },
	"bleakwind_storm":            { "arch": "verdant_storm_harmony", "c1": "#F2FFFF", "c2": "#88E8FF", "c3": "#3888B8", "elem": "flying", "dim": 0.50, "scar": "crack" },
	"sandsear_storm":             { "arch": "verdant_storm_harmony", "c1": "#FFF0D4", "c2": "#F0A442", "c3": "#C85820", "elem": "ground", "dim": 0.50, "scar": "crack" },
	"springtide_storm":           { "arch": "verdant_storm_harmony", "c1": "#FFF2FA", "c2": "#FF94DC", "c3": "#A848A8", "elem": "fairy", "dim": 0.52, "scar": "water_splash" },
	"cycad_bloom":                { "arch": "verdant_storm_harmony", "c1": "#F2FFF4", "c2": "#52E87A", "c3": "#FF98DC", "elem": "grass", "dim": 0.52, "scar": "water_splash" },
	"harmonic_gale":              { "arch": "verdant_storm_harmony", "c1": "#F0FFFF", "c2": "#7CE0FF", "c3": "#F4A236", "elem": "flying", "dim": 0.52, "scar": "crack" },
	"primordial_mire":            { "arch": "verdant_storm_harmony", "c1": "#F4E4FF", "c2": "#A854D8", "c3": "#D48828", "elem": "poison", "dim": 0.52, "scar": "water_splash" },
	"spore":                      { "arch": "verdant_storm_harmony", "c1": "#F4FFE8", "c2": "#7CE858", "c3": "#FFE064", "elem": "grass", "dim": 0.68, "scar": "" },

	# 14. Multi-Strike & Mechanical Flurry (Melmetal, Klinklang, Marowak, Silvally, Scizor, Cloyster, Heracross, Bronzolith, Tyranids)
	"double_iron_bash":           { "arch": "multi_strike_flurry", "c1": "#FFFFFF", "c2": "#C4D8F0", "c3": "#6888B8", "elem": "steel", "dim": 0.56, "scar": "crack" },
	"gear_grind":                 { "arch": "multi_strike_flurry", "c1": "#F4F8FF", "c2": "#B8C8DC", "c3": "#FFE068", "elem": "steel", "dim": 0.66, "scar": "crack" },
	"bonemerang":                 { "arch": "multi_strike_flurry", "c1": "#FFFCE8", "c2": "#F0DCAA", "c3": "#B88848", "elem": "rock", "dim": 0.66, "scar": "crack", "boomerang": true },
	"multi_attack":               { "arch": "multi_strike_flurry", "c1": "#FFFFFF", "c2": "#7EE8FF", "c3": "#FF88D8", "elem": "psychic", "dim": 0.52, "scar": "scorch" },
	"icicle_spear":               { "arch": "multi_strike_flurry", "c1": "#FFFFFF", "c2": "#84EEFF", "c3": "#3894E8", "elem": "ice", "dim": 0.68, "scar": "water_splash" },
	"bullet_punch":               { "arch": "multi_strike_flurry", "c1": "#FFFFFF", "c2": "#D0E0F4", "c3": "#FF5448", "elem": "steel", "dim": 0.72, "scar": "crack" },
	"megahorn":                   { "arch": "multi_strike_flurry", "c1": "#F4FFE4", "c2": "#9AE63A", "c3": "#54A820", "elem": "grass", "dim": 0.64, "scar": "crack" },
	"harpoon_impale":             { "arch": "multi_strike_flurry", "c1": "#FFE4E8", "c2": "#E63946", "c3": "#A8B8C8", "elem": "steel", "dim": 0.56, "scar": "crack" },
	"crucible_slam":              { "arch": "multi_strike_flurry", "c1": "#FFF2CC", "c2": "#F4B438", "c3": "#C89048", "elem": "rock", "dim": 0.52, "scar": "crack" },
	"shell_smash":                { "arch": "multi_strike_flurry", "c1": "#FFF6D8", "c2": "#FF8848", "c3": "#58D8FF", "elem": "rock", "dim": 0.66, "scar": "", "self_centered": true },
	"shift_gear":                 { "arch": "multi_strike_flurry", "c1": "#F4F8FF", "c2": "#C4D4E6", "c3": "#68D8FF", "elem": "steel", "dim": 0.68, "scar": "", "self_centered": true },

	# 15. 12 Elemental Regi Titan Bespoke Signature Moves
	"pyre_reactor":               { "arch": "sacred_phoenix_inferno", "c1": "#FFF6C8", "c2": "#FF5A18", "c3": "#D41C18", "elem": "fire", "dim": 0.44, "scar": "scorch" },
	"abyssal_deluge":             { "arch": "abyssal_maelstrom", "c1": "#F2FFFF", "c2": "#38C8FF", "c3": "#125CE0", "elem": "water", "dim": 0.46, "scar": "water_splash" },
	"verdant_monolith":           { "arch": "verdant_storm_harmony", "c1": "#F2FFF4", "c2": "#4AE868", "c3": "#FFB4D8", "elem": "grass", "dim": 0.48, "scar": "crack" },
	"titan_breaker":              { "arch": "sky_ascension_meteor", "c1": "#FFF2CC", "c2": "#E83C28", "c3": "#D4A040", "elem": "fire", "dim": 0.46, "scar": "crack" },
	"venom_crucible":             { "arch": "abyssal_shadow_dive", "c1": "#EAFFE0", "c2": "#9E3CE8", "c3": "#64FF38", "elem": "poison", "dim": 0.46, "scar": "water_splash" },
	"fault_line":                 { "arch": "tectonic_cataclysm", "c1": "#FFF0C8", "c2": "#D8963C", "c3": "#8C4E1C", "elem": "ground", "dim": 0.46, "scar": "crack", "aoe_ring": true },
	"cyclone_seal":               { "arch": "verdant_storm_harmony", "c1": "#F4FFFF", "c2": "#7EE8FF", "c3": "#4098E8", "elem": "flying", "dim": 0.50, "scar": "crack" },
	"astral_glyph":               { "arch": "psychic_supernova", "c1": "#FFF0FC", "c2": "#E064FF", "c3": "#F4C244", "elem": "psychic", "dim": 0.44, "scar": "scorch" },
	"amber_swarm":                { "arch": "spatial_rend", "c1": "#F8FFE0", "c2": "#A8E838", "c3": "#F4B438", "elem": "grass", "dim": 0.50, "scar": "crack" },
	"tomb_requiem":               { "arch": "abyssal_shadow_dive", "c1": "#E8FFFF", "c2": "#54E4FF", "c3": "#7C48E8", "elem": "ghost", "dim": 0.40, "scar": "scorch" },
	"eclipse_grasp":              { "arch": "spatial_rend", "c1": "#FFD8E4", "c2": "#C82854", "c3": "#341038", "elem": "dark", "dim": 0.38, "scar": "scorch" },
	"prism_benediction":          { "arch": "celestial_judgment", "c1": "#FFF8FC", "c2": "#FF98DC", "c3": "#FFE478", "elem": "fairy", "dim": 0.44, "scar": "scorch" },
}


func has_cinematic_signature_vfx(move_id: String) -> bool:
	return CINEMATIC_SIG_PROFILES.has(move_id.strip_edges().to_lower())


func get_cinematic_signature_profile(move_id: String, attacker_battler: Node = null) -> Dictionary:
	var key := move_id.strip_edges().to_lower()
	if not CINEMATIC_SIG_PROFILES.has(key):
		return {}
	var prof: Dictionary = (CINEMATIC_SIG_PROFILES[key] as Dictionary).duplicate(true)
	if bool(prof.get("multitype", false)) and attacker_battler != null:
		var held_plate := MultitypeHelper.extract_held_item_id(attacker_battler)
		var pal := MultitypeHelper.resolve_judgment_palette(held_plate)
		var resolved_t := MultitypeHelper.resolve_arceus_type(held_plate)
		if not resolved_t.is_empty():
			prof["elem"] = resolved_t.to_lower()
		if pal.size() >= 3:
			prof["c1"] = "#" + pal[0].to_html(false)
			prof["c2"] = "#" + pal[1].to_html(false)
			prof["c3"] = "#" + pal[2].to_html(false)
	elif attacker_battler is ArenaBattler:
		var mv_def := MoveDatabase.get_move(key)
		if mv_def != null:
			var eff_t := (attacker_battler as ArenaBattler).get_effective_move_type(mv_def)
			if not eff_t.is_empty() and eff_t.to_lower() != mv_def.element_type.to_lower():
				var tc: Color = MoveDatabase.TYPE_COLORS.get(eff_t, Color("#F4A236")) as Color
				prof["elem"] = eff_t.to_lower()
				prof["c1"] = "#" + tc.lightened(0.68).to_html(false)
				prof["c2"] = "#" + tc.to_html(false)
				prof["c3"] = "#" + tc.darkened(0.28).to_html(false)
	return prof


func _pulse_cinematic_atmosphere(tint_col: Color, dim_factor: float, hold_sec: float = 0.42) -> void:
	## Smoothly shifts 3D sunlight color & dimming during high-tier Legendary signature moves,
	## always restoring cleanly to _sun_base_energy / _sun_base_color with zero cumulative drift!
	if not is_instance_valid(_sun_light) or not is_inside_tree():
		return
	if TrainerSettings != null and not TrainerSettings.battle_animations_enabled:
		return
	if is_instance_valid(_sig_mood_tween) and _sig_mood_tween.is_running():
		_sig_mood_tween.kill()
	var target_e := maxf(0.32, _sun_base_energy * clampf(dim_factor, 0.30, 0.88))
	var target_c := _sun_base_color.lerp(tint_col, 0.54)
	_sig_mood_tween = create_tween()
	_sig_mood_tween.tween_property(_sun_light, "light_energy", target_e, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_sig_mood_tween.parallel().tween_property(_sun_light, "light_color", target_c, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_sig_mood_tween.tween_interval(maxf(0.18, hold_sec))
	_sig_mood_tween.tween_property(_sun_light, "light_energy", _sun_base_energy, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sig_mood_tween.parallel().tween_property(_sun_light, "light_color", _sun_base_color, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _spawn_sig_ring_3d(xz: Vector2, col: Color, elem: String, start_r: float, end_r: float, dur: float, delay: float = 0.0) -> void:
	if _vfx_root == null or not is_inside_tree():
		return
	var ring := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(end_r, end_r)
	ring.mesh = qm
	ring.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	ring.position = Vector3(xz.x, 0.064, xz.y)
	var rmat := StandardMaterial3D.new()
	var rtex := PixelBattleVFX.get_spread_ring_texture(col, elem)
	rmat.albedo_texture = rtex
	rmat.albedo_color = Color(col.r, col.g, col.b, 0.96)
	rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.emission_enabled = true
	rmat.emission_texture = rtex
	rmat.emission_energy_multiplier = 1.65
	rmat.render_priority = 4
	ring.material_override = rmat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s0 := maxf(0.08, start_r / maxf(0.2, end_r))
	ring.scale = Vector3(s0, 1.0, s0)
	ring.visible = (delay <= 0.0)
	_vfx_root.add_child(ring)
	var tw := ring.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void:
			if is_instance_valid(ring):
				ring.visible = true
		)
	tw.tween_property(ring, "scale", Vector3(1.18, 1.0, 1.18), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(u: float) -> void:
		if is_instance_valid(rmat):
			rmat.albedo_color.a = clampf((1.0 - u) * 1.15, 0.0, 0.96)
	, 0.0, 1.0, dur)
	tw.tween_callback(ring.queue_free)


func _spawn_sig_beam_3d(
	p_from: Vector3,
	p_to: Vector3,
	elem: String,
	tint: Color,
	width_m: float,
	dur: float,
	delay: float = 0.0,
	scroll_speed: float = 2.8
) -> void:
	if _vfx_root == null or not is_inside_tree():
		return
	var diff := p_to - p_from
	var dist_m := maxf(1.2, diff.length())
	var mid := (p_from + p_to) * 0.5
	var mi := MeshInstance3D.new()
	mi.name = "SigBeam3D"
	var qm := QuadMesh.new()
	qm.size = Vector2(dist_m, width_m)
	mi.mesh = qm
	mi.position = mid
	var horiz := Vector2(diff.x, diff.z)
	var yaw := atan2(-diff.z, diff.x) if horiz.length_squared() > 0.001 else 0.0
	var pitch_z := atan2(diff.y, maxf(0.05, horiz.length()))
	mi.rotation = Vector3(-0.28, yaw, pitch_z)
	var bmat := StandardMaterial3D.new()
	var btex := PixelBattleVFX.get_hd2d_beam_texture(elem, tint)
	if btex == null:
		btex = PixelBattleVFX.get_beam_texture(tint, elem)
	bmat.albedo_texture = btex
	bmat.albedo_color = tint
	bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bmat.no_depth_test = true
	bmat.render_priority = 12
	bmat.uv1_scale = Vector3(clampf(dist_m * 0.38, 1.2, 4.0), 1.0, 1.0)
	bmat.emission_enabled = true
	bmat.emission_texture = btex
	bmat.emission_energy_multiplier = 1.65
	mi.material_override = bmat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(0.08, 0.25, 1.0)
	mi.visible = (delay <= 0.0)
	_vfx_root.add_child(mi)
	var tw := mi.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void:
			if is_instance_valid(mi):
				mi.visible = true
		)
	tw.tween_property(mi, "scale", Vector3(1.04, 1.18, 1.0), minf(0.11, dur * 0.25)).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(u: float) -> void:
		if is_instance_valid(bmat):
			bmat.uv1_offset.x = -u * scroll_speed
	, 0.0, 1.0, maxf(0.16, dur * 0.58))
	tw.tween_property(mi, "scale:y", 0.04, maxf(0.10, dur * 0.22)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


func _spawn_sig_arc_sprite_3d(
	sheet_tex: Texture2D,
	p0: Vector3,
	p_ctrl: Vector3,
	p1: Vector3,
	tint: Color,
	px_sz: float,
	travel_dur: float,
	delay: float = 0.0,
	flip_h: bool = false,
	on_arrive: Callable = Callable()
) -> void:
	if _vfx_root == null or sheet_tex == null or not is_inside_tree():
		return
	var sp := Sprite3D.new()
	sp.texture = sheet_tex
	sp.hframes = 4
	sp.vframes = 1
	sp.frame = 0
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.double_sided = true
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.pixel_size = px_sz
	sp.render_priority = 13
	sp.modulate = tint
	sp.flip_h = flip_h
	sp.position = p0
	sp.visible = (delay <= 0.0)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vfx_root.add_child(sp)
	var tw := sp.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void:
			if is_instance_valid(sp):
				sp.visible = true
		)
	tw.tween_method(func(u: float) -> void:
		if not is_instance_valid(sp):
			return
		var inv := 1.0 - u
		sp.position = p0 * (inv * inv) + p_ctrl * (2.0 * inv * u) + p1 * (u * u)
		sp.scale = Vector3.ONE * lerpf(0.84, 1.24, sin(u * PI))
		sp.frame = clampi(int(floor(u * 3.0)), 0, 2)
	, 0.0, 1.0, travel_dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		if on_arrive.is_valid():
			on_arrive.call()
		if is_instance_valid(sp):
			sp.frame = 3
			var ftw := sp.create_tween()
			ftw.tween_property(sp, "scale", Vector3.ONE * 1.48, 0.12).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			ftw.parallel().tween_property(sp, "modulate:a", 0.0, 0.14)
			ftw.tween_callback(sp.queue_free)
	)


func _spawn_delayed_sheet_3d(
	delay: float,
	sheet_tex: Texture2D,
	start_pos: Vector3,
	px_sz: float,
	dur: float,
	tint: Color,
	flip_h: bool = false,
	end_pos: Vector3 = Vector3.INF,
	prio: int = 12
) -> void:
	if _vfx_root == null or sheet_tex == null or not is_inside_tree():
		return
	if delay <= 0.005:
		_spawn_animated_vfx_sheet_3d(sheet_tex, start_pos, px_sz, dur, tint, flip_h, end_pos, prio, 0, 3, true)
		return
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if is_instance_valid(self) and is_inside_tree():
			_spawn_animated_vfx_sheet_3d(sheet_tex, start_pos, px_sz, dur, tint, flip_h, end_pos, prio, 0, 3, true)
	)


func _spawn_delayed_sig_impact(
	delay: float,
	xz: Vector2,
	col: Color,
	elem: String,
	scar_kind: String,
	shake_amp: float = 0.24,
	zoom_kick: float = 0.28,
	spark_count: int = 22
) -> void:
	if _vfx_root == null or not is_inside_tree():
		return
	var fire_fn := func() -> void:
		if not is_instance_valid(self) or not is_inside_tree() or _vfx_root == null:
			return
		var fl := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(xz.x, 1.35, xz.y + 0.15), col, 4.4, 8.8)
		_burst_nodes.append({ "node": fl, "t": 0.0, "dur": 0.38, "is_light": true, "base_energy": fl.light_energy })
		var spks := PixelBattleVFX.spawn_pixel_spark_particles(_vfx_root, Vector3(xz.x, 1.05, xz.y + 0.20), col, spark_count, elem)
		spks.spread = 165.0
		spks.initial_velocity_min = 2.0
		spks.initial_velocity_max = 5.6
		if elem in ["fire", "dragon", "ghost", "psychic", "fairy"]:
			spks.gravity = Vector3(0.0, 2.2, 0.0)
		elif elem == "electric":
			spks.gravity = Vector3.ZERO
		else:
			spks.gravity = Vector3(0.0, -5.2, 0.0)
		_burst_nodes.append({ "node": spks, "t": 0.0, "dur": 0.62, "is_sprite": false })
		add_shake(shake_amp)
		_impact_zoom = maxf(_impact_zoom, zoom_kick)
		if not scar_kind.is_empty():
			stamp_battle_scar(xz, 1.48, col, scar_kind)
	if delay <= 0.005:
		fire_fn.call()
	else:
		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(fire_fn)


func play_cinematic_signature_vfx(
	move_id: String,
	origin_xz: Vector2,
	target_xz: Vector2,
	dir_xz: Vector2,
	fallback_col: Color,
	fallback_elem: String = "",
	caster_is_player: bool = true,
	attacker_battler: Node = null
) -> bool:
	## Executes a multi-stage, 60fps smooth 3D HD-2D cinematic signature animation for 115+
	## Legendary, Mythical, Starter & Iconic Pokemon signature moves without blocking inputs!
	if _vfx_root == null or not is_inside_tree():
		return false
	var prof := get_cinematic_signature_profile(move_id, attacker_battler)
	if prof.is_empty():
		return false
	_last_cinematic_sig_id = move_id.strip_edges().to_lower()

	var arch := str(prof.get("arch", "celestial_judgment"))
	var c1 := Color(str(prof.get("c1", "#FFFFFF")))
	var c2 := Color(str(prof.get("c2", "#" + fallback_col.to_html(false))))
	var c3 := Color(str(prof.get("c3", "#" + fallback_col.darkened(0.25).to_html(false))))
	var elem := str(prof.get("elem", fallback_elem.to_lower()))
	var dim_f := float(prof.get("dim", 0.52))
	var scar_k := str(prof.get("scar", "scorch"))
	var self_centered := bool(prof.get("self_centered", false))
	var is_aoe_ring := bool(prof.get("aoe_ring", false))

	var d_vec := target_xz - origin_xz
	if d_vec.length_squared() < 0.04:
		d_vec = dir_xz if dir_xz.length_squared() > 0.01 else Vector2(1.0, 0.0)
	var d_norm := d_vec.normalized()
	var perp := Vector2(-d_norm.y, d_norm.x)
	var flip_h := d_norm.x < 0.0
	var anchor_xz := origin_xz if (self_centered or is_aoe_ring) else target_xz

	var el_sheet := PixelBattleVFX.get_hd2d_element_sheet(elem, c2)
	var nova_sheet := PixelBattleVFX.get_hd2d_status_sheet("nova")
	var buff_sheet := PixelBattleVFX.get_hd2d_status_sheet("aura_up")
	var heal_sheet := PixelBattleVFX.get_hd2d_status_sheet("heal_rise")
	var slash_sheet := PixelBattleVFX.get_hd2d_action_sheet("slash")
	var slam_sheet := PixelBattleVFX.get_hd2d_action_sheet("slam")
	var caster_f: BattleFighterNode = null
	if is_instance_valid(_pb_engine):
		caster_f = _pb_engine.get_focused_player_fighter() if caster_is_player else _pb_engine.get_targeted_enemy_fighter()

	# Smooth momentary dramatic atmospheric lighting shift
	_pulse_cinematic_atmosphere(c2, dim_f, 0.44)

	# Brief untargetable vanish beat for Shadow Force / Dragon Ascent / Spectral Thief
	if bool(prof.get("vanish", false)) and is_instance_valid(caster_f):
		spawn_dodge_afterimage_trail(caster_f, -d_norm, c2, 3)
		# Classic locks the target for the charge turn only. Its clock
		# cannot expire a real-time dodge timer after the release.
		if attacker_battler is ArenaBattler and not attacker_battler.turn_based_mode:
			attacker_battler.set("_untargetable_timer", maxf(float(attacker_battler.get("_untargetable_timer")), 0.26))
		caster_f.visible = false
		var vtw := create_tween()
		vtw.tween_interval(0.24)
		vtw.tween_callback(func() -> void:
			if is_instance_valid(caster_f):
				caster_f.visible = true
		)

	var p_orig := Vector3(origin_xz.x, 1.15, origin_xz.y + 0.28)
	var p_tgt := Vector3(anchor_xz.x, 1.12, anchor_xz.y + 0.28)
	var soft_tint := Color.WHITE.lerp(c2.lightened(0.20), 0.35)

	match arch:
		"temporal_rift":
			# Stage 1: Dual contracting temporal rings + golden-cyan nova charge around caster
			_spawn_sig_ring_3d(origin_xz, c2, elem, 2.8, 0.55, 0.26, 0.0)
			_spawn_sig_ring_3d(origin_xz, c3, elem, 0.65, 2.9, 0.34, 0.06)
			_spawn_delayed_sheet_3d(0.0, nova_sheet, p_orig, 0.040, 0.34, c2.lightened(0.18), flip_h, Vector3.INF, 13)
			# Stage 2: Braided twin scrolling sapphire-gold cosmic beams + crossed time-shatter tears
			_spawn_sig_beam_3d(p_orig + Vector3(0.0, 0.10, 0.0), p_tgt + Vector3(0.0, 0.06, 0.0), "psychic", c2.lightened(0.18), 1.65, 0.46, 0.16, 3.2)
			_spawn_sig_beam_3d(p_orig + Vector3(0.0, -0.06, 0.05), p_tgt + Vector3(0.0, -0.04, 0.05), "electric", c3.lightened(0.16), 0.92, 0.42, 0.20, -3.6)
			_spawn_delayed_sheet_3d(0.26, slash_sheet, p_tgt + Vector3(0.0, 0.10, 0.12), 0.046, 0.34, c1.lerp(c2, 0.55), false, Vector3.INF, 14)
			_spawn_delayed_sheet_3d(0.32, slash_sheet, p_tgt + Vector3(0.0, 0.04, 0.14), 0.046, 0.34, c3.lightened(0.15), true, Vector3.INF, 14)
			_spawn_delayed_sheet_3d(0.30, nova_sheet, p_tgt, 0.056, 0.42, c1.lerp(c2, 0.40), flip_h, Vector3.INF, 13)
			_spawn_sig_ring_3d(anchor_xz, c2, elem, 0.45, 4.2, 0.44, 0.28)
			_spawn_sig_ring_3d(anchor_xz, c3, elem, 0.45, 3.2, 0.38, 0.36)
			_spawn_delayed_sig_impact(0.30, anchor_xz, c2, elem, scar_k, 0.32, 0.36, 26)

		"spatial_rend":
			# Stage 1: Radiant blade-glint charge + speed afterimage dash
			_spawn_delayed_sheet_3d(0.0, nova_sheet, p_orig + Vector3(0.0, 0.25, 0.0), 0.034, 0.26, c1.lerp(c2, 0.5), flip_h, Vector3.INF, 13)
			if is_instance_valid(caster_f):
				spawn_dodge_afterimage_trail(caster_f, -d_norm, c2.lightened(0.15), 3)
			# Stage 2: Triple staggered oversized dimensional cross-cleaves + spatial tear ring
			_spawn_delayed_sheet_3d(0.10, slash_sheet, p_tgt + Vector3(-0.32, 0.22, 0.12), 0.048, 0.32, c1.lerp(c2, 0.55), false, p_tgt + Vector3(0.32, -0.14, 0.12), 14)
			_spawn_delayed_sheet_3d(0.19, slash_sheet, p_tgt + Vector3(0.32, 0.22, 0.14), 0.048, 0.32, c2.lerp(c3, 0.45), true, p_tgt + Vector3(-0.32, -0.14, 0.14), 14)
			_spawn_delayed_sheet_3d(0.28, el_sheet, p_tgt + Vector3(0.0, 0.06, 0.10), 0.052, 0.38, soft_tint, flip_h, Vector3.INF, 13)
			_spawn_delayed_sheet_3d(0.28, nova_sheet, p_tgt, 0.048, 0.36, c2.lightened(0.15), flip_h, Vector3.INF, 13)
			_spawn_sig_ring_3d(anchor_xz, c2, elem, 0.4, 3.8, 0.42, 0.22)
			_spawn_delayed_sig_impact(0.24, anchor_xz, c2, elem, scar_k, 0.28, 0.32, 24)

		"abyssal_shadow_dive":
			# Stage 1: Swirling shadow vortex engulfing caster
			_spawn_delayed_sheet_3d(0.0, el_sheet, p_orig, 0.042, 0.32, c2.lightened(0.12), flip_h, Vector3.INF, 13)
			_spawn_sig_ring_3d(origin_xz, c2, "ghost", 2.4, 0.4, 0.24, 0.0)
			# Stage 2: 4 converging phantom shadow columns around target + central abyssal nova
			for si in range(4):
				var ang := float(si) * (TAU * 0.25) + 0.42
				var r_off := Vector3(cos(ang) * 1.45, 0.10, sin(ang) * 1.05)
				_spawn_delayed_sheet_3d(0.16 + float(si) * 0.04, el_sheet, p_tgt + r_off, 0.040, 0.38, c2.lerp(c3, 0.35), cos(ang) < 0.0, p_tgt + Vector3(0.0, 0.35, 0.0), 13)
			_spawn_delayed_sheet_3d(0.26, nova_sheet, p_tgt + Vector3(0.0, 0.18, 0.08), 0.058, 0.44, c2.lightened(0.18), flip_h, Vector3.INF, 14)
			_spawn_sig_ring_3d(anchor_xz, c2, "ghost", 0.45, 4.1, 0.44, 0.24)
			_spawn_sig_ring_3d(anchor_xz, c3, "ghost", 0.35, 2.8, 0.36, 0.32)
			_spawn_delayed_sig_impact(0.28, anchor_xz, c2, "ghost", scar_k, 0.30, 0.34, 24)

		"celestial_judgment":
			# Stage 1: Radiant celestial halo opening high in the sky + caster divine aura
			var sky_anchor := Vector3(anchor_xz.x, 5.4, anchor_xz.y - 0.35)
			_spawn_delayed_sheet_3d(0.0, buff_sheet, p_orig, 0.040, 0.34, c2.lightened(0.20), flip_h, Vector3.INF, 12)
			_spawn_delayed_sheet_3d(0.04, nova_sheet, sky_anchor, 0.056, 0.44, c1.lerp(c2, 0.45), false, Vector3.INF, 13)
			# Stage 2: Colossal sky-pillar beam + 5 staggered arcing celestial light-meteors!
			var beam_elem := elem if not elem.is_empty() else "psychic"
			_spawn_sig_beam_3d(sky_anchor, p_tgt + Vector3(0.0, -0.35, 0.0), beam_elem, c1.lerp(c2, 0.50), 1.85, 0.48, 0.18, 3.4)
			for mi in range(5):
				var ang := float(mi) * (TAU / 5.0) + 0.35
				var m_start := sky_anchor + Vector3(cos(ang) * 2.6, 0.8 + float(mi % 2) * 0.6, sin(ang) * 1.4)
				var m_end := p_tgt + Vector3(cos(ang) * 0.72, -0.15, sin(ang) * 0.48)
				var m_ctrl := (m_start + m_end) * 0.5 + Vector3(cos(ang) * 0.9, 0.8, 0.0)
				_spawn_sig_arc_sprite_3d(nova_sheet, m_start, m_ctrl, m_end, c1.lerp(c3 if (mi % 2 == 1) else c2, 0.52), 0.032, 0.24, 0.14 + float(mi) * 0.05, flip_h)
			_spawn_sig_ring_3d(anchor_xz, c2, elem, 0.45, 4.6, 0.48, 0.24)
			_spawn_sig_ring_3d(anchor_xz, c3, elem, 0.40, 3.2, 0.40, 0.34)
			_spawn_delayed_sheet_3d(0.26, nova_sheet, p_tgt, 0.060, 0.46, c1.lerp(c2, 0.35), flip_h, Vector3.INF, 14)
			_spawn_delayed_sig_impact(0.28, anchor_xz, c2, elem, scar_k, 0.34, 0.38, 30)

		"tectonic_cataclysm":
			# Stage 1: Seismic charge shockwave at caster
			_spawn_sig_ring_3d(origin_xz, c2, elem, 0.45, 2.4, 0.30, 0.0)
			var pillar_sheet := PixelBattleVFX.get_hd2d_element_sheet(elem, c2)
			var flare_sheet := PixelBattleVFX.get_hd2d_element_sheet("fire" if elem != "ice" else "ice", c2)
			if is_aoe_ring:
				# PB Ranked radial AoE ring centered on CASTER (Precipice Blades / Diamond Storm!)
				var aoe_rad := 3.85 if (is_instance_valid(_pb_engine) and _pb_engine.is_doubles()) else 3.35
				_spawn_sig_ring_3d(origin_xz, c2, elem, 0.55, aoe_rad * 1.45, 0.52, 0.08)
				_spawn_sig_ring_3d(origin_xz, c3, elem, 0.45, aoe_rad * 1.05, 0.44, 0.18)
				for ri in range(6):
					var ang := (float(ri) / 6.0) * TAU + 0.26
					var px := origin_xz.x + cos(ang) * (aoe_rad * 0.58)
					var pz := origin_xz.y + sin(ang) * (aoe_rad * 0.46)
					_spawn_delayed_sheet_3d(0.08 + float(ri) * 0.035, pillar_sheet, Vector3(px, 0.55, pz), 0.044, 0.44, soft_tint, cos(ang) < 0.0, Vector3(px, 1.38, pz), 12)
					_spawn_delayed_sheet_3d(0.14 + float(ri) * 0.035, flare_sheet, Vector3(px, 0.95, pz + 0.08), 0.036, 0.38, c1.lerp(c2, 0.55), cos(ang) < 0.0, Vector3.INF, 13)
				_spawn_delayed_sig_impact(0.24, origin_xz, c2, elem, scar_k, 0.34, 0.34, 28)
			else:
				# Staggered surging wave of 5 seismic pillars racing caster -> target + colossal climax slam!
				for pi in range(5):
					var frac := float(pi + 1) / 5.0
					var wp := origin_xz.lerp(target_xz, frac)
					var lat := sin(float(pi) * 2.3) * 0.38
					var pos_s := Vector3(wp.x + perp.x * lat, 0.52, wp.y + perp.y * lat + 0.12)
					var pos_e := pos_s + Vector3(0.0, 0.88 + frac * 0.32, 0.0)
					_spawn_delayed_sheet_3d(0.06 + float(pi) * 0.05, pillar_sheet, pos_s, 0.038 + frac * 0.012, 0.40, soft_tint, flip_h, pos_e, 12)
				_spawn_delayed_sheet_3d(0.28, slam_sheet, p_tgt + Vector3(0.0, 0.14, 0.14), 0.052, 0.38, c1.lerp(c2, 0.48), flip_h, Vector3.INF, 14)
				_spawn_sig_ring_3d(anchor_xz, c2, elem, 0.45, 4.2, 0.44, 0.26)
				_spawn_delayed_sig_impact(0.28, anchor_xz, c2, elem, scar_k, 0.32, 0.34, 26)

		"abyssal_maelstrom":
			# Stage 1: Surging sapphire whirlpool at caster
			var water_sh := PixelBattleVFX.get_hd2d_element_sheet("water", c2)
			_spawn_sig_ring_3d(origin_xz, c2, "water", 0.5, 2.8, 0.34, 0.0)
			_spawn_delayed_sheet_3d(0.0, water_sh, p_orig, 0.042, 0.34, soft_tint, flip_h, Vector3.INF, 12)
			if is_aoe_ring:
				var aoe_rad := 3.85 if (is_instance_valid(_pb_engine) and _pb_engine.is_doubles()) else 3.35
				_spawn_sig_ring_3d(origin_xz, c2, "water", 0.5, aoe_rad * 1.48, 0.50, 0.10)
				for oi in range(6):
					var ang := (float(oi) / 6.0) * TAU + 0.30
					var p_end := Vector3(origin_xz.x + cos(ang) * aoe_rad * 0.68, 1.05, origin_xz.y + sin(ang) * aoe_rad * 0.54)
					var p_mid := (p_orig + p_end) * 0.5 + Vector3(0.0, 1.35, 0.0)
					_spawn_sig_arc_sprite_3d(water_sh, p_orig, p_mid, p_end, c1.lerp(c2, 0.5), 0.036, 0.30, 0.06 + float(oi) * 0.03, cos(ang) < 0.0)
				_spawn_delayed_sig_impact(0.28, origin_xz, c2, "water", scar_k, 0.30, 0.30, 26)
			else:
				# 5 graceful 3D cubic-Bezier orbital hydro orbs converging onto target + pressurized hydro beam!
				_spawn_sig_beam_3d(p_orig, p_tgt, "water", c1.lerp(c2, 0.45), 1.45, 0.42, 0.14, 3.2)
				for oi in range(5):
					var side := float(oi - 2) * 0.95
					var p_ctrl := (p_orig + p_tgt) * 0.5 + Vector3(perp.x * side, 1.45 - absf(side) * 0.28, perp.y * side)
					_spawn_sig_arc_sprite_3d(water_sh, p_orig, p_ctrl, p_tgt, c1.lerp(c2, 0.45), 0.034, 0.30, 0.06 + float(oi) * 0.04, flip_h)
				_spawn_sig_ring_3d(anchor_xz, c2, "water", 0.45, 4.0, 0.44, 0.28)
				_spawn_delayed_sheet_3d(0.30, water_sh, p_tgt + Vector3(0.0, 0.25, 0.10), 0.056, 0.42, c1.lerp(c2, 0.35), flip_h, p_tgt + Vector3(0.0, 1.10, 0.10), 14)
				_spawn_delayed_sig_impact(0.30, anchor_xz, c2, "water", scar_k, 0.30, 0.32, 26)

		"sky_ascension_meteor":
			# Stage 1: Blazing aura surge + speed afterimage trail
			_spawn_delayed_sheet_3d(0.0, buff_sheet, p_orig, 0.044, 0.32, c2.lightened(0.20), flip_h, Vector3.INF, 12)
			if is_instance_valid(caster_f):
				spawn_dodge_afterimage_trail(caster_f, -d_norm, c2.lightened(0.15), 4)
			# Stage 2: High-altitude 45-degree meteor dive streak plunging straight into target!
			var dive_top := Vector3(anchor_xz.x - d_norm.x * 3.8, 5.6, anchor_xz.y - d_norm.y * 1.4)
			_spawn_sig_beam_3d(dive_top, p_tgt + Vector3(0.0, -0.25, 0.0), elem, c1.lerp(c2, 0.52), 1.75, 0.40, 0.16, 3.6)
			_spawn_sig_arc_sprite_3d(el_sheet, dive_top, (dive_top + p_tgt) * 0.5, p_tgt, c1.lerp(c2, 0.40), 0.048, 0.20, 0.16, flip_h)
			_spawn_delayed_sheet_3d(0.28, slam_sheet, p_tgt + Vector3(0.0, 0.12, 0.14), 0.056, 0.40, c1.lerp(c2, 0.45), flip_h, Vector3.INF, 14)
			_spawn_delayed_sheet_3d(0.30, nova_sheet, p_tgt, 0.054, 0.42, c2.lightened(0.18), flip_h, Vector3.INF, 13)
			_spawn_sig_ring_3d(anchor_xz, c2, elem, 0.45, 4.4, 0.46, 0.28)
			_spawn_sig_ring_3d(anchor_xz, c3, elem, 0.40, 3.0, 0.38, 0.35)
			_spawn_delayed_sig_impact(0.30, anchor_xz, c2, elem, scar_k, 0.34, 0.38, 28)

		"sacred_phoenix_inferno":
			# Stage 1: Sacred flame ignition around caster + flame lance to target
			var fire_sh := PixelBattleVFX.get_hd2d_element_sheet("fire", c2)
			var fire_tint := Color.WHITE if c2.r > c2.b else c2.lightened(0.22)
			_spawn_delayed_sheet_3d(0.0, fire_sh, p_orig, 0.040, 0.32, fire_tint, flip_h, Vector3.INF, 12)
			if not self_centered:
				_spawn_sig_beam_3d(p_orig, p_tgt, "fire", fire_tint, 1.38, 0.38, 0.10, 3.0)
			# Stage 2: 6 spiraling 3D flame-helix eruptions corkscrewing upward around target + phoenix nova!
			for fi in range(6):
				var ang := float(fi) * (TAU / 6.0)
				var h0 := 0.45 + float(fi) * 0.22
				var r_rad := 1.25 - float(fi) * 0.12
				var ps := Vector3(anchor_xz.x + cos(ang) * r_rad, h0, anchor_xz.y + sin(ang) * r_rad * 0.72 + 0.10)
				var pe := Vector3(anchor_xz.x + cos(ang + 1.2) * (r_rad * 0.55), h0 + 1.25, anchor_xz.y + sin(ang + 1.2) * r_rad * 0.45 + 0.10)
				_spawn_delayed_sheet_3d(0.14 + float(fi) * 0.045, fire_sh, ps, 0.042, 0.42, fire_tint, cos(ang) < 0.0, pe, 13)
			_spawn_delayed_sheet_3d(0.28, nova_sheet, p_tgt + Vector3(0.0, 0.32, 0.12), 0.056, 0.44, c1.lerp(c2, 0.45), flip_h, Vector3.INF, 14)
			_spawn_sig_ring_3d(anchor_xz, c2, "fire", 0.45, 4.1, 0.46, 0.22)
			_spawn_delayed_sig_impact(0.28, anchor_xz, c2, "fire", scar_k, 0.30, 0.34, 28)

		"storm_cage_thunder":
			# Stage 1: Instant electric charge ring
			var elec_sh := PixelBattleVFX.get_hd2d_element_sheet("electric", c2)
			_spawn_sig_ring_3d(origin_xz, c2, "electric", 0.5, 2.5, 0.26, 0.0)
			# Stage 2: 6 hexagonal high-voltage lightning pillars caging the target + cross-arc bolts!
			var cage_r := 1.55
			for li in range(6):
				var ang := float(li) * (TAU / 6.0) + 0.25
				var px := anchor_xz.x + cos(ang) * cage_r
				var pz := anchor_xz.y + sin(ang) * cage_r * 0.76
				var top_p := Vector3(px, 5.2, pz)
				var bot_p := Vector3(px, 0.25, pz)
				_spawn_sig_beam_3d(top_p, bot_p, "electric", c1.lerp(c2, 0.5), 0.54, 0.38, 0.08 + float(li) * 0.03, 3.6)
				_spawn_delayed_sheet_3d(0.10 + float(li) * 0.03, elec_sh, Vector3(px, 1.05, pz + 0.08), 0.034, 0.38, c1.lerp(c2, 0.45), cos(ang) < 0.0, Vector3.INF, 13)
			_spawn_delayed_sheet_3d(0.26, elec_sh, p_tgt + Vector3(0.0, 0.15, 0.14), 0.056, 0.42, c1.lerp(c2, 0.35), flip_h, Vector3.INF, 14)
			_spawn_sig_ring_3d(anchor_xz, c2, "electric", 0.45, 4.1, 0.44, 0.22)
			_spawn_delayed_sig_impact(0.26, anchor_xz, c2, "electric", scar_k, 0.32, 0.34, 28)

		"glacial_cathedral":
			# Stage 1: Sweeping arctic frost wave
			var ice_sh := PixelBattleVFX.get_hd2d_element_sheet("ice", c2)
			_spawn_sig_ring_3d(anchor_xz, c2, "ice", 0.45, 4.3, 0.48, 0.04)
			# Stage 2: 5 crystalline diamond ice lances plunging diagonally from an overhead arc!
			for ii in range(5):
				var lat := float(ii - 2) * 0.92
				var l_start := Vector3(anchor_xz.x - d_norm.x * 2.2 + perp.x * lat, 4.4 + float(ii % 2) * 0.55, anchor_xz.y + perp.y * lat - 0.4)
				var l_end := Vector3(anchor_xz.x + perp.x * lat * 0.35, 0.88, anchor_xz.y + perp.y * lat * 0.30 + 0.12)
				_spawn_sig_arc_sprite_3d(ice_sh, l_start, (l_start + l_end) * 0.5, l_end, c1.lerp(c2, 0.42), 0.040, 0.20, 0.08 + float(ii) * 0.05, flip_h)
			_spawn_delayed_sheet_3d(0.28, ice_sh, p_tgt + Vector3(0.0, 0.12, 0.14), 0.058, 0.44, c1.lerp(c2, 0.30), flip_h, Vector3.INF, 14)
			_spawn_delayed_sheet_3d(0.30, nova_sheet, p_tgt, 0.048, 0.38, c2.lightened(0.22), flip_h, Vector3.INF, 13)
			_spawn_delayed_sig_impact(0.30, anchor_xz, c2, "ice", scar_k, 0.30, 0.34, 26)

		"draconic_cataclysm":
			# Stage 1: Ferocious draconic energy charge around caster
			var drag_sh := PixelBattleVFX.get_hd2d_element_sheet("dragon", c2)
			_spawn_delayed_sheet_3d(0.0, drag_sh, p_orig, 0.046, 0.36, c1.lerp(c2, 0.5), flip_h, Vector3.INF, 13)
			# Stage 2: Colossal draconic beam + 5 plummeting sky meteors!
			_spawn_sig_beam_3d(p_orig, p_tgt, "dragon", c1.lerp(c2, 0.52), 1.65, 0.46, 0.14, 3.2)
			for di in range(5):
				var off_x := (float(di) - 2.0) * 0.72
				var m_top := Vector3(anchor_xz.x + off_x - d_norm.x * 1.4, 5.4 + float(di % 2) * 0.6, anchor_xz.y - 0.5)
				var m_bot := Vector3(anchor_xz.x + off_x * 0.55, 0.92, anchor_xz.y + sin(float(di) * 1.8) * 0.45 + 0.12)
				_spawn_sig_arc_sprite_3d(drag_sh, m_top, (m_top + m_bot) * 0.5 + Vector3(0.0, 0.5, 0.0), m_bot, c1.lerp(c2, 0.48), 0.038, 0.22, 0.14 + float(di) * 0.055, flip_h)
			_spawn_sig_ring_3d(anchor_xz, c2, "dragon", 0.45, 4.4, 0.46, 0.26)
			_spawn_delayed_sheet_3d(0.30, nova_sheet, p_tgt, 0.058, 0.44, c2.lightened(0.18), flip_h, Vector3.INF, 14)
			_spawn_delayed_sig_impact(0.30, anchor_xz, c2, "dragon", scar_k, 0.34, 0.38, 30)

		"psychic_supernova":
			# Stage 1: 4 smoothly orbiting prism spheres spiraling around caster
			var psy_sh := PixelBattleVFX.get_hd2d_element_sheet("psychic", c2)
			for oi in range(4):
				var ang := float(oi) * (TAU * 0.25)
				var o_start := p_orig + Vector3(cos(ang) * 1.15, 0.35 + sin(ang) * 0.45, sin(ang) * 0.55)
				_spawn_sig_arc_sprite_3d(psy_sh, o_start, p_orig + Vector3(0.0, 0.65, 0.0), p_orig, c1.lerp(c2, 0.5), 0.026, 0.18, float(oi) * 0.025, flip_h)
			# Stage 2: Giant incandescent prism core gliding smoothly into target + double shockwave nova!
			var p_ctrl := (p_orig + p_tgt) * 0.5 + Vector3(0.0, 0.55, 0.0)
			_spawn_sig_arc_sprite_3d(nova_sheet, p_orig, p_ctrl, p_tgt, c1.lerp(c2, 0.40), 0.052, 0.26, 0.14, flip_h)
			_spawn_delayed_sheet_3d(0.32, psy_sh, p_tgt + Vector3(0.0, 0.08, 0.12), 0.056, 0.42, c1.lerp(c2, 0.45), flip_h, Vector3.INF, 14)
			_spawn_sig_ring_3d(anchor_xz, c2, "psychic", 0.40, 4.2, 0.46, 0.30)
			_spawn_sig_ring_3d(anchor_xz, c3, "psychic", 0.35, 2.9, 0.38, 0.38)
			_spawn_delayed_sig_impact(0.32, anchor_xz, c2, "psychic", scar_k, 0.30, 0.34, 26)

		"verdant_storm_harmony":
			# Stage 1 & 2: Sweeping 6-strand 3D helical vortex of petals / wind / fairy / heal energy!
			var v_sh := heal_sheet if bool(prof.get("heal_sheet", false)) else (buff_sheet if bool(prof.get("buff_sheet", false)) else el_sheet)
			_spawn_sig_ring_3d(anchor_xz, c2, elem, 0.45, 4.1, 0.48, 0.04)
			_spawn_sig_ring_3d(anchor_xz, c3, elem, 0.40, 2.9, 0.42, 0.14)
			for hi in range(6):
				var ang := float(hi) * (TAU / 6.0)
				var ps := Vector3(anchor_xz.x + cos(ang) * 1.45, 0.45 + float(hi) * 0.18, anchor_xz.y + sin(ang) * 1.05 + 0.10)
				var pe := Vector3(anchor_xz.x + cos(ang + 1.4) * 0.65, 1.95 + float(hi) * 0.22, anchor_xz.y + sin(ang + 1.4) * 0.55 + 0.10)
				_spawn_delayed_sheet_3d(0.06 + float(hi) * 0.045, v_sh, ps, 0.042, 0.44, c1.lerp(c2 if (hi % 2 == 0) else c3, 0.46), cos(ang) < 0.0, pe, 13)
			if not self_centered:
				_spawn_sig_beam_3d(p_orig, p_tgt, elem, c1.lerp(c2, 0.45), 1.32, 0.38, 0.10, 2.6)
			_spawn_delayed_sheet_3d(0.26, nova_sheet, p_tgt + Vector3(0.0, 0.28, 0.12), 0.050, 0.42, c1.lerp(c2, 0.42), flip_h, Vector3.INF, 14)
			_spawn_delayed_sig_impact(0.28, anchor_xz, c2, elem, scar_k, 0.24 if self_centered else 0.28, 0.22 if self_centered else 0.30, 24)

		_:
			# 14. Multi-Strike Flurry (Bonemerang boomerang arc, Gear Grind, Double Iron Bash, Multi-Attack)
			var is_boom := bool(prof.get("boomerang", false))
			if is_boom:
				var p_out := (p_orig + p_tgt) * 0.5 + Vector3(perp.x * 1.1, 0.65, perp.y * 1.1)
				var p_back := (p_orig + p_tgt) * 0.5 - Vector3(perp.x * 1.1, -0.45, perp.y * 1.1)
				_spawn_sig_arc_sprite_3d(el_sheet, p_orig, p_out, p_tgt, c1.lerp(c2, 0.45), 0.038, 0.22, 0.0, flip_h)
				_spawn_sig_arc_sprite_3d(el_sheet, p_tgt, p_back, p_orig, c1.lerp(c2, 0.45), 0.038, 0.24, 0.24, not flip_h)
				_spawn_delayed_sheet_3d(0.20, slam_sheet, p_tgt, 0.044, 0.30, c2.lightened(0.15), flip_h, Vector3.INF, 14)
				_spawn_delayed_sig_impact(0.22, anchor_xz, c2, elem, scar_k, 0.26, 0.26, 20)
			else:
				for ki in range(3):
					var off := Vector3(float(ki - 1) * 0.32, 0.14 * float(ki % 2), 0.10 + float(ki) * 0.02)
					_spawn_delayed_sheet_3d(0.06 + float(ki) * 0.11, el_sheet if ki < 2 else slam_sheet, p_tgt + off, 0.042 + float(ki) * 0.006, 0.32, c1.lerp(c2, 0.45), (ki % 2 == 1), Vector3.INF, 13 + (1 if ki == 2 else 0))
				_spawn_sig_ring_3d(anchor_xz, c2, elem, 0.40, 3.6, 0.40, 0.26)
				_spawn_delayed_sig_impact(0.28, anchor_xz, c2, elem, scar_k, 0.28, 0.30, 24)

	return true


func spawn_recall_beam(xz: Vector2, is_recall: bool = true) -> void:
	## Classic Pokémon crimson/amber Poké Ball recall or send-out light beam on faint/switch!
	if _vfx_root == null:
		return
	var col := Color(1.0, 0.28, 0.24) if is_recall else Color(1.0, 0.84, 0.34)
	var beam := Sprite3D.new()
	beam.texture = PixelBattleVFX.get_recall_beam_texture(is_recall)
	beam.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	beam.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	beam.pixel_size = 0.039
	beam.position = Vector3(xz.x, 0.02, xz.y)
	beam.offset.y = 32.0
	beam.modulate = Color(col.r, col.g, col.b, 0.72)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_vfx_root.add_child(beam)
	var tw := beam.create_tween().set_parallel(true)
	tw.tween_property(beam, "scale:x", 0.24 if is_recall else 1.28, 0.33)
	tw.tween_property(beam, "modulate:a", 0.0, 0.36)
	tw.chain().tween_callback(beam.queue_free)
	var rl := HD2DEnvironment.add_omni_glow(_vfx_root, Vector3(xz.x, 1.25, xz.y), col, 2.8, 5.2)
	_burst_nodes.append({ "node": rl, "t": 0.0, "dur": 0.34, "is_light": true, "base_energy": 2.8 })


func play_pokeball_recall_vfx(xz: Vector2, is_player: bool, ball_id: String = "amber_orb") -> void:
	## Authentic Pokémon faint-recall choreography: crimson energy beam pulls the fainted partner
	## into a floating Poké Ball, which then arcs crisply back toward the trainer's edge!
	if _vfx_root == null or not is_inside_tree():
		return
	spawn_recall_beam(xz, true)
	var b_sp := Sprite3D.new()
	b_sp.name = "RecallPokeball3D"
	var norm_bid := PokeBallDatabase.normalize_ball_id(ball_id)
	b_sp.texture = PokeBallDatabase.get_ball_icon(norm_bid, 16, false)
	b_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	b_sp.pixel_size = 0.036
	b_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b_sp.shaded = false
	b_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b_sp.modulate = Color(1.5, 0.72, 0.68, 1.0)
	var start_pos := Vector3(xz.x, 1.12, xz.y)
	var trainer_origin := Vector3(-6.2, 2.25, 3.8) if is_player else Vector3(6.2, 2.35, -3.8)
	b_sp.position = start_pos
	b_sp.scale = Vector3(0.45, 0.45, 0.45)
	_vfx_root.add_child(b_sp)
	var tw := b_sp.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	# Brief crimson absorb pulse above fainted creature -> arc cleanly back to trainer!
	tw.tween_property(b_sp, "scale", Vector3(1.18, 1.18, 1.18), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(b_sp, "modulate", Color(1.0, 1.0, 1.0, 1.0), 0.16)
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(b_sp):
			return
		var p := start_pos.lerp(trainer_origin, t)
		p.y += sin(t * PI) * 1.35
		b_sp.position = p
		b_sp.scale = Vector3.ONE * lerpf(1.12, 0.55, t)
		b_sp.modulate.a = clampf(1.0 - maxf(0.0, (t - 0.72) / 0.28), 0.0, 1.0)
	, 0.0, 1.0, 0.30)
	tw.tween_callback(b_sp.queue_free)


func play_pokeball_sendout_vfx(xz: Vector2, is_player: bool, ball_id: String = "amber_orb") -> void:
	## Authentic Pokémon trainer Poké Ball throw arc -> open flash -> golden release beam!
	if _vfx_root == null or not is_inside_tree():
		return
	var b_sp := Sprite3D.new()
	b_sp.name = "SendOutPokeball3D"
	var norm_bid := PokeBallDatabase.normalize_ball_id(ball_id)
	b_sp.texture = PokeBallDatabase.get_ball_icon(norm_bid, 16, false)
	b_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	b_sp.pixel_size = 0.038
	b_sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b_sp.shaded = false
	b_sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var start_pos := Vector3(-6.0, 2.30, 3.6) if is_player else Vector3(6.0, 2.40, -3.6)
	var land_pos := Vector3(xz.x, 0.85, xz.y)
	b_sp.position = start_pos
	b_sp.scale = Vector3(0.65, 0.65, 0.65)
	_vfx_root.add_child(b_sp)
	var tw := b_sp.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_method(func(t: float) -> void:
		if not is_instance_valid(b_sp):
			return
		var p := start_pos.lerp(land_pos, t)
		p.y += sin(t * PI) * 1.85
		b_sp.position = p
		b_sp.scale = Vector3.ONE * lerpf(0.72, 1.15, t)
	, 0.0, 1.0, 0.32)
	tw.tween_callback(func() -> void:
		if is_instance_valid(b_sp):
			b_sp.queue_free()
		spawn_recall_beam(xz, false)
		spawn_impact_burst(xz, Color("#FFE28A") if not is_player else Color("#52EEFF"), 0.85, "normal", Vector2.ZERO, false)
	)


# ==============================================================================
# Modular 7-Theme Location-Specific HD-2D Arena Builder (High-Density Tiled Terrain!)
# ==============================================================================

func _make_arena_ring_decal_mat(theme_id: String, is_stadium: bool = true) -> StandardMaterial3D:
	## Crisp 512x320 TEXTURE_FILTER_NEAREST transparent arena ground decal:
	##  - Stadium mode: crisp carved stone/tech court curb, center emblem & court midline.
	##  - Natural mode: subtle weathered field clearing border only (zero painted stadium court lines!).
	var w := 512
	var h := 320
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := float(w) * 0.5
	var cy := float(h) * 0.5
	var rx := float(w) * 0.475
	var ry := float(h) * 0.460

	var ring_main := Color(0.76, 0.72, 0.62, 0.92)
	var ring_edge := Color(0.24, 0.22, 0.18, 0.88)
	var line_col := Color(0.86, 0.82, 0.72, 0.34)
	var center_accent := Color(0.88, 0.66, 0.26, 0.78)
	var emissive_str := 0.0
	var is_tech := false

	match theme_id:
		"triassic_stadium":
			ring_main = Color(0.86, 0.76, 0.56, 0.94)
			ring_edge = Color(0.32, 0.24, 0.16, 0.90)
			line_col = Color(0.94, 0.82, 0.54, 0.44)
			center_accent = Color(0.96, 0.68, 0.22, 0.85)
		"volcanic_cavern":
			ring_main = Color(0.36, 0.30, 0.28, 0.94)
			ring_edge = Color(0.96, 0.38, 0.12, 0.88)
			line_col = Color(0.94, 0.46, 0.16, 0.36)
			center_accent = Color(1.0, 0.48, 0.14, 0.90)
			emissive_str = 0.55
		"jurassic_canopy":
			ring_main = Color(0.56, 0.60, 0.46, 0.90)
			ring_edge = Color(0.20, 0.28, 0.18, 0.88)
			line_col = Color(0.68, 0.78, 0.54, 0.34)
			center_accent = Color(0.46, 0.82, 0.44, 0.76)
		"storm_glass_deck":
			ring_main = Color(0.20, 0.82, 0.96, 0.92)
			ring_edge = Color(0.76, 0.62, 0.28, 0.92)
			line_col = Color(0.22, 0.84, 0.98, 0.44)
			center_accent = Color(0.24, 0.92, 1.0, 0.95)
			emissive_str = 0.82
			is_tech = true
		"kpg_crater":
			ring_main = Color(0.28, 0.22, 0.28, 0.92)
			ring_edge = Color(1.0, 0.38, 0.20, 0.94)
			line_col = Color(1.0, 0.56, 0.22, 0.42)
			center_accent = Color(1.0, 0.44, 0.18, 0.96)
			emissive_str = 0.78
		"waterfront_shoreline":
			ring_main = Color(0.76, 0.64, 0.44, 0.92)
			ring_edge = Color(0.18, 0.34, 0.44, 0.90)
			line_col = Color(0.56, 0.88, 0.96, 0.42)
			center_accent = Color(0.24, 0.86, 0.98, 0.88)
		"epoch_observatory":
			ring_main = Color(0.92, 0.74, 0.32, 0.94)
			ring_edge = Color(0.18, 0.16, 0.24, 0.92)
			line_col = Color(0.96, 0.82, 0.42, 0.48)
			center_accent = Color(1.0, 0.84, 0.36, 0.94)
			emissive_str = 0.62
			is_tech = true

	for y in range(h):
		for x in range(w):
			var nx := (float(x) - cx) / rx
			var ny := (float(y) - cy) / ry
			var d := sqrt(nx * nx + ny * ny)
			var ang := atan2(ny, nx)
			# Outer carved stone curb / circuit border (d in 0.935 .. 1.00)
			if d >= 0.925 and d <= 1.00:
				var seg := int(floor((ang + PI) / (TAU / 32.0)))
				var joint := absf(fmod(ang + PI, TAU / 32.0)) < 0.025
				if d <= 0.938 or d >= 0.988 or (joint and not is_tech):
					img.set_pixel(x, y, ring_edge)
				else:
					var c := ring_main.lightened(0.06) if (seg % 2 == 0) else ring_main.darkened(0.06)
					img.set_pixel(x, y, c)
			elif d < 0.925 and is_stadium:
				# Crisp subtle center court dividing line + Pokémon Stadium center circle (stadium matches ONLY!)
				var on_center_ring := d >= 0.148 and d <= 0.166
				var on_center_dot := d <= 0.044
				var on_midline := absf(float(x) - cx) <= 1.8 and d > 0.166
				if on_center_dot:
					img.set_pixel(x, y, center_accent)
				elif on_center_ring:
					img.set_pixel(x, y, center_accent if (d >= 0.152 and d <= 0.161) else ring_edge)
				elif on_midline:
					img.set_pixel(x, y, line_col)
				elif is_tech and (d >= 0.56 and d <= 0.572) and ((int(floor((ang + PI) * 8.0)) % 2) == 0):
					img.set_pixel(x, y, line_col)

	var tex := ImageTexture.create_from_image(img)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.88 if not is_tech else 0.45
	if emissive_str > 0.01:
		mat.emission_enabled = true
		mat.emission_texture = tex
		mat.emission_energy_multiplier = emissive_str
	mat.render_priority = -1
	return mat


func _spawn_pixel_prop_billboard(tex_path: String, pos: Vector3, height_m: float, flip_x: bool = false, tint: Color = Color(0.84, 0.85, 0.78)) -> void:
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
	sp.flip_h = flip_x
	sp.modulate = tint
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.pixel_size = height_m / maxf(1.0, float(tex.get_height()))
	sp.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
	sp.position = pos
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_arena_root.add_child(sp)


func _add_stone_staircase(base_pos: Vector3, steps: int, step_w: float, step_depth: float, total_h: float, dir_xz: Vector2, stone_mat: Material, trim_mat: Material) -> void:
	var step_h: float = total_h / float(maxi(1, steps))
	var d_norm: Vector2 = dir_xz.normalized() if dir_xz.length_squared() > 0.001 else Vector2(0.0, 1.0)
	var rot_y_deg: float = rad_to_deg(atan2(d_norm.x, d_norm.y))
	var holder := Node3D.new()
	holder.position = base_pos
	holder.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	for si in range(steps):
		var cur_h: float = total_h - float(si) * step_h
		var z_off: float = float(si) * step_depth
		HD2DEnvironment.add_box(holder, Vector3(step_w, cur_h, step_depth + 0.04), Vector3(0.0, cur_h * 0.5, z_off), stone_mat)
		HD2DEnvironment.add_box(holder, Vector3(step_w + 0.04, 0.055, step_depth + 0.08), Vector3(0.0, cur_h + 0.015, z_off + 0.02), trim_mat)
	var total_d: float = float(steps) * step_depth
	for sx in [-step_w * 0.5 - 0.18, step_w * 0.5 + 0.18]:
		HD2DEnvironment.add_box(holder, Vector3(0.36, total_h + 0.18, total_d + 0.24), Vector3(sx, (total_h + 0.18) * 0.5, total_d * 0.5 - step_depth * 0.5), trim_mat)
	_arena_root.add_child(holder)


func _add_theme_pylon(pos: Vector3, theme_id: String) -> void:
	if theme_id == "meadow_clearing" or theme_id == "triassic_stadium" or theme_id == "waterfront_shoreline":
		_arena_root.add_child(HD2DEnvironment.build_3d_streetlamp(pos))
		return
	var pylon := Node3D.new()
	pylon.position = pos
	var is_cyan := (theme_id == "storm_glass_deck")
	var is_gold := (theme_id == "epoch_observatory")
	var stone_col := Color(0.22, 0.26, 0.34) if (is_cyan or is_gold) else Color(0.26, 0.22, 0.22)
	var base_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/temple_wall_bw2.png", stone_col, Vector3(1.2, 1.8, 1.0), 0.58 if is_cyan else 0.88, true)
	var cap_col := Color(0.20, 0.88, 1.0) if is_cyan else (Color(1.0, 0.82, 0.34) if is_gold else Color(1.0, 0.44, 0.14))
	var cap_mat := HD2DEnvironment.make_emissive_mat(cap_col, 1.55)
	var h_m: float = 1.65 if is_cyan else (1.35 if is_gold else 0.78)
	var base_mi := MeshInstance3D.new()
	var b_cyl := CylinderMesh.new()
	b_cyl.top_radius = 0.26
	b_cyl.bottom_radius = 0.34
	b_cyl.height = h_m
	b_cyl.radial_segments = 6
	base_mi.mesh = b_cyl
	base_mi.position = Vector3(0.0, h_m * 0.5, 0.0)
	base_mi.material_override = base_mat
	pylon.add_child(base_mi)
	var cap_mi := MeshInstance3D.new()
	var c_cyl := CylinderMesh.new()
	c_cyl.top_radius = 0.14
	c_cyl.bottom_radius = 0.22
	c_cyl.height = 0.32
	c_cyl.radial_segments = 6
	cap_mi.mesh = c_cyl
	cap_mi.position = Vector3(0.0, h_m + 0.16, 0.0)
	cap_mi.material_override = cap_mat
	pylon.add_child(cap_mi)
	HD2DEnvironment.add_omni_glow(pylon, Vector3(0.0, h_m + 0.35, 0.0), cap_col, 1.05, 4.2)
	HD2DEnvironment.add_ground_shadow_decal(pylon, Vector3.ZERO, Vector2(1.0, 0.78), 0.60)
	_arena_root.add_child(pylon)


func _battle_earth(art: StandardMaterial3D, theme: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/arena_strata.gdshader")
	mat.render_priority = art.render_priority
	mat.set_shader_parameter("original",art.albedo_texture)
	mat.set_shader_parameter("tint",art.albedo_color)
	mat.set_shader_parameter("radius",Vector2(RING_W_M,RING_D_M)*.5)
	mat.set_shader_parameter("climate",{"meadow_clearing":1,"jurassic_canopy":2,"waterfront_shoreline":3,"triassic_stadium":4}.get(theme,0))
	return mat


func _build_themed_arena_diorama(theme_id: String, light_cfg: Dictionary) -> void:
	## Expanded 1.4x Sunken HD-2D Amphitheater with Softened High-Density Tiled Floors & Worn Sand Center Patch!
	var soft_cobble := "res://assets/battle/arena_outdoor_cobble_soft.png" if ResourceLoader.exists("res://assets/battle/arena_outdoor_cobble_soft.png") else "res://assets/tiles/bw2/mossy_cobble_hd2d.png"
	var soft_brick := "res://assets/battle/arena_stadium_brick_soft.png" if ResourceLoader.exists("res://assets/battle/arena_stadium_brick_soft.png") else "res://assets/tiles/bw2/carved_masonry_hd2d.png"
	var pit_tex := soft_cobble
	var pit_tint := Color(0.84, 0.78, 0.66)
	var pit_rough := 0.93
	var sand_patch_tint := Color(0.95, 0.90, 0.80, 0.88)
	var outer_tex := "res://assets/tiles/bw2/lush_grass_hd2d.png"
	var outer_tint := Color(0.56, 0.63, 0.45)
	var cliff_tint := Color(0.42, 0.39, 0.35)
	var masonry_tint := Color(0.68, 0.62, 0.52)
	var ledge_cap_tex := "res://assets/tiles/bw2/lush_grass_hd2d.png"
	var ledge_cap_tint := Color(0.50, 0.58, 0.40)
	var rock_debris_tint := Color(0.48, 0.44, 0.38)
	var stair_wood := false
	bare_outdoor_flame_count = 0
	has_center_sand_patch = false

	match theme_id:
		"waterfront_shoreline":
			pit_tex = soft_cobble
			pit_tint = Color(0.86, 0.79, 0.62)
			sand_patch_tint = Color(0.96, 0.91, 0.78, 0.90)
			outer_tex = soft_cobble
			outer_tint = Color(0.74, 0.66, 0.48)
			cliff_tint = Color(0.46, 0.44, 0.42)
			masonry_tint = Color(0.68, 0.56, 0.40)
			ledge_cap_tex = "res://assets/tiles/bw2/lush_grass_hd2d.png"
			ledge_cap_tint = Color(0.50, 0.62, 0.42)
			rock_debris_tint = Color(0.44, 0.46, 0.48)
			stair_wood = true
		"meadow_clearing":
			pit_tex = soft_cobble
			pit_tint = Color(0.85, 0.79, 0.67)
			sand_patch_tint = Color(0.94, 0.88, 0.76, 0.90)
			outer_tex = "res://assets/tiles/bw2/lush_grass_hd2d.png"
			outer_tint = Color(0.56, 0.64, 0.46)
			masonry_tint = Color(0.68, 0.62, 0.52)
			stair_wood = true
		"triassic_stadium":
			pit_tex = soft_brick
			pit_tint = Color(0.91, 0.83, 0.69)
			sand_patch_tint = Color(0.96, 0.89, 0.74, 0.86)
			outer_tex = soft_cobble
			outer_tint = Color(0.68, 0.60, 0.48)
			cliff_tint = Color(0.54, 0.45, 0.36)
			masonry_tint = Color(0.78, 0.68, 0.54)
			ledge_cap_tex = soft_brick
			ledge_cap_tint = Color(0.76, 0.66, 0.52)
			rock_debris_tint = Color(0.56, 0.48, 0.38)
		"volcanic_cavern":
			pit_tex = "res://assets/tiles/bw2/ancient_basalt_arena.png"
			pit_tint = Color(0.40, 0.33, 0.35)
			sand_patch_tint = Color(0.36, 0.28, 0.28, 0.36)
			outer_tex = "res://assets/tiles/bw2/cliff_rock_bw2.png"
			outer_tint = Color(0.24, 0.19, 0.22)
			cliff_tint = Color(0.24, 0.19, 0.22)
			masonry_tint = Color(0.40, 0.34, 0.34)
			ledge_cap_tex = "res://assets/tiles/bw2/ancient_basalt_arena.png"
			ledge_cap_tint = Color(0.32, 0.26, 0.28)
			rock_debris_tint = Color(0.28, 0.22, 0.24)
		"jurassic_canopy":
			pit_tex = soft_cobble
			pit_tint = Color(0.56, 0.60, 0.44)
			sand_patch_tint = Color(0.74, 0.72, 0.54, 0.80)
			outer_tex = "res://assets/tiles/bw2/lush_grass_hd2d.png"
			outer_tint = Color(0.38, 0.52, 0.34)
			cliff_tint = Color(0.32, 0.36, 0.28)
			masonry_tint = Color(0.48, 0.54, 0.42)
			ledge_cap_tex = "res://assets/tiles/bw2/lush_grass_hd2d.png"
			ledge_cap_tint = Color(0.34, 0.48, 0.30)
			rock_debris_tint = Color(0.36, 0.42, 0.32)
		"storm_glass_deck":
			pit_tex = "res://assets/tiles/bw2/lab_obsidian_deck.png"
			pit_tint = Color(0.56, 0.64, 0.78)
			pit_rough = 0.36
			sand_patch_tint = Color(0.48, 0.56, 0.68, 0.34)
			outer_tex = "res://assets/tiles/bw2/temple_wall_bw2.png"
			outer_tint = Color(0.32, 0.38, 0.52)
			cliff_tint = Color(0.28, 0.34, 0.46)
			masonry_tint = Color(0.44, 0.52, 0.64)
			ledge_cap_tex = "res://assets/tiles/bw2/lab_obsidian_deck.png"
			ledge_cap_tint = Color(0.40, 0.48, 0.60)
			rock_debris_tint = Color(0.32, 0.38, 0.50)
		"kpg_crater":
			pit_tex = "res://assets/tiles/bw2/ancient_basalt_arena.png"
			pit_tint = Color(0.30, 0.26, 0.34)
			sand_patch_tint = Color(0.42, 0.34, 0.38, 0.64)
			outer_tex = "res://assets/tiles/bw2/cliff_rock_bw2.png"
			outer_tint = Color(0.20, 0.16, 0.24)
			cliff_tint = Color(0.20, 0.17, 0.25)
			masonry_tint = Color(0.32, 0.26, 0.34)
			ledge_cap_tex = "res://assets/tiles/bw2/ancient_basalt_arena.png"
			ledge_cap_tint = Color(0.26, 0.21, 0.28)
			rock_debris_tint = Color(0.24, 0.20, 0.26)
		"epoch_observatory":
			pit_tex = "res://assets/tiles/bw2/lab_obsidian_deck.png"
			pit_tint = Color(0.36, 0.38, 0.48)
			pit_rough = 0.42
			sand_patch_tint = Color(0.62, 0.56, 0.44, 0.36)
			outer_tex = "res://assets/tiles/bw2/ancient_basalt_arena.png"
			outer_tint = Color(0.20, 0.23, 0.32)
			cliff_tint = Color(0.24, 0.26, 0.36)
			masonry_tint = Color(0.46, 0.44, 0.52)
			ledge_cap_tex = soft_brick
			ledge_cap_tint = Color(0.48, 0.46, 0.50)
			rock_debris_tint = Color(0.30, 0.32, 0.40)

	active_floor_texture_path = pit_tex

	var cliff_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", cliff_tint, Vector3(2.8, 1.6, 1.0), 0.94, true)
	var masonry_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", masonry_tint, Vector3(2.2, 1.5, 1.0), 0.90, true)
	var stair_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.56, 0.38, 0.22), Vector3(2.0, 2.0, 1.0)) if stair_wood else masonry_mat
	var stone_step_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.38, 0.25, 0.14), Vector3(2.0, 1.0, 1.0)) if stair_wood else HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", masonry_tint.lightened(0.08), Vector3(1.8, 1.8, 1.0), 0.90, true)
	var terrace_floor_mat := HD2DEnvironment.make_pixel_mat(soft_cobble, masonry_tint.lightened(0.05), Vector3(5.5, 2.4, 1.0), 0.92, true)
	var ledge_cap_mat := HD2DEnvironment.make_pixel_mat(ledge_cap_tex, ledge_cap_tint, Vector3(4.0, 2.2, 1.0), 0.92, true)

	# 1. High-Density Tiled Surround Ground (132m x 112m so wide camera zoom never sees empty void!)
	var outer_mat := HD2DEnvironment.make_pixel_mat(outer_tex, outer_tint, Vector3(66.0, 56.0, 1.0), 0.94)
	var outer := MeshInstance3D.new()
	var op := PlaneMesh.new()
	op.size = Vector2(132.0, 112.0)
	outer.mesh = op
	outer.position = Vector3(0.0, -0.025, -4.0)
	outer.material_override = outer_mat
	outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arena_root.add_child(outer)

	# 2. High-Density Tiled Spacious Combat Floor Pad (34.4m x 19.6m — world-triplanar texels matched 1:1 to Sprite3D scale!)
	var pit_mat := HD2DEnvironment.make_pixel_mat(pit_tex, pit_tint, Vector3(0.45, 0.45, 0.45), pit_rough, true).duplicate() as StandardMaterial3D
	pit_mat.uv1_world_triplanar = true
	var pit_mi := MeshInstance3D.new()
	pit_mi.name = "HighDensityArenaFloor"
	var pit_cyl := CylinderMesh.new()
	pit_cyl.top_radius = 1.0
	pit_cyl.bottom_radius = 1.015
	pit_cyl.height = 0.04
	pit_cyl.radial_segments = 64
	pit_mi.mesh = pit_cyl
	pit_mi.scale = Vector3(RING_W_M * 0.495, 1.0, RING_D_M * 0.495)
	pit_mi.position = Vector3(0.0, -0.005, 0.0)
	pit_mi.material_override = preload("res://scripts/hd2d/battle_venue.gd").shelf(pit_mat,theme_id,location_set)
	pit_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arena_root.add_child(pit_mi)

	# 2a. Smooth HD-2D Grassy / Ochre Basin Arena Floor Backdrop OR Soft Packed-Earth Center Patch!
	var use_stadium_bleachers := show_spectators
	var grassy_hd2d_path := "res://assets/battle/grassy_arena_floor_hd2d.png"
	var ochre_hd2d_path := "res://assets/battle/ochre_basin_arena_floor_hd2d.png"
	var use_hd2d_grassy_floor := (not use_stadium_bleachers) and (theme_id in ["meadow_clearing", "jurassic_canopy"]) and ResourceLoader.exists(grassy_hd2d_path)
	var use_hd2d_ochre_floor := (theme_id == "triassic_stadium") and ResourceLoader.exists(ochre_hd2d_path)
	if use_hd2d_grassy_floor:
		var gf_tex := ResourceLoader.load(grassy_hd2d_path) as Texture2D
		if gf_tex != null:
			var gf_mi := MeshInstance3D.new()
			gf_mi.name = "GrassyArenaHD2DFloor"
			var gf_qm := QuadMesh.new()
			gf_qm.size = Vector2(RING_W_M * 1.11, RING_D_M * 1.09)
			gf_mi.mesh = gf_qm
			gf_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			gf_mi.position = Vector3(0.0, 0.019, 0.0)
			var gf_mat := StandardMaterial3D.new()
			gf_mat.albedo_texture = gf_tex
			gf_mat.albedo_color = Color(0.86, 0.90, 0.80) if theme_id == "jurassic_canopy" else Color(0.95, 0.94, 0.90)
			gf_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			gf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gf_mat.roughness = 0.93
			gf_mat.render_priority = -2
			gf_mi.material_override = _battle_earth(gf_mat,theme_id)
			gf_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_arena_root.add_child(gf_mi)
			has_center_sand_patch = true
	elif use_hd2d_ochre_floor:
		var of_tex := ResourceLoader.load(ochre_hd2d_path) as Texture2D
		if of_tex != null:
			var of_mi := MeshInstance3D.new()
			of_mi.name = "OchreBasinHD2DFloor"
			var of_qm := QuadMesh.new()
			of_qm.size = Vector2(RING_W_M * 1.08, RING_D_M * 1.08)
			of_mi.mesh = of_qm
			of_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			of_mi.position = Vector3(0.0, 0.019, 0.0)
			var of_mat := StandardMaterial3D.new()
			of_mat.albedo_texture = of_tex
			of_mat.albedo_color = Color(0.96, 0.93, 0.88)
			of_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			of_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			of_mat.roughness = 0.92
			of_mat.render_priority = -2
			of_mi.material_override = _battle_earth(of_mat,theme_id)
			of_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_arena_root.add_child(of_mi)
			has_center_sand_patch = true
	else:
		var sand_patch_path := "res://assets/battle/arena_center_sand_patch.png"
		if ResourceLoader.exists(sand_patch_path):
			var sand_tex := ResourceLoader.load(sand_patch_path) as Texture2D
			if sand_tex != null:
				var sand_mi := MeshInstance3D.new()
				sand_mi.name = "ArenaCenterSandPatch"
				var sand_qm := QuadMesh.new()
				sand_qm.size = Vector2(RING_W_M * 0.64, RING_D_M * 0.66)
				sand_mi.mesh = sand_qm
				sand_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
				# Floor cylinder top is at y = +0.015; place worn sand center cleanly above at y = +0.017 and below ring decal (+0.021)!
				sand_mi.position = Vector3(0.0, 0.017, 0.0)
				var sand_mat := StandardMaterial3D.new()
				sand_mat.albedo_texture = sand_tex
				sand_mat.albedo_color = sand_patch_tint
				sand_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				sand_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sand_mat.roughness = 0.94
				sand_mat.render_priority = -2
				sand_mi.material_override = _battle_earth(sand_mat,theme_id)
				sand_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_arena_root.add_child(sand_mi)
				has_center_sand_patch = true

	# Soft overhead combat-floor rim fill for dark themes so sprites & stone floor tiles read clearly without washout!
	if theme_id in ["volcanic_cavern", "storm_glass_deck", "kpg_crater", "epoch_observatory"]:
		var fill_col := Color(1.0, 0.78, 0.56) if theme_id == "volcanic_cavern" else (Color(0.54, 0.84, 1.0) if theme_id == "storm_glass_deck" else (Color(1.0, 0.62, 0.48) if theme_id == "kpg_crater" else Color(1.0, 0.88, 0.58)))
		var fill_e := 1.72 if theme_id == "volcanic_cavern" else 1.55
		HD2DEnvironment.add_omni_glow(_arena_root, Vector3(0.0, 7.2, 0.8), fill_col, fill_e, 32.0)

	# 2b. Arena Ground Markings & Boundary Decal (skipped on HD-2D Grassy & Ochre Basin floors which have hand-carved curbs!)
	if not use_hd2d_grassy_floor and not use_hd2d_ochre_floor:
		var ring_mi := MeshInstance3D.new()
		ring_mi.name = "ArenaBoundaryRingDecal"
		var ring_qm := QuadMesh.new()
		ring_qm.size = Vector2(RING_W_M, RING_D_M)
		ring_mi.mesh = ring_qm
		ring_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		ring_mi.position = Vector3(0.0, 0.021, 0.0)
		ring_mi.material_override = _make_arena_ring_decal_mat(theme_id, use_stadium_bleachers)
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_arena_root.add_child(ring_mi)

	# 2c. Strict Context-Based Stadium vs Natural Battleground Gating:
	#     show_spectators == true  -> Official Stadium (Bleachers + Pixel-Art NPC Crowd + Competitive Rim)
	#     show_spectators == false -> Natural Habitat Clearing (Zero Bleachers, Zero Crowd, Earthy Natural Rim)
	_build_perimeter_energy_rim(theme_id, use_stadium_bleachers, use_hd2d_grassy_floor or use_hd2d_ochre_floor)

	# 2d. Grounded Sideline Trainer Coaching Boxes ONLY in official stadium matches
	#     (Natural field/rival/wild encounters stand naturally on grassy/mossy ground!)
	if use_stadium_bleachers:
		for coach_x in [-10.2, 10.2]:
			var pad_col := Color(0.20, 0.62, 0.96) if coach_x < 0.0 else Color(0.96, 0.30, 0.24)
			HD2DEnvironment.add_box(_arena_root, Vector3(2.35, 0.14, 1.65), Vector3(coach_x, 0.05, -7.25), masonry_mat)
			HD2DEnvironment.add_box(_arena_root, Vector3(2.15, 0.03, 0.10), Vector3(coach_x, 0.13, -6.48), HD2DEnvironment.make_emissive_mat(pad_col, 1.35), false)

	# 3. Outer Backdrop: Official Tiered Stadium Bleachers + Pixel-Art NPC Crowd vs Natural Habitat Clearing!
	if use_stadium_bleachers:
		_build_tiered_stadium_bleachers(theme_id, cliff_mat, masonry_mat, stair_mat, stone_step_mat, terrace_floor_mat)
	else:
		_build_natural_wild_outer_scenery(theme_id, cliff_mat, masonry_mat, ledge_cap_mat, rock_debris_tint)

	# 4. Corner Lanterns / Pylons (stadium matches use full stadium pylons; natural habitats only add atmospheric braziers for dark/volcanic/ruin locales!)
	if use_stadium_bleachers or (theme_id in ["volcanic_cavern", "kpg_crater", "storm_glass_deck", "epoch_observatory"]):
		for p_pos in [
			Vector3(-14.6, 0.0, -6.2),
			Vector3(14.6, 0.0, -6.2),
			Vector3(-15.2, 0.0, 6.0),
			Vector3(15.2, 0.0, 6.0),
		]:
			_add_theme_pylon(p_pos, theme_id)

	# 5. Theme-Specific Atmospheric Perimeter Lights & Signature Setpieces
	var perim_col: Color = light_cfg.get("perimeter_light_color", Color(0, 0, 0, 0)) as Color
	var perim_energy: float = float(light_cfg.get("perimeter_light_energy", 0.0))
	if perim_energy > 0.05:
		for lpos in [
			Vector3(-11.5, 2.1, -9.8), Vector3(11.5, 2.1, -9.8),
			Vector3(-16.5, 1.8, 0.8), Vector3(16.5, 1.8, 0.8),
		]:
			HD2DEnvironment.add_omni_glow(_arena_root, lpos, perim_col, perim_energy * 1.15, 11.0)

	match theme_id:
		"waterfront_shoreline":
			# Shimmering sunlit coastal bay behind the spacious shoreline arena!
			HD2DEnvironment.build_water_plane(_arena_root, Vector2(92.0, 40.0), Vector3(0.0, -0.05, -24.0), Vector2(44.0, 20.0))
			var pier_wood := HD2DEnvironment.make_interior_wood_mat(Color(0.56, 0.39, 0.24), Vector3(4.0, 1.0, 1.0))
			var pier_dk := HD2DEnvironment.make_interior_wood_mat(Color(0.32, 0.21, 0.13), Vector3(1.0, 1.0, 1.0))
			HD2DEnvironment.add_box(_arena_root, Vector3(32.0, 0.16, 2.2), Vector3(0.0, 0.05, -10.8), pier_wood)
			for px_m in [-14.0, -9.5, -5.0, 0.0, 5.0, 9.5, 14.0]:
				var post := MeshInstance3D.new()
				var pc := CylinderMesh.new()
				pc.top_radius = 0.20
				pc.bottom_radius = 0.22
				pc.height = 1.35
				pc.radial_segments = 8
				post.mesh = pc
				post.position = Vector3(px_m, 0.56, -11.7)
				post.material_override = pier_dk
				_arena_root.add_child(post)

		"volcanic_cavern":
			# Glowing molten magma rivers outside the spacious volcanic ring + towering basalt spires + amber crystals!
			var lava_mat := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.34, 0.08), 1.85)
			for f_spec in [
				[Vector3(-10.5, 0.01, -11.2), Vector3(11.0, 0.05, 1.25), 10.0],
				[Vector3(10.5, 0.01, -11.0), Vector3(11.0, 0.05, 1.20), -11.0],
				[Vector3(-18.4, 0.01, 1.2), Vector3(1.35, 0.05, 11.0), 6.0],
				[Vector3(18.4, 0.01, 1.0), Vector3(1.35, 0.05, 11.0), -6.0],
			]:
				HD2DEnvironment.add_box(_arena_root, f_spec[1] as Vector3, f_spec[0] as Vector3, lava_mat, false, Vector3(0.0, float(f_spec[2]), 0.0))
			for bc in [Vector3(-17.8, 0.0, -9.2), Vector3(17.8, 0.0, -9.2), Vector3(-18.6, 0.0, 5.5), Vector3(18.6, 0.0, 5.5)]:
				_arena_root.add_child(HD2DEnvironment.build_hex_basalt_cluster(bc, 1.35, true))
			for ac in [Vector3(-5.8, 0.0, -10.8), Vector3(5.8, 0.0, -10.8), Vector3(-17.4, 0.0, -2.5), Vector3(17.4, 0.0, -2.5)]:
				_arena_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(ac, 1.05, true))
			_build_caldera_magma_vent_grates()

		"storm_glass_deck":
			# Glowing cyan storm-glass monoliths rising cleanly behind the stadium perimeter
			var brass_m := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color(0.76, 0.60, 0.28), Vector3.ONE, 0.45, true)
			brass_m.metallic = 0.35
			var cyan_rail := HD2DEnvironment.make_emissive_mat(Color(0.14, 0.84, 1.0), 1.45)
			for sg_x in [-13.5, -6.5, 6.5, 13.5]:
				HD2DEnvironment.add_box(_arena_root, Vector3(0.88, 4.4, 0.72), Vector3(sg_x, 2.2, -11.4), masonry_mat)
				HD2DEnvironment.add_box(_arena_root, Vector3(0.30, 3.8, 0.78), Vector3(sg_x, 2.2, -11.4), cyan_rail, false)
				HD2DEnvironment.add_box(_arena_root, Vector3(1.02, 0.16, 0.82), Vector3(sg_x, 4.48, -11.4), brass_m)

		"kpg_crater":
			# Shattered obsidian crater with wide amber/crimson tectonic rifts & broken Tri-Splicer monoliths!
			var rift_mat := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.32, 0.22), 1.90)
			var amber_mat := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.66, 0.16), 1.75)
			for rk in [
				[Vector3(-10.5, 0.01, -11.2), Vector3(11.5, 0.05, 0.85), 14.0, true],
				[Vector3(10.5, 0.01, -11.2), Vector3(11.5, 0.05, 0.85), -14.0, false],
				[Vector3(-18.2, 0.01, 2.2), Vector3(0.95, 0.05, 11.2), -10.0, false],
				[Vector3(18.2, 0.01, 2.2), Vector3(0.95, 0.05, 11.2), 10.0, true],
			]:
				HD2DEnvironment.add_box(_arena_root, rk[1] as Vector3, rk[0] as Vector3, rift_mat if bool(rk[3]) else amber_mat, false, Vector3(0.0, float(rk[2]), 0.0))
			for px in [-12.0, 0.0, 12.0]:
				_arena_root.add_child(HD2DEnvironment.build_ruined_column(Vector3(px, 0.0, -12.6), 4.0 if px == 0.0 else 3.1, true))
				_arena_root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(px, 0.0, -11.0), 1.05, true))

		"epoch_observatory":
			# Grand spire horizon + grounded carved basalt stone braziers framing the observatory rim (zero bare grass flames!)
			_arena_root.add_child(HD2DEnvironment.build_epoch_citadel_horizon(Vector3(0.0, 2.4, -29.0)))
			for gx in [-13.4, -5.8, 5.8, 13.4]:
				_arena_root.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(gx, 0.0, -10.8), 1.02, true))

		"triassic_stadium":
			# Grounded carved basalt stone braziers flanking the stadium grand entrance (never bare grass flames!)
			for b_pos in [Vector3(-4.2, 0.0, -9.8), Vector3(4.2, 0.0, -9.8)]:
				_arena_root.add_child(HD2DEnvironment.build_3d_stone_brazier(b_pos, 0.92, true))

		_:
			# Natural outdoor clearings stay 100% clean natural foliage & stone — ZERO bare flames on grass!
			pass

	# 6. Story-Matched Volumetric God-Ray Shafts cutting visibly across the upper battle arena!
	var ray_col: Color = light_cfg.get("godray_color", Color(1.0, 0.94, 0.80)) as Color
	var ray_alpha: float = float(light_cfg.get("godray_alpha", 0.16))
	if ray_alpha > 0.02:
		_arena_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(-7.4, 8.2, -5.6), 4.2, 12.6, Vector3(14.0, -24.0, -26.0), ray_col, clampf(ray_alpha * 1.25, 0.11, 0.23)))
		_arena_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(0.4, 8.6, -5.2), 3.8, 13.0, Vector3(14.0, -22.0, -24.0), ray_col, clampf(ray_alpha * 1.12, 0.10, 0.21)))
		_arena_root.add_child(HD2DEnvironment.build_volumetric_light_shaft(Vector3(6.8, 8.4, -5.8), 4.4, 12.8, Vector3(14.0, -24.0, -26.0), ray_col, clampf(ray_alpha * 1.20, 0.11, 0.22)))


func _build_caldera_magma_vent_grates() -> void:
	## Builds 4 flush carved-basalt magma vent grates on the Volcanic Cavern arena floor
	## at y = 0.0235 (strictly between ArenaBoundaryRingDecal=0.021 and BattleImpactScar=0.026)
	## so Caldera Magma Vent hazards have grounded 3D landmarks with zero Z-fighting!
	var vents_root := Node3D.new()
	vents_root.name = "CalderaMagmaVentGrates"
	_arena_root.add_child(vents_root)

	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(64):
		for x in range(64):
			var dx := (float(x) - 31.5) / 28.5
			var dy := (float(y) - 31.5) / 28.5
			var ang := atan2(dy, dx)
			# Octagonal basalt stone framing with organic chipped outer stones
			var oct_r := maxf(maxf(absf(dx), absf(dy)), (absf(dx) + absf(dy)) * 0.7071)
			var chip := sin(ang * 8.0) * 0.045 + cos(ang * 16.0) * 0.02
			var d_stone := oct_r + chip
			var d_rad := sqrt(dx * dx + dy * dy)
			if d_stone > 1.0:
				continue
			if d_stone > 0.94:
				# Crisp dark volcanic outline
				img.set_pixel(x, y, Color("#151014"))
			elif d_stone > 0.74:
				# Carved chipped obsidian stone collar with radial stone joints & glowing cracks
				var joint := absf(fmod(ang + PI, TAU / 8.0)) < 0.065
				var hi_side := (dx + dy) < -0.18
				if joint:
					img.set_pixel(x, y, Color("#FF561C") if d_stone < 0.84 else Color("#1B1418"))
				else:
					var grain := ((x * 7 + y * 13) % 5 == 0)
					img.set_pixel(x, y, Color("#4D4246") if (hi_side and not grain) else (Color("#272024") if not hi_side else Color("#382F34")))
			elif d_rad > 0.62:
				# Riveted aged-bronze inner bezel ring
				var rivet := absf(fmod(ang + PI, TAU / 8.0) - TAU / 16.0) < 0.09 and absf(d_rad - 0.67) < 0.032
				if rivet:
					img.set_pixel(x, y, Color("#C6934B"))
				else:
					img.set_pixel(x, y, Color("#6C4A30") if (dx + dy) < 0.0 else Color("#3E291C"))
			else:
				# Forged dark-iron cross-grate & inner hub over flickering multi-tone magma core
				var on_bar := (absf(float(x) - 31.5) <= 2.2 or absf(float(y) - 31.5) <= 2.2)
				var on_diag := (absf(absf(dx) - absf(dy)) < 0.055 and d_rad > 0.34)
				var on_hub := d_rad < 0.16
				if on_bar or on_diag or on_hub:
					var bevel := ((x == 30 or y == 30) and on_bar) or (on_hub and (dx + dy) < -0.02)
					img.set_pixel(x, y, Color("#56484E") if bevel else Color("#231C22"))
				else:
					var heat := clampf(1.0 - d_rad / 0.62, 0.0, 1.0)
					var dither := 0.06 if ((x + y) % 2 == 0) else -0.06
					var h_q := clampf(floor((heat + dither) * 4.0) / 4.0, 0.0, 1.0)
					var col := Color("#9A1F14").lerp(Color("#FF5818"), minf(1.0, h_q * 1.45)).lerp(Color("#FFE168"), maxf(0.0, h_q - 0.45) * 1.6)
					col.a = 0.96
					img.set_pixel(x, y, col)
	var vent_tex := ImageTexture.create_from_image(img)
	var emi_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	emi_img.fill(Color(0, 0, 0, 1))
	for ey_i in range(64):
		for ex_i in range(64):
			var pc := img.get_pixel(ex_i, ey_i)
			if pc.a > 0.5 and pc.r > 0.55 and pc.r > pc.b * 1.8:
				emi_img.set_pixel(ex_i, ey_i, Color(pc.r, pc.g, pc.b, 1.0))
	var vent_emi_tex := ImageTexture.create_from_image(emi_img)

	var vmat := StandardMaterial3D.new()
	vmat.albedo_texture = vent_tex
	vmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	vmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vmat.emission_enabled = true
	vmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	vmat.emission = Color.WHITE
	vmat.emission_texture = vent_emi_tex
	vmat.emission_energy_multiplier = 2.15
	vmat.render_priority = -1

	var ember_img := Image.create(6, 6, false, Image.FORMAT_RGBA8)
	ember_img.fill(Color(0, 0, 0, 0))
	for ey in range(1, 5):
		for ex in range(1, 5):
			var is_core := (ex >= 2 and ex <= 3 and ey >= 2 and ey <= 3)
			ember_img.set_pixel(ex, ey, Color("#FFE278") if is_core else Color("#FF5A1F", 0.86))
	var ember_tex := ImageTexture.create_from_image(ember_img)

	var vent_coords: Array[Vector3] = [
		Vector3(-6.2, 0.0235, -3.1),
		Vector3(6.2, 0.0235, -3.1),
		Vector3(-5.8, 0.0235, 3.2),
		Vector3(5.8, 0.0235, 3.2),
	]
	for vi in range(vent_coords.size()):
		var vp: Vector3 = vent_coords[vi]
		var grate := MeshInstance3D.new()
		grate.name = "MagmaVentGrate_%d" % vi
		var qm := QuadMesh.new()
		qm.size = Vector2(2.35, 2.05)
		grate.mesh = qm
		grate.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		grate.position = vp
		grate.material_override = vmat
		grate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vents_root.add_child(grate)

		HD2DEnvironment.add_omni_glow(vents_root, Vector3(vp.x, 0.55, vp.z), Color("#FF6A24"), 1.48, 6.4)

		var embers := CPUParticles3D.new()
		embers.name = "MagmaVentEmbers_%d" % vi
		embers.position = Vector3(vp.x, 0.08, vp.z)
		embers.amount = 10
		embers.lifetime = 1.15
		embers.preprocess = 0.6
		embers.emitting = true
		embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		embers.emission_box_extents = Vector3(0.65, 0.04, 0.55)
		embers.direction = Vector3(0.0, 1.0, 0.0)
		embers.spread = 22.0
		embers.gravity = Vector3(0.0, 0.55, 0.0)
		embers.initial_velocity_min = 0.65
		embers.initial_velocity_max = 1.45
		embers.scale_amount_min = 0.65
		embers.scale_amount_max = 1.15
		var ep_mesh := QuadMesh.new()
		ep_mesh.size = Vector2(0.18, 0.18)
		var ep_mat := StandardMaterial3D.new()
		ep_mat.albedo_texture = ember_tex
		ep_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		ep_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ep_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ep_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		ep_mat.billboard_keep_scale = true
		ep_mat.render_priority = 3
		ep_mesh.material = ep_mat
		embers.mesh = ep_mesh
		vents_root.add_child(embers)


func _build_perimeter_energy_rim(theme_id: String, is_stadium: bool, is_hd2d_grassy: bool = false) -> void:
	## Builds a crisp 3D glowing PB Ranked stadium/energy perimeter boundary ring tracing the 34.4m x 19.6m ellipse!
	var rim_root := Node3D.new()
	rim_root.name = "PerimeterEnergyRim"
	_arena_root.add_child(rim_root)

	var rx := RING_W_M * (0.502 if is_hd2d_grassy else 0.495)
	var rz := RING_D_M * (0.502 if is_hd2d_grassy else 0.495)
	var segments := 56

	var left_col := Color(0.18, 0.72, 1.0)    # Competitive PB Blue (Player half)
	var right_col := Color(1.0, 0.28, 0.24)   # Competitive PB Crimson (Opponent half)
	var mid_col := Color(1.0, 0.76, 0.22)     # Hammered Amber center markers
	if not is_stadium:
		match theme_id:
			"volcanic_cavern", "kpg_crater":
				left_col = Color(1.0, 0.56, 0.18)
				right_col = Color(1.0, 0.30, 0.16)
				mid_col = Color(1.0, 0.80, 0.30)
			"jurassic_canopy", "meadow_clearing":
				left_col = Color(0.20, 0.80, 1.0)
				right_col = Color(1.0, 0.30, 0.24)
				mid_col = Color(1.0, 0.78, 0.26)
			"waterfront_shoreline":
				left_col = Color(0.20, 0.84, 1.0)
				right_col = Color(1.0, 0.32, 0.24)
				mid_col = Color(1.0, 0.84, 0.38)

	var rim_energy := 1.48 if is_stadium else (0.55 if is_hd2d_grassy else 0.96)
	var mat_l := HD2DEnvironment.make_emissive_mat(left_col, rim_energy)
	var mat_r := HD2DEnvironment.make_emissive_mat(right_col, rim_energy)
	var mat_m := HD2DEnvironment.make_emissive_mat(mid_col, 1.65 if is_stadium else (0.52 if is_hd2d_grassy else 0.92))
	var curb_col := Color(0.32, 0.34, 0.40) if is_stadium else Color(0.46, 0.43, 0.36)
	var curb_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", curb_col, Vector3(1.0, 1.0, 1.0), 0.78 if is_stadium else 0.92, true)

	# Subtle team rim bounce lights reinforcing Player Blue/Cyan (left) vs Opponent Crimson/Red (right) halves!
	HD2DEnvironment.add_omni_glow(rim_root, Vector3(-13.8, 0.65, 0.0), left_col, 0.56 if is_stadium else 0.32, 12.0)
	HD2DEnvironment.add_omni_glow(rim_root, Vector3(13.8, 0.65, 0.0), right_col, 0.56 if is_stadium else 0.32, 12.0)

	for i in range(segments):
		var a0 := (float(i) / float(segments)) * TAU
		var a1 := (float(i + 1) / float(segments)) * TAU
		var p0 := Vector3(cos(a0) * rx, 0.0, sin(a0) * rz)
		var p1 := Vector3(cos(a1) * rx, 0.0, sin(a1) * rz)
		var mid_p := (p0 + p1) * 0.5
		var seg_vec := p1 - p0
		var seg_len := seg_vec.length() + 0.06
		var yaw := -atan2(seg_vec.z, seg_vec.x)

		# Low beveled stone rail (omitted on natural HD-2D Grassy Arena so hand-carved mossy stones remain unobstructed!)
		if not is_hd2d_grassy:
			var base_mi := MeshInstance3D.new()
			var base_box := BoxMesh.new()
			base_box.size = Vector3(seg_len, 0.14 if is_stadium else 0.07, 0.28 if is_stadium else 0.24)
			base_mi.mesh = base_box
			base_mi.position = Vector3(mid_p.x, 0.07 if is_stadium else 0.035, mid_p.z)
			base_mi.rotation.y = yaw
			base_mi.material_override = curb_mat
			base_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rim_root.add_child(base_mi)

		# Crisp luminous energy strip on stadium rim (delicate slim thread along outer stone curb on HD-2D Grassy Arena)
		var is_center_marker := absf(mid_p.x) < 1.35
		var glow_mat := mat_m if is_center_marker else (mat_l if mid_p.x < 0.0 else mat_r)
		var glow_mi := MeshInstance3D.new()
		var glow_box := BoxMesh.new()
		glow_box.size = Vector3(seg_len, 0.09 if is_stadium else (0.022 if is_hd2d_grassy else 0.035), 0.11 if is_stadium else (0.048 if is_hd2d_grassy else 0.075))
		glow_mi.mesh = glow_box
		glow_mi.position = Vector3(mid_p.x, 0.18 if is_stadium else (0.032 if is_hd2d_grassy else 0.08), mid_p.z)
		glow_mi.rotation.y = yaw
		glow_mi.material_override = glow_mat
		glow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rim_root.add_child(glow_mi)

		# Vertical holographic boundary posts ONLY in official stadium arenas!
		if is_stadium and i % 7 == 0:
			var post_mi := MeshInstance3D.new()
			var post_box := BoxMesh.new()
			post_box.size = Vector3(0.22, 0.52, 0.22)
			post_mi.mesh = post_box
			post_mi.position = Vector3(p0.x, 0.26, p0.z)
			post_mi.material_override = curb_mat
			rim_root.add_child(post_mi)

			var cap_mi := MeshInstance3D.new()
			var cap_box := BoxMesh.new()
			cap_box.size = Vector3(0.26, 0.14, 0.26)
			cap_mi.mesh = cap_box
			cap_mi.position = Vector3(p0.x, 0.56, p0.z)
			cap_mi.material_override = glow_mat
			cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rim_root.add_child(cap_mi)


func _build_tiered_stadium_bleachers(
	theme_id: String,
	cliff_mat: Material,
	masonry_mat: Material,
	stair_mat: Material,
	trim_mat: Material,
	terrace_mat: Material
) -> void:
	## Multi-tiered Official Competitive Stadium Bleachers (Apex Trials / Gyms, Elite 4 / Council,
	## Champion / Cup Finals, Battle Tower / Dojo) populated with authentic chibi pixel-art NPCs
	## and occasional tiny seated partner creatures via StadiumSpectatorManager!
	var bleacher_root := Node3D.new()
	bleacher_root.name = "TieredStadiumBleachers"
	_arena_root.add_child(bleacher_root)

	var bench_mat := HD2DEnvironment.make_interior_wood_mat(Color(0.46, 0.32, 0.20), Vector3(5.0, 1.0, 1.0))
	if theme_id in ["storm_glass_deck", "epoch_observatory"]:
		bench_mat = HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/lab_obsidian_deck.png", Color(0.28, 0.34, 0.46), Vector3(5.0, 1.0, 1.0), 0.55, true)

	# 1. Main North 3-Tier Grandstand (framed clearly BELOW the top HUD bars with crisp chibi pixel-art NPCs!)
	for tier in range(3):
		var ty := 0.52 + float(tier) * 0.96
		var tz := -10.6 - float(tier) * 1.90
		var tw := 35.0 + float(tier) * 2.4
		HD2DEnvironment.add_box(bleacher_root, Vector3(tw, ty, 1.85), Vector3(0.0, ty * 0.5, tz), masonry_mat if tier > 0 else cliff_mat)
		HD2DEnvironment.add_box(bleacher_root, Vector3(tw + 0.15, 0.12, 1.95), Vector3(0.0, ty + 0.05, tz), terrace_mat)
		HD2DEnvironment.add_box(bleacher_root, Vector3(tw - 1.2, 0.22, 0.60), Vector3(0.0, ty + 0.19, tz + 0.30), bench_mat)

	# Stadium front retaining balustrade & central grand staircase down to pitch level
	HD2DEnvironment.add_box(bleacher_root, Vector3(35.0, 0.28, 0.26), Vector3(0.0, 0.68, -9.66), trim_mat)
	_add_stone_staircase(Vector3(0.0, 0.0, -9.58), 3, 3.4, 0.30, 0.56, Vector2(0.0, 1.0), stair_mat, trim_mat)

	# 2. Angled NW & NE Side Bleacher Wings framing the stadium bowl!
	for side_s in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.position = Vector3(side_s * 18.6, 0.0, -6.6)
		wing.rotation_degrees = Vector3(0.0, -side_s * 34.0, 0.0)
		bleacher_root.add_child(wing)
		for wt in range(2):
			var wy := 0.58 + float(wt) * 0.98
			var wz := -float(wt) * 1.85
			HD2DEnvironment.add_box(wing, Vector3(11.0, wy, 1.78), Vector3(0.0, wy * 0.5, wz), masonry_mat)
			HD2DEnvironment.add_box(wing, Vector3(11.1, 0.12, 1.88), Vector3(0.0, wy + 0.05, wz), terrace_mat)
			HD2DEnvironment.add_box(wing, Vector3(10.2, 0.20, 0.55), Vector3(0.0, wy + 0.19, wz + 0.28), bench_mat)

	# 3. Authentic Chibi Pixel-Art NPC Audience + Seated Partner Creatures (ZERO color-pill strips, ZERO combatant clones!)
	spectator_manager = StadiumSpectatorManager.new()
	spectator_manager.name = "StadiumSpectatorManager"
	bleacher_root.add_child(spectator_manager)
	spectator_manager.build_crowd(theme_id, 2026, _get_excluded_spectator_sheet_paths())

	# 4. Subtle Sandstone Stadium Floodlight Towers framing the upper rim
	var pole_mat := HD2DEnvironment.make_pixel_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", Color(0.56, 0.50, 0.42), Vector3(1.0, 3.0, 1.0), 0.84, true)
	var lamp_mat := HD2DEnvironment.make_emissive_mat(Color(1.0, 0.92, 0.76), 1.55)
	for tower_x in [-16.2, -8.2, 8.2, 16.2]:
		HD2DEnvironment.add_box(bleacher_root, Vector3(0.50, 5.8, 0.50), Vector3(tower_x, 2.9, -16.4), pole_mat)
		HD2DEnvironment.add_box(bleacher_root, Vector3(1.9, 0.46, 0.36), Vector3(tower_x, 5.8, -16.15), pole_mat)
		HD2DEnvironment.add_box(bleacher_root, Vector3(1.55, 0.28, 0.14), Vector3(tower_x, 5.8, -15.92), lamp_mat, false)


func _build_natural_wild_outer_scenery(
	theme_id: String,
	cliff_mat: Material,
	_masonry_mat: Material,
	ledge_cap_mat: Material,
	rock_debris_tint: Color
) -> void:
	## Rich Natural Outer Scenery for Wild Battles: terraced basalt cliff ledges, shimmering streams,
	## mossy banks, wildflowers, and dense HD-2D layered pixel-art forest banks (zero rectangular box walls)!
	var wild_root := Node3D.new()
	wild_root.name = "WildNaturalBackdrop"
	_arena_root.add_child(wild_root)

	# 1. Shimmering Natural Creek / Stream curving gracefully behind the north bank (for meadow/canopy/shoreline)
	if theme_id in ["meadow_clearing", "jurassic_canopy", "waterfront_shoreline"]:
		HD2DEnvironment.build_water_plane(wild_root, Vector2(54.0, 6.2), Vector3(0.0, -0.04, -13.2), Vector2(26.0, 4.0))
		# Soft mossy stepping bank stones bordering the stream
		for sx in [-14.0, -8.5, -3.2, 2.6, 8.2, 13.8]:
			wild_root.add_child(HD2DEnvironment.build_pixel_rock_debris(Vector3(sx, 0.0, -10.6 + sin(sx * 0.35) * 0.45), int(absf(sx)), 1.15, rock_debris_tint))

	# 2. Terraced Natural Basalt Cliff Ledges (using BasaltCliffCluster.tscn!) along the far northern ridge
	var cliff_scene := load("res://scenes/props/BasaltCliffCluster.tscn") as PackedScene
	if cliff_scene != null:
		var ridge_specs: Array[Array] = [
			[Vector3(-15.5, 0.0, -17.2), 11.5, 3.6, 4.2, 1],
			[Vector3(-4.0, 0.0, -18.0), 12.0, 4.1, 4.6, 2],
			[Vector3(8.0, 0.0, -17.6), 12.0, 3.8, 4.4, 3],
			[Vector3(19.0, 0.0, -16.8), 10.5, 3.4, 4.0, 4],
		]
		for spec in ridge_specs:
			var cl := cliff_scene.instantiate() as Node3D
			cl.position = spec[0] as Vector3
			cl.set("segment_length_m", float(spec[1]))
			cl.set("cliff_height_m", float(spec[2]))
			cl.set("cliff_depth_m", float(spec[3]))
			cl.set("face_dir", "south")
			cl.set("seed_idx", int(spec[4]))
			cl.set("has_moss_top", theme_id in ["meadow_clearing", "jurassic_canopy", "waterfront_shoreline"])
			cl.set("has_vines", theme_id in ["meadow_clearing", "jurassic_canopy"])
			cl.set("has_lower_shelf", true)
			wild_root.add_child(cl)
	else:
		HD2DEnvironment.add_box(wild_root, Vector3(44.0, 3.2, 4.2), Vector3(0.0, 1.6, -17.5), cliff_mat)
		HD2DEnvironment.add_box(wild_root, Vector3(44.5, 0.25, 4.4), Vector3(0.0, 3.25, -17.5), ledge_cap_mat)

	# 3. Dense Layered HD-2D Forest Banks (using HD2DTree.tscn!) flanking the west, east & north riverbanks!
	var tree_scene := load("res://scenes/props/HD2DTree.tscn") as PackedScene
	if tree_scene != null and not (theme_id in ["volcanic_cavern", "kpg_crater"]):
		var tree_spots: Array[Array] = [
			# North clearing edge — unified Araucaria conifers, Cycad Palms & Triassic Broadleafs visible right behind the clearing!
			[Vector3(-14.6, 0.0, -10.8), "triassic_pine", 1.18, false],
			[Vector3(-7.8, 0.0, -11.4), "cycad_palm", 1.12, true],
			[Vector3(-1.8, 0.0, -12.0), "triassic_broadleaf", 1.10, false],
			[Vector3(4.2, 0.0, -11.8), "triassic_pine", 1.16, true],
			[Vector3(9.6, 0.0, -11.2), "cycad_palm", 1.14, false],
			[Vector3(15.2, 0.0, -10.6), "triassic_pine", 1.18, true],
			# Deep northern cliff-crest forest canopy
			[Vector3(-18.8, 0.0, -14.2), "cycad_palm", 1.24, false],
			[Vector3(-11.4, 0.0, -15.2), "triassic_pine", 1.28, false],
			[Vector3(-4.6, 0.0, -15.8), "cycad_palm", 1.20, true],
			[Vector3(1.4, 0.0, -15.6), "triassic_pine", 1.26, false],
			[Vector3(7.4, 0.0, -15.0), "triassic_broadleaf", 1.22, true],
			[Vector3(13.2, 0.0, -14.4), "triassic_pine", 1.24, false],
			[Vector3(19.2, 0.0, -13.6), "cycad_palm", 1.20, false],
			# West forest bank outside spacious perimeter
			[Vector3(-18.6, 0.0, -6.6), "triassic_pine", 1.20, false],
			[Vector3(-19.8, 0.0, -1.2), "cycad_palm", 1.16, true],
			[Vector3(-19.2, 0.0, 4.4), "triassic_pine", 1.16, false],
			[Vector3(-17.4, 0.0, 8.6), "cycad_palm", 1.10, true],
			# East forest bank outside spacious perimeter
			[Vector3(18.6, 0.0, -6.6), "cycad_palm", 1.20, true],
			[Vector3(19.8, 0.0, -1.2), "triassic_pine", 1.22, false],
			[Vector3(19.2, 0.0, 4.4), "cycad_palm", 1.16, false],
			[Vector3(17.4, 0.0, 8.6), "triassic_pine", 1.12, true],
		]
		for ti in range(tree_spots.size()):
			var ts := tree_spots[ti]
			var tr := tree_scene.instantiate() as Node3D
			tr.position = ts[0] as Vector3
			tr.set("tree_style", str(ts[1]))
			tr.set("tree_scale", float(ts[2]))
			tr.set("yaw_deg", float((ti * 23) % 30 - 15))
			tr.set("flip_x", bool(ts[3]))
			tr.set("sway_phase", float(ti) * 0.7)
			wild_root.add_child(tr)

	# 4. Lush Mesozoic Ferns, Wildflower Clusters & Grounded Rock Debris along the outer banks
	if not (theme_id in ["volcanic_cavern", "kpg_crater"]):
		for flp in [Vector3(-12.5, 0.0, -10.8), Vector3(12.5, 0.0, -10.8), Vector3(-18.0, 0.0, 1.5), Vector3(18.0, 0.0, 1.5)]:
			wild_root.add_child(HD2DEnvironment.build_flower_bed(flp, Vector2(2.8, 1.1)))
		for fp in [
			[Vector3(-15.8, 0.0, -9.8), 2.05, false], [Vector3(15.8, 0.0, -9.8), 2.00, true],
			[Vector3(-6.4, 0.0, -11.4), 1.85, false], [Vector3(6.4, 0.0, -11.4), 1.88, true],
			[Vector3(-18.2, 0.0, -4.4), 1.90, false], [Vector3(18.2, 0.0, -4.4), 1.90, true],
			[Vector3(-17.8, 0.0, 6.2), 1.75, true], [Vector3(17.8, 0.0, 6.2), 1.78, false],
		]:
			_spawn_pixel_prop_billboard("res://assets/props/mesozoic_fern.png", fp[0] as Vector3, float(fp[1]), bool(fp[2]))

	var debris_spots: Array[Array] = [
		[Vector3(-16.2, 0.0, -8.5), 1.15], [Vector3(-11.2, 0.0, -10.4), 0.95],
		[Vector3(11.2, 0.0, -10.4), 0.95], [Vector3(16.2, 0.0, -8.5), 1.12],
		[Vector3(-18.2, 0.0, -1.2), 1.05], [Vector3(18.2, 0.0, -1.2), 1.05],
		[Vector3(-17.6, 0.0, 5.2), 0.96], [Vector3(17.6, 0.0, 5.2), 0.96],
	]
	for di in range(debris_spots.size()):
		wild_root.add_child(HD2DEnvironment.build_pixel_rock_debris(debris_spots[di][0] as Vector3, di, float(debris_spots[di][1]), rock_debris_tint))


func _process(delta: float) -> void:
	_anim_t += delta

	# Distant Storm Lightning Flash (EVENING_STORM / NIGHT_ECLIPSE / Amber Storm weather)
	if _lightning_enabled and is_instance_valid(_sun_light):
		if _lightning_flash_t > 0.0:
			_lightning_flash_t = maxf(0.0, _lightning_flash_t - delta)
			var pulse := clampf(_lightning_flash_t / 0.15, 0.0, 1.0)
			_sun_light.light_energy = _sun_base_energy + pulse * 1.45
			var flash_col := Color(1.0, 0.90, 0.62).lerp(Color(0.68, 0.95, 1.0), 0.45) if _lightning_amber_tint else Color(0.84, 0.94, 1.0)
			_sun_light.light_color = _sun_base_color.lerp(flash_col, pulse * 0.68)
		else:
			_sun_light.light_energy = _sun_base_energy
			_sun_light.light_color = _sun_base_color
			_lightning_cd -= delta
			if _lightning_cd <= 0.0:
				_lightning_cd = randf_range(4.2, 8.5)
				_lightning_flash_t = 0.15

	if _pb_engine == null or not is_instance_valid(_pb_engine):
		return

	# 1. Sync every active BattleFighterNode visual rig (1v1, 2v2, or Unified 1v3 Trio Boss!) + Mirror-Match Enemy Rim Detection
	var focused_p := _pb_engine.get_focused_player_fighter()
	var targeted_e := _pb_engine.get_targeted_enemy_fighter()
	var is_trio_1v3 := _pb_engine.is_story_trio_boss()
	_sync_unified_trio_boss_rig(delta, is_trio_1v3)

	var alive_player_species: Dictionary = {}
	for pf in _pb_engine.player_fighters:
		if is_instance_valid(pf):
			if pf.is_alive() and is_instance_valid(pf.battler):
				alive_player_species[pf.battler.species_id.strip_edges().to_lower()] = true
			pf.set_mirror_match_enemy(false)
			var look_xz := targeted_e.arena_pos_xz if is_instance_valid(targeted_e) else Vector2(3.35, 0.0)
			pf.update_visuals(delta, _anim_t, pf == focused_p, false, look_xz)
	_sync_battle_sprite_rim_lighting()
	for ef in _pb_engine.enemy_fighters:
		if is_instance_valid(ef):
			var is_mirror := (not is_trio_1v3) and ef.is_alive() and is_instance_valid(ef.battler) and alive_player_species.has(ef.battler.species_id.strip_edges().to_lower())
			ef.set_mirror_match_enemy(is_mirror)
			var look_xz := focused_p.arena_pos_xz if is_instance_valid(focused_p) else Vector2(-3.35, 0.0)
			ef.update_visuals(delta, _anim_t, false, ef == targeted_e, look_xz)
			if is_trio_1v3 and ef.consume_just_shattered():
				spawn_trio_part_shatter_vfx(ef.get_target_focus_world_pos())

	# 2. Sync live 3D projectiles, sustained beams, close lunges, Spread AoE waves, telegraphs, and Double Team decoys
	_sync_attack_vfx(delta)
	_sync_decoy_vfx()
	_update_ground_telegraphs(delta)

	# 3. Sync dramatic Mid-Air Pixel-Art Beam Clash Starburst
	var has_clash := not _pb_engine.active_beam_clash.is_empty()
	if is_instance_valid(_clash_sprite):
		_clash_sprite.visible = has_clash
		if has_clash:
			var cpos: Vector2 = _pb_engine.active_beam_clash["pos"] as Vector2
			var pulse := 1.0 + sin(_anim_t * 28.0) * 0.24
			_clash_sprite.position = Vector3(cpos.x, 1.02, cpos.y)
			_clash_sprite.scale = Vector3(pulse, pulse, pulse)
			if is_instance_valid(_clash_light):
				_clash_light.position = Vector3(cpos.x, 1.25, cpos.y)
				_clash_light.light_energy = 3.6
		elif is_instance_valid(_clash_light):
			_clash_light.light_energy = 0.0

	# 4. Sudden Death crimson arena glow pulse
	if is_instance_valid(_sd_rim_light):
		_sd_rim_light.light_energy = (1.6 + sin(_anim_t * 7.0) * 0.6) if _pb_engine.is_sudden_death else 0.0

	# 5. Update transient pixel impact bursts, status choreographies & dodge afterimages
	for i in range(_burst_nodes.size() - 1, -1, -1):
		var b := _burst_nodes[i]
		b["t"] = float(b["t"]) + delta
		var ratio := clampf(float(b["t"]) / maxf(0.01, float(b["dur"])), 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - ratio, 3.0)
		var nd := b["node"] as Node3D
		if ratio >= 1.0 or not is_instance_valid(nd):
			if is_instance_valid(nd):
				nd.queue_free()
			_burst_nodes.remove_at(i)
		elif bool(b.get("is_sprite", false)):
			var sc := lerpf(0.55, 1.68, ease_out)
			nd.scale = Vector3(sc, sc, sc)
			if nd is Sprite3D:
				var sp_b := nd as Sprite3D
				sp_b.modulate.a = clampf(1.0 - pow(ratio, 1.6), 0.0, 1.0)
				var sdir := float(b.get("spin_dir", 0.0))
				if sdir != 0.0:
					sp_b.rotation_degrees.z = sdir * ease_out * 22.0
		elif bool(b.get("is_light", false)):
			var fn_l := b.get("follow_node", null) as Node3D
			if is_instance_valid(fn_l):
				nd.position = Vector3(fn_l.global_position.x, float(b.get("follow_y", nd.position.y)), fn_l.global_position.z)
			if nd is OmniLight3D:
				(nd as OmniLight3D).light_energy = float(b.get("base_energy", 2.5)) * (1.0 - ratio)
		elif bool(b.get("is_ring", false)):
			var fn_r := b.get("follow_node", null) as Node3D
			if is_instance_valid(fn_r):
				nd.position = Vector3(fn_r.global_position.x, nd.position.y, fn_r.global_position.z)
			var is_con := bool(b.get("is_contracting", false))
			var rsc := lerpf(1.55, 0.35, ease_out) if is_con else lerpf(0.45, 1.85, ease_out)
			nd.scale = Vector3(rsc, 1.0, rsc)
			nd.rotation.y += delta * (2.2 if is_con else 1.4)
			var rmat := b.get("mat") as StandardMaterial3D
			if is_instance_valid(rmat):
				rmat.albedo_color.a = clampf(1.0 - pow(ratio, 1.8), 0.0, 1.0)
		elif bool(b.get("is_pillar", false)):
			var psc := lerpf(0.55, 1.28, ease_out)
			nd.scale = Vector3(psc, 1.0, psc)
			var pmat := b.get("mat") as StandardMaterial3D
			if is_instance_valid(pmat):
				pmat.albedo_color.a = 0.44 * clampf(1.0 - pow(ratio, 1.5), 0.0, 1.0)
		elif bool(b.get("is_float_icon", false)):
			var sp_f := nd as Sprite3D
			var start_p := b.get("start_pos", nd.position) as Vector3
			var vel := b.get("vel", Vector3(0, 2.0, 0)) as Vector3
			var t_cur := float(b["t"])
			var fn_i := b.get("follow_node", null) as Node3D
			if b.has("orbit_speed"):
				var oc := Vector3(fn_i.global_position.x, 0.0, fn_i.global_position.z) if is_instance_valid(fn_i) else (b["orbit_center"] as Vector3)
				var orad := float(b["orbit_rad"])
				var oang := float(b["orbit_ang"]) + t_cur * float(b["orbit_speed"])
				nd.position = Vector3(oc.x + cos(oang) * orad, start_p.y + vel.y * t_cur, oc.z + sin(oang) * orad * 0.65)
			elif is_instance_valid(fn_i) and b.has("rel_start"):
				var rs := b["rel_start"] as Vector3
				nd.position = Vector3(fn_i.global_position.x, 0.0, fn_i.global_position.z) + rs + vel * t_cur
			else:
				nd.position = start_p + vel * t_cur
			var pop_s := lerpf(0.65, 1.15, clampf(ratio * 3.0, 0.0, 1.0))
			nd.scale = Vector3(pop_s, pop_s, pop_s)
			if is_instance_valid(sp_f):
				sp_f.modulate.a = clampf(1.0 - maxf(0.0, (ratio - 0.55) / 0.45), 0.0, 1.0)
		elif bool(b.get("is_arc_drop", false)):
			var p0 := b["p0"] as Vector3
			var p1 := b["p1"] as Vector3
			var arc_h := float(b.get("arc_h", 1.6))
			var pos_cur := p0.lerp(p1, ratio)
			pos_cur.y += sin(ratio * PI) * arc_h
			nd.position = pos_cur
			if nd is Sprite3D:
				(nd as Sprite3D).rotation_degrees.z = ratio * 360.0
				(nd as Sprite3D).modulate.a = clampf(1.0 - maxf(0.0, (ratio - 0.78) / 0.22), 0.0, 1.0)

	for ai in range(_afterimage_nodes.size() - 1, -1, -1):
		var ae := _afterimage_nodes[ai]
		ae["t"] = float(ae["t"]) + delta
		var r := float(ae["t"]) / maxf(0.01, float(ae["dur"]))
		var sp := ae["node"] as Sprite3D
		var fighter := (ae["fighter"] as WeakRef).get_ref() as BattleFighterNode
		if r >= 1.0 or not is_instance_valid(sp) or not is_instance_valid(fighter) or not fighter.is_alive() or fighter.visual_generation != int(ae["generation"]):
			if is_instance_valid(sp):
				sp.queue_free()
			_afterimage_nodes.remove_at(ai)
		else:
			sp.modulate.a = (1.0 - r) * float(ae["alpha"])

	# 5b. Fade persistent impact scars smoothly over their 15.0s lifetime (fade final 3.0s -> free!)
	_tick_battle_scars(delta)

	# 6. Dynamic Midpoint-Tracking Broadcast BattleCamera
	_update_battle_camera(delta, focused_p, targeted_e)


func _tick_battle_scars(delta: float) -> void:
	if _scar_entries.is_empty():
		return
	for si in range(_scar_entries.size() - 1, -1, -1):
		var se: Dictionary = _scar_entries[si]
		var nd := se.get("node") as MeshInstance3D
		var smat := se.get("mat") as StandardMaterial3D
		se["t"] = float(se.get("t", 0.0)) + delta
		var dur: float = maxf(0.5, float(se.get("dur", SCAR_LIFETIME_SEC)))
		var age: float = float(se["t"])
		if age >= dur or not is_instance_valid(nd):
			if is_instance_valid(nd):
				nd.queue_free()
			_scar_nodes.erase(nd)
			_scar_entries.remove_at(si)
		elif is_instance_valid(smat):
			var fade_start := maxf(0.0, dur - SCAR_FADE_SEC)
			if age > fade_start:
				smat.albedo_color.a = clampf(1.0 - (age - fade_start) / maxf(0.01, SCAR_FADE_SEC), 0.0, 1.0)
			else:
				smat.albedo_color.a = 1.0


func _update_battle_camera(delta: float, focused_p: BattleFighterNode, targeted_e: BattleFighterNode) -> void:
	if not is_instance_valid(battle_camera):
		return
	var cam_mode: String = "classic_turn_based" if classic_turn_based_staging else (TrainerSettings.battle_camera_mode if TrainerSettings != null else "side")
	var calm: bool = TrainerSettings != null and TrainerSettings.calm_camera
	var fighters: Array[BattleFighterNode] = _pb_engine.get_all_fighters() if is_instance_valid(_pb_engine) else []
	battle_camera.update_tracking(
		delta,
		fighters,
		is_instance_valid(_pb_engine) and _pb_engine.is_multi_enemy_format(),
		cam_mode,
		calm,
		focused_p,
		targeted_e
	)


func _sync_attack_vfx(delta: float = 0.016) -> void:
	var seen: Dictionary = {}
	for atk in _pb_engine.active_attacks:
		var uid: int = int(atk["uid"])
		seen[uid] = true
		var kind: String = str(atk["kind"])
		var mv := atk.get("move") as MoveVFXData
		var elem := mv.element_type if mv != null else ""
		var mid := mv.move_id if mv != null else ""
		var nd: Node3D = _attack_nodes.get(uid) as Node3D
		if not is_instance_valid(nd):
			nd = _create_attack_mesh(kind, atk["color"] as Color, elem, mid)
			_vfx_root.add_child(nd)
			_attack_nodes[uid] = nd
		var pos2: Vector2 = atk["pos"] as Vector2
		var dir2: Vector2 = atk["dir"] as Vector2
		var life_max := maxf(0.01, float(atk.get("max_life", 0.5)))
		var life_cur := clampf(float(atk.get("life", life_max)), 0.0, life_max)
		var prog := clampf(1.0 - (life_cur / life_max), 0.0, 1.0)
		var ease_out := 1.0 - pow(1.0 - prog, 3.0)
		var fade_tail := clampf((1.0 - prog) / 0.25, 0.0, 1.0)

		if kind == "beam":
			var orig2: Vector2 = atk["origin"] as Vector2
			var mid2 := (orig2 + pos2) * 0.5
			var beam_len := maxf(0.6, orig2.distance_to(pos2))
			nd.position = Vector3(mid2.x, 0.96, mid2.y)
			nd.rotation.y = -atan2(dir2.y, dir2.x)
			var pulse_w := (0.88 + 0.20 * sin(_anim_t * 36.0)) * clampf(prog * 7.0, 0.35, 1.0) * maxf(0.28, fade_tail)
			nd.scale = Vector3(beam_len, pulse_w, pulse_w)
			var bmat := nd.get_meta("beam_mat", null) as StandardMaterial3D
			if is_instance_valid(bmat):
				bmat.uv1_offset.x -= delta * 5.4
				bmat.albedo_color.a = fade_tail
			var muz := nd.get_node_or_null("BeamMuzzleFlare") as Sprite3D
			if is_instance_valid(muz):
				muz.global_position = Vector3(orig2.x, 0.96, orig2.y)
				var msc := (0.85 + 0.20 * sin(_anim_t * 40.0)) * clampf(prog * 7.0, 0.4, 1.0)
				muz.scale = Vector3(msc, msc, msc)
				muz.rotation_degrees.z += delta * 240.0
				muz.modulate.a = fade_tail
		elif kind == "spread":
			var r_m: float = maxf(0.6, float(atk.get("radius", 1.8)))
			nd.position = Vector3(pos2.x, 0.05, pos2.y)
			nd.scale = Vector3(r_m, 1.0, r_m)
			nd.rotation.y += delta * 2.2
			var smat := nd.get_meta("spread_mat", null) as StandardMaterial3D
			if is_instance_valid(smat):
				smat.albedo_color.a = clampf((1.0 - prog) / 0.35, 0.0, 1.0)
		elif kind == "lunge":
			nd.position = Vector3(pos2.x, 1.12, pos2.y)
			var sp := nd.get_node_or_null("PixelAttackSprite") as Sprite3D
			if sp != null:
				var flip := dir2.x < 0.0
				sp.flip_h = flip
				if sp.hframes == 4:
					sp.frame = clampi(int(floor(prog * 4.0)), 0, 3)
					var pop_s := lerpf(0.88, 1.14, sin(clampf(prog, 0.0, 1.0) * PI))
					sp.scale = Vector3(pop_s, pop_s, 1.0)
				else:
					var is_fangs := mid.to_lower() in ["bite", "crunch", "fire_fang", "bug_bite", "fossil_clamp", "deluge_fang", "extinction_fang"]
					if is_fangs:
						var snap_y := lerpf(1.38, 0.86, ease_out)
						var snap_x := lerpf(0.82, 1.24, ease_out)
						sp.scale = Vector3(snap_x, snap_y, 1.0)
					else:
						var sweep_sign := -1.0 if flip else 1.0
						sp.rotation_degrees.z = sweep_sign * lerpf(-48.0, 56.0, ease_out)
						var pop_sc := lerpf(0.55, 1.38, ease_out)
						sp.scale = Vector3(pop_sc, pop_sc, 1.0)
				sp.modulate.a = clampf((1.0 - prog) / 0.30, 0.0, 1.0)
		else:
			var bob_y := sin(_anim_t * 22.0 + float(uid)) * 0.09
			nd.position = Vector3(pos2.x, 1.06 + bob_y, pos2.y)
			var sp := nd.get_node_or_null("PixelAttackSprite") as Sprite3D
			if sp != null:
				sp.flip_h = dir2.x < 0.0
				if sp.hframes == 4:
					sp.frame = 0 if (int(floor(_anim_t * 10.0)) % 2 == 0) else 1
				else:
					var elem_l := elem.to_lower()
					if elem_l in ["grass", "rock", "ground", "fairy"]:
						sp.rotation_degrees.z += delta * (-380.0 if dir2.x >= 0.0 else 380.0)
					else:
						var stretch := 1.0 + sin(_anim_t * 28.0) * 0.08
						sp.scale = Vector3(stretch, 1.0 / stretch, 1.0)

	for old_uid in _attack_nodes.keys():
		if not seen.has(old_uid):
			var old_nd := _attack_nodes[old_uid] as Node3D
			if is_instance_valid(old_nd):
				old_nd.queue_free()
			_attack_nodes.erase(old_uid)


func _sync_decoy_vfx() -> void:
	var seen: Dictionary = {}
	for dec in _pb_engine.active_decoys:
		var uid: int = int(dec["uid"])
		seen[uid] = true
		var bb: HD2DSpriteBillboard = _decoy_nodes.get(uid) as HD2DSpriteBillboard
		if not is_instance_valid(bb):
			bb = HD2DSpriteBillboard.new()
			bb.name = "DoubleTeamDecoy_%d" % uid
			var owner := dec.get("owner") as BattleFighterNode
			var tex: Texture2D = null
			if is_instance_valid(owner) and is_instance_valid(owner.billboard) and owner.billboard.sprite != null:
				tex = owner.billboard.sprite.texture
			if tex == null:
				tex = BW2SpriteAtlas.get_species_texture(str(dec.get("species_id", "kindlony")))
			if tex != null:
				bb.set_creature_texture(tex, 1.56, not bool(dec["is_player"]), false)
			bb.base_modulate = Color(0.55, 0.94, 1.0, 0.58) if bool(dec["is_player"]) else Color(1.0, 0.78, 0.48, 0.58)
			_vfx_root.add_child(bb)
			_decoy_nodes[uid] = bb
		var dpos: Vector2 = dec["pos"] as Vector2
		bb.position = Vector3(dpos.x, 0.0, dpos.y)

	for old_uid in _decoy_nodes.keys():
		if not seen.has(old_uid):
			var old_bb := _decoy_nodes[old_uid] as HD2DSpriteBillboard
			if is_instance_valid(old_bb):
				old_bb.queue_free()
			_decoy_nodes.erase(old_uid)


func _create_attack_mesh(kind: String, col: Color, elem: String = "", move_id: String = "") -> Node3D:
	var root := Node3D.new()
	if kind == "beam":
		var beam_tex := PixelBattleVFX.get_hd2d_beam_texture(elem, col)
		if beam_tex == null:
			beam_tex = PixelBattleVFX.get_beam_texture(col, elem)
		var bmat := StandardMaterial3D.new()
		bmat.albedo_texture = beam_tex
		bmat.albedo_color = PixelBattleVFX.get_hd2d_element_tint(elem, col, true)
		bmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		bmat.no_depth_test = true
		bmat.render_priority = 11
		bmat.emission_enabled = true
		bmat.emission_texture = beam_tex
		bmat.emission_energy_multiplier = 1.40
		bmat.uv1_scale = Vector3(2.0, 1.0, 1.0)
		root.set_meta("beam_mat", bmat)

		var qv := MeshInstance3D.new()
		var qm_v := QuadMesh.new()
		qm_v.size = Vector2(1.0, 1.24)
		qv.mesh = qm_v
		qv.rotation_degrees.x = -24.0
		qv.material_override = bmat
		qv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(qv)

		# Crisp HD-2D muzzle flare at beam origin (top_level prevents non-uniform beam X-stretch!)
		var muz := Sprite3D.new()
		muz.name = "BeamMuzzleFlare"
		muz.top_level = true
		var muz_sheet := PixelBattleVFX.get_hd2d_element_sheet(elem, col)
		if muz_sheet != null:
			muz.texture = muz_sheet
			muz.hframes = 4
			muz.vframes = 1
			muz.frame = 0
			muz.pixel_size = 0.022
			muz.modulate = PixelBattleVFX.get_hd2d_element_tint(elem, col, false)
		else:
			muz.texture = PixelBattleVFX.get_hit_burst_texture(col.lightened(0.18), elem)
			muz.pixel_size = 0.026
		muz.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		muz.shaded = false
		muz.double_sided = true
		muz.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		muz.no_depth_test = true
		muz.render_priority = 12
		muz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(muz)

		# Real-time 3D OmniLight3D casting beam glow across arena stone & fighters!
		HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.15, 0.0), col, 2.55, 5.8)
	elif kind == "lunge":
		var sp := Sprite3D.new()
		sp.name = "PixelAttackSprite"
		var mid_l := move_id.strip_edges().to_lower()
		var act_kind := "slash"
		if mid_l in ["bite", "crunch", "fire_fang", "ice_fang", "thunder_fang", "bug_bite", "fossil_clamp", "deluge_fang", "extinction_fang"]:
			act_kind = "bite"
		elif mid_l.contains("claw") or mid_l.contains("scratch") or mid_l.contains("rake") or mid_l.contains("talon") or mid_l.contains("rend"):
			act_kind = "claw"
		elif mid_l.contains("slam") or mid_l.contains("tackle") or mid_l.contains("bash") or mid_l.contains("charge") or mid_l.contains("headbutt") or mid_l.contains("crash") or mid_l.contains("stomp"):
			act_kind = "slam"
		var act_sheet := PixelBattleVFX.get_hd2d_action_sheet(act_kind)
		if act_sheet != null:
			sp.texture = act_sheet
			sp.hframes = 4
			sp.vframes = 1
			sp.frame = 0
			sp.pixel_size = 0.036
			if act_kind in ["claw", "slash"] and not elem.is_empty() and elem.to_lower() != "normal":
				sp.modulate = Color.WHITE.lerp(col.lightened(0.30), 0.34)
		else:
			sp.texture = PixelBattleVFX.get_slash_texture(col, elem, move_id)
			sp.pixel_size = 0.044
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.shaded = false
		sp.double_sided = true
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.render_priority = 12
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sp)
		var l_sparks := PixelBattleVFX.spawn_pixel_spark_particles(root, Vector3.ZERO, col, 8, elem)
		l_sparks.lifetime = 0.24
		l_sparks.initial_velocity_min = 0.8
		l_sparks.initial_velocity_max = 2.0
		HD2DEnvironment.add_omni_glow(root, Vector3.ZERO, col, 2.05, 4.4)
	elif kind == "spread":
		var ring_mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.0, 2.0)
		ring_mi.mesh = qm
		ring_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		var rmat := StandardMaterial3D.new()
		var rtex := PixelBattleVFX.get_spread_ring_texture(col, elem, move_id)
		rmat.albedo_texture = rtex
		rmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.emission_enabled = true
		rmat.emission_texture = rtex
		rmat.emission_energy_multiplier = 1.35
		rmat.render_priority = 3
		ring_mi.material_override = rmat
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.set_meta("spread_mat", rmat)
		root.add_child(ring_mi)
		HD2DEnvironment.add_omni_glow(root, Vector3(0.0, 0.45, 0.0), col, 2.25, 5.8)
	else:
		var sp := Sprite3D.new()
		sp.name = "PixelAttackSprite"
		var el_sheet := PixelBattleVFX.get_hd2d_element_sheet(elem, col)
		if el_sheet != null:
			sp.texture = el_sheet
			sp.hframes = 4
			sp.vframes = 1
			sp.frame = 0
			sp.pixel_size = 0.028
			sp.modulate = PixelBattleVFX.get_hd2d_element_tint(elem, col, false)
		else:
			sp.texture = PixelBattleVFX.get_projectile_texture(col, elem, move_id)
			sp.pixel_size = 0.045
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.shaded = false
		sp.double_sided = true
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.no_depth_test = true
		sp.render_priority = 12
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(sp)

		var p := CPUParticles3D.new()
		p.amount = 14
		p.lifetime = 0.30
		p.direction = Vector3(0.0, 0.3, 0.0)
		p.spread = 85.0
		p.gravity = Vector3(0.0, -1.0, 0.0)
		p.initial_velocity_min = 0.45
		p.initial_velocity_max = 1.45
		var pqm := QuadMesh.new()
		pqm.size = Vector2(0.18, 0.18)
		var stex := PixelBattleVFX.get_spark_particle_texture(col, elem)
		var pmat := StandardMaterial3D.new()
		pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pmat.billboard_keep_scale = true
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		pmat.albedo_texture = stex
		pmat.albedo_color = Color.WHITE
		pmat.emission_enabled = true
		pmat.emission_texture = stex
		pmat.emission_energy_multiplier = 1.40
		pqm.material = pmat
		p.mesh = pqm
		root.add_child(p)
		HD2DEnvironment.add_omni_glow(root, Vector3.ZERO, col, 2.40, 5.2)
	return root


func is_unified_trio_boss_active() -> bool:
	return is_instance_valid(unified_trio_rig) and unified_trio_rig.visible


func get_unified_trio_boss_center_world() -> Vector3:
	return unified_trio_rig.position if is_instance_valid(unified_trio_rig) else Vector3(4.55, 0.0, 0.25)


func count_visible_enemy_overhead_hp_bars() -> int:
	var n: int = 0
	for ef in enemy_fighters:
		if is_instance_valid(ef) and is_instance_valid(ef.overhead_hp_bar) and ef.overhead_hp_bar.visible:
			n += 1
	return n


func trigger_trio_boss_hit_flash() -> void:
	_trio_hit_flash_t = 0.24


func get_trio_head_world_pos(slot_idx: int) -> Vector3:
	if slot_idx >= 0 and slot_idx < _trio_head_slots.size():
		var anc := _trio_head_slots[slot_idx].get("lock_anchor") as Node3D
		if is_instance_valid(anc) and anc.is_inside_tree():
			return anc.global_position
	return get_unified_trio_boss_center_world() + Vector3(0.0, 2.4, 0.0)


func get_trio_head_state_snapshot(slot_idx: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= _trio_head_slots.size():
		return {}
	var hs := _trio_head_slots[slot_idx]
	var piv := hs.get("pivot") as Node3D
	var spr := hs.get("sprite") as Sprite3D
	var gl := hs.get("glow_light") as OmniLight3D
	var col := spr.modulate if is_instance_valid(spr) else Color.WHITE
	var lum := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
	return {
		"droop_t": float(hs.get("cur_droop_t", 0.0)),
		"rot_deg": piv.rotation_degrees.z if is_instance_valid(piv) else 0.0,
		"modulate_lum": lum,
		"glow_energy": gl.light_energy if is_instance_valid(gl) else 0.0,
		"lock_pos": get_trio_head_world_pos(slot_idx),
	}


func _load_trio_rig_meta() -> Dictionary:
	var fallback := {
		"canvas_size": [160, 160],
		"heads": {
			"left": { "pivot_norm": [0.375, 0.425], "center_norm": [0.1625, 0.3812] },
			"center": { "pivot_norm": [0.4813, 0.4500], "center_norm": [0.4625, 0.2125] },
			"right": { "pivot_norm": [0.7125, 0.4625], "center_norm": [0.7562, 0.2562] },
		},
	}
	var path := "res://assets/battle/apex_triad_rig_meta.json"
	if not FileAccess.file_exists(path):
		return fallback
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary and (parsed as Dictionary).has("heads"):
		return parsed as Dictionary
	return fallback


func _ensure_unified_trio_boss_rig() -> void:
	if is_instance_valid(unified_trio_rig):
		return
	unified_trio_rig = Node3D.new()
	unified_trio_rig.name = "UnifiedTrioBossRig"
	add_child(unified_trio_rig)

	# 1. Single Colossal Grounded Shadow Decal under the fused 3-headed Kaiju
	var sh_img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	sh_img.fill(Color(0, 0, 0, 0))
	for y in range(32):
		for x in range(32):
			var dx := (float(x) - 15.5) / 14.5
			var dy := (float(y) - 15.5) / 14.5
			var d := sqrt(dx * dx + dy * dy)
			if d < 1.0:
				sh_img.set_pixel(x, y, Color(0.03, 0.02, 0.05, pow(1.0 - d, 1.35) * 0.66))
	_trio_unified_shadow = MeshInstance3D.new()
	_trio_unified_shadow.name = "TrioBossUnifiedShadow"
	var sh_qm := QuadMesh.new()
	sh_qm.size = Vector2(6.6, 4.1)
	_trio_unified_shadow.mesh = sh_qm
	_trio_unified_shadow.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_trio_unified_shadow.position = Vector3(0.0, 0.016, 0.12)
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_texture = ImageTexture.create_from_image(sh_img)
	sh_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.render_priority = -1
	_trio_unified_shadow.material_override = sh_mat
	_trio_unified_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unified_trio_rig.add_child(_trio_unified_shadow)

	# 2. Single Large Unified Pulsing Crimson-Gold Boss Ring around the colossal Kaiju base
	_trio_unified_ring = MeshInstance3D.new()
	_trio_unified_ring.name = "TrioBossUnifiedRing"
	var tor := TorusMesh.new()
	tor.inner_radius = 2.68
	tor.outer_radius = 2.98
	tor.rings = 32
	tor.ring_segments = 10
	_trio_unified_ring.mesh = tor
	_trio_unified_ring.position = Vector3(0.0, 0.042, 0.12)
	_trio_unified_ring.scale = Vector3(1.0, 0.14, 0.84)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.34, 0.18, 0.92)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.46, 0.16)
	rmat.emission_energy_multiplier = 1.48
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trio_unified_ring.material_override = rmat
	_trio_unified_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	unified_trio_rig.add_child(_trio_unified_ring)

	# 3. Coplanar Camera-Facing Rig Root so torso + 3 articulated heads NEVER split with parallax!
	_trio_billboard_root = Node3D.new()
	_trio_billboard_root.name = "TrioBossBillboardRoot"
	unified_trio_rig.add_child(_trio_billboard_root)

	var meta := _load_trio_rig_meta()
	var heads_meta: Dictionary = meta.get("heads", {}) as Dictionary

	# 4. Colossal Dark-Basalt & Amber-Cyan Core Torso Sprite (Gen 5 BW2 Kaiju Boss Scale)
	_trio_torso_sprite = Sprite3D.new()
	_trio_torso_sprite.name = "TrioBossTorsoSprite"
	var torso_tex := HD2DEnvironment.load_pixel_tex("res://assets/battle/apex_triad_colossal_body.png")
	_trio_torso_sprite.texture = torso_tex
	_trio_torso_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_trio_torso_sprite.shaded = true
	_trio_torso_sprite.double_sided = true
	_trio_torso_sprite.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	_trio_torso_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_trio_torso_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var tex_px := float(torso_tex.get_height()) if torso_tex != null else 160.0
	var px_size := TRIO_KAIJU_HEIGHT_M / maxf(1.0, tex_px)
	_trio_torso_sprite.centered = true
	_trio_torso_sprite.offset = Vector2(0.0, tex_px * 0.5)
	_trio_torso_sprite.pixel_size = px_size
	_trio_torso_sprite.render_priority = 2
	_trio_billboard_root.add_child(_trio_torso_sprite)

	# 5. Three Distinct Articulated Kaiju Head Sub-Sprites (Left Volcanic Tyrant, Center Crowned Dragon, Right Storm Leviathan)
	_trio_head_slots.clear()
	var head_specs := [
		{
			"key": "left",
			"tex": "res://assets/battle/apex_triad_head_left.png",
			"z_layer": 0.028,
			"priority": 3,
			"glow_col": Color("#FF6A20"),
			"base_glow": 1.15,
			"droop_rot": 20.0,
			"droop_y": -0.22,
		},
		{
			"key": "center",
			"tex": "res://assets/battle/apex_triad_head_center.png",
			"z_layer": 0.056,
			"priority": 4,
			"glow_col": Color("#FFD25A"),
			"base_glow": 1.25,
			"droop_rot": 14.0,
			"droop_y": -0.20,
		},
		{
			"key": "right",
			"tex": "res://assets/battle/apex_triad_head_right.png",
			"z_layer": -0.028,
			"priority": 1,
			"glow_col": Color("#38E4FF"),
			"base_glow": 1.18,
			"droop_rot": -22.0,
			"droop_y": -0.22,
		},
	]
	for idx in range(head_specs.size()):
		var sp: Dictionary = head_specs[idx]
		var hkey := str(sp["key"])
		var hinfo: Dictionary = heads_meta.get(hkey, {}) as Dictionary
		var pnorm: Array = hinfo.get("pivot_norm", [0.5, 0.45]) as Array
		var cnorm: Array = hinfo.get("center_norm", [0.5, 0.30]) as Array
		var pnx := float(pnorm[0])
		var pny := float(pnorm[1])
		var cnx := float(cnorm[0])
		var cny := float(cnorm[1])

		# Exact neck-collar pivot in meters inside TrioBossBillboardRoot
		var base_pos := Vector3((pnx - 0.5) * TRIO_KAIJU_HEIGHT_M, (1.0 - pny) * TRIO_KAIJU_HEIGHT_M, float(sp["z_layer"]))
		var piv := Node3D.new()
		piv.name = "TrioBossHeadPivot_%d" % idx
		piv.position = base_pos
		_trio_billboard_root.add_child(piv)

		var hspr := Sprite3D.new()
		hspr.name = "TrioBossHeadSprite_%d" % idx
		var htex := HD2DEnvironment.load_pixel_tex(str(sp["tex"]))
		hspr.texture = htex
		hspr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		hspr.shaded = true
		hspr.double_sided = true
		hspr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		hspr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		hspr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		hspr.centered = true
		# Exact inverse-pivot offset in pixels so at rot=0 all 3 heads align with 0.0px seam to apex_fossil_triad.png!
		hspr.offset = Vector2((0.5 - pnx) * tex_px, (pny - 0.5) * tex_px)
		hspr.pixel_size = px_size
		hspr.render_priority = int(sp["priority"])
		piv.add_child(hspr)

		# Exact skull-center Marker3D for [Q] LOCK targeting reticle, hit VFX, and shatter cracks!
		var lock_local := Vector3((cnx - pnx) * TRIO_KAIJU_HEIGHT_M, (pny - cny) * TRIO_KAIJU_HEIGHT_M, 0.10)
		var anc := Marker3D.new()
		anc.name = "TrioBossHeadLockAnchor_%d" % idx
		anc.position = lock_local
		piv.add_child(anc)

		var gl := HD2DEnvironment.add_omni_glow(piv, lock_local + Vector3(0.0, 0.0, 0.28), sp["glow_col"] as Color, float(sp["base_glow"]), 3.4)
		gl.name = "TrioBossHeadLight_%d" % idx

		_trio_head_slots.append({
			"key": hkey,
			"pivot": piv,
			"sprite": hspr,
			"lock_anchor": anc,
			"glow_light": gl,
			"base_pos": base_pos,
			"base_glow": float(sp["base_glow"]),
			"droop_rot": float(sp["droop_rot"]),
			"droop_y": float(sp["droop_y"]),
			"cur_droop_t": 0.0,
		})

	# 6. Warm Molten-Amber & Cyan Star Chest Core Light illuminating the colossal chest & arena floor
	_trio_core_light = HD2DEnvironment.add_omni_glow(_trio_billboard_root, Vector3(-0.14, 1.95, 0.56), Color("#FFAE3E"), 1.55, 6.8)
	_trio_core_light.name = "TrioBossCoreLight"


func _sync_unified_trio_boss_rig(delta: float, is_trio_1v3: bool) -> void:
	if not is_trio_1v3:
		if is_instance_valid(unified_trio_rig):
			unified_trio_rig.visible = false
		return

	_ensure_unified_trio_boss_rig()
	unified_trio_rig.visible = true

	var bc := _pb_engine.trio_boss_ai.unified_boss_center_xz if (_pb_engine != null and _pb_engine.trio_boss_ai != null) else Vector2(4.55, 0.25)
	unified_trio_rig.position = Vector3(bc.x, 0.0, bc.y)

	# Keep the unified 3-headed Kaiju plane cleanly facing the active camera around Y (zero parallax neck splitting!)
	if is_instance_valid(_trio_billboard_root) and is_instance_valid(camera):
		var cam_p := camera.global_position
		var rig_p := unified_trio_rig.global_position if unified_trio_rig.is_inside_tree() else unified_trio_rig.position
		var yaw := atan2(cam_p.x - rig_p.x, cam_p.z - rig_p.z)
		_trio_billboard_root.rotation = Vector3(0.0, yaw, 0.0)

	# Inspect all 3 head fighters so body + living heads + shattered heads synchronize as ONE fused monster!
	var any_windup := false
	var any_strike := false
	var any_alive := false
	var shattered_count: int = 0
	for ef in _pb_engine.enemy_fighters:
		if not is_instance_valid(ef):
			continue
		if ef.is_alive():
			any_alive = true
			if ef.fighter_state == BattleFighterNode.FighterState.WINDUP:
				any_windup = true
			elif ef.fighter_state == BattleFighterNode.FighterState.ACTIVE_ATTACK:
				any_strike = true
			if ef._knockback_offset_xz.length_squared() > 0.02:
				_trio_hit_flash_t = maxf(_trio_hit_flash_t, 0.16)
		else:
			shattered_count += 1

	_trio_hit_flash_t = maxf(0.0, _trio_hit_flash_t - delta)
	var target_lunge_x := -0.34 if any_strike else (0.14 if any_windup else 0.0)
	_trio_lunge_x = lerpf(_trio_lunge_x, target_lunge_x, clampf(delta * 16.0, 0.0, 1.0))

	var rage_speed := 1.0 + float(shattered_count) * 0.26
	var breath_wave := sin(_anim_t * 2.75 * rage_speed)
	var breath_y := breath_wave * (0.068 if any_alive else 0.012)
	var torso_y := maxf(0.0, breath_y * 0.55)
	var hf_ratio := clampf(_trio_hit_flash_t / 0.24, 0.0, 1.0)

	if is_instance_valid(_trio_torso_sprite):
		_trio_torso_sprite.position = Vector3(_trio_lunge_x, torso_y, 0.0)
		var sy := 1.0 + breath_wave * 0.026
		var sx := 1.0 - breath_wave * 0.014
		if any_windup:
			sx = 1.04
			sy = 0.96
		elif any_strike:
			sx = 0.96
			sy = 1.04
		_trio_torso_sprite.scale = Vector3(sx, sy, 1.0)
		var torso_rage := 1.0 + float(shattered_count) * 0.06
		var torso_base := Color(torso_rage, torso_rage * 0.97, torso_rage * 0.95, 1.0)
		_trio_torso_sprite.modulate = torso_base.lerp(Color(1.42, 0.72, 0.54, 1.0), hf_ratio)

	# Articulate each of the 3 heads independently: KO heads crack, dim & droop; surviving heads flare brighter!
	for idx in range(mini(_trio_head_slots.size(), _pb_engine.enemy_fighters.size())):
		var hs: Dictionary = _trio_head_slots[idx]
		var ef := _pb_engine.enemy_fighters[idx]
		var piv := hs.get("pivot") as Node3D
		var hspr := hs.get("sprite") as Sprite3D
		var anc := hs.get("lock_anchor") as Node3D
		var gl := hs.get("glow_light") as OmniLight3D
		if not is_instance_valid(ef) or not is_instance_valid(piv) or not is_instance_valid(hspr):
			continue

		var head_alive := ef.is_alive()
		var target_droop := 0.0 if head_alive else 1.0
		var cur_droop := lerpf(float(hs.get("cur_droop_t", 0.0)), target_droop, clampf(delta * 15.0, 0.0, 1.0))
		if not head_alive and cur_droop > 0.90:
			cur_droop = 1.0
		hs["cur_droop_t"] = cur_droop

		var base_pos := hs["base_pos"] as Vector3
		var droop_y := float(hs["droop_y"]) * cur_droop
		var droop_rot := float(hs["droop_rot"]) * cur_droop

		var head_lunge_x := 0.0
		var head_sway_deg := 0.0
		var head_bob_y := 0.0
		var hsx := lerpf(1.0, 0.96, cur_droop)
		var hsy := lerpf(1.0, 0.90, cur_droop)

		if head_alive:
			var ph := float(idx) * 1.85
			head_sway_deg = sin(_anim_t * (2.45 + float(idx) * 0.35) * rage_speed + ph) * (2.6 + float(shattered_count) * 1.0)
			head_bob_y = sin(_anim_t * 3.1 * rage_speed + ph) * 0.032
			if ef.fighter_state == BattleFighterNode.FighterState.WINDUP:
				head_lunge_x = 0.14
				head_sway_deg -= 6.5
				hsx = 1.05
				hsy = 0.95
			elif ef.fighter_state == BattleFighterNode.FighterState.ACTIVE_ATTACK:
				head_lunge_x = -0.26
				head_sway_deg += 8.0
				hsx = 0.95
				hsy = 1.06
			head_lunge_x += ef._knockback_offset_xz.x * 0.35

		piv.position = Vector3(
			base_pos.x + _trio_lunge_x + head_lunge_x,
			base_pos.y + torso_y + breath_y * 0.38 + head_bob_y + droop_y,
			base_pos.z
		)
		piv.rotation_degrees = Vector3(0.0, 0.0, droop_rot + head_sway_deg)
		piv.scale = Vector3(hsx, hsy, 1.0)

		if not head_alive:
			# Shattered (KO) head: dimmed ash-basalt tone (readable drooping skull), elemental glow completely extinguished!
			hspr.modulate = Color(0.42, 0.39, 0.46, 0.98)
			if is_instance_valid(gl):
				gl.light_energy = 0.0
		else:
			# Surviving head flares visibly brighter as sibling heads are shattered!
			var flare := 1.0 + float(shattered_count) * 0.16
			var flare_pulse := 1.0 + (0.06 * sin(_anim_t * 7.5 + float(idx)) if shattered_count > 0 else 0.0)
			var base_col := Color(flare * flare_pulse, flare * 0.97 * flare_pulse, flare * 0.92 * flare_pulse, 1.0)
			if ef.fighter_state == BattleFighterNode.FighterState.WINDUP:
				var wp := 1.24 + 0.18 * sin(_anim_t * 30.0)
				hspr.modulate = Color(wp, wp * 0.95, wp * 0.86, 1.0)
			elif hf_ratio > 0.05:
				hspr.modulate = base_col.lerp(Color(1.48, 0.74, 0.54, 1.0), hf_ratio)
			else:
				hspr.modulate = base_col
			if is_instance_valid(gl):
				var base_g := float(hs["base_glow"])
				var windup_add := 0.95 if ef.fighter_state == BattleFighterNode.FighterState.WINDUP else 0.0
				gl.light_energy = base_g * (1.0 + float(shattered_count) * 0.65) + 0.24 * sin(_anim_t * 5.2 + float(idx)) + windup_add

		# Push synchronized rig motion + exact live 3D skull center to the linked BattleFighterNode!
		ef.apply_unified_rig_motion(breath_y, _trio_lunge_x, hf_ratio)
		if is_instance_valid(anc) and anc.is_inside_tree():
			ef.set_unified_head_world_pos(anc.global_position)

	if is_instance_valid(_trio_unified_ring):
		var rp := 1.0 + sin(_anim_t * 3.8 * rage_speed) * 0.032
		_trio_unified_ring.scale = Vector3(rp, 0.14, 0.84 * rp)
		_trio_unified_ring.rotation.y += delta * (0.45 + float(shattered_count) * 0.22)

	if is_instance_valid(_trio_core_light):
		_trio_core_light.light_energy = ((1.48 + float(shattered_count) * 0.45) + 0.36 * sin(_anim_t * 4.8 * rage_speed)) if any_alive else 0.25


func spawn_trio_part_shatter_vfx(world_pos: Vector3) -> void:
	## Dramatic dark-smoke & ember-crack stagger burst when one head of the unified 1v3 boss hits 0% HP!
	if _vfx_root == null:
		return
	var smoke := CPUParticles3D.new()
	smoke.name = "TrioPartShatterSmoke"
	smoke.position = world_pos
	smoke.amount = 18
	smoke.lifetime = 0.78
	smoke.one_shot = true
	smoke.explosiveness = 0.82
	smoke.direction = Vector3(0.0, 1.0, 0.0)
	smoke.spread = 65.0
	smoke.gravity = Vector3(0.0, 0.9, 0.0)
	smoke.initial_velocity_min = 0.65
	smoke.initial_velocity_max = 1.85
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42)
	var smat := StandardMaterial3D.new()
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.18, 0.16, 0.22, 0.82)
	qm.material = smat
	smoke.mesh = qm
	_vfx_root.add_child(smoke)
	smoke.emitting = true
	_burst_nodes.append({ "node": smoke, "t": 0.0, "dur": 0.90, "is_sprite": false })
	spawn_impact_burst(Vector2(world_pos.x, world_pos.z), Color(1.0, 0.48, 0.16), 1.15, "fire")
