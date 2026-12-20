class_name CanonDomainAssembler
extends Node3D

## Dynamic Canon Legendary Domain Assembler & 4-Beat Grand Entrance Director
## (res://scenes/overworld/CanonLegendaryDomain.tscn + res://scripts/world/canon_domain_assembler.gd).
##
## Reads GameState.pending_legendary_id from res://data/legendary_canon_domains.json on _ready(),
## dynamically builds the legendary's canon pocket dimension (7 floor layouts, bespoke 3D/2.5D pixel
## prop kits, skybox/fog/particle palette), lets the player walk forward across materializing stones
## or return via the exit portal, and runs the 4-Beat Canon Grand Entrance into BattleArena.

signal domain_assembled(species_id: String, blueprint: Dictionary)
signal grand_entrance_started(species_id: String)
signal grand_entrance_completed(species_id: String, battle_context: Dictionary)
signal return_portal_triggered(return_scene_path: String)

const OfficialAudioLoaderScript := preload("res://scripts/audio/official_audio_loader.gd")
const DOMAINS_JSON_PATH: String = "res://data/legendary_canon_domains.json"
const BATTLE_ARENA_SCENE_PATH: String = "res://scenes/arena_battle.tscn"
const DEFAULT_RETURN_SCENE_PATH: String = "res://scenes/overworld/basalt_haven.tscn"

const PLAYER_WALK_SPEED: float = 4.6
const PLAYER_START_Z: float = 6.8
const RETURN_PORTAL_Z: float = 8.4
const TRIGGER_FINAL_TILE_Z: float = -1.25
const BOSS_DAIS_Z: float = -5.2

@export var fallback_legendary_id: String = "giratina"
@export var launch_battle_on_complete: bool = true
@export var return_scene_fallback: String = DEFAULT_RETURN_SCENE_PATH
@export var world_env: WorldEnvironment = null
@export var boss_sprite: Sprite3D = null
@export var camera: Camera3D = null
@export var boss_anchor: Marker3D = null
@export var entrance_trigger: Area3D = null

static var _domains_cache: Dictionary = {}

# Active domain data
var active_species_id: String = ""
var active_blueprint: Dictionary = {}
var domain_name: String = ""
var floor_layout: String = "floating_islands"
var prop_kit: Array[String] = []
var palette: Dictionary = {}
var entrance_vfx_id: String = "void_swoop"
var cry_text: String = ""
var audio_config: Dictionary = {}
var resolved_domain_bgm: String = ""
var resolved_battle_bgm: String = ""
var resolved_encounter_sfx: String = ""
var boss_level: int = 75
var is_boss_shiny: bool = false
var last_battle_context: Dictionary = {}

# Assembled 3D scene hierarchy
var sun_light: DirectionalLight3D = null
var boss_accent_light: OmniLight3D = null
var geometry_root: Node3D = null
var props_root: Node3D = null
var vfx_root: Node3D = null
var ambient_particles: GPUParticles3D = null
var player_actor: HD2DSpriteBillboard = null
var boss_root: Node3D = null
var return_portal_node: Node3D = null

# Dynamic materializing stepping stones / glass stairs & animated props
var _stepping_tiles: Array[Dictionary] = [] # { "node", "z", "target_y", "materialized" }
var _animated_props: Array[Dictionary] = [] # { "node", "kind", "base_y", "phase", "speed" }
var _boss_base_offset_y: float = 0.0
var _boss_dais_y: float = 0.28
var _spawned_prop_count: int = 0

# Runtime interaction & cutscene state
var input_locked: bool = false
var entrance_triggered: bool = false
var _player_pos: Vector3 = Vector3(0.0, 0.0, PLAYER_START_Z)
var _cam_base_offset: Vector3 = Vector3(0.0, 5.4, 7.6)
var _cam_pitch_deg: float = -24.0
var _anim_t: float = 0.0
var _return_triggered: bool = false

# UI CanvasLayers (hidden strictly during the 4-Beat Grand Entrance)
var _hud_layer: CanvasLayer = null
var _dialogue_layer: CanvasLayer = null
var _dlg_confirmed: bool = false
var _dlg_open: bool = false
var _hidden_hud_layers: Array[CanvasLayer] = []
var _hidden_hud_controls: Array[Control] = []
var _pixel_spark_tex: ImageTexture = null


static func load_all_domain_blueprints(force_reload: bool = false) -> Dictionary:
	if not force_reload and not _domains_cache.is_empty():
		return _domains_cache
	_domains_cache.clear()
	if not FileAccess.file_exists(DOMAINS_JSON_PATH):
		push_error("[CanonDomainAssembler] Missing %s" % DOMAINS_JSON_PATH)
		return _domains_cache
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DOMAINS_JSON_PATH))
	if parsed is Dictionary:
		var pd := parsed as Dictionary
		if pd.has("domains") and pd["domains"] is Dictionary:
			_domains_cache = (pd["domains"] as Dictionary).duplicate(true)
		else:
			_domains_cache = pd.duplicate(true)
	return _domains_cache


static func get_blueprint(species_id: String) -> Dictionary:
	var all_bp := load_all_domain_blueprints()
	var key := species_id.strip_edges().to_lower()
	if all_bp.has(key):
		return (all_bp[key] as Dictionary).duplicate(true)
	return {}


func set_input_locked(locked: bool) -> void:
	input_locked = locked


func is_input_locked() -> bool:
	return input_locked


func get_spawned_prop_count() -> int:
	return _spawned_prop_count


func get_materialized_tile_count() -> int:
	var c := 0
	for st in _stepping_tiles:
		if bool(st.get("materialized", false)):
			c += 1
	return c


func _ready() -> void:
	var chosen := ""
	if GameState != null and not GameState.pending_legendary_id.strip_edges().is_empty():
		chosen = GameState.pending_legendary_id.strip_edges().to_lower()
	if chosen.is_empty():
		chosen = fallback_legendary_id.strip_edges().to_lower()
	assemble_domain(chosen)


func _exit_tree() -> void:
	_close_cry_dialogue()
	if is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
		_hud_layer = null


func assemble_domain(species_id: String) -> Dictionary:
	## Clears any previous domain geometry and dynamically assembles the complete canon pocket
	## dimension for `species_id` from res://data/legendary_canon_domains.json.
	_clear_domain_nodes()

	active_species_id = species_id.strip_edges().to_lower()
	active_blueprint = get_blueprint(active_species_id)
	if active_blueprint.is_empty():
		push_warning("[CanonDomainAssembler] No blueprint for '%s'; falling back to 'giratina'." % active_species_id)
		active_species_id = "giratina"
		active_blueprint = get_blueprint("giratina")

	domain_name = str(active_blueprint.get("domain_name", "Ancient Pocket Domain"))
	floor_layout = str(active_blueprint.get("floor_layout", "floating_islands"))
	prop_kit.clear()
	for raw_p in (active_blueprint.get("prop_kit", []) as Array):
		prop_kit.append(str(raw_p).strip_edges().to_lower())
	palette = (active_blueprint.get("palette", {}) as Dictionary).duplicate(true)
	entrance_vfx_id = str(active_blueprint.get("entrance_vfx", "void_swoop"))
	cry_text = str(active_blueprint.get("cry_text", "%s roars across its ancient domain!" % active_species_id.capitalize()))
	audio_config = (active_blueprint.get("audio", {}) as Dictionary).duplicate(true)
	var pending_lvl := int(GameState.pending_legendary_level) if (GameState != null and "pending_legendary_level" in GameState and int(GameState.pending_legendary_level) > 0) else 75
	boss_level = clampi(int(active_blueprint.get("boss_level", pending_lvl)), 50, 100)
	entrance_triggered = false
	_return_triggered = false
	input_locked = false

	geometry_root = Node3D.new()
	geometry_root.name = "CanonDomainGeometry"
	add_child(geometry_root)

	props_root = Node3D.new()
	props_root.name = "CanonDomainProps"
	add_child(props_root)

	vfx_root = Node3D.new()
	vfx_root.name = "CanonDomainVFX"
	add_child(vfx_root)

	_setup_environment_and_camera()
	_build_floor_layout(floor_layout)
	_ensure_anchor_and_trigger()
	_build_prop_kit(prop_kit)
	_build_return_portal()
	_spawn_player_actor()
	_prepare_hidden_boss_actor()
	_build_domain_hud_banner()

	if PixelArtEnforcer != null:
		PixelArtEnforcer.attach_gen5_pixel_outline_pass(self)

	_update_camera_follow(1.0)
	_check_stepping_tile_materialization()
	_play_domain_audio()
	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast("Entered %s" % domain_name, str(active_blueprint.get("display_name", active_species_id.capitalize())).to_upper(), _pal_color("accent_glow", Color("#FFBE3B")), 2.0)
	domain_assembled.emit(active_species_id, active_blueprint.duplicate(true))
	return active_blueprint.duplicate(true)


func _clear_domain_nodes() -> void:
	_stepping_tiles.clear()
	_animated_props.clear()
	_spawned_prop_count = 0
	for nd in [geometry_root, props_root, vfx_root, sun_light, boss_accent_light, ambient_particles, player_actor, boss_root, return_portal_node]:
		if is_instance_valid(nd):
			nd.queue_free()
	if is_instance_valid(world_env) and bool(world_env.get_meta("_canon_owned", false)):
		world_env.queue_free()
		world_env = null
	if is_instance_valid(camera) and bool(camera.get_meta("_canon_owned", false)):
		camera.queue_free()
		camera = null
	if is_instance_valid(boss_anchor) and bool(boss_anchor.get_meta("_canon_owned", false)):
		boss_anchor.queue_free()
		boss_anchor = null
	if is_instance_valid(entrance_trigger) and bool(entrance_trigger.get_meta("_canon_owned", false)):
		entrance_trigger.queue_free()
		entrance_trigger = null
	if is_instance_valid(boss_sprite) and bool(boss_sprite.get_meta("_canon_owned", false)):
		boss_sprite = null
	geometry_root = null
	props_root = null
	vfx_root = null
	sun_light = null
	boss_accent_light = null
	ambient_particles = null
	player_actor = null
	boss_root = null
	return_portal_node = null
	_close_cry_dialogue()
	if is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
		_hud_layer = null


# ==============================================================================
# ENVIRONMENT, SKYBOX, FOG & AMBIENT PIXEL PARTICLES (PALETTE-DRIVEN)
# ==============================================================================

