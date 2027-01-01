extends RefCounted

## Bellwick is built around a tidal nursery. The lit repair bridge and the
## timber footbridge both cross it, so the inspector can make a full circuit.
const Env = preload("res://scripts/hd2d/hd2d_environment.gd")
const BRIDGES := [14, 24]
const CRATES := [Vector2(10.8,11), Vector2(37,11.6), Vector2(44.1,26.6), Vector2(6.7,23.8)]
const GROVES := [Vector2(6,9),Vector2(19,7),Vector2(22,10),Vector2(34,8),Vector2(45,7),Vector2(47,15),
		Vector2(6,17),Vector2(21,20),Vector2(33,21),Vector2(45,23),Vector2(7,31),Vector2(20,31),Vector2(11,35)]


static func barriers(zone: Node2D, body: StaticBody2D) -> void:
	for tree: Vector2 in GROVES:
		zone._add_rect_to_body(body, Rect2(tree * 16.0 - Vector2(11, 5), Vector2(20, 12)))
	for crate: Vector2 in CRATES:
		zone._add_rect_to_body(body, Rect2(crate * 16.0 - Vector2(9, 5), Vector2(18, 10)))
	zone._add_rect_to_body(body, Rect2(166, 367, 52, 8)) # Drying net
	zone._add_rect_to_body(body, Rect2(257, 175, 27, 9)) # Pipes
	for z: int in BRIDGES:
		for side: int in [-1, 1]:
			zone._add_rect_to_body(body, Rect2(343, (z + 0.5 + side * 1.48) * 16 - 2, 194, 4))


static func paint(zone: Node2D) -> void:
	var ground: TileMapLayer = zone.ground_layer
	var detail: TileMapLayer = zone.detail_layer
	for y: int in zone.map_tiles_h:
		var curve := 27.0 + 1.8 * sin(y * 0.29)
		var width := 3.3 + 1.1 * cos(0.49 * y) + maxf(0.0, (y - 25) * 0.54)
		for x: int in zone.map_tiles_w:
			var cell := Vector2i(x, y)
			var delta := absf(x - curve)
			var estuary := y > 28.5 + 1.6 * sin(x * 0.52) and x > 24
			var sea := x > 49 + 1.6 * cos(y * 0.39) or x < 3 + 1.7 * sin(y * 0.31)
			if delta <= width or sea or estuary:
				ground.set_cell(cell, 0, zone.ATLAS_TILE_WATER)
				zone.roof_canopy_layer.erase_cell(cell)
	# Lanes have flared landings. Keep the banks clear for fishing.
	for path: PackedVector2Array in [
		PackedVector2Array([Vector2(15,37),Vector2(15,29),Vector2(12,26),Vector2(8,26),Vector2(8,24)]),
		PackedVector2Array([Vector2(12,26),Vector2(17,23),Vector2(19,17),Vector2(14,14),Vector2(14,11)]),
		PackedVector2Array([Vector2(40,10),Vector2(40,14),Vector2(37,18),Vector2(37,22),Vector2(40,24),Vector2(40,27)]),
	]:
		for i in range(1, path.size()):
			var steps := ceili(path[i - 1].distance_to(path[i]))
			for k in steps + 1:
				var center := Vector2i(path[i - 1].lerp(path[i], float(k) / steps).round())
				for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var cell := center + Vector2i(offset)
					if cell.y < zone.map_tiles_h:
						detail.set_cell(cell, 0, zone.ATLAS_TILE_ROAD)
						zone.roof_canopy_layer.erase_cell(cell)
	for z: int in BRIDGES:
		for x in range(14, 42):
			for y in range(z - 1, z + 2):
				var cell := Vector2i(x, y)
				detail.set_cell(cell, 0, zone.ATLAS_TILE_SKYBRIDGE if x >= 21 and x < 34 else zone.ATLAS_TILE_ROAD)
				zone.roof_canopy_layer.erase_cell(cell)
	for x in range(38, 43):
		for y in range(26, 32):
			var cell := Vector2i(x, y)
			detail.set_cell(cell, 0, zone.ATLAS_TILE_SKYBRIDGE)
			zone.roof_canopy_layer.erase_cell(cell)
	zone._carve_border_opening(Vector2(248, 590), zone.ATLAS_TILE_ROAD)


