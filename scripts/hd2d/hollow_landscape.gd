extends RefCounted
## One plan drives the walkable banks, track, lights and encounter in each hollow.
const SIZE := Vector2(336, 240)
const PLANS := {
	"grotto_triassic_ridge": {
		"nest": Vector2(-46, -34), "bend": 23.0, "stone": Color("#5b3432"),
		"trail": Color("#b97d4e"), "moss": Color("#75643a"), "light": Color("#ffae46"),
		"water": Color("#197b83"), "pools": [Vector3(96,-31,48),Vector3(-109,66,37)],
		"clue": "Three-toed tracks curve left past the ribs.",
	},
	"grotto_jurassic_canopy": {
		"nest": Vector2(52,-28), "bend": -30.0, "stone": Color("#253f3c"),
		"trail": Color("#a18757"), "moss": Color("#528246"), "light": Color("#b7ef72"),
		"water": Color("#258895"), "pools": [Vector3(-100,-32,52),Vector3(114,56,40)],
		"clue": "The ferns rustle to the right of the spring.",
	},
	"grotto_cretaceous_rift": {
		"nest": Vector2(0,-55), "bend": 0.0, "stone": Color("#343955"),
		"trail": Color("#827687"), "moss": Color("#426483"), "light": Color("#56ebff"),
		"water": Color("#244fb3"), "pools": [Vector3(-91,9,61),Vector3(91,-4,61)],
		"clue": "Cross the narrow causeway between the blue pools.",
	},
	"grotto_fusion_verdant_hollow": {
		"nest": Vector2(38,-38), "bend": -38.0, "stone": Color("#463557"),
		"trail": Color("#a47160"), "moss": Color("#49796e"), "light": Color("#fb8ec9"),
		"water": Color("#6545ab"), "pools": [Vector3(-92,-47,51),Vector3(88,56,46)],
		"clue": "A trail curves past the flowering arch.",
	}
}
static var _grounds := {}


static func plan(id: String) -> Dictionary:
	return PLANS.get(id, PLANS.grotto_triassic_ridge)


static func add_banks(body: StaticBody2D, id: String) -> void:
	for pond: Vector3 in plan(id).pools:
		var shape := CircleShape2D.new()
		shape.radius = pond.z - 4.0
		var bank := CollisionShape2D.new()
		bank.position = Vector2(pond.x,pond.y)
		bank.shape = shape
		body.add_child(bank)


static func _point(p: Vector2, h: float = 0.0) -> Vector3:
	return Vector3(p.x / 32.0, h, p.y / 32.0)


static func _track(p: Dictionary, t: float) -> Vector2:
	return Vector2(0,120).bezier_interpolate(Vector2(p.bend,60),Vector2(p.bend,5),p.nest,t)


