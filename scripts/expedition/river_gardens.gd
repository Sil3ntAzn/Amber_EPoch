extends Node3D

# Each span has its own grade. A single elevation function carries the treads,
# handrails, trainer, companions and their ground shadows.
const E=preload("res://scripts/hd2d/hd2d_environment.gd")
const GROUP=["lock","swing","elder","archway"]
var rng=RandomNumberGenerator.new()
var style=""
var leaf
var colors={}
var mats={}
var lights=[]
var points=[]
var pollen=[]
var hero
var backdrop
var water_level=-1.12

static func optics(node:Node, strong:bool, warm:bool):
	var layer=CanvasLayer.new()
	layer.layer=4
	node.add_child(layer)
	var film=ColorRect.new()
	layer.add_child(film)
	film.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/lens.gdshader")
	mat.set_shader_parameter("softness",.76 if strong else .59)
	mat.set_shader_parameter("haze",0.74 if strong else 0.31)
	mat.set_shader_parameter("wash",Color("ffe0ab") if warm else Color("accddd"))
	film.material=mat

func material(code:String,pattern:=3,size:=1.0):
	var key=code+str(pattern)+str(size)
	if key in mats:return mats[key]
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/old_stone.gdshader")
	m.set_shader_parameter("dye",Color(code))
	m.set_shader_parameter("pattern",pattern)
	m.set_shader_parameter("size",size)
	mats[key]=m
	return m

func begin():
	leaf=SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)

func flush():
	var mesh=MeshInstance3D.new()
	mesh.mesh=leaf.commit()
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/riverside.gdshader")
	mesh.material_override=m
	add_child(mesh)
	leaf=null

func plant(center:Vector3,wide:Vector3,high:Vector3,c:Color):
	leaf.set_normal(Vector3.UP)
	leaf.set_color(c.srgb_to_linear())
	leaf.set_uv(Vector2.ZERO)
	leaf.add_vertex(center-wide)
	leaf.add_vertex(center+wide)
	leaf.set_uv(Vector2.ONE)
	leaf.add_vertex(center+high)

func tuft(at:Vector3,n:int,tint:Color,rad:float,height:float):
	for i in n:
		var a=rng.randf()*TAU
		var side=Vector3(sin(a),0,cos(a))
		var p=at+side*rng.randf()*rad
		var h=rng.randf_range(0.38,1.3)*height
		var c=tint.lerp(Color("c0da77"),rng.randf_range(0,0.25)).darkened(rng.randf()*0.48)
		var wide=Vector3(side.z,0,-side.x)*h*(.056+.069*absf(side.z))
		var stem=p+Vector3.UP*h*.54+side*h*.11
		# Fold each leaf over a darker basal sheath. Both share the same wind anchor.
		leaf.set_normal(Vector3.UP)
		leaf.set_color(c.darkened(.16).srgb_to_linear())
		leaf.set_uv(Vector2.ZERO)
		leaf.add_vertex(p-wide)
		leaf.add_vertex(p+wide)
		leaf.set_uv(Vector2(.45,.39))
		leaf.add_vertex(stem+wide*.38)
		leaf.set_color(c.srgb_to_linear())
		leaf.add_vertex(stem+wide*.38)
		leaf.set_uv(Vector2.ZERO)
		leaf.add_vertex(p-wide)
		leaf.set_uv(Vector2.ONE)
		leaf.add_vertex(p+Vector3.UP*h+side*h*(.32+.28*absf(side.x)))

func bloom(at:Vector3,height:float,idx:int):
	var stalk=Vector3(.03,height,0)
	var tip=at+stalk
	plant(at,Vector3(.018,0,0),stalk,Color("637b2d"))
	var accent=Color(["faf1c7","f7a948","ffa8a2","e8c1fa"][idx%4])
	for k in 6:
		var facing=Vector3(cos(k*TAU/6.),0,sin(k*TAU/6.))
		var up=Vector3.UP*.036
		plant(tip+facing*.054+up,Vector3(facing.z,0,-facing.x)*.038,-facing*.062-up,accent)
	plant(tip,Vector3(.039,0,0),Vector3.UP*.055,Color("ffac24"))

