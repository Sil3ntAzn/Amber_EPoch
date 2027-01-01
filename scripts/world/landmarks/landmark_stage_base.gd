class_name LandmarkStageBase
extends Node3D

## Shared True HD-2D 3D Base Stage for Main-Story Set-Piece Landmarks & Side-Mission POIs
## (res://scripts/world/landmarks/landmark_stage_base.gd).
##
## Guarantees global standards across all 14 landmark & POI scenes:
##  - Strict TEXTURE_FILTER_NEAREST on all 3D pixel textures & 2D sprites/UI
##  - ZERO Depth-of-Field blur (CameraAttributesPractical explicitly locked to 0.0)
##  - ACES tonemapped directional + warm/cool OmniLight3D diorama lighting
##  - Unified Carved Aged-Bronze & Dark-Basalt 9-slice StyleBoxTexture HUD/Dialogue/Modals
##    (res://assets/ui/paleo_tech/ — ZERO StyleBoxFlat!)
##  - Direct LegendaryEncounterDirector & BattleArena transition hooks

signal landmark_battle_requested(battle_context: Dictionary)
signal landmark_dialogue_closed
signal landmark_legendary_triggered(species_id: String, is_shiny: bool)
signal raid_grunt_battle_started(grunt_id: String, battle_context: Dictionary)

const DirectorScript = preload("res://scripts/world/legendary_encounter_director.gd")
const EncounterDataScript = preload("res://scripts/world/legendary_encounter_data.gd")
const TM_CAPSULE_SCENE_PATH: String = "res://scenes/world/mechanics/TMCapsule.tscn"
const RELIC_CHEST_SCENE_PATH: String = "res://scenes/world/mechanics/RelicChest.tscn"
const PIXEL_3D_OUTLINE_SHADER_PATH: String = "res://shaders/hd2d_pixel_3d_outline.gdshader"
const PIXEL_3D_VIEWPORT_SIZE: Vector2i = Vector2i(480, 300)

@export var landmark_id: String = "landmark_base"
@export var landmark_title: String = "KINDLE ISLES LANDMARK"
@export var landmark_subtitle: String = "TRIASSIC ERA"
@export var perform_scene_change: bool = false

var world_subviewport: SubViewport = null
var world_env: WorldEnvironment = null
var sun_light: DirectionalLight3D = null
var camera: Camera3D = null
var stage_root: Node3D = null
var player_sprite: Sprite3D = null
var follower_sprite: Sprite3D = null
var tm_capsule: TMCapsule = null
var relic_chest: RelicChest = null

var _viewport_layer: CanvasLayer = null
var _viewport_display: TextureRect = null
var _outline_quad: MeshInstance3D = null
var _hud_layer: CanvasLayer = null
var _dialogue_layer: CanvasLayer = null
var _dialogue_opened_msec: int = 0
var _action_hint_panel: PanelContainer = null
var _modal_layer: CanvasLayer = null
var _mat_cache: Dictionary = {}
var _last_battle_context: Dictionary = {}
var _anim_t: float = 0.0
var _floating_nodes: Array[Dictionary] = []
var _raid_grunt_entries: Array[Dictionary] = []
var input_locked: bool = false

static var _grunt_alert_badge_tex: ImageTexture = null


func set_input_locked(locked: bool) -> void:
	input_locked = locked


func is_input_locked() -> bool:
	return input_locked


func _ready() -> void:
	# Preserve any pre-authored 3D props inside the .tscn (e.g. MeteoritePedestal) so they
	# migrate cleanly into the low-res pixel-art 3D SubViewport!
	var pre_authored_3d: Array[Node3D] = []
	for ch in get_children():
		if ch is Node3D:
			pre_authored_3d.append(ch as Node3D)

	_setup_pixel_3d_viewport()
	stage_root = Node3D.new()
	stage_root.name = "LandmarkDioramaRoot"
	world_subviewport.add_child(stage_root)
	for prop_3d in pre_authored_3d:
		if is_instance_valid(prop_3d):
			prop_3d.reparent(stage_root, false)

	_setup_camera_and_environment()
	PixelArtEnforcer.attach_landscape_pass(self, 0.65)
	_build_landmark_geometry()
	_build_location_header_hud()
	enforce_zero_dof()
	# Mark this Landmark / POI discovered on the World Map the moment the player enters it
	var clean_lid := landmark_id.strip_edges().to_lower()
	if GameState != null and not clean_lid.is_empty() and clean_lid != "landmark_base":
		GameState.mark_zone_visited(clean_lid, false, false)
		GameState.set_flag("map_discovered_%s" % clean_lid, true, false)


func _get_pixel_viewport_size() -> Vector2i:
	return PIXEL_3D_VIEWPORT_SIZE


func _use_pixel_3d_outline() -> bool:
	return true


func _setup_pixel_3d_viewport() -> void:
	## Renders the 3D world layer with crisp nearest-neighbor scaling behind all 2D carved-bronze UI!
	world_subviewport = SubViewport.new()
	world_subviewport.name = "Pixel3DSubViewport"
	world_subviewport.size = _get_pixel_viewport_size()
	world_subviewport.own_world_3d = true
	world_subviewport.msaa_3d = Viewport.MSAA_DISABLED
	world_subviewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	world_subviewport.scaling_3d_scale = 1.0
	world_subviewport.positional_shadow_atlas_size = 1024
	world_subviewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	world_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(world_subviewport)

	_viewport_layer = CanvasLayer.new()
	_viewport_layer.name = "Pixel3DViewportLayer"
	_viewport_layer.layer = -10
	add_child(_viewport_layer)

	_viewport_display = TextureRect.new()
	_viewport_display.name = "Pixel3DViewportDisplay"
	_viewport_display.texture = world_subviewport.get_texture()
	_viewport_display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_viewport_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_viewport_display.stretch_mode = TextureRect.STRETCH_SCALE
	_viewport_display.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport_layer.add_child(_viewport_display)