func _pal_color(key: String, fallback: Color) -> Color:
	var hex := str(palette.get(key, "")).strip_edges()
	return Color(hex) if not hex.is_empty() else fallback


func _setup_environment_and_camera() -> void:
	var sky_top := _pal_color("sky_top", Color("#140822"))
	var sky_bot := _pal_color("sky_bottom", Color("#3B174D"))
	var accent := _pal_color("accent_glow", Color("#FF4E6A"))

	if not is_instance_valid(world_env):
		world_env = WorldEnvironment.new()
		world_env.name = "CanonDomainWorldEnvironment"
		world_env.set_meta("_canon_owned", true)
		add_child(world_env)
	var env := world_env.environment if world_env.environment != null else Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_bot
	sky_mat.ground_bottom_color = sky_top.darkened(0.35)
	sky_mat.ground_horizon_color = sky_bot.darkened(0.20)
	sky_mat.sun_angle_max = 18.0
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = sky_bot.lerp(Color.WHITE, 0.25)
	env.ambient_light_energy = 0.92
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.08
	env.fog_enabled = true
	env.fog_light_color = sky_bot.lerp(accent, 0.14)
	env.fog_density = 0.015
	world_env.environment = env

	var cap := CameraAttributesPractical.new()
	cap.dof_blur_far_enabled = false
	cap.dof_blur_near_enabled = false
	cap.dof_blur_amount = 0.0
	world_env.camera_attributes = cap

	sun_light = DirectionalLight3D.new()
	sun_light.name = "CanonDomainSun"
	sun_light.light_color = accent.lerp(Color("#FFF2D8"), 0.70)
	sun_light.light_energy = 1.38
	sun_light.rotation_degrees = Vector3(-42.0, -24.0, 0.0)
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 0.0
	add_child(sun_light)

	boss_accent_light = OmniLight3D.new()
	boss_accent_light.name = "BossDaisAccentLight"
	boss_accent_light.position = Vector3(0.0, 2.2, BOSS_DAIS_Z + 0.6)
	boss_accent_light.light_color = accent
	boss_accent_light.light_energy = 2.2
	boss_accent_light.omni_range = 10.5
	add_child(boss_accent_light)

	if not is_instance_valid(camera):
		camera = Camera3D.new()
		camera.name = "CanonDomainCamera"
		camera.set_meta("_canon_owned", true)
		camera.fov = 40.0
		add_child(camera)
	var ccap := CameraAttributesPractical.new()
	ccap.dof_blur_far_enabled = false
	ccap.dof_blur_near_enabled = false
	ccap.dof_blur_amount = 0.0
	camera.attributes = ccap
	camera.make_current()

	# Ambient pixel particles tinted to the legendary's accent_glow
	ambient_particles = GPUParticles3D.new()
	ambient_particles.name = "CanonAmbientParticles"
	ambient_particles.position = Vector3(0.0, 2.0, -1.0)
	ambient_particles.amount = 44
	ambient_particles.lifetime = 3.6
	ambient_particles.preprocess = 1.8
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(9.0, 3.2, 10.0)
	pm.gravity = Vector3(0.0, 0.42 if floor_layout != "pagoda_roof" else -0.45, 0.0)
	pm.initial_velocity_min = 0.14
	pm.initial_velocity_max = 0.50
	ambient_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.14, 0.14)
	var emat := StandardMaterial3D.new()
	emat.albedo_color = accent.lightened(0.25)
	emat.emission_enabled = true
	emat.emission = accent
	emat.emission_energy_multiplier = 2.2
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = emat
	ambient_particles.draw_pass_1 = qm
	add_child(ambient_particles)


# ==============================================================================
# 7 CANON FLOOR LAYOUT GENERATORS (WITH MATERIALIZING STEPPING STONES / STAIRS!)
# ==============================================================================

func _make_pixel_mat(preset: String, tint: Color, uv_scale: Vector3 = Vector3.ONE, metal: bool = false, emissive: Color = Color(0, 0, 0, 0), emissive_e: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := Pixel3DMaterials.get_material(preset, tint, uv_scale, metal, emissive, emissive_e, true).duplicate() as StandardMaterial3D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = alpha
	return mat


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true) -> MeshInstance3D:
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


func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, segs: int, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_glow_ring(parent: Node3D, inner_r: float, outer_r: float, pos: Vector3, glow_col: Color, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var tr := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 28
	tr.mesh = tm
	tr.position = pos
	tr.rotation_degrees = rot_deg
	var gm := StandardMaterial3D.new()
	gm.albedo_color = glow_col.lightened(0.22)
	gm.emission_enabled = true
	gm.emission = glow_col
	gm.emission_energy_multiplier = 2.3
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tr.material_override = gm
	tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tr)
	return tr


func _build_floor_layout(layout_id: String) -> void:
	var floor_tint := _pal_color("floor_tint", Color("#5A5668"))
	var accent := _pal_color("accent_glow", Color("#FFBE3B"))
	var sky_bot := _pal_color("sky_bottom", Color("#221C34"))

	var stone_mat := _make_pixel_mat("slate_cracked_tiles", floor_tint, Vector3(1.2, 1.2, 1.0))
	var trim_mat := _make_pixel_mat("bronze_riveted_band", floor_tint.lerp(Color("#D0A65E"), 0.55), Vector3(1.0, 1.0, 1.0), true)
	var dais_mat := _make_pixel_mat("star_chart_floor", floor_tint.lightened(0.10), Vector3(1.6, 1.6, 1.0))
	_boss_dais_y = 0.28

	match layout_id:
		"floating_islands":
			# Start entry island + dynamic materializing stepping stones over infinite void + hexagonal boss altar!
			_add_cyl(geometry_root, 2.4, 2.0, 0.55, 6, Vector3(0.0, -0.275, PLAYER_START_Z + 0.6), stone_mat)
			_add_glow_ring(geometry_root, 2.05, 2.20, Vector3(0.0, 0.03, PLAYER_START_Z + 0.6), accent)
			var step_zs: Array[float] = [4.6, 3.0, 1.4, -0.2, -1.8]
			for i in range(step_zs.size()):
				var sz_val := step_zs[i]
				var st_root := Node3D.new()
				st_root.name = "SteppingIsland_%d" % i
				var start_hidden := (i >= 2)
				st_root.position = Vector3(sin(float(i) * 1.1) * 0.45, -1.6 if start_hidden else 0.0, sz_val)
				st_root.scale = Vector3(0.25, 0.25, 0.25) if start_hidden else Vector3.ONE
				st_root.visible = not start_hidden
				geometry_root.add_child(st_root)
				_add_cyl(st_root, 1.25, 0.92, 0.44, 6, Vector3(0.0, -0.22, 0.0), stone_mat)
				_add_glow_ring(st_root, 0.96, 1.08, Vector3(0.0, 0.03, 0.0), accent)
				_stepping_tiles.append({ "node": st_root, "z": sz_val, "target_y": 0.0, "materialized": not start_hidden })
			# Boss hexagonal altar island
			_add_cyl(geometry_root, 3.8, 3.1, 0.85, 6, Vector3(0.0, -0.145, BOSS_DAIS_Z), dais_mat)
			_add_glow_ring(geometry_root, 3.15, 3.35, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)
			# Floating distant background fragments for Distortion World depth
			for side: float in [-1.0, 1.0]:
				for bi in range(3):
					var frag := _add_cyl(geometry_root, 1.4, 1.0, 0.55, 6, Vector3(side * (6.2 + float(bi) * 1.5), 1.4 + float(bi % 2) * 1.6, 2.0 - float(bi) * 4.2), stone_mat, Vector3(12.0 * side, 0.0, -14.0 * side))
					_animated_props.append({ "node": frag, "kind": "float", "base_y": frag.position.y, "phase": float(bi) * 1.7 + side, "speed": 1.3 })

		"glass_staircase":
			# Luminous ascending azure/gold crystal stairs (Hall of Origin / Celestial Altars!)
			var glass_mat := _make_pixel_mat("crystal_faceted_cyan", floor_tint.lerp(accent, 0.35), Vector3(1.2, 1.2, 1.0), false, accent, 0.42, 0.86)
			_add_box(geometry_root, Vector3(3.6, 0.30, 3.4), Vector3(0.0, -0.15, PLAYER_START_Z + 0.6), glass_mat)
			var stair_count := 8
			for si in range(stair_count):
				var frac := float(si + 1) / float(stair_count)
				var sz_val := lerpf(5.0, -2.0, frac)
				var sy_val := frac * 0.88
				var st_root := Node3D.new()
				st_root.name = "GlassStair_%d" % si
				var start_hidden := (si >= 3)
				st_root.position = Vector3(0.0, sy_val - 0.8 if start_hidden else sy_val, sz_val)
				st_root.visible = not start_hidden
				geometry_root.add_child(st_root)
				_add_box(st_root, Vector3(3.0, 0.16, 0.88), Vector3(0.0, -0.08, 0.0), glass_mat)
				_add_box(st_root, Vector3(3.12, 0.05, 0.12), Vector3(0.0, 0.02, 0.40), trim_mat, Vector3.ZERO, false)
				_stepping_tiles.append({ "node": st_root, "z": sz_val, "target_y": sy_val, "materialized": not start_hidden })
			_boss_dais_y = 1.05
			_add_cyl(geometry_root, 4.3, 4.0, 0.36, 32, Vector3(0.0, _boss_dais_y - 0.18, BOSS_DAIS_Z), dais_mat)
			var outer_ring := _add_glow_ring(geometry_root, 3.65, 3.85, Vector3(0.0, _boss_dais_y + 0.03, BOSS_DAIS_Z), accent)
			_animated_props.append({ "node": outer_ring, "kind": "spin", "base_y": outer_ring.position.y, "phase": 0.0, "speed": 0.32 })

		"ruined_pillars":
			# Cracked marble/limestone summit causeway & fractured circular apex (Sky Pillar / Spear Pillar!)
			var lime_mat := _make_pixel_mat("limestone_floor_tiles", floor_tint, Vector3(2.8, 3.4, 1.0))
			_add_box(geometry_root, Vector3(4.8, 0.55, 13.0), Vector3(0.0, -0.275, 2.2), lime_mat)
			_add_cyl(geometry_root, 4.8, 5.2, 0.72, 24, Vector3(0.0, -0.08, BOSS_DAIS_Z), dais_mat)
			_add_glow_ring(geometry_root, 3.55, 3.72, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)
			# Cracked perimeter stone curbs
			for side: float in [-1.0, 1.0]:
				for ci in range(4):
					var cz := 6.2 - float(ci) * 2.4
					_add_box(geometry_root, Vector3(0.55, 0.38, 1.75), Vector3(side * 2.55, 0.16, cz), trim_mat, Vector3(0.0, side * 3.0, side * -4.0))

		"cavern_pier":
			# Subterranean stone pier extending over glowing cavern water or magma (Cerulean Cave / Cave of Origin!)
			var liquid_mat := _make_pixel_mat("obsidian_chasm_tiles", sky_bot.lerp(accent, 0.32), Vector3(6.0, 6.0, 1.0), false, accent, 0.55)
			_add_box(geometry_root, Vector3(36.0, 0.25, 34.0), Vector3(0.0, -0.95, -1.0), liquid_mat, Vector3.ZERO, false)
			_add_box(geometry_root, Vector3(3.8, 1.10, 13.2), Vector3(0.0, -0.55, 2.0), stone_mat)
			_add_cyl(geometry_root, 4.2, 4.8, 1.28, 18, Vector3(0.0, -0.36, BOSS_DAIS_Z), dais_mat)
			_add_glow_ring(geometry_root, 3.30, 3.48, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)
			# Jagged cavern rock backdrop walls
			var cliff_mat := _make_pixel_mat("basalt_mossy_cliff", floor_tint.darkened(0.28), Vector3(3.0, 2.0, 1.0))
			for side: float in [-1.0, 1.0]:
				_add_box(geometry_root, Vector3(2.4, 8.5, 22.0), Vector3(side * 9.8, 2.8, -1.5), cliff_mat, Vector3(0.0, 0.0, side * 8.0))
			_add_box(geometry_root, Vector3(22.0, 9.0, 2.2), Vector3(0.0, 3.0, -12.2), cliff_mat)

		"pagoda_roof":
			# Tiered Eastern temple pagoda rooftop with sweeping crimson-gold shingles & eaves (Bell Tower!)
			var wood_mat := _make_pixel_mat("wood_plank_grain", floor_tint, Vector3(2.5, 2.5, 1.0))
			var eave_mat := _make_pixel_mat("bronze_riveted_band", Color("#C48A3E"), Vector3(2.0, 1.0, 1.0), true)
			_add_box(geometry_root, Vector3(6.8, 0.50, 14.5), Vector3(0.0, -0.25, 1.6), wood_mat)
			_add_box(geometry_root, Vector3(8.6, 0.42, 7.6), Vector3(0.0, 0.07, BOSS_DAIS_Z), dais_mat)
			_add_glow_ring(geometry_root, 3.10, 3.26, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)
			# Sweeping upturned temple balustrade rails
			for side: float in [-1.0, 1.0]:
				_add_box(geometry_root, Vector3(0.32, 0.72, 13.8), Vector3(side * 3.45, 0.36, 1.6), eave_mat)
				_add_box(geometry_root, Vector3(1.8, 0.24, 15.0), Vector3(side * 4.5, -0.05, 1.6), wood_mat, Vector3(0.0, 0.0, side * -14.0))

		"narrow_bridge":
			# Dramatic suspended stone causeway spanning misty chasm/sky with bronze rail posts!
			_add_box(geometry_root, Vector3(3.0, 0.52, 13.6), Vector3(0.0, -0.26, 1.8), stone_mat)
			_add_cyl(geometry_root, 4.0, 4.4, 0.76, 20, Vector3(0.0, -0.10, BOSS_DAIS_Z), dais_mat)
			_add_glow_ring(geometry_root, 3.20, 3.36, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)
			for side: float in [-1.0, 1.0]:
				for pi in range(5):
					var pz := 6.6 - float(pi) * 2.3
					_add_box(geometry_root, Vector3(0.28, 1.05, 0.28), Vector3(side * 1.55, 0.52, pz), trim_mat)
					_add_box(geometry_root, Vector3(0.22, 0.22, 0.22), Vector3(side * 1.55, 1.16, pz), _make_pixel_mat("crystal_faceted_amber", accent, Vector3.ONE, false, accent, 1.8), Vector3.ZERO, false)

		_:
			# "throne_hall": Grand sovereign chamber with royal runner carpet & stepped throne dais!
			var masonry_mat := _make_pixel_mat("hearth_stone_masonry", floor_tint, Vector3(3.0, 3.0, 1.0))
			var runner_mat := _make_pixel_mat("woven_runner_rug", accent.lerp(Color("#682228"), 0.55), Vector3(1.0, 4.5, 1.0))
			_add_box(geometry_root, Vector3(11.6, 0.55, 19.0), Vector3(0.0, -0.275, 0.5), masonry_mat)
			_add_box(geometry_root, Vector3(2.8, 0.06, 11.4), Vector3(0.0, 0.03, 2.2), runner_mat, Vector3.ZERO, false)
			_add_box(geometry_root, Vector3(7.2, 0.28, 5.8), Vector3(0.0, 0.14, BOSS_DAIS_Z), dais_mat)
			_add_glow_ring(geometry_root, 2.85, 3.04, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)