func crown(pos:Vector3,sz:Vector3,base:Color,n:int):
	for i in n:
		var a=rng.randf()*TAU
		var h=rng.randf_range(-1,1)
		var r=sqrt(1-h*h)
		var dir=Vector3(cos(a)*r,h,sin(a)*r)
		var scale_leaf=rng.randf_range(.083,.217)*clampf(sz.length()*.61,.5,1.26)
		var p=pos+dir*sz*rng.randf_range(.23,1.0)
		var c=base.lerp(Color("acd34b"),maxf(0,h*.32+rng.randf()*.14)).darkened(clampf(.34-.31*h+rng.randf()*.25,0,.8))
		var width=Vector3(-dir.z,0,dir.x).normalized()*scale_leaf*.52
		var tip=(dir+Vector3.UP*rng.randf_range(.3,1.04))*scale_leaf
		plant(p,width,tip,c)
		plant(p,-width,-tip*0.61,c)

func bar(a:Vector3,b:Vector3,r:float,m:Material,top:float=-1):
	var node=MeshInstance3D.new()
	var cyl=CylinderMesh.new()
	cyl.radial_segments=9 if r>0.095 else 6
	cyl.rings=1
	cyl.height=maxf(.003,a.distance_to(b))
	cyl.bottom_radius=r
	cyl.top_radius=top if top>=0 else r
	node.mesh=cyl
	node.material_override=m
	node.position=(a+b)*.5
	node.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
	add_child(node)
	return node

func box(at:Vector3,size:Vector3,m:Material):
	return E.add_box(self,size,at,m)

func rock(at:Vector3,sz:Vector3,c:="645d55"):
	var source=SphereMesh.new()
	source.radial_segments=12
	source.rings=6
	var a=source.get_mesh_arrays()
	var verts=a[Mesh.ARRAY_VERTEX]
	var salt=rng.randf()
	for i in verts.size():
		var v=verts[i]*Vector3(2,1,2)
		v*=1.0+.096*sin(5.5*v.x+7.2*v.y+3.8*v.z+salt*6.0)
		verts[i]=v*sz
	a[Mesh.ARRAY_VERTEX]=verts
	var arr=ArrayMesh.new()
	arr.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var node=MeshInstance3D.new()
	node.mesh=arr
	node.material_override=material(c,4,.72)
	node.position=at
	node.rotation.y=rng.randf_range(-.45,.45)
	add_child(node)
	return node

func tree(at:Vector3,s:float,bare:=false):
	var wood=material("564230",5,.85)
	var k=at
	for j in 7:
		var a=TAU*j/7
		var d=Vector3(cos(a),0,sin(a))*s
		bar(at+Vector3.UP*.37*s,at+d*.84+Vector3.DOWN*.03,.23*s,wood,.046*s)
	for j in 4:
		var p=k+Vector3(sin(j*3+at.x)*.28,.69,sin(j*2.2)*.19)*s
		bar(k-Vector3.UP*.1*s,p,(.31-.049*j)*s,wood,(.27-.049*j)*s)
		k=p
		if j<1:continue
		for count in 3:
			var a=j*1.38+count*2.13
			var d=Vector3(cos(a),.66,sin(a))
			var end=k+d*(1.21-.09*j)*s
			bar(k,end,s*.112,wood,s*.064)
			for l in 2:
				var tip=end+Vector3(cos(a+l*1.7)*.54,.48+.33*l,sin(a+l*1.7)*.5)*s
				bar(end,tip,.065*s,wood,.012*s)
				if not bare:crown(tip,Vector3(1.05,.78,.98)*s,Color("49843c"),415)
				else:
					bar(tip,tip+Vector3(.35*(1-l*2),.36,.03)*s,.029*s,wood,.004*s)
					if l==1 and j==2:crown(tip,Vector3(.31,.25,.29)*s,Color("b88337"),103)

