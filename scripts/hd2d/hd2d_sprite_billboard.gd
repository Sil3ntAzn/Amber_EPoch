class_name HD2DSpriteBillboard
extends Node3D

## Crisp HD-2D Billboard Sprite3D Rig for characters (4x4 Gen 5 walk sheets)
## and 96x96 battle/follower creatures. Enforces TEXTURE_FILTER_NEAREST,
## ALPHA_CUT_DISCARD, real 3D lighting (shaded = true), and real 3D shadow casting.

var sprite: Sprite3D = null
var shadow_decal: MeshInstance3D = null
var pmd_controller: PMDSpriteController = null
var occlusion_silhouette: MeshInstance3D = null
var _occlusion_quad: QuadMesh = null
var _occlusion_mat: ShaderMaterial = null
var is_sheet_mode: bool = false
var target_height_m: float = 1.25
var base_modulate: Color = Color.WHITE
var shadow_scale_mult: Vector2 = Vector2.ONE
var shadow_alpha_mult: float = 0.94
var hover_lift_m: float = 0.0
var pose_scale: Vector3 = Vector3.ONE
var _motion_lift_m: float = 0.0
var _cue_rim_color: Color = Color.WHITE
var _cue_rim_strength: float = 0.0
var _cue_rim_dir: Vector2 = Vector2.UP
var _flash_duration: float = 0.14

var _walk_timer: float = 0.0
var _walk_frame_idx: int = 0
var _facing_row: int = 0 # 0=down, 1=left, 2=right, 3=up
var _idle_t: float = 0.0
var _flash_t: float = 0.0
var _flash_col: Color = Color.WHITE
var _hop_y: float = 0.0
var _base_offset_y: float = 0.0
var _breathing_enabled: bool = false
var _shadow_base_scale: Vector2 = Vector2(0.95, 0.80)
var _shadow_mat: StandardMaterial3D = null
var _shadow_tint: Color = Color(0.06, 0.08, 0.16, 1.0)
var _rim_mat: ShaderMaterial = null
var _env_ambient_tint: Color = Color(1.0, 0.98, 0.94)
var _env_ambient_mix: float = 0.12
var _sun_rim_color: Color = Color(1.0, 0.92, 0.72)
var _sun_rim_strength: float = 0.34
var _sun_rim_dir: Vector2 = Vector2(0.70, -0.70)
var _local_rim_color: Color = Color(1.0, 0.56, 0.22)
var _local_rim_strength: float = 0.0
var _local_rim_dir: Vector2 = Vector2(0.0, 1.0)

const WALK_SEQUENCE: Array[int] = [0, 1, 2, 3]
const OCCLUSION_SILHOUETTE_SHADER_PATH: String = "res://shaders/hd2d_player_occlusion_silhouette.gdshader"
const RIM_GROUND_SHADER_PATH: String = "res://shaders/hd2d_sprite_rim_ground.gdshader"
static var _outlined_tex_cache: Dictionary = {}
static var _soft_shadow_tex: ImageTexture = null
static var _occlusion_shader_cache: Shader = null
static var _rim_ground_shader_cache: Shader = null


static func clear_cache() -> void:
	_outlined_tex_cache.clear()
	_soft_shadow_tex = null


static func _get_soft_shadow_tex() -> ImageTexture:
	if _soft_shadow_tex != null:
		return _soft_shadow_tex
	var w := 32
	var h := 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := (float(w) - 1.0) * 0.5
	var cy := (float(h) - 1.0) * 0.5
	var rx := float(w) * 0.46
	var ry := float(h) * 0.44
	for y in range(h):
		for x in range(w):
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			var d := sqrt(dx * dx + dy * dy)
			if d >= 1.0:
				continue
			# Smoothly feathered 5-tier Octopath HD-2D contact shadow (rich anchored core, soft organic penumbra)
			var a := 0.0
			if d <= 0.42:
				a = 0.90
			elif d <= 0.62:
				a = 0.70
			elif d <= 0.78:
				a = 0.46
			elif d <= 0.90:
				a = 0.24
			else:
				a = 0.10
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_soft_shadow_tex = ImageTexture.create_from_image(img)
	return _soft_shadow_tex