func _exit_tree() -> void:
	close_dialogue()
	close_modal()
	if is_instance_valid(_hud_layer):
		_hud_layer.queue_free()
		_hud_layer = null
	if is_instance_valid(_viewport_layer):
		_viewport_layer.queue_free()
		_viewport_layer = null


func _process(delta: float) -> void:
	_anim_t += delta
	for entry in _floating_nodes:
		var nd: Node3D = entry.get("node") as Node3D
		if is_instance_valid(nd):
			var amp: float = float(entry.get("amp", 0.08))
			var spd: float = float(entry.get("speed", 2.6))
			var ph: float = float(entry.get("phase", 0.0))
			if nd is Sprite3D and entry.has("base_offset_y"):
				# Animate Sprite3D.offset.y (not position.y) so ContactShadow stays planted on the floor!
				var sp3 := nd as Sprite3D
				var base_off_y: float = float(entry.get("base_offset_y", 0.0))
				sp3.offset.y = base_off_y + (sin(_anim_t * spd + ph) * amp) / maxf(0.001, sp3.pixel_size)
			else:
				var base_y: float = float(entry.get("base_y", 0.0))
				nd.position.y = base_y + sin(_anim_t * spd + ph) * amp
	_on_landmark_process(delta)
	for rg in _raid_grunt_entries:
		var sp := rg.get("sprite") as Sprite3D
		var badge := rg.get("badge") as Sprite3D
		if is_instance_valid(badge):
			var gid := str(rg.get("grunt_id", ""))
			var defeated := SyndicateStoryDirector != null and SyndicateStoryDirector.is_raid_grunt_defeated(gid)
			var show_b := is_instance_valid(sp) and sp.visible and sp.is_visible_in_tree() and not defeated
			badge.visible = show_b
			if show_b:
				badge.position = Vector3(sp.position.x, sp.position.y + 1.68 + sin(_anim_t * 5.4 + sp.position.x) * 0.05, sp.position.z + 0.06)


func _on_landmark_process(_delta: float) -> void:
	pass


func _build_landmark_geometry() -> void:
	pass


func _get_default_camera_pose() -> Dictionary:
	return {
		"pos": Vector3(0.0, 6.8, 10.6),
		"rot": Vector3(-28.0, 0.0, 0.0),
		"fov": 34.0,
	}


func _get_default_env_colors() -> Dictionary:
	return {
		"bg": Color("#14121B"),
		"ambient": Color("#564A62"),
		"ambient_energy": 0.85,
		"sun_color": Color("#FFE0B0"),
		"sun_energy": 1.35,
		"sun_rot": Vector3(-42.0, -28.0, 0.0),
		"fog_enabled": true,
		"fog_color": Color("#1A1724"),
		"fog_density": 0.014,
		"glow_intensity": 0.55,
	}


func _setup_camera_and_environment() -> void:
	var ec := _get_default_env_colors()
	world_env = WorldEnvironment.new()
	world_env.name = "LandmarkWorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = ec["bg"] as Color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ec["ambient"] as Color
	env.ambient_light_energy = float(ec.get("ambient_energy", 0.85))
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.04
	env.glow_enabled = true
	env.glow_intensity = minf(float(ec.get("glow_intensity", 0.55)), 0.42)
	env.glow_bloom = 0.06
	env.fog_enabled = bool(ec.get("fog_enabled", true))
	env.fog_light_color = ec["fog_color"] as Color
	env.fog_density = float(ec.get("fog_density", 0.014))
	world_env.environment = env

	var cap := CameraAttributesPractical.new()
	cap.dof_blur_far_enabled = false
	cap.dof_blur_near_enabled = false
	cap.dof_blur_amount = 0.0
	world_env.camera_attributes = cap
	world_subviewport.add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "LandmarkDirectionalSun"
	sun_light.light_color = ec["sun_color"] as Color
	sun_light.light_energy = float(ec.get("sun_energy", 1.35))
	sun_light.rotation_degrees = ec["sun_rot"] as Vector3
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 0.0 # Crisp hard pixel-art shadows!
	sun_light.shadow_bias = 0.04
	world_subviewport.add_child(sun_light)

	var cp := _get_default_camera_pose()
	camera = Camera3D.new()
	camera.name = "LandmarkHD2DCamera"
	camera.position = cp["pos"] as Vector3
	camera.rotation_degrees = cp["rot"] as Vector3
	camera.fov = float(cp.get("fov", 34.0))
	camera.current = true
	var ccap := CameraAttributesPractical.new()
	ccap.dof_blur_far_enabled = false
	ccap.dof_blur_near_enabled = false
	ccap.dof_blur_amount = 0.0
	camera.attributes = ccap
	world_subviewport.add_child(camera)
	if _use_pixel_3d_outline():
		_attach_pixel_outline_pass()


func _attach_pixel_outline_pass() -> void:
	## Subtle 1px dark-ink depth/normal silhouette outline pass on 3D props inside the pixel SubViewport.
	if not is_instance_valid(camera) or not ResourceLoader.exists(PIXEL_3D_OUTLINE_SHADER_PATH):
		return
	# Renderer shader defines were added in Godot 4.4. On 4.3 the normal-buffer
	# pass is safe only with Forward+ and an active rendering device.
	if int(Engine.get_version_info().get("hex", 0)) < 0x040400:
		if RenderingServer.get_rendering_device() == null:
			return
		var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "forward_plus"))
		var args := OS.get_cmdline_args()
		var override_index := args.find("--rendering-method")
		if override_index >= 0 and override_index + 1 < args.size():
			renderer = args[override_index + 1]
		if renderer != "forward_plus":
			return
	var sh := ResourceLoader.load(PIXEL_3D_OUTLINE_SHADER_PATH) as Shader
	if sh == null:
		return
	var smat := ShaderMaterial.new()
	smat.shader = sh
	smat.render_priority = -100
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	_outline_quad = MeshInstance3D.new()
	_outline_quad.name = "Pixel3DOutlinePass"
	_outline_quad.mesh = qm
	_outline_quad.material_override = smat
	_outline_quad.extra_cull_margin = 16384.0
	_outline_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(_outline_quad)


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


