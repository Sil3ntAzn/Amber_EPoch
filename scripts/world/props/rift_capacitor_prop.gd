class_name RiftCapacitorProp
extends Node3D

## Towering Obsidian Syndicate Rift-Capacitor (res://scenes/world/props/RiftCapacitorProp.tscn).
## Dark-basalt & aged-bronze paleo-tech machine powered by siphoned volcanic & storm energy,
## featuring procedural nearest-neighbor pixel-art paneling, counter-rotating containment rings,
## overload cracks, and the jagged violet-gold Sky-Breach beam cutscene visual.
##
## STRICT GLOBAL STANDARDS:
##  - TEXTURE_FILTER_NEAREST on all procedural pixel textures, beam cards, and particles.
##  - Clean 4-state visual machine: ACTIVE | OVERLOADING | SKY_BREACH | SHATTERED.

enum CapacitorState {
	ACTIVE = 0,
	OVERLOADING = 1,
	SKY_BREACH = 2,
	SHATTERED = 3,
}

@export var initial_state: int = CapacitorState.ACTIVE
@export var is_hologram: bool = false

var current_state: int = CapacitorState.ACTIVE

var _core_mesh: MeshInstance3D = null
var _core_mat: StandardMaterial3D = null
var _rings: Array[MeshInstance3D] = []
var _coil_tips: Array[MeshInstance3D] = []
var _crack_overlay: Sprite3D = null
var _beam_root: Node3D = null
var _beam_core: MeshInstance3D = null
var _beam_sheath: MeshInstance3D = null
var _beam_jagged_cards: Array[Sprite3D] = []
var _beam_rings: Array[MeshInstance3D] = []
var _core_light: OmniLight3D = null
var _breach_light: OmniLight3D = null
var _ambient_sparks: GPUParticles3D = null
var _breach_burst: GPUParticles3D = null
var _anim_t: float = 0.0
var _breach_t: float = 0.0

static var _panel_tex: ImageTexture = null
static var _crack_tex: ImageTexture = null
static var _beam_bolt_tex: ImageTexture = null
static var _spark_diamond_tex: ImageTexture = null


func _ready() -> void:
	_build_geometry()
	set_capacitor_state(initial_state)


func _process(delta: float) -> void:
	_anim_t += delta
	var spin_mult := 1.0
	if current_state == CapacitorState.OVERLOADING:
		spin_mult = 3.4
	elif current_state == CapacitorState.SKY_BREACH:
		spin_mult = 5.2
		_breach_t += delta
	elif current_state == CapacitorState.SHATTERED:
		spin_mult = 0.0

	for i in range(_rings.size()):
		var r := _rings[i]
		if not is_instance_valid(r):
			continue
		if current_state == CapacitorState.SHATTERED:
			r.rotation_degrees = Vector3(18.0 + float(i) * 9.0, float(i) * 42.0, -24.0 + float(i) * 14.0)
			continue
		var dir := 1.0 if (i % 2 == 0) else -1.0
		r.rotation.y += delta * (0.95 + float(i) * 0.42) * dir * spin_mult
		r.rotation.x = deg_to_rad(14.0 * sin(_anim_t * (1.8 if spin_mult < 2.0 else 7.5) + float(i) * 2.1))
		if current_state == CapacitorState.OVERLOADING or current_state == CapacitorState.SKY_BREACH:
			r.position.x = sin(_anim_t * 48.0 + float(i)) * 0.05

	if is_instance_valid(_core_light):
		if current_state == CapacitorState.ACTIVE:
			_core_light.light_energy = (1.6 if is_hologram else 2.5) + 0.45 * sin(_anim_t * 4.5)
		elif current_state == CapacitorState.OVERLOADING:
			_core_light.light_energy = 3.6 + 1.2 * sin(_anim_t * 24.0)
		elif current_state == CapacitorState.SKY_BREACH:
			_core_light.light_energy = 5.2 + 1.4 * sin(_anim_t * 32.0)
		else:
			_core_light.light_energy = 0.35 + 0.15 * sin(_anim_t * 2.0)

	if is_instance_valid(_beam_root) and _beam_root.visible:
		var pulse := 1.0 + 0.14 * sin(_anim_t * 38.0)
		if is_instance_valid(_beam_core):
			_beam_core.scale = Vector3(pulse, 1.0, pulse)
		if is_instance_valid(_beam_sheath):
			_beam_sheath.rotation.y += delta * 5.8
			_beam_sheath.scale = Vector3(1.0 + 0.22 * cos(_anim_t * 28.0), 1.0, 1.0 + 0.22 * sin(_anim_t * 28.0))
		for bi in range(_beam_jagged_cards.size()):
			var sp := _beam_jagged_cards[bi]
			if is_instance_valid(sp):
				sp.rotation.y = float(bi) * (PI * 0.5) + _anim_t * 2.4
				sp.position.y = 7.4 + sin(_anim_t * 24.0 + float(bi)) * 0.28
		for ri in range(_beam_rings.size()):
			var br := _beam_rings[ri]
			if is_instance_valid(br):
				var frac := fmod(_breach_t * 1.85 + float(ri) * 0.33, 1.0)
				br.position.y = 2.6 + frac * 11.5
				var sc := 0.85 + frac * 2.6
				br.scale = Vector3(sc, 0.35, sc)