func lilies(at:Vector3):
	for i in 9:
		var a=rng.randf()*TAU
		var center=at+Vector3(sin(a),0,cos(a))*rng.randf_range(.03,.76)
		var r=rng.randf_range(.11,.29)
		center.y=water_level+.015+.004*i
		var tint=Color("498038").lerp(Color("a7be48"),rng.randf()*.91)
		for j in 12:
			var t=TAU*j/13+a
			var q=center+r*Vector3(sin(t),.065,cos(t))
			var w=r*.26*Vector3(cos(t),0,-sin(t))
			plant(q,w,center-q,tint)
		if i%4==0:
			var seed_pos=center+Vector3.UP*.074
			for j in 12:
				var t=TAU*j/12
				var d=Vector3(sin(t),.44+rng.randf()*.84,cos(t))
				var w=Vector3(cos(t),.09,-sin(t))*.038
				plant(seed_pos,w,d*.126,Color("fab1f0"))
				plant(seed_pos+d*.078,w,-d*.075,Color("ee7ac7"))
			plant(seed_pos,Vector3.RIGHT*.041,Vector3.UP*.096,Color("ffeb86"))

func height(x:float) -> float:
	if style=="swing":return -1.7*maxf(0.,1.-x*x/36.)
	if style=="archway":return .96*maxf(0.,1.-x*x/31.36)
	return 0.

func thread(a:Vector3,b:Vector3,r:float,sag:float,m:Material):
	var last=a
	for i in range(1,8):
		var p=a.lerp(b,i/7.)
		p.y-=sin(i*PI/7.)*sag
		bar(last,p,r,m)
		last=p

func rope():
	var hemp=material("a28862",2,1.65)
	var rail=material("635139",2,1.4)
	for i in 33:
		var x=(i-16)*.375
		var plank=box(Vector3(x,height(x)-.078,0),Vector3(.362,.144,2.07+rng.randf()*.13),material(["786046","8f7050","896b4e"][i%3],5,1.0))
		plank.rotation.z=atan(.0944*x)
		plank.rotation.x=rng.randf_range(-.034,.034)
		if i in [0,32]:continue
		if i%4==0:
			for side in [-1,1]:
				var peg=Vector3(x,height(x),side*1.005)
				bar(peg,peg+Vector3.UP*(.57 if side>0 else .88),.021,hemp)
				bar(peg-Vector3.UP*.08,peg+Vector3.UP*.067,.067,hemp)
	for side in [-1,1]:
		for i in 8:
			var x=i*1.5-6.
			var a=Vector3(x,height(x),side*1.03)
			var b=Vector3(x+1.5,height(x+1.5),side*1.03)
			for h in [-.16,.56 if side>0 else .87]:
				thread(a+Vector3.UP*h,b+Vector3.UP*h,.044 if h<0 else .029,.054 if h<0 else .088,hemp)
			if i%2==0 and side==-1:
				bar(a+Vector3(0,-.15,-.151),a+Vector3(0,-.15,2.21),.059,rail)
		for end in [-1,1]:
			var a=Vector3(end*6.,-.62,side*1.03)
			bar(a,a+Vector3.UP*1.86,.133,rail)
			for j in 5:
				bar(a+Vector3.UP*(1.39+j*.056),a+Vector3.UP*(1.445+j*.056),.15,hemp)
			thread(a+Vector3.UP*1.56,a+Vector3(end*1.45,.52,side*.58),.043,.075,hemp)
	for end in [-1,1]:
		for i in 9:
			var a=Vector3(end*(6.3+i*.39),-.016,0)
			box(a,Vector3(.38,.055,1.94),rail)