# ==============================================================================
# 3D PIXEL-ART PRIMITIVES & ACTOR SPAWNERS (TEXTURE_FILTER_NEAREST)
# ==============================================================================

func make_px_mat(
	tex_path: String,
	tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	_rough: float = 1.0,
	emissive: Color = Color(0, 0, 0, 0),
	emissive_e: float = 0.0,
	metallic_v: float = 0.0
) -> StandardMaterial3D:
	var is_brushed_metal := metallic_v > 0.25
	var key := "%s|%s|%s|%d|%s|%.2f" % [tex_path, tint.to_html(), str(uv_scale), 1 if is_brushed_metal else 0, emissive.to_html(), emissive_e]
	if _mat_cache.has(key):
		return _mat_cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	if not tex_path.is_empty() and ResourceLoader.exists(tex_path):
		mat.albedo_texture = ResourceLoader.load(tex_path) as Texture2D
	elif emissive_e <= 0.001:
		# Never allow flat untextured 3D primitives: default to crisp 32x32 procedural pixel art!
		var fallback_preset := "bronze_riveted_band" if is_brushed_metal else "slate_cracked_tiles"
		mat.albedo_texture = Pixel3DMaterials.get_surface_texture(fallback_preset)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = tint
	mat.uv1_scale = uv_scale
	# Stepped cel-shaded lighting (kills smooth plastic specular gradients!)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_TOON
	if is_brushed_metal:
		mat.roughness = 0.66
		mat.metallic = 0.22
	else:
		mat.roughness = 1.0
		mat.metallic = 0.0
	if emissive_e > 0.001:
		mat.emission_enabled = true
		mat.emission = emissive
		mat.emission_energy_multiplier = emissive_e
	_mat_cache[key] = mat
	return mat


func make_pixel_preset_mat(
	preset_id: String,
	tint: Color = Color.WHITE,
	uv_scale: Vector3 = Vector3.ONE,
	is_brushed_metal: bool = false,
	emissive: Color = Color(0, 0, 0, 0),
	emissive_e: float = 0.0,
	triplanar: bool = false
) -> StandardMaterial3D:
	return Pixel3DMaterials.get_material(preset_id, tint, uv_scale, is_brushed_metal, emissive, emissive_e, triplanar)


func add_pixel_prop_sprite(
	parent: Node3D,
	tex: Texture2D,
	pos: Vector3,
	height_m: float = 0.72,
	bob_amp: float = 0.0,
	render_prio: int = 0
) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	sp.render_priority = render_prio
	var px_h := maxf(1.0, float(tex.get_height())) if tex != null else 16.0
	sp.pixel_size = height_m / px_h
	var base_off_y := PixelArtEnforcer.anchor_sprite_3d_to_floor(sp) if PixelArtEnforcer != null else (px_h * 0.5)
	sp.position = pos
	parent.add_child(sp)
	if bob_amp > 0.001:
		_floating_nodes.append({ "node": sp, "base_offset_y": base_off_y, "base_y": pos.y, "amp": bob_amp, "speed": 6.4, "phase": pos.x * 1.3 + pos.z })
	return sp


func add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true) -> MeshInstance3D:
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


func add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, segs: int, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_sh: bool = true) -> MeshInstance3D:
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