static func _get_rim_ground_shader() -> Shader:
	if _rim_ground_shader_cache == null and ResourceLoader.exists(RIM_GROUND_SHADER_PATH):
		_rim_ground_shader_cache = ResourceLoader.load(RIM_GROUND_SHADER_PATH) as Shader
	return _rim_ground_shader_cache


func _ensure_rim_ground_material() -> void:
	if sprite == null:
		return
	# Never overwrite a specialized battle/shiny/anomaly shader already installed by another system!
	if sprite.material_override != null and sprite.material_override != _rim_mat:
		return
	var sh := _get_rim_ground_shader()
	if sh == null:
		return
	if _rim_mat == null:
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = sh
	sprite.material_override = _rim_mat
	_sync_rim_ground_shader_params()


func _sync_rim_ground_shader_params() -> void:
	if sprite == null or _rim_mat == null or sprite.material_override != _rim_mat:
		return
	if sprite.texture == null:
		return
	var hf: int = maxi(1, sprite.hframes)
	var vf: int = maxi(1, sprite.vframes)
	var fr: int = clampi(sprite.frame, 0, hf * vf - 1)
	var col: int = fr % hf
	var row: int = fr / hf
	_rim_mat.set_shader_parameter("albedo_tex", sprite.texture)
	_rim_mat.set_shader_parameter("frame_uv_offset", Vector2(float(col) / float(hf), float(row) / float(vf)))
	_rim_mat.set_shader_parameter("frame_uv_scale", Vector2(1.0 / float(hf), 1.0 / float(vf)))
	_rim_mat.set_shader_parameter("flip_x", 1.0 if sprite.flip_h else 0.0)
	_rim_mat.set_shader_parameter("tint_color", base_modulate)
	_rim_mat.set_shader_parameter("env_ambient_tint", _env_ambient_tint)
	_rim_mat.set_shader_parameter("env_ambient_mix", _env_ambient_mix)
	_rim_mat.set_shader_parameter("sun_rim_color", _sun_rim_color)
	_rim_mat.set_shader_parameter("sun_rim_strength", _sun_rim_strength)
	_rim_mat.set_shader_parameter("sun_rim_dir", _sun_rim_dir)
	_sync_feedback_uniforms(_rim_mat)


func _sync_feedback_uniforms(mat: ShaderMaterial) -> void:
	var use_cue := _cue_rim_strength > 0.0
	mat.set_shader_parameter("local_rim_color", _cue_rim_color if use_cue else _local_rim_color)
	mat.set_shader_parameter("local_rim_strength", _cue_rim_strength if use_cue else _local_rim_strength)
	mat.set_shader_parameter("local_rim_dir", _cue_rim_dir if use_cue else _local_rim_dir)
	mat.set_shader_parameter("flash_color", _flash_col)
	mat.set_shader_parameter("flash_amount", clampf(_flash_t / _flash_duration, 0.0, 1.0))


func _sync_external_shader() -> void:
	var mat := sprite.material_override as ShaderMaterial
	if mat == null or mat == _rim_mat or mat.shader == null:
		return
	match mat.shader.resource_path:
		"res://shaders/combat_juice_3d.gdshader":
			mat.set_shader_parameter("tint_color", base_modulate)
			mat.set_shader_parameter("env_ambient_tint", _env_ambient_tint)
			mat.set_shader_parameter("env_ambient_mix", _env_ambient_mix)
			mat.set_shader_parameter("rim_color", _sun_rim_color)
			mat.set_shader_parameter("rim_strength", _sun_rim_strength)
			mat.set_shader_parameter("rim_dir", _sun_rim_dir)
		"res://shaders/ShinyPaletteSwap.gdshader", "res://shaders/AnomalyVariant3D.gdshader":
			mat.set_shader_parameter("modulate_color", base_modulate)
			mat.set_shader_parameter("sun_rim_color", _sun_rim_color)
			mat.set_shader_parameter("sun_rim_strength", _sun_rim_strength)
			mat.set_shader_parameter("sun_rim_dir", _sun_rim_dir)
		_:
			return
	mat.set_shader_parameter("use_sprite_uv", true)
	mat.set_shader_parameter("flip_x", 1.0 if sprite.flip_h else 0.0)
	_sync_feedback_uniforms(mat)