func stone_bridge():
	var ochre=material("aa8c6b",3)
	var sand=material("b6a080",1)
	var wall=material("8b7059",1,.76)
	var slate=material("857d6d",0,1.12)
	var dark=material("403934",3)
	box(Vector3(0,-.55,0),Vector3(5.08,1.08,11.5),wall)
	box(Vector3(0,-.06,0),Vector3(4.75,.126,11.52),slate)
	for d in [-1,1]:
		var x=d*2.37
		box(Vector3(x,.27,0),Vector3(.41,.54,11.4),wall)
		for i in 14:
			box(Vector3(x,.572,(i-6.5)*.813),Vector3(.45,.12,.804),ochre)
		for z in [-5.45,-1.82,1.82,5.45]:
			var p=Vector3(x,0,z)
			box(p+Vector3.UP*.52,Vector3(.54,1.04,.54),sand)
			for j in [0.,.2,.83,1.04]:
				box(p+Vector3.UP*j,Vector3(.68,.127,.68),ochre)
			box(p+Vector3.UP*1.14,Vector3(.59,.085,.59),sand)
		var z=d*5.87
		box(Vector3(0,-.038,z),Vector3(4.22,.076,.58),sand)
		var sluice=Vector3(0,-.81,z)
		box(sluice+Vector3.DOWN*.08,Vector3(24,1.66,.31),material("756754",1))
		box(sluice+Vector3.UP*.81,Vector3(24,.12,.4),ochre)
		for k in [-8.,-4.57,4.57,8.]:
			var p=sluice+Vector3(k,-.15,-d*.2)
			bar(p,p+Vector3(0,0,-d*.044),.49,dark)
			for j in range(-2,3):
				var grille=p+Vector3(j*.154,0,-d*.085)
				bar(grille+Vector3.DOWN*.3,grille+Vector3.UP*sqrt(.24-j*j*.024),.031,material("352d31"))
			for j in 13:
				var theta=j*PI/12.
				box(p+Vector3(.54*cos(theta),.54*sin(theta),-d*.065),Vector3(.138,.141,.18),sand).rotation.z=theta

func high_arch():
	var stone=material("8e7864",1,1.19)
	var rim=material("c9b291",3)
	var top=material("a68d7b",1,.76)
	# voussoirs around the masonry arch
	for i in 45:
		var x=(i-22)*.25
		var h=height(x)
		var low=-3.21+sqrt(maxf(0.,3.59*3.59-x*x))
		box(Vector3(x,(h+low)/2-.04,0),Vector3(.254,h-low+.03,3.06),stone)
		var deck=box(Vector3(x,h-.046,0),Vector3(.268,.093,3.02),top)
		deck.rotation.z=atan(-.061*x)
		for d in [-1,1]:
			var side=1.5*d
			var front=d>0
			var rail=box(Vector3(x,h+.10,side),Vector3(.261,.21 if front else .36,.18),stone)
			rail.rotation.z=deck.rotation.z
			box(Vector3(x,h+(.24 if front else .33),side),Vector3(.262,.084,.25),rim).rotation.z=deck.rotation.z
	for j in 51:
		var a=PI*(j+.5)/51.
		box(Vector3(cos(a)*3.61,sin(a)*3.61-3.23,1.56),Vector3(.32,.217,.22),rim).rotation.z=a
	for d in [-1,1]:
		for sign_z in [-1,1]:
			var at=Vector3(d*5.43,0,sign_z*1.53)
			box(at+Vector3.UP*.42,Vector3(.55,.89,.55),stone)
			box(at+Vector3.UP*.87,Vector3(.68,.11,.68),rim)
			add_child(E.build_3d_stone_brazier(at+Vector3.UP*.89,.51,true))