# ==============================================================================
# SPECIES-UNIQUE PROP KIT SPAWNER (ALL ROUTED THROUGH PIXEL3DMATERIALS + ENFORCER)
# ==============================================================================

func _build_prop_kit(kit: Array[String]) -> void:
	var accent := _pal_color("accent_glow", Color("#FFBE3B"))
	var floor_tint := _pal_color("floor_tint", Color("#6A6474"))
	# Frame the prop kit in a cinematic horseshoe flanking & behind the boss dais so every prop
	# is unmistakably visible both during approach AND during the zoomed-in 4-Beat Grand Entrance!
	var slots_left: Array[Vector3] = [
		Vector3(-3.35, _boss_dais_y, BOSS_DAIS_Z + 0.8),
		Vector3(-4.15, _boss_dais_y, BOSS_DAIS_Z - 1.4),
		Vector3(-2.65, _boss_dais_y, BOSS_DAIS_Z - 3.2),
		Vector3(-4.40, 0.0, 2.2),
	]
	var slots_right: Array[Vector3] = [
		Vector3(3.35, _boss_dais_y, BOSS_DAIS_Z + 0.8),
		Vector3(4.15, _boss_dais_y, BOSS_DAIS_Z - 1.4),
		Vector3(2.65, _boss_dais_y, BOSS_DAIS_Z - 3.2),
		Vector3(4.40, 0.0, 2.2),
	]

	for idx in range(kit.size()):
		var prop_id := kit[idx]
		var slot_idx := idx % slots_left.size()
		_spawn_prop_pair(prop_id, slots_left[slot_idx], slots_right[slot_idx], accent, floor_tint, idx)