static func _spar(stage: Node3D, start: Vector3, finish: Vector3, radius: float, mat: Material) -> void:
	var rod := CylinderMesh.new()
	rod.radial_segments = 10
	rod.rings = 1
	rod.material = mat
	rod.top_radius = radius * 0.87
	rod.bottom_radius = radius
	rod.height = start.distance_to(finish) + 0.015
	var span := MeshInstance3D.new()
	span.mesh = rod
	span.position = (start + finish) * 0.5
	span.quaternion = Quaternion(Vector3.UP, (finish - start).normalized())
	stage.add_child(span)


static func build(stage: Node3D) -> void:
	var cedar := Env.make_interior_wood_mat(Color("#45291f"))
	var rope := Env.make_interior_wood_mat(Color("#c79862"))
	var copper := Env.make_interior_wood_mat(Color("#8f4824"))
	var patina := Env.make_interior_wood_mat(Color("#134044"))
	var ivory := Env.make_interior_wood_mat(Color("#aa9074"))
	var amber := Env.make_emissive_mat(Color("#ffb240"), 1.1)
	var mint := Env.make_emissive_mat(Color("#52ffda"), 1.12)
	for z: int in BRIDGES:
		var rail := patina if z == 14 else cedar
		for side: int in [-1, 1]:
			var edge := z + 0.5 + side * 1.48
			for x in range(21, 34, 3):
				var a := Vector3(x + 0.5, 0.91, edge)
				_spar(stage, a - Vector3.UP * 1.3, a, 0.14, rail)
				_spar(stage, a, a + Vector3.UP * 0.08, 0.16, copper)
				_spar(stage, a + Vector3.UP * 0.08, a + Vector3.UP * 0.23, 0.10, mint if z == 14 else amber)
				if x < 33:
					if z == 14:
						_spar(stage, a, a + Vector3.RIGHT * 3, 0.065, copper)
						_spar(stage, a - Vector3.UP * 0.34, a + Vector3(3,-0.34,0), 0.035, mint)
					else:
						var last := a
						for i in range(1, 7):
							var point := a + Vector3(i * 0.5, -0.26 * sin(PI * i / 6.0), 0.0)
							_spar(stage, last, point, 0.042, rope)
							last = point
	# Gus rests the rod in a brass lock on the north rail while he battles.
	var butt := Vector3(25.60, 0.72, 13.29)
	var tip := Vector3(26.48, 1.93, 11.44)
	var float_at := Vector3(26.50, 0.104, 11.27)
	_spar(stage, Vector3(25.69, 0.21, 13.02), Vector3(25.69, 0.99, 13.02), 0.064, patina)
	_spar(stage, Vector3(25.69, 0.88, 13.02), Vector3(25.69, 0.98, 13.02), 0.104, rope)
	_spar(stage, butt, tip, 0.024, cedar)
	_spar(stage, butt, butt.lerp(tip, 0.19), 0.048, rope)
	_spar(stage, tip, float_at, 0.008, ivory)
	_spar(stage, float_at - Vector3.UP * 0.053, float_at, 0.068, ivory)
	_spar(stage, float_at, float_at + Vector3.UP * 0.103, 0.055, copper)
	# Soft landings and lily backwaters upstream of the two decks.
	for i in 18:
		var z := 3.5 + (i % 6) * 1.41 + floori(i / 6.0) * 0.29
		if i >= 12:
			z += 12.0
		var x := 27.0 + 1.8 * sin(z * 0.29) + 2.0 * cos(i * 1.9)
		stage.add_child(Env.build_lily_pad_sprite(Vector3(x,0.074,z), i % 3 == 1, 0.72 + (i % 3)*0.13, i*47.0))
	# The ribs slope out of the shallows towards the sea. The last one carries
	# the hydrophone that gives the youngsters their heading.
	for i in 7:
		var base := Vector3(31.5 + i * 0.94, -0.35, 31.4 + 0.6 * sin(i * 0.90))
		var length := 1.12 + 1.5 * sin(i * 0.44)
		var last := base
		for part in range(1, 7):
			var angle := 1.29 * part / 6.0
			var end := base + Vector3(1.5 * (cos(angle) - 1.0), length * sin(angle), length * 0.44 * (cos(angle) - 1.0))
			_spar(stage, last, end, 0.22 - part * 0.024, ivory)
			last = end
	for x: int in [38, 43]:
		for z: int in [27, 31]:
			_spar(stage, Vector3(x,-0.42,z), Vector3(x,1.18,z), 0.17, cedar)
			_spar(stage, Vector3(x,1.18,z), Vector3(x,1.39,z), 0.15, amber)
	# Gallows for the twin brass signal bells and the electric pulse repeater.
	for x in [38.0, 43.0]:
		_spar(stage, Vector3(x,0,26), Vector3(x,3.0,26), 0.13, patina)
		var end := Vector3(x,3.0,26) + Vector3.RIGHT * (0.82 if x < 40 else -0.82)
		_spar(stage, Vector3(x,3.0,26), end, 0.12, copper)
		_spar(stage, end - Vector3.UP * 0.53, end, 0.21, copper)
		_spar(stage, end - Vector3.UP * 0.67, end - Vector3.UP * 0.53, 0.29, mint)

	_bank_gardens(stage)
	_net_rack(stage, Vector3(12, 0, 23.2), cedar, rope, patina)
	# The old steam fittings on the workshop wall. Short pipes were made
	# for the passenger engines and long ones for the ore trains.
	for i in 5:
		var root := Vector3(16.2 + 0.34*i,0.08,11.28)
		var cap := root + Vector3(0,1.6 + sin(i * 0.81)*0.9,0)
		_spar(stage, root, cap, 0.154, copper)
		_spar(stage, cap, cap + Vector3.UP * 0.11, 0.187, patina)
		_spar(stage, cap - Vector3.UP * 0.27, cap - Vector3.UP * 0.19, 0.165, amber)