func bluff():
	var wood=material("634325",5)
	var log_mat=material("836346",2)
	var dark=material("363136",4)
	for j in 37:
		var a=j*TAU/37.
		var p=Vector3(sin(a)*4.13,-.2,cos(a)*3.64)
		rock(p+Vector3.DOWN*1.83,Vector3(.97,1.98,.84),"594137")
		tuft(p+Vector3.UP*.16,39,Color("639145"),.36,.28)
		if absf(p.x)<.84 or (p.x>2.6 and absf(p.z)<1.35):continue
		bar(p,p+Vector3.UP*.93,.071,wood)
		var q=Vector3(sin(a+.17)*4.13,-.2,cos(a+.17)*3.64)
		for h in [.54,.81]:bar(p+Vector3.UP*h,q+Vector3.UP*h,.047,wood)
	bar(Vector3(0,-3.97,0),Vector3(0,-.016,0),4.33,material("9b895c",6),4.51)
	bar(Vector3(0,-.24,0),Vector3(0,.003,0),2.5,material("b4986b",4),2.53)
	for d in [-1,1]:
		var ladder=Vector3(d*.39,0,4.6)
		bar(ladder,ladder+Vector3.DOWN*3.6,.064,log_mat)
		for i in 7:
			var p=Vector3(4.47+i*1.31,0,d*.97)
			bar(p+Vector3.DOWN*4,p+Vector3.UP*.77,.123,wood)
			for h in [-.43,.51]:bar(p+Vector3.UP*h,p+Vector3.UP*(h+.126),.142,log_mat)
			if i<6:thread(p+Vector3.UP*.62,p+Vector3(1.31,.62,0),.031,.188,log_mat)
	for j in 11:bar(Vector3(-.4,-j*.33,4.6),Vector3(.4,-j*.33,4.6),.048,log_mat)
	for i in 28:box(Vector3(4.35+i*.29,-.07,0),Vector3(.282,.145,2.04),log_mat)
	tree(Vector3(-2.25,0,-2.1),1.54,true)
	rock(Vector3(-1.13,.0,-2.45),Vector3(.32,.57,.26))
	for a in 105:
		var t=rng.randf()*TAU
		var p=Vector3(cos(t),0,sin(t))*rng.randf_range(2.5,3.7)
		if absf(p.x)>.74 and absf(p.z)>1.1:tuft(p,33,Color("87915c"),.28,.24)
	for j in 12:
		var pos=Vector3(rng.randf_range(-11.,11.),-2.8,rng.randf_range(-14.,-8.))
		rock(pos,Vector3(3.1,2.28,3.3))
		tree(pos+Vector3.UP*1.84,1.65)
	for j in 7:
		var pos=Vector3(-6.-rng.randf_range(.0,3.),-2.9,rng.randf_range(-1.,4.))
		rock(pos,Vector3(2.1,2.21,1.6))
	for z in [-11.,-14.]:
		box(Vector3(0,-1.6,z),Vector3(14,2,.38),dark)
	for x in [-4.,0.,4.]:add_child(E.build_ruined_column(Vector3(x,-1.,-12.),6.6,false))

func banks():
	var lock=style=="lock"
	var stone=material("6f6759",4,.79)
	var field=material("6e9640" if style!="archway" else "868443",6)
	var trail=material("aa8f67",0).duplicate()
	trail.set_shader_parameter("verge",1.69 if lock else 1.19)
	trail.set_shader_parameter("along_z",lock)
	for d in [-1,1]:
		var at=Vector3(0,0,10.75*d) if lock else Vector3(10.71*d,0,0)
		box(at+Vector3.DOWN*2.27,Vector3(28,4.45,9.5) if lock else Vector3(9.5,4.45,32),stone)
		box(at+Vector3.DOWN*.071,Vector3(28,.13,9.55) if lock else Vector3(9.5,.13,32),field)
		box(at+Vector3.DOWN*.046,Vector3(3.38,.1,9.7) if lock else Vector3(10.4,.1,2.38),trail)
		for j in 26:
			var a=rng.randf_range(-11.,11.)
			if absf(a)<1.91:continue
			var pt=Vector3(a,0,d*6.31) if lock else Vector3(d*6.32,0,a)
			if not lock:
				rock(pt+Vector3.DOWN*rng.randf_range(1.36,2.1),Vector3(rng.randf_range(1.08,1.94),1.61,1.73),"786958")
			crown(pt+Vector3(0,.33,0),Vector3(.75,.47,.55),Color("5a9832" if style!="archway" else "475937"),277)
		for j in 510:
			var p=Vector3(rng.randf_range(-10.,10.),0,d*rng.randf_range(6.14,10.32))
			if absf(p.x)<(1.63 if lock else 1.15):continue
			if not lock:p=Vector3(p.z,0,p.x)
			tuft(p,34,Color("729c46"),.31,.13+.11*absf(sin(p.x+p.z)))
			if j%13==0:bloom(p,.21,j)
			if j%26==0:rock(p-Vector3.UP*.092,Vector3(.19,.15,.24),"9a8a72")
		if lock:
			for x in [-1,1]:
				tree(Vector3(6.37*x,0,d*6.7),1.15)
				for j in 6:
					lilies(Vector3(x*rng.randf_range(3.27,6.82),0,d*rng.randf_range(3.12,5.42)))
		else:
			for j in 7:
				var p=Vector3(d*rng.randf_range(6.85,10.0),0,rng.randf_range(-13.,-4.84))
				tree(p,rng.randf_range(.82,1.5))
			for j in 4:
				var p=Vector3(d*rng.randf_range(6.33,8.0),0,rng.randf_range(3.,7.))
				crown(p,Vector3(1.41,1.42,1.6),Color("345331"),617)
			for j in 4:
				rock(Vector3(d*rng.randf_range(2.23,5.41),water_level-.55,rng.randf_range(1.4,5.77)),Vector3(1.12,1.25,.92))
		if d<0 and not lock:
			for j in 2:
				var house=E.build_3d_building("player_house",Vector3(-9.84-j*1.9,0,-5.78-6*j))
				house.scale=Vector3.ONE*.87
				house.rotation.y=.53
				add_child(house)
			var post=material("76533c",5)
			for i in 11:
				var a=Vector3(-7.04,0,-2-i*.72)
				bar(a,a+Vector3.UP*.61,.054,post)
				bar(a+Vector3.UP*.39,a+Vector3(.0,.39,-.72),.037,post)