func _spawn_prop_pair(prop_id: String, left_p: Vector3, right_p: Vector3, accent: Color, floor_tint: Color, idx: int) -> void:
	var mat_stone := _make_pixel_mat("limestone_mossy_pillar", floor_tint, Vector3(1.0, 2.0, 1.0))
	var mat_dark := _make_pixel_mat("obsidian_chasm_tiles", floor_tint.darkened(0.32), Vector3(1.0, 2.0, 1.0))
	var mat_bronze := _make_pixel_mat("bronze_riveted_band", Color("#D8A658"), Vector3(1.0, 1.0, 1.0), true)
	var mat_bark := _make_pixel_mat("bark_pixel_trunk", Color("#6B4E38"), Vector3(1.0, 2.0, 1.0))
	var mat_glow := _make_pixel_mat("crystal_faceted_cyan", accent.lightened(0.18), Vector3.ONE, false, accent, 1.8)

	# Centerpiece backdrop props (rings, portals, arches, orbiting plates, astrolabe, pedestals)
	if prop_id in [
		"elemental_plates_ring", "orbiting_plates", "celestial_arches", "stained_glass_arches", "lunar_arch",
		"time_rift", "spatial_portals", "space_fractures", "antimatter_rings", "dark_void_rings",
		"cosmic_rings", "aurora_rings", "aurora_ribbons", "whirlpool_rings", "bronze_astrolabe",
		"fossil_ribcage_arches", "light_stone_pedestal", "dark_stone_pedestal", "meteor_crater_rim",
	]:
		var center_nd := Node3D.new()
		center_nd.name = "CanonProp_" + prop_id
		center_nd.position = Vector3(0.0, _boss_dais_y, BOSS_DAIS_Z - 1.4)
		props_root.add_child(center_nd)
		_spawned_prop_count += 1
		if prop_id in ["elemental_plates_ring", "orbiting_plates"]:
			var plate_cols: Array[Color] = [
				Color("#FF5838"), Color("#44B8FF"), Color("#FFE044"), Color("#56E072"), Color("#86F0FF"),
				Color("#D64438"), Color("#B454E8"), Color("#D89A48"), Color("#78D8FF"), Color("#FF66B8"),
				Color("#98CC38"), Color("#B09668"), Color("#6C48B8"), Color("#5866FF"), Color("#483858"),
				Color("#A4B4C4"), Color("#FFA4DC"), Color("#FFF4B8"),
			]
			var ring_holder := Node3D.new()
			ring_holder.position = Vector3(0.0, 2.55, 0.8)
			center_nd.add_child(ring_holder)
			for pi in range(plate_cols.size()):
				var ang := (float(pi) / float(plate_cols.size())) * TAU
				var pm := _make_pixel_mat("crystal_faceted_amber", plate_cols[pi], Vector3.ONE, false, plate_cols[pi], 1.45)
				_add_box(ring_holder, Vector3(0.32, 0.44, 0.08), Vector3(cos(ang) * 3.1, sin(ang) * 0.42, sin(ang) * 2.3), pm, Vector3(0.0, -rad_to_deg(ang), 0.0), false)
			_animated_props.append({ "node": ring_holder, "kind": "spin", "base_y": ring_holder.position.y, "phase": 0.0, "speed": 0.55 })
		elif prop_id in ["celestial_arches", "stained_glass_arches", "lunar_arch"]:
			for side: float in [-1.0, 1.0]:
				_add_cyl(center_nd, 0.34, 0.44, 5.2, 8, Vector3(side * 3.8, 2.6, 0.4), mat_stone)
			_add_glow_ring(center_nd, 3.6, 3.85, Vector3(0.0, 3.6, 0.4), accent, Vector3(90.0, 0.0, 0.0))
		elif prop_id == "bronze_astrolabe":
			var a1 := _add_glow_ring(center_nd, 2.4, 2.58, Vector3(0.0, 2.9, 0.2), Color("#FFD166"), Vector3(68.0, 0.0, 12.0))
			var a2 := _add_glow_ring(center_nd, 1.7, 1.86, Vector3(0.0, 2.9, 0.2), Color("#63E2FF"), Vector3(-62.0, 30.0, -18.0))
			_animated_props.append({ "node": a1, "kind": "spin", "base_y": a1.position.y, "phase": 0.0, "speed": 0.65 })
			_animated_props.append({ "node": a2, "kind": "spin", "base_y": a2.position.y, "phase": 0.8, "speed": -0.95 })
		elif prop_id == "fossil_ribcage_arches":
			for side: float in [-1.0, 1.0]:
				for ri in range(3):
					_add_box(center_nd, Vector3(0.42, 4.2, 0.42), Vector3(side * (3.2 + float(ri) * 0.4), 2.0, 2.4 - float(ri) * 2.0), mat_stone, Vector3(0.0, 0.0, side * 24.0))
		else:
			var r1 := _add_glow_ring(center_nd, 2.1, 2.35, Vector3(0.0, 2.8, 0.0), accent, Vector3(72.0, 0.0, 18.0))
			var r2 := _add_glow_ring(center_nd, 1.4, 1.60, Vector3(0.0, 2.8, 0.0), accent.lightened(0.3), Vector3(-68.0, 24.0, -20.0))
			_animated_props.append({ "node": r1, "kind": "spin", "base_y": r1.position.y, "phase": 0.0, "speed": 0.75 })
			_animated_props.append({ "node": r2, "kind": "spin", "base_y": r2.position.y, "phase": 1.2, "speed": -1.05 })
		return

	# Paired flanking props on left & right perimeters
	for side_i in range(2):
		var pos := left_p if side_i == 0 else right_p
		var side_sign := -1.0 if side_i == 0 else 1.0
		var nd := Node3D.new()
		nd.name = "CanonProp_%s_%d" % [prop_id, side_i]
		nd.position = pos
		props_root.add_child(nd)
		_spawned_prop_count += 1

		if prop_id == "inverted_kelp_trees":
			# Distortion World upside-down suspended kelp trees!
			nd.position.y = _boss_dais_y + 4.0 + float(idx % 2) * 0.45
			_add_cyl(nd, 0.34, 0.16, 2.3, 6, Vector3(0.0, -1.15, 0.0), mat_dark)
			var canopy := _add_box(nd, Vector3(1.65, 0.95, 1.65), Vector3(0.0, -2.35, 0.0), _make_pixel_mat("crystal_faceted_cyan", Color("#267A72"), Vector3.ONE, false, accent, 0.55), Vector3(0.0, 22.0 * side_sign, 0.0))
			_animated_props.append({ "node": nd, "kind": "float", "base_y": nd.position.y, "phase": float(idx) + side_sign, "speed": 1.4 })
			if canopy: pass
		elif prop_id in ["broken_marble_columns", "marble_columns", "obsidian_columns", "emerald_sky_pillars", "draconid_columns", "iron_pillars", "basalt_pillars", "crimson_pillars", "submerged_pillars", "waterfall_pillars", "sandstone_columns", "dragon_skull_columns", "frozen_throne_pillars"]:
			var col_mat := mat_dark if prop_id in ["obsidian_columns", "basalt_pillars"] else (_make_pixel_mat("iron_riveted_plate", Color("#768498"), Vector3(1.0, 2.0, 1.0), true) if prop_id == "iron_pillars" else mat_stone)
			var col_h := 3.6 if prop_id == "broken_marble_columns" else 4.8
			_add_box(nd, Vector3(1.15, 0.28, 1.15), Vector3(0.0, 0.14, 0.0), mat_bronze)
			_add_cyl(nd, 0.38, 0.48, col_h, 8, Vector3(0.0, col_h * 0.5, 0.0), col_mat, Vector3(0.0, 0.0, side_sign * (5.0 if prop_id == "broken_marble_columns" else 0.0)))
			_add_box(nd, Vector3(0.95, 0.18, 0.95), Vector3(0.0, col_h + 0.05, 0.0), mat_glow, Vector3.ZERO, false)
		elif prop_id in ["golden_light_pillars", "star_pillars"]:
			_add_cyl(nd, 0.48, 0.56, 0.34, 8, Vector3(0.0, 0.17, 0.0), mat_bronze)
			_add_cyl(nd, 0.28, 0.36, 5.4, 8, Vector3(0.0, 2.9, 0.0), _make_pixel_mat("crystal_faceted_amber", accent, Vector3.ONE, false, accent, 1.85, 0.80), Vector3.ZERO, false)
		elif prop_id == "floating_boulders":
			nd.position.y = _boss_dais_y + 1.85 + float(idx % 2) * 0.45
			_add_box(nd, Vector3(1.15, 1.05, 1.05), Vector3(0.0, 0.0, 0.0), _make_pixel_mat("boulder_magnetic_basalt", floor_tint.lightened(0.18), Vector3.ONE), Vector3(18.0 * side_sign, 26.0, -14.0 * side_sign))
			_add_glow_ring(nd, 0.82, 0.92, Vector3(0.0, -0.35, 0.0), accent)
			_animated_props.append({ "node": nd, "kind": "float", "base_y": nd.position.y, "phase": float(idx) * 1.4 + side_sign, "speed": 1.8 })
		elif prop_id in ["abandoned_lab_tubes"]:
			# Cerulean Cave / Mewtwo cracked containment cylinders!
			_add_cyl(nd, 0.68, 0.74, 0.32, 10, Vector3(0.0, 0.16, 0.0), mat_bronze)
			_add_cyl(nd, 0.52, 0.52, 2.8, 10, Vector3(0.0, 1.65, 0.0), _make_pixel_mat("crystal_faceted_cyan", accent.lerp(Color("#60FFCC"), 0.4), Vector3.ONE, false, accent, 1.1, 0.68), Vector3.ZERO, false)
			_add_cyl(nd, 0.68, 0.68, 0.28, 10, Vector3(0.0, 3.12, 0.0), mat_bronze)
		elif prop_id in ["amethyst_crystals", "psychic_crystals", "terastal_crystals", "tera_crystals", "frost_crystals", "ice_stalagmites", "crimson_crystals", "pink_diamond_spires", "emerald_hex_crystals", "hex_crystals", "oceanic_crystals", "glacial_spires", "volcanic_spires", "obsidian_spires", "storm_glass_shards", "coral_spires", "prism_towers", "prism_obelisks", "lake_crystals"]:
			_add_cyl(nd, 0.06, 0.54, 2.8, 6, Vector3(0.0, 1.4, 0.0), mat_glow, Vector3(6.0, 0.0, side_sign * -10.0))
			_add_cyl(nd, 0.05, 0.36, 1.9, 6, Vector3(side_sign * 0.48, 0.95, 0.35), mat_glow, Vector3(-8.0, 0.0, side_sign * 16.0))
		elif prop_id in ["magma_braziers", "magma_geysers", "victory_braziers", "golden_lanterns", "shadow_lanterns", "pure_spring_lanterns", "mist_braziers", "coastal_lanterns", "storm_braziers", "oni_mask_lanterns"]:
			_add_cyl(nd, 0.32, 0.44, 1.5, 8, Vector3(0.0, 0.75, 0.0), mat_bronze)
			var f_sp := Sprite3D.new()
			f_sp.name = "BrazierFlame"
			f_sp.set_meta("no_contact_shadow", true)
			f_sp.texture = Pixel3DMaterials.get_pixel_flame_tex(accent)
			f_sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			f_sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			f_sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			f_sp.shaded = false
			f_sp.pixel_size = 0.044
			f_sp.position = Vector3(0.0, 1.95, 0.0)
			nd.add_child(f_sp)
		elif prop_id in ["pagoda_eaves", "charred_pagoda_beams", "charred_beams", "wooden_forest_shrine", "wooden_shrine"]:
			_add_cyl(nd, 0.28, 0.34, 4.2, 8, Vector3(0.0, 2.1, 0.0), mat_bark)
			_add_box(nd, Vector3(2.8, 0.32, 1.6), Vector3(side_sign * -0.45, 4.15, 0.0), _make_pixel_mat("wood_plank_grain", Color("#8C2D28"), Vector3(1.5, 1.0, 1.0)), Vector3(0.0, 0.0, side_sign * 14.0))
			_add_box(nd, Vector3(2.9, 0.14, 0.30), Vector3(side_sign * -0.45, 4.34, 0.72), mat_bronze, Vector3(0.0, 0.0, side_sign * 14.0))
		elif prop_id in ["autumn_maple_leaves", "gracidea_blossoms", "cherry_petals", "ancient_fern_trees", "ancient_ferns", "glowing_moss", "dead_gnarled_trees", "dead_twisted_trees", "rainbow_crystal_tree", "crystal_tree", "origami_bamboo_groves"]:
			_add_cyl(nd, 0.22, 0.34, 2.6, 6, Vector3(0.0, 1.3, 0.0), mat_bark)
			var leaf_col := Color("#D84A24") if prop_id == "autumn_maple_leaves" else (Color("#FF88C8") if prop_id in ["cherry_petals", "gracidea_blossoms"] else accent.lerp(Color("#389648"), 0.55))
			_add_box(nd, Vector3(1.9, 1.35, 1.9), Vector3(0.0, 2.95, 0.0), _make_pixel_mat("crystal_faceted_amber", leaf_col, Vector3.ONE, false, leaf_col, 0.35), Vector3(0.0, 18.0 * side_sign, 0.0))
		elif prop_id in ["tesla_coils", "lightning_rods", "spark_pylons", "cable_tree_pylons", "storm_conduits", "chrono_gears", "time_gears", "galar_reactors", "crimson_lightning"]:
			_add_cyl(nd, 0.20, 0.42, 3.6, 8, Vector3(0.0, 1.8, 0.0), mat_bronze)
			var coil_r := _add_glow_ring(nd, 0.52, 0.68, Vector3(0.0, 3.2, 0.0), accent)
			_animated_props.append({ "node": coil_r, "kind": "spin", "base_y": coil_r.position.y, "phase": float(idx), "speed": 2.4 * side_sign })
		elif prop_id in ["storm_clouds", "wind_totems", "sky_obelisk", "starlight_obelisk", "sun_disk_obelisk", "lunar_archways"]:
			nd.position.y = 1.6 if prop_id == "storm_clouds" else 0.0
			if prop_id == "storm_clouds":
				_add_box(nd, Vector3(2.8, 0.85, 2.0), Vector3(0.0, 0.0, 0.0), _make_pixel_mat("pixel_clouds_band", floor_tint.lightened(0.28), Vector3(1.5, 1.0, 1.0)))
				_animated_props.append({ "node": nd, "kind": "float", "base_y": nd.position.y, "phase": side_sign * 1.4, "speed": 1.1 })
			else:
				_add_cyl(nd, 0.14, 0.52, 4.4, 4, Vector3(0.0, 2.2, 0.0), mat_stone)
				_add_glow_ring(nd, 0.62, 0.74, Vector3(0.0, 3.8, 0.0), accent, Vector3(90.0, 0.0, 0.0))
		else:
			# Monoliths, cairns, totems, stakes, pedestals, etc.
			_add_box(nd, Vector3(0.95, 3.4, 0.95), Vector3(0.0, 1.7, 0.0), mat_dark, Vector3(0.0, 14.0 * side_sign, side_sign * 4.0))
			_add_box(nd, Vector3(1.02, 0.24, 1.02), Vector3(0.0, 2.5, 0.0), mat_glow, Vector3(0.0, 14.0 * side_sign, side_sign * 4.0), false)