func set_cue_rim(color: Color, strength: float, direction: Vector2) -> void:
	_cue_rim_color = color
	_cue_rim_strength = strength
	_cue_rim_dir = direction
	if sprite != null:
		_sync_rim_ground_shader_params()
		_sync_external_shader()


func clear_combat_feedback() -> void:
	_flash_t = 0.0
	set_cue_rim(Color.WHITE, 0.0, Vector2.UP)



func apply_environment_lighting(
	ambient_tint: Color,
	ambient_mix: float,
	sun_rim_col: Color,
	sun_rim_str: float,
	sun_rim_dir: Vector2 = Vector2(0.70, -0.70),
	local_rim_col: Color = Color.BLACK,
	local_rim_str: float = 0.0,
	local_rim_dir: Vector2 = Vector2(0.0, 1.0),
	shadow_tint: Color = Color(0.06, 0.08, 0.16, 1.0)
) -> void:
	## Grounds the billboard sprite dynamically into the scene's ambient tone, directional Sun/Moon rim,
	## and nearest local light (lava, lantern, campfire, or crystal), eliminating any "sticker" look!
	_env_ambient_tint = ambient_tint
	_env_ambient_mix = clampf(ambient_mix, 0.0, 0.65)
	_sun_rim_color = sun_rim_col
	_sun_rim_strength = clampf(sun_rim_str, 0.0, 1.5)
	_sun_rim_dir = sun_rim_dir
	_local_rim_color = local_rim_col
	_local_rim_strength = clampf(local_rim_str, 0.0, 1.8)
	_local_rim_dir = local_rim_dir
	_shadow_tint = shadow_tint
	_apply_shadow_transform()
	if sprite != null:
		_sync_rim_ground_shader_params()
		_sync_external_shader()


static func _ensure_crisp_outline(tex: Texture2D, hframes_cnt: int = 1, vframes_cnt: int = 1) -> Texture2D:
	if tex == null:
		return null
	var rid_key := "%d_%dx%d" % [tex.get_rid().get_id(), hframes_cnt, vframes_cnt]
	if _outlined_tex_cache.has(rid_key):
		return _outlined_tex_cache[rid_key] as Texture2D
	var src: Image = tex.get_image()
	if src == null:
		return tex
	var w: int = src.get_width()
	var h: int = src.get_height()
	if w < 4 or h < 4 or w > 1024 or h > 1024:
		return tex
	var img: Image = src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var out: Image = img.duplicate() as Image

	var cw: int = maxi(1, w / maxi(1, hframes_cnt))
	var ch: int = maxi(1, h / maxi(1, vframes_cnt))
	var ink := Color(0.08, 0.09, 0.14, 1.0)
	var modified := false
	for y in range(h):
		var cy: int = y / ch
		var y0: int = cy * ch
		var y1: int = mini(h - 1, y0 + ch - 1)
		for x in range(w):
			if img.get_pixel(x, y).a >= 0.40:
				continue
			var cx: int = x / cw
			var x0: int = cx * cw
			var x1: int = mini(w - 1, x0 + cw - 1)
			var needs_ink := false
			if x > x0:
				var c := img.get_pixel(x - 1, y)
				if c.a >= 0.55 and (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) > 0.24:
					needs_ink = true
			if not needs_ink and x < x1:
				var c := img.get_pixel(x + 1, y)
				if c.a >= 0.55 and (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) > 0.24:
					needs_ink = true
			if not needs_ink and y > y0:
				var c := img.get_pixel(x, y - 1)
				if c.a >= 0.55 and (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) > 0.24:
					needs_ink = true
			if not needs_ink and y < y1:
				var c := img.get_pixel(x, y + 1)
				if c.a >= 0.55 and (c.r * 0.299 + c.g * 0.587 + c.b * 0.114) > 0.24:
					needs_ink = true
			if needs_ink:
				out.set_pixel(x, y, ink)
				modified = true

	var res_tex: Texture2D = ImageTexture.create_from_image(out) if modified else tex
	if _outlined_tex_cache.size() >= 64:
		_outlined_tex_cache.clear()
	_outlined_tex_cache[rid_key] = res_tex
	return res_tex