func set_shattered_state(shattered: bool) -> void:
	set_capacitor_state(CapacitorState.SHATTERED if shattered else CapacitorState.ACTIVE)


func is_shattered() -> bool:
	return current_state == CapacitorState.SHATTERED


func set_capacitor_state(new_state: int) -> void:
	current_state = clampi(new_state, CapacitorState.ACTIVE, CapacitorState.SHATTERED)
	if current_state == CapacitorState.SKY_BREACH:
		_breach_t = 0.0

	if is_instance_valid(_core_mat):
		if is_hologram:
			_core_mat.albedo_color = Color(0.32, 0.92, 1.0, 0.72)
			_core_mat.emission = Color("#48E4FF")
			_core_mat.emission_energy_multiplier = 2.2
		else:
			match current_state:
				CapacitorState.ACTIVE:
					_core_mat.albedo_color = Color("#FFCA54")
					_core_mat.emission = Color("#F4A236")
					_core_mat.emission_energy_multiplier = 2.6
				CapacitorState.OVERLOADING:
					_core_mat.albedo_color = Color("#FF9642")
					_core_mat.emission = Color("#FF4628")
					_core_mat.emission_energy_multiplier = 4.2
				CapacitorState.SKY_BREACH:
					_core_mat.albedo_color = Color("#FFF4FF")
					_core_mat.emission = Color("#D64EFF")
					_core_mat.emission_energy_multiplier = 6.0
				CapacitorState.SHATTERED:
					_core_mat.albedo_color = Color("#2C2632")
					_core_mat.emission = Color("#5A345C")
					_core_mat.emission_energy_multiplier = 0.45

	if is_instance_valid(_crack_overlay):
		_crack_overlay.visible = (current_state in [CapacitorState.OVERLOADING, CapacitorState.SKY_BREACH, CapacitorState.SHATTERED]) and not is_hologram
		if current_state == CapacitorState.SKY_BREACH:
			_crack_overlay.modulate = Color("#F2A8FF")
		elif current_state == CapacitorState.OVERLOADING:
			_crack_overlay.modulate = Color("#FFCC4A")
		else:
			_crack_overlay.modulate = Color("#48384A")

	if is_instance_valid(_beam_root):
		_beam_root.visible = (current_state == CapacitorState.SKY_BREACH) and not is_hologram
	if is_instance_valid(_breach_light):
		_breach_light.visible = (current_state == CapacitorState.SKY_BREACH) and not is_hologram
	if is_instance_valid(_core_light):
		if current_state == CapacitorState.SKY_BREACH:
			_core_light.light_color = Color("#D654FF")
		elif current_state == CapacitorState.OVERLOADING:
			_core_light.light_color = Color("#FF5628")
		elif is_hologram:
			_core_light.light_color = Color("#52E8FF")
		else:
			_core_light.light_color = Color("#F4A236")
	if is_instance_valid(_ambient_sparks):
		_ambient_sparks.emitting = (current_state != CapacitorState.SHATTERED)
	if is_instance_valid(_breach_burst):
		_breach_burst.visible = (current_state == CapacitorState.SKY_BREACH) and not is_hologram
		_breach_burst.emitting = (current_state == CapacitorState.SKY_BREACH) and not is_hologram