# ==============================================================================
# RETURN PORTAL, PLAYER ACTOR & HIDDEN GROUNDED BOSS ACTOR
# ==============================================================================

func _build_return_portal() -> void:
	return_portal_node = Node3D.new()
	return_portal_node.name = "CanonReturnPortal"
	return_portal_node.position = Vector3(0.0, 0.0, RETURN_PORTAL_Z)
	add_child(return_portal_node)
	var accent := _pal_color("accent_glow", Color("#63E2FF"))
	var ring := _add_glow_ring(return_portal_node, 0.78, 0.92, Vector3(0.0, 0.06, 0.0), accent)
	_animated_props.append({ "node": ring, "kind": "spin", "base_y": 0.06, "phase": 0.0, "speed": 1.1 })


func _spawn_player_actor() -> void:
	_player_pos = Vector3(0.0, 0.0, PLAYER_START_Z)
	player_actor = HD2DSpriteBillboard.new()
	player_actor.name = "DomainPlayerActor"
	var role_id := OverworldPlayer.resolve_active_player_role(false) if OverworldPlayer != null else "player_male"
	player_actor.set_character_role(role_id, 1.32)
	player_actor.set_facing_dir(Vector2.UP) # Facing North (-Z) toward the boss!
	player_actor.position = _player_pos
	add_child(player_actor)


func _load_boss_texture(species_id: String, shiny: bool) -> Dictionary:
	PortedDexLoader.ensure_loaded()
	var sp := species_id.strip_edges().to_lower()
	var tex: Texture2D = null
	var use_shiny_shader := false
	if shiny:
		tex = ShinyVisuals.load_dedicated_shiny_texture(sp)
		if tex == null:
			use_shiny_shader = true
	if tex == null:
		tex = PortedDexLoader.get_base_sprite(sp)
	if tex == null:
		tex = SpriteRegistry.get_battle_sprite(sp)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(sp)
	if tex == null:
		for candidate: String in [
			"res://assets/sprites/battlers/%s.png" % sp,
			"res://assets/sprites/infinite_fusion/base/%s.png" % sp,
			"res://assets/sprites/cutouts/%s.png" % sp,
			"res://assets/sprites/%s.png" % sp,
		]:
			if ResourceLoader.exists(candidate):
				tex = ResourceLoader.load(candidate) as Texture2D
				if tex != null:
					break
	return { "texture": tex, "use_shiny_shader": use_shiny_shader }


func _ensure_anchor_and_trigger() -> void:
	if not is_instance_valid(boss_anchor):
		boss_anchor = Marker3D.new()
		boss_anchor.name = "BossAnchor"
		boss_anchor.set_meta("_canon_owned", true)
		add_child(boss_anchor)
	if bool(boss_anchor.get_meta("_canon_owned", false)):
		boss_anchor.position = Vector3(0.0, _boss_dais_y, BOSS_DAIS_Z)

	if not is_instance_valid(entrance_trigger):
		entrance_trigger = Area3D.new()
		entrance_trigger.name = "SummitEntranceTrigger"
		entrance_trigger.set_meta("_canon_owned", true)
		entrance_trigger.position = Vector3(0.0, _compute_walkway_y(TRIGGER_FINAL_TILE_Z), TRIGGER_FINAL_TILE_Z)
		var cs := CollisionShape3D.new()
		cs.name = "TriggerShape"
		var bx := BoxShape3D.new()
		bx.size = Vector3(4.2, 2.4, 1.2)
		cs.shape = bx
		cs.position = Vector3(0.0, 1.0, 0.0)
		entrance_trigger.add_child(cs)
		add_child(entrance_trigger)
	if not entrance_trigger.body_entered.is_connected(_on_player_reached_summit):
		entrance_trigger.body_entered.connect(_on_player_reached_summit)


func _on_player_reached_summit(body: Node) -> void:
	if entrance_triggered:
		return
	if not (body.is_in_group("player") or body.name == "OverworldPlayer"):
		return
	trigger_canon_grand_entrance()


func _prepare_hidden_boss_actor() -> void:
	var anchor_pos := boss_anchor.position if is_instance_valid(boss_anchor) else Vector3(0.0, _boss_dais_y, BOSS_DAIS_Z)
	boss_root = Node3D.new()
	boss_root.name = "CanonBossActor_" + active_species_id
	boss_root.position = anchor_pos
	boss_root.visible = false
	add_child(boss_root)

	var res := _load_boss_texture(active_species_id, false)
	var tex := res["texture"] as Texture2D

	if not is_instance_valid(boss_sprite):
		boss_sprite = Sprite3D.new()
		boss_sprite.name = "BossSprite"
		boss_sprite.set_meta("_canon_owned", true)
		boss_root.add_child(boss_sprite)
		boss_sprite.position = Vector3.ZERO
	else:
		boss_sprite.visible = false
		boss_sprite.position = anchor_pos

	boss_sprite.texture = tex
	boss_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	boss_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	boss_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	boss_sprite.shaded = false
	var target_h := 2.45
	if tex != null:
		var max_d := maxf(float(tex.get_width()), float(tex.get_height()))
		boss_sprite.pixel_size = clampf(target_h / maxf(1.0, max_d), 0.016, 0.075)
	_boss_base_offset_y = PixelArtEnforcer.anchor_sprite_3d_to_floor(boss_sprite) if PixelArtEnforcer != null else 0.0
	if PixelArtEnforcer != null:
		PixelArtEnforcer.ground_sprite_3d(boss_sprite, 2.3)


# ==============================================================================
# PLAYER MOVEMENT, STEPPING-STONE MATERIALIZATION & EXIT PORTAL
# ==============================================================================

func _process(delta: float) -> void:
	_anim_t += delta
	for entry in _animated_props:
		var nd: Node3D = entry.get("node") as Node3D
		if not is_instance_valid(nd):
			continue
		var kind := str(entry.get("kind", "float"))
		var spd := float(entry.get("speed", 1.0))
		var ph := float(entry.get("phase", 0.0))
		if kind == "spin":
			nd.rotation.y += delta * spd
		else:
			nd.position.y = float(entry.get("base_y", 0.0)) + sin(_anim_t * spd + ph) * 0.16

	# Subtle grounded boss breathing bob via offset.y (never lifts ContactShadow off the stone!)
	if is_instance_valid(boss_root) and boss_root.visible and is_instance_valid(boss_sprite) and not input_locked:
		var bob_px := (sin(_anim_t * 2.6) * 0.06) / maxf(0.001, boss_sprite.pixel_size)
		boss_sprite.offset.y = _boss_base_offset_y + bob_px

	if input_locked or entrance_triggered or _return_triggered:
		return

	var move_2d := Vector2.ZERO
	if Input.is_action_pressed("move_up") or Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_2d.y -= 1.0
	if Input.is_action_pressed("move_down") or Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_2d.y += 1.0
	if Input.is_action_pressed("move_left") or Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		move_2d.x -= 1.0
	if Input.is_action_pressed("move_right") or Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_2d.x += 1.0

	var is_moving := move_2d.length_squared() > 0.01
	if is_moving:
		move_2d = move_2d.normalized()
		_player_pos.x = clampf(_player_pos.x + move_2d.x * PLAYER_WALK_SPEED * delta, -1.65, 1.65)
		_player_pos.z = clampf(_player_pos.z + move_2d.y * PLAYER_WALK_SPEED * delta, TRIGGER_FINAL_TILE_Z - 0.1, RETURN_PORTAL_Z + 0.2)
		_player_pos.y = _compute_walkway_y(_player_pos.z)
		if is_instance_valid(player_actor):
			player_actor.position = _player_pos
			player_actor.update_walk(move_2d, true, false, delta)
		_check_stepping_tile_materialization()
		_update_camera_follow(delta * 6.0)
		if _player_pos.z <= TRIGGER_FINAL_TILE_Z:
			trigger_canon_grand_entrance()
		elif _player_pos.z >= RETURN_PORTAL_Z:
			_trigger_return_portal()
	elif is_instance_valid(player_actor):
		player_actor.update_walk(Vector2.ZERO, false, false, delta)


func _compute_walkway_y(z_pos: float) -> float:
	if floor_layout == "glass_staircase":
		var u := clampf((5.2 - z_pos) / 7.2, 0.0, 1.0)
		return u * 0.92
	return 0.0


func _check_stepping_tile_materialization() -> void:
	for st in _stepping_tiles:
		if bool(st.get("materialized", false)):
			continue
		var tz := float(st.get("z", 0.0))
		if _player_pos.z - tz <= 3.6:
			st["materialized"] = true
			var nd := st.get("node") as Node3D
			var target_y := float(st.get("target_y", 0.0))
			if is_instance_valid(nd):
				nd.visible = true
				var tw := create_tween()
				tw.set_parallel(true)
				tw.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_property(nd, "position:y", target_y, 0.30)
				tw.tween_property(nd, "scale", Vector3.ONE, 0.30)
				if AudioManager != null:
					AudioManager.play_sfx("ui_cursor", 0.04, -6.0)