static func _ground(id: String) -> Texture2D:
	if _grounds.has(id):
		return _grounds[id]
	var p := plan(id)
	var img := Image.create(416,320,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var noise := FastNoiseLite.new()
	noise.seed = id.hash()
	noise.frequency = 0.053
	var center := Vector2(208,160)
	var nest: Vector2 = p.nest
	var channel := PackedFloat32Array()
	channel.resize(320)
	for step in 500:
		var q := _track(p,step / 500.0)
		channel[int(q.y+160)] = q.x
	var rock: Color = p.stone
	var moss: Color = p.moss
	var sand: Color = p.trail
	var water: Color = p.water
	for y in 320:
		for x in 416:
			var v := Vector2(x,y)-center
			var w := noise.get_noise_2d(x,y)
			var fleck := rng.randf()
			var bank := 500.0
			for pond: Vector3 in p.pools:
				bank = minf(bank,v.distance_to(Vector2(pond.x,pond.y))-pond.z)
			var d := v.distance_to(nest)
			var path := minf(d-36.0, absf(v.x-channel[y])-19.0 if v.y >= nest.y else 100.0)
			var col := moss.lerp(rock, 0.12 if w > -0.2 else 0.35)
			if path + w*12.0 < 0:
				col = sand if path + w*12 < -3 else sand.lerp(rock,0.34)
			if bank < 6+w*6:
				col = rock.lightened(0.15 if bank>2 else 0.0)
			if bank < w*4:
				col = water.darkened(0.38 if bank < -13 else 0.08)
				if bank > -2 or (int(v.y)%5 == 0 and noise.get_noise_2d(x*2,y*15)>0.28):
					col = water.lightened(0.43)
			if d < 27:
				col = rock.lerp(sand,0.36 if d<22 else 0.12)
				if absf(d-23) < 0.85 or absf(d-26) < 0.55:
					col = p.light
			var shade := floorf(w*3.0)*0.022 + (0.13 if fleck<0.042 else (-0.11 if fleck>0.91 else 0.0))
			var edge := maxf(absf(v.x)/174.0,absf(v.y)/136.0)
			img.set_pixel(x,y,col.lightened(shade).darkened(smoothstep(0.69,1.12,edge)*0.68))
	# Sparse fern shoots and starflowers stay clear of the path and the pools.
	for i in 730:
		var at := Vector2i(rng.randi_range(45,370),rng.randi_range(42,276))
		var v := Vector2(at)-center
		if v.distance_to(nest)<40 or absf(v.x-channel[at.y])<24: continue
		var dry := true
		for pond: Vector3 in p.pools:
			if v.distance_to(Vector2(pond.x,pond.y))<pond.z+3: dry = false
		if not dry: continue
		img.fill_rect(Rect2i(at,Vector2i(5,2)),moss.darkened(0.28))
		img.fill_rect(Rect2i(at+Vector2i(1,-2),Vector2i(1,3)),moss.lightened(0.24))
		img.set_pixelv(at+Vector2i(3,-1),moss.lightened(0.36))
		if i%11 == 0:
			img.fill_rect(Rect2i(at+Vector2i(0,-3),Vector2i(3,2)),p.light)
	# Three-toed tracks and their sunlit edges run up the sandy bank.
	for step in range(2,13):
		var pos := Vector2i(center+_track(p,step/16.0))+Vector2i(4 if step%2 else -4,0)
		for offset in [Vector2i(0,-3),Vector2i(-2,-2),Vector2i(2,-2),Vector2i.ZERO]:
			img.fill_rect(Rect2i(pos+offset+Vector2i.DOWN,Vector2i(2,2)),sand.lightened(0.27))
			img.fill_rect(Rect2i(pos+offset,Vector2i(2,2)),rock.darkened(0.21))
	_grounds[id] = ImageTexture.create_from_image(img)
	return _grounds[id]


static func _arc(stage: Node3D, pos: Vector3, radius: float, col: Color, lit: bool) -> void:
	# Eroded bone or a bronze survey hoop. The bottom of the ring is buried.
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius*0.84
	mesh.outer_radius = radius
	mesh.rings = 24
	mesh.ring_segments = 7
	var hoop := MeshInstance3D.new()
	hoop.mesh = mesh
	hoop.position = pos
	hoop.rotation.x = PI*0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.79
	if lit:
		mat.emission_enabled = true
		mat.emission = col * 0.55
	hoop.material_override = mat
	stage.add_child(hoop)


static func mouth(id: String) -> Node3D:
	var portal := Node3D.new()
	portal.name = "HollowMouth"
	var p := plan(id)
	var r := 0.93
	var stone: Color = p.stone
	var img := Image.create(60,54,false,Image.FORMAT_RGBA8)
	for y in 54:
		for x in 60:
			var v := Vector2((x-30)/26.0,(y-51)/46.0)
			var d := v.length() + sin(v.angle()*9.0)*0.032
			if d>1.02: continue
			var c := Color("#0c1021").lerp(p.water,maxf(0,v.y+0.21))
			if d>0.78:
				c = stone.lightened(0.20 if d>0.91 else 0.08)
				if posmod(int(v.angle()*46),9)<1: c = stone.darkened(0.35)
			elif d>0.72 and y%7<5: c = p.light
			img.set_pixel(x,y,c)
	var arch := HD2DEnvironment.make_cutout_sprite(ImageTexture.create_from_image(img),r*1.44,Vector3(0,0,-0.13),false,false,false,0.47)
	arch.shaded = false
	portal.add_child(arch)
	for sign_x in [-1,1]:
		portal.add_child(HD2DEnvironment.build_mossy_basalt_boulder(Vector3(sign_x*r*0.79,0,0),r*0.72,0))
		portal.add_child(HD2DEnvironment.build_amber_crystal_cluster(Vector3(sign_x*r*0.59,0,0.21),0.31,false))
	return portal


static func build(stage: Node3D,id: String) -> void:
	var p := plan(id)
	var light: Color = p.light
	var nest := _point(p.nest)
	var plane := PlaneMesh.new()
	plane.size = Vector2(13,10)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "FossilBanks"
	floor_mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = _ground(id)
	mat.roughness = 1.0
	floor_mesh.material_override = mat
	stage.add_child(floor_mesh)
	var relic := HD2DEnvironment.make_cutout_sprite(HD2DEnvironment._get_ammonite_keystone_tex(), 1.06, Vector3(nest.x,0.64,-3.14),false,false,false)
	stage.add_child(relic)
	HD2DEnvironment.add_omni_glow(stage,Vector3(nest.x,1.15,-2.7),light,0.55,1.85)
	for i in range(-5,6):
		var x := i*1.04
		stage.add_child(HD2DEnvironment.build_hex_basalt_cluster(Vector3(x,0,-3.93+sin(i*1.7)*0.28),0.85+0.14*cos(i*2.2),false))
	for side in [-1,1]:
		for row in 6:
			var pos := Vector3(side*(5.4+0.2*sin(row*4.0)),0,-2.65+row*1.19)
			stage.add_child(HD2DEnvironment.build_hex_basalt_cluster(pos,0.86 if row<4 else 0.6,false))
		stage.add_child(HD2DEnvironment.build_hd2d_tree("pine" if id=="grotto_cretaceous_rift" else "cycad", Vector3(4.33*side,0,-3.17),1.03,4+side))
		for i in 3:
			var pos := Vector3(side*(1.32+i*1.42),0,3.64+0.13*cos(i*3.1))
			stage.add_child(HD2DEnvironment.build_mossy_basalt_boulder(pos,0.69+i*0.17,i%2))
		var marker := Vector3(side*0.84,0,3.46)
		stage.add_child(HD2DEnvironment.build_amber_crystal_cluster(marker,0.44,false))
	# The pools are solid. Their centers are safe for taller silhouettes.
	for pond: Vector3 in p.pools:
		var c := _point(Vector2(pond.x,pond.y))
		var radius := pond.z/32.0
		for i in 11:
			var angle := i * TAU/11
			var bank := c+Vector3(cos(angle),0,sin(angle))*radius
			if i%3==0:
				stage.add_child(HD2DEnvironment.build_mossy_basalt_boulder(bank,0.39+i%2*0.13,i%2))
			else:
				var leaf := HD2DEnvironment.make_cutout_sprite(HD2DEnvironment.get_potted_fern_cutout_tex(i%2),0.27+i%3*0.075,bank,i%2==1)
				stage.add_child(leaf)
		if id == "grotto_triassic_ridge":
			for i in 4:
				_arc(stage,c+Vector3(-0.22+i*0.12,-0.18,-0.81+i*0.44),radius*(0.45+sin(i*0.95)*0.29),Color("#a97c53"),false)
		elif id == "grotto_jurassic_canopy":
			stage.add_child(HD2DEnvironment.build_hd2d_tree("cycad",c+Vector3(0.15,0,-0.47),0.69,3))
			for i in range(-1,2):
				stage.add_child(HD2DEnvironment.build_mossy_stepping_stone(c+Vector3(i*0.41,0,0.27+sin(i)*0.17),0.55))
		elif id == "grotto_cretaceous_rift":
			for i in range(-1,2):
				stage.add_child(HD2DEnvironment.build_amber_crystal_cluster(c+Vector3(i*0.65,0,-0.63+abs(i)*0.25),1.1-abs(i)*0.41,false))
		else:
			_arc(stage,c,radius*0.72,Color("#986538"),false)
			_arc(stage,c+Vector3(0,0,0.02),radius*0.55,light,true)
			stage.add_child(HD2DEnvironment.build_flower_bed(c+Vector3(0,0,0.3),Vector2(1.5,0.65)))
		HD2DEnvironment.add_omni_glow(stage,c+Vector3(0,0.68,0),p.water,1.18,2.5)
	HD2DEnvironment.add_omni_glow(stage,nest+Vector3(0,1.34,0),light,1.05,4.1)
	stage.add_child(HD2DEnvironment.build_volumetric_light_shaft(nest+Vector3(0,2.30,0),1.31,4.45,Vector3(-9,0,13),light,0.12))
