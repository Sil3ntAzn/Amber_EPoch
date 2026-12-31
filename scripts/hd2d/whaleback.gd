extends RefCounted

## The old ore line. Units are tiles in the HD stage. The rails follow the
## deck outline including the two passing bays cut into its centre.
const Env = preload("res://scripts/hd2d/hd2d_environment.gd")


static func _beam(stage: Node3D, a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var delta := b - a
	Env.add_box(stage, Vector3(delta.length() + 0.03, width, width), (a + b) * 0.5,
		mat, false, Vector3(0, 0, rad_to_deg(atan2(delta.y, delta.x))))


static func build(stage: Node3D) -> void:
	var iron := Env.make_interior_wood_mat(Color("#23374a"))
	var rust := Env.make_interior_wood_mat(Color("#af5731"))
	var brass := Env.make_interior_wood_mat(Color("#ffc662"))
	var bone := Env.make_interior_wood_mat(Color("#f6ddad"))
	var lamps := Env.make_emissive_mat(Color("#ffb440"), 2.2)
	var pilot := Env.make_emissive_mat(Color("#43f5dc"), 1.55)
	for side: int in [-1, 1]:
		var z := 14.0 + side * 2.0
		var overlook := 14.0 + side * 5.0
		for rail: Vector2 in [Vector2(10, 28), Vector2(36, 54), Vector2(29, 35)]:
			var depth := overlook if rail.x == 29 else z
			var length := rail.y - rail.x
			var mid := rail.x + length * 0.5
			Env.add_box(stage, Vector3(length, 0.52, 0.26), Vector3(mid, 0, depth), iron)
			Env.add_box(stage, Vector3(length, 0.12, 0.16), Vector3(mid, 0.76, depth), brass)
			Env.add_box(stage, Vector3(length, 0.09, 0.09), Vector3(mid, 0.47, depth), rust)
			for i in range(int(rail.x), int(rail.y) + 1, 2):
				Env.add_box(stage, Vector3(0.19, 0.85, 0.19), Vector3(i, 0.51, depth), iron)
				Env.add_box(stage, Vector3(0.25, 0.13, 0.25), Vector3(i, 0.97, depth), pilot if i % 4 == 0 else brass)
		for x: int in [28, 36]:
			Env.add_box(stage, Vector3(0.16, 0.60, 2.1), Vector3(x, 0.47, z + side), rust)
			Env.add_box(stage, Vector3(1.12, 0.15, 0.14), Vector3(x + (0.5 if x < 32 else -0.5), 0.76, z + side * 2), brass)
			Env.add_box(stage, Vector3(0.16, 0.60, 1.1), Vector3(x + (1 if x < 32 else -1), 0.47, z + side * 2.5), iron)
		for x: int in [19, 45]:
			for k: int in [-1, 1]:
				Env.add_box(stage, Vector3(0.32, 0.034, 3.85), Vector3(x + k * 6.0, 0.22, z - side * 2), rust, false)
			var height := 4.15 if side < 0 else 0.69
			Env.add_box(stage, Vector3(0.54, height, 0.56), Vector3(x, height/2, z), rust)
			for y: float in [0.35, height - 0.15]:
				Env.add_box(stage, Vector3(0.70, 0.26, 0.70), Vector3(x, y, z), iron)
			Env.add_box(stage, Vector3(0.44, 0.57, 0.44), Vector3(x, height + 0.28, z), lamps)
			Env.add_box(stage, Vector3(0.66, 0.12, 0.66), Vector3(x, height + 0.6, z), brass)
			if side < 0:
				for k: int in [-1, 1]:
					var last := Vector3(x, height, z)
					for j in range(1, 10):
						var top := Vector3(x + j*k, 0.82 + 3.24 * pow(1.0 - j / 9.0, 2), z)
						_beam(stage, last, top, 0.11, iron)
						if j % 2 == 0: _beam(stage, top, Vector3(top.x, 0.77, z), 0.054, brass)
						last = top
		Env.add_box(stage, Vector3(44, 0.03, 0.10), Vector3(32, 0.217, 14 + side*0.81), brass, false)
	# An eroded rib cage breaches the narrows just offshore.
	for i in range(6):
		var x := 26.4 + i * 1.74
		var z := 5.8 + sin(i * 0.78)
		var h := 1.25 + sin(i * 0.59) * 1.37
		for k: int in [-1, 1]:
			var last := Vector3(x - 0.21, -0.2, z + k * h * 0.62)
			for j in range(1, 5):
				var t := j * 0.31
				var next := Vector3(x - 0.21 - j * 0.095, sin(t)*h, z + k*h*0.62*cos(t))
				var rib := Env.add_box(stage, Vector3(0.41 - j*0.05, last.distance_to(next) + 0.10, 0.42 - j*0.042), (last+next)/2, bone)
				rib.quaternion = Quaternion(Vector3.UP, (next-last).normalized())
				last = next