func _update_camera_follow(weight: float) -> void:
	if not is_instance_valid(camera):
		return
	var goal := Vector3(_player_pos.x * 0.35, _player_pos.y + _cam_base_offset.y, _player_pos.z + _cam_base_offset.z)
	camera.position = camera.position.lerp(goal, clampf(weight, 0.0, 1.0))
	camera.rotation_degrees = Vector3(_cam_pitch_deg, 0.0, 0.0)


func get_return_portal_state() -> Dictionary:
	if GameState != null and not GameState.pending_legendary_return_portal.is_empty():
		var rp := GameState.pending_legendary_return_portal.duplicate(true)
		var sp := str(rp.get("scene_path", ""))
		if not sp.is_empty() and ResourceLoader.exists(sp):
			return rp
	if GameState != null and not GameState.return_overworld_state.is_empty():
		var ro := GameState.return_overworld_state.duplicate(true)
		var sp2 := str(ro.get("scene_path", ""))
		if not sp2.is_empty() and ResourceLoader.exists(sp2):
			return ro
	return {
		"scene_path": return_scene_fallback,
		"position": Vector2.ZERO,
		"facing_dir": Vector2.DOWN,
		"spawn_id": "",
	}


func _trigger_return_portal() -> void:
	if _return_triggered:
		return
	_return_triggered = true
	input_locked = true
	var rp := get_return_portal_state()
	var target := str(rp.get("scene_path", return_scene_fallback))
	return_portal_triggered.emit(target)
	if launch_battle_on_complete and GameState != null and ResourceLoader.exists(target):
		GameState.pending_legendary_id = ""
		await GameState.transition_to_scene(target, str(rp.get("spawn_id", "")))


# ==============================================================================
# 4-BEAT CANON GRAND ENTRANCE (HUD HIDE -> VFX+CRY -> GROUNDED SHINY -> BATTLE)
# ==============================================================================

func trigger_canon_grand_entrance(options: Dictionary = {}) -> Dictionary:
	## Runs the complete 4-Beat Canon Grand Entrance sequence for the active legendary:
	##   Beat 1: Lock input, hide all overworld HUD CanvasLayers, frame the boss dais.
	##   Beat 2: Play species-specific `entrance_vfx` + pixel-snapped screen shake + cry SFX.
	##   Beat 3: Ground boss sprite (BILLBOARD_FIXED_Y + floor-locked ContactShadow) + roll_legendary_shiny().
	##   Beat 4: Show carved-bronze `cry_text` dialogue box and launch BattleArena (returning to prior portal after).
	if entrance_triggered:
		return last_battle_context
	entrance_triggered = true
	input_locked = true
	grand_entrance_started.emit(active_species_id)

	var fast_mode := bool(options.get("fast_mode", false))
	var auto_advance := float(options.get("auto_advance_sec", 0.08 if fast_mode else -1.0))
	var on_climax_capture: Callable = options.get("on_climax_capture", Callable()) as Callable
	var t_scale := 0.22 if fast_mode else 1.0

	# Ensure all stepping stones are materialized cleanly
	_player_pos.z = TRIGGER_FINAL_TILE_Z
	_player_pos.y = _compute_walkway_y(_player_pos.z)
	if is_instance_valid(player_actor):
		player_actor.position = _player_pos
		player_actor.set_facing_dir(Vector2.UP)
	_check_stepping_tile_materialization()

	# --- BEAT 1: HIDE ALL OVERWORLD HUD LAYERS & FRAME BOSS FOCAL POINT ---
	_hide_all_overworld_hud_layers()
	var focal_cam_pos := Vector3(0.0, _boss_dais_y + 3.6, BOSS_DAIS_Z + 8.6)
	var focal_cam_rot := Vector3(-15.0, 0.0, 0.0)
	if is_instance_valid(camera):
		var target_fov := maxf(camera.fov - 8.0, 28.0)
		var cam_tw := create_tween()
		cam_tw.set_parallel(true)
		cam_tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		cam_tw.tween_property(camera, "position", focal_cam_pos, 0.52 * t_scale)
		cam_tw.tween_property(camera, "rotation_degrees", focal_cam_rot, 0.52 * t_scale)
		cam_tw.tween_property(camera, "fov", target_fov, 0.58 * t_scale)
		await cam_tw.finished

	# --- BEAT 2: SPECIES-SPECIFIC ENTRANCE VFX + SCREEN SHAKE + CRY & ENCOUNTER SFX ---
	_play_boss_cry_and_encounter_sfx()
	await _play_canon_entrance_vfx(entrance_vfx_id, t_scale)
	await _camera_pixel_shake(0.32 * t_scale, 0.14)

	# --- BEAT 3: GROUND BOSS SPRITE + PER-VFX ARRIVAL + ROLL SHINY + SPARKLE CHIME ---
	if options.has("force_shiny"):
		is_boss_shiny = bool(options["force_shiny"])
	elif GameState != null and GameState.has_method("roll_legendary_shiny"):
		is_boss_shiny = GameState.roll_legendary_shiny(active_species_id, 2)
	else:
		is_boss_shiny = false

	if is_instance_valid(boss_sprite):
		var tex_res := _load_boss_texture(active_species_id, is_boss_shiny)
		var b_tex := tex_res["texture"] as Texture2D
		if b_tex != null:
			boss_sprite.texture = b_tex
		if is_boss_shiny and bool(tex_res["use_shiny_shader"]) and b_tex != null:
			boss_sprite.material_override = ShinyVisuals.make_shiny_material_3d(active_species_id, b_tex, false)
		else:
			boss_sprite.material_override = null
		_boss_base_offset_y = PixelArtEnforcer.anchor_sprite_3d_to_floor(boss_sprite) if PixelArtEnforcer != null else _boss_base_offset_y
		boss_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		if PixelArtEnforcer != null:
			PixelArtEnforcer.ground_sprite_3d(boss_sprite, 2.3)

	await _animate_boss_arrival(entrance_vfx_id, t_scale)

	if is_boss_shiny:
		_spawn_shiny_sparkle_ring(Vector3(0.0, _boss_dais_y + 1.25, BOSS_DAIS_Z + 0.25))
		if AudioManager != null:
			AudioManager.play_sfx("shiny_chime", 0.0, -1.5)
		if is_instance_valid(boss_accent_light):
			boss_accent_light.light_color = Color("#FFE870")
			boss_accent_light.light_energy = 3.1
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast("✦ A rare SHINY aura flares across the domain!", domain_name.to_upper(), Color("#FFE870"), 2.2)

	# --- BEAT 4: CARVED-BRONZE CRY DIALOGUE BOX & BATTLEARENA LAUNCH ---
	var disp_name := str(active_blueprint.get("display_name", active_species_id.capitalize())).to_upper()
	var subtitle := "%s%s" % [domain_name.to_upper(), " · ✦ SHINY" if is_boss_shiny else ""]
	await _show_cry_dialogue(disp_name, subtitle, cry_text, auto_advance, on_climax_capture.is_valid())
	if on_climax_capture.is_valid():
		await get_tree().process_frame
		await get_tree().process_frame
		await on_climax_capture.call()
	_close_cry_dialogue()

	# Snapshot the player's PREVIOUS overworld portal so BattleArena returns them there cleanly!
	var ret := get_return_portal_state()
	var ret_scene := str(ret.get("scene_path", return_scene_fallback))
	var ret_pos: Vector2 = ret.get("position", Vector2.ZERO) as Vector2
	var ret_facing: Vector2 = ret.get("facing_dir", Vector2.DOWN) as Vector2
	if GameState != null:
		GameState.snapshot_overworld_return_state(ret_scene, ret_pos, ret_facing)

	var resolved_hab := str(active_blueprint.get("battle_habitat", active_blueprint.get("arena_theme", "worldhearth_observatory")))
	var battle_audio := _resolve_battle_bgm_payload(resolved_hab, entrance_vfx_id)
	resolved_battle_bgm = str(battle_audio.get("cue", "battle_legendary"))
	var blueprint_battle_bgm := str(audio_config.get("battle_bgm", "")).strip_edges()
	last_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"is_static": true,
		"is_canon_domain_boss": true,
		"species_id": active_species_id,
		"level": boss_level,
		"is_shiny": is_boss_shiny,
		"domain_name": domain_name,
		"habitat": resolved_hab,
		"habitat_id": resolved_hab,
		"arena_theme": resolved_hab,
		"source": "canon_legendary_domain",
		"audio": audio_config.duplicate(true),
		"domain_bgm": resolved_domain_bgm,
		"battle_bgm": blueprint_battle_bgm if not blueprint_battle_bgm.is_empty() else resolved_battle_bgm,
		"battle_bgm_path": str(battle_audio.get("path", "")),
		"encounter_sfx": resolved_encounter_sfx,
		"bgm_cue": resolved_battle_bgm,
		"return_scene_path": ret_scene,
	}

	grand_entrance_completed.emit(active_species_id, last_battle_context.duplicate(true))

	var do_launch := launch_battle_on_complete and not bool(options.get("skip_battle_launch", false))
	var cur_scene := get_tree().current_scene if get_tree() != null else null
	if do_launch and cur_scene != null and cur_scene != self and cur_scene.has_method("start_battle"):
		if GameState != null:
			GameState.pending_legendary_id = ""
		cur_scene.call("start_battle", last_battle_context.duplicate(true))
	elif do_launch and GameState != null and ResourceLoader.exists(BATTLE_ARENA_SCENE_PATH):
		GameState.pending_legendary_id = ""
		GameState.pending_battle_context = last_battle_context.duplicate(true)
		await GameState.transition_to_scene(BATTLE_ARENA_SCENE_PATH, "")
	else:
		_restore_overworld_hud_layers()
		input_locked = false

	return last_battle_context.duplicate(true)


