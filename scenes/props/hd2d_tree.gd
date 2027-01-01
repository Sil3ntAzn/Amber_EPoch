class_name HD2DTree
extends Node3D

## Reusable Handcrafted HD-2D Pixel-Art Tree Prop (res://scenes/props/HD2DTree.tscn).
## Replaces primitive 3D cylinder/box trees with multi-layered, depth-offset pixel-art Sprite3D
## canopies featuring crisp 1px dark outlines, full directional shading & shadow casting,
## ALPHA_CUT_OPAQUE_PREPASS, and gentle ShaderMaterial vertex wind sway.

const SWAY_SHADER_PATH: String = "res://shaders/hd2d_foliage_sway.gdshader"
const FOLIAGE_DIR: String = "res://assets/props/hd2d_foliage/"

@export_enum("cycad_palm", "triassic_pine", "triassic_broadleaf") var tree_style: String = "cycad_palm"
@export_range(0.75, 1.65, 0.01) var tree_scale: float = 1.0
@export var yaw_deg: float = 0.0
@export var flip_x: bool = false
@export var sway_phase: float = 0.0
@export var tint_color: Color = Color.WHITE
@export var cast_shadows: bool = true

var _fade_materials: Array[ShaderMaterial] = []

static var _sway_shader_cache: Shader = null


func get_fade_materials() -> Array[ShaderMaterial]:
	return _fade_materials


func _ready() -> void:
	rebuild()


static func _get_sway_shader() -> Shader:
	if _sway_shader_cache == null and ResourceLoader.exists(SWAY_SHADER_PATH):
		_sway_shader_cache = ResourceLoader.load(SWAY_SHADER_PATH) as Shader
	return _sway_shader_cache


static func _load_tex(fname: String) -> Texture2D:
	var full := FOLIAGE_DIR + fname
	return HD2DEnvironment.load_pixel_tex(full)


static func spawn_tree(
	style: String,
	world_pos: Vector3,
	base_scale: float = 1.0,
	seed_idx: int = 0,
	custom_tint: Color = Color.WHITE,
	with_shadows: bool = true
) -> HD2DTree:
	var tree := HD2DTree.new()
	tree.name = "HD2DTree_%s_%d" % [style, seed_idx]
	tree.position = world_pos
	tree.tree_style = style

	# Deterministic organic variation (0.90x - 1.25x scale, slight Y rotation, flip, subtle tint)
	var h: int = absi(hash(Vector3i(roundi(world_pos.x * 32.0), seed_idx, roundi(world_pos.z * 32.0))))
	var scale_var := lerpf(0.90, 1.25, float(h % 100) / 99.0)
	tree.tree_scale = base_scale * scale_var
	tree.yaw_deg = lerpf(-13.0, 13.0, float((h / 7) % 100) / 99.0)
	tree.flip_x = ((h / 13) % 2) == 1
	tree.sway_phase = float(h % 628) * 0.01
	tree.cast_shadows = with_shadows

	if custom_tint != Color.WHITE:
		tree.tint_color = custom_tint.lerp(Color("#88aa9e") * custom_tint, 0.32 * float(h % 41) / 40.0)
	else:
		var warm_shift := lerpf(-0.04, 0.05, float((h / 23) % 100) / 99.0)
		tree.tint_color = Color(
			clampf(1.0 + warm_shift, 0.90, 1.06),
			clampf(1.0 + warm_shift * 0.4, 0.92, 1.05),
			clampf(1.0 - warm_shift * 0.5, 0.90, 1.05),
			1.0
		)
	return tree


