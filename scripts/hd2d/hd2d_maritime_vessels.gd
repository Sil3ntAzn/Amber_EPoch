class_name HD2DMaritimeVessels
extends RefCounted

## Authentic Pokémon-Style Multi-Deck Harbor Vessels (Basalt Haven Harbor Ferry & Coastal Yacht)
## built with sculpted curved-bow SurfaceTool hulls, crisp TEXTURE_FILTER_NEAREST pixel textures,
## puffing pixel steam smokestacks, boarding gangplanks, and animated pixel water-wake ripples.

const TEX_PLANKS: String = "res://assets/tiles/bw2/bridge_planks_bw2.png"
const TEX_STONE: String = "res://assets/tiles/bw2/stone_ruin_bw2.png"
const TEX_MASONRY: String = "res://assets/tiles/bw2/carved_masonry_hd2d.png"


static func _px_mat(tex_path: String, tint: Color, uv_scale: Vector3 = Vector3(2.0, 2.0, 1.0), rough: float = 0.78, metallic: float = 0.0, use_normal: bool = false) -> StandardMaterial3D:
	var m := HD2DEnvironment.make_pixel_mat(tex_path, tint, uv_scale, rough, use_normal).duplicate() as StandardMaterial3D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.metallic = metallic
	return m


static func _wood_mat(tint: Color, uv_scale: Vector3 = Vector3(2.6, 1.4, 1.0)) -> StandardMaterial3D:
	var m := HD2DEnvironment.make_interior_wood_mat(tint, uv_scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


static func _emissive_mat(col: Color, energy: float = 1.65) -> StandardMaterial3D:
	var m := HD2DEnvironment.make_emissive_mat(col, energy)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


static func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, shadow: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return HD2DEnvironment.add_box(parent, sz, pos, mat, shadow, rot_deg)


static func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, segs: int, pos: Vector3, mat: Material, shadow: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _hull_half_beam(u: float, half_beam: float, sleek: bool) -> float:
	## Smooth curved maritime hull profile along normalized length u in [0=stern, 1=bow].
	if u < 0.14:
		var t := u / 0.14
		var stern_f := 0.68 if sleek else 0.80
		return half_beam * lerpf(stern_f, 0.96, sin(t * PI * 0.5))
	elif u < (0.52 if sleek else 0.62):
		return half_beam
	else:
		var start_u := 0.52 if sleek else 0.62
		var t := clampf((u - start_u) / (1.0 - start_u), 0.0, 1.0)
		var curve := cos(t * PI * 0.5)
		return maxf(0.03, half_beam * pow(curve, 0.78 if sleek else 0.68))


static func _hull_sheer_y(u: float, base_y: float, bow_rise: float) -> float:
	if u < 0.20:
		return base_y + (0.20 - u) * 0.25 * bow_rise
	var t := clampf((u - 0.50) / 0.50, 0.0, 1.0)
	return base_y + t * t * bow_rise


static func _build_curved_hull_band(
	parent: Node3D,
	length_m: float,
	beam_m: float,
	y_bot: float,
	y_top: float,
	bot_taper: float,
	top_taper: float,
	bow_rise: float,
	sleek: bool,
	mat: Material,
	cap_deck: bool = false,
	deck_mat: Material = null
) -> void:
	## Builds a true curved-bow, flared-side 3D hull band via SurfaceTool ArrayMesh.
	var stations: int = 10
	var half_l := length_m * 0.5
	var half_b := beam_m * 0.5

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Godot 4 CULL_BACK keeps CLOCKWISE front faces: (v0=BL, v1=TL, v2=TR, v3=BR) -> outward normal = (v2 - v0) x (v1 - v0)
	var add_quad := func(bl: Vector3, tl: Vector3, tr: Vector3, br: Vector3, ubl: Vector2, utl: Vector2, utr: Vector2, ubr: Vector2) -> void:
		var n1 := (tr - bl).cross(tl - bl).normalized()
		if n1.length_squared() < 0.001:
			n1 = Vector3.UP
		st.set_normal(n1); st.set_uv(ubl); st.add_vertex(bl)
		st.set_normal(n1); st.set_uv(utl); st.add_vertex(tl)
		st.set_normal(n1); st.set_uv(utr); st.add_vertex(tr)
		st.set_normal(n1); st.set_uv(ubl); st.add_vertex(bl)
		st.set_normal(n1); st.set_uv(utr); st.add_vertex(tr)
		st.set_normal(n1); st.set_uv(ubr); st.add_vertex(br)

	var left_top_pts: Array[Vector3] = []
	var right_top_pts: Array[Vector3] = []

	for i in range(stations + 1):
		var u := float(i) / float(stations)
		var x := lerpf(-half_l, half_l, u)
		var hb := _hull_half_beam(u, half_b, sleek)
		var yt := _hull_sheer_y(u, y_top, bow_rise)
		left_top_pts.append(Vector3(x, yt, -hb * top_taper))
		right_top_pts.append(Vector3(x, yt, hb * top_taper))

	for i in range(stations):
		var u0 := float(i) / float(stations)
		var u1 := float(i + 1) / float(stations)
		var x0 := lerpf(-half_l, half_l, u0)
		var x1 := lerpf(-half_l, half_l, u1)
		var hb0 := _hull_half_beam(u0, half_b, sleek)
		var hb1 := _hull_half_beam(u1, half_b, sleek)
		var yt0 := _hull_sheer_y(u0, y_top, bow_rise)
		var yt1 := _hull_sheer_y(u1, y_top, bow_rise)
		var yb0 := _hull_sheer_y(u0, y_bot, bow_rise * 0.35)
		var yb1 := _hull_sheer_y(u1, y_bot, bow_rise * 0.35)

		# Starboard (+Z, camera-facing side): viewed from +Z, x0 is left and x1 is right -> CW: rb0, rt0, rt1, rb1
		var rb0 := Vector3(x0, yb0, hb0 * bot_taper)
		var rb1 := Vector3(x1, yb1, hb1 * bot_taper)
		var rt1 := Vector3(x1, yt1, hb1 * top_taper)
		var rt0 := Vector3(x0, yt0, hb0 * top_taper)
		add_quad.call(rb0, rt0, rt1, rb1, Vector2(u0 * 2.0, 1.0), Vector2(u0 * 2.0, 0.0), Vector2(u1 * 2.0, 0.0), Vector2(u1 * 2.0, 1.0))

		# Port (-Z, far side): viewed from -Z, x1 is left and x0 is right -> CW: lb1, lt1, lt0, lb0
		var lb0 := Vector3(x0, yb0, -hb0 * bot_taper)
		var lb1 := Vector3(x1, yb1, -hb1 * bot_taper)
		var lt1 := Vector3(x1, yt1, -hb1 * top_taper)
		var lt0 := Vector3(x0, yt0, -hb0 * top_taper)
		add_quad.call(lb1, lt1, lt0, lb0, Vector2(u1 * 2.0, 1.0), Vector2(u1 * 2.0, 0.0), Vector2(u0 * 2.0, 0.0), Vector2(u0 * 2.0, 1.0))

	# Stern transom (-X cap): viewed from -X, -Z is left and +Z is right -> CW: bl(-Z,bot), tl(-Z,top), tr(+Z,top), br(+Z,bot)
	var hb_s := _hull_half_beam(0.0, half_b, sleek)
	var yt_s := _hull_sheer_y(0.0, y_top, bow_rise)
	var yb_s := _hull_sheer_y(0.0, y_bot, bow_rise * 0.35)
	add_quad.call(
		Vector3(-half_l, yb_s, -hb_s * bot_taper),
		Vector3(-half_l, yt_s, -hb_s * top_taper),
		Vector3(-half_l, yt_s, hb_s * top_taper),
		Vector3(-half_l, yb_s, hb_s * bot_taper),
		Vector2(0.0, 1.0), Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0)
	)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if mat is BaseMaterial3D:
		(mat as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)

	if cap_deck and deck_mat != null:
		var dst := SurfaceTool.new()
		dst.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(stations):
			var u0 := float(i) / float(stations)
			var u1 := float(i + 1) / float(stations)
			var l0 := left_top_pts[i] + Vector3(0.0, -0.02, 0.0)
			var r0 := right_top_pts[i] + Vector3(0.0, -0.02, 0.0)
			var r1 := right_top_pts[i + 1] + Vector3(0.0, -0.02, 0.0)
			var l1 := left_top_pts[i + 1] + Vector3(0.0, -0.02, 0.0)
			dst.set_normal(Vector3.UP); dst.set_uv(Vector2(u0 * 3.0, 0.0)); dst.add_vertex(l0)
			dst.set_normal(Vector3.UP); dst.set_uv(Vector2(u1 * 3.0, 0.0)); dst.add_vertex(l1)
			dst.set_normal(Vector3.UP); dst.set_uv(Vector2(u1 * 3.0, 1.0)); dst.add_vertex(r1)
			dst.set_normal(Vector3.UP); dst.set_uv(Vector2(u0 * 3.0, 0.0)); dst.add_vertex(l0)
			dst.set_normal(Vector3.UP); dst.set_uv(Vector2(u1 * 3.0, 1.0)); dst.add_vertex(r1)
			dst.set_normal(Vector3.UP); dst.set_uv(Vector2(u0 * 3.0, 1.0)); dst.add_vertex(r0)
		var dmi := MeshInstance3D.new()
		dmi.mesh = dst.commit()
		dmi.material_override = deck_mat
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		parent.add_child(dmi)