func _animate_boss_arrival(vfx: String, t_scale: float = 1.0) -> void:
	## Runs distinct per-entrance_vfx boss arrival trajectories while keeping ContactShadow
	## planted flat on the stone dais via Sprite3D.offset.y vertical choreography.
	if not is_instance_valid(boss_sprite):
		await get_tree().create_timer(0.4 * t_scale).timeout
		return

	var target := boss_anchor.position if is_instance_valid(boss_anchor) else Vector3(0.0, _boss_dais_y, BOSS_DAIS_Z)
	var carrier: Node3D = boss_root if (is_instance_valid(boss_root) and boss_sprite.get_parent() == boss_root) else boss_sprite
	if is_instance_valid(boss_root):
		boss_root.visible = true
	boss_sprite.visible = true
	boss_sprite.modulate.a = 1.0
	boss_sprite.scale = Vector3.ONE
	carrier.position = target
	boss_sprite.offset.y = _boss_base_offset_y

	var px := maxf(0.001, boss_sprite.pixel_size)
	var tw := create_tween()

	match vfx:
		"magma_breach", "tidal_breach":
			# Erupt upward from beneath the caldera/abyssal floor while shadow anchors the breach point
			boss_sprite.offset.y = _boss_base_offset_y - (3.5 / px)
			tw.tween_property(boss_sprite, "offset:y", _boss_base_offset_y, 0.90 * t_scale).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"emerald_dive", "thunder_strike":
			# Descend steeply from +5.5m above the summit directly onto the grounded dais
			boss_sprite.offset.y = _boss_base_offset_y + (5.5 / px)
			tw.tween_property(boss_sprite, "offset:y", _boss_base_offset_y, 0.55 * t_scale).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		"void_swoop", "space_tear":
			# Swoop forward out of the dimensional rift behind the dais while fading in from alpha 0 -> 1
			carrier.position = target + Vector3(0.0, 0.0, -5.0)
			boss_sprite.offset.y = _boss_base_offset_y + (1.5 / px)
			boss_sprite.modulate.a = 0.0
			tw.set_parallel(true)
			tw.tween_property(carrier, "position", target, 0.75 * t_scale).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(boss_sprite, "offset:y", _boss_base_offset_y, 0.75 * t_scale).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(boss_sprite, "modulate:a", 1.0, 0.45 * t_scale)
		_:
			# starfall_phase, plate_pillar, time_freeze, prism_drain, stone_awakening, glacier_shatter, psychic_levitate
			boss_sprite.scale = Vector3(0.1, 0.1, 0.1)
			tw.tween_property(boss_sprite, "scale", Vector3.ONE, 0.70 * t_scale).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	await tw.finished
	if is_instance_valid(carrier):
		carrier.position = target
	if is_instance_valid(boss_sprite):
		boss_sprite.offset.y = _boss_base_offset_y
		boss_sprite.modulate.a = 1.0
		boss_sprite.scale = Vector3.ONE


# ==============================================================================
# PER-DOMAIN AUDIO ROUTING (DROP-IN CUSTOM OVERRIDES + AUTHORED SHRINE FALLBACK)
# ==============================================================================

func _find_custom_audio_file(cue_or_file: String, search_dirs: Array[String]) -> String:
	var clean := cue_or_file.strip_edges()
	if clean.is_empty():
		return ""
	if clean.begins_with("res://") or clean.begins_with("user://"):
		if ResourceLoader.exists(clean) or FileAccess.file_exists(ProjectSettings.globalize_path(clean)):
			return clean
		return ""
	for base_dir: String in search_dirs:
		var sub := base_dir.replace("res://assets/audio/", "").replace("res://assets/audio", "").trim_prefix("/").trim_suffix("/")
		var hit: String = OfficialAudioLoaderScript.resolve_stream_path(sub, clean)
		if not hit.is_empty():
			return hit
	return ""


func _resolve_fallback_domain_bgm(habitat_id: String, vfx_id: String) -> Dictionary:
	match habitat_id:
		"volcanic_caldera":
			return { "bgm": "bgm_shrine_volcanic", "amb": "amb_magma_cavern" }
		"drakeperch_spire":
			return { "bgm": "bgm_shrine_sky_pillar", "amb": "amb_summit_wind" }
		"glacial_ridge":
			return { "bgm": "bgm_shrine_glacial", "amb": "amb_ice_chasm" }
		"coastal_lagoon", "sunken_reef":
			return { "bgm": "bgm_shrine_abyssal", "amb": "amb_abyssal_cave" }
		_:
			if vfx_id in ["magma_breach"]:
				return { "bgm": "bgm_shrine_volcanic", "amb": "amb_magma_cavern" }
			if vfx_id in ["emerald_dive"]:
				return { "bgm": "bgm_shrine_sky_pillar", "amb": "amb_summit_wind" }
			if vfx_id in ["glacier_shatter"]:
				return { "bgm": "bgm_shrine_glacial", "amb": "amb_ice_chasm" }
			if vfx_id in ["tidal_breach"]:
				return { "bgm": "bgm_shrine_abyssal", "amb": "amb_abyssal_cave" }
			return { "bgm": "bgm_shrine_ancient_ruin", "amb": "amb_ancient_ruin" }


func _resolve_fallback_battle_bgm(habitat_id: String, vfx_id: String) -> String:
	match vfx_id:
		"magma_breach":
			return "bgm_battle_legendary_primal"
		"emerald_dive":
			return "bgm_battle_legendary_sky"
		"glacier_shatter":
			return "bgm_battle_legendary_ice"
		"tidal_breach":
			return "bgm_battle_legendary_abyssal"
		"time_freeze", "space_tear", "void_swoop", "plate_pillar":
			return "bgm_battle_legendary_temporal"
		"psychic_levitate", "starfall_phase", "prism_drain":
			return "bgm_battle_legendary_psychic"
	match habitat_id:
		"volcanic_caldera":
			return "bgm_battle_legendary_primal"
		"drakeperch_spire":
			return "bgm_battle_legendary_sky"
		"glacial_ridge":
			return "bgm_battle_legendary_ice"
		"coastal_lagoon", "sunken_reef":
			return "bgm_battle_legendary_abyssal"
		"worldhearth_observatory":
			return "bgm_battle_legendary_psychic"
		_:
			return "battle_legendary"


func _resolve_fallback_encounter_sfx(vfx_id: String) -> String:
	match vfx_id:
		"magma_breach", "tidal_breach", "stone_awakening":
			return "primal_awaken"
		"emerald_dive", "thunder_strike", "glacier_shatter":
			return "beam_clash"
		"void_swoop", "space_tear", "time_freeze", "prism_drain":
			return "glitch"
		"psychic_levitate", "starfall_phase":
			return "sonic_ring"
		_:
			return "sfx_shrine_awaken"


func _resolve_battle_bgm_payload(habitat_id: String, vfx_id: String) -> Dictionary:
	var req_battle := str(audio_config.get("battle_bgm", "legendary_battle_default")).strip_edges().to_lower()
	var fallback_cue := _resolve_fallback_battle_bgm(habitat_id, vfx_id)
	var custom_path := _find_custom_audio_file(req_battle, [
		"res://assets/audio/legendaries",
		"res://assets/audio/bgm",
	])
	if not custom_path.is_empty():
		return { "cue": req_battle, "path": custom_path }
	if AudioManager != null and AudioManager.has_method("_has_registered_bgm_cue") and AudioManager._has_registered_bgm_cue(req_battle):
		return { "cue": req_battle, "path": "" }
	return { "cue": fallback_cue, "path": "" }


func _play_domain_audio() -> void:
	if AudioManager == null:
		return
	var hab := str(active_blueprint.get("battle_habitat", active_blueprint.get("arena_theme", "worldhearth_observatory")))
	var fb := _resolve_fallback_domain_bgm(hab, entrance_vfx_id)
	var req_domain := str(audio_config.get("domain_bgm", "legendary_domain_default")).strip_edges().to_lower()
	var domain_bgm: AudioStream = OfficialAudioLoaderScript.load_stream("bgm", req_domain)
	if domain_bgm == null:
		domain_bgm = OfficialAudioLoaderScript.load_stream("legendaries", req_domain)
	if domain_bgm != null and AudioManager.has_method("play_bgm"):
		resolved_domain_bgm = req_domain
		AudioManager.play_bgm(domain_bgm, true)
	elif AudioManager.has_method("_has_registered_bgm_cue") and AudioManager._has_registered_bgm_cue(req_domain):
		resolved_domain_bgm = req_domain
		AudioManager.play_bgm(req_domain, 0.45, false)
	else:
		resolved_domain_bgm = str(fb["bgm"])
		AudioManager.play_bgm(resolved_domain_bgm, 0.45, false)
	var amb_cue := str(fb.get("amb", ""))
	if not amb_cue.is_empty() and AudioManager.has_method("play_ambient_loop"):
		AudioManager.play_ambient_loop(amb_cue, 0.55)


func _play_boss_cry_and_encounter_sfx() -> void:
	if AudioManager == null:
		return
	# 1. Play entrance show-of-power SFX via OfficialAudioLoader (with authored SFX fallback)
	var req_sfx := str(audio_config.get("encounter_sfx", "vfx_" + entrance_vfx_id)).strip_edges().to_lower()
	var vfx_sfx: AudioStream = OfficialAudioLoaderScript.load_stream("sfx", req_sfx)
	if vfx_sfx == null:
		vfx_sfx = OfficialAudioLoaderScript.load_stream("legendaries", req_sfx)
	if vfx_sfx != null and AudioManager.has_method("play_sfx"):
		resolved_encounter_sfx = req_sfx
		AudioManager.play_sfx(vfx_sfx, 0.0, -1.0, "SFX_WORLD")
	else:
		resolved_encounter_sfx = _resolve_fallback_encounter_sfx(entrance_vfx_id)
		AudioManager.play_sfx(resolved_encounter_sfx, 0.0, -1.0)

	# 2. Play official Pokémon cry via OfficialAudioLoader (local -> AudioManager -> async Showdown cache)
	var cry_name := str(audio_config.get("cry_file", "")).strip_edges()
	if cry_name.is_empty():
		cry_name = active_species_id
	var cry_stream: AudioStream = OfficialAudioLoaderScript.load_stream("cries", cry_name)
	if cry_stream != null and AudioManager.has_method("play_sfx"):
		AudioManager.play_sfx(cry_stream, 0.0, -1.5, "SFX_CRY")
	else:
		AudioManager.play_cry(active_species_id, 1.0)
		OfficialAudioLoaderScript.fetch_cry_async(self, cry_name, func(fetched: AudioStream) -> void:
			if fetched != null and is_inside_tree() and AudioManager != null and AudioManager.has_method("play_sfx"):
				AudioManager.play_sfx(fetched, 0.0, -1.5, "SFX_CRY")
		)


# ==============================================================================
# SPECIES-SPECIFIC 3D ENTRANCE VFX ENGINE
# ==============================================================================