func build(k:String):
	style=k
	rng.seed=k.hash()
	begin()
	water_level={"lock":-1.13,"swing":-3.37,"elder":-3.64,"archway":-2.78}[style]
	match style:
		"lock":stone_bridge()
		"swing":rope()
		"archway":high_arch()
		"elder":bluff()
	if style!="elder":banks()
	if style=="lock":
		for d in [-1,1]:
			tree(Vector3(7.42*d,-1.16,2.95),1.03)
			for j in 7:
				lilies(Vector3(d*rng.randf_range(2.86,4.32),0.,rng.randf_range(1.1,4.1)))
			var outfall=Vector3(d*4.57,water_level+.07,-5.25)
			add_child(E.build_piling_ripple_ring(outfall,.89))
	else:
		for d in [-1,1]:
			for j in 6:
				var pt=Vector3(d*rng.randf_range(3.6,8.1),water_level,-8-j*1.6)
				rock(pt,Vector3(3.28,2.43,2.5),"59564a")
				crown(pt+Vector3.UP*1.65,Vector3(2.71,1.2,2.08),Color("60723f"),600)
				if j%2==0:tree(pt+Vector3.UP*1.48,rng.randf_range(.72,1.31))
			if style!="elder":
				for j in 6:
					var pt=Vector3(d*(5.95+rng.randf_range(-.6,.18)),water_level,2.8+j)
					rock(pt,Vector3(1.4,3.3,1.3),"716357")
					crown(pt+Vector3.UP*2.92,Vector3(1.4,1.08,1.64),Color("395734"),490)
			for j in 4:
				rock(Vector3(d*rng.randf_range(2.1,4.45),water_level-.64,rng.randf_range(-5.1,4.41)),Vector3(.84,1.33,1.16))
		if style=="archway":
			box(Vector3(0,-1.47,-13.7),Vector3(14.82,.48,2.2),material("704931",2))
			for i in 9:
				bar(Vector3(i-4,-3.5,-12.72),Vector3(i-4,-.72,-12.72),.083,material("3d3228"))
		if style=="swing":
			var small=E.build_3d_building("player_house",Vector3(-7.42,0,-4.88))
			small.scale=Vector3.ONE*.74
			add_child(small)
	flush()
	var lake=E.build_water_plane(self,Vector2(98,98),Vector3.UP*water_level)
	var m=lake.material_override
	var dusk=style=="elder" or style=="archway"
	var field=Image.create(161,161,false,Image.FORMAT_R8)
	for i in 161:
		for j in 161:
			var x=absf(i-80)*.14
			var z=absf(j-80)*.14
			var dist=4.5-x+.27*sin(z*1.7+x)
			if style=="lock":dist=minf(5.66-z,x-2.39)
			if style=="elder":dist=Vector2(x,z).length()-4.4
			field.set_pixel(i,j,Color(clampf((dist+1)/7.,0,1),0,0))
	m.set_shader_parameter("shore_map",ImageTexture.create_from_image(field))
	m.set_shader_parameter("shore_bounds",Vector4(-11.27,-11.27,22.54,22.54))
	m.set_shader_parameter("deep_color",Color("182035" if dusk else "09588c"))
	m.set_shader_parameter("shallow_color",Color("395d60" if dusk else "40c5ed"))
	m.set_shader_parameter("sparkle_strength",.54 if dusk else 1.39)
	m.set_shader_parameter("flow",Vector2(.06,.16) if dusk else Vector2(.16,.58))
	for j in 52:
		var glow=MeshInstance3D.new()
		var orb=SphereMesh.new()
		orb.radial_segments=5
		orb.rings=2
		orb.radius=.013
		orb.height=.026
		glow.mesh=orb
		glow.material_override=E.make_emissive_mat(Color("ffe299"),1.61)
		glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)
		pollen.append([glow,Vector3(rng.randf_range(-8.,8.),rng.randf_range(.25,2.5),rng.randf_range(-8.,8.))])