static func _add_life_ring(parent: Node3D, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, ring_scale: float = 1.0) -> void:
	## Crisp high-contrast pixel-art red-and-white maritime lifebuoy with dark grab-rope trim!
	var rroot := Node3D.new()
	rroot.position = pos
	rroot.rotation_degrees = rot_deg
	parent.add_child(rroot)
	var red_m := _px_mat(TEX_STONE, Color("#E43428"), Vector3.ONE, 0.66)
	var wht_m := _px_mat(TEX_STONE, Color("#FAF6EC"), Vector3.ONE, 0.72)
	var strap_m := _px_mat(TEX_STONE, Color("#24201C"), Vector3.ONE, 0.85)
	var rad := 0.175 * ring_scale
	var seg_sz := Vector3(0.125 * ring_scale, 0.095 * ring_scale, 0.082 * ring_scale)
	for i in range(8):
		var ang := float(i) * (TAU / 8.0)
		_add_box(rroot, seg_sz, Vector3(cos(ang) * rad, sin(ang) * rad, 0.0), red_m if (i % 2 == 0) else wht_m, false, Vector3(0.0, 0.0, rad_to_deg(ang) + 90.0))
	# Crisp dark grab-rope lashings at the 4 cardinal seams for unmistakable silhouette pop
	for j in range(4):
		var ang_s := (float(j) + 0.5) * (TAU / 4.0)
		_add_box(rroot, Vector3(0.035 * ring_scale, 0.11 * ring_scale, 0.092 * ring_scale), Vector3(cos(ang_s) * rad, sin(ang_s) * rad, 0.005), strap_m, false, Vector3(0.0, 0.0, rad_to_deg(ang_s)))


static func _add_porthole(parent: Node3D, pos: Vector3, brass_mat: Material, glass_mat: Material, rot_y_deg: float = 0.0, radius: float = 0.12) -> void:
	var proot := Node3D.new()
	proot.position = pos
	proot.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(proot)
	_add_cyl(proot, radius * 1.24, radius * 1.24, 0.07, 10, Vector3.ZERO, brass_mat, false, Vector3(90.0, 0.0, 0.0))
	_add_cyl(proot, radius * 0.88, radius * 0.88, 0.09, 10, Vector3(0.0, 0.0, 0.015), glass_mat, false, Vector3(90.0, 0.0, 0.0))