func _get_spark_tex() -> ImageTexture:
	if _pixel_spark_tex != null:
		return _pixel_spark_tex
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for pt in [[3, 0], [3, 1], [3, 2], [3, 3], [3, 4], [3, 5], [3, 6], [0, 3], [1, 3], [2, 3], [4, 3], [5, 3], [6, 3], [2, 2], [4, 2], [2, 4], [4, 4]]:
		img.set_pixel(int(pt[0]), int(pt[1]), Color.WHITE)
	_pixel_spark_tex = ImageTexture.create_from_image(img)
	return _pixel_spark_tex


func _play_canon_entrance_vfx(vfx_id: String, t_scale: float) -> void:
	var accent := _pal_color("accent_glow", Color("#FFBE3B"))
	var dais_center := Vector3(0.0, _boss_dais_y, BOSS_DAIS_Z)

	# 1. Primary focal 3D pillar / portal / cyclone geometry tailored to entrance_vfx
	var primary_col := accent
	var ring_rot := Vector3.ZERO
	var pillar_h := 8.5
	match vfx_id:
		"void_swoop", "shadow_eclipse", "ultra_wormhole":
			primary_col = accent.lerp(Color("#9D30FF"), 0.35)
			ring_rot = Vector3(82.0, 0.0, 12.0)
		"emerald_dive", "dragon_meteor":
			primary_col = accent.lerp(Color("#4EFF98"), 0.35)
			pillar_h = 11.0
		"plate_pillar", "rainbow_descent", "solar_flare":
			primary_col = Color("#FFF0A6")
			pillar_h = 12.0
		"psychic_levitate", "prism_drain", "lunar_eclipse":
			primary_col = accent.lerp(Color("#E680FF"), 0.35)
			ring_rot = Vector3(12.0, 0.0, 0.0)
		"magma_breach", "amber_eruption", "ancient_roar":
			primary_col = Color("#FF6A22")
		"tidal_breach", "abyssal_maelstrom", "glacial_shatter", "glacier_shatter":
			primary_col = Color("#64ECFF")
		"time_freeze", "space_tear", "storm_strike", "thunder_strike", "starfall_phase":
			primary_col = accent
			ring_rot = Vector3(68.0, 24.0, 0.0)

	var pillar := _add_cyl(vfx_root, 0.25, 1.85, pillar_h, 12, dais_center + Vector3(0.0, pillar_h * 0.5, 0.0), _make_pixel_mat("crystal_faceted_amber", primary_col, Vector3.ONE, false, primary_col, 2.6, 0.72), Vector3.ZERO, false)
	var shock_ring := _add_glow_ring(vfx_root, 0.85, 1.05, dais_center + Vector3(0.0, 0.55, 0.0), primary_col, ring_rot)

	# 2. Pixel spark burst radiating from the dais
	for si in range(12):
		var ang := (float(si) / 12.0) * TAU
		var sp := Sprite3D.new()
		sp.name = "VFXSpark"
		sp.set_meta("no_contact_shadow", true)
		sp.texture = _get_spark_tex()
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.pixel_size = 0.065
		sp.modulate = primary_col if (si % 2 == 0) else Color("#FFF8DC")
		sp.position = dais_center + Vector3(0.0, 1.0, 0.2)
		vfx_root.add_child(sp)
		var out_v := Vector3(cos(ang) * 2.8, 0.8 + absf(sin(ang)) * 1.9, sin(ang) * 1.6)
		var stw := create_tween()
		stw.set_parallel(true)
		stw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		stw.tween_property(sp, "position", dais_center + out_v, 0.45 * t_scale)
		stw.tween_property(sp, "modulate:a", 0.0, 0.48 * t_scale)
		stw.chain().tween_callback(sp.queue_free)

	var vtw := create_tween()
	vtw.set_parallel(true)
	vtw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	vtw.tween_property(shock_ring, "scale", Vector3(3.4, 3.4, 3.4), 0.44 * t_scale)
	vtw.tween_property(pillar, "scale", Vector3(0.08, 1.15, 0.08), 0.46 * t_scale)
	await vtw.finished
	if is_instance_valid(pillar):
		pillar.queue_free()
	if is_instance_valid(shock_ring):
		shock_ring.queue_free()


func _spawn_shiny_sparkle_ring(center: Vector3) -> void:
	for i in range(10):
		var ang := (float(i) / 10.0) * TAU
		var sp := Sprite3D.new()
		sp.name = "ShinyStarSpark"
		sp.set_meta("no_contact_shadow", true)
		sp.texture = _get_spark_tex()
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.pixel_size = 0.072 if (i % 2 == 0) else 0.052
		sp.modulate = Color("#FFE658") if (i % 2 == 0) else Color("#78F2FF")
		sp.position = center + Vector3(cos(ang) * 1.35, sin(ang) * 0.95, 0.25)
		vfx_root.add_child(sp)


func _camera_pixel_shake(duration: float, amp: float) -> void:
	if not is_instance_valid(camera):
		return
	var orig := camera.position
	var elapsed := 0.0
	var dur := maxf(0.06, duration)
	while elapsed < dur and is_instance_valid(camera):
		elapsed += maxf(0.01, get_process_delta_time())
		var decay := 1.0 - clampf(elapsed / dur, 0.0, 1.0)
		camera.position = orig + Vector3(sin(elapsed * 82.0) * amp * decay, cos(elapsed * 96.0) * amp * 0.65 * decay, 0.0)
		await get_tree().process_frame
	if is_instance_valid(camera):
		camera.position = orig


# ==============================================================================
# HUD HIDING & CARVED-BRONZE 9-SLICE DOMAIN BANNER / CRY DIALOGUE
# ==============================================================================

func _set_overworld_hud_visible(vis: bool) -> void:
	if not vis:
		_hide_all_overworld_hud_layers()
	else:
		_restore_overworld_hud_layers()


func _hide_all_overworld_hud_layers() -> void:
	_hidden_hud_layers.clear()
	_hidden_hud_controls.clear()
	if get_tree() == null:
		return
	if HUDToastManager != null:
		if HUDToastManager.has_method("dismiss_zone_banner"):
			HUDToastManager.dismiss_zone_banner()
		if is_instance_valid(HUDToastManager._toast_panel):
			HUDToastManager._toast_panel.visible = false
	for node in get_tree().get_nodes_in_group("overworld_hud"):
		if node is CanvasLayer:
			var gcl := node as CanvasLayer
			if gcl.visible and gcl != _dialogue_layer:
				gcl.visible = false
				_hidden_hud_layers.append(gcl)
		elif node is Control:
			var gc := node as Control
			if gc.visible:
				gc.visible = false
				_hidden_hud_controls.append(gc)
	_collect_and_hide_hud_layers(get_tree().root)


func _collect_and_hide_hud_layers(node: Node) -> void:
	if node is CanvasLayer:
		var cl := node as CanvasLayer
		# Preserve our Gen5PixelOutlineLayer (layer < 0) and active dialogue/transition layers (>= 80)
		if cl.layer >= 0 and cl.layer < 80 and cl.visible and cl != _dialogue_layer:
			cl.visible = false
			if not _hidden_hud_layers.has(cl):
				_hidden_hud_layers.append(cl)
	for ch in node.get_children():
		_collect_and_hide_hud_layers(ch)


func _restore_overworld_hud_layers() -> void:
	for cl in _hidden_hud_layers:
		if is_instance_valid(cl):
			cl.visible = true
	_hidden_hud_layers.clear()
	for gc in _hidden_hud_controls:
		if is_instance_valid(gc):
			gc.visible = true
	_hidden_hud_controls.clear()


func _build_domain_hud_banner() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "CanonDomainHUDLayer"
	_hud_layer.layer = 60
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud_layer.add_child(root)

	var card := PanelContainer.new()
	card.position = Vector2(8.0, 8.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	card.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 9.0, 6.0, 9.0, 6.0))
	root.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	card.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = domain_name.to_upper()
	t_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	t_lbl.add_theme_font_size_override("font_size", 8)
	t_lbl.add_theme_color_override("font_color", Color("#FFF0B8"))
	vb.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = "CANON DOMAIN · %s" % str(active_blueprint.get("display_name", active_species_id.capitalize())).to_upper()
	s_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	s_lbl.add_theme_font_size_override("font_size", 6)
	s_lbl.add_theme_color_override("font_color", _pal_color("accent_glow", Color("#FFBE3B")).lightened(0.22))
	vb.add_child(s_lbl)


func _unhandled_input(event: InputEvent) -> void:
	if not _dlg_open:
		return
	var pressed := false
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			pressed = true
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			pressed = true
	if pressed:
		_dlg_confirmed = true
		if get_viewport() != null:
			get_viewport().set_input_as_handled()


func _show_cry_dialogue(speaker: String, subtitle: String, text: String, auto_advance_sec: float = -1.0, instant_hold: bool = false) -> void:
	_close_cry_dialogue()
	_dialogue_layer = CanvasLayer.new()
	_dialogue_layer.name = "CanonDomainCryDialogue"
	_dialogue_layer.layer = 84
	add_child(_dialogue_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dialogue_layer.add_child(root)

	var box := PanelContainer.new()
	box.position = Vector2(10.0, 178.0)
	box.size = Vector2(364.0, 54.0)
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 7.0, 10.0, 7.0))
	root.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	box.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)

	var spk_lbl := Label.new()
	spk_lbl.text = speaker
	spk_lbl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	spk_lbl.add_theme_font_size_override("font_size", 8)
	spk_lbl.add_theme_color_override("font_color", Color("#FFE278"))
	hdr.add_child(spk_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "· " + subtitle
	sub_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	sub_lbl.add_theme_font_size_override("font_size", 6)
	sub_lbl.add_theme_color_override("font_color", _pal_color("accent_glow", Color("#63E2FF")).lightened(0.28))
	hdr.add_child(sub_lbl)

	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	body.add_theme_font_size_override("font_size", 6)
	body.add_theme_color_override("font_color", Color("#F5EFE0"))
	vb.add_child(body)

	_dlg_open = true
	_dlg_confirmed = false
	if instant_hold:
		return

	var elapsed := 0.0
	while _dlg_open and not _dlg_confirmed:
		elapsed += maxf(0.01, get_process_delta_time())
		if auto_advance_sec > 0.0 and elapsed >= auto_advance_sec:
			break
		await get_tree().process_frame


func _close_cry_dialogue() -> void:
	_dlg_open = false
	_dlg_confirmed = false
	if is_instance_valid(_dialogue_layer):
		_dialogue_layer.queue_free()
		_dialogue_layer = null