func add_plane(parent: Node3D, sz: Vector2, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = sz
	mi.mesh = pm
	mi.position = pos
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func add_omni(parent: Node3D, pos: Vector3, col: Color, energy: float = 1.8, range_m: float = 7.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = range_m
	parent.add_child(l)
	return l


func add_brazier(parent: Node3D, pos: Vector3, flame_col: Color = Color("#FF8822"), height_m: float = 1.4) -> Node3D:
	var b := Node3D.new()
	b.position = pos
	parent.add_child(b)
	var bronze := make_pixel_preset_mat("bronze_riveted_band", Color("#D8B480"), Vector3(2.0, 1.0, 1.0), true)
	var basalt := make_pixel_preset_mat("hearth_stone_masonry", Color("#6A6D7A"), Vector3(1.5, 1.6, 1.0))
	add_box(b, Vector3(0.76, 0.18, 0.76), Vector3(0.0, 0.09, 0.0), bronze)
	add_cyl(b, 0.32, 0.42, height_m, 8, Vector3(0.0, height_m * 0.5, 0.0), basalt)
	add_cyl(b, 0.54, 0.36, 0.34, 8, Vector3(0.0, height_m + 0.14, 0.0), bronze)
	# Crisp pixel-art flame Sprite3D (replaces smooth 6-sided flame cone!)
	var flame_tex := Pixel3DMaterials.get_pixel_flame_tex(flame_col)
	var flame_sp := add_pixel_prop_sprite(b, flame_tex, Vector3(0.0, height_m + 0.24, 0.0), 0.86, 0.035)
	flame_sp.set_meta("no_contact_shadow", true)
	add_omni(b, Vector3(0.0, height_m + 0.85, 0.0), flame_col, 2.0, 7.8)
	return b


func spawn_character_3d(role_id: String, pos: Vector3, facing_row: int = 0, height_m: float = 1.48) -> Sprite3D:
	## Spawns a crisp TEXTURE_FILTER_NEAREST 4x4 character sheet Sprite3D with ground contact shadow!
	var sp := Sprite3D.new()
	sp.name = "Char3D_" + role_id
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	var path := BW2CharacterSprite.resolve_sheet_path(role_id)
	if not path.is_empty() and ResourceLoader.exists(path):
		var sheet := ResourceLoader.load(path) as Texture2D
		if sheet != null:
			sp.texture = sheet
			sp.hframes = 4
			sp.vframes = 4
			sp.frame_coords = Vector2i(0, clampi(facing_row, 0, 3))
			var cell_h := maxf(1.0, float(sheet.get_height()) / 4.0)
			sp.pixel_size = height_m / cell_h
	if PixelArtEnforcer != null:
		PixelArtEnforcer.anchor_sprite_3d_to_floor(sp)
	sp.position = pos
	sp.set_meta("has_contact_shadow", true)
	stage_root.add_child(sp)
	_attach_contact_shadow(pos, 0.46, sp)
	return sp


func spawn_creature_3d(species_id: String, pos: Vector3, height_m: float = 1.85, is_shiny: bool = false, flip_h: bool = false, bob_amp: float = 0.05) -> Sprite3D:
	## Spawns a crisp TEXTURE_FILTER_NEAREST creature Sprite3D (with dedicated Shiny PNG or Shader fallback)!
	PortedDexLoader.ensure_loaded()
	var sp_key := species_id.strip_edges().to_lower()
	var tex: Texture2D = null
	var use_shiny_shader := false
	if is_shiny:
		tex = ShinyVisuals.load_dedicated_shiny_texture(sp_key)
		if tex == null:
			use_shiny_shader = true
	if tex == null:
		tex = FusionSpriteBuilder._resolve_base_texture(sp_key)
	if tex == null:
		tex = PortedDexLoader.get_base_sprite(sp_key)
	if tex == null:
		tex = BW2SpriteAtlas.get_species_texture(sp_key)
	var sp := Sprite3D.new()
	sp.name = "Creature3D_" + sp_key
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	sp.flip_h = flip_h
	if tex != null:
		var max_d := maxf(float(tex.get_width()), float(tex.get_height()))
		sp.pixel_size = clampf(height_m / maxf(1.0, max_d), 0.012, 0.065)
	var base_off_y := PixelArtEnforcer.anchor_sprite_3d_to_floor(sp) if PixelArtEnforcer != null else 0.0
	sp.position = pos
	sp.set_meta("has_contact_shadow", true)
	if is_shiny and use_shiny_shader and tex != null:
		sp.material_override = ShinyVisuals.make_shiny_material_3d(sp_key, tex, flip_h)
	stage_root.add_child(sp)
	_attach_contact_shadow(pos, clampf(height_m * 0.40, 0.40, 1.45))
	if bob_amp > 0.001:
		_floating_nodes.append({ "node": sp, "base_offset_y": base_off_y, "base_y": pos.y, "amp": bob_amp, "speed": 2.8, "phase": float(hash(sp_key) % 7) })
	return sp


func spawn_player_at(pos: Vector3, facing_row: int = 3) -> Sprite3D:
	var role_id := OverworldPlayer.resolve_active_player_role(false)
	player_sprite = spawn_character_3d(role_id, pos, facing_row, 1.48)
	return player_sprite


func _attach_contact_shadow(pos: Vector3, radius: float, owner_sprite: Node3D = null) -> MeshInstance3D:
	var sh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = 0.015
	cm.radial_segments = 16
	sh.mesh = cm
	sh.position = Vector3(pos.x, pos.y + 0.02, pos.z)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.02, 0.02, 0.04, 0.52)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.render_priority = 2
	sh.material_override = sm
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage_root.add_child(sh)
	if is_instance_valid(owner_sprite):
		sh.visible = owner_sprite.visible
		owner_sprite.set_meta("contact_shadow_node", sh)
		owner_sprite.visibility_changed.connect(func() -> void:
			if is_instance_valid(sh) and is_instance_valid(owner_sprite):
				sh.visible = owner_sprite.visible
		)
	return sh


func spawn_shiny_starburst_at(center: Vector3, radius_scale: float = 1.0, instant_showcase: bool = true) -> Node3D:
	## Spawns a crisp TEXTURE_FILTER_NEAREST ring of 4-point & 8-point golden-cyan pixel stars!
	var root := Node3D.new()
	root.name = "LandmarkShinyStarburst"
	root.position = center
	stage_root.add_child(root)
	var t4 := ShinyVisuals.get_star_particle_texture()
	var t8 := ShinyVisuals.get_star_8pt_particle_texture()
	for i in range(10):
		var ang := (float(i) / 10.0) * TAU + 0.20
		var is_major := (i % 2 == 0)
		var sp := Sprite3D.new()
		sp.texture = t8 if is_major else t4
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sp.shaded = false
		sp.transparent = true
		sp.render_priority = 12
		sp.pixel_size = (0.032 if is_major else 0.026) * radius_scale
		sp.modulate = Color(1.0, 0.95, 0.68, 1.0) if (i % 3 != 1) else Color(0.66, 0.96, 1.0, 1.0)
		var dir_v := Vector3(cos(ang) * 1.18, sin(ang) * 0.88 + 0.12, 0.30)
		root.add_child(sp)
		if instant_showcase or not is_inside_tree():
			sp.position = dir_v * ((1.55 if is_major else 1.18) * radius_scale)
		else:
			sp.position = dir_v * 0.25
			var tw := sp.create_tween()
			tw.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.tween_property(sp, "position", dir_v * (1.85 * radius_scale), 0.70)
			tw.chain().tween_property(sp, "modulate:a", 0.0, 0.25)
	if not instant_showcase:
		root.add_child(ShinyVisuals.make_shiny_sparkle_particles_3d(true, 1.1 * radius_scale))
		root.add_child(ShinyVisuals.make_shiny_star8_particles_3d(true, 1.35 * radius_scale))
	if AudioManager != null:
		AudioManager.play_shiny_chime(0.55)
	add_omni(root, Vector3(0.0, 0.3, 0.6), Color("#FFE06A"), 1.5, 6.2)
	return root


# ==============================================================================
# CARVED AGED-BRONZE & DARK-BASALT 9-SLICE UI HELPERS (ZERO STYLEBOXFLAT!)
# ==============================================================================

func _build_location_header_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.name = "LandmarkLocationHeaderLayer"
	_hud_layer.layer = 60
	add_child(_hud_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var panel := PanelContainer.new()
	panel.name = "LandmarkTitleBanner"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.position = Vector2(6.0, 6.0)
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 5.0, 18.0, 5.0))
	_hud_layer.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	panel.add_child(vb)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	vb.add_child(hb)

	var sp := TextureRect.new()
	sp.texture = MesozoicUIStyle.make_amber_spark4_icon(8)
	sp.custom_minimum_size = Vector2(8.0, 8.0)
	sp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hb.add_child(sp)

	var tl := Label.new()
	tl.name = "LandmarkHeaderTitle"
	tl.text = landmark_title.to_upper()
	tl.add_theme_font_override("font", fnt)
	tl.add_theme_font_size_override("font_size", 7)
	tl.add_theme_color_override("font_color", Color("#FFD872"))
	tl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	tl.add_theme_constant_override("shadow_offset_x", 1)
	tl.add_theme_constant_override("shadow_offset_y", 1)
	hb.add_child(tl)

	var sub := Label.new()
	sub.name = "LandmarkHeaderSubtitle"
	sub.text = sanitize_diegetic_subtitle(landmark_subtitle)
	sub.add_theme_font_override("font", fnt)
	sub.add_theme_font_size_override("font_size", 5)
	sub.add_theme_color_override("font_color", Color("#D8C9AA"))
	vb.add_child(sub)