func rebuild() -> void:
	for ch in get_children():
		ch.queue_free()
	_fade_materials.clear()

	rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	var sc := clampf(tree_scale, 0.5, 2.5)
	var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	match tree_style:
		"triassic_pine":
			_build_layered_tree(
				"triassic_pine_trunk.png",
				"triassic_pine_canopy_back.png",
				"triassic_pine_canopy_mid.png",
				"triassic_pine_canopy_front.png",
				sc,
				shadow_mode,
				2.40,
				3.45,
				1.38
			)
		"triassic_broadleaf":
			_build_layered_tree(
				"triassic_pine_trunk.png",
				"triassic_broadleaf_canopy_back.png",
				"triassic_broadleaf_canopy_mid.png",
				"triassic_broadleaf_canopy_front.png",
				sc,
				shadow_mode,
				2.25,
				3.15,
				1.32
			)
		_:
			_build_cycad_palm(sc, shadow_mode)

	# Grounded dappled canopy shadow + soft grass/fern tufts blending tree trunk cleanly into meadow!
	var sh_w := (2.65 if tree_style != "cycad_palm" else 2.35) * sc
	var sh_d := (1.85 if tree_style != "cycad_palm" else 1.65) * sc
	HD2DEnvironment.add_ground_shadow_decal(self, Vector3(0.0, 0.015, 0.05), Vector2(sh_w, sh_d), 0.58)
	var tuft_tex := HD2DEnvironment.load_pixel_tex("res://assets/props/meadow_scatter/meadow_ferns_a.png")
	if tuft_tex == null:
		tuft_tex = HD2DEnvironment.get_seam_grass_tuft_tex(0)
	if tuft_tex != null:
		for toff in [Vector3(-0.36 * sc, 0.0, 0.16 * sc), Vector3(0.38 * sc, 0.0, 0.12 * sc)]:
			var tsp := Sprite3D.new()
			tsp.name = "TrunkBaseGrassTuft"
			tsp.texture = tuft_tex
			tsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			tsp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
			tsp.alpha_scissor_threshold = 0.50
			tsp.shaded = true
			tsp.double_sided = true
			tsp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tsp.flip_h = (toff.x > 0.0)
			var th_t := maxf(1.0, float(tuft_tex.get_height()))
			tsp.pixel_size = (0.44 * sc) / th_t
			tsp.offset = Vector2(0.0, th_t * 0.44)
			tsp.position = toff
			add_child(tsp)


func _build_cycad_palm(sc: float, shadow_mode: GeometryInstance3D.ShadowCastingSetting) -> void:
	# 1. Grounded prehistoric cycad trunk + golden-amber seed cone
	var trunk_tex := _load_tex("cycad_trunk.png")
	if trunk_tex != null:
		var trunk := _make_layer_sprite("CycadTrunk", trunk_tex, 2.38 * sc, Vector3(0.0, 0.0, 0.0), shadow_mode, false, 0.0)
		add_child(trunk)

	# 2. Three depth-staggered swaying pinnate frond layers (back -> front -> sunlit crown)
	var back_tex := _load_tex("cycad_fronds_back.png")
	if back_tex != null:
		var sp_back := _make_layer_sprite("FrondsBack", back_tex, 2.08 * sc, Vector3(0.0, 0.96 * sc, -0.22 * sc), shadow_mode, true, 0.065, sway_phase + 0.0, Color(0.90, 0.94, 0.90))
		add_child(sp_back)

	var front_tex := _load_tex("cycad_fronds_front.png")
	if front_tex != null:
		var sp_front := _make_layer_sprite("FrondsFront", front_tex, 2.18 * sc, Vector3(0.0, 1.02 * sc, 0.16 * sc), shadow_mode, true, 0.095, sway_phase + 1.15, Color.WHITE)
		add_child(sp_front)

	var top_tex := _load_tex("cycad_fronds_top.png")
	if top_tex != null:
		var sp_top := _make_layer_sprite("FrondsTop", top_tex, 1.68 * sc, Vector3(0.0, 1.48 * sc, 0.28 * sc), shadow_mode, true, 0.115, sway_phase + 2.3, Color(1.04, 1.02, 0.96))
		add_child(sp_top)

	# Warm golden-amber prehistoric seed cone Sprite3D cutout peeking cleanly from the heart of the cycad crown!
	# (Zero raw SphereMesh primitives — crisp 1px dark-outlined pixel art!)
	var cone_tex := HD2DEnvironment.get_cycad_amber_cone_tex()
	if cone_tex != null:
		var cone := Sprite3D.new()
		cone.name = "CycadAmberCone"
		cone.texture = cone_tex
		cone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		cone.shaded = true
		cone.double_sided = true
		cone.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		cone.alpha_scissor_threshold = 0.50
		cone.cast_shadow = shadow_mode
		var cth := maxf(1.0, float(cone_tex.get_height()))
		cone.pixel_size = (0.42 * sc) / cth
		cone.offset = Vector2(0.0, cth * 0.44)
		cone.position = Vector3(0.0, 1.56 * sc, 0.30 * sc)
		add_child(cone)


