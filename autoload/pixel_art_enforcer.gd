extends Node

## Global Pixel-Art & Stepped-Cel Rendering Enforcer Autoload
## (res://autoload/pixel_art_enforcer.gd).
##
## Guarantees TEXTURE_FILTER_NEAREST on all 2D/UI CanvasItems, Sprite3D/AnimatedSprite3D
## billboards, 3D MeshInstance3D materials, and SubViewports, eliminates smooth plastic
## 3D gloss (DIFFUSE_TOON + SPECULAR_DISABLED + roughness = 1.0) globally at runtime,
## and attaches the Gen 5 screen-space pixelation & dark-outline post-process pass to
## 3D HD-2D stages below all 2D HUD/Dialogue CanvasLayers (layer = -1).

const GEN5_PIXEL_OUTLINE_SHADER_PATH: String = "res://shaders/gen5_pixel_outline_post.gdshader"
const DEFAULT_GEN5_TARGET_WIDTH: float = 480.0
const DEFAULT_OUTLINE_THRESHOLD: float = 0.16
const DEFAULT_OUTLINE_STRENGTH: float = 0.45
const MAX_PIXEL_OUTLINE_LAYER: int = 1
const MIN_UI_CANVAS_LAYER: int = 10

const _PROTECTED_UI_LAYER_TOKENS: PackedStringArray = [
	"battlehud", "dialogue", "hudtoast", "worldmap", "pausemenu", "amberbox", "storagebox",
]

var gen5_pixel_outline_enabled: bool = true
var _gen5_outline_shader: Shader = null
var _fallback_pixel_tex: ImageTexture = null
var _shadow_tex: ImageTexture = null
var _bottom_trim_cache: Dictionary = {}

const _SKIP_SHADOW_NAME_TOKENS: PackedStringArray = [
	"shadow", "flame", "fire", "halo", "glow", "glint", "alert", "excl",
	"keycap", "emote", "antic", "spark", "star", "aura", "pad", "tuft",
	"grass", "leaf", "cloud", "sky", "fog", "beam", "clash", "crater",
	"ripple", "bobber", "water", "banner", "poster", "portrait", "frame",
	"aquarium", "swimmer", "fish", "bird", "glider", "ptero", "soaring",
]


func _ready() -> void:
	# Enforce on everything already in the tree, plus every future node that loads
	get_tree().node_added.connect(_enforce_on_node)
	_walk_and_enforce(get_tree().root)


func compute_aspect_matched_resolution(target_width: float = DEFAULT_GEN5_TARGET_WIDTH) -> Vector2:
	## Computes square-pixel Gen 5 target resolution matching the active viewport aspect ratio
	## (480x300 on Amber Epoch's 16:10 384x240 viewport; 480x270 on 16:9).
	var vp := get_viewport()
	var vp_size := vp.get_visible_rect().size if vp != null else Vector2(384.0, 240.0)
	var aspect := vp_size.x / maxf(1.0, vp_size.y)
	var h := maxf(120.0, roundf(target_width / maxf(0.5, aspect)))
	return Vector2(target_width, h)


func attach_landscape_pass(stage: Node, strength: float = 1.0) -> void:
	var layer := attach_gen5_pixel_outline_pass(stage)
	if layer != null:
		var rect := layer.get_node("Gen5PixelOutlineRect") as ColorRect
		(rect.material as ShaderMaterial).set_shader_parameter("field_lens", strength)