static func sanitize_diegetic_subtitle(raw: String) -> String:
	## Strips any lingering meta/dev prefixes (ACT 1/2/3, CLIMAX, SIDE POI, MAIN POI, SIDE QUEST, POST-GAME)
	## so all top-left location banners stay 100% diegetic.
	var text := raw.strip_edges().to_upper()
	if text.is_empty():
		return ""
	var rx := RegEx.new()
	if rx.compile("^(?:(?:ACT\\s*[123I]+|CLIMAX|SIDE\\s*POI|MAIN\\s*POI|SIDE\\s*QUEST|SIDE\\s*STORY|POST-?GAME)(?:\\s+CLIMAX)?\\s*[·•\\-—:|]+\\s*)+") == OK:
		text = rx.sub(text, "", false).strip_edges()
	return text


func show_bronze_dialogue(speaker_name: String, subtitle_tag: String, body_text: String, portrait_tex: Texture2D = null, is_shiny_header: bool = false) -> CanvasLayer:
	## Displays a unified Carved Aged-Bronze & Dark-Basalt 9-slice dialogue box (ZERO StyleBoxFlat!).
	close_dialogue()
	_dialogue_layer = CanvasLayer.new()
	_dialogue_layer.name = "LandmarkBronzeDialogueLayer"
	_dialogue_layer.layer = 82
	add_child(_dialogue_layer)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	margin.offset_top = -66.0
	margin.offset_bottom = -6.0
	margin.offset_left = 10.0
	margin.offset_right = -10.0
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue_layer.add_child(margin)

	var panel := PanelContainer.new()
	panel.name = "LandmarkDialoguePanel"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 12.0, 9.0, 12.0, 9.0))
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				get_viewport().set_input_as_handled()
				if Time.get_ticks_msec() - _dialogue_opened_msec >= 140:
					close_dialogue()
	)
	margin.add_child(panel)

	var hb := HBoxContainer.new()
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_theme_constant_override("separation", 8)
	panel.add_child(hb)

	if portrait_tex != null:
		var bezel := PanelContainer.new()
		bezel.name = "LandmarkPortraitBezel"
		bezel.custom_minimum_size = Vector2(38.0, 38.0)
		bezel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bezel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bezel.add_theme_stylebox_override(
			"panel",
			MesozoicUIStyle.load_paleo_tech_stylebox("portrait_bezel_amber" if is_shiny_header else "portrait_bezel_bronze", 4.0, 4.0, 4.0, 4.0)
		)
		hb.add_child(bezel)
		var tr := TextureRect.new()
		tr.texture = portrait_tex
		tr.custom_minimum_size = Vector2(30.0, 30.0)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		bezel.add_child(tr)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation", 3)
	hb.add_child(vb)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 5)
	vb.add_child(top)

	var icon := TextureRect.new()
	icon.texture = ShinyVisuals.get_star_8pt_particle_texture() if is_shiny_header else MesozoicUIStyle.make_amber_spark4_icon(8)
	icon.custom_minimum_size = Vector2(9.0, 9.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	top.add_child(icon)

	var disp_speaker := GameState.format_story_text(speaker_name) if GameState != null else speaker_name
	var disp_sub := GameState.format_story_text(subtitle_tag) if GameState != null else subtitle_tag
	var disp_body := GameState.format_story_text(body_text) if GameState != null else body_text

	var spk := Label.new()
	spk.text = disp_speaker.to_upper()
	spk.add_theme_font_override("font", fnt)
	spk.add_theme_font_size_override("font_size", 7)
	spk.add_theme_color_override("font_color", Color("#FFE876") if is_shiny_header else Color("#FFD872"))
	spk.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	spk.add_theme_constant_override("shadow_offset_x", 1)
	spk.add_theme_constant_override("shadow_offset_y", 1)
	top.add_child(spk)

	if not disp_sub.is_empty():
		var tag := Label.new()
		tag.text = disp_sub.to_upper()
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.add_theme_font_override("font", fnt)
		tag.add_theme_font_size_override("font_size", 5)
		tag.add_theme_color_override("font_color", Color("#78F4FF") if is_shiny_header else Color("#E6C68C"))
		top.add_child(tag)

	var bl := Label.new()
	bl.text = disp_body
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.add_theme_font_override("font", fnt)
	bl.add_theme_font_size_override("font_size", 6)
	bl.add_theme_color_override("font_color", Color("#F6F0E4"))
	bl.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	bl.add_theme_constant_override("shadow_offset_x", 1)
	bl.add_theme_constant_override("shadow_offset_y", 1)
	bl.add_theme_constant_override("line_spacing", 2)
	vb.add_child(bl)
	var cont_hint := Label.new()
	cont_hint.text = "[E] / CLICK v"
	cont_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cont_hint.add_theme_font_override("font", fnt)
	cont_hint.add_theme_font_size_override("font_size", 4)
	cont_hint.add_theme_color_override("font_color", Color("#FFE47C"))
	vb.add_child(cont_hint)
	_dialogue_opened_msec = Time.get_ticks_msec()
	if MesozoicUIStyle != null and is_instance_valid(_dialogue_layer):
		MesozoicUIStyle.register_active_dialogue(_dialogue_layer)

	return _dialogue_layer


func close_dialogue() -> void:
	if is_instance_valid(_dialogue_layer):
		if MesozoicUIStyle != null:
			MesozoicUIStyle.unregister_active_dialogue(_dialogue_layer)
		_dialogue_layer.queue_free()
		_dialogue_layer = null
		landmark_dialogue_closed.emit()


func handle_lift_key(event: InputEvent, lift: DormantAmberLift) -> bool:
	if not is_instance_valid(lift) or input_locked or is_instance_valid(_modal_layer) or is_instance_valid(_dialogue_layer):
		return false
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_L):
		return false
	get_viewport().set_input_as_handled()
	# A remote cliff station in the starter town must not skip the journey to Pteros.
	if lift.lift_id == "lift_cycad_drakeperch" and not GameState.is_zone_visited("drakeperch"):
		show_bronze_dialogue("CLIFF LIFT", "LOCKED", "Visit Pteros Peak first. The crew there needs to release the brake.")
		return true
	if lift.is_unlocked:
		lift.ride_lift(perform_scene_change or is_live_standalone_scene())
	elif lift.try_unlock_lift().get("ok", false):
		show_bronze_dialogue(lift.display_name, "POWER RESTORED", "Your partner lights the relay. The cable pulls taut. Press L again to ride.")
	else:
		for info in QuestManager.AMBER_LIFT_REGISTRY:
			if info.lift_id == lift.lift_id:
				launch_landmark_battle({
					"mode": "wild", "can_catch": true, "nest_lift": lift.lift_id,
					"encounter": GameState.prepare_wild_encounter(info.nest_species, info.nest_level),
					"enemy_species_id": info.nest_species, "enemy_level": info.nest_level,
				}, perform_scene_change or is_live_standalone_scene())
				break
	return true