func update(t:float):
	for ring in photonics:
		ring[0].visible=banks_on
		ring[0].position.y=ring[1].y+.084*sin(t*3+ring[1].y*7)
		ring[0].rotation.z=.22*sin(t*2.1)
	for i in pollen.size():
		var pair=pollen[i]
		pair[0].position=pair[1]+Vector3(sin(i+t*.34),cos(t+i)*.26,t*.07-floorf(t*.07/7.)*7.)
		pair[0].visible=sin(i+t*.64)>.2

var photonics=[]
var banks_on=false
var signal_parts=[]
func power(on:bool):
	banks_on=on
	if signal_parts.is_empty():
		var bronze=material("906644",2)
		var obsidian=material("293741",1)
		var mica=material("1e3741")
		var pos={"lock":Vector3(2.4,0,1.82),"swing":Vector3(6.08,0,-1.32),"elder":Vector3(-1.34,0,-2.05),"archway":Vector3(5.47,.09,-1.49)}[style]
		for d in [-1,1]:
			var at=Vector3(pos.x*d,pos.y,pos.z*d)
			if style=="elder" and d<0:at=Vector3(4.47,0,-.98)
			var y=1.19 if style in ["lock","archway"] else .79
			bar(at,at+Vector3.UP*y,.16,obsidian)
			at.y+=y
			var obj=E.build_amber_crystal_cluster(at,.31,true)
			add_child(obj)
			for h in [0.,.42]:
				bar(at+Vector3.UP*h,at+Vector3.UP*(h+.062),.225,bronze)
			for i in 5:
				var rod=at+Vector3.UP*(i*.099+.05)+Vector3.RIGHT*.275
				signal_parts.append(box(rod,Vector3(.04+.078*i,.034,.058),mica))
			for j in 2:
				var ring=MeshInstance3D.new()
				var torus=TorusMesh.new()
				torus.ring_segments=8
				torus.rings=32
				torus.inner_radius=.327-j*.064
				torus.outer_radius=.352-j*.064
				ring.mesh=torus
				ring.position=at+Vector3.UP*(.6+j*.14)
				add_child(ring)
				signal_parts.append(ring)
				photonics.append([ring,ring.position])
			var medallion=E.make_cutout_sprite(load("res://assets/props/fossil_ammonite_px.png"),.32,at+Vector3(.0,-.21,.226))
			add_child(medallion)
			var trace=E.make_emissive_mat(Color("fba84d"),.75)
			for i in 11:
				var a=Vector3(d*2.125,.035,(i-5)*1.0) if style=="lock" else Vector3(i-5,height(i-5)+.03,(-.93 if style=="swing" else -1.35)*d)
				if style=="elder":a=Vector3(4.4+i*.53,0.025,d*.91)
				var b=a+(Vector3.BACK*.62 if style=="lock" else Vector3.RIGHT*(.34 if style=="elder" else .51))
				b.y=height(b.x)+.03
				signal_parts.append(bar(a,b,.015,trace))
	var charge=StandardMaterial3D.new()
	charge.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	charge.albedo_color=Color("55eeff" if on else "ef9745")
	for obj in signal_parts:obj.material_override=charge