static func _bank_gardens(stage: Node3D) -> void:
	for grove: Vector2 in GROVES:
		var seed_id := int(grove.x * 3 + grove.y)
		var base := Vector3(grove.x,0.0,grove.y)
		stage.add_child(Env.build_hd2d_tree("triassic_broadleaf" if seed_id % 3 else "cycad_palm", base,
			0.77 + 0.09 * (seed_id % 4), seed_id, Color("#abd69d")))
		stage.add_child(Env.build_3d_fern_or_tree(base + Vector3(0.54,0,0.30), false,0.85))
		stage.add_child(Env.build_mossy_basalt_boulder(base + Vector3(-0.65,0,0.1),0.63,seed_id%3))
	for garden: Vector2 in [Vector2(12,11.5),Vector2(17.6,12.1),Vector2(37.7,10.9),Vector2(43.3,10.9),Vector2(18.6,27.7),Vector2(6,25),Vector2(42.9,19)]:
		stage.add_child(Env.build_flower_bed(Vector3(garden.x,0.03,garden.y),Vector2(2.35,0.83)))
	for spot: Vector2 in [Vector2(21.5,11.1),Vector2(22,16.8),Vector2(32.8,11.6),Vector2(32.8,16.8),
		Vector2(18.8,25.9),Vector2(36.7,27.6),Vector2(45.5,27.2),Vector2(10.1,24.4),Vector2(9.9,29.3),Vector2(14,19)]:
		var pos := Vector3(spot.x,0.02,spot.y)
		stage.add_child(Env.build_mossy_basalt_boulder(pos,0.79,int(spot.x)%3))
		stage.add_child(Env.build_3d_fern_or_tree(pos + Vector3(0.47,0.01,0.32),false,0.67))
	for crate: Vector2 in CRATES:
		stage.add_child(Env.build_3d_supply_crates(Vector3(crate.x,0.04,crate.y),sin(crate.x)*12.0))


static func _net_rack(stage: Node3D, base: Vector3, wood: Material, rope: Material, cord: Material) -> void:
	for x: int in [-1,1]:
		var foot := base + Vector3(x*1.52,0,0)
		_spar(stage, foot, foot + Vector3.UP*1.8,0.11,wood)
	for i in 10:
		var hook := base + Vector3(-1.5 + i/3.0,1.6 - 0.34*sin(i*PI/9),0)
		if i < 9:
			var right := hook + Vector3(1.0/3.0,0.34*(sin(i*PI/9)-sin((i+1)*PI/9)),0)
			_spar(stage,hook,right,0.046,rope)
			for row in 4:
				var drop := Vector3.DOWN * row * 0.23
				_spar(stage,hook+drop,right+drop+Vector3.DOWN*0.23,0.017,cord)
				_spar(stage,right+drop,hook+drop+Vector3.DOWN*0.23,0.017,cord)
