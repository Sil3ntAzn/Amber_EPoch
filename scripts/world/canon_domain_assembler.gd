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
const HD2DDialogueBoxScript := preload("res://ui/dialogue_box.gd")
const DOMAINS_JSON_PATH: String = "res://data/legendary_canon_domains.json"
const BATTLE_ARENA_SCENE_PATH: String = "res://scenes/arena_battle.tscn"
const DEFAULT_RETURN_SCENE_PATH: String = "res://scenes/overworld/basalt_haven.tscn"
const HD2D_DOMAIN_ART_DIR: String = "res://assets/tiles/legendary_domains"

const FLAGSHIP_BIOME_SPECIES: PackedStringArray = [
	"rayquaza", "giratina", "arceus", "mewtwo",
	"groudon", "kyogre", "dialga", "palkia",
	"lugia", "ho_oh", "articuno", "zapdos", "moltres",
	"reshiram", "zekrom", "kyurem",
	"regirock", "regice", "registeel", "regigigas",
	"deoxys", "darkrai", "rotom",
	"suicune", "celebi", "latias", "latios", "heatran",
	"uxie", "mesprit", "azelf", "cresselia", "shaymin",
	"cobalion", "terrakion", "virizion", "landorus",
	"victini", "volcarona",
	"xerneas", "yveltal", "zygarde", "diancie",
	"solgaleo", "lunala", "necrozma",
	"tapu_koko", "tapu_lele", "tapu_bulu", "tapu_fini",
	"zacian", "zamazenta", "eternatus",
	"calyrex", "glastrier", "spectrier",
	"regieleki", "regidrago", "enamorus",
	"koraidon", "miraidon",
	"wo_chien", "chien_pao", "ting_lu", "chi_yu",
	"ogerpon", "terapagos",
	# Wave 4 — Completionist Roster (40 Trios, Regional Birds, Mythicals, Ultra Beasts & Gen 8-9 DLC)
	"raikou", "entei", "tornadus", "thundurus",
	"articuno_galar", "zapdos_galar", "moltres_galar",
	"mew", "manaphy", "keldeo", "genesect", "jirachi",
	"meloetta", "hoopa", "volcanion", "marshadow", "zeraora",
	"nihilego", "buzzwole", "pheromosa", "xurkitree", "celesteela",
	"kartana", "guzzlord", "stakataka", "blacephalon", "poipole", "naganadel",
	"kubfu", "urshifu", "okidogi", "munkidori", "fezandipiti", "pecharunt",
	"walking_wake", "iron_leaves", "gouging_fire", "raging_bolt", "iron_boulder", "iron_crown",
	# Wave 5 — Final Completionist Wrap-Up (9 Remaining Species)
	"type_null", "silvally", "magearna", "meltan", "melmetal", "zarude", "phione", "cosmog", "cosmoem",
	# Wave 6 — 12 Elemental Regi Titans (Completing All 18 Pokemon Types)
	"regipyre", "regitide", "regiflora", "regibrawl", "regivenom", "regiterra",
	"regigale", "regipsyche", "regichitin", "regiwraith", "regiumbra", "regifae",
]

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
var boss_dex_id: int = 0
var is_boss_shiny: bool = false
var last_battle_context: Dictionary = {}
var last_played_cry_dex_id: int = 0
var last_played_cry_source: String = ""

# Assembled 3D scene hierarchy
var sun_light: DirectionalLight3D = null
var boss_accent_light: OmniLight3D = null
var _lightning_flash_light: OmniLight3D = null
var _backdrop_mesh: MeshInstance3D = null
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
var _boss_hover_lift_m: float = 0.0
var _boss_dais_y: float = 0.28
var _spawned_prop_count: int = 0
var _lightning_timer: float = 0.0

# Runtime interaction & cutscene state
var input_locked: bool = false
var entrance_triggered: bool = false
var _player_pos: Vector3 = Vector3(0.0, 0.0, PLAYER_START_Z)
var _cam_base_offset: Vector3 = Vector3(0.0, 5.6, 7.8)
var _cam_pitch_deg: float = -25.0
var _anim_t: float = 0.0
var _return_triggered: bool = false

# UI CanvasLayers (hidden strictly during the 4-Beat Grand Entrance)
var _hud_layer: CanvasLayer = null
var _dialogue_layer: CanvasLayer = null
var _hd2d_dialogue_box: HD2DDialogueBox = null
var _shiny_banner_layer: CanvasLayer = null
var _dlg_confirmed: bool = false
var _dlg_open: bool = false
var _hidden_hud_layers: Array[CanvasLayer] = []
var _hidden_hud_controls: Array[Control] = []
var _pixel_spark_tex: ImageTexture = null
var _diamond_mote_tex: ImageTexture = null
var _necrozma_prism_beams: Array[Sprite3D] = []
var _necrozma_ultra_burst_active: bool = false


func _is_ultra_necrozma_boss_pending() -> bool:
	return active_species_id == "necrozma" and (GameState == null or not bool(GameState.get_flag("ultra_necrozma_defeated", false)))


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


const CANON_SPECIES_ALIASES: Dictionary = {
	"galarian_articuno": "articuno_galar",
	"galarian_zapdos": "zapdos_galar",
	"galarian_moltres": "moltres_galar",
	"apex_shadow_ho_oh": "shadow_ho_oh",
	"meloetta_a": "meloetta",
	"u_necrozma": "necrozma_ultra",
}


static func resolve_canonical_species_id(species_id: String) -> String:
	var key := species_id.strip_edges().to_lower()
	if CANON_SPECIES_ALIASES.has(key):
		return str(CANON_SPECIES_ALIASES[key])
	return key


static func get_blueprint(species_id: String) -> Dictionary:
	var all_bp := load_all_domain_blueprints()
	var key := resolve_canonical_species_id(species_id)
	if all_bp.has(key):
		return (all_bp[key] as Dictionary).duplicate(true)
	var raw := species_id.strip_edges().to_lower()
	if all_bp.has(raw):
		return (all_bp[raw] as Dictionary).duplicate(true)
	return {}


func is_active_species_already_caught() -> bool:
	if GameState == null or active_species_id.is_empty():
		return false
	if _is_ultra_necrozma_boss_pending():
		return false
	return GameState.is_species_caught(active_species_id)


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
	if _is_ultra_necrozma_boss_pending():
		QuestManager.start_quest(QuestManager.SPIRE)


func _exit_tree() -> void:
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	_close_cry_dialogue()
	if is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
		_hud_layer = null


func assemble_domain(species_id: String) -> Dictionary:
	## Clears any previous domain geometry and dynamically assembles the complete canon pocket
	## dimension for `species_id` from res://data/legendary_canon_domains.json.
	_clear_domain_nodes()

	active_species_id = resolve_canonical_species_id(species_id)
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
	boss_dex_id = int(active_blueprint.get("national_dex_id", 0))
	if boss_dex_id <= 0 and AudioManager != null and AudioManager.has_method("get_dex_id_for_cry"):
		boss_dex_id = int(AudioManager.call("get_dex_id_for_cry", active_species_id))
	entrance_triggered = false
	_return_triggered = false
	input_locked = false
	_lightning_timer = 1.6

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
	_build_hd2d_panoramic_backdrop()
	_ensure_anchor_and_trigger()
	_build_prop_kit(prop_kit)
	_build_return_portal()
	_spawn_player_actor()
	_prepare_hidden_boss_actor()
	_build_domain_hud_banner()

	if PixelArtEnforcer != null:
		# Soft pixel-snap pass locked below all UI layers so handcrafted 16-bit HD-2D art stays luminous
		PixelArtEnforcer.attach_gen5_pixel_outline_pass(self, Vector2(384.0, 240.0), 0.34, 0.08, -1)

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
	_necrozma_prism_beams.clear()
	_necrozma_ultra_burst_active = false
	_spawned_prop_count = 0
	for nd in [geometry_root, props_root, vfx_root, sun_light, boss_accent_light, _lightning_flash_light, _backdrop_mesh, ambient_particles, player_actor, boss_root, return_portal_node]:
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
	_lightning_flash_light = null
	_backdrop_mesh = null
	ambient_particles = null
	player_actor = null
	boss_root = null
	return_portal_node = null
	_close_cry_dialogue()
	_close_shiny_banner()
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
	if _is_ultra_necrozma_boss_pending():
		# Phase 1 (Before Ultra Necrozma Defeat) — Light-drained darkened alien spire until Ultra Burst shatters the sky!
		env.ambient_light_color = Color("#1A1E38")
		env.ambient_light_energy = 0.44
	elif active_species_id == "necrozma":
		# Post-Defeat Stabilized Megalo Tower Summit — serene golden-cool light for catchable base Necrozma!
		env.ambient_light_color = Color("#D8E6FF")
		env.ambient_light_energy = 0.96
	else:
		env.ambient_light_color = sky_bot.lerp(Color.WHITE, 0.25)
		env.ambient_light_energy = 0.92
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.00 if active_species_id == "arceus" else 1.04
	env.glow_enabled = true
	env.glow_intensity = 0.28 if active_species_id == "arceus" else 0.36
	env.glow_hdr_threshold = 1.08
	env.glow_bloom = 0.05
	env.fog_enabled = true
	env.fog_light_color = sky_bot.lerp(accent, 0.12)
	env.fog_density = 0.008 if active_species_id == "arceus" else 0.013
	world_env.environment = env

	var cap := CameraAttributesPractical.new()
	cap.dof_blur_far_enabled = false
	cap.dof_blur_near_enabled = false
	cap.dof_blur_amount = 0.0
	world_env.camera_attributes = cap

	sun_light = DirectionalLight3D.new()
	sun_light.name = "CanonDomainSun"
	if _is_ultra_necrozma_boss_pending():
		sun_light.light_color = Color("#7484C0")
		sun_light.light_energy = 0.52
	elif active_species_id == "necrozma":
		sun_light.light_color = Color("#FFF4D8")
		sun_light.light_energy = 1.42
	else:
		sun_light.light_color = accent.lerp(Color("#FFF2D8"), 0.70)
		sun_light.light_energy = 1.38
	sun_light.rotation_degrees = Vector3(-42.0, -24.0, 0.0)
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 0.0
	add_child(sun_light)

	boss_accent_light = OmniLight3D.new()
	boss_accent_light.name = "BossDaisAccentLight"
	boss_accent_light.position = Vector3(0.0, 2.2, BOSS_DAIS_Z + 0.6)
	if _is_ultra_necrozma_boss_pending():
		boss_accent_light.light_color = Color("#6C7CC8")
		boss_accent_light.light_energy = 1.15
	elif active_species_id == "necrozma":
		boss_accent_light.light_color = Color("#88E8FF")
		boss_accent_light.light_energy = 2.2
	else:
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

	# Ambient pixel particles tinted to the legendary's accent_glow (confined around the altar so none hit the lens)
	ambient_particles = GPUParticles3D.new()
	ambient_particles.name = "CanonAmbientParticles"
	ambient_particles.position = Vector3(0.0, 2.1, BOSS_DAIS_Z + 0.8)
	ambient_particles.amount = 44
	ambient_particles.lifetime = 3.6
	ambient_particles.preprocess = 1.8
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(6.2, 2.8, 3.4)
	if active_species_id == "kyogre":
		pm.gravity = Vector3(0.25, -2.85, 0.0)
	elif active_species_id in ["articuno", "kyurem", "regice", "regigigas", "calyrex", "glastrier", "chien_pao"]:
		pm.gravity = Vector3(0.45, -0.78, 0.0)
	elif active_species_id in ["ho_oh", "shaymin", "virizion", "landorus", "suicune", "xerneas", "tapu_lele", "tapu_fini", "zacian", "zamazenta", "enamorus", "ogerpon", "wo_chien"]:
		pm.gravity = Vector3(0.35, -0.52, 0.0)
	elif active_species_id in ["groudon", "moltres", "reshiram", "heatran", "victini", "volcarona", "yveltal", "eternatus", "chi_yu", "koraidon"]:
		pm.gravity = Vector3(0.0, 0.88, 0.0)
	else:
		pm.gravity = Vector3(0.0, 0.42 if floor_layout != "pagoda_roof" else -0.45, 0.0)
	pm.initial_velocity_min = 0.14
	pm.initial_velocity_max = 0.50
	ambient_particles.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.09, 0.09)
	if _diamond_mote_tex == null:
		var m_img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
		m_img.fill(Color(0, 0, 0, 0))
		for p: Vector2i in [
			Vector2i(2, 0), Vector2i(2, 4), Vector2i(0, 2), Vector2i(4, 2),
			Vector2i(2, 1), Vector2i(2, 3), Vector2i(1, 2), Vector2i(3, 2),
			Vector2i(2, 2),
		]:
			var a := 1.0 if p == Vector2i(2, 2) else (0.78 if (absi(p.x - 2) + absi(p.y - 2) == 1) else 0.42)
			m_img.set_pixelv(p, Color(1.0, 1.0, 1.0, a))
		_diamond_mote_tex = ImageTexture.create_from_image(m_img)
	var emat := StandardMaterial3D.new()
	emat.albedo_texture = _diamond_mote_tex
	emat.albedo_color = accent.lightened(0.28)
	emat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	emat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	emat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	emat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	emat.billboard_keep_scale = true
	emat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	emat.disable_fog = true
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
	var mid_r := (inner_r + outer_r) * 0.5
	var half_w := minf((outer_r - inner_r) * 0.32, 0.032)
	tm.inner_radius = maxf(0.05, mid_r - half_w)
	tm.outer_radius = mid_r + half_w
	tm.rings = 40
	tm.ring_segments = 10
	tr.mesh = tm
	tr.position = pos
	tr.rotation_degrees = rot_deg
	var gm := StandardMaterial3D.new()
	var c := glow_col.lightened(0.18)
	gm.albedo_color = Color(c.r, c.g, c.b, 0.44)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.emission_enabled = true
	gm.emission = glow_col
	gm.emission_energy_multiplier = 1.05
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tr.material_override = gm
	tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tr)
	return tr


func _load_domain_tex(filename: String) -> Texture2D:
	var p := "%s/%s" % [HD2D_DOMAIN_ART_DIR, filename]
	if ResourceLoader.exists(p):
		return ResourceLoader.load(p) as Texture2D
	return null


func _add_hd2d_prop_sprite(
	parent: Node3D,
	tex_name: String,
	pos: Vector3,
	target_h: float,
	tint: Color = Color.WHITE,
	billboard_mode: int = BaseMaterial3D.BILLBOARD_DISABLED,
	additive: bool = false,
	rot_deg: Vector3 = Vector3.ZERO
) -> Sprite3D:
	var tex := _load_domain_tex(tex_name)
	if tex == null:
		return null
	var sp := Sprite3D.new()
	sp.name = "HD2DProp_" + tex_name.get_basename()
	sp.set_meta("no_contact_shadow", true)
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.transparent = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED if additive else SpriteBase3D.ALPHA_CUT_DISCARD
	sp.billboard = billboard_mode as BaseMaterial3D.BillboardMode
	sp.modulate = tint
	sp.pixel_size = target_h / maxf(1.0, float(tex.get_height()))
	sp.position = pos
	sp.rotation_degrees = rot_deg
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if additive:
		var amat := StandardMaterial3D.new()
		amat.albedo_texture = tex
		amat.albedo_color = tint
		amat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		amat.cull_mode = BaseMaterial3D.CULL_DISABLED
		amat.disable_fog = true
		amat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sp.material_override = amat
	parent.add_child(sp)
	return sp


func _add_circular_altar_disc(parent: Node3D, tex_name: String, radius: float, center_pos: Vector3, tint: Color = Color.WHITE) -> MeshInstance3D:
	var tex := _load_domain_tex(tex_name)
	if tex == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "HD2DCircularAltarDisc"
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	mi.mesh = pm
	mi.position = center_pos
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.45
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _resolve_backdrop_asset_for_domain() -> Dictionary:
	match active_species_id:
		"rayquaza":
			return { "file": "bg_sky_pillar_summit.png", "tint": Color.WHITE }
		"giratina":
			return { "file": "bg_distortion_world.png", "tint": Color.WHITE }
		"arceus":
			return { "file": "bg_hall_of_origin.png", "tint": Color.WHITE }
		"mewtwo":
			return { "file": "bg_cerulean_cave.png", "tint": Color.WHITE }
		"groudon":
			return { "file": "bg_cave_of_origin_magma.png", "tint": Color.WHITE }
		"kyogre":
			return { "file": "bg_cave_of_origin_marine.png", "tint": Color.WHITE }
		"dialga":
			return { "file": "bg_spear_pillar.png", "tint": Color(0.94, 0.98, 1.04) }
		"palkia":
			return { "file": "bg_spear_pillar.png", "tint": Color(1.04, 0.92, 1.04) }
		"lugia":
			return { "file": "bg_whirl_islands.png", "tint": Color.WHITE }
		"ho_oh":
			return { "file": "bg_bell_tower.png", "tint": Color.WHITE }
		"articuno":
			return { "file": "bg_giant_chasm.png", "tint": Color(0.96, 1.00, 1.05) }
		"zapdos":
			return { "file": "bg_kanto_power_plant.png", "tint": Color.WHITE }
		"moltres":
			return { "file": "bg_mt_ember.png", "tint": Color.WHITE }
		"reshiram":
			return { "file": "bg_dragonspiral_reshiram.png", "tint": Color.WHITE }
		"zekrom":
			return { "file": "bg_dragonspiral_zekrom.png", "tint": Color.WHITE }
		"kyurem":
			return { "file": "bg_giant_chasm.png", "tint": Color.WHITE }
		"regirock":
			return { "file": "bg_regi_desert_ruins.png", "tint": Color.WHITE }
		"regice":
			return { "file": "bg_regi_island_cave.png", "tint": Color.WHITE }
		"registeel":
			return { "file": "bg_regi_ancient_tomb.png", "tint": Color.WHITE }
		"regigigas":
			return { "file": "bg_regi_snowpoint_temple.png", "tint": Color.WHITE }
		"regipyre":
			return { "file": "bg_regi_desert_ruins.png", "tint": Color("#FF9068") }
		"regitide":
			return { "file": "bg_regi_island_cave.png", "tint": Color("#70D8FF") }
		"regiflora":
			return { "file": "bg_ilex_forest_shrine.png", "tint": Color("#B8FFC0") }
		"regibrawl":
			return { "file": "bg_regi_desert_ruins.png", "tint": Color("#FFA084") }
		"regivenom":
			return { "file": "bg_regi_ancient_tomb.png", "tint": Color("#C894FF") }
		"regiterra":
			return { "file": "bg_regi_desert_ruins.png", "tint": Color("#FFE0A4") }
		"regigale":
			return { "file": "bg_regi_snowpoint_temple.png", "tint": Color("#B8F4FF") }
		"regipsyche":
			return { "file": "bg_spear_pillar.png", "tint": Color("#E4B0FF") }
		"regichitin":
			return { "file": "bg_ilex_forest_shrine.png", "tint": Color("#E6FF94") }
		"regiwraith":
			return { "file": "bg_newmoon_island.png", "tint": Color("#8CEEFF") }
		"regiumbra":
			return { "file": "bg_newmoon_island.png", "tint": Color("#FF84A8") }
		"regifae":
			return { "file": "bg_reflection_cave.png", "tint": Color("#FFC4EC") }
		"deoxys":
			return { "file": "bg_birth_island.png", "tint": Color.WHITE }
		"darkrai":
			return { "file": "bg_newmoon_island.png", "tint": Color.WHITE }
		"rotom":
			return { "file": "bg_old_chateau_tv_room.png", "tint": Color.WHITE }
		"suicune":
			return { "file": "bg_burned_tower_basement.png", "tint": Color.WHITE }
		"celebi":
			return { "file": "bg_ilex_forest_shrine.png", "tint": Color.WHITE }
		"latias":
			return { "file": "bg_southern_island.png", "tint": Color(1.03, 0.98, 1.00) }
		"latios":
			return { "file": "bg_southern_island.png", "tint": Color(0.96, 1.00, 1.04) }
		"heatran":
			return { "file": "bg_stark_mountain.png", "tint": Color.WHITE }
		"uxie":
			return { "file": "bg_lake_acuity.png", "tint": Color.WHITE }
		"mesprit":
			return { "file": "bg_lake_verity.png", "tint": Color.WHITE }
		"azelf":
			return { "file": "bg_lake_valor.png", "tint": Color.WHITE }
		"cresselia":
			return { "file": "bg_fullmoon_island.png", "tint": Color.WHITE }
		"shaymin":
			return { "file": "bg_flower_paradise.png", "tint": Color.WHITE }
		"cobalion":
			return { "file": "bg_mistralton_cave.png", "tint": Color.WHITE }
		"terrakion":
			return { "file": "bg_trial_chamber.png", "tint": Color.WHITE }
		"virizion":
			return { "file": "bg_rumination_field.png", "tint": Color.WHITE }
		"landorus":
			return { "file": "bg_abundant_shrine.png", "tint": Color.WHITE }
		"victini":
			return { "file": "bg_liberty_garden.png", "tint": Color.WHITE }
		"volcarona":
			return { "file": "bg_relic_castle.png", "tint": Color.WHITE }
		# Wave 3 — Gen 6 (Kalos)
		"xerneas":
			return { "file": "bg_team_flare_xerneas.png", "tint": Color.WHITE }
		"yveltal":
			return { "file": "bg_team_flare_yveltal.png", "tint": Color.WHITE }
		"zygarde":
			return { "file": "bg_terminus_cave.png", "tint": Color.WHITE }
		"diancie":
			return { "file": "bg_reflection_cave.png", "tint": Color.WHITE }
		# Wave 3 — Gen 7 (Alola)
		"solgaleo":
			return { "file": "bg_altar_sunne.png", "tint": Color.WHITE }
		"lunala":
			return { "file": "bg_altar_moone.png", "tint": Color.WHITE }
		"necrozma":
			# Before defeat: darkened light-drained spire; after defeat: stabilized serene Megalo Tower!
			return { "file": "bg_megalo_tower.png", "tint": Color(0.50, 0.54, 0.74) if _is_ultra_necrozma_boss_pending() else Color.WHITE }
		"tapu_koko":
			return { "file": "bg_ruins_conflict.png", "tint": Color.WHITE }
		"tapu_lele":
			return { "file": "bg_ruins_life.png", "tint": Color.WHITE }
		"tapu_bulu":
			return { "file": "bg_ruins_abundance.png", "tint": Color.WHITE }
		"tapu_fini":
			return { "file": "bg_ruins_hope.png", "tint": Color.WHITE }
		# Wave 3 — Gen 8 (Galar & Hisui)
		"zacian", "zamazenta":
			return { "file": "bg_slumbering_weald.png", "tint": Color(0.95, 1.00, 1.04) if active_species_id == "zacian" else Color(1.04, 0.96, 1.00) }
		"eternatus":
			return { "file": "bg_hammerlocke_summit.png", "tint": Color.WHITE }
		"calyrex":
			return { "file": "bg_crown_calyrex.png", "tint": Color.WHITE }
		"glastrier":
			return { "file": "bg_crown_glastrier.png", "tint": Color.WHITE }
		"spectrier":
			return { "file": "bg_crown_spectrier.png", "tint": Color.WHITE }
		"regieleki":
			return { "file": "bg_split_regieleki.png", "tint": Color.WHITE }
		"regidrago":
			return { "file": "bg_split_regidrago.png", "tint": Color.WHITE }
		"enamorus":
			return { "file": "bg_scarlet_bog.png", "tint": Color.WHITE }
		# Wave 3 — Gen 9 (Paldea & Kitakami)
		"koraidon":
			return { "file": "bg_area_zero_koraidon.png", "tint": Color.WHITE }
		"miraidon":
			return { "file": "bg_area_zero_miraidon.png", "tint": Color.WHITE }
		"wo_chien":
			return { "file": "bg_shrine_wo_chien.png", "tint": Color.WHITE }
		"chien_pao":
			return { "file": "bg_shrine_chien_pao.png", "tint": Color.WHITE }
		"ting_lu":
			return { "file": "bg_shrine_ting_lu.png", "tint": Color.WHITE }
		"chi_yu":
			return { "file": "bg_shrine_chi_yu.png", "tint": Color.WHITE }
		"ogerpon":
			return { "file": "bg_dreaded_den.png", "tint": Color.WHITE }
		"terapagos":
			return { "file": "bg_area_zero_underdepths.png", "tint": Color.WHITE }
		# Wave 4 — Group A: Missing Trio & Regional Bird Members
		"raikou":
			return { "file": "bg_burned_tower_raikou.png", "tint": Color.WHITE }
		"entei":
			return { "file": "bg_burned_tower_entei.png", "tint": Color.WHITE }
		"tornadus":
			return { "file": "bg_abundant_tornadus.png", "tint": Color.WHITE }
		"thundurus":
			return { "file": "bg_abundant_thundurus.png", "tint": Color.WHITE }
		"articuno_galar":
			return { "file": "bg_dyna_articuno_g.png", "tint": Color.WHITE }
		"zapdos_galar":
			return { "file": "bg_dyna_zapdos_g.png", "tint": Color.WHITE }
		"moltres_galar":
			return { "file": "bg_dyna_moltres_g.png", "tint": Color.WHITE }
		# Wave 4 — Group B: Canonical & Themed Mythicals
		"mew":
			return { "file": "bg_faraway_island.png", "tint": Color.WHITE }
		"manaphy":
			return { "file": "bg_seaside_hollow.png", "tint": Color.WHITE }
		"keldeo":
			return { "file": "bg_ballimere_lake.png", "tint": Color.WHITE }
		"genesect":
			return { "file": "bg_p2_laboratory.png", "tint": Color.WHITE }
		"jirachi":
			return { "file": "bg_wishmaker_hill.png", "tint": Color.WHITE }
		"meloetta":
			return { "file": "bg_castelia_stage.png", "tint": Color.WHITE }
		"hoopa":
			return { "file": "bg_hoopa_desert_ruins.png", "tint": Color.WHITE }
		"volcanion":
			return { "file": "bg_volcanion_caldera.png", "tint": Color.WHITE }
		"marshadow":
			return { "file": "bg_alolan_dojo_courtyard.png", "tint": Color.WHITE }
		"zeraora":
			return { "file": "bg_zeraora_canyon.png", "tint": Color.WHITE }
		# Wave 4 — Group C: Gen 7 Ultra Beasts — Ultra Space Wilds
		"nihilego":
			return { "file": "bg_ultra_deep_sea.png", "tint": Color.WHITE }
		"buzzwole":
			return { "file": "bg_ultra_jungle.png", "tint": Color.WHITE }
		"pheromosa":
			return { "file": "bg_ultra_desert.png", "tint": Color.WHITE }
		"xurkitree":
			return { "file": "bg_ultra_plant.png", "tint": Color.WHITE }
		"celesteela":
			return { "file": "bg_ultra_crater.png", "tint": Color.WHITE }
		"kartana":
			return { "file": "bg_ultra_forest.png", "tint": Color.WHITE }
		"guzzlord":
			return { "file": "bg_ultra_ruin.png", "tint": Color.WHITE }
		"stakataka":
			return { "file": "bg_poni_grove_stakataka.png", "tint": Color.WHITE }
		"blacephalon":
			return { "file": "bg_poni_grove_blacephalon.png", "tint": Color.WHITE }
		"poipole":
			return { "file": "bg_ultra_megalopolis_poipole.png", "tint": Color.WHITE }
		"naganadel":
			return { "file": "bg_ultra_megalopolis_naganadel.png", "tint": Color.WHITE }
		# Wave 4 — Group D: Gen 8-9 DLC Static Encounters
		"kubfu":
			return { "file": "bg_tower_waters.png", "tint": Color.WHITE }
		"urshifu":
			return { "file": "bg_tower_darkness.png", "tint": Color.WHITE }
		"okidogi", "munkidori", "fezandipiti":
			return { "file": "bg_loyalty_plaza.png", "tint": Color(1.00, 1.00, 1.00) if active_species_id == "okidogi" else (Color(0.95, 0.96, 1.06) if active_species_id == "munkidori" else Color(1.06, 0.94, 1.02)) }
		"pecharunt":
			return { "file": "bg_oni_mountain_pecharunt.png", "tint": Color.WHITE }
		"walking_wake", "gouging_fire", "raging_bolt":
			return { "file": "bg_area_zero_crater_past.png", "tint": Color(0.94, 1.02, 1.06) if active_species_id == "walking_wake" else (Color(1.06, 0.96, 0.90) if active_species_id == "gouging_fire" else Color(1.04, 1.02, 0.90)) }
		"iron_leaves", "iron_boulder", "iron_crown":
			return { "file": "bg_area_zero_crater_future.png", "tint": Color(0.94, 1.06, 0.98) if active_species_id == "iron_leaves" else (Color(1.05, 0.96, 0.96) if active_species_id == "iron_boulder" else Color(0.92, 1.00, 1.08)) }
		# Wave 5 — Final Completionist Wrap-Up
		"type_null", "silvally":
			return { "file": "bg_aether_conservation_lab.png", "tint": Color(0.96, 0.98, 1.02) if active_species_id == "type_null" else Color(1.02, 1.01, 0.98) }
		"magearna":
			return { "file": "bg_clockwork_workshop.png", "tint": Color.WHITE }
		"meltan", "melmetal":
			return { "file": "bg_ancient_foundry.png", "tint": Color(1.00, 1.00, 1.00) if active_species_id == "meltan" else Color(1.04, 1.00, 0.94) }
		"zarude":
			return { "file": "bg_forest_of_focus.png", "tint": Color.WHITE }
		"phione":
			return { "file": "bg_seaside_hollow_phione.png", "tint": Color.WHITE }
		"cosmog", "cosmoem":
			return { "file": "bg_lake_sunne_moone.png", "tint": Color(0.96, 1.00, 1.06) if active_species_id == "cosmog" else Color(1.04, 1.00, 0.96) }
	# Non-flagship Canon Domains also receive a rich tinted 16-bit HD-2D panoramic backdrop (zero flat solid skies!)
	var tint := _pal_color("sky_bottom", Color("#4A5878")).lerp(Color.WHITE, 0.55)
	if entrance_vfx_id == "magma_breach":
		return { "file": "bg_cave_of_origin_magma.png", "tint": tint }
	if entrance_vfx_id == "tidal_breach":
		return { "file": "bg_cave_of_origin_marine.png", "tint": tint }
	if entrance_vfx_id == "glacier_shatter":
		return { "file": "bg_giant_chasm.png", "tint": tint }
	if floor_layout == "cavern_pier" or entrance_vfx_id in ["psychic_levitate"]:
		return { "file": "bg_cerulean_cave.png", "tint": tint }
	if floor_layout == "floating_islands" or entrance_vfx_id in ["void_swoop", "space_tear", "shadow_eclipse"]:
		return { "file": "bg_distortion_world.png", "tint": tint }
	if floor_layout == "glass_staircase" or entrance_vfx_id in ["plate_pillar", "rainbow_descent", "starfall_phase"]:
		return { "file": "bg_hall_of_origin.png", "tint": tint }
	if floor_layout == "pagoda_roof":
		return { "file": "bg_bell_tower.png", "tint": tint }
	return { "file": "bg_sky_pillar_summit.png", "tint": tint }


static var _sky_backdrop_cache: Dictionary = {}


func _make_bw2_tile_mat(
	tex_path: String,
	tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	emissive: Color = Color(0, 0, 0, 0),
	emissive_e: float = 0.0,
	alpha: float = 1.0,
	triplanar: bool = false
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = ResourceLoader.load(tex_path) as Texture2D
	mat.albedo_color = tint
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = triplanar
	if emissive_e > 0.001:
		mat.emission_enabled = true
		mat.emission = emissive
		mat.emission_energy_multiplier = emissive_e
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = alpha
	return mat


func _add_tiled_plane(parent: Node3D, sz: Vector2, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = sz
	mi.mesh = pm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_beveled_slab(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true) -> MeshInstance3D:
	## Builds a crisp UV-mapped 3D rectangular architectural slab using ArrayMesh (ZERO BoxMesh!).
	## Top and side UVs scale cleanly with world meters so pixel-art tiles stay uniform and sharp.
	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var uv_tile := 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Helper closure to emit a quad with explicit normal & world-scaled UVs
	var emit_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3, u_len: float, v_len: float) -> void:
		var u0 := 0.0
		var v0 := 0.0
		var u1 := maxf(0.25, u_len * uv_tile)
		var v1 := maxf(0.25, v_len * uv_tile)
		st.set_normal(nrm); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
		st.set_normal(nrm); st.set_uv(Vector2(u1, v0)); st.add_vertex(b)
		st.set_normal(nrm); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
		st.set_normal(nrm); st.set_uv(Vector2(u0, v0)); st.add_vertex(a)
		st.set_normal(nrm); st.set_uv(Vector2(u1, v1)); st.add_vertex(c)
		st.set_normal(nrm); st.set_uv(Vector2(u0, v1)); st.add_vertex(d)

	# Top (+Y)
	emit_quad.call(Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz), Vector3.UP, sz.x, sz.z)
	# Front (+Z, facing camera)
	emit_quad.call(Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz), Vector3.BACK, sz.x, sz.y)
	# Back (-Z)
	emit_quad.call(Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3.FORWARD, sz.x, sz.y)
	# Left (-X)
	emit_quad.call(Vector3(-hx, hy, -hz), Vector3(-hx, hy, hz), Vector3(-hx, -hy, hz), Vector3(-hx, -hy, -hz), Vector3.LEFT, sz.z, sz.y)
	# Right (+X)
	emit_quad.call(Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3.RIGHT, sz.z, sz.y)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _spawn_world_prop_sprite(parent: Node3D, res_path: String, pos: Vector3, target_h: float, tint: Color = Color.WHITE, flip_h: bool = false, ground_anchor: bool = true) -> Sprite3D:
	if not ResourceLoader.exists(res_path):
		return null
	var tex := ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		return null
	var sp := Sprite3D.new()
	sp.name = "WorldProp_" + res_path.get_file().get_basename()
	sp.set_meta("no_contact_shadow", true)
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = false
	sp.transparent = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.flip_h = flip_h
	sp.modulate = tint
	sp.pixel_size = target_h / maxf(1.0, float(tex.get_height()))
	if ground_anchor:
		sp.offset = Vector2(0.0, float(tex.get_height()) * 0.5)
	sp.position = pos
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sp)
	return sp