func _init() -> void:
	add_to_group("hd2d_sprite_billboards")
	sprite = Sprite3D.new()
	sprite.name = "HD2DSprite3D"
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.50
	sprite.shaded = false
	sprite.double_sided = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(sprite)

	pmd_controller = PMDSpriteController.new()
	pmd_controller.name = "PMDSpriteController"
	add_child(pmd_controller)

	# Grounded soft elliptical pixel shadow decal anchoring every Sprite3D cleanly to the floor!
	shadow_decal = MeshInstance3D.new()
	shadow_decal.name = "GroundedShadowDecal"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.96, 0.68)
	shadow_decal.mesh = qm
	shadow_decal.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	shadow_decal.position = Vector3(0.0, 0.022, 0.10)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = _get_soft_shadow_tex()
	smat.albedo_color = Color(_shadow_tint.r, _shadow_tint.g, _shadow_tint.b, shadow_alpha_mult)
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	smat.render_priority = 4
	_shadow_mat = smat
	shadow_decal.material_override = smat
	shadow_decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow_decal)


func dress_as(person_id: String) -> void:
	if sprite != null and sprite.texture and is_sheet_mode:
		set_character_sheet(preload("res://scripts/expedition/cast.gd").dress(sprite.texture, person_id), target_height_m)


func set_character_role(role_hint: String, height_m: float = 1.22, person_id: String = "") -> bool:
	var pose := BW2CharacterSprite.field_pose(role_hint)
	if pose != null:
		set_character_sheet(pose, height_m)
		_walk_timer = 0.0
		_hop_y = 0.0
		return true
	var path := BW2CharacterSprite.resolve_sheet_path(role_hint)
	if path.is_empty() or not ResourceLoader.exists(path):
		return false
	var tex := ResourceLoader.load(path) as Texture2D
	if tex == null:
		return false
	if person_id:
		tex = preload("res://scripts/expedition/cast.gd").dress(tex, person_id)
	set_character_sheet(tex, height_m)
	return true


func set_character_sheet(tex: Texture2D, height_m: float = 1.22, hframes_cnt: int = 4, vframes_cnt: int = 4) -> void:
	if sprite == null or tex == null:
		return
	is_sheet_mode = true
	target_height_m = height_m
	# Preserve the hand-drawn 1px dark outlines on BW2 walk sheets without synthetic outline muddiness,
	# and render unshaded + ALPHA_CUT_DISCARD so character faces stay razor-sharp with zero shadow-map acne!
	sprite.texture = tex
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.50
	sprite.shaded = false
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.hframes = hframes_cnt
	sprite.vframes = vframes_cnt
	sprite.frame = 0
	var cell_h: float = maxf(1.0, float(tex.get_height()) / float(maxi(1, vframes_cnt)))
	sprite.pixel_size = height_m / cell_h
	# Anchor bottom feet cleanly on Y = 0 (trimming any empty transparent bottom rows)
	var trim_px: float = PixelArtEnforcer.compute_bottom_trim_px(sprite.texture, hframes_cnt, vframes_cnt, 0) if PixelArtEnforcer != null else 0.0
	_base_offset_y = (cell_h * 0.5) - trim_px
	sprite.centered = true
	sprite.offset = Vector2(0.0, _base_offset_y)
	sprite.position.y = 0.0
	if is_instance_valid(shadow_decal):
		var sc_w := clampf(height_m * 0.78, 0.78, 1.38)
		_shadow_base_scale = Vector2(sc_w, sc_w * 0.84)
		_apply_shadow_transform()
	_facing_row = 0
	_walk_frame_idx = 0
	_ensure_rim_ground_material()
	_apply_sheet_frame()
	_sync_occlusion_silhouette()