func _build_geometry() -> void:
	var panel_tex := _get_panel_texture()
	var basalt_mat := StandardMaterial3D.new()
	basalt_mat.albedo_texture = panel_tex
	basalt_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	basalt_mat.albedo_color = Color(0.28, 0.88, 1.0, 0.52) if is_hologram else Color("#FFFFFF")
	basalt_mat.roughness = 0.78
	basalt_mat.metallic = 0.24
	if is_hologram:
		basalt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		basalt_mat.emission_enabled = true
		basalt_mat.emission = Color("#34C8FF")
		basalt_mat.emission_energy_multiplier = 1.4
		basalt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color(0.55, 0.96, 1.0, 0.62) if is_hologram else Color("#9C6E3D")
	bronze_mat.roughness = 0.36
	bronze_mat.metallic = 0.62
	if is_hologram:
		bronze_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bronze_mat.emission_enabled = true
		bronze_mat.emission = Color("#72F2FF")
		bronze_mat.emission_energy_multiplier = 1.6
		bronze_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var dark_iron_mat := StandardMaterial3D.new()
	dark_iron_mat.albedo_color = Color(0.20, 0.65, 0.88, 0.55) if is_hologram else Color("#22202A")
	dark_iron_mat.roughness = 0.64
	dark_iron_mat.metallic = 0.48
	if is_hologram:
		dark_iron_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dark_iron_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color("#FFCA54")
	_core_mat.emission_enabled = true
	_core_mat.emission = Color("#F4A236")
	_core_mat.emission_energy_multiplier = 2.6
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if is_hologram:
		_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# 1. Stepped Octagonal Basalt & Bronze Foundation Plinth
	_add_cyl(self, 1.85, 2.25, 0.42, 8, Vector3(0.0, 0.21, 0.0), basalt_mat)
	_add_cyl(self, 1.42, 1.62, 0.36, 8, Vector3(0.0, 0.58, 0.0), dark_iron_mat)
	_add_cyl(self, 1.48, 1.48, 0.12, 8, Vector3(0.0, 0.78, 0.0), bronze_mat)

	# 2. Central Glowing Amber-Obsidian Rift Core Column
	_core_mesh = _add_cyl(self, 0.52, 0.58, 3.35, 12, Vector3(0.0, 2.45, 0.0), _core_mat, Vector3.ZERO, false)

	# 3. Four Vertical Basalt Capacitor Pylons + Conduit Cables + Glowing Coil Tips
	for i in range(4):
		var ang := float(i) * (PI * 0.5) + PI * 0.25
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var pylon_pos := dir * 1.18 + Vector3(0.0, 2.30, 0.0)
		_add_box(self, Vector3(0.36, 3.25, 0.36), pylon_pos, basalt_mat, Vector3(0.0, -rad_to_deg(ang), 0.0))
		# Bronze collar clamps at base & mid-height
		_add_box(self, Vector3(0.46, 0.20, 0.46), dir * 1.18 + Vector3(0.0, 1.45, 0.0), bronze_mat, Vector3(0.0, -rad_to_deg(ang), 0.0))
		_add_box(self, Vector3(0.46, 0.20, 0.46), dir * 1.18 + Vector3(0.0, 3.20, 0.0), bronze_mat, Vector3(0.0, -rad_to_deg(ang), 0.0))
		# Angled upper emitter arm curving inward toward the crown spire
		var arm_pos := dir * 0.88 + Vector3(0.0, 4.18, 0.0)
		_add_box(self, Vector3(0.24, 0.92, 0.24), arm_pos, dark_iron_mat, Vector3(0.0, -rad_to_deg(ang), 26.0))
		# Coil tip gem
		var tip := _add_cyl(self, 0.14, 0.20, 0.30, 6, dir * 0.72 + Vector3(0.0, 4.55, 0.0), _core_mat, Vector3.ZERO, false)
		_coil_tips.append(tip)
		# Heavy volcanic power-siphon cable anchoring pylon outward into the caldera dais
		if not is_hologram:
			var cable_pos := dir * 2.15 + Vector3(0.0, 0.36, 0.0)
			_add_box(self, Vector3(1.45, 0.16, 0.20), cable_pos, dark_iron_mat, Vector3(0.0, -rad_to_deg(ang), -18.0))

	# 4. Top Crown Emitter Dish & Apex Lightning Spire
	_add_cyl(self, 0.88, 0.62, 0.28, 8, Vector3(0.0, 4.24, 0.0), bronze_mat)
	_add_cyl(self, 0.10, 0.34, 1.05, 8, Vector3(0.0, 4.88, 0.0), dark_iron_mat)
	_add_cyl(self, 0.16, 0.16, 0.28, 8, Vector3(0.0, 5.45, 0.0), _core_mat, Vector3.ZERO, false)

	# 5. Three Counter-Rotating Containment Gyro Rings
	var ring_radii := [1.02, 0.86, 0.72]
	var ring_ys := [1.85, 2.68, 3.48]
	for ri in range(3):
		var tr := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = ring_radii[ri] - 0.07
		tm.outer_radius = ring_radii[ri] + 0.07
		tm.rings = 24
		tm.ring_segments = 8
		tr.mesh = tm
		tr.position = Vector3(0.0, ring_ys[ri], 0.0)
		tr.material_override = bronze_mat if (ri != 1) else _core_mat
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tr)
		_rings.append(tr)

	# 6. Nearest-Neighbor Fracture Crack Overlay Sprite (shown during Overload / Breach / Shattered)
	_crack_overlay = Sprite3D.new()
	_crack_overlay.name = "RiftCapacitorCracks"
	_crack_overlay.texture = _get_crack_texture()
	_crack_overlay.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_crack_overlay.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_crack_overlay.shaded = false
	_crack_overlay.pixel_size = 0.068
	_crack_overlay.position = Vector3(0.0, 2.55, 0.68)
	_crack_overlay.render_priority = 6
	_crack_overlay.visible = false
	add_child(_crack_overlay)

	# 7. Sky-Breach Jagged Violet-Gold Vertical Beam Assembly (hidden until Phase 3)
	_beam_root = Node3D.new()
	_beam_root.name = "RiftSkyBreachBeam"
	_beam_root.visible = false
	add_child(_beam_root)

	var core_bmat := StandardMaterial3D.new()
	core_bmat.albedo_color = Color("#FFFBE8")
	core_bmat.emission_enabled = true
	core_bmat.emission = Color("#FFE672")
	core_bmat.emission_energy_multiplier = 6.5
	core_bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_core = _add_cyl(_beam_root, 0.36, 0.44, 18.0, 12, Vector3(0.0, 11.4, 0.0), core_bmat, Vector3.ZERO, false)

	var sheath_bmat := StandardMaterial3D.new()
	sheath_bmat.albedo_color = Color(0.76, 0.24, 1.0, 0.62)
	sheath_bmat.emission_enabled = true
	sheath_bmat.emission = Color("#B832FF")
	sheath_bmat.emission_energy_multiplier = 4.2
	sheath_bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheath_bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_sheath = _add_cyl(_beam_root, 0.88, 0.72, 18.0, 10, Vector3(0.0, 11.4, 0.0), sheath_bmat, Vector3.ZERO, false)

	var bolt_tex := _get_beam_bolt_texture()
	for bi in range(2):
		var bsp := Sprite3D.new()
		bsp.name = "SkyBreachBolt_%d" % bi
		bsp.texture = bolt_tex
		bsp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		bsp.shaded = false
		bsp.double_sided = true
		bsp.pixel_size = 0.095
		bsp.position = Vector3(0.0, 7.6, 0.0)
		bsp.rotation.y = float(bi) * (PI * 0.5)
		bsp.render_priority = 8
		_beam_root.add_child(bsp)
		_beam_jagged_cards.append(bsp)

	var ring_bmat := StandardMaterial3D.new()
	ring_bmat.albedo_color = Color(1.0, 0.86, 0.36, 0.92)
	ring_bmat.emission_enabled = true
	ring_bmat.emission = Color("#E054FF")
	ring_bmat.emission_energy_multiplier = 4.6
	ring_bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for ri2 in range(3):
		var br := MeshInstance3D.new()
		var btm := TorusMesh.new()
		btm.inner_radius = 0.95
		btm.outer_radius = 1.24
		btm.rings = 20
		br.mesh = btm
		br.position = Vector3(0.0, 3.0 + float(ri2) * 3.4, 0.0)
		br.material_override = ring_bmat
		br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam_root.add_child(br)
		_beam_rings.append(br)

	# 8. Lights & Nearest-Neighbor Pixel Spark Particles
	_core_light = OmniLight3D.new()
	_core_light.name = "RiftCapacitorCoreLight"
	_core_light.position = Vector3(0.0, 2.75, 0.0)
	_core_light.light_color = Color("#52E8FF") if is_hologram else Color("#F4A236")
	_core_light.light_energy = 1.6 if is_hologram else 2.6
	_core_light.omni_range = 4.8 if is_hologram else 9.5
	add_child(_core_light)

	_breach_light = OmniLight3D.new()
	_breach_light.name = "RiftSkyBreachLight"
	_breach_light.position = Vector3(0.0, 5.6, 0.0)
	_breach_light.light_color = Color("#D852FF")
	_breach_light.light_energy = 5.5
	_breach_light.omni_range = 16.0
	_breach_light.visible = false
	add_child(_breach_light)

	_ambient_sparks = _make_pixel_spark_particles(Color("#FFD24D"), Color("#FF7424"), 24, 1.35, 0.9)
	_ambient_sparks.position = Vector3(0.0, 2.6, 0.0)
	add_child(_ambient_sparks)

	_breach_burst = _make_pixel_spark_particles(Color("#FFE870"), Color("#C83BFF"), 48, 2.8, 2.8)
	_breach_burst.position = Vector3(0.0, 4.4, 0.0)
	_breach_burst.visible = false
	_breach_burst.emitting = false
	add_child(_breach_burst)