static func _make_pixel_wake_tex(outer_w: int = 72, outer_h: int = 40) -> ImageTexture:
	## Crisp nearest-neighbor multi-ring pixel water-foam wake hugging a vessel hull.
	var img := Image.create(outer_w, outer_h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var cx := float(outer_w) * 0.5
	var cy := float(outer_h) * 0.5
	for y in range(outer_h):
		for x in range(outer_w):
			var nx := (float(x) + 0.5 - cx) / (cx * 0.94)
			var ny := (float(y) + 0.5 - cy) / (cy * 0.92)
			# Subtle boat-shaped bow taper on right (+X)
			var bow_squeeze := 1.0 + maxf(0.0, nx - 0.15) * 0.55
			var d := sqrt(nx * nx + (ny * bow_squeeze) * (ny * bow_squeeze))
			if d >= 0.59 and d <= 0.67:
				# Bright hull-hugging foam collar
				var speck := ((x * 3 + y * 5) % 7) != 0
				if speck:
					img.set_pixel(x, y, Color(0.96, 0.99, 1.0, 0.86))
			elif d >= 0.74 and d <= 0.82:
				var dash_m := ((x + y * 2) % 6) != 0
				if dash_m:
					img.set_pixel(x, y, Color(0.92, 0.98, 1.0, 0.72))
			elif d >= 0.90 and d <= 0.97:
				var dash_o := ((x + y) % 4) != 0
				if dash_o:
					img.set_pixel(x, y, Color(0.88, 0.97, 1.0, 0.52))
	return ImageTexture.create_from_image(img)


static func _add_hull_wake_ripples(parent: Node3D, wake_w: float, wake_d: float, anim_registry: Dictionary, phase: float) -> void:
	## Animated pixel water-wake ripples pulsing gently around the docked vessel waterline.
	var wake_tex := _make_pixel_wake_tex()
	var wake_root := Node3D.new()
	wake_root.name = "PixelWaterWakeRipples"
	wake_root.position = Vector3(0.15, 0.025, 0.0)
	parent.add_child(wake_root)

	for ri in range(2):
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(wake_w * (1.0 + float(ri) * 0.14), wake_d * (1.0 + float(ri) * 0.18))
		mi.mesh = pm
		var wmat := StandardMaterial3D.new()
		wmat.albedo_texture = wake_tex
		wmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		wmat.albedo_color = Color(0.92, 0.98, 1.0, 0.72 if ri == 0 else 0.44)
		mi.material_override = wmat
		mi.position = Vector3(0.0, 0.008 * float(ri), 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake_root.add_child(mi)

		var wakes: Array = anim_registry.get("water_wakes", []) as Array
		wakes.append({
			"node": mi,
			"mat": wmat,
			"base_a": 0.72 if ri == 0 else 0.46,
			"phase": phase + float(ri) * PI,
		})
		anim_registry["water_wakes"] = wakes


static func _build_ferry_steam_gpu(pos: Vector3) -> GPUParticles3D:
	## Light pixel steam puffs drifting softly from the Harbor Ferry smokestack.
	var gpu := GPUParticles3D.new()
	gpu.name = "FerrySmokestackSteam"
	gpu.position = pos
	gpu.amount = 20
	gpu.lifetime = 3.0
	gpu.preprocess = 1.6
	gpu.visibility_aabb = AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 5.0, 6.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.18
	pm.direction = Vector3(0.35, 1.0, -0.15).normalized()
	pm.spread = 18.0
	pm.gravity = Vector3(0.18, 0.16, -0.05)
	pm.initial_velocity_min = 0.42
	pm.initial_velocity_max = 0.85
	pm.scale_min = 0.65
	pm.scale_max = 1.65
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(0.96, 0.97, 0.98, 0.0),
		Color(0.94, 0.96, 0.98, 0.68),
		Color(0.84, 0.90, 0.95, 0.36),
		Color(0.80, 0.88, 0.94, 0.0),
	])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_ramp = gtex
	gpu.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.38, 0.34)
	var smat := StandardMaterial3D.new()
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	smat.vertex_color_use_as_albedo = true
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	qm.material = smat
	gpu.draw_pass_1 = qm
	gpu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gpu.emitting = true
	return gpu


# ==============================================================================
# 1. BASALT HAVEN HARBOR FERRY (Main Pier — Multi-Deck Pokémon Passenger Ferry)
# ==============================================================================