func enable_occlusion_silhouette(enabled: bool = true) -> void:
	## Adds a crisp depth-tested silhouette overlay so the player remains clearly visible
	## even when standing directly behind thick tree canopies, trunks, roofs, or cliffs!
	if not enabled:
		if is_instance_valid(occlusion_silhouette):
			occlusion_silhouette.visible = false
		return
	if not is_instance_valid(occlusion_silhouette):
		if _occlusion_shader_cache == null and ResourceLoader.exists(OCCLUSION_SILHOUETTE_SHADER_PATH):
			_occlusion_shader_cache = ResourceLoader.load(OCCLUSION_SILHOUETTE_SHADER_PATH) as Shader
		if _occlusion_shader_cache == null:
			return
		occlusion_silhouette = MeshInstance3D.new()
		occlusion_silhouette.name = "HD2DOcclusionSilhouette"
		_occlusion_quad = QuadMesh.new()
		_occlusion_quad.size = Vector2(1.0, 1.36)
		occlusion_silhouette.mesh = _occlusion_quad
		_occlusion_mat = ShaderMaterial.new()
		_occlusion_mat.shader = _occlusion_shader_cache
		_occlusion_mat.render_priority = 24
		occlusion_silhouette.material_override = _occlusion_mat
		occlusion_silhouette.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(occlusion_silhouette)
	occlusion_silhouette.visible = true
	_sync_occlusion_silhouette()


func _sync_occlusion_silhouette() -> void:
	if not is_instance_valid(occlusion_silhouette) or not occlusion_silhouette.visible:
		return
	if sprite == null or sprite.texture == null or _occlusion_mat == null or _occlusion_quad == null:
		return
	var tex := sprite.texture
	var hf: int = maxi(1, sprite.hframes)
	var vf: int = maxi(1, sprite.vframes)
	var cell_w: float = maxf(1.0, float(tex.get_width()) / float(hf))
	var cell_h: float = maxf(1.0, float(tex.get_height()) / float(vf))
	_occlusion_quad.size = Vector2(cell_w * sprite.pixel_size, cell_h * sprite.pixel_size)
	occlusion_silhouette.position = Vector3(
		sprite.position.x,
		sprite.position.y + sprite.offset.y * sprite.pixel_size,
		sprite.position.z
	)
	occlusion_silhouette.scale = sprite.scale
	var fr: int = clampi(sprite.frame, 0, hf * vf - 1)
	var col: int = fr % hf
	var row: int = fr / hf
	_occlusion_mat.set_shader_parameter("albedo_tex", tex)
	_occlusion_mat.set_shader_parameter("frame_uv_offset", Vector2(float(col) / float(hf), float(row) / float(vf)))
	_occlusion_mat.set_shader_parameter("frame_uv_scale", Vector2(1.0 / float(hf), 1.0 / float(vf)))
	_occlusion_mat.set_shader_parameter("flip_x", 1.0 if sprite.flip_h else 0.0)


