extends Node3D

# A split ammonite induction coil doubles as the survey station's power meter.
const E=preload("res://scripts/hd2d/hd2d_environment.gd")
var halo:Node3D
var scan:Node3D
var wire:StandardMaterial3D
var lights=[]
var idle:StandardMaterial3D
var live=false
var time=0.
var mark:Sprite3D

func cylinder(root,a,b,r,rt,m):
	var node=MeshInstance3D.new()
	var barrel=CylinderMesh.new()
	barrel.radial_segments=12
	barrel.rings=1
	barrel.height=a.distance_to(b)
	barrel.top_radius=rt
	barrel.bottom_radius=r
	node.mesh=barrel
	node.material_override=m
	node.position=(a+b)*.5
	node.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	root.add_child(node)
	return node

func build(active:bool,portable:=false):
	var carbon=E.make_interior_wood_mat(Color("29363f"),Vector3.ONE)
	var brass=E.make_interior_wood_mat(Color("ba7f41"),Vector3.ONE)
	wire=StandardMaterial3D.new()
	wire.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	idle=wire.duplicate()
	idle.albedo_color=Color("375059")
	cylinder(self,Vector3.ZERO,Vector3.UP*.24,.62,.51,carbon)
	cylinder(self,Vector3.UP*.22,Vector3.UP*.32,.53,.45,brass)
	cylinder(self,Vector3.UP*.32,Vector3.UP*.82,.42,.35,carbon)
	cylinder(self,Vector3.UP*.75,Vector3.UP*.92,.35,.49,brass)
	cylinder(self,Vector3.UP*.91,Vector3.UP*.95,.45,.44,wire)
	for x in [-1,1]:
		var a=Vector3(x*.51,.34,0)
		cylinder(self,a,a+Vector3(.10*x,.91,-.12),.082,.061,carbon)
		cylinder(self,a+Vector3(.10*x,.91,-.12),a+Vector3(.10*x,.99,-.12),.076,.055,wire)
	for i in 9:
		var a=i*.27-1.08
		var n=E.add_box(self,Vector3(.065,.16+.12*(i%3),.046),Vector3(.4*sin(a),.53,.4*cos(a)),idle,false)
		n.rotation.y=a
		lights.append(n)
	halo=Node3D.new()
	halo.position=Vector3.UP*1.4
	add_child(halo)
	halo.add_child(E.build_amber_crystal_cluster(Vector3.DOWN*.33,.58,true))
	scan=Node3D.new()
	halo.add_child(scan)
	for j in 2:
		var mesh=MeshInstance3D.new()
		var torus=TorusMesh.new()
		torus.inner_radius=.43+j*.115
		torus.outer_radius=torus.inner_radius+.018
		torus.ring_segments=6
		torus.rings=40
		mesh.mesh=torus
		mesh.rotation.z=.42-j*.89
		mesh.material_override=wire
		scan.add_child(mesh)
	mark=E.make_cutout_sprite(load("res://assets/props/fossil_ammonite_px.png"),.55,Vector3(0,.02,.26))
	halo.add_child(mark)
	if portable:scale=Vector3.ONE*.73
	power(active)
	time=position.x*.43

func power(on:bool):
	live=on
	wire.albedo_color=Color("6afffa" if live else "ffac4d")
	scan.visible=on

func _process(dt):
	time+=dt
	scan.rotation.y=time*1.1
	halo.position.y=1.43+.063*sin(time*2.7) if live else 1.26
	for i in lights.size():
		lights[i].material_override=wire if i<=(int(time*5.)%10 if live else 1) else idle

func on_survey(key:String,value:Variant,affected:Array[String]):
	if key in affected and int(value)>=5:
		visible=true
		power(true)
		set_process(true)