func _build_layered_tree(
	trunk_fname: String,
	back_fname: String,
	mid_fname: String,
	front_fname: String,
	sc: float,
	shadow_mode: GeometryInstance3D.ShadowCastingSetting,
	trunk_h_m: float,
	canopy_h_m: float,
	canopy_y_m: float
) -> void:
	var trunk_tex := _load_tex(trunk_fname)
	if trunk_tex != null:
		add_child(_make_layer_sprite("TreeTrunk", trunk_tex, trunk_h_m * sc, Vector3(0.0, 0.0, 0.0), shadow_mode, false, 0.0))

	var back_tex := _load_tex(back_fname)
	if back_tex != null:
		add_child(_make_layer_sprite("CanopyBack", back_tex, canopy_h_m * sc, Vector3(0.0, (canopy_y_m - 0.12) * sc, -0.28 * sc), shadow_mode, true, 0.055, sway_phase + 0.0, Color(0.88, 0.93, 0.90)))

	var mid_tex := _load_tex(mid_fname)
	if mid_tex != null:
		add_child(_make_layer_sprite("CanopyMid", mid_tex, (canopy_h_m * 0.94) * sc, Vector3(0.0, canopy_y_m * sc, 0.04 * sc), shadow_mode, true, 0.080, sway_phase + 1.1, Color.WHITE))

	var front_tex := _load_tex(front_fname)
	if front_tex != null:
		add_child(_make_layer_sprite("CanopyFront", front_tex, (canopy_h_m * 0.80) * sc, Vector3(0.0, (canopy_y_m + 0.18) * sc, 0.30 * sc), shadow_mode, true, 0.105, sway_phase + 2.2, Color(1.04, 1.03, 0.98)))


func _make_layer_sprite(
	node_name: String,
	tex: Texture2D,
	target_h_m: float,
	local_pos: Vector3,
	shadow_mode: GeometryInstance3D.ShadowCastingSetting,
	with_sway: bool,
	sway_amp: float = 0.08,
	phase: float = 0.0,
	layer_tint: Color = Color.WHITE
) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.name = node_name
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = true
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.50
	sp.cast_shadow = shadow_mode
	sp.flip_h = flip_x
	var tex_h := maxf(1.0, float(tex.get_height()))
	sp.pixel_size = target_h_m / tex_h
	sp.offset = Vector2(0.0, tex_h * 0.48)
	sp.position = local_pos
	var final_tint := Color(
		tint_color.r * layer_tint.r,
		tint_color.g * layer_tint.g,
		tint_color.b * layer_tint.b,
		1.0
	)
	sp.modulate = final_tint

	var sh := _get_sway_shader()
	if sh != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("albedo_tex", tex)
		sm.set_shader_parameter("tint_color", final_tint)
		sm.set_shader_parameter("sway_speed", 1.55)
		sm.set_shader_parameter("sway_strength", sway_amp if with_sway else 0.0)
		sm.set_shader_parameter("phase_offset", phase)
		sm.set_shader_parameter("anchor_bottom", 1.0)
		sm.set_shader_parameter("occlude_fade_strength", 0.82 if with_sway else 0.68)
		sp.material_override = sm
		_fade_materials.append(sm)
	return sp