static func build_harbor_ferry(
	world_pos: Vector3,
	yaw_deg: float,
	anim_registry: Dictionary,
	bobbing_list: Array[Dictionary],
	phase: float,
	add_pier_gangplank: bool = true,
	gangplank_target_world: Vector3 = Vector3.ZERO
) -> Node3D:
	## Multi-deck curved-bow passenger ferry (Castelia / Slateport / Royal Unova aesthetic)
	## with white-and-teal hull, brass portholes, covered promenade deck, upper wheelhouse,
	## striped steam-puffing smokestack, life-rings, pixel wake ripples, and boarding gangplank!
	var anchor := Node3D.new()
	anchor.name = "BasaltHavenHarborFerry"
	anchor.position = Vector3(world_pos.x, 0.06, world_pos.z)
	anchor.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)

	# Waterline pixel wake stays flat on the bay surface while the ship hull bobs gently!
	_add_hull_wake_ripples(anchor, 7.1, 3.05, anim_registry, phase)

	var ship := Node3D.new()
	ship.name = "FerryHullRig"
	anchor.add_child(ship)

	var keel_red := _px_mat(TEX_STONE, Color("#9C322A"), Vector3(2.4, 1.0, 1.0), 0.78)
	var hull_white := _px_mat(TEX_MASONRY, Color("#F2ECE0"), Vector3(3.0, 1.4, 1.0), 0.72)
	var hull_teal := _px_mat(TEX_STONE, Color("#1F7C8C"), Vector3(3.0, 1.0, 1.0), 0.68, 0.10)
	var hull_navy := _px_mat(TEX_STONE, Color("#1C3A4E"), Vector3(2.0, 1.0, 1.0), 0.72)
	var gold_trim := _px_mat(TEX_STONE, Color("#D6A040"), Vector3.ONE, 0.42, 0.48)
	var deck_teak := _wood_mat(Color("#B6824B"), Vector3(5.2, 2.6, 1.0))
	var wood_dk := _wood_mat(Color("#4E3019"), Vector3(1.8, 1.2, 1.0))
	var cabin_cream := _px_mat(TEX_MASONRY, Color("#EDE4D0"), Vector3(2.4, 1.2, 1.0), 0.78)
	var roof_teal := _px_mat(TEX_MASONRY, Color("#246C80"), Vector3(2.6, 1.6, 1.0), 0.72, 0.10)
	var amber_glass := _emissive_mat(Color("#FFD470"), 1.65)
	var bridge_glass := _emissive_mat(Color("#88ECFF"), 1.75)
	var port_red := _emissive_mat(Color("#FF4838"), 2.1)
	var stbd_green := _emissive_mat(Color("#44F088"), 2.1)

	var length_m := 6.20
	var beam_m := 2.34

	# 1. Sculpted Stepped Curved-Bow Hull (red anti-fouling lower keel + teal sheer band + crisp white upper hull)
	_build_curved_hull_band(ship, length_m * 0.96, beam_m * 0.94, -0.10, 0.24, 0.74, 0.92, 0.14, false, keel_red, false)
	_build_curved_hull_band(ship, length_m, beam_m, 0.22, 0.56, 0.92, 1.00, 0.22, false, hull_teal, false)
	_build_curved_hull_band(ship, length_m * 1.02, beam_m * 1.02, 0.54, 0.84, 1.00, 1.04, 0.28, false, hull_white, true, deck_teak)

	# Gilded bow figurehead crest & forward anchor bollard on the sweeping foredeck!
	_add_box(ship, Vector3(0.42, 0.18, 0.22), Vector3(length_m * 0.46, 1.12, 0.0), gold_trim, true, Vector3(0.0, 0.0, 18.0))
	_add_cyl(ship, 0.12, 0.15, 0.34, 8, Vector3(length_m * 0.33, 1.04, 0.0), hull_navy)
	_add_box(ship, Vector3(0.18, 0.16, 0.18), Vector3(length_m * 0.44, 1.32, 0.0), amber_glass, false)

	# 2. Row of 6 Brass-Rimmed Glowing Portholes on BOTH Hull Flanks!
	for pi in range(5):
		var px := -1.85 + float(pi) * 0.86
		var u := clampf((px + length_m * 0.5) / length_m, 0.08, 0.88)
		var pz := _hull_half_beam(u, beam_m * 0.5, false) * 1.01
		var py := _hull_sheer_y(u, 0.42, 0.18)
		_add_porthole(ship, Vector3(px, py, pz + 0.02), gold_trim, amber_glass, 0.0, 0.11)
		_add_porthole(ship, Vector3(px, py, -pz - 0.02), gold_trim, amber_glass, 180.0, 0.11)

	# 3. Main Promenade Deck Railings (white stanchions + varnished teak handrail + boarding gap on starboard!)
	var deck_y := 0.86
	for sx_i in range(8):
		var u := 0.06 + float(sx_i) * 0.115
		var rx := lerpf(-length_m * 0.47, length_m * 0.45, u)
		var rz := _hull_half_beam(u, beam_m * 0.49, false)
		var ry := _hull_sheer_y(u, deck_y, 0.24)
		# Leave clean boarding gangway opening near x = -1.2..-0.4 on starboard (+Z) side
		if not (rx > -1.35 and rx < -0.30):
			_add_box(ship, Vector3(0.07, 0.36, 0.07), Vector3(rx, ry + 0.18, rz), hull_white, false)
		_add_box(ship, Vector3(0.07, 0.36, 0.07), Vector3(rx, ry + 0.18, -rz), hull_white, false)
	# Continuous upper teak promenade handrail segments
	_add_box(ship, Vector3(2.25, 0.07, 0.09), Vector3(0.95, deck_y + 0.38, beam_m * 0.48), deck_teak, false)
	_add_box(ship, Vector3(1.18, 0.07, 0.09), Vector3(-2.12, deck_y + 0.36, beam_m * 0.45), deck_teak, false)
	_add_box(ship, Vector3(4.55, 0.07, 0.09), Vector3(-0.15, deck_y + 0.36, -beam_m * 0.47), deck_teak, false)

	# 4. Covered Lower Passenger Lounge Cabin + Overhanging Promenade Sun-Deck Roof!
	var cab_w := 3.55
	var cab_h := 1.06
	var cab_d := 1.48
	var cab_x := -0.45
	_add_box(ship, Vector3(cab_w, cab_h, cab_d), Vector3(cab_x, deck_y + cab_h * 0.5, 0.0), cabin_cream, true)
	_add_box(ship, Vector3(cab_w + 0.06, 0.24, cab_d + 0.06), Vector3(cab_x, deck_y + 0.14, 0.0), hull_teal, false)
	# Warm glowing passenger lounge windows with crisp dark-navy frames, brass mullions & window sills
	for wi in range(4):
		var wx := cab_x - 1.24 + float(wi) * 0.82
		_add_box(ship, Vector3(0.60, 0.48, cab_d + 0.09), Vector3(wx, deck_y + 0.62, 0.0), hull_navy, false)
		_add_box(ship, Vector3(0.48, 0.36, cab_d + 0.12), Vector3(wx, deck_y + 0.62, 0.0), amber_glass, false)
		_add_box(ship, Vector3(0.05, 0.38, cab_d + 0.14), Vector3(wx, deck_y + 0.62, 0.0), gold_trim, false)
		_add_box(ship, Vector3(0.64, 0.055, cab_d + 0.14), Vector3(wx, deck_y + 0.37, 0.0), hull_white, false)
	# Promenade overhang canopy deck + crisp plank top surface + outer white support columns!
	var upper_deck_y := deck_y + cab_h + 0.06
	_add_box(ship, Vector3(cab_w + 0.72, 0.14, beam_m * 0.96), Vector3(cab_x + 0.10, upper_deck_y, 0.0), roof_teal, true)
	_add_box(ship, Vector3(cab_w + 0.78, 0.08, beam_m * 0.98), Vector3(cab_x + 0.10, upper_deck_y + 0.075, 0.0), hull_white, false)
	_add_box(ship, Vector3(cab_w + 0.56, 0.03, beam_m * 0.84), Vector3(cab_x + 0.10, upper_deck_y + 0.115, 0.0), deck_teak, false)
	for col_x: float in [-2.15, -1.05, 0.15, 1.30]:
		for sz: float in [-1.0, 1.0]:
			_add_cyl(ship, 0.05, 0.055, cab_h, 6, Vector3(col_x, deck_y + cab_h * 0.5, sz * (beam_m * 0.44)), hull_white)

	# Upper Sun-Deck White Railings + Crisp Prominent Red-and-White Lifebuoys!
	for sz: float in [-1.0, 1.0]:
		_add_box(ship, Vector3(cab_w + 0.58, 0.075, 0.075), Vector3(cab_x + 0.10, upper_deck_y + 0.38, sz * (beam_m * 0.46)), hull_white, false)
		_add_box(ship, Vector3(cab_w + 0.58, 0.04, 0.05), Vector3(cab_x + 0.10, upper_deck_y + 0.22, sz * (beam_m * 0.46)), hull_navy, false)
		for rx: float in [-2.05, -0.95, 0.20, 1.30]:
			_add_box(ship, Vector3(0.06, 0.32, 0.06), Vector3(rx, upper_deck_y + 0.22, sz * (beam_m * 0.46)), hull_white, false)
	_add_life_ring(ship, Vector3(-1.58, upper_deck_y + 0.26, beam_m * 0.52), Vector3.ZERO, 1.24)
	_add_life_ring(ship, Vector3(-0.32, upper_deck_y + 0.26, beam_m * 0.52), Vector3.ZERO, 1.24)
	_add_life_ring(ship, Vector3(0.92, upper_deck_y + 0.26, beam_m * 0.52), Vector3.ZERO, 1.24)
	_add_life_ring(ship, Vector3(-1.45, upper_deck_y + 0.26, -beam_m * 0.52), Vector3(0.0, 180.0, 0.0), 1.18)
	_add_life_ring(ship, Vector3(0.85, upper_deck_y + 0.26, -beam_m * 0.52), Vector3(0.0, 180.0, 0.0), 1.18)
	# Extra boarding-deck lifebuoy mounted beside main deck starboard rail
	_add_life_ring(ship, Vector3(0.55, deck_y + 0.24, beam_m * 0.52), Vector3.ZERO, 1.04)

	# 5. Upper Wheelhouse / Captain's Bridge with Sharpened Mullioned Panoramic Cabin Windows!
	var br_x := 0.36
	var br_y := upper_deck_y + 0.12
	_add_box(ship, Vector3(1.52, 0.84, 1.46), Vector3(br_x, br_y + 0.42, 0.0), cabin_cream, true)
	# Sloped forward panoramic bridge windscreen + brass mullions + framed side bridge windows!
	_add_box(ship, Vector3(0.20, 0.48, 1.32), Vector3(br_x + 0.74, br_y + 0.52, 0.0), hull_navy, false, Vector3(0.0, 0.0, -14.0))
	_add_box(ship, Vector3(0.22, 0.36, 1.18), Vector3(br_x + 0.76, br_y + 0.52, 0.0), bridge_glass, false, Vector3(0.0, 0.0, -14.0))
	for mz: float in [-0.36, 0.0, 0.36]:
		_add_box(ship, Vector3(0.24, 0.38, 0.05), Vector3(br_x + 0.76, br_y + 0.52, mz), gold_trim, false, Vector3(0.0, 0.0, -14.0))
	_add_box(ship, Vector3(1.12, 0.40, 1.54), Vector3(br_x - 0.04, br_y + 0.52, 0.0), hull_navy, false)
	_add_box(ship, Vector3(0.98, 0.28, 1.58), Vector3(br_x - 0.04, br_y + 0.52, 0.0), bridge_glass, false)
	for smx: float in [-0.34, 0.26]:
		_add_box(ship, Vector3(0.05, 0.30, 1.60), Vector3(br_x + smx, br_y + 0.52, 0.0), gold_trim, false)
	# Overhanging bridge visor roof + port/starboard navigation lamps + mast & radar crossbar!
	_add_box(ship, Vector3(1.88, 0.12, 1.72), Vector3(br_x + 0.10, br_y + 0.88, 0.0), roof_teal, true)
	_add_box(ship, Vector3(1.94, 0.07, 1.78), Vector3(br_x + 0.10, br_y + 0.94, 0.0), gold_trim, false)
	_add_box(ship, Vector3(0.14, 0.14, 0.14), Vector3(br_x + 0.88, br_y + 0.82, -0.82), port_red, false)
	_add_box(ship, Vector3(0.14, 0.14, 0.14), Vector3(br_x + 0.88, br_y + 0.82, 0.82), stbd_green, false)
	# Bridge mast + radar crossbar + warm masthead beacon + fluttering pennant
	_add_cyl(ship, 0.045, 0.065, 1.32, 8, Vector3(br_x + 0.12, br_y + 1.58, 0.0), hull_white, true)
	_add_box(ship, Vector3(0.08, 0.06, 0.92), Vector3(br_x + 0.12, br_y + 1.88, 0.0), gold_trim, false)
	_add_box(ship, Vector3(0.16, 0.18, 0.16), Vector3(br_x + 0.12, br_y + 2.28, 0.0), amber_glass, false)
	var mast_lt := HD2DEnvironment.add_omni_glow(ship, Vector3(br_x + 0.12, br_y + 2.28, 0.25), Color("#FFD86C"), 0.72, 5.2)
	var fl_m := _px_mat(TEX_STONE, Color("#D84A38"), Vector3.ONE, 0.86)
	var flag_piv := Node3D.new()
	flag_piv.position = Vector3(br_x + 0.12, br_y + 2.08, 0.0)
	ship.add_child(flag_piv)
	_add_box(flag_piv, Vector3(0.72, 0.26, 0.03), Vector3(-0.36, 0.0, 0.0), fl_m, true)
	_add_box(flag_piv, Vector3(0.24, 0.16, 0.04), Vector3(-0.22, 0.0, 0.0), gold_trim, false)
	var sways: Array = anim_registry.get("swaying_cloths", []) as Array
	sways.append({ "node": flag_piv, "axis": "y", "amp": 0.22, "speed": 3.4, "phase": phase })
	anim_registry["swaying_cloths"] = sways

	# 6. Tall Raked Striped Smokestack (Teal / Cream / Amber Bands + Live Pixel Steam!)
	var stk_piv := Node3D.new()
	stk_piv.name = "FerrySmokestack"
	stk_piv.position = Vector3(-1.02, upper_deck_y + 0.12, 0.0)
	stk_piv.rotation_degrees = Vector3(0.0, 0.0, 8.0)
	ship.add_child(stk_piv)
	_add_cyl(stk_piv, 0.34, 0.42, 0.68, 10, Vector3(0.0, 0.34, 0.0), hull_teal)
	_add_cyl(stk_piv, 0.32, 0.34, 0.24, 10, Vector3(0.0, 0.80, 0.0), cabin_cream)
	_add_cyl(stk_piv, 0.30, 0.32, 0.22, 10, Vector3(0.0, 1.03, 0.0), gold_trim)
	_add_cyl(stk_piv, 0.28, 0.30, 0.32, 10, Vector3(0.0, 1.30, 0.0), hull_navy)
	stk_piv.add_child(_build_ferry_steam_gpu(Vector3(0.0, 1.54, 0.0)))

	# 7. Wooden Boarding Gangplank Angled Cleanly & Seated Flush onto the Main Pier Deck!
	if add_pier_gangplank:
		var gp := Node3D.new()
		gp.name = "FerryBoardingGangplank"
		# Anchor gangplank cleanly from starboard gangway opening (-0.82, 0.80, +1.03) flush onto pier deck (+Z)!
		var start_local := Vector3(-0.82, 0.78, beam_m * 0.44)
		var end_local := Vector3(-0.82, 0.155, beam_m * 0.44 + 1.45)
		if gangplank_target_world != Vector3.ZERO:
			var rel_end := anchor.global_transform.affine_inverse() * gangplank_target_world if anchor.is_inside_tree() else (gangplank_target_world - anchor.position).rotated(Vector3.UP, deg_to_rad(-yaw_deg))
			var local_deck_y := clampf(gangplank_target_world.y - anchor.position.y, 0.13, 0.22)
			end_local = Vector3(clampf(rel_end.x, -1.75, 0.35), local_deck_y, clampf(rel_end.z, beam_m * 0.44 + 0.90, beam_m * 0.44 + 2.35))
		var mid := (start_local + end_local) * 0.5
		var diff := end_local - start_local
		var gp_len := diff.length()
		var horiz_len := maxf(0.1, Vector2(diff.x, diff.z).length())
		var pitch_ang := rad_to_deg(atan2(diff.y, horiz_len))
		var yaw_gp := rad_to_deg(atan2(diff.x, diff.z))
		gp.position = mid
		gp.rotation_degrees = Vector3(-pitch_ang, yaw_gp, 0.0)
		anchor.add_child(gp)
		# Planked walkway + dark timber side curbs + anti-slip cleats + rope handrails on both sides
		_add_box(gp, Vector3(0.88, 0.085, gp_len + 0.16), Vector3.ZERO, deck_teak, true)
		for sx_c: float in [-0.41, 0.41]:
			_add_box(gp, Vector3(0.06, 0.11, gp_len + 0.16), Vector3(sx_c, 0.025, 0.0), wood_dk, true)
		for ci in range(6):
			var cz := -gp_len * 0.43 + float(ci) * (gp_len * 0.86 / 5.0)
			_add_box(gp, Vector3(0.76, 0.04, 0.065), Vector3(0.0, 0.055, cz), wood_dk, false)
		var rope_m := _px_mat(TEX_STONE, Color("#D6BA82"), Vector3.ONE, 0.92)
		for sx: float in [-0.39, 0.39]:
			_add_box(gp, Vector3(0.06, 0.48, 0.06), Vector3(sx, 0.26, -gp_len * 0.42), wood_dk, true)
			_add_box(gp, Vector3(0.06, 0.48, 0.06), Vector3(sx, 0.26, 0.0), wood_dk, true)
			_add_box(gp, Vector3(0.06, 0.48, 0.06), Vector3(sx, 0.26, gp_len * 0.42), wood_dk, true)
			_add_box(gp, Vector3(0.05, 0.05, gp_len * 0.90), Vector3(sx, 0.46, 0.0), rope_m, false)
		# Flush wooden pier landing plate seated cleanly right under the gangplank foot
		_add_box(anchor, Vector3(1.04, 0.04, 0.42), Vector3(end_local.x, end_local.y + 0.015, end_local.z + 0.06), wood_dk, false, Vector3(0.0, yaw_gp, 0.0))

	# Register warm cabin glow flicker & gentle heavy-vessel bobbing
	var wins: Array = anim_registry.get("flicker_windows", []) as Array
	wins.append({ "mat": amber_glass, "light": mast_lt, "base_e": 0.72, "dusk_e": 1.85, "phase": phase })
	anim_registry["flicker_windows"] = wins

	bobbing_list.append({
		"node": ship,
		"base_y": 0.0,
		"bob_amp": 0.045,
		"roll_amp": 0.032,
		"pitch_amp": 0.018,
		"speed": 1.18,
		"phase": phase,
	})
	return anchor