func attach_gen5_pixel_outline_pass(
	stage_node: Node,
	target_resolution: Vector2 = Vector2.ZERO,
	outline_threshold: float = DEFAULT_OUTLINE_THRESHOLD,
	outline_strength: float = DEFAULT_OUTLINE_STRENGTH,
	canvas_layer_index: int = -1
) -> CanvasLayer:
	## Attaches a full-screen nearest-neighbor Gen 5 pixelation + dark-ink edge-outline pass
	## at layer = -1 (strictly AFTER Camera3D renders and BEFORE all 2D UI/HUD CanvasLayers).
	if not is_instance_valid(stage_node):
		return null
	if _gen5_outline_shader == null and ResourceLoader.exists(GEN5_PIXEL_OUTLINE_SHADER_PATH):
		_gen5_outline_shader = ResourceLoader.load(GEN5_PIXEL_OUTLINE_SHADER_PATH) as Shader
	if _gen5_outline_shader == null:
		return null

	var res := target_resolution if (target_resolution.x > 0.0 and target_resolution.y > 0.0) else compute_aspect_matched_resolution()
	# Strictly lock pixel-snap post-process layer <= 1 (default -1), guaranteed below all UI CanvasLayers (layer >= 10)
	var safe_layer := clampi(canvas_layer_index, -1, MAX_PIXEL_OUTLINE_LAYER)
	var existing := stage_node.get_node_or_null("Gen5PixelOutlineLayer") as CanvasLayer
	if existing != null:
		existing.layer = safe_layer
		existing.visible = gen5_pixel_outline_enabled
		var ex_rect := existing.get_node_or_null("Gen5PixelOutlineRect") as ColorRect
		if ex_rect != null and ex_rect.material is ShaderMaterial:
			var sm := ex_rect.material as ShaderMaterial
			sm.set_shader_parameter("target_resolution", res)
			sm.set_shader_parameter("outline_threshold", outline_threshold)
			sm.set_shader_parameter("outline_strength", outline_strength)
		return existing

	var cl := CanvasLayer.new()
	cl.name = "Gen5PixelOutlineLayer"
	cl.layer = safe_layer
	cl.visible = gen5_pixel_outline_enabled
	cl.add_to_group("gen5_pixel_outline_layers")

	var smat := ShaderMaterial.new()
	smat.shader = _gen5_outline_shader
	smat.set_shader_parameter("target_resolution", res)
	smat.set_shader_parameter("outline_threshold", outline_threshold)
	smat.set_shader_parameter("outline_strength", outline_strength)

	var rect := ColorRect.new()
	rect.name = "Gen5PixelOutlineRect"
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.color = Color.WHITE
	rect.material = smat
	cl.add_child(rect)

	stage_node.add_child(cl)
	return cl


func set_gen5_pixel_outline_enabled(enabled: bool) -> void:
	gen5_pixel_outline_enabled = enabled
	for n in get_tree().get_nodes_in_group("gen5_pixel_outline_layers"):
		if n is CanvasLayer:
			(n as CanvasLayer).visible = enabled


func set_gen5_pixel_outline_params(
	target_resolution: Vector2,
	outline_threshold: float = DEFAULT_OUTLINE_THRESHOLD,
	outline_strength: float = DEFAULT_OUTLINE_STRENGTH
) -> void:
	for n in get_tree().get_nodes_in_group("gen5_pixel_outline_layers"):
		if n is CanvasLayer:
			var rect := (n as CanvasLayer).get_node_or_null("Gen5PixelOutlineRect") as ColorRect
			if rect != null and rect.material is ShaderMaterial:
				var sm := rect.material as ShaderMaterial
				sm.set_shader_parameter("target_resolution", target_resolution)
				sm.set_shader_parameter("outline_threshold", outline_threshold)
				sm.set_shader_parameter("outline_strength", outline_strength)


func _walk_and_enforce(node: Node) -> void:
	_enforce_on_node(node)
	for child in node.get_children():
		_walk_and_enforce(child)


func uses_native_text_filter(node: Node) -> bool:
	return node is Label or node is RichTextLabel or node is LineEdit or node is TextEdit or node is TabBar or (node is Button and node.icon == null)