func _spawn_hd2d_tree(parent: Node3D, pos: Vector3, style: String = "broadleaf", scale_mult: float = 1.0, leaf_tint: Color = Color.WHITE, flip_h: bool = false) -> Node3D:
	## Spawns a genuine layered HD-2D Pokémon tree (palm, broadleaf, or pine) matching Basalt Haven & Route 1!
	var nd := Node3D.new()
	nd.name = "HD2DTree_" + style
	nd.position = pos
	parent.add_child(nd)

	# Grounded soft elliptical canopy shadow on grass
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0.03, 0.08, 0.04, 0.34)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_add_cyl(nd, 1.35 * scale_mult, 1.35 * scale_mult, 0.02, 16, Vector3(0.0, 0.015, 0.0), sh_mat, Vector3.ZERO, false)

	if style == "palm":
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/cycad_trunk.png", Vector3(0.0, 0.0, 0.0), 2.15 * scale_mult, Color.WHITE, flip_h, true)
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/cycad_fronds_back.png", Vector3(0.0, 1.65 * scale_mult, -0.18), 2.05 * scale_mult, leaf_tint.darkened(0.14), flip_h, false)
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/cycad_fronds_front.png", Vector3(0.0, 1.85 * scale_mult, 0.10), 2.25 * scale_mult, leaf_tint, flip_h, false)
	elif style == "pine":
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/triassic_pine_trunk.png", Vector3(0.0, 0.0, 0.0), 2.05 * scale_mult, Color.WHITE, flip_h, true)
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/triassic_pine_canopy_back.png", Vector3(0.0, 2.35 * scale_mult, -0.22), 2.85 * scale_mult, leaf_tint.darkened(0.16), flip_h, false)
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/triassic_pine_canopy_front.png", Vector3(0.0, 2.55 * scale_mult, 0.10), 2.95 * scale_mult, leaf_tint, flip_h, false)
	else:
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/triassic_pine_trunk.png", Vector3(0.0, 0.0, 0.0), 1.95 * scale_mult, Color("#E4D8C8"), flip_h, true)
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/triassic_broadleaf_canopy_back.png", Vector3(0.0, 2.30 * scale_mult, -0.24), 2.65 * scale_mult, leaf_tint.darkened(0.16), flip_h, false)
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/triassic_broadleaf_canopy_mid.png", Vector3(0.0, 2.48 * scale_mult, -0.06), 2.75 * scale_mult, leaf_tint.darkened(0.06), flip_h, false)
		_spawn_world_prop_sprite(nd, "res://assets/props/hd2d_foliage/triassic_broadleaf_canopy_front.png", Vector3(0.0, 2.62 * scale_mult, 0.14), 2.80 * scale_mult, leaf_tint, flip_h, false)
	return nd


func _resolve_visual_domain_archetype(layout_id: String) -> String:
	## Maps all 154 Canon Legendary Domains onto 9 authentic grounded Pokémon HD-2D map topologies!
	if active_species_id in [
		"mew", "celebi", "shaymin", "virizion", "zacian", "zamazenta", "zarude",
		"buzzwole", "kartana", "sylvasaur", "enamorus_incarnate", "scream_tail",
		"ogerpon", "enamorus", "wo_chien", "tapu_lele", "tapu_bulu", "landorus",
		"articuno_galar", "zapdos_galar", "moltres_galar", "stakataka", "blacephalon",
		"iron_leaves",
	]:
		return "jungle_clearing"
	if active_species_id in [
		"deoxys", "darkrai", "cresselia", "latias", "latios", "jirachi", "victini",
	]:
		return "ocean_island"
	if active_species_id in [
		"giratina", "flutter_mane", "chicxulux", "extinction_fossil", "aetherwing", "ochregeist",
	]:
		return "distortion_void"
	if active_species_id in [
		"rotom", "genesect", "type_null", "silvally", "magearna", "meloetta",
		"xerneas", "yveltal", "armored_mewtwo",
	]:
		return "interior_sanctum"

	var hab := str(active_blueprint.get("battle_habitat", "")).strip_edges().to_lower()
	match layout_id:
		"glass_staircase":
			return "hall_of_origin"
		"pagoda_roof":
			return "pagoda_rooftop"
		"cavern_pier":
			return "subterranean_cavern"
		"narrow_bridge":
			return "volcanic_bridge"
		"ruined_pillars":
			if hab == "amber_canopy":
				return "jungle_clearing"
			return "temple_summit"
		"throne_hall":
			return "interior_sanctum"
		"floating_islands":
			if hab == "amber_canopy":
				return "jungle_clearing"
			if hab == "coastal_lagoon":
				return "ocean_island"
			return "distortion_void"
		_:
			return "temple_summit"


func _make_atmospheric_sky_backdrop_tex(archetype: String) -> ImageTexture:
	## Pure crisp 16-bit pixel-art Atmospheric Sky & Distant Horizon Panorama (ZERO conflicting 2D floor/ruin wallpaper!).
	var sky_top := _pal_color("sky_top", Color("#142244"))
	var sky_bot := _pal_color("sky_bottom", Color("#4A6A98"))
	var accent := _pal_color("accent_glow", Color("#FFBE3B"))
	if archetype == "hall_of_origin" and active_species_id == "arceus":
		sky_top = Color("#13265A")
		sky_bot = Color("#F5DFAD")
		accent = Color("#FFE278")
	elif archetype == "jungle_clearing":
		sky_top = Color("#2C6E58") if active_species_id in ["zacian", "zamazenta", "ogerpon"] else Color("#3A88A8")
		sky_bot = Color("#A8DCA0") if active_species_id in ["zacian", "zamazenta", "ogerpon"] else Color("#D6F0B8")
	elif archetype == "subterranean_cavern":
		sky_top = sky_top.darkened(0.35)
		sky_bot = sky_bot.darkened(0.22)
	elif archetype == "volcanic_bridge":
		sky_top = Color("#1B0B10") if entrance_vfx_id == "magma_breach" else sky_top.darkened(0.22)
		sky_bot = Color("#7A2616") if entrance_vfx_id == "magma_breach" else sky_bot

	var cache_key := "%s_%s_%s_%s_%s" % [archetype, active_species_id, sky_top.to_html(false), sky_bot.to_html(false), accent.to_html(false)]
	if _sky_backdrop_cache.has(cache_key):
		return _sky_backdrop_cache[cache_key] as ImageTexture

	var w := 384
	var h := 216
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bayer: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var seed_val := absi(active_species_id.hash())

	for y in range(h):
		var v := float(y) / float(h - 1)
		# Sky occupies upper ~65%; soft horizon haze occupies lower ~35% seamlessly behind 3D terrain!
		var grad_t := clampf(pow(v / 0.78, 1.18), 0.0, 1.0)
		var base_c := sky_top.lerp(sky_bot, grad_t)
		if v > 0.72:
			var lower_fade := clampf((v - 0.72) / 0.28, 0.0, 1.0)
			if archetype in ["hall_of_origin", "temple_summit", "pagoda_rooftop"]:
				base_c = base_c.lerp(sky_bot.lightened(0.18), lower_fade * 0.55)
			else:
				base_c = base_c.lerp(sky_top.darkened(0.35), lower_fade * 0.55)
		for x in range(w):
			var d_idx := (y & 3) * 4 + (x & 3)
			var dith := (float(bayer[d_idx]) / 16.0 - 0.5) * 0.022
			var col := Color(clampf(base_c.r + dith, 0.0, 1.0), clampf(base_c.g + dith, 0.0, 1.0), clampf(base_c.b + dith, 0.0, 1.0), 1.0)

			# Soft horizontal atmospheric cloud / nebula / canopy-mist bands in the sky
			if archetype in ["hall_of_origin", "temple_summit", "pagoda_rooftop", "ocean_island", "distortion_void"]:
				var wave1 := sin(float(x) * 0.032 + float(seed_val % 19)) * 7.0 + cos(float(x) * 0.075) * 3.5
				var band_y := 116.0 + wave1
				if y > int(band_y) and y < 178:
					var cf := clampf(1.0 - absf(float(y) - (band_y + 22.0)) / 36.0, 0.0, 1.0)
					var cloud_col := Color("#FFF6DC") if archetype == "hall_of_origin" else (accent.lerp(Color.WHITE, 0.65) if archetype == "pagoda_rooftop" else sky_bot.lightened(0.26))
					if archetype == "distortion_void":
						cloud_col = accent.lerp(sky_bot, 0.45)
					col = col.lerp(cloud_col, cf * 0.34)
				# Secondary high wispy cloud band
				var wave2 := cos(float(x) * 0.044 + 2.1) * 5.0 + sin(float(x) * 0.09) * 2.5
				var high_y := 64.0 + wave2
				if absf(float(y) - high_y) < 10.0:
					var hf := clampf(1.0 - absf(float(y) - high_y) / 10.0, 0.0, 1.0)
					col = col.lerp(sky_bot.lightened(0.32), hf * 0.22)
			elif archetype == "jungle_clearing":
				# Soft sunlit misty jungle treetop skyline strictly near mid-horizon (blends seamlessly behind 3D trees!)
				var canopy_line := 96.0 + sin(float(x) * 0.065) * 9.0 + cos(float(x) * 0.14) * 5.0
				if y >= int(canopy_line):
					var depth_f := clampf((float(y) - canopy_line) / 56.0, 0.0, 1.0)
					var far_forest := Color("#2B5E42").lerp(Color("#1A3C2A"), depth_f)
					col = col.lerp(far_forest, 0.68)
				# Warm diagonal sunlit rays filtering down from upper canopy sky
				var ray_v := sin(float(x) * 0.055 - float(y) * 0.045)
				if ray_v > 0.72 and y < 135:
					col = col.lerp(Color("#FFF8CE"), (ray_v - 0.72) * 0.70)
			elif archetype in ["subterranean_cavern", "volcanic_bridge"]:
				# Subtle upper cavern ceiling stalactite silhouettes strictly at very top edge (y < 44)
				var ceil_h := 16.0 + absf(sin(float(x) * 0.09 + float(seed_val % 11))) * 22.0 + absf(cos(float(x) * 0.21)) * 8.0
				if float(y) < ceil_h:
					col = sky_top.darkened(0.55)
			img.set_pixel(x, y, col)

	# Crisp 1px pixel stars scattered organically with a proper hash (zero horizontal banding!)
	if archetype in ["hall_of_origin", "distortion_void", "ocean_island", "temple_summit", "pagoda_rooftop"]:
		var star_count := 110 if archetype in ["hall_of_origin", "distortion_void"] else 64
		var rng := RandomNumberGenerator.new()
		rng.seed = int(seed_val) + 9187
		for si in range(star_count):
			var sx := rng.randi_range(2, w - 3)
			var sy := rng.randi_range(4, 118)
			var sc := Color("#FFFCE6") if (si % 3 != 0) else accent.lightened(0.45)
			img.set_pixel(sx, sy, sc)
			if si % 8 == 0:
				for dxy: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var ox := sx + dxy.x
					var oy := sy + dxy.y
					if ox >= 0 and ox < w and oy >= 0 and oy < h:
						img.set_pixel(ox, oy, img.get_pixel(ox, oy).lerp(sc, 0.50))

	# Radiant golden central zenith glow behind Hall of Origin / celestial domains
	if archetype == "hall_of_origin":
		var cx := float(w) * 0.5
		var cy := float(h) * 0.42
		for y in range(20, 165):
			for x in range(80, w - 80):
				var dx := (float(x) - cx) / 96.0
				var dy := (float(y) - cy) / 68.0
				var d := sqrt(dx * dx + dy * dy)
				if d < 1.0:
					var gf := pow(1.0 - d, 2.0) * 0.42
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(Color("#FFF7D4"), gf))

	var tex := ImageTexture.create_from_image(img)
	_sky_backdrop_cache[cache_key] = tex
	return tex


func _build_hd2d_panoramic_backdrop() -> void:
	## Pure cohesive pixel-art Atmospheric Sky & Horizon Panorama (ZERO conflicting 2D floor/ruin pictures!).
	var arch := _resolve_visual_domain_archetype(floor_layout)
	var tex := _make_atmospheric_sky_backdrop_tex(arch)
	if tex == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "HD2DPanoramicSkyBackdrop"
	var qm := QuadMesh.new()
	qm.size = Vector2(54.0, 30.38)
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.56, 0.60, 0.78) if _is_ultra_necrozma_boss_pending() else Color.WHITE
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_instance_valid(camera):
		mi.position = Vector3(0.0, 0.0, -38.0)
		camera.add_child(mi)
	else:
		mi.position = Vector3(0.0, _boss_dais_y - 1.55, -28.0)
		add_child(mi)
	_backdrop_mesh = mi


