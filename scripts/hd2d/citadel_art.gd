extends RefCounted

# The shell is a clock. Its four enamel quarters follow the same order as
# the doors in the hall, starting at the upper left and moving clockwise.
const League := preload("res://scripts/hd2d/league_stages.gd")
# Shared by the walking map, the seal lights and the 3D architecture.
const HALL_SIZE := Vector2(608, 448)
const LIFT := Vector2(0, -144)
const DOORS := {
	"kaelen": Vector2(-176, -96), "lyra": Vector2(-176, 64),
	"vance": Vector2(176, -96), "petra": Vector2(176, 64),
}
const SEALS := ["kaelen", "vance", "petra", "lyra"]
const BRICK := "res://assets/battle/arena_stadium_brick_soft.png"
const SLATE := "res://assets/battle/arena_outdoor_cobble_soft.png"


# White enamel glyphs are also readable without distinguishing gate colors.
const SIGILS := {
	"kaelen": ["    #    ", "    ##   ", "   ###   ", " # ####  ", " ####### ", "#########", "###  ####", "##    ## ", " ##  ##  "],
	"lyra":   ["      ###", "   ######", "  #### ##", " #### ###", " ### ####", " ## #### ", " # ####  ", "  ##     ", "##       "],
	"vance":  ["    #### ", "   ####  ", "  ####   ", " ####    ", "#########", "   ####  ", "   ###   ", "  ##     ", " ##      "],
	"petra":  ["    #    ", "   ###   ", "  ## ##  ", " ## # ## ", "## ### ##", " ## # ## ", "  ## ##  ", "   ###   ", "    #    "],
}


static func add_gate_badge(stage: Node3D, key: String, center: Vector3) -> void:
	var img := Image.create(40, 40, false, Image.FORMAT_RGBA8)
	var glyph: Array = SIGILS[key]
	var gem: Color = League.SEATS[key].gem
	for y in 40:
		for x in 40:
			var radius := Vector2(x - 19.5, y - 19.5).length()
			if radius > 19.5:
				continue
			var color := Color("#1C162D")
			if radius > 16.5:
				color = Color("#FFE39B") if y < 19 else Color("#BB7031")
			elif radius > 14.0:
				color = gem.darkened(0.19)
			elif x >= 7 and y >= 7 and x < 34 and y < 34 and glyph[floori((y-7)/3.0)][floori((x-7)/3.0)] == "#":
				color = Color("#FFEDC6").lerp(gem, y / 42.0)
			img.set_pixel(x, y, color)
	var face := StandardMaterial3D.new()
	face.albedo_texture = ImageTexture.create_from_image(img)
	face.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	face.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	face.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	HD2DEnvironment.add_quad_screen(stage, Vector2(0.96, 0.96), center, face)


static func _dial(key: String) -> StandardMaterial3D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var enamel: Array[Color] = []
	for seal in SEALS:
		var lit := (GameState.is_councilor_cleared(seal) if key == "lobby" else key in [seal, "champion"])
		enamel.append(League.SEATS[seal].gem if lit else Color("#434357"))
	for y in 128:
		for x in 128:
			var v := Vector2(x-63.5, y-63.5)
			var r := v.length()
			if r > 63.0:
				continue
			var a := fposmod(v.angle() + PI, TAU)
			var c := Color("#111B30")
			var quarter := enamel[int(a / (PI*0.5)) % 4]
			if r > 60 or (r > 47 and r < 49) or (r > 42 and r < 43):
				c = Color("#FCD077") if y < 64 else Color("#B47B47")
			elif r > 51 and r < 58:
				c = Color("#F7D69C") if fmod(a,PI/12) < 0.035 else quarter
			elif r < 40:
				# Chambered ammonite drawn in log-polar coordinates.
				var coil := log(maxf(r, 1.0)) * 5.1 - a
				var band := fposmod(coil, TAU)
				var strut := fposmod(a*15 + sin(band*0.55)*1.35,TAU)
				if band < 0.44 or strut < 0.49:
					c = Color("#FFDB90")
				elif band > 1.0:
					c = quarter.darkened(0.25 + 0.07*floor(band))
			if r < 4:
				c = Color("#FFEDAC")
			image.set_pixel(x,y,c)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(image)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