func add_action_hint_bar(hint_text: String) -> PanelContainer:
	if not is_instance_valid(_hud_layer):
		return null
	if is_instance_valid(_action_hint_panel):
		_action_hint_panel.queue_free()
	var fnt := MesozoicUIStyle.get_pixel_font()
	var panel := PanelContainer.new()
	panel.name = "LandmarkActionHintBar"
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -168.0
	panel.offset_right = 168.0
	panel.offset_top = -22.0
	panel.offset_bottom = -4.0
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("recessed_slate_pill", 8.0, 2.0, 8.0, 2.0))
	var lbl := Label.new()
	lbl.text = hint_text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", fnt)
	lbl.add_theme_font_size_override("font_size", 5)
	lbl.add_theme_color_override("font_color", Color("#F4E6C8"))
	panel.add_child(lbl)
	_hud_layer.add_child(panel)
	_action_hint_panel = panel
	return panel


# Only honour a bookmark for this exact landmark. Trips by boat and story
# transitions can have a different destination from the town entrance.
func _return_through_portal() -> bool:
	if landmark_id.is_empty() or not GameState.has_last_building_exit():
		return false
	if str(GameState.last_building_exit.get("building_id")) != landmark_id:
		return false
	GameState.call_deferred("exit_current_building")
	return true


func return_to_overworld_zone(fallback_scene_path: String, spawn_id: String = "") -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	if not perform_scene_change and not is_live_standalone_scene():
		return
	if _return_through_portal():
		return
	var target := fallback_scene_path
	if target.is_empty():
		target = "res://scenes/overworld/basalt_haven.tscn"
	if AudioManager != null:
		AudioManager.play_sfx("ui_cancel", 0.0, -3.0)
	if not spawn_id.is_empty() and GameState != null:
		GameState.pending_warp_spawn_id = spawn_id
	get_tree().change_scene_to_file(target)


func close_modal() -> void:
	if is_instance_valid(_modal_layer):
		_modal_layer.queue_free()
		_modal_layer = null


func build_bronze_button(text: String, accent_crimson: bool = false, min_sz: Vector2 = Vector2(72.0, 18.0)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_sz
	btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var fnt := MesozoicUIStyle.get_pixel_font()
	btn.add_theme_font_override("font", fnt)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_color_override("font_color", Color("#F6F0E4"))
	btn.add_theme_color_override("font_hover_color", Color("#FFE87A"))
	btn.add_theme_color_override("font_focus_color", Color("#FFE87A"))
	if accent_crimson:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("btn_crimson_bronze_focus", 8.0, 3.0, 8.0, 3.0))
	else:
		btn.add_theme_stylebox_override("normal", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_row", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("hover", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_slate_hover", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("focus", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 3.0, 8.0, 3.0))
		btn.add_theme_stylebox_override("pressed", MesozoicUIStyle.load_paleo_tech_stylebox("plaque_amber_selected", 8.0, 3.0, 8.0, 3.0))
	return btn