func _make_pixel_spark_particles(col_a: Color, col_b: Color, amt: int, radius: float, up_vel: float) -> GPUParticles3D:
	var gp := GPUParticles3D.new()
	gp.amount = amt
	gp.lifetime = 1.4
	gp.preprocess = 0.8
	gp.local_coords = true
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pmat.emission_ring_radius = radius
	pmat.emission_ring_inner_radius = radius * 0.35
	pmat.emission_ring_height = 2.4
	pmat.emission_ring_axis = Vector3.UP
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 28.0
	pmat.gravity = Vector3(0.0, up_vel * 0.45, 0.0)
	pmat.initial_velocity_min = up_vel * 0.45
	pmat.initial_velocity_max = up_vel * 1.15
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(col_a.r, col_a.g, col_a.b, 0.0), col_a, col_b, Color(col_b.r, col_b.g, col_b.b, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.16, 0.72, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pmat.color_ramp = gtex
	gp.process_material = pmat

	var qm := QuadMesh.new()
	qm.size = Vector2(0.18, 0.18)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = _get_spark_diamond_texture()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sm.vertex_color_use_as_albedo = true
	sm.render_priority = 5
	qm.material = sm
	gp.draw_pass_1 = qm
	return gp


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


static func _get_panel_texture() -> ImageTexture:
	if _panel_tex != null:
		return _panel_tex
	var img := Image.create(16, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color("#1F1E26"))
	var dark_edge := Color("#121118")
	var basalt_hi := Color("#33313D")
	var bronze := Color("#8C6239")
	var bronze_hi := Color("#C99654")
	var amber := Color("#F4A236")
	for x in range(16):
		for y in range(32):
			if x == 0 or x == 15 or y == 0 or y == 31:
				img.set_pixel(x, y, dark_edge)
			elif x == 1 or x == 14 or y == 1 or y == 30:
				img.set_pixel(x, y, bronze)
			elif (x == 2 or x == 13) and (y % 6 == 2):
				img.set_pixel(x, y, bronze_hi)
			elif (x == 7 or x == 8) and y >= 4 and y <= 27 and (y % 3 != 0):
				img.set_pixel(x, y, amber)
			elif (x + y) % 5 == 0:
				img.set_pixel(x, y, basalt_hi)
	_panel_tex = ImageTexture.create_from_image(img)
	return _panel_tex


static func _get_crack_texture() -> ImageTexture:
	if _crack_tex != null:
		return _crack_tex
	var img := Image.create(24, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var glow := Color("#FFF2A8")
	var edge := Color("#D044FF")
	var pts: Array[Vector2i] = [
		Vector2i(12, 4), Vector2i(11, 8), Vector2i(13, 12), Vector2i(10, 16),
		Vector2i(14, 21), Vector2i(11, 26), Vector2i(13, 31), Vector2i(10, 36), Vector2i(12, 43),
	]
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for s in range(steps + 1):
			var t := float(s) / float(maxi(1, steps))
			var px := int(roundf(lerpf(float(a.x), float(b.x), t)))
			var py := int(roundf(lerpf(float(a.y), float(b.y), t)))
			for dx in range(-1, 2):
				if px + dx >= 0 and px + dx < 24:
					img.set_pixel(px + dx, py, edge)
			img.set_pixel(px, py, glow)
	# Side fracture branches
	for br in [[Vector2i(10, 16), Vector2i(4, 13)], [Vector2i(14, 21), Vector2i(20, 18)], [Vector2i(11, 26), Vector2i(5, 30)], [Vector2i(13, 31), Vector2i(19, 35)]]:
		var ba: Vector2i = br[0]
		var bb: Vector2i = br[1]
		for s2 in range(8):
			var t2 := float(s2) / 7.0
			var px2 := int(roundf(lerpf(float(ba.x), float(bb.x), t2)))
			var py2 := int(roundf(lerpf(float(ba.y), float(bb.y), t2)))
			img.set_pixel(clampi(px2, 0, 23), clampi(py2, 0, 47), glow if s2 < 4 else edge)
	_crack_tex = ImageTexture.create_from_image(img)
	return _crack_tex


static func _get_beam_bolt_texture() -> ImageTexture:
	if _beam_bolt_tex != null:
		return _beam_bolt_tex
	var img := Image.create(32, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var vio := Color("#C234FF")
	var gold := Color("#FFD44C")
	var core := Color("#FFFCE8")
	var cx: float = 16.0
	for y in range(128):
		var jag := sin(float(y) * 0.28) * 6.5 + cos(float(y) * 0.61) * 3.0
		var ix := clampi(int(roundf(cx + jag)), 4, 27)
		for dx in range(-3, 4):
			var px := clampi(ix + dx, 0, 31)
			if absi(dx) <= 1:
				img.set_pixel(px, y, core)
			elif absi(dx) == 2:
				img.set_pixel(px, y, gold)
			else:
				img.set_pixel(px, y, vio)
		# Counter-winding violet plasma arc
		var ix2 := clampi(int(roundf(cx - jag * 0.9)), 3, 28)
		img.set_pixel(ix2, y, vio)
		img.set_pixel(clampi(ix2 + 1, 0, 31), y, gold if (y % 4 == 0) else vio)
	_beam_bolt_tex = ImageTexture.create_from_image(img)
	return _beam_bolt_tex


static func _get_spark_diamond_texture() -> ImageTexture:
	if _spark_diamond_tex != null:
		return _spark_diamond_tex
	var img := Image.create(7, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var hi := Color("#FFFFFF")
	var mid := Color("#FFE89C")
	for x in range(7):
		for y in range(7):
			var d := absi(x - 3) + absi(y - 3)
			if d <= 1:
				img.set_pixel(x, y, hi)
			elif d == 2:
				img.set_pixel(x, y, mid)
			elif d == 3 and (x == 3 or y == 3):
				img.set_pixel(x, y, mid)
	_spark_diamond_tex = ImageTexture.create_from_image(img)
	return _spark_diamond_tex