func set_creature_texture(tex: Texture2D, height_m: float = 1.35, flip_h: bool = false, enable_breathing: bool = true, species_id_hint: String = "") -> void:
	if sprite == null or tex == null:
		return
	is_sheet_mode = false
	target_height_m = height_m
	_breathing_enabled = enable_breathing
	if is_instance_valid(pmd_controller):
		pmd_controller.configure_for_species(species_id_hint, enable_breathing)
	sprite.hframes = 1
	sprite.vframes = 1
	sprite.frame = 0
	# Cutouts already carry crisp unified 1px dark-tinted outlines & zero alpha halo!
	sprite.texture = tex
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.alpha_scissor_threshold = 0.50
	sprite.shaded = false
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.flip_h = flip_h
	var tex_h: float = maxf(1.0, float(tex.get_height()))
	var tex_w: float = maxf(1.0, float(tex.get_width()))
	sprite.pixel_size = height_m / tex_h
	# Anchor trimmed bottom-center paws squarely on ground plane Y = 0
	var trim_px: float = PixelArtEnforcer.compute_bottom_trim_px(tex, 1, 1, 0) if PixelArtEnforcer != null else 0.0
	_base_offset_y = (tex_h * 0.5) - trim_px
	sprite.centered = true
	sprite.offset = Vector2(0.0, _base_offset_y)
	sprite.position.y = 0.0
	if is_instance_valid(shadow_decal):
		var aspect := clampf(tex_w / tex_h, 0.76, 1.38)
		var sc_w := clampf(height_m * 0.96 * aspect, 0.84, 1.95)
		_shadow_base_scale = Vector2(sc_w, sc_w * 0.78)
		_apply_shadow_transform()
	_ensure_rim_ground_material()


func set_contact_shadow_style(scale_mult: Vector2, alpha_val: float = 0.94, lift_m: float = 0.0) -> void:
	shadow_scale_mult = scale_mult
	shadow_alpha_mult = clampf(alpha_val, 0.15, 1.0)
	hover_lift_m = maxf(0.0, lift_m)
	_apply_shadow_transform()


func set_vertical_hop(hop_m: float) -> void:
	_hop_y = maxf(0.0, hop_m)
	if sprite != null and is_sheet_mode:
		# Animate offset.y (not position.y) so floor ContactShadow stays planted!
		sprite.position.y = 0.0
		sprite.offset.y = _base_offset_y + (hover_lift_m + _hop_y) / maxf(0.001, sprite.pixel_size)
	_apply_shadow_transform()
	_sync_occlusion_silhouette()


func _apply_shadow_transform() -> void:
	if not is_instance_valid(shadow_decal):
		return
	var total_lift := maxf(0.0, hover_lift_m + _hop_y + _motion_lift_m)
	# Softly shrink and soften contact shadow with altitude so hovering/hopping sprites read with real depth!
	var lift_shrink := clampf(1.0 - total_lift * 0.55, 0.62, 1.0)
	var sx := _shadow_base_scale.x * shadow_scale_mult.x * lift_shrink
	var sy := _shadow_base_scale.y * shadow_scale_mult.y * lift_shrink
	shadow_decal.scale = Vector3(sx, sy, 1.0)
	if _shadow_mat != null:
		var lift_fade := clampf(1.0 - total_lift * 0.45, 0.52, 1.0)
		_shadow_mat.albedo_color = Color(_shadow_tint.r, _shadow_tint.g, _shadow_tint.b, clampf(shadow_alpha_mult * lift_fade, 0.20, 1.0))


func trigger_attack_lunge(facing_dir_xz: Vector2 = Vector2.RIGHT) -> void:
	if is_instance_valid(pmd_controller):
		pmd_controller.trigger_attack_lunge(facing_dir_xz)


func trigger_hit_feedback(from_dir_xz: Vector2 = Vector2.LEFT) -> void:
	if is_instance_valid(pmd_controller):
		pmd_controller.trigger_hit_feedback(from_dir_xz)
	trigger_flash(PMDSpriteController.WARM_WHITE_FLASH, PMDSpriteController.HIT_FLASH_SEC)


func set_facing_dir(dir_2d: Vector2) -> void:
	if not is_sheet_mode or dir_2d.length_squared() < 0.01:
		return
	if absf(dir_2d.x) > absf(dir_2d.y):
		_facing_row = 2 if dir_2d.x > 0.0 else 1
	else:
		_facing_row = 0 if dir_2d.y >= 0.0 else 3
	_apply_sheet_frame()


