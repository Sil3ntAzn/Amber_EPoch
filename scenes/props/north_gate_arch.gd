class_name NorthGateArch
extends Node3D

## Handcrafted HD-2D Fossil-Stone & Amber Gatehouse Arch (res://scenes/props/NorthGateArch.tscn).
## Built purely from depth-staggered crisp pixel-art Sprite3D layers (ZERO BoxMesh, TorusMesh,
## CylinderMesh, or SphereMesh primitives!) with TEXTURE_FILTER_NEAREST, directional shading,
## shadow casting, ALPHA_CUT_OPAQUE_PREPASS, glowing carved Amber Crest runes, and a warm
## OmniLight3D nestled behind the keystone illuminating the cobblestones and passing characters.

const ARCH_DIR: String = "res://assets/props/hd2d_architecture/"
const FRONT_TEX_PATH: String = ARCH_DIR + "north_gate_arch_front.png"
const BACK_TEX_PATH: String = ARCH_DIR + "north_gate_arch_back.png"
const EMISSIVE_TEX_PATH: String = ARCH_DIR + "north_gate_arch_emissive.png"
const PTEROSAUR_TEX_PATH: String = ARCH_DIR + "gate_perched_pterosaur.png"
const FERN_TEX_PATH: String = ARCH_DIR + "gate_triassic_fern.png"
const FLOWER_TEX_PATH: String = ARCH_DIR + "gate_wildflower_cluster.png"
const SHADOW_TEX_PATH: String = "res://assets/props/starter_contact_shadow.png"

@export_range(3.6, 6.2, 0.05) var arch_height_m: float = 4.80
@export_range(0.18, 0.72, 0.02) var masonry_depth_m: float = 0.50
@export var cast_shadows: bool = true

var _emissive_sprite: Sprite3D = null
var _keystone_light: OmniLight3D = null
var _pterosaur_node: Sprite3D = null
var _pterosaur_base_pos: Vector3 = Vector3.ZERO
var _dusk_factor: float = 0.0
var _pulse_t: float = 0.0


func _ready() -> void:
	add_to_group("hd2d_north_gate_arch")
	add_to_group("route_1_archway")
	rebuild()