# ==============================================================================
# 2. COASTAL HARBOR YACHT / CRUISER (Secondary Slip — Sleek Curved-Hull Yacht)
# ==============================================================================

static func build_coastal_yacht(
	world_pos: Vector3,
	yaw_deg: float,
	anim_registry: Dictionary,
	bobbing_list: Array[Dictionary],
	phase: float,
	accent_teal: bool = false
) -> Node3D:
	## Sleek curved-hull coastal yacht with varnished teak foredeck, swept tinted windscreen,
	## cream-and-bronze cabin trim, raked radar arch, masthead light, life-ring & pixel wake ripples!
	var anchor := Node3D.new()
	anchor.name = "CoastalHarborYacht"
	anchor.position = Vector3(world_pos.x, 0.06, world_pos.z)
	anchor.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)

	_add_hull_wake_ripples(anchor, 5.45, 2.50, anim_registry, phase + 1.1)

	var ship := Node3D.new()
	ship.name = "YachtHullRig"
	anchor.add_child(ship)

	var hull_bot := _px_mat(TEX_STONE, Color("#1D5668") if accent_teal else Color("#244456"), Vector3(2.2, 1.0, 1.0), 0.70, 0.12)
	var hull_ivory := _px_mat(TEX_MASONRY, Color("#F6F0E2"), Vector3(2.8, 1.2, 1.0), 0.65)
	var bronze_trim := _px_mat(TEX_STONE, Color("#BC8842"), Vector3.ONE, 0.38, 0.52)
	var navy_trim := _px_mat(TEX_STONE, Color("#183246"), Vector3.ONE, 0.68)
	var teak_deck := _wood_mat(Color("#9A6032"), Vector3(4.8, 2.4, 1.0))
	var cabin_cream := _px_mat(TEX_MASONRY, Color("#EFE6D2"), Vector3(2.2, 1.2, 1.0), 0.72)
	var stripe_col := _px_mat(TEX_STONE, Color("#248898") if accent_teal else Color("#B47A3C"), Vector3.ONE, 0.56, 0.28)
	var glass_tint := _emissive_mat(Color("#5EDCF0"), 1.25)
	glass_tint.albedo_color = Color("#18485A")
	var amber_glow := _emissive_mat(Color("#FFD674"), 1.65)

	var length_m := 4.65
	var beam_m := 1.82

	# 1. Sleek Sculpted Curved-Bow Hull + Varnished Teak Foredeck + Stern Swim Platform!
	_build_curved_hull_band(ship, length_m * 0.96, beam_m * 0.92, -0.08, 0.22, 0.68, 0.90, 0.14, true, hull_bot, false)
	_build_curved_hull_band(ship, length_m, beam_m, 0.20, 0.62, 0.90, 1.02, 0.26, true, hull_ivory, true, teak_deck)
	# Bronze sheer stripe + stern teak swim platform
	_build_curved_hull_band(ship, length_m * 1.01, beam_m * 1.02, 0.46, 0.56, 0.99, 1.02, 0.24, true, stripe_col, false)
	_add_box(ship, Vector3(0.46, 0.11, beam_m * 0.64), Vector3(-length_m * 0.5 - 0.16, 0.22, 0.0), teak_deck, true)

	# Bronze bow pulpit railing & varnished foredeck skylight hatch!
	_add_box(ship, Vector3(0.54, 0.08, 0.56), Vector3(1.18, 0.74, 0.0), bronze_trim, false)
	_add_box(ship, Vector3(0.42, 0.10, 0.44), Vector3(1.18, 0.75, 0.0), glass_tint, false)
	for sz: float in [-1.0, 1.0]:
		_add_box(ship, Vector3(1.18, 0.045, 0.045), Vector3(1.56, 0.98, sz * 0.34), bronze_trim, false, Vector3(0.0, sz * 22.0, 8.0))
		_add_box(ship, Vector3(0.045, 0.26, 0.045), Vector3(1.06, 0.82, sz * 0.56), bronze_trim, false)
	_add_box(ship, Vector3(0.12, 0.14, 0.12), Vector3(2.14, 1.04, 0.0), amber_glow, false)

	# 2. Cream-and-Bronze Salon Cabin + Swept Framed Windscreen + Helm Console & Ship's Wheel!
	var cab_y := 0.64
	_add_box(ship, Vector3(2.05, 0.66, 1.26), Vector3(-0.32, cab_y + 0.33, 0.0), cabin_cream, true)
	# Lower cabin dark-navy trim stripe + crisp upper bronze rub-rail
	_add_box(ship, Vector3(2.09, 0.11, 1.30), Vector3(-0.32, cab_y + 0.08, 0.0), navy_trim, false)
	# Swept raked wraparound windscreen with dark navy frame + bronze center mullion!
	_add_box(ship, Vector3(0.72, 0.50, 1.28), Vector3(0.84, cab_y + 0.36, 0.0), navy_trim, true, Vector3(0.0, 0.0, -34.0))
	_add_box(ship, Vector3(0.66, 0.42, 1.16), Vector3(0.87, cab_y + 0.38, 0.0), glass_tint, false, Vector3(0.0, 0.0, -34.0))
	_add_box(ship, Vector3(0.68, 0.44, 0.06), Vector3(0.88, cab_y + 0.38, 0.0), bronze_trim, false, Vector3(0.0, 0.0, -34.0))
	# Crisp helm console + brass steering wheel visible in aft cockpit!
	_add_box(ship, Vector3(0.30, 0.42, 0.54), Vector3(-1.34, cab_y + 0.24, 0.22), navy_trim, true)
	_add_box(ship, Vector3(0.18, 0.10, 0.46), Vector3(-1.32, cab_y + 0.46, 0.22), bronze_trim, false)
	_add_cyl(ship, 0.15, 0.15, 0.05, 8, Vector3(-1.49, cab_y + 0.40, 0.22), bronze_trim, false, Vector3(0.0, 0.0, 72.0))
	# Sleek curved cabin roof overhang + bronze roof rails & visor brow
	_add_box(ship, Vector3(1.94, 0.12, 1.36), Vector3(-0.24, cab_y + 0.70, 0.0), hull_ivory, true)
	_add_box(ship, Vector3(2.02, 0.07, 1.42), Vector3(-0.24, cab_y + 0.76, 0.0), bronze_trim, false)
	_add_box(ship, Vector3(0.32, 0.08, 1.34), Vector3(0.72, cab_y + 0.72, 0.0), navy_trim, false, Vector3(0.0, 0.0, -14.0))

	# Brass-rimmed glowing cabin portholes & framed side salon accent trim on both sides
	for px: float in [-0.88, -0.26, 0.28]:
		_add_porthole(ship, Vector3(px, cab_y + 0.38, 0.65), bronze_trim, amber_glow, 0.0, 0.11)
		_add_porthole(ship, Vector3(px, cab_y + 0.38, -0.65), bronze_trim, amber_glow, 180.0, 0.11)

	# Aft varnished teak cockpit bench, stern railing & prominent red-and-white side lifebuoys!
	_add_box(ship, Vector3(0.46, 0.26, 1.22), Vector3(-1.76, cab_y + 0.13, 0.0), teak_deck, true)
	_add_box(ship, Vector3(0.78, 0.055, 0.055), Vector3(-1.62, cab_y + 0.40, 0.72), bronze_trim, false)
	_add_box(ship, Vector3(0.78, 0.055, 0.055), Vector3(-1.62, cab_y + 0.40, -0.72), bronze_trim, false)
	_add_life_ring(ship, Vector3(-1.38, cab_y + 0.36, 0.78), Vector3.ZERO, 1.12)
	_add_life_ring(ship, Vector3(-1.54, cab_y + 0.36, -0.78), Vector3(0.0, 180.0, 0.0), 1.02)

	# 3. Sleek Raked Radar Arch, Radar Dome, Masthead Light & Fluttering Pennant!
	var arch_x := -0.78
	for sz: float in [-1.0, 1.0]:
		_add_box(ship, Vector3(0.18, 0.92, 0.12), Vector3(arch_x, cab_y + 1.08, sz * 0.62), cabin_cream, true, Vector3(0.0, 0.0, 20.0))
		_add_box(ship, Vector3(0.20, 0.12, 0.14), Vector3(arch_x - 0.10, cab_y + 1.48, sz * 0.62), bronze_trim, false)
	_add_box(ship, Vector3(0.22, 0.12, 1.36), Vector3(arch_x - 0.15, cab_y + 1.50, 0.0), cabin_cream, true)
	_add_box(ship, Vector3(0.26, 0.06, 1.40), Vector3(arch_x - 0.15, cab_y + 1.56, 0.0), bronze_trim, false)
	# Miniature white radar pod + short mast + warm navigation lamp + fluttering pennant
	_add_cyl(ship, 0.18, 0.20, 0.14, 10, Vector3(arch_x - 0.15, cab_y + 1.65, 0.0), hull_ivory)
	_add_cyl(ship, 0.03, 0.04, 0.76, 6, Vector3(arch_x - 0.18, cab_y + 2.04, 0.0), bronze_trim)
	_add_box(ship, Vector3(0.12, 0.14, 0.12), Vector3(arch_x - 0.18, cab_y + 2.44, 0.0), amber_glow, false)
	var yacht_lt := HD2DEnvironment.add_omni_glow(ship, Vector3(arch_x - 0.18, cab_y + 2.44, 0.20), Color("#FFD86C"), 0.52, 4.2)

	var pen_col := Color("#2488A4") if accent_teal else Color("#E69C32")
	var pen_piv := Node3D.new()
	pen_piv.position = Vector3(arch_x - 0.18, cab_y + 2.26, 0.0)
	ship.add_child(pen_piv)
	_add_box(pen_piv, Vector3(0.56, 0.20, 0.025), Vector3(-0.28, 0.0, 0.0), _px_mat(TEX_STONE, pen_col, Vector3.ONE, 0.85), true)
	var sways: Array = anim_registry.get("swaying_cloths", []) as Array
	sways.append({ "node": pen_piv, "axis": "y", "amp": 0.24, "speed": 3.8, "phase": phase + 0.8 })
	anim_registry["swaying_cloths"] = sways

	var wins: Array = anim_registry.get("flicker_windows", []) as Array
	wins.append({ "mat": amber_glow, "light": yacht_lt, "base_e": 0.52, "dusk_e": 1.45, "phase": phase + 0.6 })
	anim_registry["flicker_windows"] = wins

	bobbing_list.append({
		"node": ship,
		"base_y": 0.0,
		"bob_amp": 0.062,
		"roll_amp": 0.058,
		"pitch_amp": 0.032,
		"speed": 1.55,
		"phase": phase,
	})
	return anchor