static func _clock(root: Node3D, key: String, pos: Vector3, size: float, flat := false) -> void:
	var dial := MeshInstance3D.new()
	var face := QuadMesh.new()
	face.size = Vector2.ONE * size
	dial.name = "AmmoniteClock"
	dial.mesh = face
	dial.material_override = _dial(key)
	dial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dial.position = pos
	if flat:
		dial.rotation.x = -PI/2
	root.add_child(dial)
	var hand := Node3D.new()
	dial.add_child(hand)
	var pin := HD2DEnvironment.make_emissive_mat(Color("#FFF5D5"), 0.66)
	HD2DEnvironment.add_box(hand,Vector3(size*0.016,size*0.46,0.012),Vector3(0,size*0.16,0.018),pin,false)
	HD2DEnvironment.add_box(hand,Vector3(size*0.052,size*0.052,0.014),Vector3(0,size*0.38,0.02),pin,false,Vector3(0,0,45))
	hand.rotation.z = 0.82
	var spin := hand.create_tween().set_loops()
	spin.tween_property(hand,"rotation:z",-TAU,48.0).as_relative()


static func _column(root: Node3D, pos: Vector3, h: float, w: float, stone: Material, trim: Material, light: Material) -> void:
	var shaft := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8
	mesh.top_radius = w*0.72
	mesh.bottom_radius = w
	mesh.height = h
	shaft.mesh = mesh
	shaft.position = pos + Vector3.UP*h*0.5
	shaft.material_override = stone
	root.add_child(shaft)
	for y in [0.05,0.17,0.86,0.96]:
		var cap := w*(2.36 if y < 0.1 or y > 0.9 else 1.95)
		HD2DEnvironment.add_box(root,Vector3(cap,h*0.063,cap),pos+Vector3.UP*h*y,trim,false)
	HD2DEnvironment.add_box(root,Vector3(w*0.34,h*0.52,0.035),pos+Vector3(0,h*0.52,w*0.93),light,false)
	HD2DEnvironment.add_box(root,Vector3(w*0.95,w*0.95,w*0.95),pos+Vector3.UP*(h+w*0.58),light,false,Vector3(0,45,45))


static func exterior(pos: Vector3) -> Node3D:
	var hall_root := Node3D.new()
	hall_root.name = "EpochCitadel"
	hall_root.position = pos
	var stone := HD2DEnvironment.make_pixel_mat(SLATE, Color("#60587A"), Vector3(2,2,1))
	var brass := HD2DEnvironment.make_pixel_mat(BRICK, Color("#FFC679"))
	var onyx := HD2DEnvironment.make_pixel_mat(BRICK,Color("#302D49"))
	var sky := HD2DEnvironment.make_emissive_mat(Color("#64D4EF"),0.58)
	var amber := HD2DEnvironment.make_emissive_mat(Color("#FFCD75"),0.80)
	HD2DEnvironment.add_box(hall_root,Vector3(6.72,2.18,2.24),Vector3(0,1.09,-0.22),stone)
	for i in 3:
		HD2DEnvironment.add_box(hall_root,Vector3(7.18-i*0.34,0.16,2.5-i*0.1),Vector3(0,2.18+i*0.15,-0.22),brass if i==1 else onyx)
	# Recess the central gate behind its ribs. Leave the approach and threshold free.
	HD2DEnvironment.add_box(hall_root,Vector3(1.32,1.68,0.18),Vector3(0,0.84,0.99),onyx)
	for side: float in [-1.0,1.0]:
		for i in 3:
			var x := side*(1.32+0.64*i)
			HD2DEnvironment.add_box(hall_root,Vector3(0.43,1.55,0.08),Vector3(x,1.29,0.93),onyx)
			for j in 4:
				HD2DEnvironment.add_box(hall_root,Vector3(0.25,0.22,0.06),Vector3(x,0.88+j*0.31,0.99),sky,false)
		for i in 2:
			var seal: String = SEALS[i if side<0 else 3-i]
			var light := HD2DEnvironment.make_emissive_mat(League.SEATS[seal].gem,0.68)
			_column(hall_root,Vector3(side*(3.19-i*1.55),0,1.05),3.48-i*0.58,0.31,onyx,brass,light)
		_column(hall_root,Vector3(side*0.81,0,1.19),1.92,0.18,stone,brass,amber)
		HD2DEnvironment.add_box(hall_root,Vector3(0.08,1.42,0.06),Vector3(side*0.54,0.72,1.105),amber,false)
		HD2DEnvironment.add_box(hall_root,Vector3(1.73,0.16,1.18),Vector3(side*0.74,2.40,0.73),brass,true,Vector3(0,0,-25*side))
	var dome := MeshInstance3D.new()
	var orb := SphereMesh.new()
	orb.radius = 1.38
	orb.height = 3.15
	orb.radial_segments = 16
	orb.rings = 10
	dome.mesh = orb
	dome.material_override = stone
	dome.position = Vector3(0,2.47,-0.16)
	hall_root.add_child(dome)
	_clock(hall_root,"champion",Vector3(0,2.77,1.41),1.86)
	HD2DEnvironment.add_box(hall_root,Vector3(1.22,0.06,0.45),Vector3(0,0.031,1.22),brass,false)
	return hall_root