func _build_floor_layout(layout_id: String) -> void:
	var floor_tint := _pal_color("floor_tint", Color("#5A5668"))
	var accent := _pal_color("accent_glow", Color("#FFBE3B"))
	var sky_bot := _pal_color("sky_bottom", Color("#221C34"))

	var stone_mat := _make_pixel_mat("slate_cracked_tiles", floor_tint, Vector3(1.2, 1.2, 1.0))
	var trim_mat := _make_pixel_mat("bronze_riveted_band", floor_tint.lerp(Color("#D0A65E"), 0.55), Vector3(1.0, 1.0, 1.0), true)
	var dais_mat := _make_pixel_mat("star_chart_floor", floor_tint.lightened(0.10), Vector3(1.6, 1.6, 1.0))
	_boss_dais_y = 0.28

	# Flagship handcrafted canonical floor altar disc map (all 23 1-for-1 locations!)
	var altar_tex_map: Dictionary = {
		"rayquaza": "altar_sky_pillar.png",
		"giratina": "altar_distortion_world.png",
		"arceus": "altar_hall_of_origin.png",
		"mewtwo": "altar_cerulean_cave.png",
		"groudon": "altar_terra_cave.png",
		"kyogre": "altar_marine_cave.png",
		"dialga": "altar_spear_pillar.png",
		"palkia": "altar_spear_pillar.png",
		"lugia": "altar_whirl_islands.png",
		"ho_oh": "altar_bell_tower.png",
		"articuno": "altar_glacial_grotto.png",
		"zapdos": "altar_power_plant.png",
		"moltres": "altar_mt_ember.png",
		"reshiram": "altar_dragonspiral.png",
		"zekrom": "altar_dragonspiral.png",
		"kyurem": "altar_glacial_grotto.png",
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
		# Wave 4 Completionist Altars
		"raikou": "altar_burned_tower.png",
		"entei": "altar_burned_tower.png",
		"tornadus": "altar_abundant_shrine.png",
		"thundurus": "altar_abundant_shrine.png",
		"articuno_galar": "altar_dyna_tree.png",
		"zapdos_galar": "altar_dyna_tree.png",
		"moltres_galar": "altar_dyna_tree.png",
		"mew": "altar_faraway_island.png",
		"manaphy": "altar_seaside_hollow.png",
		"keldeo": "altar_ballimere_lake.png",
		"genesect": "altar_p2_lab.png",
		"jirachi": "altar_wishmaker_hill.png",
		"meloetta": "altar_castelia_stage.png",
		"hoopa": "altar_hoopa_desert.png",
		"volcanion": "altar_volcanion_caldera.png",
		"marshadow": "altar_alolan_dojo.png",
		"zeraora": "altar_zeraora_canyon.png",
		"nihilego": "altar_ultra_deep_sea.png",
		"buzzwole": "altar_ultra_jungle.png",
		"pheromosa": "altar_ultra_desert.png",
		"xurkitree": "altar_ultra_plant.png",
		"celesteela": "altar_ultra_crater.png",
		"kartana": "altar_ultra_forest.png",
		"guzzlord": "altar_ultra_ruin.png",
		"stakataka": "altar_poni_grove.png",
		"blacephalon": "altar_poni_grove.png",
		"poipole": "altar_megalo_tower.png",
		"naganadel": "altar_megalo_tower.png",
		"kubfu": "altar_isle_tower_waters.png",
		"urshifu": "altar_isle_tower_darkness.png",
		"okidogi": "altar_loyalty_plaza.png",
		"munkidori": "altar_loyalty_plaza.png",
		"fezandipiti": "altar_loyalty_plaza.png",
		"pecharunt": "altar_loyalty_plaza.png",
		"walking_wake": "altar_area_zero.png",
		"iron_leaves": "altar_area_zero.png",
		"gouging_fire": "altar_area_zero.png",
		"raging_bolt": "altar_area_zero.png",
		"iron_boulder": "altar_area_zero.png",
		"iron_crown": "altar_area_zero.png",
		# Wave 5 Final Completionist Altars
		"type_null": "altar_aether_lab.png",
		"silvally": "altar_aether_lab.png",
		"magearna": "altar_clockwork_workshop.png",
		"meltan": "altar_ancient_foundry.png",
		"melmetal": "altar_ancient_foundry.png",
		"zarude": "altar_forest_of_focus.png",
		"phione": "altar_seaside_tidepool.png",
		"cosmog": "altar_lake_sunne_moone.png",
		"cosmoem": "altar_lake_sunne_moone.png",
	}
	var flagship_altar := str(altar_tex_map.get(active_species_id, ""))
	var altar_tint := Color.WHITE
	match active_species_id:
		"zekrom": altar_tint = Color("#B8CCEA")
		"regigigas": altar_tint = Color("#C8E0F0")
		"tapu_koko": altar_tint = Color("#FFE8A6")
		"tapu_lele": altar_tint = Color("#FFD4E8")
		"tapu_bulu": altar_tint = Color("#F6C892")
		"tapu_fini": altar_tint = Color("#B8E6FF")
		"glastrier": altar_tint = Color("#C8ECFF")
		"spectrier": altar_tint = Color("#C6A8F0")
		"koraidon": altar_tint = Color("#FFE2BE")
		"miraidon": altar_tint = Color("#B8E6FF")
		"wo_chien": altar_tint = Color("#B8E2B4")
		"chien_pao": altar_tint = Color("#B8E4FF")
		"ting_lu": altar_tint = Color("#E8C496")
		"chi_yu": altar_tint = Color("#D8A6B8")
		"raikou": altar_tint = Color("#FFF0A6")
		"entei": altar_tint = Color("#FFB894")
		"tornadus": altar_tint = Color("#B8F2CE")
		"thundurus": altar_tint = Color("#B6DCFF")
		"articuno_galar": altar_tint = Color("#E4B6FF")
		"zapdos_galar": altar_tint = Color("#FFCEA0")
		"moltres_galar": altar_tint = Color("#F0A0B8")
		"poipole", "naganadel": altar_tint = Color("#D8A6FF")
		"pecharunt": altar_tint = Color("#D8A2F4")
		"walking_wake": altar_tint = Color("#A8ECFF")
		"gouging_fire": altar_tint = Color("#FFD0A6")
		"raging_bolt": altar_tint = Color("#FFF0A8")
		"iron_leaves": altar_tint = Color("#B2F8CA")
		"iron_boulder": altar_tint = Color("#F2C2A8")
		"iron_crown": altar_tint = Color("#AEE6FF")

	var archetype := _resolve_visual_domain_archetype(layout_id)
	var use_stepping_tiles := (layout_id in ["floating_islands", "glass_staircase"])

	match archetype:
		"jungle_clearing":
			# --- AUTHENTIC POKÉMON JUNGLE / FOREST CLEARING (Faraway Island, Ilex Forest, Flower Paradise, Slumbering Weald) ---
			_boss_dais_y = 0.08
			var grass_tint := Color("#88B872") if active_species_id in ["zacian", "zamazenta", "ogerpon", "wo_chien"] else Color("#A6D48A")
			var grass_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", grass_tint, Vector3(16.0, 16.0, 1.0))
			var path_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#C4CCA8"), Vector3(1.0, 1.0, 1.0))
			var ruin_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#9CA494"), Vector3(1.0, 1.0, 1.0))
			# Continuous grounded lush clearing grass terrain (NO floating discs!)
			_add_tiled_plane(geometry_root, Vector2(52.0, 52.0), Vector3(0.0, 0.0, -1.0), grass_mat)
			# Weathered mossy cobblestone footpath leading from South Ruins Entrance straight to the Clearing Plaza
			_add_beveled_slab(geometry_root, Vector3(3.6, 0.08, 12.6), Vector3(0.0, -0.02, 2.8), path_mat)
			# South mossy stone gateway piers framing the player's entrance (Faraway Island entrance!)
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(0.92, 1.48, 0.92), Vector3(side * 2.85, 0.74, 7.6), ruin_mat)
				_add_beveled_slab(geometry_root, Vector3(1.12, 0.18, 1.12), Vector3(side * 2.85, 1.54, 7.6), path_mat)
				_spawn_world_prop_sprite(geometry_root, "res://assets/props/hd2d_architecture/carved_stone_lantern_body.png", Vector3(side * 2.55, 0.0, 5.2), 1.30)
				_spawn_world_prop_sprite(geometry_root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_a.png", Vector3(side * 3.95, 0.0, 6.4), 1.25, Color.WHITE, side > 0.0)
				_spawn_world_prop_sprite(geometry_root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_b.png", Vector3(side * 4.45, 0.0, 1.8), 1.40, Color.WHITE, side < 0.0)
			# Flush weathered ancient sandstone flagstones inlaid naturally into the mossy path
			if use_stepping_tiles:
				var j_steps: Array[float] = [4.6, 3.0, 1.4, -0.2, -1.8]
				for i in range(j_steps.size()):
					var sz_val := j_steps[i]
					var st_root := Node3D.new()
					st_root.name = "SteppingIsland_%d" % i
					var start_hidden := (i >= 2)
					st_root.position = Vector3(0.0, -0.12 if start_hidden else 0.025, sz_val)
					st_root.scale = Vector3(0.65, 0.65, 0.65) if start_hidden else Vector3.ONE
					st_root.visible = not start_hidden
					geometry_root.add_child(st_root)
					var rune_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/mossy_cobble_hd2d.png", Color("#D8DFC0"), Vector3(1.0, 1.0, 1.0), Color("#A8E89A"), 0.09)
					_add_beveled_slab(st_root, Vector3(2.15, 0.06, 0.86), Vector3(0.0, 0.0, 0.0), rune_mat)
					_stepping_tiles.append({ "node": st_root, "z": sz_val, "target_y": 0.025, "materialized": not start_hidden })
			# Grounded Mossy Ancient Clearing Plaza at BOSS_DAIS_Z (flush with the jungle floor!)
			_add_cyl(geometry_root, 4.35, 4.65, 0.16, 48, Vector3(0.0, 0.0, BOSS_DAIS_Z), ruin_mat)
			_add_cyl(geometry_root, 3.92, 4.08, 0.16, 48, Vector3(0.0, 0.01, BOSS_DAIS_Z), path_mat)
			if not flagship_altar.is_empty():
				_add_circular_altar_disc(geometry_root, flagship_altar, 3.85, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
			else:
				_add_glow_ring(geometry_root, 3.30, 3.45, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)
			# Authentic Pokémon Tall Grass, Ferns & Wildflowers lining BOTH sides of the clearing (like Emerald's Faraway Island!)
			var foliage_spots: Array[Array] = [
				[-2.4, 4.2, "meadow_ferns_a.png", 0.95], [2.4, 4.0, "meadow_ferns_b.png", 0.95],
				[-3.1, 2.5, "meadow_grass_tuft_a.png", 0.85], [3.1, 2.3, "meadow_grass_tuft_b.png", 0.85],
				[-2.6, 0.8, "meadow_ferns_b.png", 1.00], [2.6, 0.6, "meadow_ferns_a.png", 1.00],
				[-3.6, -0.6, "meadow_wildflowers_a.png", 0.78], [3.6, -0.8, "meadow_wildflowers_b.png", 0.78],
				[-4.3, -2.6, "meadow_ferns_a.png", 1.10], [4.3, -2.6, "meadow_ferns_b.png", 1.10],
				[-4.9, -4.8, "meadow_grass_tuft_a.png", 0.95], [4.9, -4.8, "meadow_grass_tuft_b.png", 0.95],
				[-3.4, -8.2, "meadow_ferns_b.png", 1.05], [3.4, -8.2, "meadow_ferns_a.png", 1.05],
				[0.0, -9.2, "meadow_wildflowers_a.png", 0.88],
			]
			for fs in foliage_spots:
				_spawn_world_prop_sprite(geometry_root, "res://assets/props/meadow_scatter/" + str(fs[2]), Vector3(float(fs[0]), 0.0, float(fs[1])), float(fs[3]), Color.WHITE, float(fs[0]) > 0.0)
			# Dense Layered HD-2D Jungle/Forest Perimeter Enclosure (Tropical Palms for Faraway Island, Broadleaf/Pines for Forest Shrines!)
			var is_tropical := active_species_id in ["mew", "tapu_lele", "tapu_bulu", "buzzwole", "zarude"]
			var tree_ring: Array[Array] = [
				[-5.8, 6.2, "palm" if is_tropical else "broadleaf", 1.15],
				[5.8, 6.2, "palm" if is_tropical else "broadleaf", 1.15],
				[-5.2, 2.8, "broadleaf", 1.18], [5.2, 2.8, "broadleaf", 1.18],
				[-6.4, -0.4, "palm" if is_tropical else "pine", 1.25],
				[6.4, -0.4, "palm" if is_tropical else "pine", 1.25],
				[-6.2, -4.2, "broadleaf", 1.28], [6.2, -4.2, "broadleaf", 1.28],
				[-5.4, -7.8, "palm" if is_tropical else "broadleaf", 1.32],
				[5.4, -7.8, "palm" if is_tropical else "broadleaf", 1.32],
				[-2.6, -10.2, "broadleaf", 1.35], [2.6, -10.2, "broadleaf", 1.35],
				[0.0, -11.4, "palm" if is_tropical else "pine", 1.42],
				[-8.2, -9.5, "pine", 1.38], [8.2, -9.5, "pine", 1.38],
			]
			var canopy_tint := Color("#B8E6A4") if is_tropical else (Color("#A4C8A8") if active_species_id in ["zacian", "zamazenta"] else Color.WHITE)
			for tr in tree_ring:
				_spawn_hd2d_tree(geometry_root, Vector3(float(tr[0]), 0.0, float(tr[1])), str(tr[2]), float(tr[3]), canopy_tint, float(tr[0]) > 0.0)
			# Ancient mossy stone ruin wall / tablet pillars tucked into the north treeline
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(2.2, 1.55, 0.72), Vector3(side * 3.8, 0.75, BOSS_DAIS_Z - 4.4), ruin_mat, Vector3(0.0, side * -14.0, 0.0))

		"hall_of_origin":
			# --- AUTHENTIC POKÉMON HALL OF ORIGIN / AZURE FLUTE GLASS STAIRCASE ---
			var marble_col := Color("#F2ECE0") if active_species_id == "arceus" else floor_tint.lightened(0.18)
			var marble_mat := _make_pixel_mat("limestone_floor_tiles", marble_col, Vector3(1.6, 1.6, 1.0))
			var gold_trim := _make_pixel_mat("bronze_riveted_band", Color("#E4B64C"), Vector3(1.5, 1.0, 1.0), true, Color("#FFE082"), 0.25)
			var crystal_tint := Color("#A2E4FF") if active_species_id == "arceus" else accent.lightened(0.42)
			var crystal_emit := Color("#74D4FF") if active_species_id == "arceus" else accent
			var crystal_step_mat := _make_pixel_mat("limestone_floor_tiles", crystal_tint, Vector3(1.2, 1.2, 1.0), false, crystal_emit, 0.42, 0.86)

			# 1. Grounded Spear Pillar Alabaster Entry Landing (PLAYER_START_Z) + flanking marble columns & crisp stone curbs
			_add_beveled_slab(geometry_root, Vector3(6.2, 0.42, 4.0), Vector3(0.0, -0.21, PLAYER_START_Z + 0.6), marble_mat)
			_add_beveled_slab(geometry_root, Vector3(6.42, 0.10, 4.22), Vector3(0.0, -0.40, PLAYER_START_Z + 0.6), gold_trim)
			for side: float in [-1.0, 1.0]:
				_add_hd2d_prop_sprite(geometry_root, "prop_marble_pillar.png", Vector3(side * 2.85, 1.80, PLAYER_START_Z - 0.65), 3.65, Color.WHITE, BaseMaterial3D.BILLBOARD_DISABLED)
				_add_beveled_slab(geometry_root, Vector3(0.32, 0.42, 3.8), Vector3(side * 2.98, 0.21, PLAYER_START_Z + 0.6), marble_mat)
				_add_beveled_slab(geometry_root, Vector3(0.38, 0.08, 3.9), Vector3(side * 2.98, 0.44, PLAYER_START_Z + 0.6), gold_trim)

			# 2. Iconic Continuous Translucent Azure-Gold Crystalline Staircase (10 wide beveled rectangular steps!)
			var stair_count := 10
			for si in range(stair_count):
				var frac := float(si + 1) / float(stair_count)
				var sz_val := lerpf(5.2, -1.75, frac)
				var sy_val := frac * 1.00
				var st_root := Node3D.new()
				st_root.name = "GlassStair_%d" % si
				var start_hidden := (si >= 4)
				st_root.position = Vector3(0.0, sy_val - 0.65 if start_hidden else sy_val, sz_val)
				st_root.visible = not start_hidden
				geometry_root.add_child(st_root)
				_add_beveled_slab(st_root, Vector3(3.65, 0.14, 0.78), Vector3(0.0, -0.07, 0.0), crystal_step_mat)
				# Luminous gilded crystal edge trims on left & right of each tread
				for side: float in [-1.0, 1.0]:
					_add_beveled_slab(st_root, Vector3(0.14, 0.18, 0.80), Vector3(side * 1.84, -0.05, 0.0), gold_trim)
				_stepping_tiles.append({ "node": st_root, "z": sz_val, "target_y": sy_val, "materialized": not start_hidden })

			# 3. Grand Monumental Tiered Ivory-Marble Sanctuary Colonnade at the Summit
			_boss_dais_y = 1.05
			_add_cyl(geometry_root, 5.15, 5.55, 0.36, 64, Vector3(0.0, _boss_dais_y - 0.36, BOSS_DAIS_Z), marble_mat)
			_add_cyl(geometry_root, 4.72, 4.92, 0.24, 64, Vector3(0.0, _boss_dais_y - 0.13, BOSS_DAIS_Z), gold_trim)
			_add_cyl(geometry_root, 4.55, 4.62, 0.08, 64, Vector3(0.0, _boss_dais_y - 0.03, BOSS_DAIS_Z), marble_mat)
			if not flagship_altar.is_empty():
				_add_circular_altar_disc(geometry_root, flagship_altar, 4.18, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
			else:
				var outer_ring := _add_glow_ring(geometry_root, 3.85, 4.05, Vector3(0.0, _boss_dais_y + 0.025, BOSS_DAIS_Z), accent)
				_animated_props.append({ "node": outer_ring, "kind": "spin", "base_y": outer_ring.position.y, "phase": 0.0, "speed": 0.32 })
			# Semicircular Hall of Origin Colonnade ringing the marble summit plaza!
			for col_pos: Vector3 in [
				Vector3(-4.55, _boss_dais_y + 1.88, BOSS_DAIS_Z - 1.45),
				Vector3(4.55, _boss_dais_y + 1.88, BOSS_DAIS_Z - 1.45),
				Vector3(-2.95, _boss_dais_y + 1.88, BOSS_DAIS_Z - 3.85),
				Vector3(2.95, _boss_dais_y + 1.88, BOSS_DAIS_Z - 3.85),
			]:
				var cp := _add_hd2d_prop_sprite(geometry_root, "prop_marble_pillar.png", col_pos, 3.85)
				if cp != null:
					cp.flip_h = (col_pos.x > 0.0)

		"temple_summit":
			# --- AUTHENTIC POKÉMON TEMPLE SUMMIT / SPEAR PILLAR / SKY PILLAR COURTYARD ---
			var lime_tint := Color("#78887C") if active_species_id == "rayquaza" else (Color("#E4DFD4") if active_species_id in ["dialga", "palkia", "solgaleo", "lunala"] else floor_tint.lightened(0.08))
			var court_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", lime_tint, Vector3(1.0, 1.0, 1.0))
			var paver_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", lime_tint.lightened(0.12), Vector3(1.0, 1.0, 1.0))
			var border_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/temple_wall_bw2.png", lime_tint.darkened(0.18), Vector3(1.0, 1.0, 1.0))
			# Full continuous grounded Temple Courtyard Deck (NO floating mini-discs!)
			_add_beveled_slab(geometry_root, Vector3(15.6, 0.65, 22.0), Vector3(0.0, -0.34, 0.6), court_mat)
			# Carved low temple parapet ledges framing left, right & north perimeter edges
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(0.75, 0.72, 21.8), Vector3(side * 7.45, 0.34, 0.6), border_mat)
			_add_beveled_slab(geometry_root, Vector3(15.6, 0.84, 0.80), Vector3(0.0, 0.40, -10.2), border_mat)
			# Ceremonial inlaid flagstone processional walkway + 3 wide carved temple stairs up to the Summit Dais
			_add_beveled_slab(geometry_root, Vector3(3.8, 0.08, 10.6), Vector3(0.0, 0.02, 4.0), paver_mat)
			for si in range(3):
				var sy := 0.08 + float(si) * 0.08
				var sz := -0.6 - float(si) * 0.55
				_add_beveled_slab(geometry_root, Vector3(4.6, 0.10, 0.65), Vector3(0.0, sy, sz), paver_mat)
			# Raised Monumental Summit Altar Dais
			_add_cyl(geometry_root, 4.65, 4.95, 0.42, 48, Vector3(0.0, _boss_dais_y - 0.21, BOSS_DAIS_Z), border_mat)
			_add_cyl(geometry_root, 4.25, 4.42, 0.20, 48, Vector3(0.0, _boss_dais_y - 0.09, BOSS_DAIS_Z), paver_mat)
			if not flagship_altar.is_empty():
				_add_circular_altar_disc(geometry_root, flagship_altar, 4.05, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
			else:
				_add_glow_ring(geometry_root, 3.55, 3.72, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)
			# Authentic Spear Pillar / Sky Pillar Colonnade flanking the courtyard runway!
			var col_tex := "prop_sky_pillar_col.png" if active_species_id == "rayquaza" else ("prop_marble_pillar.png" if active_species_id in ["dialga", "palkia", "solgaleo", "lunala", "regigigas"] else "prop_spear_broken_col.png")
			for side: float in [-1.0, 1.0]:
				for cz: float in [5.6, 1.8, -2.0]:
					var cp := _add_hd2d_prop_sprite(geometry_root, col_tex, Vector3(side * 4.35, 1.80, cz), 3.70)
					if cp != null:
						cp.flip_h = (side > 0.0)
				_spawn_world_prop_sprite(geometry_root, "res://assets/props/carved_basalt_brazier.png", Vector3(side * 2.55, 0.0, 4.6), 1.25)
				_spawn_world_prop_sprite(geometry_root, "res://assets/props/carved_basalt_brazier.png", Vector3(side * 2.55, 0.0, 1.2), 1.25)

		"subterranean_cavern":
			# --- AUTHENTIC POKÉMON SUBTERRANEAN CAVERN (Cerulean Cave, Seafoam Islands, Whirl Islands, Marine Cave, Giant Chasm) ---
			var is_glacial := active_species_id in ["articuno", "regice", "kyurem", "uxie", "glaciopleur"]
			var water_tint := Color("#8CE6FF") if is_glacial else (Color("#3C8AC4") if active_species_id in ["kyogre", "lugia", "manaphy", "phione", "keldeo", "suicune", "tapu_fini", "walking_wake"] else Color("#4A5C9E"))
			var water_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/water_bw2.png", water_tint, Vector3(18.0, 18.0, 1.0), water_tint.lightened(0.18), 0.18)
			var cliff_tint := Color("#9CC4DE") if is_glacial else (Color("#645E88") if active_species_id == "mewtwo" else floor_tint.lightened(0.08))
			var cliff_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", cliff_tint, Vector3(1.0, 1.0, 1.0))
			var slate_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/ancient_basalt_arena.png", cliff_tint.lightened(0.24), Vector3(1.0, 1.0, 1.0))

			# 1. Continuous subterranean cavern water / ice lake basin
			_add_tiled_plane(geometry_root, Vector2(54.0, 54.0), Vector3(0.0, -0.38, -2.0), water_mat)
			# 2. Solid grounded rocky land causeway peninsula rising cleanly from the cavern water
			_add_beveled_slab(geometry_root, Vector3(4.0, 0.64, 12.2), Vector3(0.0, -0.32, 3.4), slate_mat)
			_add_beveled_slab(geometry_root, Vector3(4.8, 0.28, 12.4), Vector3(0.0, -0.38, 3.4), cliff_mat)
			# 3. Wide rugged rocky cavern battle island at BOSS_DAIS_Z
			_add_cyl(geometry_root, 4.75, 5.45, 0.92, 32, Vector3(0.0, _boss_dais_y - 0.46, BOSS_DAIS_Z), cliff_mat)
			_add_cyl(geometry_root, 4.30, 4.55, 0.24, 32, Vector3(0.0, _boss_dais_y - 0.11, BOSS_DAIS_Z), slate_mat)
			if not flagship_altar.is_empty():
				_add_circular_altar_disc(geometry_root, flagship_altar, 3.98, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
			else:
				_add_glow_ring(geometry_root, 3.35, 3.52, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)
			# 4. Rugged 3D terraced cavern cliff walls & rock formations enclosing the chamber sides & back!
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(5.4, 3.2, 24.0), Vector3(side * 9.8, 1.15, -1.5), cliff_mat)
				_add_beveled_slab(geometry_root, Vector3(3.2, 1.65, 22.0), Vector3(side * 6.8, 0.38, -1.8), cliff_mat)
				_spawn_world_prop_sprite(geometry_root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_a.png", Vector3(side * 3.8, -0.25, 5.2), 1.45, cliff_tint.lightened(0.25), side > 0.0)
				_spawn_world_prop_sprite(geometry_root, "res://assets/props/hd2d_architecture/mossy_basalt_boulder_b.png", Vector3(side * 4.5, -0.25, 1.2), 1.65, cliff_tint.lightened(0.20), side < 0.0)
				if is_glacial:
					_add_hd2d_prop_sprite(geometry_root, "prop_glacial_iceberg.png", Vector3(side * 5.6, 1.15, 2.6), 2.85)
				else:
					_add_hd2d_prop_sprite(geometry_root, "prop_amethyst_cluster.png", Vector3(side * 5.4, 0.95, 3.2), 2.25, accent.lerp(Color.WHITE, 0.35))
			# North cavern cliff back-wall (tall & wide to enclose the subterranean chamber cleanly!)
			_add_beveled_slab(geometry_root, Vector3(32.0, 7.2, 4.4), Vector3(0.0, 3.1, -13.2), cliff_mat)
			_add_beveled_slab(geometry_root, Vector3(22.0, 2.4, 3.2), Vector3(0.0, 0.75, -10.8), cliff_mat)

		"volcanic_bridge":
			# --- AUTHENTIC POKÉMON VOLCANIC CALDERA / INDUSTRIAL BRIDGE (Cave of Origin Magma, Stark Mountain, Mt. Ember, Power Plant) ---
			var is_electric := active_species_id in ["zapdos", "fulguiraptor", "conduit_fossil", "thundurus_incarnate", "sandy_shocks", "raging_bolt", "zeraora"]
			var sea_mat: StandardMaterial3D
			if is_electric:
				sea_mat = _make_bw2_tile_mat("res://assets/tiles/bw2/lab_obsidian_deck.png", Color("#1C243A"), Vector3(16.0, 16.0, 1.0), Color("#3868A8"), 0.18)
			else:
				sea_mat = _make_bw2_tile_mat("res://assets/tiles/bw2/lava_fissure_hd2d.png", Color("#FF8844"), Vector3(14.0, 14.0, 1.0), Color("#FF5A1A"), 0.72)
			var cliff_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color("#3C3444") if is_electric else Color("#4A2C26"), Vector3(1.0, 1.0, 1.0))
			var bridge_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/ancient_basalt_arena.png", Color("#565C74") if is_electric else Color("#58423C"), Vector3(1.0, 1.0, 1.0))

			# 1. Continuous molten magma sea / subterranean turbine floor
			_add_tiled_plane(geometry_root, Vector2(54.0, 54.0), Vector3(0.0, -0.46, -2.0), sea_mat)
			# 2. Sturdy continuous carved volcanic stone causeway bridge with bronze guard curbs
			_add_beveled_slab(geometry_root, Vector3(3.8, 0.72, 12.6), Vector3(0.0, -0.36, 3.2), bridge_mat)
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(0.32, 0.28, 12.6), Vector3(side * 1.92, 0.10, 3.2), trim_mat)
				for bz: float in [6.2, 3.4, 0.6]:
					_spawn_world_prop_sprite(geometry_root, "res://assets/props/carved_basalt_brazier.png", Vector3(side * 2.05, 0.14, bz), 1.25)
			# 3. Wide volcanic basalt battle plateau at BOSS_DAIS_Z
			_add_cyl(geometry_root, 4.75, 5.45, 0.96, 16, Vector3(0.0, _boss_dais_y - 0.48, BOSS_DAIS_Z), cliff_mat)
			_add_cyl(geometry_root, 4.30, 4.55, 0.22, 16, Vector3(0.0, _boss_dais_y - 0.10, BOSS_DAIS_Z), bridge_mat)
			if not flagship_altar.is_empty():
				_add_circular_altar_disc(geometry_root, flagship_altar, 4.02, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
			else:
				_add_circular_altar_disc(geometry_root, "altar_terra_cave.png" if not is_electric else "altar_power_plant.png", 3.85, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), Color("#FF9B5A") if not is_electric else Color("#A8E6FF"))
			# 4. Surrounding 3D caldera cliffs framing left, right, and north horizon
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(6.4, 4.2, 26.0), Vector3(side * 10.6, 1.60, -1.5), cliff_mat)
				_add_beveled_slab(geometry_root, Vector3(3.4, 1.8, 22.0), Vector3(side * 7.4, 0.40, -2.2), cliff_mat)
			_add_beveled_slab(geometry_root, Vector3(32.0, 7.2, 4.4), Vector3(0.0, 3.0, -13.0), cliff_mat)

		"ocean_island":
			# --- AUTHENTIC POKÉMON COASTAL / MYTHICAL ISLAND (Birth Island, Southern Island, Fullmoon/Newmoon, Wishmaker Hill) ---
			_boss_dais_y = 0.22
			var sea_tint := Color("#1E3056") if active_species_id in ["darkrai", "cresselia", "jirachi"] else Color("#3688C4")
			var sea_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/water_bw2.png", sea_tint, Vector3(22.0, 22.0, 1.0), sea_tint.lightened(0.18), 0.12)
			var dock_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/bridge_planks_bw2.png", Color("#B89872"), Vector3(1.0, 1.0, 1.0))
			var land_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/ancient_basalt_arena.png", Color("#4A4C58"), Vector3(1.0, 1.0, 1.0)) if active_species_id == "deoxys" else _make_bw2_tile_mat("res://assets/tiles/bw2/lush_grass_hd2d.png", Color("#98CC86") if active_species_id in ["latias", "latios", "victini"] else Color("#668A7A"), Vector3(2.2, 2.2, 1.0))
			var cliff_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", Color("#565864") if active_species_id == "deoxys" else Color("#787464"), Vector3(1.0, 1.0, 1.0))

			# 1. Expansive shimmering open ocean
			_add_tiled_plane(geometry_root, Vector2(64.0, 64.0), Vector3(0.0, -0.34, -2.0), sea_mat)
			# 2. Grounded timber/stone arrival pier extending from PLAYER_START_Z onto the island
			_add_beveled_slab(geometry_root, Vector3(3.4, 0.36, 10.6), Vector3(0.0, -0.16, 4.0), dock_mat)
			if use_stepping_tiles:
				var isl_steps: Array[float] = [4.6, 3.0, 1.4, -0.2, -1.8]
				for i in range(isl_steps.size()):
					var sz_val := isl_steps[i]
					var st_root := Node3D.new()
					st_root.name = "SteppingIsland_%d" % i
					var start_hidden := (i >= 2)
					st_root.position = Vector3(0.0, -0.14 if start_hidden else 0.03, sz_val)
					st_root.scale = Vector3(0.65, 0.65, 0.65) if start_hidden else Vector3.ONE
					st_root.visible = not start_hidden
					geometry_root.add_child(st_root)
					var rune_m := _make_bw2_tile_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", Color("#DCE4EC"), Vector3(1.0, 1.0, 1.0), accent, 0.25)
					_add_beveled_slab(st_root, Vector3(2.15, 0.07, 0.88), Vector3(0.0, 0.0, 0.0), rune_m)
					_stepping_tiles.append({ "node": st_root, "z": sz_val, "target_y": 0.03, "materialized": not start_hidden })
			# 3. Grounded Island Plateau
			if active_species_id == "deoxys":
				# Birth Island: Iconic large grounded dark-slate triangular island rising from the sea!
				var tri_plinth := _add_cyl(geometry_root, 6.2, 6.8, 0.62, 3, Vector3(0.0, _boss_dais_y - 0.31, BOSS_DAIS_Z + 0.35), cliff_mat, Vector3(0.0, 180.0, 0.0))
				tri_plinth.name = "BirthIslandTriangularPlinth"
				_add_cyl(geometry_root, 5.55, 5.75, 0.14, 3, Vector3(0.0, _boss_dais_y - 0.06, BOSS_DAIS_Z + 0.35), land_mat, Vector3(0.0, 180.0, 0.0))
				if not flagship_altar.is_empty():
					_add_circular_altar_disc(geometry_root, flagship_altar, 4.18, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z))
			else:
				_add_cyl(geometry_root, 6.4, 7.2, 0.62, 48, Vector3(0.0, _boss_dais_y - 0.31, BOSS_DAIS_Z), cliff_mat)
				_add_cyl(geometry_root, 5.9, 6.1, 0.16, 48, Vector3(0.0, _boss_dais_y - 0.06, BOSS_DAIS_Z), land_mat)
				if not flagship_altar.is_empty():
					_add_circular_altar_disc(geometry_root, flagship_altar, 3.85, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
				for side: float in [-1.0, 1.0]:
					_spawn_hd2d_tree(geometry_root, Vector3(side * 4.8, _boss_dais_y, BOSS_DAIS_Z - 1.6), "palm" if active_species_id in ["latias", "latios"] else "pine", 1.15, Color.WHITE, side > 0.0)
					_spawn_world_prop_sprite(geometry_root, "res://assets/props/hd2d_architecture/carved_stone_lantern_body.png", Vector3(side * 2.1, 0.02, 5.2), 1.25)

		"pagoda_rooftop":
			# --- AUTHENTIC POKÉMON BELL TOWER SUNSET PAGODA ROOFTOP (Ho-Oh) ---
			var wood_mat := _make_pixel_mat("wood_plank_grain", Color("#8C3A28") if active_species_id == "ho_oh" else Color("#4C2A3E"), Vector3(2.8, 2.8, 1.0))
			var roof_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/terracotta_roof_hd2d.png", Color("#C88A38") if active_species_id == "ho_oh" else Color("#5A3E68"), Vector3(1.5, 1.5, 1.0))
			var gold_trim_mat := _make_pixel_mat("bronze_riveted_band", Color("#D8A642"), Vector3(2.0, 1.0, 1.0), true)
			# Sprawling lacquered wood pagoda rooftop deck + sloped shingle roof eaves on both sides!
			_add_beveled_slab(geometry_root, Vector3(11.6, 0.54, 21.0), Vector3(0.0, -0.27, 0.6), wood_mat)
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(3.8, 0.34, 22.0), Vector3(side * 7.2, -0.65, 0.6), roof_mat, Vector3(0.0, 0.0, side * -18.0))
				_add_beveled_slab(geometry_root, Vector3(0.28, 0.85, 20.6), Vector3(side * 5.65, 0.42, 0.6), gold_trim_mat)
				for lz: float in [5.4, 1.8, -1.8]:
					_spawn_world_prop_sprite(geometry_root, "res://assets/props/hd2d_architecture/carved_stone_lantern_body.png", Vector3(side * 3.1, 0.0, lz), 1.40)
			# Raised golden Bell Tower Perch Dais
			_add_cyl(geometry_root, 4.55, 4.95, 0.56, 48, Vector3(0.0, _boss_dais_y - 0.28, BOSS_DAIS_Z), gold_trim_mat)
			if not flagship_altar.is_empty():
				_add_circular_altar_disc(geometry_root, flagship_altar, 4.18, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
			else:
				_add_glow_ring(geometry_root, 3.25, 3.42, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)

		"interior_sanctum":
			# --- AUTHENTIC POKÉMON INDOOR SANCTUARY / LAB / TOWER CHAMBER (Dragonspiral, Old Chateau, P2 Lab, Aether Lab, Team Flare HQ) ---
			var is_wood := active_species_id in ["rotom", "meloetta", "magearna"]
			var is_lab := active_species_id in ["genesect", "type_null", "silvally", "xerneas", "yveltal", "eternatus", "armored_mewtwo"]
			var floor_mat: StandardMaterial3D
			var wall_mat: StandardMaterial3D
			if is_wood:
				floor_mat = _make_pixel_mat("wood_plank_grain", Color("#644430"), Vector3(4.0, 4.0, 1.0))
				wall_mat = _make_bw2_tile_mat("res://assets/tiles/bw2/temple_wall_bw2.png", Color("#4E3A34"), Vector3(1.0, 1.0, 1.0))
			elif is_lab:
				floor_mat = _make_bw2_tile_mat("res://assets/tiles/bw2/lab_obsidian_deck.png", floor_tint.lightened(0.28), Vector3(3.0, 3.0, 1.0))
				wall_mat = _make_bw2_tile_mat("res://assets/tiles/bw2/lab_obsidian_deck.png", floor_tint.darkened(0.12), Vector3(1.5, 1.5, 1.0))
			else:
				floor_mat = _make_bw2_tile_mat("res://assets/tiles/bw2/carved_masonry_hd2d.png", floor_tint.lightened(0.15), Vector3(2.0, 2.0, 1.0))
				wall_mat = _make_bw2_tile_mat("res://assets/tiles/bw2/temple_wall_bw2.png", floor_tint.darkened(0.10), Vector3(1.0, 1.0, 1.0))

			# Continuous enclosed chamber floor + real 3D perimeter interior walls!
			_add_beveled_slab(geometry_root, Vector3(15.2, 0.50, 22.0), Vector3(0.0, -0.25, 0.4), floor_mat)
			_add_beveled_slab(geometry_root, Vector3(16.0, 4.8, 0.85), Vector3(0.0, 2.35, -10.4), wall_mat)
			_add_beveled_slab(geometry_root, Vector3(15.6, 0.26, 0.95), Vector3(0.0, 0.14, -9.95), trim_mat)
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(0.85, 4.8, 22.4), Vector3(side * 7.65, 2.35, 0.4), wall_mat)
				_add_beveled_slab(geometry_root, Vector3(0.95, 0.24, 22.0), Vector3(side * 7.20, 0.12, 0.4), trim_mat)
				for pz: float in [5.4, 1.6, -2.2]:
					_add_cyl(geometry_root, 0.34, 0.40, 4.6, 12, Vector3(side * 6.75, 2.30, pz), trim_mat)
			# Ceremonial carpet runner + wide steps onto the raised Boss Chamber Dais
			var carpet_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/stone_ruin_bw2.png", accent.darkened(0.45), Vector3(1.0, 1.0, 1.0))
			_add_beveled_slab(geometry_root, Vector3(3.4, 0.05, 10.4), Vector3(0.0, 0.02, 3.8), carpet_mat)
			_add_beveled_slab(geometry_root, Vector3(4.2, 0.12, 0.72), Vector3(0.0, 0.12, -0.9), trim_mat)
			_add_cyl(geometry_root, 4.45, 4.85, 0.56, 48, Vector3(0.0, _boss_dais_y - 0.28, BOSS_DAIS_Z), floor_mat if is_wood else dais_mat)
			if not flagship_altar.is_empty():
				_add_circular_altar_disc(geometry_root, flagship_altar, 4.10, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
			else:
				_add_glow_ring(geometry_root, 3.20, 3.38, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)

		_:
			# --- AUTHENTIC POKÉMON DISTORTION WORLD / COSMIC VOID ("distortion_void") ---
			# Faceted polygonal dark-obsidian rock ledges (NOT smooth pink-ringed cartoon pancakes!)
			var basalt_mat := _make_bw2_tile_mat("res://assets/tiles/bw2/cliff_rock_bw2.png", floor_tint.darkened(0.08), Vector3(1.2, 1.2, 1.0))
			var obsidian_top := _make_bw2_tile_mat("res://assets/tiles/bw2/ancient_basalt_arena.png", floor_tint.lightened(0.14), Vector3(1.2, 1.2, 1.0))
			var crack_trim := _make_pixel_mat("crystal_faceted_amber", accent, Vector3.ONE, false, accent, 0.85)
			# Grounded entry basalt plateau with subtle crystalline obelisk markers (no floating curved fence arcs!)
			_add_cyl(geometry_root, 2.75, 2.05, 0.68, 8, Vector3(0.0, -0.34, PLAYER_START_Z + 0.5), basalt_mat, Vector3(0.0, 22.5, 0.0))
			_add_cyl(geometry_root, 2.50, 2.60, 0.12, 8, Vector3(0.0, -0.04, PLAYER_START_Z + 0.5), obsidian_top, Vector3(0.0, 22.5, 0.0))
			for side: float in [-1.0, 1.0]:
				_add_beveled_slab(geometry_root, Vector3(0.36, 0.95, 0.36), Vector3(side * 2.05, 0.46, PLAYER_START_Z - 0.15), basalt_mat, Vector3(0.0, 22.5, 0.0))
				_add_beveled_slab(geometry_root, Vector3(0.24, 0.16, 0.24), Vector3(side * 2.05, 1.00, PLAYER_START_Z - 0.15), crack_trim, Vector3(0.0, 45.0, 0.0))
			# Faceted stepping basalt slabs materializing out of the void ahead of the player
			var d_steps: Array[float] = [4.6, 3.0, 1.4, -0.2, -1.8]
			for i in range(d_steps.size()):
				var sz_val := d_steps[i]
				var st_root := Node3D.new()
				st_root.name = "SteppingIsland_%d" % i
				var start_hidden := (i >= 2)
				st_root.position = Vector3(sin(float(i) * 0.9) * 0.35, -1.5 if start_hidden else 0.0, sz_val)
				st_root.scale = Vector3(0.30, 0.30, 0.30) if start_hidden else Vector3.ONE
				st_root.visible = not start_hidden
				geometry_root.add_child(st_root)
				_add_beveled_slab(st_root, Vector3(2.45, 0.42, 1.22), Vector3(0.0, -0.21, 0.0), basalt_mat)
				_add_beveled_slab(st_root, Vector3(2.15, 0.08, 0.98), Vector3(0.0, 0.02, 0.0), obsidian_top)
				for side: float in [-1.0, 1.0]:
					_add_beveled_slab(st_root, Vector3(0.10, 0.10, 1.04), Vector3(side * 1.12, 0.02, 0.0), crack_trim)
				_stepping_tiles.append({ "node": st_root, "z": sz_val, "target_y": 0.0, "materialized": not start_hidden })
			# Monumental faceted 8-sided Distortion Sanctuary Plateau at BOSS_DAIS_Z
			_add_cyl(geometry_root, 4.65, 3.45, 1.05, 8, Vector3(0.0, _boss_dais_y - 0.53, BOSS_DAIS_Z), basalt_mat, Vector3(0.0, 22.5, 0.0))
			_add_cyl(geometry_root, 4.25, 4.45, 0.22, 8, Vector3(0.0, _boss_dais_y - 0.11, BOSS_DAIS_Z), obsidian_top, Vector3(0.0, 22.5, 0.0))
			if not flagship_altar.is_empty():
				_add_circular_altar_disc(geometry_root, flagship_altar, 3.92, Vector3(0.0, _boss_dais_y + 0.015, BOSS_DAIS_Z), altar_tint)
			else:
				_add_glow_ring(geometry_root, 3.30, 3.46, Vector3(0.0, _boss_dais_y + 0.02, BOSS_DAIS_Z), accent)


# ==============================================================================
# SPECIES-UNIQUE HD-2D PROP KIT SPAWNER (ZERO BLOCKY 3D CUBES!)
# ==============================================================================

func _build_prop_kit(kit: Array[String]) -> void:
	var accent := _pal_color("accent_glow", Color("#FFBE3B"))
	var floor_tint := _pal_color("floor_tint", Color("#6A6474"))

	# 4 Flagship Handcrafted 16-Bit HD-2D Legendary Biome Set-Pieces!
	if active_species_id in FLAGSHIP_BIOME_SPECIES:
		_build_flagship_hd2d_biome(active_species_id)
		return

	# Non-flagship Canon Domains: organic, non-blocky pixel-art props in horseshoe framing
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


func _build_flagship_hd2d_biome(species_key: String) -> void:
	var dais_y := _boss_dais_y
	var dais_z := BOSS_DAIS_Z

	match species_key:
		"rayquaza":
			# --- SKY PILLAR SUMMIT ---
			# 1. Twin slender handcrafted carved jade & dragon-relief foreground temple columns framing left & right cleanly!
			for side: float in [-1.0, 1.0]:
				var col_sp := _add_hd2d_prop_sprite(props_root, "prop_sky_pillar_col.png", Vector3(side * 3.35, dais_y + 1.85, dais_z + 1.05), 3.90)
				if col_sp != null:
					col_sp.flip_h = (side > 0.0)
					_spawned_prop_count += 1

			# 2. Organic handcrafted floating mossy limestone sky-island crags drifting gracefully in the storm clouds!
			var crag_specs: Array[Array] = [
				[Vector3(-3.45, dais_y + 2.05, dais_z - 1.65), 1.48, 0.0, false],
				[Vector3(3.45, dais_y + 2.25, dais_z - 1.95), 1.62, 2.1, true],
				[Vector3(-4.55, dais_y + 3.05, dais_z - 3.65), 1.18, 1.2, true],
				[Vector3(4.55, dais_y + 1.35, dais_z - 0.95), 1.12, 3.6, false],
			]
			for cs in crag_specs:
				var sp := _add_hd2d_prop_sprite(props_root, "prop_sky_floating_crag.png", cs[0] as Vector3, float(cs[1]))
				if sp != null:
					sp.flip_h = bool(cs[3])
					_animated_props.append({ "node": sp, "kind": "float", "base_y": sp.position.y, "phase": float(cs[2]), "speed": 1.15 })
					_spawned_prop_count += 1

			# 3. Radiant volumetric golden-emerald sunlight shafts pouring down through the storm vortex!
			for b_spec: Array in [
				[Vector3(0.0, dais_y + 2.75, dais_z - 0.65), 6.2, Color(0.88, 1.0, 0.82, 0.28), Vector3(0.0, 0.0, 0.0)],
				[Vector3(-1.35, dais_y + 2.95, dais_z - 1.20), 6.4, Color(0.68, 1.0, 0.88, 0.18), Vector3(0.0, 0.0, -14.0)],
				[Vector3(1.35, dais_y + 2.95, dais_z - 1.20), 6.4, Color(1.0, 0.96, 0.72, 0.18), Vector3(0.0, 0.0, 14.0)],
			]:
				var bm := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", b_spec[0] as Vector3, float(b_spec[1]), b_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, b_spec[3] as Vector3)
				if bm != null:
					_animated_props.append({ "node": bm, "kind": "pulse_alpha", "base_y": (b_spec[2] as Color).a, "phase": bm.position.x, "speed": 1.4 })

			# 4. Subtle drifting emerald mist wisps around the dragon-altar perimeter
			for side: float in [-1.0, 1.0]:
				var mist := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.55, dais_y + 0.34, dais_z + 0.45), 0.76, Color(0.55, 0.98, 0.86, 0.16), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if mist != null:
					_animated_props.append({ "node": mist, "kind": "float", "base_y": mist.position.y, "phase": side * 1.5, "speed": 1.6 })

		"giratina":
			# --- DISTORTION WORLD ---
			# 1. Towering handcrafted obsidian crystalline spire monoliths framing left & right cleanly!
			for side: float in [-1.0, 1.0]:
				var mono := _add_hd2d_prop_sprite(props_root, "prop_distortion_monolith.png", Vector3(side * 3.35, dais_y + 1.85, dais_z + 1.05), 3.90)
				if mono != null:
					mono.flip_h = (side > 0.0)
					_spawned_prop_count += 1

			# 2. Handcrafted floating shattered obsidian & amethyst antimatter crags!
			var d_crags: Array[Array] = [
				[Vector3(-3.35, dais_y + 2.05, dais_z - 1.45), 1.65, 0.4, false, 0.0],
				[Vector3(3.35, dais_y + 2.20, dais_z - 1.75), 1.72, 2.5, true, 0.0],
				[Vector3(-4.35, dais_y + 3.05, dais_z - 3.30), 1.28, 1.6, true, 0.0],
				[Vector3(4.35, dais_y + 1.30, dais_z - 0.80), 1.22, 3.9, false, 0.0],
			]
			for dc in d_crags:
				var sp := _add_hd2d_prop_sprite(props_root, "prop_distortion_crag.png", dc[0] as Vector3, float(dc[1]), Color.WHITE, BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(dc[4])))
				if sp != null:
					sp.flip_h = bool(dc[3])
					_animated_props.append({ "node": sp, "kind": "float", "base_y": sp.position.y, "phase": float(dc[2]), "speed": 1.35 })
					_spawned_prop_count += 1

			# 3. Periodic crimson void lightning OmniLight3D pulse
			_lightning_flash_light = OmniLight3D.new()
			_lightning_flash_light.name = "DistortionCrimsonLightning"
			_lightning_flash_light.position = Vector3(0.0, dais_y + 4.4, dais_z - 2.2)
			_lightning_flash_light.light_color = Color("#FF3B6B")
			_lightning_flash_light.light_energy = 1.6
			_lightning_flash_light.omni_range = 16.0
			props_root.add_child(_lightning_flash_light)

		"arceus":
			# --- HALL OF ORIGIN ---
			# 1. Twin graceful handcrafted fluted ivory-marble & gilded-gold temple columns framing left & right!
			for side: float in [-1.0, 1.0]:
				var mpil := _add_hd2d_prop_sprite(props_root, "prop_marble_pillar.png", Vector3(side * 3.35, dais_y + 1.85, dais_z + 1.05), 3.95)
				if mpil != null:
					mpil.flip_h = (side > 0.0)
					_spawned_prop_count += 1

			# 2. Radiant volumetric Pillar of Creation light pouring softly down onto Arceus
			var creation_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.85), 6.5, Color(1.0, 0.96, 0.78, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if creation_beam != null:
				_animated_props.append({ "node": creation_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.3 })

			# 3. 18 ORNATE BEVELED GOLD-FRAMED ELEMENTAL TABLETS ORBITING IN A REGAL SEMICIRCULAR HALO
			var plates_holder := Node3D.new()
			plates_holder.name = "CanonProp_orbiting_plates_18"
			plates_holder.position = Vector3(0.0, dais_y + 1.05, dais_z - 0.70)
			props_root.add_child(plates_holder)
			_spawned_prop_count += 1
			for pi in range(18):
				var frac := float(pi) / 17.0
				var ang := lerpf(deg_to_rad(-172.0), deg_to_rad(-8.0), frac)
				var rx := 2.65
				var ry := 1.12
				var px := cos(ang) * rx
				var py := -sin(ang) * ry
				var pz := -absf(cos(ang)) * 0.30
				var p_sp := _add_hd2d_prop_sprite(plates_holder, "plate_%02d.png" % pi, Vector3(px, py, pz), 0.34, Color(1.02, 1.02, 1.02, 1.0))
				if p_sp != null:
					_animated_props.append({ "node": p_sp, "kind": "float", "base_y": py, "phase": float(pi) * 0.42, "speed": 2.1 })

		"mewtwo":
			# --- CERULEAN CAVE ---
			# 1. Towering organic amethyst/magenta crystal clusters framing left & right cavern edges!
			var crystal_specs: Array[Array] = [
				[Vector3(-2.72, dais_y + 1.15, dais_z + 2.65), 3.45, false],
				[Vector3(2.72, dais_y + 1.15, dais_z + 2.65), 3.45, true],
				[Vector3(-3.45, dais_y + 1.12, dais_z - 1.15), 2.85, true],
				[Vector3(3.45, dais_y + 1.12, dais_z - 1.15), 2.85, false],
			]
			for cs in crystal_specs:
				var csp := _add_hd2d_prop_sprite(props_root, "prop_amethyst_cluster.png", cs[0] as Vector3, float(cs[1]))
				if csp != null:
					csp.flip_h = bool(cs[2])
					_spawned_prop_count += 1

			# 2. Telekinetically suspended jagged rock shards hovering around the arena!
			var shard_specs: Array[Array] = [
				[Vector3(-2.75, dais_y + 2.35, dais_z - 0.55), 0.88, 0.3],
				[Vector3(2.80, dais_y + 2.55, dais_z - 0.85), 0.94, 2.2],
				[Vector3(-1.85, dais_y + 3.05, dais_z - 1.95), 0.74, 1.4],
				[Vector3(1.95, dais_y + 2.90, dais_z - 1.85), 0.78, 3.8],
			]
			for ss in shard_specs:
				var rsp := _add_hd2d_prop_sprite(props_root, "prop_psychic_rock_shard.png", ss[0] as Vector3, float(ss[1]))
				if rsp != null:
					_animated_props.append({ "node": rsp, "kind": "float", "base_y": rsp.position.y, "phase": float(ss[2]), "speed": 1.85 })
					_spawned_prop_count += 1

			# 3. Crisp crackling electric-violet psychic energy arcs framing Mewtwo's raised hand & aura (zero clutter!)
			for a_spec: Array in [
				[Vector3(0.95, dais_y + 2.15, dais_z + 0.30), 0.68, Vector3(0.0, 0.0, -28.0), 1.4],
				[Vector3(-1.05, dais_y + 1.55, dais_z + 0.30), 0.64, Vector3(0.0, 0.0, 24.0), 0.0],
			]:
				var asp := _add_hd2d_prop_sprite(props_root, "prop_psychic_arc.png", a_spec[0] as Vector3, float(a_spec[1]), Color(0.94, 0.66, 1.0, 0.78), BaseMaterial3D.BILLBOARD_DISABLED, true, a_spec[2] as Vector3)
				if asp != null:
					_animated_props.append({ "node": asp, "kind": "flicker", "base_y": 0.78, "phase": float(a_spec[3]), "speed": 7.5 })

		"groudon":
			# --- CAVE OF ORIGIN / TERRA CAVE (HOENN) ---
			# Twin jagged basalt spires framing outer foreground + smoking volcanic magma vents + harsh golden-red drought shafts!
			for side: float in [-1.0, 1.0]:
				var b_sp := _add_hd2d_prop_sprite(props_root, "prop_distortion_monolith.png", Vector3(side * 3.05, dais_y + 1.38, dais_z + 2.95), 4.45, Color("#E89258"))
				if b_sp != null:
					b_sp.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var vent := _add_hd2d_prop_sprite(props_root, "prop_magma_vent.png", Vector3(side * 2.85, dais_y + 0.64, dais_z - 1.25), 1.38)
				if vent != null:
					vent.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var vent_far := _add_hd2d_prop_sprite(props_root, "prop_magma_vent.png", Vector3(side * 3.70, dais_y + 0.78, dais_z - 2.35), 1.65)
				if vent_far != null:
					vent_far.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			for b_spec: Array in [
				[Vector3(0.0, dais_y + 2.90, dais_z - 0.75), 6.4, Color(1.0, 0.62, 0.24, 0.34), Vector3(0.0, 0.0, 0.0)],
				[Vector3(-1.35, dais_y + 3.00, dais_z - 1.25), 6.2, Color(1.0, 0.45, 0.16, 0.22), Vector3(0.0, 0.0, -14.0)],
				[Vector3(1.35, dais_y + 3.00, dais_z - 1.25), 6.2, Color(1.0, 0.74, 0.30, 0.22), Vector3(0.0, 0.0, 14.0)],
			]:
				var bm := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", b_spec[0] as Vector3, float(b_spec[1]), b_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, b_spec[3] as Vector3)
				if bm != null:
					_animated_props.append({ "node": bm, "kind": "pulse_alpha", "base_y": (b_spec[2] as Color).a, "phase": bm.position.x, "speed": 1.6 })

		"kyogre":
			# --- CAVE OF ORIGIN / MARINE CAVE (HOENN) ---
			# Bioluminescent aqua sea-cavern coral crystals + soft translucent waterfall spray mist + abyssal blue light shafts!
			for side: float in [-1.0, 1.0]:
				var coral_fg := _add_hd2d_prop_sprite(props_root, "prop_amethyst_cluster.png", Vector3(side * 2.82, dais_y + 1.15, dais_z + 2.65), 3.25, Color("#56E2FF"))
				if coral_fg != null:
					coral_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var spray := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(side * 2.75, dais_y + 0.62, dais_z - 2.15), 1.55, Color(0.68, 0.94, 1.0, 0.38), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if spray != null:
					spray.flip_h = (side > 0.0)
					_animated_props.append({ "node": spray, "kind": "float", "base_y": spray.position.y, "phase": side * 1.4, "speed": 2.4 })
					_spawned_prop_count += 1
			var rear_spray := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(0.0, dais_y + 0.72, dais_z - 2.65), 1.85, Color(0.75, 0.96, 1.0, 0.36), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if rear_spray != null:
				_animated_props.append({ "node": rear_spray, "kind": "float", "base_y": rear_spray.position.y, "phase": 0.4, "speed": 2.8 })
				_spawned_prop_count += 1
			for b_spec: Array in [
				[Vector3(0.0, dais_y + 2.85, dais_z - 0.75), 6.2, Color(0.32, 0.86, 1.0, 0.30), Vector3(0.0, 0.0, 0.0)],
				[Vector3(-1.35, dais_y + 2.95, dais_z - 1.25), 6.2, Color(0.24, 0.72, 1.0, 0.22), Vector3(0.0, 0.0, -12.0)],
				[Vector3(1.35, dais_y + 2.95, dais_z - 1.25), 6.2, Color(0.24, 0.72, 1.0, 0.22), Vector3(0.0, 0.0, 12.0)],
			]:
				var bm := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", b_spec[0] as Vector3, float(b_spec[1]), b_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, b_spec[3] as Vector3)
				if bm != null:
					_animated_props.append({ "node": bm, "kind": "pulse_alpha", "base_y": (b_spec[2] as Color).a, "phase": bm.position.x, "speed": 1.5 })

		"dialga", "palkia":
			# --- SPEAR PILLAR (SINNOH) ---
			# Ancient Greco-Roman broken fluted marble columns + overhead Temporal / Spatial Rift!
			for side: float in [-1.0, 1.0]:
				var fg_col := _add_hd2d_prop_sprite(props_root, "prop_marble_pillar.png", Vector3(side * 3.35, dais_y + 1.85, dais_z + 1.05), 3.95, Color(0.95, 0.96, 1.0))
				if fg_col != null:
					fg_col.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var bg_col := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 3.45, dais_y + 1.62, dais_z - 1.50), 3.35, Color(0.92, 0.94, 1.0))
				if bg_col != null:
					bg_col.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			if species_key == "dialga":
				var time_ring := _add_hd2d_prop_sprite(props_root, "prop_temporal_rift_ring.png", Vector3(0.0, dais_y + 2.92, dais_z - 1.35), 2.75, Color(0.55, 0.92, 1.0, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if time_ring != null:
					_animated_props.append({ "node": time_ring, "kind": "spin_z", "base_y": time_ring.position.y, "phase": 0.0, "speed": 0.55 })
					_spawned_prop_count += 1
				var d_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.85), 6.2, Color(0.45, 0.88, 1.0, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if d_beam != null:
					_animated_props.append({ "node": d_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.6 })
			else:
				var sp_rift := _add_hd2d_prop_sprite(props_root, "prop_spatial_fracture.png", Vector3(0.0, dais_y + 2.92, dais_z - 1.35), 2.85, Color(1.0, 0.56, 0.98, 0.90), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if sp_rift != null:
					_animated_props.append({ "node": sp_rift, "kind": "flicker", "base_y": 0.90, "phase": 0.0, "speed": 4.2 })
					_spawned_prop_count += 1
				for side: float in [-1.0, 1.0]:
					var side_f := _add_hd2d_prop_sprite(props_root, "prop_spatial_fracture.png", Vector3(side * 2.05, dais_y + 2.45, dais_z - 1.75), 1.45, Color(0.95, 0.45, 1.0, 0.72), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * 18.0))
					if side_f != null:
						_animated_props.append({ "node": side_f, "kind": "flicker", "base_y": 0.72, "phase": side * 1.3, "speed": 5.2 })
				var p_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.85), 6.2, Color(0.96, 0.50, 1.0, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if p_beam != null:
					_animated_props.append({ "node": p_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.6 })

		"lugia":
			# --- WHIRL ISLANDS — DEEPEST CHAMBER (JOHTO) ---
			# Soft translucent crashing waterfall mist behind the mossy stone altar + wet silver-slate cavern columns & skylight!
			for side: float in [-1.0, 1.0]:
				var rock_col := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 2.84, dais_y + 1.35, dais_z + 2.95), 4.55, Color("#3E5B76"))
				if rock_col != null:
					rock_col.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var w_spray := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(side * 2.30, dais_y + 0.60, dais_z - 2.25), 1.65, Color(0.80, 0.94, 1.0, 0.40), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if w_spray != null:
					w_spray.flip_h = (side > 0.0)
					_animated_props.append({ "node": w_spray, "kind": "float", "base_y": w_spray.position.y, "phase": side * 1.1, "speed": 2.6 })
					_spawned_prop_count += 1
			var center_spray := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(0.0, dais_y + 0.74, dais_z - 2.55), 2.05, Color(0.88, 0.96, 1.0, 0.44), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if center_spray != null:
				_animated_props.append({ "node": center_spray, "kind": "float", "base_y": center_spray.position.y, "phase": 0.2, "speed": 3.0 })
				_spawned_prop_count += 1
			var l_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.4, Color(0.76, 0.92, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if l_beam != null:
				_animated_props.append({ "node": l_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.3 })

		"ho_oh":
			# --- BELL TOWER / TIN TOWER ROOFTOP (JOHTO) ---
			# Curved golden-tiled Ecruteak pagoda eaves framing the outer corners cleanly + drifting autumn crimson maple leaves + sunset sunbeams!
			for side: float in [-1.0, 1.0]:
				var eave := _add_hd2d_prop_sprite(props_root, "prop_pagoda_eave.png", Vector3(side * 3.38, dais_y + 1.38, dais_z + 2.35), 2.35)
				if eave != null:
					eave.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			var leaf_specs: Array[Array] = [
				[Vector3(-2.35, dais_y + 2.60, dais_z - 0.65), 0.56, 0.2, -18.0],
				[Vector3(2.25, dais_y + 2.45, dais_z - 0.85), 0.52, 1.7, 22.0],
				[Vector3(-1.45, dais_y + 1.75, dais_z + 0.55), 0.44, 2.9, 14.0],
				[Vector3(1.65, dais_y + 3.05, dais_z - 1.35), 0.48, 0.9, -26.0],
				[Vector3(-2.95, dais_y + 1.40, dais_z - 1.45), 0.54, 3.8, 12.0],
				[Vector3(2.85, dais_y + 1.65, dais_z - 1.55), 0.50, 4.6, -15.0],
			]
			for lf in leaf_specs:
				var lsp := _add_hd2d_prop_sprite(props_root, "prop_autumn_maple_leaf.png", lf[0] as Vector3, float(lf[1]), Color.WHITE, BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(lf[3])))
				if lsp != null:
					_animated_props.append({ "node": lsp, "kind": "float", "base_y": lsp.position.y, "phase": float(lf[2]), "speed": 1.65 })
					_spawned_prop_count += 1
			for b_spec: Array in [
				[Vector3(0.0, dais_y + 2.90, dais_z - 0.80), 6.4, Color(1.0, 0.88, 0.52, 0.34), Vector3(0.0, 0.0, 0.0)],
				[Vector3(-1.25, dais_y + 3.00, dais_z - 1.20), 6.2, Color(1.0, 0.72, 0.46, 0.22), Vector3(0.0, 0.0, -14.0)],
				[Vector3(1.25, dais_y + 3.00, dais_z - 1.20), 6.2, Color(1.0, 0.92, 0.58, 0.22), Vector3(0.0, 0.0, 14.0)],
			]:
				var bm := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", b_spec[0] as Vector3, float(b_spec[1]), b_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, b_spec[3] as Vector3)
				if bm != null:
					_animated_props.append({ "node": bm, "kind": "pulse_alpha", "base_y": (b_spec[2] as Color).a, "phase": bm.position.x, "speed": 1.3 })

		"articuno", "kyurem":
			# --- SEAFOAM ISLANDS BASEMENT (ARTICUNO) & GIANT CHASM INNER CAVE (KYUREM) ---
			# Jagged crystalline blue icebergs + hanging glacial ceiling icicles + swirling pale-cyan blizzard frost!
			var spire_h := 3.95 if species_key == "kyurem" else 3.45
			for side: float in [-1.0, 1.0]:
				var berg_fg := _add_hd2d_prop_sprite(props_root, "prop_glacial_iceberg.png", Vector3(side * 2.74, dais_y + 1.32, dais_z + 2.80), spire_h)
				if berg_fg != null:
					berg_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var berg_bg := _add_hd2d_prop_sprite(props_root, "prop_glacial_iceberg.png", Vector3(side * 3.45, dais_y + 1.28, dais_z - 1.50), spire_h * 0.85, Color(0.90, 0.98, 1.0))
				if berg_bg != null:
					berg_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
				var icicle := _add_hd2d_prop_sprite(props_root, "prop_hanging_icicles.png", Vector3(side * 1.95, dais_y + 3.60, dais_z + 1.20), 1.25)
				if icicle != null:
					icicle.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			var top_ice := _add_hd2d_prop_sprite(props_root, "prop_hanging_icicles.png", Vector3(0.0, dais_y + 3.80, dais_z - 0.85), 1.35)
			if top_ice != null:
				_spawned_prop_count += 1
			var frost_mist := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(0.0, dais_y + 0.62, dais_z - 2.30), 1.55, Color(0.78, 0.96, 1.0, 0.72))
			if frost_mist != null:
				_animated_props.append({ "node": frost_mist, "kind": "float", "base_y": frost_mist.position.y, "phase": 0.5, "speed": 2.0 })
			var f_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.2, Color(0.62, 0.94, 1.0, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if f_beam != null:
				_animated_props.append({ "node": f_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.5 })

		"zapdos":
			# --- KANTO POWER PLANT (KANTO) ---
			# Sparking mossy vintage industrial generators + crackling high-voltage yellow-blue arcs + broken skylight beams!
			for side: float in [-1.0, 1.0]:
				var gen_fg := _add_hd2d_prop_sprite(props_root, "prop_power_generator.png", Vector3(side * 2.66, dais_y + 1.15, dais_z + 2.65), 2.95)
				if gen_fg != null:
					gen_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var gen_bg := _add_hd2d_prop_sprite(props_root, "prop_power_generator.png", Vector3(side * 3.30, dais_y + 1.08, dais_z - 1.35), 2.55, Color(0.88, 0.90, 0.94))
				if gen_bg != null:
					gen_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
				var arc := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png", Vector3(side * 1.95, dais_y + 2.25, dais_z - 0.55), 1.65, Color(1.0, 0.94, 0.52, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -18.0))
				if arc != null:
					_animated_props.append({ "node": arc, "kind": "flicker", "base_y": 0.88, "phase": side * 1.7, "speed": 8.2 })
					_spawned_prop_count += 1
			var sky_shaft := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.2, Color(1.0, 0.94, 0.62, 0.24), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if sky_shaft != null:
				_animated_props.append({ "node": sky_shaft, "kind": "pulse_alpha", "base_y": 0.24, "phase": 0.0, "speed": 1.8 })
			_lightning_flash_light = OmniLight3D.new()
			_lightning_flash_light.name = "PowerPlantElectricFlash"
			_lightning_flash_light.position = Vector3(0.0, dais_y + 4.0, dais_z - 1.2)
			_lightning_flash_light.light_color = Color("#FFE262")
			_lightning_flash_light.light_energy = 1.6
			_lightning_flash_light.omni_range = 16.0
			props_root.add_child(_lightning_flash_light)

		"moltres":
			# --- MT. EMBER SUMMIT (SEVII / KANTO) ---
			# Smoking jagged volcanic crater rim magma vents + weathered red-black basalt crags + fiery twilight rays!
			for side: float in [-1.0, 1.0]:
				var crag := _add_hd2d_prop_sprite(props_root, "prop_distortion_monolith.png", Vector3(side * 3.05, dais_y + 1.30, dais_z + 2.95), 4.25, Color("#D86642"))
				if crag != null:
					crag.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var vent := _add_hd2d_prop_sprite(props_root, "prop_magma_vent.png", Vector3(side * 2.85, dais_y + 0.72, dais_z - 1.35), 1.50)
				if vent != null:
					vent.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var plume := _add_hd2d_prop_sprite(props_root, "prop_white_flame_plume.png", Vector3(side * 2.85, dais_y + 1.72, dais_z - 1.30), 1.25, Color(1.0, 0.56, 0.18, 0.78), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if plume != null:
					_animated_props.append({ "node": plume, "kind": "flicker", "base_y": 0.78, "phase": side * 1.4, "speed": 5.5 })
			var m_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.2, Color(1.0, 0.58, 0.22, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if m_beam != null:
				_animated_props.append({ "node": m_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.6 })

		"reshiram", "zekrom":
			# --- DRAGONSPIRAL TOWER SUMMIT (UNOVA) ---
			# Weathered ancient gothic Dragonspiral stone arches open to the sky + blazing white-gold flames (Reshiram) OR electric-blue lightning (Zekrom)!
			var arch_tint := Color("#B8CCE8") if species_key == "zekrom" else Color("#F8F0E2")
			for side: float in [-1.0, 1.0]:
				var arch_fg := _add_hd2d_prop_sprite(props_root, "prop_dragonspiral_arch.png", Vector3(side * 2.70, dais_y + 1.52, dais_z + 2.95), 4.95, arch_tint)
				if arch_fg != null:
					arch_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var arch_bg := _add_hd2d_prop_sprite(props_root, "prop_dragonspiral_arch.png", Vector3(side * 3.45, dais_y + 1.42, dais_z - 1.40), 3.85, arch_tint.darkened(0.08))
				if arch_bg != null:
					arch_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
				if species_key == "reshiram":
					var flame := _add_hd2d_prop_sprite(props_root, "prop_white_flame_plume.png", Vector3(side * 2.15, dais_y + 1.25, dais_z - 1.25), 2.15, Color(1.0, 0.96, 0.80, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if flame != null:
						_animated_props.append({ "node": flame, "kind": "flicker", "base_y": 0.88, "phase": side * 1.2, "speed": 5.2 })
						_spawned_prop_count += 1
				else:
					var bolt := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png", Vector3(side * 2.05, dais_y + 2.25, dais_z - 0.95), 2.10, Color(0.38, 0.88, 1.0, 0.92), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -14.0))
					if bolt != null:
						_animated_props.append({ "node": bolt, "kind": "flicker", "base_y": 0.92, "phase": side * 1.5, "speed": 8.0 })
						_spawned_prop_count += 1
			if species_key == "reshiram":
				var r_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.4, Color(1.0, 0.95, 0.78, 0.34), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if r_beam != null:
					_animated_props.append({ "node": r_beam, "kind": "pulse_alpha", "base_y": 0.34, "phase": 0.0, "speed": 1.4 })
			else:
				var z_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.2, Color(0.32, 0.78, 1.0, 0.26), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if z_beam != null:
					_animated_props.append({ "node": z_beam, "kind": "pulse_alpha", "base_y": 0.26, "phase": 0.0, "speed": 1.8 })
				_lightning_flash_light = OmniLight3D.new()
				_lightning_flash_light.name = "DragonspiralZekromLightning"
				_lightning_flash_light.position = Vector3(0.0, dais_y + 4.2, dais_z - 1.8)
				_lightning_flash_light.light_color = Color("#48CEFF")
				_lightning_flash_light.light_energy = 1.8
				_lightning_flash_light.omni_range = 16.0
				props_root.add_child(_lightning_flash_light)

		"regirock", "regice", "registeel", "regigigas", "regipyre", "regitide", "regiflora", "regibrawl", "regivenom", "regiterra", "regigale", "regipsyche", "regichitin", "regiwraith", "regiumbra", "regifae":
			# --- SEALED CHAMBERS (ALL 18 ELEMENTAL REGI BRAILLE VAULTS) ---
			# Iconic glowing 6-dot Braille wall inscriptions on carved megalithic stone tablets + authentic elemental stone columns!
			var regi_tab_colors: Dictionary = {
				"regirock": Color("#F0D098"), "regice": Color("#9EE8FF"), "registeel": Color("#B8C8D4"), "regigigas": Color("#C8E4F8"),
				"regipyre": Color("#FF8848"), "regitide": Color("#54D8FF"), "regiflora": Color("#70F084"), "regibrawl": Color("#FF7458"),
				"regivenom": Color("#B870FF"), "regiterra": Color("#F0B858"), "regigale": Color("#9CEEFF"), "regipsyche": Color("#E484FF"),
				"regichitin": Color("#C8F058"), "regiwraith": Color("#68EEFF"), "regiumbra": Color("#FF587C"), "regifae": Color("#FFA8E0"),
			}
			var tab_tint: Color = regi_tab_colors.get(species_key, Color("#F0D098")) as Color
			var fg_tex := "prop_spear_broken_col.png"
			var fg_tint := tab_tint.darkened(0.22)
			if species_key == "regice":
				fg_tex = "prop_glacial_iceberg.png"
				fg_tint = Color.WHITE
			elif species_key == "regipyre":
				fg_tex = "prop_magma_vent.png"
				fg_tint = Color.WHITE
			elif species_key == "regifae" or species_key == "regipsyche":
				fg_tex = "prop_diancie_diamond.png"
				fg_tint = tab_tint
			# Center-rear & flanking glowing Braille wall tablets
			var center_tab := _add_hd2d_prop_sprite(props_root, "prop_braille_tablet.png", Vector3(0.0, dais_y + 1.48, dais_z - 2.65), 2.55, tab_tint)
			if center_tab != null:
				_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var side_tab := _add_hd2d_prop_sprite(props_root, "prop_braille_tablet.png", Vector3(side * 2.25, dais_y + 1.32, dais_z - 1.85), 2.25, tab_tint)
				if side_tab != null:
					_spawned_prop_count += 1
				var fg_col := _add_hd2d_prop_sprite(props_root, fg_tex, Vector3(side * 2.82, dais_y + 1.42, dais_z + 2.95), 4.55 if species_key != "regice" else 3.60, fg_tint)
				if fg_col != null:
					fg_col.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			if species_key in ["regice", "regigigas"]:
				for side: float in [-1.0, 1.0]:
					var ric := _add_hd2d_prop_sprite(props_root, "prop_hanging_icicles.png", Vector3(side * 1.95, dais_y + 3.65, dais_z + 1.25), 1.18)
					if ric != null:
						ric.flip_h = (side > 0.0)
			var reg_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.85), 6.2, Color(tab_tint.r, tab_tint.g, tab_tint.b, 0.24), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if reg_beam != null:
				_animated_props.append({ "node": reg_beam, "kind": "pulse_alpha", "base_y": 0.24, "phase": 0.0, "speed": 1.3 })

		"deoxys":
			# --- BIRTH ISLAND (SEVII) ---
			# Barren triangular dark-slate island plateau centered around the pulsing crimson-and-obsidian triangular meteorite prism!
			var meteor := _add_hd2d_prop_sprite(props_root, "prop_birth_meteorite.png", Vector3(0.0, dais_y + 1.45, dais_z - 1.95), 2.45)
			if meteor != null:
				_animated_props.append({ "node": meteor, "kind": "float", "base_y": meteor.position.y, "phase": 0.0, "speed": 1.9 })
				_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var shard := _add_hd2d_prop_sprite(props_root, "prop_psychic_rock_shard.png", Vector3(side * 2.85, dais_y + 1.85, dais_z - 1.15), 1.15, Color("#8EA0C2"))
				if shard != null:
					shard.flip_h = (side > 0.0)
					_animated_props.append({ "node": shard, "kind": "float", "base_y": shard.position.y, "phase": side * 1.6, "speed": 1.7 })
					_spawned_prop_count += 1
				var aura_b := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(side * 1.40, dais_y + 2.95, dais_z - 1.45), 6.0, Color(0.32, 0.96, 0.92, 0.22), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * 14.0))
				if aura_b != null:
					_animated_props.append({ "node": aura_b, "kind": "pulse_alpha", "base_y": 0.22, "phase": side, "speed": 1.8 })
			var crim_b := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.85), 6.2, Color(1.0, 0.34, 0.52, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if crim_b != null:
				_animated_props.append({ "node": crim_b, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 2.0 })

		"darkrai":
			# --- NEWMOON ISLAND (SINNOH) ---
			# Fog-shrouded dead forest clearing with twisted leafless gnarled trees, drifting shadow wisps & pale crescent moonlight!
			for side: float in [-1.0, 1.0]:
				var tree_fg := _add_hd2d_prop_sprite(props_root, "prop_dead_gnarled_tree.png", Vector3(side * 2.72, dais_y + 1.55, dais_z + 2.75), 4.65)
				if tree_fg != null:
					tree_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var tree_bg := _add_hd2d_prop_sprite(props_root, "prop_dead_gnarled_tree.png", Vector3(side * 3.55, dais_y + 1.42, dais_z - 1.65), 3.75, Color(0.75, 0.78, 0.90))
				if tree_bg != null:
					tree_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
				var wisp := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.15, dais_y + 0.45, dais_z - 0.55), 1.05, Color(0.32, 0.24, 0.56, 0.45), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if wisp != null:
					_animated_props.append({ "node": wisp, "kind": "float", "base_y": wisp.position.y, "phase": side * 1.8, "speed": 1.4 })
					_spawned_prop_count += 1
			var moon_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.2, Color(0.68, 0.78, 1.0, 0.26), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if moon_beam != null:
				_animated_props.append({ "node": moon_beam, "kind": "pulse_alpha", "base_y": 0.26, "phase": 0.0, "speed": 1.2 })

		"rotom":
			# --- OLD CHATEAU — 2F TV ROOM (SINNOH) ---
			# Haunted Victorian wooden parlor centered on the glowing static-filled retro CRT TV + flickering violet-cyan ghostly plasma!
			var tv := _add_hd2d_prop_sprite(props_root, "prop_old_chateau_crt_tv.png", Vector3(0.0, dais_y + 1.15, dais_z - 2.05), 2.35)
			if tv != null:
				_spawned_prop_count += 1
			for a_spec: Array in [
				[Vector3(-1.15, dais_y + 1.55, dais_z - 0.45), 0.78, Color(0.42, 0.92, 1.0, 0.85), Vector3(0.0, 0.0, 22.0), 0.2],
				[Vector3(1.15, dais_y + 1.75, dais_z - 0.45), 0.78, Color(0.78, 0.44, 1.0, 0.85), Vector3(0.0, 0.0, -24.0), 1.6],
				[Vector3(0.0, dais_y + 2.25, dais_z - 1.55), 0.92, Color(0.54, 0.94, 1.0, 0.80), Vector3(0.0, 0.0, 6.0), 2.9],
			]:
				var arc := _add_hd2d_prop_sprite(props_root, "prop_psychic_arc.png", a_spec[0] as Vector3, float(a_spec[1]), a_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, a_spec[3] as Vector3)
				if arc != null:
					_animated_props.append({ "node": arc, "kind": "flicker", "base_y": (a_spec[2] as Color).a, "phase": float(a_spec[4]), "speed": 8.6 })
					_spawned_prop_count += 1
			_lightning_flash_light = OmniLight3D.new()
			_lightning_flash_light.name = "OldChateauCRTStaticLight"
			_lightning_flash_light.position = Vector3(0.0, dais_y + 1.9, dais_z - 1.4)
			_lightning_flash_light.light_color = Color("#72E8FF")
			_lightning_flash_light.light_energy = 1.8
			_lightning_flash_light.omni_range = 12.0
			props_root.add_child(_lightning_flash_light)

		"suicune":
			# --- BURNED TOWER BASEMENT (JOHTO) ---
			# Charred blackened timber pillars with ember cracks + cool silver-blue moonlight pouring through collapsed roof + aurora mist!
			for side: float in [-1.0, 1.0]:
				var beam_col := _add_hd2d_prop_sprite(props_root, "prop_burned_timber_pillar.png", Vector3(side * 2.86, dais_y + 1.48, dais_z + 2.85), 4.65)
				if beam_col != null:
					beam_col.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var mist := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(side * 2.25, dais_y + 0.56, dais_z - 1.85), 1.45, Color(0.62, 0.88, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if mist != null:
					mist.flip_h = (side > 0.0)
					_animated_props.append({ "node": mist, "kind": "float", "base_y": mist.position.y, "phase": side * 1.4, "speed": 2.0 })
					_spawned_prop_count += 1
			var moon_shaft := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.72, 0.90, 1.0, 0.32), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if moon_shaft != null:
				_animated_props.append({ "node": moon_shaft, "kind": "pulse_alpha", "base_y": 0.32, "phase": 0.0, "speed": 1.3 })

		"celebi":
			# --- ILEX FOREST SHRINE (JOHTO) ---
			# Moss-covered wooden spirit shrine centered behind Celebi + emerald-gold volumetric god rays + floating time-ripples!
			var shrine := _add_hd2d_prop_sprite(props_root, "prop_ilex_wood_shrine.png", Vector3(0.0, dais_y + 1.15, dais_z - 2.05), 2.35)
			if shrine != null:
				_spawned_prop_count += 1
			for orb_spec: Array in [
				[Vector3(-1.85, dais_y + 1.95, dais_z - 0.75), 0.72, 0.2],
				[Vector3(1.85, dais_y + 2.15, dais_z - 0.85), 0.68, 1.6],
				[Vector3(-2.45, dais_y + 1.25, dais_z + 0.35), 0.58, 2.8],
				[Vector3(2.45, dais_y + 1.35, dais_z + 0.35), 0.60, 4.0],
			]:
				var orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", orb_spec[0] as Vector3, float(orb_spec[1]), Color(0.62, 1.0, 0.54, 0.72), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if orb != null:
					_animated_props.append({ "node": orb, "kind": "float", "base_y": orb.position.y, "phase": float(orb_spec[2]), "speed": 2.1 })
					_spawned_prop_count += 1
			for b_spec: Array in [
				[Vector3(-0.75, dais_y + 2.95, dais_z - 0.95), 6.4, Color(0.76, 1.0, 0.58, 0.28), Vector3(0.0, 0.0, -14.0)],
				[Vector3(0.75, dais_y + 2.95, dais_z - 0.95), 6.4, Color(1.0, 0.96, 0.62, 0.24), Vector3(0.0, 0.0, -8.0)],
			]:
				var bm := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", b_spec[0] as Vector3, float(b_spec[1]), b_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, b_spec[3] as Vector3)
				if bm != null:
					_animated_props.append({ "node": bm, "kind": "pulse_alpha", "base_y": (b_spec[2] as Color).a, "phase": bm.position.x, "speed": 1.3 })

		"latias", "latios":
			# --- SOUTHERN ISLAND (HOENN) ---
			# Iconic ancient curved inscribed stone tablet centered in the sunny coastal grove + framing tropical palm fronds & hibiscus!
			var tablet := _add_hd2d_prop_sprite(props_root, "prop_southern_tablet.png", Vector3(0.0, dais_y + 1.15, dais_z - 2.05), 2.35)
			if tablet != null:
				_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var palm := _add_hd2d_prop_sprite(props_root, "prop_southern_palm_frond.png", Vector3(side * 3.55, dais_y + 0.85, dais_z + 2.35), 2.55)
				if palm != null:
					palm.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			var beam_col := Color(1.0, 0.72, 0.84, 0.26) if species_key == "latias" else Color(0.56, 0.90, 1.0, 0.26)
			var s_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, beam_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
			if s_beam != null:
				_animated_props.append({ "node": s_beam, "kind": "pulse_alpha", "base_y": beam_col.a, "phase": 0.0, "speed": 1.4 })

		"heatran":
			# --- STARK MOUNTAIN INNER CAVERN (SINNOH) ---
			# Craggy volcanic obsidian spires + smoking basalt magma vents + molten red-orange volcanic glow!
			for side: float in [-1.0, 1.0]:
				var spire := _add_hd2d_prop_sprite(props_root, "prop_distortion_monolith.png", Vector3(side * 3.05, dais_y + 1.35, dais_z + 2.95), 4.35, Color("#D87C4C"))
				if spire != null:
					spire.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var vent := _add_hd2d_prop_sprite(props_root, "prop_magma_vent.png", Vector3(side * 2.75, dais_y + 0.66, dais_z - 1.35), 1.42)
				if vent != null:
					vent.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			var h_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.2, Color(1.0, 0.50, 0.18, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if h_beam != null:
				_animated_props.append({ "node": h_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.7 })

		"uxie", "mesprit", "azelf":
			# --- SINNOH LAKE CAVERNS (ACUITY / VERITY / VALOR) ---
			# Serene subterranean water shimmer mist + floating psychic light motes (pale gold / rose-pink / azure-blue)!
			var mote_col := Color(1.0, 0.90, 0.44, 0.82) if species_key == "uxie" else (Color(1.0, 0.58, 0.80, 0.82) if species_key == "mesprit" else Color(0.42, 0.86, 1.0, 0.82))
			for m_spec: Array in [
				[Vector3(-1.95, dais_y + 2.05, dais_z - 0.95), 0.72, 0.0],
				[Vector3(1.95, dais_y + 2.15, dais_z - 0.95), 0.72, 1.5],
				[Vector3(-2.65, dais_y + 1.25, dais_z + 0.25), 0.58, 2.7],
				[Vector3(2.65, dais_y + 1.30, dais_z + 0.25), 0.58, 4.1],
				[Vector3(-1.15, dais_y + 2.75, dais_z - 1.45), 0.54, 0.9],
				[Vector3(1.15, dais_y + 2.75, dais_z - 1.45), 0.54, 3.3],
			]:
				var orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", m_spec[0] as Vector3, float(m_spec[1]), mote_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
				if orb != null:
					_animated_props.append({ "node": orb, "kind": "float", "base_y": orb.position.y, "phase": float(m_spec[2]), "speed": 1.9 })
					_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var shimmer := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(side * 2.40, dais_y + 0.50, dais_z - 2.10), 1.40, Color(mote_col.r, mote_col.g, mote_col.b, 0.24), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if shimmer != null:
					shimmer.flip_h = (side > 0.0)
					_animated_props.append({ "node": shimmer, "kind": "float", "base_y": shimmer.position.y, "phase": side * 1.3, "speed": 2.1 })
			var g_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.85), 6.2, Color(mote_col.r, mote_col.g, mote_col.b, 0.26), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if g_beam != null:
				_animated_props.append({ "node": g_beam, "kind": "pulse_alpha", "base_y": 0.26, "phase": 0.0, "speed": 1.3 })

		"cresselia":
			# --- FULLMOON ISLAND (SINNOH) ---
			# Luminous moonlit forest clearing with drifting silver-pink lunar feathers, soft silver-blue mist & full-moon god-rays!
			var feather_specs: Array[Array] = [
				[Vector3(-2.25, dais_y + 2.50, dais_z - 0.65), 0.58, 0.1, -18.0],
				[Vector3(2.25, dais_y + 2.35, dais_z - 0.75), 0.56, 1.8, 22.0],
				[Vector3(-1.45, dais_y + 1.55, dais_z + 0.50), 0.48, 2.9, 12.0],
				[Vector3(1.55, dais_y + 2.95, dais_z - 1.35), 0.52, 0.9, -24.0],
				[Vector3(-2.85, dais_y + 1.30, dais_z - 1.35), 0.54, 3.7, 15.0],
				[Vector3(2.85, dais_y + 1.55, dais_z - 1.45), 0.50, 4.5, -14.0],
			]
			for fs in feather_specs:
				var fsp := _add_hd2d_prop_sprite(props_root, "prop_lunar_feather.png", fs[0] as Vector3, float(fs[1]), Color.WHITE, BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(fs[3])))
				if fsp != null:
					_animated_props.append({ "node": fsp, "kind": "float", "base_y": fsp.position.y, "phase": float(fs[2]), "speed": 1.55 })
					_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var mist := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.25, dais_y + 0.45, dais_z - 0.65), 1.05, Color(0.72, 0.86, 1.0, 0.34), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if mist != null:
					_animated_props.append({ "node": mist, "kind": "float", "base_y": mist.position.y, "phase": side * 1.5, "speed": 1.4 })
			var fm_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.84, 0.92, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if fm_beam != null:
				_animated_props.append({ "node": fm_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.2 })

		"shaymin":
			# --- FLOWER PARADISE (SINNOH) ---
			# Vibrant coastal meadow carpeted in blooming pink Gracidea flower clusters + drifting pink petals + warm daylight!
			for side: float in [-1.0, 1.0]:
				var bush_fg := _add_hd2d_prop_sprite(props_root, "prop_gracidea_cluster.png", Vector3(side * 2.45, dais_y + 0.48, dais_z + 1.55), 1.35)
				if bush_fg != null:
					bush_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var bush_bg := _add_hd2d_prop_sprite(props_root, "prop_gracidea_cluster.png", Vector3(side * 2.85, dais_y + 0.56, dais_z - 1.55), 1.48)
				if bush_bg != null:
					bush_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			var petal_specs: Array[Array] = [
				[Vector3(-2.15, dais_y + 2.40, dais_z - 0.65), 0.38, 0.3, -16.0],
				[Vector3(2.05, dais_y + 2.25, dais_z - 0.75), 0.36, 1.9, 20.0],
				[Vector3(-1.35, dais_y + 1.65, dais_z + 0.45), 0.32, 3.1, 12.0],
				[Vector3(1.45, dais_y + 2.75, dais_z - 1.25), 0.34, 1.1, -22.0],
				[Vector3(-2.65, dais_y + 1.45, dais_z - 1.25), 0.36, 4.0, 14.0],
				[Vector3(2.65, dais_y + 1.70, dais_z - 1.35), 0.34, 4.8, -14.0],
			]
			for ps in petal_specs:
				var psp := _add_hd2d_prop_sprite(props_root, "prop_gracidea_petal.png", ps[0] as Vector3, float(ps[1]), Color.WHITE, BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(ps[3])))
				if psp != null:
					_animated_props.append({ "node": psp, "kind": "float", "base_y": psp.position.y, "phase": float(ps[2]), "speed": 1.8 })
					_spawned_prop_count += 1
			var sun_b := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.2, Color(1.0, 0.96, 0.84, 0.24), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if sun_b != null:
				_animated_props.append({ "node": sun_b, "kind": "pulse_alpha", "base_y": 0.24, "phase": 0.0, "speed": 1.2 })

		"cobalion":
			# --- MISTRALTON CAVE — GUIDANCE CHAMBER (UNOVA) ---
			# Dark limestone cavern spires streaked with glowing sapphire mineral veins + silver-blue fissure light shafts!
			for side: float in [-1.0, 1.0]:
				var vein_fg := _add_hd2d_prop_sprite(props_root, "prop_mistralton_vein_pillar.png", Vector3(side * 2.82, dais_y + 1.38, dais_z + 2.85), 4.45)
				if vein_fg != null:
					vein_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var vein_bg := _add_hd2d_prop_sprite(props_root, "prop_mistralton_vein_pillar.png", Vector3(side * 3.45, dais_y + 1.25, dais_z - 1.45), 3.45, Color(0.86, 0.94, 1.0))
				if vein_bg != null:
					vein_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			var fis_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.35, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.64, 0.92, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, 14.0))
			if fis_beam != null:
				_animated_props.append({ "node": fis_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.3 })

		"terrakion":
			# --- VICTORY ROAD — TRIAL CHAMBER (UNOVA) ---
			# Rugged warm-ochre canyon sandstone columns framing the weathered rock chamber + sunlit canyon rays!
			for side: float in [-1.0, 1.0]:
				var col_fg := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 2.86, dais_y + 1.42, dais_z + 2.95), 4.55, Color("#C6925E"))
				if col_fg != null:
					col_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var col_bg := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 3.45, dais_y + 1.28, dais_z - 1.45), 3.45, Color("#A87A4E"))
				if col_bg != null:
					col_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			var t_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(1.0, 0.86, 0.56, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, 10.0))
			if t_beam != null:
				_animated_props.append({ "node": t_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.4 })

		"virizion":
			# --- PINWHEEL FOREST — RUMINATION FIELD (UNOVA) ---
			# Quiet sunlit emerald woodland clearing with gently drifting green leaves & dappled forest sunbeams!
			var v_leaf_specs: Array[Array] = [
				[Vector3(-2.30, dais_y + 2.55, dais_z - 0.65), 0.46, 0.2, -16.0],
				[Vector3(2.20, dais_y + 2.35, dais_z - 0.80), 0.44, 1.7, 20.0],
				[Vector3(-1.45, dais_y + 1.65, dais_z + 0.55), 0.38, 2.8, 12.0],
				[Vector3(1.60, dais_y + 2.85, dais_z - 1.30), 0.42, 0.9, -24.0],
				[Vector3(-2.85, dais_y + 1.40, dais_z - 1.35), 0.44, 3.6, 14.0],
				[Vector3(2.85, dais_y + 1.60, dais_z - 1.45), 0.42, 4.4, -15.0],
			]
			for vl in v_leaf_specs:
				var lsp := _add_hd2d_prop_sprite(props_root, "prop_autumn_maple_leaf.png", vl[0] as Vector3, float(vl[1]), Color("#6CE668"), BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(vl[3])))
				if lsp != null:
					_animated_props.append({ "node": lsp, "kind": "float", "base_y": lsp.position.y, "phase": float(vl[2]), "speed": 1.6 })
					_spawned_prop_count += 1
			for b_spec: Array in [
				[Vector3(0.65, dais_y + 2.95, dais_z - 0.90), 6.4, Color(0.76, 1.0, 0.64, 0.28), Vector3(0.0, 0.0, 14.0)],
				[Vector3(-1.10, dais_y + 2.95, dais_z - 1.10), 6.2, Color(0.88, 1.0, 0.72, 0.20), Vector3(0.0, 0.0, 10.0)],
			]:
				var bm := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", b_spec[0] as Vector3, float(b_spec[1]), b_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, b_spec[3] as Vector3)
				if bm != null:
					_animated_props.append({ "node": bm, "kind": "pulse_alpha", "base_y": (b_spec[2] as Color).a, "phase": bm.position.x, "speed": 1.3 })

		"landorus":
			# --- ABUNDANT SHRINE (UNOVA) ---
			# Moss-draped ancient stone shrine monument centered behind Landorus + swirling golden harvest leaves & golden-hour rays!
			var ab_shrine := _add_hd2d_prop_sprite(props_root, "prop_abundant_stone_shrine.png", Vector3(0.0, dais_y + 1.62, dais_z - 2.55), 3.15)
			if ab_shrine != null:
				_spawned_prop_count += 1
			var harv_leaves: Array[Array] = [
				[Vector3(-2.35, dais_y + 2.50, dais_z - 0.65), 0.50, 0.2, -18.0],
				[Vector3(2.30, dais_y + 2.35, dais_z - 0.75), 0.48, 1.7, 22.0],
				[Vector3(-1.55, dais_y + 1.65, dais_z + 0.50), 0.42, 2.9, 14.0],
				[Vector3(1.65, dais_y + 2.85, dais_z - 1.30), 0.46, 0.9, -24.0],
				[Vector3(-2.90, dais_y + 1.35, dais_z - 1.40), 0.48, 3.8, 12.0],
				[Vector3(2.85, dais_y + 1.60, dais_z - 1.50), 0.46, 4.6, -15.0],
			]
			for hl in harv_leaves:
				var lsp := _add_hd2d_prop_sprite(props_root, "prop_autumn_maple_leaf.png", hl[0] as Vector3, float(hl[1]), Color("#FFD466"), BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(hl[3])))
				if lsp != null:
					_animated_props.append({ "node": lsp, "kind": "float", "base_y": lsp.position.y, "phase": float(hl[2]), "speed": 1.9 })
					_spawned_prop_count += 1
			var ab_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(-0.35, dais_y + 2.95, dais_z - 0.85), 6.4, Color(1.0, 0.90, 0.52, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, -10.0))
			if ab_beam != null:
				_animated_props.append({ "node": ab_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.3 })

		"victini":
			# --- LIBERTY GARDEN — LIGHTHOUSE BASEMENT (UNOVA) ---
			# Cozy warm red-brick harbor lighthouse chamber + floating golden V-shaped Victory flame sparks + warm lantern shafts!
			var v_specs: Array[Array] = [
				[Vector3(-1.85, dais_y + 2.15, dais_z - 0.65), 0.66, 0.0],
				[Vector3(1.85, dais_y + 2.15, dais_z - 0.65), 0.66, 1.4],
				[Vector3(-2.55, dais_y + 1.35, dais_z + 0.35), 0.54, 2.7],
				[Vector3(2.55, dais_y + 1.35, dais_z + 0.35), 0.54, 4.0],
				[Vector3(0.0, dais_y + 2.85, dais_z - 1.35), 0.78, 0.8],
			]
			for vs in v_specs:
				var vsp := _add_hd2d_prop_sprite(props_root, "prop_victini_v_spark.png", vs[0] as Vector3, float(vs[1]), Color(1.0, 0.92, 0.68, 0.92), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if vsp != null:
					_animated_props.append({ "node": vsp, "kind": "float", "base_y": vsp.position.y, "phase": float(vs[2]), "speed": 2.3 })
					_spawned_prop_count += 1
			var lib_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.85), 6.2, Color(1.0, 0.88, 0.54, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if lib_beam != null:
				_animated_props.append({ "node": lib_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.5 })

		"volcarona":
			# --- RELIC CASTLE — INNER CHAMBER (UNOVA) ---
			# Sunken sandstone pyramid chamber framed by glowing hieroglyphic sandstone pillars + blazing solar flame plumes!
			for side: float in [-1.0, 1.0]:
				var h_col := _add_hd2d_prop_sprite(props_root, "prop_relic_hieroglyph_pillar.png", Vector3(side * 3.25, dais_y + 1.48, dais_z + 2.95), 4.65)
				if h_col != null:
					h_col.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var flame := _add_hd2d_prop_sprite(props_root, "prop_white_flame_plume.png", Vector3(side * 2.20, dais_y + 1.18, dais_z - 1.25), 1.95, Color(1.0, 0.62, 0.20, 0.84), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if flame != null:
					_animated_props.append({ "node": flame, "kind": "flicker", "base_y": 0.84, "phase": side * 1.3, "speed": 5.2 })
					_spawned_prop_count += 1
			var rc_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.85, dais_z - 0.80), 6.2, Color(1.0, 0.72, 0.30, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if rc_beam != null:
				_animated_props.append({ "node": rc_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.6 })

		# ======================================================================
		# WAVE 3 — GENERATION 6 (KALOS)
		# ======================================================================
		"xerneas", "yveltal":
			# --- TEAM FLARE SECRET HQ — UNDERGROUND CHAMBER (KALOS) ---
			# Subterranean reactor vault with curved conduits, radiant rainbow-cyan life-tree prism petals (Xerneas)
			# or ominous crimson-black cocoon energy & dark embers (Yveltal)!
			var is_life := (species_key == "xerneas")
			for side: float in [-1.0, 1.0]:
				var conduit := _add_hd2d_prop_sprite(props_root, "prop_distortion_monolith.png", Vector3(side * 3.15, dais_y + 1.42, dais_z + 2.85), 4.45, Color("#5CE8FF") if is_life else Color("#D83854"))
				if conduit != null:
					conduit.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var energy_arc := _add_hd2d_prop_sprite(props_root, "prop_psychic_arc.png", Vector3(side * 1.95, dais_y + 2.15, dais_z - 0.75), 1.45, Color(0.45, 0.96, 1.0, 0.84) if is_life else Color(1.0, 0.28, 0.42, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -18.0))
				if energy_arc != null:
					_animated_props.append({ "node": energy_arc, "kind": "flicker", "base_y": 0.85, "phase": side * 1.4, "speed": 6.4 })
					_spawned_prop_count += 1
			if is_life:
				for p_spec: Array in [
					[Vector3(-2.15, dais_y + 2.45, dais_z - 0.70), 0.46, Color("#76F4FF"), 0.2],
					[Vector3(2.15, dais_y + 2.30, dais_z - 0.80), 0.46, Color("#FFE278"), 1.6],
					[Vector3(-1.45, dais_y + 1.65, dais_z + 0.45), 0.42, Color("#FF96D4"), 2.9],
					[Vector3(1.55, dais_y + 2.80, dais_z - 1.25), 0.44, Color("#8EFF98"), 0.9],
				]:
					var pet := _add_hd2d_prop_sprite(props_root, "prop_gracidea_petal.png", p_spec[0] as Vector3, float(p_spec[1]), p_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true)
					if pet != null:
						_animated_props.append({ "node": pet, "kind": "float", "base_y": pet.position.y, "phase": float(p_spec[3]), "speed": 1.8 })
						_spawned_prop_count += 1
				var x_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.56, 0.96, 1.0, 0.34), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if x_beam != null:
					_animated_props.append({ "node": x_beam, "kind": "pulse_alpha", "base_y": 0.34, "phase": 0.0, "speed": 1.4 })
			else:
				for side: float in [-1.0, 1.0]:
					var plume := _add_hd2d_prop_sprite(props_root, "prop_white_flame_plume.png", Vector3(side * 2.25, dais_y + 1.15, dais_z - 1.35), 1.95, Color(0.95, 0.16, 0.30, 0.82), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if plume != null:
						_animated_props.append({ "node": plume, "kind": "flicker", "base_y": 0.82, "phase": side * 1.3, "speed": 5.8 })
						_spawned_prop_count += 1
				var y_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(1.0, 0.22, 0.36, 0.32), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if y_beam != null:
					_animated_props.append({ "node": y_beam, "kind": "pulse_alpha", "base_y": 0.32, "phase": 0.0, "speed": 1.8 })

		"zygarde":
			# --- TERMINUS CAVE — DEEPEST CHAMBER (KALOS) ---
			# Craggy limestone spires embedded with glowing hexagonal emerald Zygarde crystal cells + drifting green cell-light orbs!
			for side: float in [-1.0, 1.0]:
				var z_fg := _add_hd2d_prop_sprite(props_root, "prop_zygarde_hex_cluster.png", Vector3(side * 3.05, dais_y + 1.42, dais_z + 2.85), 4.45)
				if z_fg != null:
					z_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var z_bg := _add_hd2d_prop_sprite(props_root, "prop_zygarde_hex_cluster.png", Vector3(side * 3.55, dais_y + 1.32, dais_z - 1.55), 3.45, Color(0.86, 1.0, 0.92))
				if z_bg != null:
					z_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			for c_spec: Array in [
				[Vector3(-1.90, dais_y + 2.15, dais_z - 0.85), 0.62, 0.2],
				[Vector3(1.90, dais_y + 2.25, dais_z - 0.90), 0.62, 1.6],
				[Vector3(-2.45, dais_y + 1.35, dais_z + 0.30), 0.52, 2.8],
				[Vector3(2.45, dais_y + 1.40, dais_z + 0.30), 0.52, 4.1],
			]:
				var cell_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", c_spec[0] as Vector3, float(c_spec[1]), Color(0.36, 1.0, 0.58, 0.80), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if cell_orb != null:
					_animated_props.append({ "node": cell_orb, "kind": "float", "base_y": cell_orb.position.y, "phase": float(c_spec[2]), "speed": 2.0 })
					_spawned_prop_count += 1
			var zg_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, Color(0.38, 1.0, 0.62, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if zg_beam != null:
				_animated_props.append({ "node": zg_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.4 })

		"diancie":
			# --- REFLECTION CAVE — CRYSTAL SANCTUM (KALOS) ---
			# Mirror-like cavern framed by jagged faceted pink & white diamond crystals + prismatic rainbow light!
			for side: float in [-1.0, 1.0]:
				var dia_fg := _add_hd2d_prop_sprite(props_root, "prop_diancie_diamond.png", Vector3(side * 3.00, dais_y + 1.25, dais_z + 2.75), 3.65)
				if dia_fg != null:
					dia_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var dia_bg := _add_hd2d_prop_sprite(props_root, "prop_diancie_diamond.png", Vector3(side * 3.45, dais_y + 1.15, dais_z - 1.50), 2.85, Color(1.0, 0.94, 0.98))
				if dia_bg != null:
					dia_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			for b_spec: Array in [
				[Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(1.0, 0.78, 0.94, 0.30), Vector3(0.0, 0.0, 0.0)],
				[Vector3(-1.35, dais_y + 2.95, dais_z - 1.25), 6.2, Color(0.74, 0.94, 1.0, 0.22), Vector3(0.0, 0.0, -14.0)],
				[Vector3(1.35, dais_y + 2.95, dais_z - 1.25), 6.2, Color(1.0, 0.94, 0.72, 0.22), Vector3(0.0, 0.0, 14.0)],
			]:
				var bm := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", b_spec[0] as Vector3, float(b_spec[1]), b_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, b_spec[3] as Vector3)
				if bm != null:
					_animated_props.append({ "node": bm, "kind": "pulse_alpha", "base_y": (b_spec[2] as Color).a, "phase": bm.position.x, "speed": 1.4 })

		# ======================================================================
		# WAVE 3 — GENERATION 7 (ALOLA)
		# ======================================================================
		"solgaleo", "lunala":
			# --- ALTAR OF THE SUNNE / ALTAR OF THE MOONE (PONI ISLAND, ALOLA) ---
			# Weathered Alolan sandstone temple summit with fluted columns, swirling overhead Ultra Wormhole vortex
			# (radiant golden-cyan for Solgaleo vs deep indigo-magenta starlight for Lunala)!
			var is_sun := (species_key == "solgaleo")
			var col_tint := Color("#E8C484") if is_sun else Color("#8E9CD4")
			for side: float in [-1.0, 1.0]:
				var col_fg := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 3.40, dais_y + 1.32, dais_z + 2.85), 4.05, col_tint.darkened(0.08))
				if col_fg != null:
					col_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var col_bg := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 3.85, dais_y + 1.22, dais_z - 1.65), 3.15, col_tint.darkened(0.16))
				if col_bg != null:
					col_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			var worm_tex := "prop_ultra_wormhole_gold.png" if is_sun else "prop_ultra_wormhole_violet.png"
			var worm := _add_hd2d_prop_sprite(props_root, worm_tex, Vector3(0.0, dais_y + 3.05, dais_z - 1.65), 2.95, Color(1.0, 1.0, 1.0, 0.90), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if worm != null:
				_animated_props.append({ "node": worm, "kind": "spin_z", "base_y": worm.position.y, "phase": 0.0, "speed": 0.52 if is_sun else -0.48 })
				_spawned_prop_count += 1
			var al_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(1.0, 0.88, 0.52, 0.34) if is_sun else Color(0.72, 0.56, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if al_beam != null:
				_animated_props.append({ "node": al_beam, "kind": "pulse_alpha", "base_y": 0.32, "phase": 0.0, "speed": 1.3 })

		"necrozma":
			# --- MEGALO TOWER SUMMIT (ULTRA MEGALOPOLIS) ---
			# Before Ultra Necrozma defeat: darkened spire until Ultra Burst shatters the sky;
			# After Ultra Necrozma defeat: calm stabilized golden-cyan prism shafts framing catchable Base Necrozma!
			var boss_pending := _is_ultra_necrozma_boss_pending()
			var shard_alpha := 0.12 if boss_pending else 0.40
			var main_alpha := 0.16 if boss_pending else 0.48
			var shard_col := Color(0.70, 0.78, 1.0, shard_alpha) if boss_pending else Color(0.92, 0.96, 1.0, shard_alpha)
			var main_col := Color(0.85, 0.90, 1.0, main_alpha) if boss_pending else Color(1.0, 0.96, 0.82, main_alpha)
			for side: float in [-1.0, 1.0]:
				var spire := _add_hd2d_prop_sprite(props_root, "prop_distortion_monolith.png", Vector3(side * 3.05, dais_y + 1.48, dais_z + 2.85), 4.65, Color("#5C6488"))
				if spire != null:
					spire.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var shard := _add_hd2d_prop_sprite(props_root, "prop_prism_shard_beam.png", Vector3(side * 1.65, dais_y + 2.85, dais_z - 1.25), 5.4, shard_col, BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * 16.0))
				if shard != null:
					_necrozma_prism_beams.append(shard)
					_animated_props.append({ "node": shard, "kind": "flicker", "base_y": shard_alpha, "phase": side * 1.4, "speed": 3.4, "is_necrozma_beam": true })
					_spawned_prop_count += 1
			var main_prism := _add_hd2d_prop_sprite(props_root, "prop_prism_shard_beam.png", Vector3(0.0, dais_y + 3.00, dais_z - 1.10), 6.5, main_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
			if main_prism != null:
				_necrozma_prism_beams.append(main_prism)
				_animated_props.append({ "node": main_prism, "kind": "pulse_alpha", "base_y": main_alpha, "phase": 0.0, "speed": 2.0, "is_necrozma_beam": true })
				_spawned_prop_count += 1
			var ultra_vol_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 3.15, dais_z - 0.92), 7.2, Color(1.0, 0.97, 0.78, 0.0 if boss_pending else 0.24), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if ultra_vol_beam != null:
				_necrozma_prism_beams.append(ultra_vol_beam)
				_animated_props.append({ "node": ultra_vol_beam, "kind": "pulse_alpha", "base_y": 0.0 if boss_pending else 0.24, "phase": 0.7, "speed": 1.8, "is_necrozma_beam": true })
				_spawned_prop_count += 1

		"tapu_koko", "tapu_lele", "tapu_bulu", "tapu_fini":
			# --- ALOLAN GUARDIAN RUINS (CONFLICT / LIFE / ABUNDANCE / HOPE) ---
			match species_key:
				"tapu_koko":
					# Ruins of Conflict: Crackling yellow-gold electric arcs + carved Alolan stone pillars
					for side: float in [-1.0, 1.0]:
						var pillar := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 3.15, dais_y + 1.40, dais_z + 2.85), 4.35, Color("#D8B86E"))
						if pillar != null:
							pillar.flip_h = (side > 0.0)
							_spawned_prop_count += 1
						var arc := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png", Vector3(side * 1.95, dais_y + 2.15, dais_z - 0.75), 1.65, Color(1.0, 0.92, 0.42, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -16.0))
						if arc != null:
							_animated_props.append({ "node": arc, "kind": "flicker", "base_y": 0.88, "phase": side * 1.5, "speed": 7.6 })
							_spawned_prop_count += 1
					var tk_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, Color(1.0, 0.90, 0.44, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if tk_beam != null:
						_animated_props.append({ "node": tk_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.6 })
				"tapu_lele":
					# Ruins of Life: Coastal stone grove framed by blooming pink petals & psychic pollen orbs!
					for side: float in [-1.0, 1.0]:
						var flw := _add_hd2d_prop_sprite(props_root, "prop_gracidea_cluster.png", Vector3(side * 2.55, dais_y + 0.50, dais_z + 1.45), 1.38)
						if flw != null:
							flw.flip_h = (side > 0.0)
							_spawned_prop_count += 1
						var orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 1.95, dais_y + 2.15, dais_z - 0.80), 0.72, Color(1.0, 0.62, 0.88, 0.82), BaseMaterial3D.BILLBOARD_DISABLED, true)
						if orb != null:
							_animated_props.append({ "node": orb, "kind": "float", "base_y": orb.position.y, "phase": side * 1.5, "speed": 2.0 })
							_spawned_prop_count += 1
					for ps: Array in [
						[Vector3(-1.85, dais_y + 2.45, dais_z - 0.65), 0.36, 0.4],
						[Vector3(1.85, dais_y + 2.35, dais_z - 0.75), 0.36, 1.9],
					]:
						var psp := _add_hd2d_prop_sprite(props_root, "prop_gracidea_petal.png", ps[0] as Vector3, float(ps[1]))
						if psp != null:
							_animated_props.append({ "node": psp, "kind": "float", "base_y": psp.position.y, "phase": float(ps[2]), "speed": 1.8 })
							_spawned_prop_count += 1
					var tl_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, Color(1.0, 0.68, 0.90, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if tl_beam != null:
						_animated_props.append({ "node": tl_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.3 })
				"tapu_bulu":
					# Ruins of Abundance: Warm desert sandstone oasis pillars + sunlit canyon beams!
					for side: float in [-1.0, 1.0]:
						var scol := _add_hd2d_prop_sprite(props_root, "prop_relic_hieroglyph_pillar.png", Vector3(side * 3.15, dais_y + 1.45, dais_z + 2.85), 4.45, Color("#E4BA82"))
						if scol != null:
							scol.flip_h = (side > 0.0)
							_spawned_prop_count += 1
						var scol_bg := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 3.55, dais_y + 1.30, dais_z - 1.55), 3.35, Color("#CFA16A"))
						if scol_bg != null:
							scol_bg.flip_h = (side < 0.0)
							_spawned_prop_count += 1
					var tb_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, Color(1.0, 0.84, 0.48, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if tb_beam != null:
						_animated_props.append({ "node": tb_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.4 })
				"tapu_fini":
					# Ruins of Hope: Misty coastal stone temple with soft translucent sea-spray mist & pale-blue rays!
					for side: float in [-1.0, 1.0]:
						var mist := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(side * 2.35, dais_y + 0.58, dais_z - 1.95), 1.65, Color(0.68, 0.92, 1.0, 0.34), BaseMaterial3D.BILLBOARD_DISABLED, true)
						if mist != null:
							mist.flip_h = (side > 0.0)
							_animated_props.append({ "node": mist, "kind": "float", "base_y": mist.position.y, "phase": side * 1.4, "speed": 1.9 })
							_spawned_prop_count += 1
						var f_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.05, dais_y + 2.05, dais_z - 0.85), 0.68, Color(0.56, 0.90, 1.0, 0.78), BaseMaterial3D.BILLBOARD_DISABLED, true)
						if f_orb != null:
							_animated_props.append({ "node": f_orb, "kind": "float", "base_y": f_orb.position.y, "phase": side * 1.8, "speed": 1.7 })
							_spawned_prop_count += 1
					var tf_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, Color(0.66, 0.90, 1.0, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if tf_beam != null:
						_animated_props.append({ "node": tf_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.2 })

		# ======================================================================
		# WAVE 3 — GENERATION 8 (GALAR & HISUI)
		# ======================================================================
		"zacian", "zamazenta":
			# --- SLUMBERING WEALD SHRINE (GALAR) ---
			# Fog-shrouded ancient woodland clearing with the mossy Rusted Sword & Rusted Shield stone altar + swirling silver-blue mist!
			var sword_shrine := _add_hd2d_prop_sprite(props_root, "prop_slumbering_sword_shield.png", Vector3(0.0, dais_y + 1.25, dais_z - 2.15), 2.55)
			if sword_shrine != null:
				_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var mist := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.45, dais_y + 0.52, dais_z - 0.95), 1.35, Color(0.72, 0.88, 1.0, 0.34), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if mist != null:
					mist.flip_h = (side > 0.0)
					_animated_props.append({ "node": mist, "kind": "float", "base_y": mist.position.y, "phase": side * 1.5, "speed": 1.4 })
					_spawned_prop_count += 1
			var w_col := Color(0.52, 0.92, 1.0, 0.30) if species_key == "zacian" else Color(1.0, 0.56, 0.72, 0.30)
			var w_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, w_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
			if w_beam != null:
				_animated_props.append({ "node": w_beam, "kind": "pulse_alpha", "base_y": w_col.a, "phase": 0.0, "speed": 1.3 })

		"eternatus":
			# --- HAMMERLOCKE ENERGY PLANT TOWER SUMMIT (GALAR) ---
			# Towering crimson-magenta Dynamax energy vortex beam + pulsing storm arcs + fractured steel-and-stone summit!
			var d_beam := _add_hd2d_prop_sprite(props_root, "prop_dynamax_beam_red.png", Vector3(0.0, dais_y + 3.10, dais_z - 1.55), 6.8, Color(1.0, 0.86, 0.94, 0.82), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if d_beam != null:
				_animated_props.append({ "node": d_beam, "kind": "pulse_alpha", "base_y": 0.82, "phase": 0.0, "speed": 2.4 })
				_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var tower_col := _add_hd2d_prop_sprite(props_root, "prop_distortion_monolith.png", Vector3(side * 3.15, dais_y + 1.45, dais_z + 2.85), 4.55, Color("#7A5278"))
				if tower_col != null:
					tower_col.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var red_arc := _add_hd2d_prop_sprite(props_root, "prop_psychic_arc.png", Vector3(side * 2.05, dais_y + 2.25, dais_z - 0.85), 1.75, Color(1.0, 0.24, 0.56, 0.90), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -18.0))
				if red_arc != null:
					_animated_props.append({ "node": red_arc, "kind": "flicker", "base_y": 0.90, "phase": side * 1.4, "speed": 7.8 })
					_spawned_prop_count += 1
			_lightning_flash_light = OmniLight3D.new()
			_lightning_flash_light.name = "HammerlockeDynamaxStormLight"
			_lightning_flash_light.position = Vector3(0.0, dais_y + 4.2, dais_z - 1.5)
			_lightning_flash_light.light_color = Color("#FF2A6D")
			_lightning_flash_light.light_energy = 1.9
			_lightning_flash_light.omni_range = 16.0
			props_root.add_child(_lightning_flash_light)

		"calyrex", "glastrier", "spectrier":
			# --- CROWN SHRINE — CROWN TUNDRA (GALAR) ---
			# Snow-swept mountaintop stone temple flanked by tattered royal banners + emerald-gold / icy glacial / spectral violet aura!
			var ban_tint := Color.WHITE if species_key == "calyrex" else (Color("#A8E6FF") if species_key == "glastrier" else Color("#B898E8"))
			for side: float in [-1.0, 1.0]:
				var banner := _add_hd2d_prop_sprite(props_root, "prop_crown_royal_banner.png", Vector3(side * 3.18, dais_y + 1.42, dais_z - 1.45), 2.85, ban_tint)
				if banner != null:
					banner.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			if species_key == "calyrex":
				for side: float in [-1.0, 1.0]:
					var crown_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 1.95, dais_y + 2.25, dais_z - 0.90), 0.72, Color(0.56, 1.0, 0.72, 0.82), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if crown_orb != null:
						_animated_props.append({ "node": crown_orb, "kind": "float", "base_y": crown_orb.position.y, "phase": side * 1.4, "speed": 1.8 })
						_spawned_prop_count += 1
			elif species_key == "glastrier":
				for side: float in [-1.0, 1.0]:
					var berg := _add_hd2d_prop_sprite(props_root, "prop_glacial_iceberg.png", Vector3(side * 3.25, dais_y + 1.25, dais_z + 2.65), 3.45)
					if berg != null:
						berg.flip_h = (side > 0.0)
						_spawned_prop_count += 1
			elif species_key == "spectrier":
				for side: float in [-1.0, 1.0]:
					var wisp := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.35, dais_y + 0.56, dais_z - 0.85), 1.35, Color(0.56, 0.28, 0.96, 0.38), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if wisp != null:
						_animated_props.append({ "node": wisp, "kind": "float", "base_y": wisp.position.y, "phase": side * 1.5, "speed": 1.6 })
						_spawned_prop_count += 1
			var cs_col := Color(0.52, 1.0, 0.72, 0.30) if species_key == "calyrex" else (Color(0.64, 0.94, 1.0, 0.30) if species_key == "glastrier" else Color(0.76, 0.48, 1.0, 0.32))
			var cs_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, cs_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
			if cs_beam != null:
				_animated_props.append({ "node": cs_beam, "kind": "pulse_alpha", "base_y": cs_col.a, "phase": 0.0, "speed": 1.4 })

		"regieleki", "regidrago":
			# --- SPLIT-DECISION RUINS — CROWN TUNDRA (GALAR) ---
			# Dark megalithic stone temple with glowing 7-dot floor patterns + Braille tablets + crackling yellow arcs (Regieleki) or crimson draconic flares (Regidrago)!
			var is_eleki := (species_key == "regieleki")
			var r_tint := Color("#FFE876") if is_eleki else Color("#FF6A84")
			for side: float in [-1.0, 1.0]:
				var tab := _add_hd2d_prop_sprite(props_root, "prop_braille_tablet.png", Vector3(side * 2.55, dais_y + 1.35, dais_z - 1.85), 2.35, r_tint)
				if tab != null:
					_spawned_prop_count += 1
				var col := _add_hd2d_prop_sprite(props_root, "prop_spear_broken_col.png", Vector3(side * 3.15, dais_y + 1.42, dais_z + 2.85), 4.45, Color("#7A7858") if is_eleki else Color("#784856"))
				if col != null:
					col.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var energy := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png" if is_eleki else "prop_white_flame_plume.png", Vector3(side * 1.95, dais_y + (2.10 if is_eleki else 1.25), dais_z - 0.85), 1.85, Color(1.0, 0.94, 0.36, 0.92) if is_eleki else Color(1.0, 0.22, 0.38, 0.86), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -14.0) if is_eleki else Vector3.ZERO)
				if energy != null:
					_animated_props.append({ "node": energy, "kind": "flicker", "base_y": 0.90, "phase": side * 1.5, "speed": 8.0 if is_eleki else 5.4 })
					_spawned_prop_count += 1
			var sd_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, Color(r_tint.r, r_tint.g, r_tint.b, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if sd_beam != null:
				_animated_props.append({ "node": sd_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.6 })

		"enamorus":
			# --- SCARLET BOG — CRIMSON MIRELANDS (HISUI) ---
			# Atmospheric crimson-moss marshland with swirling spring-pink wind petals & soft bog mist!
			for ep: Array in [
				[Vector3(-2.30, dais_y + 2.50, dais_z - 0.65), 0.44, 0.2, -18.0],
				[Vector3(2.25, dais_y + 2.35, dais_z - 0.75), 0.42, 1.7, 22.0],
				[Vector3(-1.45, dais_y + 1.65, dais_z + 0.50), 0.36, 2.9, 14.0],
				[Vector3(1.60, dais_y + 2.85, dais_z - 1.25), 0.40, 0.9, -24.0],
				[Vector3(-2.85, dais_y + 1.40, dais_z - 1.35), 0.42, 3.8, 12.0],
				[Vector3(2.85, dais_y + 1.60, dais_z - 1.45), 0.40, 4.6, -15.0],
			]:
				var psp := _add_hd2d_prop_sprite(props_root, "prop_gracidea_petal.png", ep[0] as Vector3, float(ep[1]), Color("#FFB2D8"), BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(ep[3])))
				if psp != null:
					_animated_props.append({ "node": psp, "kind": "float", "base_y": psp.position.y, "phase": float(ep[2]), "speed": 1.9 })
					_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var bog_mist := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.40, dais_y + 0.45, dais_z - 0.85), 1.15, Color(0.96, 0.76, 0.86, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if bog_mist != null:
					_animated_props.append({ "node": bog_mist, "kind": "float", "base_y": bog_mist.position.y, "phase": side * 1.4, "speed": 1.5 })
					_spawned_prop_count += 1
			var en_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, Color(1.0, 0.74, 0.88, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if en_beam != null:
				_animated_props.append({ "node": en_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.3 })

		# ======================================================================
		# WAVE 3 — GENERATION 9 (PALDEA & KITAKAMI)
		# ======================================================================
		"koraidon", "miraidon":
			# --- AREA ZERO LAB / LOWER CAVERN (GREAT CRATER OF PALDEA) ---
			# Towering faceted iridescent Tera-crystal clusters + crater skylight beams (warm amber primal vs cool cyan electric)!
			var is_past := (species_key == "koraidon")
			var crys_tint := Color("#FFE6D4") if is_past else Color("#C4F0FF")
			for side: float in [-1.0, 1.0]:
				var tera_fg := _add_hd2d_prop_sprite(props_root, "prop_tera_hex_spire.png", Vector3(side * 3.35, dais_y + 1.18, dais_z + 2.75), 3.25, crys_tint)
				if tera_fg != null:
					tera_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var tera_bg := _add_hd2d_prop_sprite(props_root, "prop_tera_hex_spire.png", Vector3(side * 3.85, dais_y + 1.12, dais_z - 1.55), 2.65, crys_tint)
				if tera_bg != null:
					tera_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			var az_col := Color(1.0, 0.78, 0.44, 0.32) if is_past else Color(0.46, 0.90, 1.0, 0.32)
			var az_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, az_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
			if az_beam != null:
				_animated_props.append({ "node": az_beam, "kind": "pulse_alpha", "base_y": az_col.a, "phase": 0.0, "speed": 1.5 })

		"wo_chien", "chien_pao", "ting_lu", "chi_yu":
			# --- PALDEA SEALED SHRINES (GRASSWITHER / ICEREND / GROUNDBLIGHT / FIRESCOURGE) ---
			# Flanking glowing Paldean Ruin Seal Stakes tinted to each shrine's elemental seal color + signature weather!
			var stake_col := Color("#9E68FF") if species_key == "wo_chien" else (Color("#7AE8FF") if species_key == "chien_pao" else (Color("#F2B85C") if species_key == "ting_lu" else Color("#52B6FF")))
			for side: float in [-1.0, 1.0]:
				var st_near := _add_hd2d_prop_sprite(props_root, "prop_ruin_seal_stake.png", Vector3(side * 2.45, dais_y + 0.98, dais_z - 0.95), 2.15, stake_col)
				if st_near != null:
					st_near.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var st_far := _add_hd2d_prop_sprite(props_root, "prop_ruin_seal_stake.png", Vector3(side * 3.15, dais_y + 1.15, dais_z - 2.05), 2.35, stake_col.lightened(0.12))
				if st_far != null:
					st_far.flip_h = (side < 0.0)
					_spawned_prop_count += 1
			if species_key == "chi_yu":
				# Ethereal blue-and-orange Firescourge spirit flames dancing around the shrine!
				for side: float in [-1.0, 1.0]:
					var sfl := _add_hd2d_prop_sprite(props_root, "prop_spirit_flame_blue_orange.png", Vector3(side * 1.95, dais_y + 1.35, dais_z - 0.75), 1.65, Color(1.0, 1.0, 1.0, 0.90), BaseMaterial3D.BILLBOARD_DISABLED, true)
					if sfl != null:
						_animated_props.append({ "node": sfl, "kind": "flicker", "base_y": 0.90, "phase": side * 1.4, "speed": 5.6 })
						_spawned_prop_count += 1
			elif species_key == "chien_pao":
				for side: float in [-1.0, 1.0]:
					var ice := _add_hd2d_prop_sprite(props_root, "prop_glacial_iceberg.png", Vector3(side * 3.35, dais_y + 1.25, dais_z + 2.65), 3.35)
					if ice != null:
						ice.flip_h = (side > 0.0)
						_spawned_prop_count += 1
			var ru_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.90, dais_z - 0.85), 6.2, Color(stake_col.r, stake_col.g, stake_col.b, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if ru_beam != null:
				_animated_props.append({ "node": ru_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.5 })

		"ogerpon":
			# --- DREADED DEN — ONI MOUNTAIN (KITAKAMI) ---
			# Warm sunset mountain cavern overlook framed by mossy Kitakami stone `toro` lanterns & drifting twilight leaves!
			for side: float in [-1.0, 1.0]:
				var lant := _add_hd2d_prop_sprite(props_root, "prop_oni_stone_lantern.png", Vector3(side * 2.95, dais_y + 0.80, dais_z - 1.05), 1.72)
				if lant != null:
					lant.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			for ol: Array in [
				[Vector3(-2.15, dais_y + 2.45, dais_z - 0.70), 0.44, 0.2, -16.0],
				[Vector3(2.15, dais_y + 2.35, dais_z - 0.80), 0.42, 1.8, 20.0],
				[Vector3(-1.45, dais_y + 1.75, dais_z + 0.45), 0.36, 3.0, 12.0],
				[Vector3(1.55, dais_y + 2.75, dais_z - 1.25), 0.40, 1.1, -22.0],
			]:
				var lsp := _add_hd2d_prop_sprite(props_root, "prop_autumn_maple_leaf.png", ol[0] as Vector3, float(ol[1]), Color("#86E872"), BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(ol[3])))
				if lsp != null:
					_animated_props.append({ "node": lsp, "kind": "float", "base_y": lsp.position.y, "phase": float(ol[2]), "speed": 1.7 })
					_spawned_prop_count += 1
			var og_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(1.0, 0.82, 0.48, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if og_beam != null:
				_animated_props.append({ "node": og_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.3 })

		"terapagos":
			# --- AREA ZERO UNDERDEPTHS — CRYSTAL ABYSS (GREAT CRATER OF PALDEA) ---
			# Subterranean crystal cathedral over glowing turquoise abyss with colossal hexagonal Tera-crystal spires & prismatic rainbow god rays!
			for side: float in [-1.0, 1.0]:
				var sp_fg := _add_hd2d_prop_sprite(props_root, "prop_tera_hex_spire.png", Vector3(side * 3.45, dais_y + 1.22, dais_z + 2.75), 3.35)
				if sp_fg != null:
					sp_fg.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var sp_bg := _add_hd2d_prop_sprite(props_root, "prop_tera_hex_spire.png", Vector3(side * 3.90, dais_y + 1.15, dais_z - 1.55), 2.75, Color(0.88, 0.96, 1.0))
				if sp_bg != null:
					sp_bg.flip_h = (side < 0.0)
					_spawned_prop_count += 1
				var mist := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(side * 2.40, dais_y + 0.52, dais_z - 2.15), 1.65, Color(0.46, 0.98, 1.0, 0.36), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if mist != null:
					mist.flip_h = (side > 0.0)
					_animated_props.append({ "node": mist, "kind": "float", "base_y": mist.position.y, "phase": side * 1.4, "speed": 2.2 })
					_spawned_prop_count += 1
			for b_spec: Array in [
				[Vector3(0.0, dais_y + 2.95, dais_z - 0.80), 6.5, Color(0.56, 0.98, 1.0, 0.34), Vector3(0.0, 0.0, 0.0)],
				[Vector3(-1.35, dais_y + 3.00, dais_z - 1.25), 6.3, Color(1.0, 0.72, 0.96, 0.24), Vector3(0.0, 0.0, -14.0)],
				[Vector3(1.35, dais_y + 3.00, dais_z - 1.25), 6.3, Color(1.0, 0.94, 0.64, 0.24), Vector3(0.0, 0.0, 14.0)],
			]:
				var bm := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", b_spec[0] as Vector3, float(b_spec[1]), b_spec[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, b_spec[3] as Vector3)
				if bm != null:
					_animated_props.append({ "node": bm, "kind": "pulse_alpha", "base_y": (b_spec[2] as Color).a, "phase": bm.position.x, "speed": 1.4 })

		# ======================================================================
		# WAVE 4 — GROUP A: MISSING TRIO & REGIONAL BIRD MEMBERS
		# ======================================================================
		"raikou", "entei":
			# --- BURNED TOWER / TRACKLESS FOREST (JOHTO) ---
			# Charred timber ruins + golden-blue storm lightning (Raikou) or glowing volcanic embers (Entei)!
			var is_rk := (species_key == "raikou")
			for side: float in [-1.0, 1.0]:
				var beam_col := _add_hd2d_prop_sprite(props_root, "prop_burned_timber_pillar.png", Vector3(side * 3.15, dais_y + 1.48, dais_z + 2.75), 4.55, Color("#A8A0B8") if is_rk else Color("#C89684"))
				if beam_col != null:
					beam_col.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var fx := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png" if is_rk else "prop_white_flame_plume.png", Vector3(side * 2.00, dais_y + (2.15 if is_rk else 1.25), dais_z - 0.85), 1.85, Color(1.0, 0.92, 0.36, 0.92) if is_rk else Color(1.0, 0.44, 0.16, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -14.0) if is_rk else Vector3.ZERO)
				if fx != null:
					_animated_props.append({ "node": fx, "kind": "flicker", "base_y": 0.90, "phase": side * 1.5, "speed": 7.8 if is_rk else 5.2 })
					_spawned_prop_count += 1
			var bt_col := Color(0.68, 0.88, 1.0, 0.30) if is_rk else Color(1.0, 0.56, 0.24, 0.32)
			var bt_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, bt_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
			if bt_beam != null:
				_animated_props.append({ "node": bt_beam, "kind": "pulse_alpha", "base_y": bt_col.a, "phase": 0.0, "speed": 1.6 })

		"tornadus", "thundurus":
			# --- ABUNDANT SHRINE / STORM PEAKS (UNOVA) ---
			# High-altitude storm shrine flanked by swirling emerald cyclone clouds (Tornadus) or azure lightning (Thundurus)!
			var is_tor := (species_key == "tornadus")
			for side: float in [-1.0, 1.0]:
				var cloud := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.55, dais_y + 1.85, dais_z - 1.35), 1.65, Color(0.56, 1.0, 0.78, 0.42) if is_tor else Color(0.46, 0.78, 1.0, 0.42), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if cloud != null:
					cloud.flip_h = (side > 0.0)
					_animated_props.append({ "node": cloud, "kind": "float", "base_y": cloud.position.y, "phase": side * 1.5, "speed": 2.4 })
					_spawned_prop_count += 1
				var fx2 := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png" if is_tor else "prop_electric_arc_gold.png", Vector3(side * 2.05, dais_y + 2.20, dais_z - 0.75), 1.95, Color(0.62, 1.0, 0.80, 0.68) if is_tor else Color(0.48, 0.86, 1.0, 0.94), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -18.0))
				if fx2 != null:
					_animated_props.append({ "node": fx2, "kind": "flicker", "base_y": 0.86, "phase": side * 1.6, "speed": 6.4 if is_tor else 8.2 })
					_spawned_prop_count += 1
			var ab_col := Color(0.52, 1.0, 0.76, 0.30) if is_tor else Color(0.46, 0.82, 1.0, 0.32)
			var ab_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, ab_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
			if ab_beam != null:
				_animated_props.append({ "node": ab_beam, "kind": "pulse_alpha", "base_y": ab_col.a, "phase": 0.0, "speed": 1.6 })

		"articuno_galar", "zapdos_galar", "moltres_galar":
			# --- DYNA TREE HILL (CROWN TUNDRA) ---
			# Unobstructed giant crimson Dyna Tree canopy with drifting crimson cherry petals + Psychic / Fighting / Dark elemental flares!
			var gb_col := Color("#D872FF") if species_key == "articuno_galar" else (Color("#FF9238") if species_key == "zapdos_galar" else Color("#FF3468"))
			for dp: Array in [
				[Vector3(-2.35, dais_y + 2.55, dais_z - 0.70), 0.36, 0.2, -18.0],
				[Vector3(2.35, dais_y + 2.40, dais_z - 0.80), 0.34, 1.7, 22.0],
				[Vector3(-1.55, dais_y + 1.65, dais_z + 0.55), 0.30, 2.9, 14.0],
				[Vector3(1.65, dais_y + 2.85, dais_z - 1.25), 0.32, 0.9, -24.0],
			]:
				var pet := _add_hd2d_prop_sprite(props_root, "prop_autumn_maple_leaf.png", dp[0] as Vector3, float(dp[1]), Color("#FF5A8A"), BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(dp[3])))
				if pet != null:
					_animated_props.append({ "node": pet, "kind": "float", "base_y": pet.position.y, "phase": float(dp[2]), "speed": 1.8 })
					_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var aura := _add_hd2d_prop_sprite(props_root, "prop_psychic_arc.png" if species_key == "articuno_galar" else ("prop_electric_arc_gold.png" if species_key == "zapdos_galar" else "prop_white_flame_plume.png"), Vector3(side * 2.05, dais_y + 2.05, dais_z - 0.90), 1.80, Color(gb_col.r, gb_col.g, gb_col.b, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -14.0))
				if aura != null:
					_animated_props.append({ "node": aura, "kind": "flicker", "base_y": 0.88, "phase": side * 1.5, "speed": 6.8 })
					_spawned_prop_count += 1
			var gb_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(gb_col.r, gb_col.g, gb_col.b, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if gb_beam != null:
				_animated_props.append({ "node": gb_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.5 })

		# ======================================================================
		# WAVE 4 — GROUP B: CANONICAL & THEMED MYTHICALS
		# ======================================================================
		"mew":
			# --- FARAWAY ISLAND (HOENN) ---
			# Unobstructed overgrown emerald jungle ruins with delicate pink psychic light orbs, drifting petals & sunlit god rays!
			for side: float in [-1.0, 1.0]:
				var orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 1.95, dais_y + 2.25, dais_z - 0.85), 0.68, Color(1.0, 0.68, 0.88, 0.84), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if orb != null:
					_animated_props.append({ "node": orb, "kind": "float", "base_y": orb.position.y, "phase": side * 1.4, "speed": 1.8 })
					_spawned_prop_count += 1
				var j_mist := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.45, dais_y + 0.50, dais_z - 1.15), 1.25, Color(0.66, 1.0, 0.78, 0.24), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if j_mist != null:
					_animated_props.append({ "node": j_mist, "kind": "float", "base_y": j_mist.position.y, "phase": side * 1.5, "speed": 1.4 })
					_spawned_prop_count += 1
			for mp: Array in [
				[Vector3(-2.15, dais_y + 2.45, dais_z - 0.65), 0.34, 0.3],
				[Vector3(2.15, dais_y + 2.30, dais_z - 0.75), 0.32, 1.9],
			]:
				var psp := _add_hd2d_prop_sprite(props_root, "prop_gracidea_petal.png", mp[0] as Vector3, float(mp[1]), Color("#FFC4E2"))
				if psp != null:
					_animated_props.append({ "node": psp, "kind": "float", "base_y": psp.position.y, "phase": float(mp[2]), "speed": 1.7 })
					_spawned_prop_count += 1
			var mew_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.76, 1.0, 0.82, 0.32), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if mew_beam != null:
				_animated_props.append({ "node": mew_beam, "kind": "pulse_alpha", "base_y": 0.32, "phase": 0.0, "speed": 1.3 })

		"manaphy", "keldeo":
			# --- SEASIDE HOLLOW (HISUI) / BALLIMERE LAKE (UNOVA/GALAR) ---
			# Glowing sea-cave caustics or misty lakeside stones with shimmering cyan mist & water-light shafts!
			var is_man := (species_key == "manaphy")
			for side: float in [-1.0, 1.0]:
				var spray := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(side * 2.45, dais_y + 0.65, dais_z - 1.85), 1.75, Color(0.56, 0.96, 1.0, 0.38), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if spray != null:
					spray.flip_h = (side > 0.0)
					_animated_props.append({ "node": spray, "kind": "float", "base_y": spray.position.y, "phase": side * 1.5, "speed": 2.0 })
					_spawned_prop_count += 1
				var orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 1.95, dais_y + 2.15, dais_z - 0.85), 0.72, Color(0.46, 0.92, 1.0, 0.84) if is_man else Color(0.68, 0.96, 1.0, 0.82), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if orb != null:
					_animated_props.append({ "node": orb, "kind": "float", "base_y": orb.position.y, "phase": side * 1.6, "speed": 1.9 })
					_spawned_prop_count += 1
			var wa_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.54, 0.94, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if wa_beam != null:
				_animated_props.append({ "node": wa_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.4 })

		"genesect":
			# --- P2 LABORATORY (UNOVA) ---
			# Flanking glowing cyan Plasma Cryo-Containment Cylinders + high-voltage arcs!
			for side: float in [-1.0, 1.0]:
				var tube := _add_hd2d_prop_sprite(props_root, "prop_p2_cryo_tube.png", Vector3(side * 2.95, dais_y + 1.38, dais_z - 1.35), 2.95)
				if tube != null:
					tube.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var arc := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png", Vector3(side * 2.10, dais_y + 2.10, dais_z - 0.75), 1.65, Color(1.0, 0.32, 0.56, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -12.0))
				if arc != null:
					_animated_props.append({ "node": arc, "kind": "flicker", "base_y": 0.88, "phase": side * 1.5, "speed": 7.4 })
					_spawned_prop_count += 1
			var g_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.48, 0.90, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if g_beam != null:
				_animated_props.append({ "node": g_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.6 })

		"jirachi":
			# --- STARLIT WISHMAKER HILL ---
			# Unobstructed moonlit hilltop with painted wish-ribbon standing stones + orbiting starlight wisps & golden-cyan comet rays!
			for side: float in [-1.0, 1.0]:
				var star := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.05, dais_y + 2.45, dais_z - 0.85), 0.72, Color(1.0, 0.92, 0.46, 0.90), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if star != null:
					_animated_props.append({ "node": star, "kind": "float", "base_y": star.position.y, "phase": side * 1.5, "speed": 1.8 })
					_spawned_prop_count += 1
				var wish_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.75, dais_y + 1.45, dais_z - 1.25), 0.54, Color(0.56, 0.96, 1.0, 0.84), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if wish_orb != null:
					_animated_props.append({ "node": wish_orb, "kind": "float", "base_y": wish_orb.position.y, "phase": side * 2.3, "speed": 2.1 })
					_spawned_prop_count += 1
			for jb: Array in [
				[Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.5, Color(1.0, 0.92, 0.56, 0.34), Vector3.ZERO],
				[Vector3(-1.35, dais_y + 3.00, dais_z - 1.25), 6.2, Color(0.56, 0.94, 1.0, 0.22), Vector3(0.0, 0.0, -14.0)],
				[Vector3(1.35, dais_y + 3.00, dais_z - 1.25), 6.2, Color(1.0, 0.94, 0.62, 0.22), Vector3(0.0, 0.0, 14.0)],
			]:
				var j_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", jb[0] as Vector3, float(jb[1]), jb[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, jb[3] as Vector3)
				if j_beam != null:
					_animated_props.append({ "node": j_beam, "kind": "pulse_alpha", "base_y": (jb[2] as Color).a, "phase": j_beam.position.x, "speed": 1.4 })

		"meloetta":
			# --- CASTELIA MUSICAL STAGE (UNOVA) ---
			# Soft layered volumetric golden & emerald theater spotlights framing Meloetta cleanly over the painted velvet stage!
			for mb: Array in [
				[Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(1.0, 0.92, 0.58, 0.36), Vector3.ZERO],
				[Vector3(-1.85, dais_y + 2.85, dais_z - 1.25), 6.0, Color(0.58, 1.0, 0.78, 0.24), Vector3(0.0, 0.0, -14.0)],
				[Vector3(1.85, dais_y + 2.85, dais_z - 1.25), 6.0, Color(0.58, 1.0, 0.78, 0.24), Vector3(0.0, 0.0, 14.0)],
			]:
				var sp_b := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", mb[0] as Vector3, float(mb[1]), mb[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, mb[3] as Vector3)
				if sp_b != null:
					_animated_props.append({ "node": sp_b, "kind": "pulse_alpha", "base_y": (mb[2] as Color).a, "phase": sp_b.position.x, "speed": 1.5 })
					_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var m_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 1.95, dais_y + 2.20, dais_z - 0.85), 0.68, Color(0.64, 1.0, 0.80, 0.84) if side < 0.0 else Color(1.0, 0.86, 0.52, 0.84), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if m_orb != null:
					_animated_props.append({ "node": m_orb, "kind": "float", "base_y": m_orb.position.y, "phase": side * 1.6, "speed": 1.8 })
					_spawned_prop_count += 1

		"hoopa":
			# --- DESERT RING RUINS ---
			# Floating spinning golden Hoopa Hyperspace Rings framing sunlit sandstone pillars!
			for side: float in [-1.0, 1.0]:
				var ring := _add_hd2d_prop_sprite(props_root, "prop_hoopa_gold_ring.png", Vector3(side * 2.25, dais_y + 2.25, dais_z - 1.25), 2.15)
				if ring != null:
					_animated_props.append({ "node": ring, "kind": "float", "base_y": ring.position.y, "phase": side * 1.4, "speed": 2.0 })
					_spawned_prop_count += 1
				var scol := _add_hd2d_prop_sprite(props_root, "prop_relic_hieroglyph_pillar.png", Vector3(side * 3.25, dais_y + 1.40, dais_z + 2.75), 4.25, Color("#E4BA82"))
				if scol != null:
					scol.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			var ring_top := _add_hd2d_prop_sprite(props_root, "prop_hoopa_gold_ring.png", Vector3(0.0, dais_y + 3.45, dais_z - 2.10), 2.65)
			if ring_top != null:
				_animated_props.append({ "node": ring_top, "kind": "spin_z", "base_y": ring_top.position.y, "phase": 0.0, "speed": 0.55 })
				_spawned_prop_count += 1

		"volcanion":
			# --- STEAMING GEYSER CALDERA ---
			# Billowing superheated cyan-white steam geyser plumes rising around molten caldera rim!
			for side: float in [-1.0, 1.0]:
				var plume := _add_hd2d_prop_sprite(props_root, "prop_steam_geyser_plume.png", Vector3(side * 2.55, dais_y + 1.95, dais_z - 1.45), 3.85, Color(0.92, 0.98, 1.0, 0.72), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if plume != null:
					plume.flip_h = (side > 0.0)
					_animated_props.append({ "node": plume, "kind": "float", "base_y": plume.position.y, "phase": side * 1.5, "speed": 2.2 })
					_spawned_prop_count += 1
				var flame := _add_hd2d_prop_sprite(props_root, "prop_white_flame_plume.png", Vector3(side * 1.95, dais_y + 0.95, dais_z + 0.85), 1.35, Color(1.0, 0.48, 0.18, 0.82), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if flame != null:
					_animated_props.append({ "node": flame, "kind": "flicker", "base_y": 0.82, "phase": side * 1.3, "speed": 5.5 })
					_spawned_prop_count += 1

		"marshadow":
			# --- SHADOWED ALOLAN DOJO COURTYARD ---
			# Moonlit Alolan stone braziers burning with eerie emerald-teal shadow fire + low spectral mist!
			for side: float in [-1.0, 1.0]:
				var braz := _add_hd2d_prop_sprite(props_root, "prop_shadow_lantern_alola.png", Vector3(side * 2.75, dais_y + 0.92, dais_z - 1.15), 1.95)
				if braz != null:
					braz.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var smist := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.25, dais_y + 0.48, dais_z - 0.75), 1.25, Color(0.24, 0.90, 0.68, 0.34), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if smist != null:
					_animated_props.append({ "node": smist, "kind": "float", "base_y": smist.position.y, "phase": side * 1.4, "speed": 1.6 })
					_spawned_prop_count += 1
			var m_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.2, Color(0.38, 0.96, 0.78, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if m_beam != null:
				_animated_props.append({ "node": m_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.3 })

		"zeraora":
			# --- LIGHTNING-SCARRED CANYON PEAK ---
			# Twin cyan-gold plasma lightning arcs slashing across sun-baked canyon spires!
			for side: float in [-1.0, 1.0]:
				var arc := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png", Vector3(side * 2.15, dais_y + 2.25, dais_z - 0.95), 2.05, Color(0.46, 0.96, 1.0, 0.94), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -16.0))
				if arc != null:
					_animated_props.append({ "node": arc, "kind": "flicker", "base_y": 0.94, "phase": side * 1.4, "speed": 8.4 })
					_spawned_prop_count += 1
				var g_arc := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png", Vector3(side * 2.95, dais_y + 1.55, dais_z + 1.85), 1.75, Color(1.0, 0.92, 0.38, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * 12.0))
				if g_arc != null:
					_animated_props.append({ "node": g_arc, "kind": "flicker", "base_y": 0.88, "phase": side * 2.2, "speed": 7.6 })
					_spawned_prop_count += 1

		# ======================================================================
		# WAVE 4 — GROUP C: GEN 7 ULTRA BEASTS (ULTRA SPACE WILDS)
		# ======================================================================
		"nihilego":
			# --- ULTRA DEEP SEA ---
			for side: float in [-1.0, 1.0]:
				var jel := _add_hd2d_prop_sprite(props_root, "prop_ultra_jelly_crystal.png", Vector3(side * 2.95, dais_y + 1.65, dais_z - 1.35), 2.95)
				if jel != null:
					jel.flip_h = (side > 0.0)
					_animated_props.append({ "node": jel, "kind": "float", "base_y": jel.position.y, "phase": side * 1.4, "speed": 1.6 })
					_spawned_prop_count += 1
			var uw1 := _add_hd2d_prop_sprite(props_root, "prop_ultra_wormhole_violet.png", Vector3(0.0, dais_y + 3.55, dais_z - 2.35), 3.45, Color(0.68, 0.96, 1.0, 0.78), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if uw1 != null:
				_animated_props.append({ "node": uw1, "kind": "spin_z", "base_y": uw1.position.y, "phase": 0.0, "speed": 0.65 })
				_spawned_prop_count += 1

		"buzzwole":
			# --- ULTRA JUNGLE ---
			for side: float in [-1.0, 1.0]:
				var flw := _add_hd2d_prop_sprite(props_root, "prop_gracidea_cluster.png", Vector3(side * 2.75, dais_y + 0.55, dais_z + 1.65), 1.65, Color("#A4F488"))
				if flw != null:
					flw.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			var uw2 := _add_hd2d_prop_sprite(props_root, "prop_ultra_wormhole_gold.png", Vector3(0.0, dais_y + 3.50, dais_z - 2.35), 3.35, Color(1.0, 0.76, 0.56, 0.76), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if uw2 != null:
				_animated_props.append({ "node": uw2, "kind": "spin_z", "base_y": uw2.position.y, "phase": 0.0, "speed": 0.65 })
				_spawned_prop_count += 1

		"pheromosa":
			# --- ULTRA DESERT ---
			for side: float in [-1.0, 1.0]:
				var qsp := _add_hd2d_prop_sprite(props_root, "prop_diancie_diamond.png", Vector3(side * 3.10, dais_y + 1.25, dais_z - 1.35), 2.75, Color("#E8F6FF"))
				if qsp != null:
					qsp.flip_h = (side > 0.0)
					_spawned_prop_count += 1
			var uw3 := _add_hd2d_prop_sprite(props_root, "prop_ultra_wormhole_gold.png", Vector3(0.0, dais_y + 3.55, dais_z - 2.35), 3.35, Color(0.86, 0.98, 1.0, 0.78), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if uw3 != null:
				_animated_props.append({ "node": uw3, "kind": "spin_z", "base_y": uw3.position.y, "phase": 0.0, "speed": 0.70 })
				_spawned_prop_count += 1

		"xurkitree":
			# --- ULTRA PLANT ---
			for side: float in [-1.0, 1.0]:
				var coil := _add_hd2d_prop_sprite(props_root, "prop_ultra_coil_tree.png", Vector3(side * 3.15, dais_y + 1.48, dais_z - 1.25), 3.25)
				if coil != null:
					coil.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var zap := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png", Vector3(side * 2.05, dais_y + 2.35, dais_z - 0.85), 1.90, Color(0.46, 0.88, 1.0, 0.94), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -16.0))
				if zap != null:
					_animated_props.append({ "node": zap, "kind": "flicker", "base_y": 0.94, "phase": side * 1.4, "speed": 8.6 })
					_spawned_prop_count += 1

		"celesteela":
			# --- ULTRA CRATER ---
			for side: float in [-1.0, 1.0]:
				var jet := _add_hd2d_prop_sprite(props_root, "prop_steam_geyser_plume.png", Vector3(side * 2.65, dais_y + 1.75, dais_z - 1.35), 3.45, Color(1.0, 0.72, 0.42, 0.74), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if jet != null:
					jet.flip_h = (side > 0.0)
					_animated_props.append({ "node": jet, "kind": "float", "base_y": jet.position.y, "phase": side * 1.5, "speed": 2.4 })
					_spawned_prop_count += 1
			var uw4 := _add_hd2d_prop_sprite(props_root, "prop_ultra_wormhole_gold.png", Vector3(0.0, dais_y + 3.55, dais_z - 2.35), 3.35, Color(1.0, 0.68, 0.36, 0.78), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if uw4 != null:
				_animated_props.append({ "node": uw4, "kind": "spin_z", "base_y": uw4.position.y, "phase": 0.0, "speed": 0.65 })
				_spawned_prop_count += 1

		"kartana":
			# --- ULTRA FOREST ---
			# Unobstructed painted origami bonsai bamboo grove with drifting emerald-ivory paper leaves & zen twilight mist!
			for ol: Array in [
				[Vector3(-2.15, dais_y + 2.40, dais_z - 0.70), 0.36, 0.3, -18.0],
				[Vector3(2.15, dais_y + 2.25, dais_z - 0.80), 0.34, 1.9, 22.0],
				[Vector3(-1.45, dais_y + 1.55, dais_z + 0.55), 0.30, 3.1, 14.0],
				[Vector3(1.55, dais_y + 2.75, dais_z - 1.20), 0.32, 1.1, -24.0],
			]:
				var lf := _add_hd2d_prop_sprite(props_root, "prop_gracidea_petal.png", ol[0] as Vector3, float(ol[1]), Color("#C8FFE0"), BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(ol[3])))
				if lf != null:
					_animated_props.append({ "node": lf, "kind": "float", "base_y": lf.position.y, "phase": float(ol[2]), "speed": 1.8 })
					_spawned_prop_count += 1
			var kf_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.72, 1.0, 0.82, 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if kf_beam != null:
				_animated_props.append({ "node": kf_beam, "kind": "pulse_alpha", "base_y": 0.28, "phase": 0.0, "speed": 1.4 })

		"guzzlord":
			# --- ULTRA RUIN ---
			# Tilted apocalyptic streetlamps + drifting ruin smog + looming golden-amber Ultra Wormhole!
			for side: float in [-1.0, 1.0]:
				var lamp := _add_hd2d_prop_sprite(props_root, "prop_ruin_streetlamp.png", Vector3(side * 3.20, dais_y + 1.48, dais_z - 1.35), 3.15)
				if lamp != null:
					lamp.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var smog := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.25, dais_y + 0.55, dais_z - 0.85), 1.35, Color(0.46, 0.36, 0.28, 0.38), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if smog != null:
					_animated_props.append({ "node": smog, "kind": "float", "base_y": smog.position.y, "phase": side * 1.4, "speed": 1.4 })
					_spawned_prop_count += 1
			var uw5 := _add_hd2d_prop_sprite(props_root, "prop_ultra_wormhole_gold.png", Vector3(0.0, dais_y + 3.55, dais_z - 2.35), 3.45, Color(1.0, 0.72, 0.32, 0.74), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if uw5 != null:
				_animated_props.append({ "node": uw5, "kind": "spin_z", "base_y": uw5.position.y, "phase": 0.0, "speed": 0.55 })
				_spawned_prop_count += 1

		"stakataka", "blacephalon":
			# --- PONI GROVE (ALOLA) ---
			var is_bl := (species_key == "blacephalon")
			var pg_wh := _add_hd2d_prop_sprite(props_root, "prop_ultra_wormhole_violet.png" if is_bl else "prop_ultra_wormhole_gold.png", Vector3(0.0, dais_y + 3.50, dais_z - 2.30), 3.45, Color(1.0, 0.66, 0.96, 0.84) if is_bl else Color(1.0, 0.84, 0.56, 0.80), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if pg_wh != null:
				_animated_props.append({ "node": pg_wh, "kind": "spin_z", "base_y": pg_wh.position.y, "phase": 0.0, "speed": 0.70 })
				_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var p_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.15, dais_y + 2.15, dais_z - 0.95), 0.78, Color(1.0, 0.42, 0.86, 0.88) if is_bl else Color(0.56, 0.84, 1.0, 0.82), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if p_orb != null:
					_animated_props.append({ "node": p_orb, "kind": "float", "base_y": p_orb.position.y, "phase": side * 1.5, "speed": 2.2 })
					_spawned_prop_count += 1

		"poipole", "naganadel":
			# --- ULTRA MEGALOPOLIS SPIRE ---
			var is_nag := (species_key == "naganadel")
			var nm_wh := _add_hd2d_prop_sprite(props_root, "prop_ultra_wormhole_violet.png", Vector3(0.0, dais_y + 3.45, dais_z - 2.20), 3.65, Color(0.92, 0.46, 1.0, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if nm_wh != null:
				_animated_props.append({ "node": nm_wh, "kind": "spin_z", "base_y": nm_wh.position.y, "phase": 0.0, "speed": 0.78 if is_nag else 0.62 })
				_spawned_prop_count += 1
			for side: float in [-1.0, 1.0]:
				var nbeam := _add_hd2d_prop_sprite(props_root, "prop_prism_shard_beam.png", Vector3(side * 2.35, dais_y + 2.65, dais_z - 1.35), 4.85, Color(0.84, 0.42, 1.0, 0.66), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * 14.0))
				if nbeam != null:
					_animated_props.append({ "node": nbeam, "kind": "pulse_alpha", "base_y": 0.66, "phase": side * 1.3, "speed": 2.0 })
					_spawned_prop_count += 1

		# ======================================================================
		# WAVE 4 — GROUP D: GEN 8-9 DLC STATIC ENCOUNTERS
		# ======================================================================
		"kubfu", "urshifu":
			# --- TOWER OF WATERS & TOWER OF DARKNESS (ISLE OF ARMOR) ---
			# Unobstructed coastal pagoda rooftop with painted hanging scrolls + glowing sapphire wave / crimson twilight energy orbs & sea mist!
			var is_dark := (species_key == "urshifu")
			var tw_col := Color(0.96, 0.34, 0.56, 0.32) if is_dark else Color(0.46, 0.86, 1.0, 0.32)
			for side: float in [-1.0, 1.0]:
				var mist_t := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png" if is_dark else "prop_waterfall_spray.png", Vector3(side * 2.40, dais_y + 0.58, dais_z - 1.25), 1.45, Color(0.86, 0.28, 0.56, 0.34) if is_dark else Color(0.56, 0.92, 1.0, 0.36), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if mist_t != null:
					mist_t.flip_h = (side > 0.0)
					_animated_props.append({ "node": mist_t, "kind": "float", "base_y": mist_t.position.y, "phase": side * 1.4, "speed": 1.6 })
					_spawned_prop_count += 1
				var ki_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.05, dais_y + 2.15, dais_z - 0.85), 0.72, Color(1.0, 0.38, 0.64, 0.86) if is_dark else Color(0.48, 0.90, 1.0, 0.86), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if ki_orb != null:
					_animated_props.append({ "node": ki_orb, "kind": "float", "base_y": ki_orb.position.y, "phase": side * 1.6, "speed": 1.9 })
					_spawned_prop_count += 1
			var tw_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, tw_col, BaseMaterial3D.BILLBOARD_DISABLED, true)
			if tw_beam != null:
				_animated_props.append({ "node": tw_beam, "kind": "pulse_alpha", "base_y": tw_col.a, "phase": 0.0, "speed": 1.5 })

		"okidogi", "munkidori", "fezandipiti", "pecharunt":
			# --- LOYALTY PLAZA & ONI MOUNTAIN (KITAKAMI) ---
			# Unobstructed painted Kitakami shrine & torii gate framed by mossy weathered `toro` stone lanterns, autumn leaves & eerie toxic-violet mist!
			var is_pech := (species_key == "pecharunt")
			for side: float in [-1.0, 1.0]:
				var lant := _add_hd2d_prop_sprite(props_root, "prop_oni_stone_lantern.png", Vector3(side * 3.15, dais_y + 0.82, dais_z - 1.05), 1.72, Color("#D8C2EE") if is_pech else Color.WHITE)
				if lant != null:
					lant.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var t_mist := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.25, dais_y + 0.52, dais_z - 0.85), 1.35, Color(0.76, 0.32, 0.96, 0.42 if is_pech else 0.28), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if t_mist != null:
					_animated_props.append({ "node": t_mist, "kind": "float", "base_y": t_mist.position.y, "phase": side * 1.4, "speed": 1.7 })
					_spawned_prop_count += 1
			for ml: Array in [
				[Vector3(-2.10, dais_y + 2.40, dais_z - 0.70), 0.36, 0.2, -16.0],
				[Vector3(2.10, dais_y + 2.30, dais_z - 0.80), 0.34, 1.8, 20.0],
			]:
				var lf2 := _add_hd2d_prop_sprite(props_root, "prop_autumn_maple_leaf.png", ml[0] as Vector3, float(ml[1]), Color("#DF68FF") if is_pech else Color("#FF6A48"), BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(ml[3])))
				if lf2 != null:
					_animated_props.append({ "node": lf2, "kind": "float", "base_y": lf2.position.y, "phase": float(ml[2]), "speed": 1.8 })
					_spawned_prop_count += 1
			var kp_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.84, 0.42, 1.0, 0.34 if is_pech else 0.26), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if kp_beam != null:
				_animated_props.append({ "node": kp_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.5 })

		"walking_wake", "gouging_fire", "raging_bolt", "iron_leaves", "iron_boulder", "iron_crown":
			# --- AREA ZERO CRATER (GREAT CRATER OF PALDEA — PARADOX BEASTS & SWORDS) ---
			# Towering faceted Tera-crystals + glowing Past (primeval amber-scarlet) vs Future (cybernetic cyan-violet) paradox energy rifts!
			var is_past_p := species_key in ["walking_wake", "gouging_fire", "raging_bolt"]
			var p_col := Color("#5CEEFF") if species_key == "walking_wake" else (Color("#FF8838") if species_key == "gouging_fire" else (Color("#FFE44C") if species_key == "raging_bolt" else (Color("#68FFAA") if species_key == "iron_leaves" else (Color("#FF9C54") if species_key == "iron_boulder" else Color("#72ECFF")))))
			for side: float in [-1.0, 1.0]:
				var tsp := _add_hd2d_prop_sprite(props_root, "prop_tera_hex_spire.png", Vector3(side * 3.35, dais_y + 1.22, dais_z + 2.65), 3.25, Color("#FFEAD4") if is_past_p else Color("#C6F0FF"))
				if tsp != null:
					tsp.flip_h = (side > 0.0)
					_spawned_prop_count += 1
				var rift := _add_hd2d_prop_sprite(props_root, "prop_paradox_energy_rift.png", Vector3(side * 2.35, dais_y + 2.35, dais_z - 1.45), 4.65, Color(p_col.r, p_col.g, p_col.b, 0.62), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * 10.0))
				if rift != null:
					_animated_props.append({ "node": rift, "kind": "pulse_alpha", "base_y": 0.62, "phase": side * 1.4, "speed": 1.9 })
					_spawned_prop_count += 1
			var px_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(p_col.r, p_col.g, p_col.b, 0.32), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if px_beam != null:
				_animated_props.append({ "node": px_beam, "kind": "pulse_alpha", "base_y": 0.32, "phase": 0.0, "speed": 1.5 })

		# ======================================================================
		# WAVE 5 — FINAL COMPLETIONIST WRAP-UP BIOMES (9 SPECIES)
		# ======================================================================
		"type_null", "silvally":
			# --- AETHER PARADISE CONSERVATION LAB (ALOLA) ---
			# Sleek white-and-gold observation bay with glowing cyan data orbs & soft golden-cyan skylight beams!
			var is_silv := (species_key == "silvally")
			for side: float in [-1.0, 1.0]:
				var d_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.15, dais_y + 2.25, dais_z - 0.90), 0.70, Color(1.0, 0.90, 0.48, 0.86) if is_silv else Color(0.46, 0.92, 1.0, 0.86), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if d_orb != null:
					_animated_props.append({ "node": d_orb, "kind": "float", "base_y": d_orb.position.y, "phase": side * 1.5, "speed": 1.8 })
					_spawned_prop_count += 1
				var c_arc := _add_hd2d_prop_sprite(props_root, "prop_electric_arc_gold.png", Vector3(side * 2.55, dais_y + 1.95, dais_z - 1.35), 1.65, Color(0.48, 0.92, 1.0, 0.72), BaseMaterial3D.BILLBOARD_DISABLED, true, Vector3(0.0, 0.0, side * -12.0))
				if c_arc != null:
					_animated_props.append({ "node": c_arc, "kind": "flicker", "base_y": 0.72, "phase": side * 1.4, "speed": 6.4 })
					_spawned_prop_count += 1
			var ae_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.66, 0.96, 1.0, 0.30) if not is_silv else Color(1.0, 0.94, 0.64, 0.32), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if ae_beam != null:
				_animated_props.append({ "node": ae_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.4 })

		"magearna":
			# --- CLOCKWORK ANTIQUE WORKSHOP ---
			# Warm dust-mote-lit artisan workshop with glowing golden-pink Soul-Heart sparks & stained-glass skylight shafts!
			for side: float in [-1.0, 1.0]:
				var sh_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 1.95, dais_y + 2.25, dais_z - 0.85), 0.72, Color(1.0, 0.66, 0.86, 0.88) if side < 0.0 else Color(1.0, 0.88, 0.48, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if sh_orb != null:
					_animated_props.append({ "node": sh_orb, "kind": "float", "base_y": sh_orb.position.y, "phase": side * 1.4, "speed": 1.6 })
					_spawned_prop_count += 1
				var sh_orb2 := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.70, dais_y + 1.35, dais_z - 1.25), 0.50, Color(1.0, 0.78, 0.90, 0.76), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if sh_orb2 != null:
					_animated_props.append({ "node": sh_orb2, "kind": "float", "base_y": sh_orb2.position.y, "phase": side * 2.3, "speed": 2.0 })
					_spawned_prop_count += 1
			for mb2: Array in [
				[Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(1.0, 0.88, 0.64, 0.34), Vector3.ZERO],
				[Vector3(-1.35, dais_y + 3.00, dais_z - 1.25), 6.0, Color(1.0, 0.72, 0.86, 0.22), Vector3(0.0, 0.0, -14.0)],
			]:
				var mg_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", mb2[0] as Vector3, float(mb2[1]), mb2[2] as Color, BaseMaterial3D.BILLBOARD_DISABLED, true, mb2[3] as Vector3)
				if mg_beam != null:
					_animated_props.append({ "node": mg_beam, "kind": "pulse_alpha", "base_y": (mb2[2] as Color).a, "phase": mg_beam.position.x, "speed": 1.3 })

		"meltan", "melmetal":
			# --- ANCIENT FOUNDRY / MYSTERY BOX SANCTUM ---
			# Sunlit overgrown stone-and-iron forge with molten-gold embers, metallic sheen & warm skylight shafts!
			var is_melm := (species_key == "melmetal")
			for side: float in [-1.0, 1.0]:
				var emb := _add_hd2d_prop_sprite(props_root, "prop_white_flame_plume.png", Vector3(side * 2.55, dais_y + 0.98, dais_z - 1.25), 1.45 if is_melm else 1.25, Color(1.0, 0.78, 0.28, 0.78), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if emb != null:
					_animated_props.append({ "node": emb, "kind": "flicker", "base_y": 0.78, "phase": side * 1.5, "speed": 5.2 })
					_spawned_prop_count += 1
				var m_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.05, dais_y + 2.20, dais_z - 0.85), 0.68, Color(1.0, 0.86, 0.42, 0.84) if side < 0.0 else Color(0.84, 0.90, 0.98, 0.84), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if m_orb != null:
					_animated_props.append({ "node": m_orb, "kind": "float", "base_y": m_orb.position.y, "phase": side * 1.6, "speed": 1.9 })
					_spawned_prop_count += 1
			var fn_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.5, Color(1.0, 0.88, 0.52, 0.34), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if fn_beam != null:
				_animated_props.append({ "node": fn_beam, "kind": "pulse_alpha", "base_y": 0.34, "phase": 0.0, "speed": 1.4 })

		"zarude":
			# --- FOREST OF FOCUS (ISLE OF ARMOR) ---
			# Sun-dappled primeval woodland with swirling emerald leaves, woodland mist & golden-green canopy beams!
			for zl: Array in [
				[Vector3(-2.25, dais_y + 2.45, dais_z - 0.70), 0.38, 0.2, -16.0],
				[Vector3(2.25, dais_y + 2.30, dais_z - 0.80), 0.36, 1.8, 22.0],
				[Vector3(-1.45, dais_y + 1.60, dais_z + 0.50), 0.32, 3.0, 14.0],
				[Vector3(1.55, dais_y + 2.75, dais_z - 1.20), 0.34, 1.0, -24.0],
			]:
				var zlf := _add_hd2d_prop_sprite(props_root, "prop_autumn_maple_leaf.png", zl[0] as Vector3, float(zl[1]), Color("#68EE76"), BaseMaterial3D.BILLBOARD_DISABLED, false, Vector3(0.0, 0.0, float(zl[3])))
				if zlf != null:
					_animated_props.append({ "node": zlf, "kind": "float", "base_y": zlf.position.y, "phase": float(zl[2]), "speed": 1.8 })
					_spawned_prop_count += 1
			var zf_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.68, 1.0, 0.72, 0.32), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if zf_beam != null:
				_animated_props.append({ "node": zf_beam, "kind": "pulse_alpha", "base_y": 0.32, "phase": 0.0, "speed": 1.3 })

		"phione":
			# --- SEASIDE HOLLOW — TIDE POOL ---
			for side: float in [-1.0, 1.0]:
				var pspray := _add_hd2d_prop_sprite(props_root, "prop_waterfall_spray.png", Vector3(side * 2.40, dais_y + 0.62, dais_z - 1.80), 1.65, Color(0.62, 0.98, 1.0, 0.38), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if pspray != null:
					pspray.flip_h = (side > 0.0)
					_animated_props.append({ "node": pspray, "kind": "float", "base_y": pspray.position.y, "phase": side * 1.4, "speed": 2.0 })
					_spawned_prop_count += 1
				var p_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 1.90, dais_y + 2.15, dais_z - 0.85), 0.66, Color(0.56, 0.96, 1.0, 0.86), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if p_orb != null:
					_animated_props.append({ "node": p_orb, "kind": "float", "base_y": p_orb.position.y, "phase": side * 1.6, "speed": 1.8 })
					_spawned_prop_count += 1
			var ph_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.4, Color(0.58, 0.96, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if ph_beam != null:
				_animated_props.append({ "node": ph_beam, "kind": "pulse_alpha", "base_y": 0.30, "phase": 0.0, "speed": 1.4 })

		"cosmog", "cosmoem":
			# --- LAKE OF THE SUNNE / MOONE (ALOLA) ---
			# Starlit high-altitude crescent shrine lake with twin solar-gold & lunar-violet nebula orbs + starlight rays!
			var is_cm := (species_key == "cosmoem")
			for side: float in [-1.0, 1.0]:
				var c_orb := _add_hd2d_prop_sprite(props_root, "prop_lake_psychic_orb.png", Vector3(side * 2.05, dais_y + 2.35, dais_z - 0.85), 0.72, Color(1.0, 0.86, 0.46, 0.88) if side < 0.0 else Color(0.68, 0.56, 1.0, 0.88), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if c_orb != null:
					_animated_props.append({ "node": c_orb, "kind": "float", "base_y": c_orb.position.y, "phase": side * 1.5, "speed": 1.7 })
					_spawned_prop_count += 1
				var lm_mist := _add_hd2d_prop_sprite(props_root, "prop_organic_cloud.png", Vector3(side * 2.35, dais_y + 0.50, dais_z - 1.15), 1.30, Color(0.56, 0.72, 1.0, 0.30), BaseMaterial3D.BILLBOARD_DISABLED, true)
				if lm_mist != null:
					_animated_props.append({ "node": lm_mist, "kind": "float", "base_y": lm_mist.position.y, "phase": side * 1.6, "speed": 1.4 })
					_spawned_prop_count += 1
			var lm_beam := _add_hd2d_prop_sprite(props_root, "vfx_volumetric_beam.png", Vector3(0.0, dais_y + 2.95, dais_z - 0.85), 6.5, Color(1.0, 0.90, 0.58, 0.32) if is_cm else Color(0.64, 0.84, 1.0, 0.32), BaseMaterial3D.BILLBOARD_DISABLED, true)
			if lm_beam != null:
				_animated_props.append({ "node": lm_beam, "kind": "pulse_alpha", "base_y": 0.32, "phase": 0.0, "speed": 1.4 })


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
			for pi in range(18):
				var frac := float(pi) / 17.0
				var ang := lerpf(deg_to_rad(-190.0), deg_to_rad(10.0), frac)
				var p_sp := _add_hd2d_prop_sprite(center_nd, "plate_%02d.png" % pi, Vector3(cos(ang) * 2.85, maxf(0.2, -sin(ang) * 1.65) + 1.35, 0.4), 0.52)
				if p_sp != null:
					_animated_props.append({ "node": p_sp, "kind": "float", "base_y": p_sp.position.y, "phase": float(pi) * 0.4, "speed": 2.0 })
		elif prop_id in ["celestial_arches", "stained_glass_arches", "lunar_arch"]:
			for side: float in [-1.0, 1.0]:
				_add_cyl(center_nd, 0.34, 0.44, 5.2, 16, Vector3(side * 3.8, 2.6, 0.4), mat_stone)
			_add_glow_ring(center_nd, 3.6, 3.85, Vector3(0.0, 3.6, 0.4), accent, Vector3(90.0, 0.0, 0.0))
		elif prop_id == "bronze_astrolabe":
			var a1 := _add_glow_ring(center_nd, 2.4, 2.58, Vector3(0.0, 2.9, 0.2), Color("#FFD166"), Vector3(68.0, 0.0, 12.0))
			var a2 := _add_glow_ring(center_nd, 1.7, 1.86, Vector3(0.0, 2.9, 0.2), Color("#63E2FF"), Vector3(-62.0, 30.0, -18.0))
			_animated_props.append({ "node": a1, "kind": "spin", "base_y": a1.position.y, "phase": 0.0, "speed": 0.65 })
			_animated_props.append({ "node": a2, "kind": "spin", "base_y": a2.position.y, "phase": 0.8, "speed": -0.95 })
		elif prop_id == "fossil_ribcage_arches":
			for side: float in [-1.0, 1.0]:
				for ri in range(3):
					_add_cyl(center_nd, 0.16, 0.30, 4.2, 10, Vector3(side * (3.2 + float(ri) * 0.4), 2.0, 2.4 - float(ri) * 2.0), mat_stone, Vector3(0.0, 0.0, side * 24.0))
		else:
			var r1 := _add_glow_ring(center_nd, 2.1, 2.35, Vector3(0.0, 2.8, 0.0), accent, Vector3(72.0, 0.0, 18.0))
			var r2 := _add_glow_ring(center_nd, 1.4, 1.60, Vector3(0.0, 2.8, 0.0), accent.lightened(0.3), Vector3(-68.0, 24.0, -20.0))
			_animated_props.append({ "node": r1, "kind": "spin", "base_y": r1.position.y, "phase": 0.0, "speed": 0.75 })
			_animated_props.append({ "node": r2, "kind": "spin", "base_y": r2.position.y, "phase": 1.2, "speed": -1.05 })
		return

	# Paired flanking props on left & right perimeters (all organic HD-2D cutouts or smooth tapered columns — ZERO boxy cubes!)
	for side_i in range(2):
		var pos := left_p if side_i == 0 else right_p
		var side_sign := -1.0 if side_i == 0 else 1.0
		var nd := Node3D.new()
		nd.name = "CanonProp_%s_%d" % [prop_id, side_i]
		nd.position = pos
		props_root.add_child(nd)
		_spawned_prop_count += 1

		if prop_id == "inverted_kelp_trees":
			nd.position.y = _boss_dais_y + 2.5 + float(idx % 2) * 0.45
			var crag := _add_hd2d_prop_sprite(nd, "prop_distortion_crag.png", Vector3.ZERO, 2.2)
			if crag != null:
				crag.flip_h = (side_i == 1)
			_animated_props.append({ "node": nd, "kind": "float", "base_y": nd.position.y, "phase": float(idx) + side_sign, "speed": 1.4 })
		elif prop_id in ["broken_marble_columns", "marble_columns", "obsidian_columns", "emerald_sky_pillars", "draconid_columns", "iron_pillars", "basalt_pillars", "crimson_pillars", "submerged_pillars", "waterfall_pillars", "sandstone_columns", "dragon_skull_columns", "frozen_throne_pillars"]:
			var p_tex := "prop_marble_pillar.png" if prop_id in ["broken_marble_columns", "marble_columns"] else ("prop_distortion_monolith.png" if prop_id in ["obsidian_columns", "basalt_pillars"] else "prop_sky_pillar_col.png")
			var col_sp := _add_hd2d_prop_sprite(nd, p_tex, Vector3(0.0, 2.0, 0.0), 4.2, Color.WHITE if p_tex != "prop_sky_pillar_col.png" else floor_tint.lerp(Color.WHITE, 0.65))
			if col_sp != null:
				col_sp.flip_h = (side_i == 1)
		elif prop_id in ["golden_light_pillars", "star_pillars"]:
			_add_cyl(nd, 0.48, 0.56, 0.34, 16, Vector3(0.0, 0.17, 0.0), mat_bronze)
			_add_hd2d_prop_sprite(nd, "vfx_volumetric_beam.png", Vector3(0.0, 2.9, 0.0), 5.6, Color(accent.r, accent.g, accent.b, 0.52), BaseMaterial3D.BILLBOARD_DISABLED, true)
		elif prop_id == "floating_boulders":
			nd.position.y = _boss_dais_y + 1.85 + float(idx % 2) * 0.45
			_add_hd2d_prop_sprite(nd, "prop_psychic_rock_shard.png", Vector3.ZERO, 1.35, accent.lerp(Color.WHITE, 0.65))
			_animated_props.append({ "node": nd, "kind": "float", "base_y": nd.position.y, "phase": float(idx) * 1.4 + side_sign, "speed": 1.8 })
		elif prop_id in ["abandoned_lab_tubes"]:
			_add_cyl(nd, 0.68, 0.74, 0.32, 16, Vector3(0.0, 0.16, 0.0), mat_bronze)
			_add_cyl(nd, 0.52, 0.52, 2.8, 16, Vector3(0.0, 1.65, 0.0), _make_pixel_mat("crystal_faceted_cyan", accent.lerp(Color("#60FFCC"), 0.4), Vector3.ONE, false, accent, 1.1, 0.68), Vector3.ZERO, false)
			_add_cyl(nd, 0.68, 0.68, 0.28, 16, Vector3(0.0, 3.12, 0.0), mat_bronze)
		elif prop_id in ["volcanic_spires", "obsidian_spires"]:
			var vs := _add_hd2d_prop_sprite(nd, "prop_distortion_monolith.png", Vector3(0.0, 1.7, 0.0), 3.4, Color("#FFA85C"))
			if vs != null:
				vs.flip_h = (side_i == 1)
		elif prop_id in ["amethyst_crystals", "psychic_crystals", "terastal_crystals", "tera_crystals", "frost_crystals", "ice_stalagmites", "crimson_crystals", "pink_diamond_spires", "emerald_hex_crystals", "hex_crystals", "oceanic_crystals", "glacial_spires", "storm_glass_shards", "coral_spires", "prism_towers", "prism_obelisks", "lake_crystals"]:
			var cr := _add_hd2d_prop_sprite(nd, "prop_amethyst_cluster.png", Vector3(0.0, 1.45, 0.0), 3.0, accent.lerp(Color.WHITE, 0.55))
			if cr != null:
				cr.flip_h = (side_i == 1)
		elif prop_id in ["magma_braziers", "magma_geysers", "victory_braziers", "golden_lanterns", "shadow_lanterns", "pure_spring_lanterns", "mist_braziers", "coastal_lanterns", "storm_braziers", "oni_mask_lanterns"]:
			_add_cyl(nd, 0.32, 0.44, 1.5, 16, Vector3(0.0, 0.75, 0.0), mat_bronze)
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
			_add_cyl(nd, 0.24, 0.32, 4.0, 12, Vector3(0.0, 2.0, 0.0), mat_bark)
			_add_cyl(nd, 1.55, 0.22, 0.65, 8, Vector3(0.0, 4.1, 0.0), _make_pixel_mat("wood_plank_grain", Color("#8C2D28"), Vector3(1.5, 1.0, 1.0)))
		elif prop_id in ["autumn_maple_leaves", "gracidea_blossoms", "cherry_petals", "ancient_fern_trees", "ancient_ferns", "glowing_moss", "dead_gnarled_trees", "dead_twisted_trees", "rainbow_crystal_tree", "crystal_tree", "origami_bamboo_groves"]:
			_add_cyl(nd, 0.20, 0.34, 2.4, 10, Vector3(0.0, 1.2, 0.0), mat_bark)
			var leaf_col := Color("#E86832") if prop_id == "autumn_maple_leaves" else (Color("#FF9CD2") if prop_id in ["cherry_petals", "gracidea_blossoms"] else accent.lerp(Color("#48B258"), 0.55))
			_add_hd2d_prop_sprite(nd, "prop_organic_canopy.png", Vector3(0.0, 2.85, 0.0), 2.15, leaf_col)
		elif prop_id in ["tesla_coils", "lightning_rods", "spark_pylons", "cable_tree_pylons", "storm_conduits", "chrono_gears", "time_gears", "galar_reactors", "crimson_lightning"]:
			_add_cyl(nd, 0.20, 0.42, 3.6, 12, Vector3(0.0, 1.8, 0.0), mat_bronze)
			var coil_r := _add_glow_ring(nd, 0.52, 0.68, Vector3(0.0, 3.2, 0.0), accent)
			_animated_props.append({ "node": coil_r, "kind": "spin", "base_y": coil_r.position.y, "phase": float(idx), "speed": 2.4 * side_sign })
		elif prop_id in ["storm_clouds", "wind_totems", "sky_obelisk", "starlight_obelisk", "sun_disk_obelisk", "lunar_archways"]:
			if prop_id == "storm_clouds":
				nd.position.y = _boss_dais_y + 1.85
				_add_hd2d_prop_sprite(nd, "prop_sky_floating_crag.png", Vector3.ZERO, 1.85, floor_tint.lerp(Color.WHITE, 0.55))
				_animated_props.append({ "node": nd, "kind": "float", "base_y": nd.position.y, "phase": side_sign * 1.4, "speed": 1.1 })
			else:
				_add_cyl(nd, 0.14, 0.52, 4.4, 8, Vector3(0.0, 2.2, 0.0), mat_stone)
				_add_glow_ring(nd, 0.62, 0.74, Vector3(0.0, 3.8, 0.0), accent, Vector3(90.0, 0.0, 0.0))
		else:
			# Organic obsidian/stone monolith spire (replaces raw cuboid blocks!)
			var msp := _add_hd2d_prop_sprite(nd, "prop_distortion_monolith.png", Vector3(0.0, 1.8, 0.0), 3.6, accent.lerp(Color.WHITE, 0.58))
			if msp != null:
				msp.flip_h = (side_i == 1)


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

	# Handcrafted Flagship Encounter Sprites (towering serpentine Rayquaza, Origin Giratina with flared spectral wings,
	# regal Normal/Shiny Arceus, levitating psychic Mewtwo!)
	if sp == "rayquaza":
		var rq_path := "%s/%s" % [HD2D_DOMAIN_ART_DIR, "boss_rayquaza_coil_shiny.png" if shiny else "boss_rayquaza_coil.png"]
		if ResourceLoader.exists(rq_path):
			return { "texture": ResourceLoader.load(rq_path) as Texture2D, "use_shiny_shader": false }
	elif sp == "giratina":
		if not shiny and ResourceLoader.exists("res://assets/sprites/infinite_fusion/base/giratina.png"):
			return { "texture": ResourceLoader.load("res://assets/sprites/infinite_fusion/base/giratina.png") as Texture2D, "use_shiny_shader": false }
	elif sp == "mewtwo":
		if not shiny and ResourceLoader.exists("res://assets/sprites/infinite_fusion/base/mewtwo.png"):
			return { "texture": ResourceLoader.load("res://assets/sprites/infinite_fusion/base/mewtwo.png") as Texture2D, "use_shiny_shader": false }
	elif sp == "arceus":
		var arc_p := "res://assets/sprites/battlers/shiny/arceus.png" if shiny else "res://assets/sprites/battlers/arceus.png"
		if ResourceLoader.exists(arc_p):
			return { "texture": ResourceLoader.load(arc_p) as Texture2D, "use_shiny_shader": false }
	elif sp == "rotom":
		var rot_p := "res://assets/sprites/battlers/shiny/rotom.png" if shiny else "res://assets/sprites/battlers/rotom.png"
		if ResourceLoader.exists(rot_p):
			return { "texture": ResourceLoader.load(rot_p) as Texture2D, "use_shiny_shader": false }
	elif sp in [
		"suicune", "celebi", "latias", "latios", "heatran", "uxie", "mesprit", "azelf", "cresselia", "shaymin", "cobalion", "terrakion", "virizion", "landorus", "victini", "volcarona",
		"xerneas", "yveltal", "zygarde", "diancie", "solgaleo", "lunala", "necrozma", "necrozma_dusk_mane", "necrozma_dawn_wings", "necrozma_ultra", "tapu_koko", "tapu_lele", "tapu_bulu", "tapu_fini",
		"zacian", "zamazenta", "eternatus", "calyrex", "glastrier", "spectrier", "regieleki", "regidrago", "enamorus",
		"koraidon", "miraidon", "wo_chien", "chien_pao", "ting_lu", "chi_yu", "ogerpon", "terapagos",
		# Wave 4 Completionist Gen 5 Sprites
		"raikou", "entei", "tornadus", "thundurus", "articuno_galar", "zapdos_galar", "moltres_galar",
		"mew", "manaphy", "keldeo", "genesect", "jirachi", "meloetta", "hoopa", "volcanion", "marshadow", "zeraora",
		"nihilego", "buzzwole", "pheromosa", "xurkitree", "celesteela", "kartana", "guzzlord", "stakataka", "blacephalon", "poipole", "naganadel",
		"kubfu", "urshifu", "okidogi", "munkidori", "fezandipiti", "pecharunt",
		"walking_wake", "iron_leaves", "gouging_fire", "raging_bolt", "iron_boulder", "iron_crown",
		# Wave 5 Final Completionist Species & Forms
		"type_null", "silvally", "magearna", "meltan", "melmetal", "zarude", "phione", "cosmog", "cosmoem",
		"groudon_primal", "kyogre_primal", "dialga_origin", "palkia_origin", "giratina_origin",
		"kyurem_black", "kyurem_white", "calyrex_ice", "calyrex_shadow", "hoopa_unbound", "zygarde_complete",
	]:
		var w2_p := ("res://assets/sprites/battlers/shiny/%s.png" % sp) if shiny else ("res://assets/sprites/battlers/%s.png" % sp)
		if ResourceLoader.exists(w2_p):
			return { "texture": ResourceLoader.load(w2_p) as Texture2D, "use_shiny_shader": false }

	if shiny:
		tex = ShinyVisuals.load_dedicated_shiny_texture(sp)
		if tex == null:
			use_shiny_shader = true
	if tex == null:
		tex = FusionSpriteBuilder._resolve_base_texture(sp)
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
	if is_active_species_already_caught():
		entrance_triggered = true
		if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
			HUDToastManager.show_toast("SANCTUARY CLEARED", "%s is already registered in your Paleodex." % str(active_blueprint.get("display_name", active_species_id.capitalize())), Color("#56E394"), 2.4)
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
	_boss_hover_lift_m = 0.0
	match active_species_id:
		"rayquaza":
			target_h = 3.15
			_boss_hover_lift_m = 0.42
		"giratina":
			target_h = 2.85
			_boss_hover_lift_m = 0.34
		"arceus":
			target_h = 2.55
			_boss_hover_lift_m = 0.04
		"mewtwo":
			target_h = 2.65
			_boss_hover_lift_m = 0.36
		"groudon":
			target_h = 2.88
			_boss_hover_lift_m = 0.0
		"kyogre":
			target_h = 2.85
			_boss_hover_lift_m = 0.24
		"dialga", "palkia":
			target_h = 2.78
			_boss_hover_lift_m = 0.0
		"lugia":
			target_h = 2.95
			_boss_hover_lift_m = 0.36
		"ho_oh":
			target_h = 2.95
			_boss_hover_lift_m = 0.38
		"articuno", "zapdos":
			target_h = 2.68
			_boss_hover_lift_m = 0.36
		"moltres":
			target_h = 2.78
			_boss_hover_lift_m = 0.40
		"reshiram", "zekrom":
			target_h = 2.88
			_boss_hover_lift_m = 0.10
		"kyurem":
			target_h = 2.82
			_boss_hover_lift_m = 0.0
		"regirock", "registeel", "regipyre", "regitide", "regiflora", "regibrawl", "regivenom", "regiterra", "regichitin", "regiumbra":
			target_h = 2.55
			_boss_hover_lift_m = 0.0
		"regice", "regigale", "regipsyche", "regiwraith", "regifae":
			target_h = 2.55
			_boss_hover_lift_m = 0.22
		"regigigas":
			target_h = 2.92
			_boss_hover_lift_m = 0.0
		"deoxys":
			target_h = 2.62
			_boss_hover_lift_m = 0.36
		"darkrai":
			target_h = 2.65
			_boss_hover_lift_m = 0.42
		"rotom":
			target_h = 1.92
			_boss_hover_lift_m = 0.44
		"suicune":
			target_h = 2.68
			_boss_hover_lift_m = 0.0
		"celebi":
			target_h = 2.05
			_boss_hover_lift_m = 0.44
		"latias", "latios":
			target_h = 2.72
			_boss_hover_lift_m = 0.38
		"heatran":
			target_h = 2.68
			_boss_hover_lift_m = 0.0
		"uxie", "mesprit", "azelf":
			target_h = 2.15
			_boss_hover_lift_m = 0.44
		"cresselia":
			target_h = 2.70
			_boss_hover_lift_m = 0.38
		"shaymin":
			target_h = 2.05
			_boss_hover_lift_m = 0.0
		"cobalion", "terrakion", "virizion":
			target_h = 2.68
			_boss_hover_lift_m = 0.0
		"landorus":
			target_h = 2.75
			_boss_hover_lift_m = 0.34
		"victini":
			target_h = 2.10
			_boss_hover_lift_m = 0.34
		"volcarona":
			target_h = 2.72
			_boss_hover_lift_m = 0.32
		# Wave 3 — Gen 6 (Kalos)
		"xerneas":
			target_h = 2.82
			_boss_hover_lift_m = 0.0
		"yveltal":
			target_h = 2.92
			_boss_hover_lift_m = 0.36
		"zygarde":
			target_h = 2.78
			_boss_hover_lift_m = 0.0
		"diancie":
			target_h = 2.18
			_boss_hover_lift_m = 0.28
		# Wave 3 — Gen 7 (Alola)
		"solgaleo":
			target_h = 2.86
			_boss_hover_lift_m = 0.0
		"lunala":
			target_h = 2.95
			_boss_hover_lift_m = 0.38
		"necrozma":
			target_h = 2.84
			_boss_hover_lift_m = 0.34
		"tapu_koko", "tapu_lele", "tapu_bulu", "tapu_fini":
			target_h = 2.48
			_boss_hover_lift_m = 0.34
		# Wave 3 — Gen 8 (Galar & Hisui)
		"zacian", "zamazenta":
			target_h = 2.74
			_boss_hover_lift_m = 0.0
		"eternatus":
			target_h = 3.05
			_boss_hover_lift_m = 0.38
		"calyrex":
			target_h = 2.42
			_boss_hover_lift_m = 0.32
		"glastrier", "spectrier":
			target_h = 2.76
			_boss_hover_lift_m = 0.0
		"regieleki", "regidrago":
			target_h = 2.58
			_boss_hover_lift_m = 0.26
		"enamorus":
			target_h = 2.66
			_boss_hover_lift_m = 0.36
		# Wave 3 — Gen 9 (Paldea & Kitakami)
		"koraidon":
			target_h = 2.86
			_boss_hover_lift_m = 0.0
		"miraidon":
			target_h = 2.86
			_boss_hover_lift_m = 0.30
		"wo_chien", "chien_pao", "ting_lu":
			target_h = 2.62
			_boss_hover_lift_m = 0.0
		"chi_yu":
			target_h = 2.28
			_boss_hover_lift_m = 0.34
		"ogerpon":
			target_h = 2.44
			_boss_hover_lift_m = 0.0
		"terapagos":
			target_h = 2.82
			_boss_hover_lift_m = 0.14
		# Wave 4 — Completionist Roster
		"raikou", "entei":
			target_h = 2.70
			_boss_hover_lift_m = 0.0
		"tornadus", "thundurus":
			target_h = 2.75
			_boss_hover_lift_m = 0.36
		"articuno_galar", "moltres_galar":
			target_h = 2.76
			_boss_hover_lift_m = 0.36
		"zapdos_galar":
			target_h = 2.68
			_boss_hover_lift_m = 0.0
		"mew", "manaphy", "jirachi", "meloetta", "hoopa":
			target_h = 2.15
			_boss_hover_lift_m = 0.42
		"keldeo", "genesect", "volcanion", "zeraora":
			target_h = 2.68
			_boss_hover_lift_m = 0.0
		"marshadow":
			target_h = 2.22
			_boss_hover_lift_m = 0.0
		"nihilego", "poipole":
			target_h = 2.28
			_boss_hover_lift_m = 0.42
		"kartana":
			target_h = 2.08
			_boss_hover_lift_m = 0.38
		"celesteela", "naganadel":
			target_h = 2.92
			_boss_hover_lift_m = 0.34
		"buzzwole", "pheromosa", "xurkitree", "stakataka", "blacephalon":
			target_h = 2.76
			_boss_hover_lift_m = 0.0
		"guzzlord":
			target_h = 2.98
			_boss_hover_lift_m = 0.0
		"kubfu":
			target_h = 2.24
			_boss_hover_lift_m = 0.0
		"urshifu":
			target_h = 2.82
			_boss_hover_lift_m = 0.0
		"okidogi", "munkidori", "fezandipiti":
			target_h = 2.66
			_boss_hover_lift_m = 0.0 if active_species_id != "fezandipiti" else 0.32
		"pecharunt":
			target_h = 2.28
			_boss_hover_lift_m = 0.38
		"walking_wake", "iron_leaves", "gouging_fire", "raging_bolt", "iron_boulder", "iron_crown":
			target_h = 2.84
			_boss_hover_lift_m = 0.0
		# Wave 5 — Final Completionist Wrap-Up
		"type_null", "silvally":
			target_h = 2.68
			_boss_hover_lift_m = 0.0
		"magearna":
			target_h = 2.28
			_boss_hover_lift_m = 0.14
		"meltan":
			target_h = 1.85
			_boss_hover_lift_m = 0.0
		"melmetal":
			target_h = 2.92
			_boss_hover_lift_m = 0.0
		"zarude":
			target_h = 2.66
			_boss_hover_lift_m = 0.0
		"phione", "cosmog", "cosmoem":
			target_h = 2.02
			_boss_hover_lift_m = 0.42
	if tex != null:
		var max_d := maxf(float(tex.get_width()), float(tex.get_height()))
		boss_sprite.pixel_size = clampf(target_h / maxf(1.0, max_d), 0.014, 0.075)
	_boss_base_offset_y = PixelArtEnforcer.anchor_sprite_3d_to_floor(boss_sprite) if PixelArtEnforcer != null else 0.0
	if _boss_hover_lift_m > 0.001 and boss_sprite.pixel_size > 0.0001:
		_boss_base_offset_y += _boss_hover_lift_m / boss_sprite.pixel_size
		boss_sprite.offset.y = _boss_base_offset_y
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
		elif kind == "spin_z":
			nd.rotation.z += delta * spd
		elif kind == "pulse_alpha" and nd is Sprite3D:
			var sp := nd as Sprite3D
			var base_a := float(entry.get("base_y", 0.32))
			var pulse := base_a * (0.82 + 0.18 * sin(_anim_t * spd + ph))
			if sp.material_override is StandardMaterial3D:
				(sp.material_override as StandardMaterial3D).albedo_color.a = pulse
			else:
				sp.modulate.a = pulse
		elif kind == "flicker" and nd is Sprite3D:
			var fsp := nd as Sprite3D
			var base_fa := float(entry.get("base_y", 0.85))
			var flick := base_fa * (0.55 + 0.45 * absf(sin(_anim_t * spd + ph)))
			if fsp.material_override is StandardMaterial3D:
				(fsp.material_override as StandardMaterial3D).albedo_color.a = flick
			else:
				fsp.modulate.a = flick
		else:
			nd.position.y = float(entry.get("base_y", 0.0)) + sin(_anim_t * spd + ph) * 0.14

	# Periodic crimson lightning flashes in Distortion World
	if is_instance_valid(_lightning_flash_light):
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(2.2, 4.4)
			_lightning_flash_light.light_energy = 5.4
		else:
			_lightning_flash_light.light_energy = lerpf(_lightning_flash_light.light_energy, 1.5, clampf(delta * 6.5, 0.0, 1.0))

	# Smooth hovering sine-wave / breathing bob via offset.y (never lifts ContactShadow off the altar stone!)
	if is_instance_valid(boss_root) and boss_root.visible and is_instance_valid(boss_sprite):
		var bob_amp := 0.10 if _boss_hover_lift_m > 0.1 else 0.05
		var bob_spd := 2.2 if active_species_id == "rayquaza" else 2.6
		var bob_px := (sin(_anim_t * bob_spd) * bob_amp) / maxf(0.001, boss_sprite.pixel_size)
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

	# --- BEAT 1: HIDE ALL OVERWORLD HUD LAYERS & FRAME BOSS FOCAL POINT (3/4 HIGH-ANGLE, ZERO DIALOGUE CLIPPING) ---
	_hide_all_overworld_hud_layers()
	var focal_cam_pos := Vector3(0.0, _boss_dais_y + 3.65, BOSS_DAIS_Z + 8.65)
	var focal_cam_rot := Vector3(-16.5, 0.0, 0.0)
	if is_instance_valid(camera):
		var target_fov := maxf(camera.fov - 6.0, 32.0)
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
		if is_boss_shiny and GameState.has_method("set_flag"):
			var lock_k := GameState._normalize_legendary_shiny_id(active_species_id)
			if not lock_k.is_empty():
				GameState.set_flag("shiny_locked_legendary_" + lock_k, true, false)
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
		if _boss_hover_lift_m > 0.001 and boss_sprite.pixel_size > 0.0001:
			_boss_base_offset_y += _boss_hover_lift_m / boss_sprite.pixel_size
			boss_sprite.offset.y = _boss_base_offset_y
		boss_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		if PixelArtEnforcer != null:
			PixelArtEnforcer.ground_sprite_3d(boss_sprite, 2.3)

	await _animate_boss_arrival(entrance_vfx_id, t_scale)

	# --- MEGALO TOWER SUMMIT: MANDATORY ULTRA NECROZMA BOSS (BEFORE DEFEAT) vs CATCHABLE BASE NECROZMA (AFTER DEFEAT) ---
	var is_ultra_boss_phase := _is_ultra_necrozma_boss_pending()
	if is_ultra_boss_phase:
		await _play_necrozma_ultra_burst_phase_transition(t_scale)

	if is_boss_shiny:
		_spawn_shiny_sparkle_ring(Vector3(0.0, _boss_dais_y + 1.45, BOSS_DAIS_Z + 0.35))
		MesozoicVFXManager.play_shiny_chime_sfx(0.0, self)
		if is_instance_valid(boss_accent_light):
			boss_accent_light.light_color = Color("#88F4FF") if (active_species_id == "necrozma" and _necrozma_ultra_burst_active) else Color("#FFE870")
			boss_accent_light.light_energy = 3.2 if (active_species_id == "necrozma" and _necrozma_ultra_burst_active) else 2.6
		_show_shiny_aura_banner("✦ A rare SHINY aura flares across the domain!", domain_name.to_upper())

	# --- BEAT 4: UNIFIED BRONZE-AND-NAVY HD-2D DIALOGUE BOX & BATTLEARENA LAUNCH ---
	var special_names: Dictionary = {
		"ho_oh": "HO-OH",
		"tapu_koko": "TAPU KOKO",
		"tapu_lele": "TAPU LELE",
		"tapu_bulu": "TAPU BULU",
		"tapu_fini": "TAPU FINI",
		"wo_chien": "WO-CHIEN",
		"chien_pao": "CHIEN-PAO",
		"ting_lu": "TING-LU",
		"chi_yu": "CHI-YU",
		"articuno_galar": "GALARIAN ARTICUNO",
		"zapdos_galar": "GALARIAN ZAPDOS",
		"moltres_galar": "GALARIAN MOLTRES",
		"walking_wake": "WALKING WAKE",
		"iron_leaves": "IRON LEAVES",
		"gouging_fire": "GOUGING FIRE",
		"raging_bolt": "RAGING BOLT",
		"iron_boulder": "IRON BOULDER",
		"iron_crown": "IRON CROWN",
		"type_null": "TYPE: NULL",
	}
	var disp_name := str(special_names.get(active_species_id, str(active_blueprint.get("display_name", active_species_id.capitalize())).to_upper()))
	var dlg_subtitle := domain_name.to_upper()
	var dlg_cry_text := cry_text
	if active_species_id == "necrozma" and _necrozma_ultra_burst_active:
		disp_name = "ULTRA NECROZMA"
		dlg_subtitle = "MEGALO TOWER SUMMIT — ULTRA BURST"
		dlg_cry_text = "GYYAAOOO!! Blinding light shatters the darkened sky as ULTRA NECROZMA awakens! Its blinding aura rejects every Capture Orb — defeat it!"
	elif active_species_id == "necrozma":
		disp_name = "NECROZMA"
		dlg_subtitle = "MEGALO TOWER SUMMIT — STABILIZED"
		dlg_cry_text = "GYYAAOOO!! Calmed by the tower's steady light, base NECROZMA awaits at the pedestal — ready for battle and capture!"
	await _show_cry_dialogue(disp_name, dlg_subtitle, dlg_cry_text, auto_advance, on_climax_capture.is_valid(), is_boss_shiny)
	if on_climax_capture.is_valid():
		await get_tree().process_frame
		await get_tree().process_frame
		await on_climax_capture.call()
	_close_cry_dialogue()
	_close_shiny_banner()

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
	var is_necrozma_ultra_boss := (active_species_id == "necrozma" and _necrozma_ultra_burst_active)
	last_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"is_static": true,
		"is_canon_domain_boss": true,
		"canon_domain_species": active_species_id,
		"species_id": active_species_id,
		"boss_form_id": "necrozma_ultra" if is_necrozma_ultra_boss else "",
		"is_ultra_necrozma_boss": is_necrozma_ultra_boss,
		"ultra_burst_boss": is_necrozma_ultra_boss,
		"aura_boost_all_stats": 1 if is_necrozma_ultra_boss else 0,
		"uncatchable": is_necrozma_ultra_boss,
		"allow_catch": not is_necrozma_ultra_boss,
		"flag_on_victory": "ultra_necrozma_defeated" if is_necrozma_ultra_boss else "",
		"level": 85 if is_necrozma_ultra_boss else boss_level,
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


func _play_necrozma_ultra_burst_phase_transition(t_scale: float = 1.0) -> void:
	## Megalo Tower Summit Phase 1 (Darkened Base Necrozma) -> Phase 2 (Blinding Ultra Burst!).
	## Fires a full-screen golden-white prismatic flash, shatters the darkened sky into radiant
	## golden-white volumetric light shafts, plays cry_800_ultra.ogg, and reveals Ultra Necrozma
	## hovering above the central crystal pedestal (with full Shiny sprite & aura support).
	var flash_layer := CanvasLayer.new()
	flash_layer.name = "MegaloUltraBurstFlashLayer"
	flash_layer.layer = 88
	var flash_rect := ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1.0, 0.98, 0.86, 0.0)
	flash_layer.add_child(flash_rect)
	add_child(flash_layer)

	# 1. Brief prismatic buildup & blinding flash ramp
	if AudioManager != null:
		AudioManager.play_combat_sfx("primal_awaken", 0.5)
	var tw_in := create_tween()
	tw_in.set_parallel(true)
	tw_in.tween_property(flash_rect, "color", Color(1.0, 0.99, 0.90, 0.96), 0.24 * t_scale).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	if is_instance_valid(camera):
		tw_in.tween_property(camera, "fov", maxf(camera.fov - 2.6, 30.0), 0.24 * t_scale).set_trans(Tween.TRANS_SINE)
	await tw_in.finished

	# 2. At peak blinding flash: shatter darkened lighting -> radiant golden-white Ultra Megalopolis!
	_necrozma_ultra_burst_active = true
	if is_instance_valid(world_env) and world_env.environment != null:
		var env := world_env.environment
		env.ambient_light_color = Color("#FFF4D4")
		env.ambient_light_energy = 1.08
		env.glow_intensity = 0.54
		env.glow_bloom = 0.14
	if is_instance_valid(sun_light):
		sun_light.light_color = Color("#FFF0B8")
		sun_light.light_energy = 1.88
	if is_instance_valid(boss_accent_light):
		boss_accent_light.light_color = Color("#88F4FF") if is_boss_shiny else Color("#FFE868")
		boss_accent_light.light_energy = 3.4
	if is_instance_valid(_backdrop_mesh) and _backdrop_mesh.material_override is StandardMaterial3D:
		(_backdrop_mesh.material_override as StandardMaterial3D).albedo_color = Color(1.10, 1.07, 0.96)

	# Blaze every volumetric prism shaft overhead!
	for b_idx in range(_necrozma_prism_beams.size()):
		var bm := _necrozma_prism_beams[b_idx]
		if is_instance_valid(bm):
			bm.modulate = Color(1.0, 0.98, 0.84, 0.72) if not is_boss_shiny else Color(0.86, 0.98, 1.0, 0.72)
	for entry in _animated_props:
		if bool(entry.get("is_necrozma_beam", false)):
			entry["base_y"] = 0.68

	# Swap Base Necrozma -> Ultra Necrozma hovering majestically above the central crystal pedestal!
	if is_instance_valid(boss_sprite):
		var u_res := _load_boss_texture("necrozma_ultra", is_boss_shiny)
		var u_tex := u_res["texture"] as Texture2D
		if u_tex == null:
			var fallback_p := "res://assets/sprites/battlers/shiny/necrozma_ultra.png" if is_boss_shiny else "res://assets/sprites/battlers/necrozma_ultra.png"
			var abs_p := ProjectSettings.globalize_path(fallback_p)
			if FileAccess.file_exists(abs_p):
				var img := Image.new()
				if img.load(abs_p) == OK:
					u_tex = ImageTexture.create_from_image(img)
		if u_tex != null:
			boss_sprite.texture = u_tex
			var max_d := maxf(float(u_tex.get_width()), float(u_tex.get_height()))
			boss_sprite.pixel_size = clampf(2.74 / maxf(1.0, max_d), 0.014, 0.075)
		boss_sprite.material_override = null
		boss_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		boss_sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		_boss_hover_lift_m = 0.22
		_boss_base_offset_y = PixelArtEnforcer.anchor_sprite_3d_to_floor(boss_sprite) if PixelArtEnforcer != null else 0.0
		if boss_sprite.pixel_size > 0.0001:
			_boss_base_offset_y += _boss_hover_lift_m / boss_sprite.pixel_size
			boss_sprite.offset.y = _boss_base_offset_y
		if PixelArtEnforcer != null:
			PixelArtEnforcer.ground_sprite_3d(boss_sprite, 2.5)

	# Play official Ultra Necrozma cry (cry_800_ultra.ogg)!
	if AudioManager != null:
		AudioManager.play_cry("necrozma_ultra", 1.0)
	_camera_pixel_shake(0.36 * t_scale, 0.16)

	# 3. Fade flash smoothly out & free overlay cleanly (zero node leaks)
	var tw_out := create_tween()
	tw_out.tween_property(flash_rect, "color", Color(1.0, 0.94, 0.62, 0.45), 0.14 * t_scale).set_trans(Tween.TRANS_SINE)
	tw_out.tween_property(flash_rect, "color", Color(1.0, 0.96, 0.72, 0.0), 0.42 * t_scale).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw_out.finished
	if is_instance_valid(flash_layer):
		flash_layer.queue_free()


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


const CLASSIC_DOMAIN_BGM_ALIASES: Dictionary = {
	"ho_oh_domain": "pif_tintower",
	"johto_beasts_domain": "pif_tintower",
	"lunar_duo_domain": "pif_lavender_town_pokemon_tower_remix",
	"marshadow_domain": "pif_lavender_town_pokemon_tower_remix",
}

const CLASSIC_BATTLE_BGM_ALIASES: Dictionary = {
	# Gen 1 Kanto Birds / Mewtwo / Mew
	"kanto_birds_battle": "pif_legendary_birds",
	"mewtwo_battle": "pif_legendary_birds",
	"mew_battle": "pif_legendary_birds",
	"crystal_anomaly_battle": "pif_legendary_birds",
	# Gen 2 Johto Towers & Beasts
	"ho_oh_battle": "johto_legend_battle",
	"lugia_battle": "johto_legend_battle",
	"johto_beasts_battle": "johto_legend_battle",
	"celebi_battle": "johto_legend_battle",
	"shadow_anomaly_battle": "johto_legend_battle",
	# Gen 3 Hoenn Weather Trio, Regis & Myths
	"regi_trio_battle": "pif_regibattle",
	"weather_trio_battle": "pif_ancientbattle",
	"rayquaza_battle": "pif_ancientbattle",
	"eon_duo_battle": "pif_ancientbattle",
	"deoxys_battle": "pif_ancientbattle",
	"jirachi_battle": "pif_ancientbattle",
	# Gen 4 Sinnoh Creation / Lake / Lunar / Arceus
	"dialga_palkia_battle": "pif_dpp_legend",
	"giratina_battle": "pif_dpp_legend",
	"lake_trio_battle": "pif_dpp_legend",
	"arceus_battle": "pif_dpp_legend",
	"sinnoh_legendary_battle": "pif_dpp_legend",
	"lunar_duo_battle": "pif_dpp_legend",
	"shaymin_battle": "pif_dpp_legend",
	"primal_dialga_battle": "pif_dpp_legend",
	# Gen 5-9 Climax & Spectral Legends
	"kyurem_battle": "pif_bw2_ghetsis_battle",
	"tao_trio_battle": "pif_bw2_ghetsis_battle",
	"genesect_battle": "pif_bw2_ghetsis_battle",
	"necrozma_battle": "pif_bw2_ghetsis_battle",
	"eternatus_battle": "pif_bw2_ghetsis_battle",
	"marshadow_battle": "pif_lavender_town_pokemon_tower_remix",
}


func _resolve_battle_bgm_payload(habitat_id: String, vfx_id: String) -> Dictionary:
	var req_battle := str(audio_config.get("battle_bgm", "legendary_battle_default")).strip_edges().to_lower()
	var fallback_cue := _resolve_fallback_battle_bgm(habitat_id, vfx_id)
	var custom_path := _find_custom_audio_file(req_battle, [
		"res://assets/audio/legendaries",
		"res://assets/audio/bgm",
	])
	if not custom_path.is_empty():
		return { "cue": req_battle, "path": custom_path }
	# Resolve bundled classic Pokemon BGM tracks (Kanto Birds, Regis, Sinnoh Legends, Weather Trio, Johto, BW2 Boss)
	var classic_stem := str(CLASSIC_BATTLE_BGM_ALIASES.get(req_battle, "")).strip_edges().to_lower()
	if classic_stem.is_empty():
		match active_species_id:
			"groudon", "kyogre", "rayquaza", "latias", "latios", "deoxys", "jirachi":
				classic_stem = "pif_ancientbattle"
			"regirock", "regice", "registeel", "regigigas", "regieleki", "regidrago", "regipyre", "regitide", "regiflora", "regibrawl", "regivenom", "regiterra", "regigale", "regipsyche", "regichitin", "regiwraith", "regiumbra", "regifae":
				classic_stem = "pif_regibattle"
			"articuno", "zapdos", "moltres", "articuno_galar", "zapdos_galar", "moltres_galar", "mewtwo", "mew":
				classic_stem = "pif_legendary_birds"
			"dialga", "palkia", "giratina", "arceus", "uxie", "mesprit", "azelf", "heatran", "cresselia", "darkrai":
				classic_stem = "pif_dpp_legend"
			"ho_oh", "lugia", "raikou", "entei", "suicune", "celebi":
				classic_stem = "johto_legend_battle"
	if not classic_stem.is_empty():
		var classic_path := _find_custom_audio_file(classic_stem, [
			"res://assets/audio/bgm",
			"res://assets/audio/legendaries",
		])
		if not classic_path.is_empty():
			return { "cue": classic_stem, "path": classic_path }
	if AudioManager != null and AudioManager.has_method("_has_registered_bgm_cue") and AudioManager._has_registered_bgm_cue(req_battle):
		return { "cue": req_battle, "path": "" }
	return { "cue": fallback_cue, "path": "" }


func _play_domain_audio() -> void:
	if AudioManager == null:
		return
	var hab := str(active_blueprint.get("battle_habitat", active_blueprint.get("arena_theme", "worldhearth_observatory")))
	var fb := _resolve_fallback_domain_bgm(hab, entrance_vfx_id)
	var req_domain := str(audio_config.get("domain_bgm", "legendary_domain_default")).strip_edges().to_lower()
	var domain_bgm: AudioStream = OfficialAudioLoaderScript.load_stream("bgm", req_domain, true)
	if domain_bgm == null:
		domain_bgm = OfficialAudioLoaderScript.load_stream("legendaries", req_domain, true)
	var resolved_key := req_domain
	if domain_bgm == null and CLASSIC_DOMAIN_BGM_ALIASES.has(req_domain):
		var alias_dom := str(CLASSIC_DOMAIN_BGM_ALIASES[req_domain])
		domain_bgm = OfficialAudioLoaderScript.load_stream("bgm", alias_dom, true)
		if domain_bgm != null:
			resolved_key = alias_dom
	if domain_bgm != null and AudioManager.has_method("play_bgm"):
		resolved_domain_bgm = resolved_key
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

	# 2. Play official Pokémon cry via AudioManager.play_cry(dex_id) (checks user://custom_sfx/ ->
	#    res://assets/audio/cries/cry_<dex_id>.ogg [loop=false] -> <species_id>.ogg -> async Showdown fallback)
	var cry_name := str(audio_config.get("cry_file", "")).strip_edges()
	if cry_name.is_empty():
		cry_name = active_species_id
	var form_cry_stem := ""
	if AudioManager.has_method("get_form_cry_stem"):
		form_cry_stem = str(AudioManager.call("get_form_cry_stem", cry_name))
	var cry_arg: Variant = form_cry_stem if not form_cry_stem.is_empty() else (boss_dex_id if boss_dex_id > 0 else cry_name)
	last_played_cry_dex_id = boss_dex_id
	AudioManager.play_cry(cry_arg, 1.0)
	var cry_info: Dictionary = AudioManager.last_cry_info if ("last_cry_info" in AudioManager) else {}
	if bool(cry_info.get("external", false)):
		last_played_cry_source = ("%s.ogg" % form_cry_stem) if not form_cry_stem.is_empty() else ("cry_%d.ogg" % boss_dex_id if boss_dex_id > 0 else cry_name)
	else:
		last_played_cry_source = "fallback"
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
	var tex_gold := _load_domain_tex("vfx_shiny_star_gold.png")
	var tex_cyan := _load_domain_tex("vfx_shiny_star_cyan.png")
	for i in range(12):
		var ang := (float(i) / 12.0) * TAU
		var sp := Sprite3D.new()
		sp.name = "ShinyStarSpark_%d" % i
		sp.set_meta("no_contact_shadow", true)
		var use_gold := (i % 2 == 0)
		var star_tex := tex_gold if use_gold else tex_cyan
		sp.texture = star_tex if star_tex != null else _get_spark_tex()
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.pixel_size = (0.026 if use_gold else 0.020) if star_tex != null else (0.072 if use_gold else 0.052)
		sp.modulate = Color.WHITE if star_tex != null else (Color("#FFE658") if use_gold else Color("#78F2FF"))
		sp.position = center + Vector3(cos(ang) * 1.48, sin(ang) * 1.05, 0.25)
		vfx_root.add_child(sp)
		_animated_props.append({ "node": sp, "kind": "float", "base_y": sp.position.y, "phase": float(i) * 0.55, "speed": 3.4 })


func _show_shiny_aura_banner(title_text: String, sub_text: String) -> void:
	_close_shiny_banner()
	_shiny_banner_layer = CanvasLayer.new()
	_shiny_banner_layer.name = "CanonDomainShinyBanner"
	_shiny_banner_layer.layer = 86
	add_child(_shiny_banner_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shiny_banner_layer.add_child(root)

	var panel := PanelContainer.new()
	panel.position = Vector2(56.0, 6.0)
	panel.custom_minimum_size = Vector2(272.0, 28.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override(
		"panel",
		HD2DDialogueBoxScript._make_9patch(
			HD2DDialogueBoxScript.NAMEPLATE_TEX_PATH,
			7, 12, 12, 4, 4, Color("#101828"), Color("#FFE278")
		)
	)
	root.add_child(panel)

	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	panel.add_child(vb)

	var t_lbl := Label.new()
	t_lbl.text = title_text
	t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	t_lbl.add_theme_font_size_override("font_size", 6)
	t_lbl.add_theme_color_override("font_color", Color("#FFE870"))
	t_lbl.add_theme_color_override("font_shadow_color", Color("#070B14"))
	t_lbl.add_theme_constant_override("shadow_offset_x", 1)
	t_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(t_lbl)

	var s_lbl := Label.new()
	s_lbl.text = sub_text
	s_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s_lbl.add_theme_font_override("font", MesozoicUIStyle.get_pixel_font())
	s_lbl.add_theme_font_size_override("font_size", 5)
	s_lbl.add_theme_color_override("font_color", Color("#98F0FF"))
	s_lbl.add_theme_color_override("font_shadow_color", Color("#070B14"))
	s_lbl.add_theme_constant_override("shadow_offset_x", 1)
	s_lbl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(s_lbl)


func _close_shiny_banner() -> void:
	if is_instance_valid(_shiny_banner_layer):
		_shiny_banner_layer.queue_free()
		_shiny_banner_layer = null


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
	t_lbl.add_theme_font_size_override("font_size", 6 if domain_name.length() > 26 else 8)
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


func _show_cry_dialogue(speaker: String, subtitle: String, text: String, auto_advance_sec: float = -1.0, instant_hold: bool = false, is_shiny: bool = false) -> void:
	_close_cry_dialogue()
	_hd2d_dialogue_box = HD2DDialogueBoxScript.instantiate_in(self)
	_hd2d_dialogue_box.layer = 84
	_dialogue_layer = _hd2d_dialogue_box

	var sub_col := _pal_color("accent_glow", Color("#7AEFFF")).lightened(0.32)
	match active_species_id:
		"rayquaza":
			sub_col = Color("#8CEEFF")
		"giratina":
			sub_col = Color("#FF8CA4")
		"arceus":
			sub_col = Color("#92EEFF")
		"mewtwo":
			sub_col = Color("#E8A4FF")
		"groudon", "moltres":
			sub_col = Color("#FFB068")
		"kyogre", "lugia", "articuno", "kyurem", "regice":
			sub_col = Color("#8CE8FF")
		"dialga":
			sub_col = Color("#7CE0FF")
		"palkia":
			sub_col = Color("#F49CFF")
		"ho_oh", "zapdos", "reshiram":
			sub_col = Color("#FFE688")
		"zekrom", "rotom":
			sub_col = Color("#78E8FF")
		"deoxys":
			sub_col = Color("#FF829E")
		"darkrai":
			sub_col = Color("#B8A4FF")
		"suicune", "latios", "azelf", "cobalion":
			sub_col = Color("#7EE6FF")
		"celebi", "virizion":
			sub_col = Color("#98FF8C")
		"latias", "mesprit", "shaymin":
			sub_col = Color("#FFA4CE")
		"heatran", "volcarona", "terrakion":
			sub_col = Color("#FFB268")
		"uxie", "landorus", "victini":
			sub_col = Color("#FFE678")
		"cresselia":
			sub_col = Color("#E8D4FF")
		"xerneas", "tapu_fini", "zacian", "glastrier", "miraidon", "chien_pao", "terapagos":
			sub_col = Color("#7EEBFF")
		"yveltal", "eternatus", "regidrago", "zamazenta", "koraidon":
			sub_col = Color("#FF7A96")
		"zygarde", "calyrex", "wo_chien", "ogerpon":
			sub_col = Color("#86FF9E")
		"diancie", "tapu_lele", "enamorus":
			sub_col = Color("#FFA4DC")
		"solgaleo", "necrozma", "tapu_koko", "regieleki":
			sub_col = Color("#FFE876")
		"lunala", "spectrier":
			sub_col = Color("#C4A0FF")
		"tapu_bulu", "ting_lu", "chi_yu":
			sub_col = Color("#FFB868")

	_dlg_open = true
	_dlg_confirmed = false
	_hd2d_dialogue_box.open_legendary_dialogue(
		speaker,
		subtitle,
		text,
		sub_col,
		is_shiny,
		func() -> void:
			_dlg_confirmed = true,
		false
	)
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
	if is_instance_valid(_hd2d_dialogue_box):
		_hd2d_dialogue_box.close_dialogue(false)
		_hd2d_dialogue_box.queue_free()
		_hd2d_dialogue_box = null
	if is_instance_valid(_dialogue_layer):
		_dialogue_layer.queue_free()
		_dialogue_layer = null