func rebuild() -> void:
	for ch in get_children():
		ch.queue_free()
	_emissive_sprite = null
	_keystone_light = null
	_pterosaur_node = null

	var front_tex := HD2DEnvironment.load_pixel_tex(FRONT_TEX_PATH)
	var back_tex := HD2DEnvironment.load_pixel_tex(BACK_TEX_PATH)
	var emissive_tex := HD2DEnvironment.load_pixel_tex(EMISSIVE_TEX_PATH)
	if front_tex == null:
		push_warning("[NorthGateArch] Missing front texture at %s" % FRONT_TEX_PATH)
		return

	var shadow_mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tex_h := maxf(1.0, float(front_tex.get_height()))
	var px_sz := arch_height_m / tex_h
	var half_depth := masonry_depth_m * 0.5

	# 1. Rear Masonry Thickness Layer (depth-staggered behind front face for real 3D stonework depth!)
	if back_tex != null:
		var back_sp := _make_arch_sprite("GateArchBackLayer", back_tex, px_sz, Vector3(0.0, 0.0, -half_depth), shadow_mode, true, Color(0.84, 0.85, 0.90))
		add_child(back_sp)
		var mid_sp := _make_arch_sprite("GateArchMidLayer", back_tex, px_sz, Vector3(0.0, 0.0, 0.0), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, true, Color(0.91, 0.91, 0.94))
		add_child(mid_sp)

	# 2. Front Weathered Basalt Masonry, Bronze Ammonite Spiral Medallions, Clinging Ivy & Raised Amber Crest
	var front_sp := _make_arch_sprite("GateArchFrontLayer", front_tex, px_sz, Vector3(0.0, 0.0, half_depth), shadow_mode, true, Color.WHITE)
	add_child(front_sp)

	# 3. Glowing Raised Amber Crest & Bronze-Amber Pillar Inlays (unshaded crisp Sprite3D accent)
	if emissive_tex != null:
		_emissive_sprite = _make_arch_sprite("GateArchEmissiveRunes", emissive_tex, px_sz, Vector3(0.0, 0.0, half_depth + 0.024), GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, false, Color(1.0, 0.92, 0.68, 0.88))
		_emissive_sprite.add_to_group("hd2d_dusk_emissive")
		add_child(_emissive_sprite)

	# 4. Warm Amber-Gold OmniLight3D (#FFB347, light_energy=0.82 daytime) bouncing softly off carved stone!
	_keystone_light = OmniLight3D.new()
	_keystone_light.name = "KeystoneAmberLight"
	_keystone_light.add_to_group("hd2d_dusk_light")
	_keystone_light.position = Vector3(0.0, arch_height_m * 0.80, half_depth + 0.34)
	_keystone_light.light_color = Color(1.0, 0.702, 0.278) # #FFB347
	_keystone_light.light_energy = 0.82
	_keystone_light.omni_range = 6.2
	_keystone_light.omni_attenuation = 1.50
	_keystone_light.shadow_enabled = false
	add_child(_keystone_light)

	# 5. Perched Triassic Baby Pterosaur (PterosaurAmbientNode) atop the upper right battlement!
	var ptero_tex := HD2DEnvironment.load_pixel_tex(PTEROSAUR_TEX_PATH)
	if ptero_tex != null:
		_pterosaur_node = Sprite3D.new()
		_pterosaur_node.name = "PterosaurAmbientNode"
		_pterosaur_node.texture = ptero_tex
		_pterosaur_node.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_pterosaur_node.shaded = true
		_pterosaur_node.double_sided = true
		_pterosaur_node.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		_pterosaur_node.alpha_scissor_threshold = 0.50
		_pterosaur_node.cast_shadow = shadow_mode
		_pterosaur_node.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		var pt_h := maxf(1.0, float(ptero_tex.get_height()))
		_pterosaur_node.pixel_size = 0.96 / pt_h
		_pterosaur_node.offset = Vector2(0.0, pt_h * 0.44)
		_pterosaur_base_pos = Vector3(arch_height_m * 0.445, arch_height_m * 0.858, half_depth + 0.05)
		_pterosaur_node.position = _pterosaur_base_pos
		add_child(_pterosaur_node)

	# 6. Grounded Dark Contact Shadows (Sprite3D decals, zero primitive MeshInstance3D!) & Lush Pillar Foliage
	var pillar_x := arch_height_m * 0.475
	var sh_tex := HD2DEnvironment.load_pixel_tex(SHADOW_TEX_PATH)
	if sh_tex == null:
		sh_tex = HD2DEnvironment.load_pixel_tex("res://assets/props/ground_shadow_decal.png")
	var fern_tex := HD2DEnvironment.load_pixel_tex(FERN_TEX_PATH)
	var flower_tex := HD2DEnvironment.load_pixel_tex(FLOWER_TEX_PATH)
	for side_x: float in [-pillar_x, pillar_x]:
		var side_tag := "L" if side_x < 0.0 else "R"
		if sh_tex != null:
			var sh := Sprite3D.new()
			sh.name = "PillarShadow_%s" % side_tag
			sh.texture = sh_tex
			sh.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			sh.shaded = false
			sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sh.modulate = Color(1.0, 1.0, 1.0, 0.78)
			sh.pixel_size = 2.05 / maxf(1.0, float(sh_tex.get_width()))
			sh.position = Vector3(side_x, 0.028, 0.06)
			sh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
			sh.render_priority = 2
			add_child(sh)
		var tuft := HD2DEnvironment.make_cutout_sprite(
			fern_tex if fern_tex != null else HD2DEnvironment.get_seam_grass_tuft_tex(0 if side_x < 0.0 else 2),
			0.66,
			Vector3(side_x + (-0.54 if side_x < 0.0 else 0.54), 0.0, half_depth + 0.28),
			side_x > 0.0,
			true,
			true,
			0.45
		)
		tuft.name = "PillarFernTuft_%s" % side_tag
		add_child(tuft)
		if flower_tex != null:
			var fl := HD2DEnvironment.make_cutout_sprite(
				flower_tex,
				0.48,
				Vector3(side_x + (0.48 if side_x < 0.0 else -0.48), 0.0, half_depth + 0.34),
				side_x < 0.0,
				true,
				true,
				0.45
			)
			fl.name = "PillarWildflowers_%s" % side_tag
			add_child(fl)


func set_dusk_factor(factor: float) -> void:
	_dusk_factor = clampf(factor, 0.0, 1.0)


func _process(delta: float) -> void:
	_pulse_t += delta
	var wave := 0.5 + 0.5 * sin(_pulse_t * 2.1)
	if is_instance_valid(_keystone_light):
		var base_e := lerpf(0.80, 1.95, _dusk_factor)
		_keystone_light.light_energy = base_e + wave * 0.16
	if is_instance_valid(_emissive_sprite):
		var glow_m := lerpf(0.88, 1.20, _dusk_factor) + wave * 0.08
		_emissive_sprite.modulate = Color(glow_m, glow_m * 0.90, glow_m * 0.62, 0.90)
	if is_instance_valid(_pterosaur_node):
		# Subtle breathing & periodic curious perch bob on the upper-right battlement!
		var breath := sin(_pulse_t * 2.8) * 0.035
		var bob_cycle := fmod(_pulse_t * 0.22, 1.0)
		var perch_hop := sin((bob_cycle / 0.08) * PI) * 0.06 if bob_cycle < 0.08 else 0.0
		_pterosaur_node.scale = Vector3(1.0 - breath * 0.4, 1.0 + breath, 1.0)
		_pterosaur_node.position = _pterosaur_base_pos + Vector3(0.0, perch_hop, 0.0)


func _make_arch_sprite(
	node_name: String,
	tex: Texture2D,
	px_sz: float,
	local_pos: Vector3,
	shadow_mode: GeometryInstance3D.ShadowCastingSetting,
	is_shaded: bool,
	tint: Color
) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.name = node_name
	sp.texture = tex
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.shaded = is_shaded
	sp.double_sided = true
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.alpha_scissor_threshold = 0.50
	sp.cast_shadow = shadow_mode
	sp.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sp.pixel_size = px_sz
	sp.offset = Vector2(0.0, float(tex.get_height()) * 0.49)
	sp.position = local_pos
	sp.modulate = tint
	return sp