static func hall(stage: Node3D,key: String) -> void:
	if key == "lobby":
		_clock(stage, key, Vector3(0, 0.068, 0), 3.24, true)
		for seal in SEALS:
			var landing: Vector2 = DOORS[seal] / 32.0
			var tint: Color = League.SEATS[seal].gem if GameState.is_councilor_cleared(seal) else Color("#706051")
			var lamp := HD2DEnvironment.make_emissive_mat(tint, 0.58)
			for n in 6:
				var point := landing.normalized() * lerpf(2.58, landing.length() - 1.36, n / 5.0)
				HD2DEnvironment.add_box(stage,Vector3(0.14,0.015,0.14),Vector3(point.x,0.043,point.y),lamp,false,Vector3(0,45,0))
		return
	var champion := key == "champion"
	var light := HD2DEnvironment.make_emissive_mat(League.SEATS[key].gem,0.58)
	var stone := HD2DEnvironment.make_pixel_mat(SLATE,Color("#413951"))
	var trim := HD2DEnvironment.make_pixel_mat(BRICK,Color("#D4A369"))
	_clock(stage,key,Vector3(0,2.0 if champion else 1.78,-3.52 if champion else -3.10),2.12 if champion else 1.56)
	for side: float in [-1.0,1.0]:
		for i in 3:
			var pos := Vector3(side*(2.56 if champion else 1.85),0,-2.1+1.87*i)
			_column(stage,pos,1.42 if i==0 else 0.76,0.17,stone,trim,light)
		# The aisle is always clear. These lights sit flush along its sides.
		for j in 6:
			HD2DEnvironment.add_box(stage,Vector3(0.12,0.04,0.12),Vector3(0.97*side,0.075,-0.52+j*0.56),light,false,Vector3(0,45,0))


static func arena(root: Node3D, key: String) -> void:
	var seat: Dictionary = League.SEATS[key]
	var col: Color = seat.gem
	var trim := HD2DEnvironment.make_pixel_mat(BRICK,Color("#D4A369"))
	var stone := HD2DEnvironment.make_pixel_mat(SLATE,Color("#433953"))
	var lamp := HD2DEnvironment.make_emissive_mat(col,0.85)
	var apex := key == "champion"
	_clock(root,key,Vector3(0,0.068,0),3.35 if apex else 2.64,true)
	# The back edge is at -8.4 in singles, -10.2 in doubles. Keep solid
	# silhouettes behind both. Only inlaid floor marks belong in the ring.
	const BACK_RAIL := -10.85
	for side: float in [-1.0,1.0]:
		match key:
			"kaelen":
				root.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side*3.9,0,BACK_RAIL),1.6,false))
			"lyra":
				for i in 4:
					root.add_child(HD2DEnvironment.build_3d_fern_or_tree(Vector3(side*(2.0+1.4*i),0,BACK_RAIL-0.45*i),false,0.62+0.12*i))
			"vance":
				for i in 5:
					var post := Vector3(side*(2.52+0.64*i),0,BACK_RAIL-0.28*i)
					var height := 1.36+i*0.35
					HD2DEnvironment.add_box(root,Vector3(0.12,height,0.11),post+Vector3.UP*(height*0.5),lamp,false)
			"petra":
				root.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(side*3.92,0,BACK_RAIL),1.18,false))
			"champion":
				root.add_child(HD2DEnvironment.build_3d_stone_brazier(Vector3(side*7.1,0,BACK_RAIL),1.1,false))
		for i in 4:
			if not apex and i in [1,2]:
				continue
			var pos := Vector3(side*(2.44+i*1.06),0,BACK_RAIL-0.15*(3-i))
			var h := 1.32 + 0.53*i if apex else 0.84 + 0.32*i
			var gem := HD2DEnvironment.make_emissive_mat(League.SEATS[SEALS[i]].gem,0.68) if apex else lamp
			_column(root,pos,h,0.32,stone,trim,gem)
		for i in 10:
			var a := 0.18 + i*0.135
			var p := Vector3(side*5.95*sin(a),0.065,-5.8*cos(a))
			HD2DEnvironment.add_box(root,Vector3(0.4,0.024,0.105),p,lamp,false,Vector3(0,-side*rad_to_deg(a),0))
		HD2DEnvironment.add_omni_glow(root,Vector3(side*4.3,1.7,-6.8),col,1.24,4.6)
	# Keep the sprites legible against the volcanic and storm backdrops.
	HD2DEnvironment.add_omni_glow(root,Vector3(0,4,1),Color("#FFF3E0"),0.38,10.0)