func _enforce_on_node(node: Node) -> void:
	# 0. Keep pixel-snap CanvasLayers <= 1 and protected UI CanvasLayers >= 10
	if node is CanvasLayer:
		var cl := node as CanvasLayer
		var cl_low := cl.name.to_lower()
		if cl_low == "gen5pixeloutlinelayer" or cl.is_in_group("gen5_pixel_outline_layers"):
			if cl.layer > MAX_PIXEL_OUTLINE_LAYER:
				cl.layer = MAX_PIXEL_OUTLINE_LAYER
		else:
			var is_ui_layer := cl.is_in_group("overworld_hud") or cl.is_in_group("ui_hud")
			if not is_ui_layer:
				for tok in _PROTECTED_UI_LAYER_TOKENS:
					if cl_low.contains(tok):
						is_ui_layer = true
						break
			if is_ui_layer and cl.layer < MIN_UI_CANVAS_LAYER:
				cl.layer = MIN_UI_CANVAS_LAYER

	# 1. Force crisp nearest-neighbor on all 2D pixel-art/UI containers & icons, while allowing
	#    pure native-DPI text nodes (Label, RichTextLabel, LineEdit, TextEdit, TabBar, and text-only
	#    Buttons with no pixel-art icon) smooth linear glyph sampling so antialiased TrueType
	#    typography stays razor-crisp at 720p/1080p/4K without pixel shimmer or blurring pixel icons.
	if uses_native_text_filter(node):
		(node as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	elif node is CanvasItem:
		(node as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	# 2. Force crisp nearest-neighbor on 3D billboards/sprites & auto-ground upright props/actors
	elif node is SpriteBase3D:
		(node as SpriteBase3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		if node is Sprite3D and node.name != "ContactShadow":
			call_deferred("_ground_sprite_3d_deferred", node.get_instance_id())

	# 3. Kill plastic 3D gloss & blurry textures on all 3D meshes
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		_enforce_3d_materials(mi)
		call_deferred("_enforce_3d_materials_deferred", mi.get_instance_id())

	# 4. Ensure any SubViewport renders with nearest filtering & zero MSAA
	elif node is SubViewport:
		var sv := node as SubViewport
		sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		sv.msaa_3d = Viewport.MSAA_DISABLED
		sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED


func _get_contact_shadow_texture() -> ImageTexture:
	if _shadow_tex != null:
		return _shadow_tex

	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(16):
			var dx := (x - 7.5) / 7.5
			var dy := (y - 7.5) / 7.5
			var dist := dx * dx + dy * dy
			if dist <= 0.85:
				img.set_pixel(x, y, Color(0.04, 0.02, 0.06, 0.62))
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))

	_shadow_tex = ImageTexture.create_from_image(img)
	return _shadow_tex


func compute_bottom_trim_px(tex: Texture2D, hframes: int = 1, vframes: int = 1, frame_row: int = 0) -> float:
	## Scans bottom transparent rows of a sprite texture (or sprite-sheet row) so paws/feet
	## touch Y = 0.0 instead of hovering on empty canvas padding.
	if tex == null:
		return 0.0
	var hf := maxi(1, hframes)
	var vf := maxi(1, vframes)
	var row := clampi(frame_row, 0, vf - 1)
	var key := "%d_%dx%d_r%d" % [tex.get_rid().get_id(), hf, vf, row]
	if _bottom_trim_cache.has(key):
		return float(_bottom_trim_cache[key])

	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		_bottom_trim_cache[key] = 0.0
		return 0.0
	if img.is_compressed():
		img = img.duplicate() as Image
		img.decompress()

	var w := img.get_width()
	var h := img.get_height()
	var cell_h := maxi(1, h / vf)
	var y_start := row * cell_h
	var y_end := mini(h - 1, y_start + cell_h - 1)
	var lowest_opaque_y := y_end
	var found := false
	for y in range(y_end, y_start - 1, -1):
		for x in range(w):
			if img.get_pixel(x, y).a >= 0.20:
				lowest_opaque_y = y
				found = true
				break
		if found:
			break

	var trim_px := float(y_end - lowest_opaque_y) if found else 0.0
	if _bottom_trim_cache.size() >= 512:
		_bottom_trim_cache.clear()
	_bottom_trim_cache[key] = trim_px
	return trim_px


func anchor_sprite_3d_to_floor(sprite: Sprite3D) -> float:
	## Bottom-anchors a Sprite3D via offset.y (trimming empty bottom transparent rows)
	## so position.y = 0.0 places its paws/feet flush on the floor plane.
	if not is_instance_valid(sprite) or sprite.texture == null:
		return 0.0
	var vf := maxi(1, sprite.vframes)
	var hf := maxi(1, sprite.hframes)
	var frame_h := float(sprite.texture.get_height()) / float(vf)
	var row := clampi(sprite.frame_coords.y, 0, vf - 1) if vf > 1 else 0
	var trim_px := compute_bottom_trim_px(sprite.texture, hf, vf, row)
	var base_off_y := (frame_h * 0.5) - trim_px
	sprite.centered = true
	sprite.offset = Vector2(sprite.offset.x, base_off_y)
	sprite.set_meta("floor_base_offset_y", base_off_y)
	return base_off_y


func ground_sprite_3d(sprite: Sprite3D, shadow_scale_mult: float = 1.6) -> void:
	_ground_sprite_3d(sprite, shadow_scale_mult)


func _ground_sprite_3d(sprite: Sprite3D, shadow_scale_mult: float = 1.6) -> void:
	if not is_instance_valid(sprite) or sprite.name == "ContactShadow":
		return
	# 1. Keep upright relative to the floor (prevents tilted "floating card" look)
	sprite.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y

	# 2. Bottom-anchor offset.y with transparent-row trim when centered & un-offset
	if sprite.texture != null and sprite.centered and is_zero_approx(sprite.offset.y):
		anchor_sprite_3d_to_floor(sprite)

	# 3. Avoid duplicating shadows
	if sprite.has_node("ContactShadow"):
		return

	# 4. Drop a flat pixel oval shadow directly onto the floor plane (stays planted when offset.y bobs/jumps!)
	var shadow := Sprite3D.new()
	shadow.name = "ContactShadow"
	shadow.set_meta("no_contact_shadow", true)
	shadow.texture = _get_contact_shadow_texture()
	shadow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	shadow.axis = Vector3.AXIS_Y # Lies completely flat on the ground
	shadow.pixel_size = maxf(0.008, sprite.pixel_size * shadow_scale_mult)
	shadow.position = Vector3(0.0, 0.02, 0.0) # Planted at floor level (just above stone to prevent Z-fighting)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.set_meta("has_contact_shadow", true)
	sprite.add_child(shadow)


func _ground_sprite_3d_deferred(node_id: int) -> void:
	var obj := instance_from_id(node_id)
	if not is_instance_valid(obj) or not (obj is Sprite3D):
		return
	var sp := obj as Sprite3D
	if _should_auto_ground_sprite(sp):
		_ground_sprite_3d(sp)


func _should_auto_ground_sprite(sprite: Sprite3D) -> bool:
	if sprite.name == "ContactShadow" or sprite.has_node("ContactShadow"):
		return false
	if bool(sprite.get_meta("no_contact_shadow", false)) or bool(sprite.get_meta("has_contact_shadow", false)):
		return false
	# Skip flat ground decals, spherical UI/particle/star billboards, wall-mounted flat sprites, depth-ignored prompts, or translucent FX
	if sprite.axis != Vector3.AXIS_Z:
		return false
	if sprite.billboard != BaseMaterial3D.BILLBOARD_FIXED_Y:
		return false
	if sprite.no_depth_test or sprite.modulate.a < 0.85 or sprite.texture == null:
		return false
	# Skip sprites already owned by HD2DSpriteBillboard (which renders its own shadow_decal)
	var parent := sprite.get_parent()
	if parent != null:
		if parent is HD2DSpriteBillboard:
			return false
		if parent.get_node_or_null("ShadowDecal") != null or parent.get_node_or_null("ContactShadow") != null:
			return false
		var p_low := parent.name.to_lower()
		for tok in _SKIP_SHADOW_NAME_TOKENS:
			if p_low.contains(tok):
				return false
	var n_low := sprite.name.to_lower()
	if n_low.begins_with("char3d_") or n_low.begins_with("creature3d_"):
		return false
	for tok in _SKIP_SHADOW_NAME_TOKENS:
		if n_low.contains(tok):
			return false
	return true


func _enforce_3d_materials_deferred(node_id: int) -> void:
	var obj := instance_from_id(node_id)
	if is_instance_valid(obj) and obj is MeshInstance3D:
		_enforce_3d_materials(obj as MeshInstance3D)


func _enforce_3d_materials(mesh_node: MeshInstance3D) -> void:
	if mesh_node.material_override is BaseMaterial3D:
		_style_material(mesh_node.material_override as BaseMaterial3D)
	if mesh_node.material_overlay is BaseMaterial3D:
		_style_material(mesh_node.material_overlay as BaseMaterial3D)

	if mesh_node.mesh == null:
		return

	for i in range(mesh_node.mesh.get_surface_count()):
		var mat := mesh_node.get_active_material(i)
		if mat is BaseMaterial3D:
			_style_material(mat as BaseMaterial3D)


func _get_pixel_grain_texture() -> ImageTexture:
	if _fallback_pixel_tex != null:
		return _fallback_pixel_tex

	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4042026
	for y in range(16):
		for x in range(16):
			# Subtle 3-tone pixel dither + faint mortar seam on edges
			var v := rng.randf_range(0.84, 1.0)
			if x == 0 or y == 0:
				v *= 0.78
			img.set_pixel(x, y, Color(v, v, v, 1.0))

	_fallback_pixel_tex = ImageTexture.create_from_image(img)
	return _fallback_pixel_tex


func _style_material(mat: BaseMaterial3D) -> void:
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness = 1.0

	# Automatically break up opaque flat untextured 3D primitives with pixel grain
	if mat is StandardMaterial3D:
		var smat := mat as StandardMaterial3D
		if smat.albedo_texture == null and not smat.emission_enabled and smat.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			smat.albedo_texture = _get_pixel_grain_texture()
			smat.uv1_triplanar = true
			smat.uv1_scale = Vector3(0.5, 0.5, 0.5)
