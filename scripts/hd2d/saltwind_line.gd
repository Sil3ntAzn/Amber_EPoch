extends Node3D
## The dawn car rides the same parabolic span as its two running wheels.
## All motion is driven by shot time so a skip, replay or preview is deterministic.
const E = preload("res://scripts/hd2d/hd2d_environment.gd")
var parked := false
var truck := Node3D.new()
var cabin := Node3D.new()
var wheels: Array[Node3D] = []
var glass := StandardMaterial3D.new()
var lamps: Array[StandardMaterial3D] = []


func _wire(x: float) -> Vector3:
	return Vector3(x, 2.46 + x * 0.057 + 0.009 * x * x, -2.9 - x * 0.18)


func _bar(parent: Node3D, a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var bar := E.add_box(parent, Vector3(a.distance_to(b) + .008, width, width), (a + b) / 2, mat, false)
	bar.quaternion = Quaternion(Vector3.RIGHT, (b - a).normalized())


func _wheel(parent: Node3D, at: Vector3, r: float, mat: Material) -> Node3D:
	var hub := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = r
	disc.bottom_radius = r
	disc.height = .09
	disc.radial_segments = 16
	hub.mesh = disc
	hub.material_override = mat
	hub.position = at
	hub.rotation.x = PI/2
	parent.add_child(hub)
	return hub


func _ready() -> void:
	var iron := E.make_interior_wood_mat(Color("293040"))
	var enamel := E.make_interior_wood_mat(Color("702c32"))
	var trim := E.make_interior_wood_mat(Color("b37c46"))
	var cream := E.make_interior_plaster_mat(Color("986740"))
	var pane := glass
	pane.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pane.albedo_color = Color("2c3b57")
	var brass := E.make_interior_wood_mat(Color("9c6431"))
	var seats := E.make_interior_wood_mat(Color("392c38"))
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = Color("95b7c5")
	var extent := 5 if parked else 26
	if parked:
		for edge in [-extent,extent]:
			var joint := _wire(edge * .5)
			var foot := Vector3(joint.x,0,joint.z)
			_bar(self,foot,joint+Vector3.UP*.26,.16,iron)
			E.add_box(self,Vector3(.47,.28,.47),foot+Vector3.UP*.135,iron)
			E.add_box(self,Vector3(.52,.06,.52),foot+Vector3.UP*.28,brass)
			E.add_box(self,Vector3(.38,.38,.32),joint+Vector3.UP*.09,enamel)
			for j in 2:
				E.add_box(self,Vector3(.19,.054,.19),foot+Vector3.UP*(.6+.16*j),trim)
	for k in range(-extent,extent):
		var a := _wire(k * .5)
		var b := _wire((k+1) * .5)
		_bar(self,a,b,.039,iron)
		var upper := Vector3(0,.18,0)
		_bar(self,a+upper,b+upper,.018,iron)
	add_child(truck)
	for sign_x in [-1,1]:
		var x: float = sign_x * .38
		var axle := Vector3(x,.09,0)
		var wheel := _wheel(truck,axle,.104,iron)
		E.add_box(wheel,Vector3(.156,.036,.035),Vector3(0,.058,0),trim,false)
		wheels.append(wheel)
		_bar(truck,axle,Vector3(0,-.26,0),.068,iron)
	_bar(truck,Vector3(-.5,-.04,0),Vector3(.5,-.04,0),.055,trim)
	truck.add_child(cabin)
	cabin.position.y = -.24
	for sign_x in [-1,1]:
		_bar(cabin,Vector3.ZERO,Vector3(.72*sign_x,-.36,0),.06,iron)
	# Rounded roof courses, an enamel skirt and a backlit clerestory.
	for row in [[2.45,-.37,1.05,.085,iron],[2.31,-.30,.94,.08,enamel],
			[1.88,-.24,.72,.06,trim],[2.22,-.82,.89,.84,cream],
			[2.24,-1.27,.92,.36,enamel],[2.18,-1.49,.88,.085,iron],
			[2.26,-1.11,.94,.048,trim],[2.19,-1.426,.94,.034,trim]]:
		E.add_box(cabin,Vector3(row[0],row[3],row[2]),Vector3(0,row[1],0),row[4],false)
	for i in range(-2,3):
		var x := i*.42
		E.add_box(cabin,Vector3(.39,.61,.925),Vector3(x,-.755,0),iron,false)
		E.add_box(cabin,Vector3(.33,.525,.936),Vector3(x,-.75,0),pane,false)
		E.add_box(cabin,Vector3(.33,.039,.95),Vector3(x,-.59,0),trim,false)
		E.add_box(cabin,Vector3(.31,.1,.948),Vector3(x,-.507,0),cream,false)
		E.add_box(cabin,Vector3(.28,.085,.02),Vector3(x,-.961,.475),seats,false)
		E.add_box(cabin,Vector3(.29,.021,.02),Vector3(x,-.915,.475),brass,false)
		for dx in [-.09,-.037]:
			_bar(cabin,Vector3(x+dx,-.78,.478),Vector3(x+dx+.067,-.64,.478),.016,shine)
		if i==0:
			E.add_box(cabin,Vector3(.026,.53,.028),Vector3(0,-.75,.48),iron,false)
		if abs(i) < 2:
			var lamp := StandardMaterial3D.new()
			lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			lamps.append(lamp)
			_wheel(cabin,Vector3(x,-1.27,.46),.092,iron)
			_wheel(cabin,Vector3(x,-1.27,.48),.06,lamp)
		else:
			for j in 3:
				E.add_box(cabin,Vector3(.21,.018,.018),Vector3(x,-1.22-.05*j,.47),iron,false)
	for side in [-1,1]:
		E.add_box(cabin,Vector3(.038,.56,.69),Vector3(side*1.11,-.75,0),iron,false)
		E.add_box(cabin,Vector3(.042,.485,.63),Vector3(side*1.115,-.75,0),pane,false)
		E.add_box(cabin,Vector3(.18,.115,.24),Vector3(side*1.105,-1.25,0),pane,false)
		E.add_box(cabin,Vector3(.17,.12,.6),Vector3(side*.8,-1.56,0),iron,false)
	pose(8.75/18.9 if parked else 0.0)


func pose(t: float) -> void:
	var x := lerpf(-8.75,10.15,t)
	var a := _wire(x-.38)
	var b := _wire(x+.38)
	truck.position = _wire(x)
	truck.rotation.y = atan(.18)
	truck.rotation.z = atan2(b.y-a.y,Vector2(b.x-a.x,b.z-a.z).length())
	cabin.rotation.z = -truck.rotation.z + .026*sin(t*TAU*2.35)
	for wheel in wheels:
		wheel.rotation.y = -x/.104
	for i in lamps.size():
		var age := t*5.2 - (1.64 + .42*i)
		lamps[i].albedo_color = Color("372737") if age<0 else Color("6effff").lerp(Color.WHITE,exp(-age*4.))
	glass.albedo_color = Color("293c59").lerp(Color("ffb760"),smoothstep(.477,.523,t))