func update_walk(dir_2d: Vector2, is_moving: bool, is_running: bool, delta: float, wheel_phase := -1.0) -> void:
	if dir_2d.length_squared() > 0.01:
		set_facing_dir(dir_2d)
	if wheel_phase >= 0.0 and is_sheet_mode:
		_hop_y = 0.0
		var next := floori(wheel_phase) % 4
		if _walk_frame_idx != next:
			_walk_frame_idx = next
			_apply_sheet_frame()
	elif is_moving and is_sheet_mode:
		var fps := 9.5 if is_running else 6.5
		_walk_timer += delta * fps
		if _walk_timer >= 1.0:
			_walk_timer = fmod(_walk_timer, 1.0)
			_walk_frame_idx = (_walk_frame_idx + 1) % WALK_SEQUENCE.size()
			_apply_sheet_frame()
		_hop_y = absf(sin(_walk_timer * PI)) * (0.06 if is_running else 0.03)
	else:
		_walk_timer = 0.0
		if _walk_frame_idx != 0:
			_walk_frame_idx = 0
			_apply_sheet_frame()
		_hop_y = move_toward(_hop_y, 0.0, delta * 1.4)
	if sprite != null:
		sprite.position.y = 0.0
		sprite.offset.y = _base_offset_y + (hover_lift_m + _hop_y) / maxf(0.001, sprite.pixel_size)
	_apply_shadow_transform()
	_sync_occlusion_silhouette()


func trigger_flash(col: Color = Color(1.8, 1.8, 1.8, 1.0), dur: float = 0.14) -> void:
	_flash_col = col
	_flash_duration = maxf(0.001, dur)
	_flash_t = _flash_duration


func _apply_sheet_frame() -> void:
	if sprite == null or not is_sheet_mode:
		return
	var col_idx: int = WALK_SEQUENCE[_walk_frame_idx % WALK_SEQUENCE.size()]
	sprite.frame = clampi(_facing_row * sprite.hframes + col_idx, 0, sprite.hframes * sprite.vframes - 1)
	_sync_rim_ground_shader_params()
	_sync_occlusion_silhouette()


func _process(delta: float) -> void:
	if sprite == null:
		return
	_idle_t += delta
	var pmd_flash_w := 0.0
	if not is_sheet_mode and is_instance_valid(pmd_controller):
		pmd_controller.enabled = _breathing_enabled
		pmd_controller.step(delta)
		sprite.scale = pmd_controller.current_scale * pose_scale
		_motion_lift_m = pmd_controller.current_offset_3d.y
		var pixel := maxf(0.001, sprite.pixel_size)
		sprite.position = pmd_controller.current_offset_3d.snapped(Vector3.ONE * pixel)
		sprite.position.y = snappedf(hover_lift_m + _hop_y + _motion_lift_m, pixel)
		sprite.offset.y = _base_offset_y
		pmd_flash_w = pmd_controller.current_flash_weight
		if is_instance_valid(shadow_decal):
			shadow_decal.position = Vector3(sprite.position.x, 0.022, sprite.position.z + 0.10)
			_apply_shadow_transform()
	elif sprite != null and is_sheet_mode:
		sprite.position.y = 0.0
		sprite.offset.y = _base_offset_y + (hover_lift_m + _hop_y) / maxf(0.001, sprite.pixel_size)
	_sync_occlusion_silhouette()
	if _flash_t > 0.0:
		_flash_t = maxf(0.0, _flash_t - delta)
		var w := maxf(pmd_flash_w, clampf(_flash_t / PMDSpriteController.HIT_FLASH_SEC, 0.0, 1.0))
		sprite.modulate = base_modulate.lerp(_flash_col, w)
	elif pmd_flash_w > 0.0:
		sprite.modulate = base_modulate.lerp(pmd_controller.current_flash_color, pmd_flash_w)
	else:
		sprite.modulate = base_modulate
	_sync_rim_ground_shader_params()
	_sync_external_shader()