func launch_landmark_battle(battle_context: Dictionary, do_scene_change: bool = false) -> Dictionary:
	_last_battle_context = battle_context.duplicate(true)
	var self_scene := scene_file_path.strip_edges()
	if not self_scene.is_empty():
		if str(_last_battle_context.get("return_scene_path", "")).strip_edges().is_empty():
			_last_battle_context["return_scene_path"] = self_scene
		if GameState != null and (do_scene_change or perform_scene_change):
			GameState.snapshot_overworld_return_state(self_scene, Vector2.ZERO, Vector2.DOWN)
	if GameState != null:
		GameState.pending_battle_context = _last_battle_context.duplicate(true)
	landmark_battle_requested.emit(_last_battle_context.duplicate(true))
	if (do_scene_change or perform_scene_change) and is_inside_tree():
		get_tree().change_scene_to_file("res://scenes/arena_battle.tscn")
	return _last_battle_context.duplicate(true)


func get_last_battle_context() -> Dictionary:
	return _last_battle_context.duplicate(true)


func spawn_tm_capsule(tm_id: String, capsule_id: String, pos: Vector3) -> TMCapsule:
	var ps := load(TM_CAPSULE_SCENE_PATH) as PackedScene
	var cap: TMCapsule = (ps.instantiate() as TMCapsule) if ps != null else TMCapsule.new()
	cap.name = "TMCapsule_%s" % tm_id
	cap.tm_id = tm_id
	cap.capsule_id = capsule_id
	cap.position = pos
	stage_root.add_child(cap)
	tm_capsule = cap
	return cap


func collect_dungeon_tm_capsule(show_toast: bool = true, pin_toast: bool = false) -> Dictionary:
	if is_instance_valid(tm_capsule):
		return tm_capsule.collect(show_toast, pin_toast)
	return { "ok": false, "reason": "no_capsule" }


func spawn_relic_chest(relic_id: String, chest_id: String, pos: Vector3) -> RelicChest:
	var ps := load(RELIC_CHEST_SCENE_PATH) as PackedScene
	var ch: RelicChest = (ps.instantiate() as RelicChest) if ps != null else RelicChest.new()
	ch.name = "RelicChest_%s" % relic_id
	ch.relic_id = relic_id
	ch.chest_id = chest_id
	ch.position = pos
	stage_root.add_child(ch)
	relic_chest = ch
	return ch


func collect_dungeon_relic_chest(show_toast: bool = true, pin_toast: bool = false) -> Dictionary:
	if is_instance_valid(relic_chest):
		return relic_chest.collect(show_toast, pin_toast)
	return { "ok": false, "reason": "no_chest" }


# ==============================================================================
# BATTLEABLE PRESERVATION SOCIETY RAID GRUNTS (ACTS 1–3)
# ==============================================================================

static func _get_grunt_alert_badge_texture() -> ImageTexture:
	if _grunt_alert_badge_tex != null:
		return _grunt_alert_badge_tex
	var img := Image.create(9, 11, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var border := Color("#1C1016")
	var frame_gold := Color("#E8B24A")
	var fill := Color("#C42B3C")
	var mark := Color("#FFF4B8")
	for y in range(1, 9):
		for x in range(1, 8):
			img.set_pixel(x, y, fill)
	for x in range(1, 8):
		img.set_pixel(x, 0, border)
		img.set_pixel(x, 9, border)
		img.set_pixel(x, 1, frame_gold)
		img.set_pixel(x, 8, frame_gold)
	for y in range(1, 9):
		img.set_pixel(0, y, border)
		img.set_pixel(8, y, border)
		img.set_pixel(1, y, frame_gold)
		img.set_pixel(7, y, frame_gold)
	# Pointer tip at bottom center
	img.set_pixel(4, 10, border)
	img.set_pixel(4, 9, frame_gold)
	# Crisp pixel "!" glyph
	for y in range(2, 6):
		img.set_pixel(4, y, mark)
	img.set_pixel(4, 7, mark)
	_grunt_alert_badge_tex = ImageTexture.create_from_image(img)
	return _grunt_alert_badge_tex


func register_battleable_raid_grunt(grunt_id: String, sprite_node: Sprite3D) -> Dictionary:
	var gid := grunt_id.strip_edges().to_lower()
	if gid.is_empty() or not is_instance_valid(sprite_node):
		return {}
	for existing in _raid_grunt_entries:
		if str(existing.get("grunt_id", "")) == gid:
			return existing
	sprite_node.set_meta("raid_grunt_id", gid)
	var badge := Sprite3D.new()
	badge.name = "RaidGruntAlert_" + gid
	badge.texture = _get_grunt_alert_badge_texture()
	badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.shaded = false
	badge.transparent = true
	badge.render_priority = 16
	badge.pixel_size = 0.036
	badge.position = Vector3(sprite_node.position.x, sprite_node.position.y + 1.68, sprite_node.position.z + 0.06)
	var host_parent: Node = sprite_node.get_parent() if sprite_node.get_parent() != null else stage_root
	if host_parent != null:
		host_parent.add_child(badge)
	var entry := {
		"grunt_id": gid,
		"sprite": sprite_node,
		"badge": badge,
	}
	_raid_grunt_entries.append(entry)
	refresh_raid_grunt_states()
	return entry


func get_raid_grunts() -> Array[Dictionary]:
	return _raid_grunt_entries.duplicate()


func get_undefeated_raid_grunt_ids() -> Array[String]:
	var out: Array[String] = []
	for rg in _raid_grunt_entries:
		var gid := str(rg.get("grunt_id", ""))
		var sp := rg.get("sprite") as Sprite3D
		if is_instance_valid(sp) and sp.visible and (SyndicateStoryDirector == null or not SyndicateStoryDirector.is_raid_grunt_defeated(gid)):
			out.append(gid)
	return out


func refresh_raid_grunt_states() -> void:
	for rg in _raid_grunt_entries:
		var gid := str(rg.get("grunt_id", ""))
		var sp := rg.get("sprite") as Sprite3D
		var badge := rg.get("badge") as Sprite3D
		var defeated := SyndicateStoryDirector != null and SyndicateStoryDirector.is_raid_grunt_defeated(gid)
		if is_instance_valid(sp):
			sp.modulate = Color(0.76, 0.76, 0.80, 1.0) if defeated else Color.WHITE
		if is_instance_valid(badge):
			badge.visible = is_instance_valid(sp) and sp.visible and not defeated


func challenge_raid_grunt(grunt_id: String = "", do_scene_change: bool = false) -> Dictionary:
	if SyndicateStoryDirector == null:
		return { "ok": false, "reason": "no_syndicate_director" }
	var target_gid := grunt_id.strip_edges().to_lower()
	if target_gid.is_empty():
		var best_dist := 999999.0
		var p_pos := player_sprite.position if is_instance_valid(player_sprite) else Vector3.ZERO
		for rg in _raid_grunt_entries:
			var gid := str(rg.get("grunt_id", ""))
			var sp := rg.get("sprite") as Sprite3D
			if not is_instance_valid(sp) or not sp.visible or SyndicateStoryDirector.is_raid_grunt_defeated(gid):
				continue
			var d := p_pos.distance_to(sp.position)
			if d < best_dist:
				best_dist = d
				target_gid = gid
	if target_gid.is_empty():
		return { "ok": false, "reason": "no_undefeated_grunts" }
	var gdef := SyndicateStoryDirector.get_raid_grunt_def(target_gid)
	if gdef.is_empty():
		return { "ok": false, "reason": "unknown_grunt", "grunt_id": target_gid }
	var port := SyndicateStoryDirector.get_character_portrait("syndicate_grunt")
	if SyndicateStoryDirector.is_raid_grunt_defeated(target_gid):
		show_bronze_dialogue(
			str(gdef.get("display_name", "Society Grunt")),
			str(gdef.get("rank_title", "PRESERVATION SOCIETY GRUNT")),
			str(gdef.get("post_defeat_line", "Tch... my squad is already wiped out.")),
			port,
			false
		)
		return { "ok": false, "reason": "already_defeated", "grunt_id": target_gid }
	if AudioManager != null:
		AudioManager.trigger_trainer_sight()
	show_bronze_dialogue(
		str(gdef.get("display_name", "Society Grunt")),
		str(gdef.get("rank_title", "PRESERVATION SOCIETY GRUNT")),
		str(gdef.get("pre_battle_line", "For the Preservation Society!")),
		port,
		false
	)
	var bctx := SyndicateStoryDirector.build_raid_grunt_battle_context(target_gid, str(scene_file_path))
	raid_grunt_battle_started.emit(target_gid, bctx.duplicate(true))
	return launch_landmark_battle(bctx, do_scene_change)


func is_live_standalone_scene() -> bool:
	return DisplayServer.get_name() != "headless" and is_inside_tree() and get_tree() != null and get_tree().current_scene == self


func get_exit_destination() -> Dictionary:
	if GameState != null and not GameState.last_building_exit.is_empty():
		var sc := str(GameState.last_building_exit.get("scene_path", "")).strip_edges()
		if not sc.is_empty() and ResourceLoader.exists(sc):
			return {
				"scene_path": sc,
				"spawn_id": "",
				"return_pos": GameState.last_building_exit.get("exit_pos", Vector2.ZERO),
				"label": "Overworld",
			}
	return {
		"scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"spawn_id": "BasaltHavenSpawn",
		"label": "Basalt Haven",
	}


func exit_landmark_to_overworld() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	if _return_through_portal():
		return
	var dest := get_exit_destination()
	var sc := str(dest.get("scene_path", "res://scenes/overworld/basalt_haven.tscn"))
	var sp := str(dest.get("spawn_id", ""))
	if AudioManager != null:
		AudioManager.play_sfx("door_slide", 0.02, -1.0)
	if GameState != null and GameState.has_method("transition_to_scene"):
		GameState.call_deferred("transition_to_scene", sc, sp, 0.22)
	elif ResourceLoader.exists(sc):
		get_tree().change_scene_to_file(sc)


func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(_dialogue_layer):
		var ack := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
		if not ack and event is InputEventKey:
			var dk := event as InputEventKey
			if dk.pressed and not dk.echo and dk.keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_Z]:
				ack = true
		if not ack and event is InputEventMouseButton:
			var dmb := event as InputEventMouseButton
			if dmb.pressed and dmb.button_index == MOUSE_BUTTON_LEFT:
				ack = true
		if ack:
			get_viewport().set_input_as_handled()
			if Time.get_ticks_msec() - _dialogue_opened_msec >= 140:
				close_dialogue()
			return
		if event is InputEventKey and (event as InputEventKey).pressed:
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			return
	if SyndicateStoryDirector != null and (SyndicateStoryDirector.is_playing() or SyndicateStoryDirector.is_dialogue_open()):
		return
	if is_live_standalone_scene() and not input_locked and not is_instance_valid(_modal_layer):
		if MesozoicUIStyle == null or (not MesozoicUIStyle.is_any_dialogue_open() and MesozoicUIStyle.get_active_modal_count() == 0):
			var want_exit := event.is_action_pressed("ui_cancel")
			if not want_exit and event is InputEventKey:
				var ek := event as InputEventKey
				if ek.pressed and not ek.echo and ek.keycode == KEY_ESCAPE:
					want_exit = true
			if want_exit:
				get_viewport().set_input_as_handled()
				exit_landmark_to_overworld()
				return
	if input_locked or _raid_grunt_entries.is_empty():
		return
	if is_instance_valid(_modal_layer):
		return
	var pressed := event.is_action_pressed("ui_accept") or (InputMap.has_action("interact") and event.is_action_pressed("interact"))
	if not pressed and event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_E:
			pressed = true
	if pressed and not get_undefeated_raid_grunt_ids().is_empty():
		get_viewport().set_input_as_handled()
		challenge_raid_grunt("", perform_scene_change or is_live_standalone_scene())
