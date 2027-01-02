extends "res://scripts/expedition/river_gardens.gd"

# Three depth planes share the river gardens' bark, stone and foliage materials.
# Only the survey points on the central path participate in movement.
const ROCKS := {
	"shore":"746c5f", "pool":"555d5c", "deep":"465665", "ice":"7195a3",
	"grass":"595840", "grove":"485039", "sand":"926948", "lava":"483535",
	"ash":"584747", "roof":"553736", "wood":"605444", "grid":"394655",
	"sky":"858079", "void":"413453", "star":"665c79", "marble":"b4a08a"
}

var land: String
var stone_code: String
var hue: Color
var weathered: Material
var bronze: Material
var fossil: Material
var guide_light: Material
var moss: Color
var garden := false
var suspended := false
var coast := false

func install(form, compact: bool, moving: bool):
	land=form.land
	rng.seed=form.species.hash()
	stone_code=ROCKS[land]
	hue=form.dye
	garden=land in ["grass","grove","shore","wood"]
	suspended=land in ["sky","void","star","marble"]
	coast=land in ["pool","deep","ice","shore"]
	moss=Color("65983f") if garden else Color("647452")
	weathered=material(stone_code,4,.72)
	fossil=material("d5b481",4,.46)
	bronze=material("926335",3,.54)
	guide_light=E.make_emissive_mat(hue.lerp(Color("ffdaa1"),.23),1.46)
	water_level=-.76
	begin()
	var offset=3.2 if compact else 0.
	var lead=1 if rng.randi()%2 else -1
	if not suspended:
		for j in 11:
			var px=(j-5)*3.6+rng.randf_range(-.81,.81)
			var p=Vector3(px,-1.,rng.randf_range(-22.,-18.5)+offset)
			var size=rng.randf_range(3.,8.)*(.56 if abs(px)<4. else 1.)
			rock(p,Vector3(4.7,size,5.6),stone_code)
			if garden and j%2==0:
				crown(p+Vector3.UP*size,Vector3(5.,2.4,3.),moss.darkened(.31),1100)
	for sign_x in [-1,1]:
		var side=float(sign_x)
		# The focal point is offset to one bank so the silhouette of the boss stays clear.
		var anchor=Vector3(side*rng.randf_range(6.9,8.7),-.9,rng.randf_range(-13.,-10.2)+offset)
		var high=sign_x==lead
		if land in ["pool","deep","ice","shore","lava","grove"]:
			var h=rng.randf_range(5.6,7.2) if high else rng.randf_range(3.4,5.)
			rock(anchor,Vector3(3.5,h,3.2),stone_code)
			if (land!="ice" or high) and (high or land in ["pool","deep"]):
				_falls(anchor+Vector3(-side*1.32,0,1.93),h*.8,land=="lava")
			if garden:
				tree(anchor+Vector3(0,h*.77,0),1.25)
		elif land in ["sand","ash","wood","roof"]:
			if high and land in ["sand","ash"]:
				_spine(anchor+Vector3(0,1.3,0),side)
			else:
				_aqueduct(anchor+Vector3(0,1.,0),side)
		else:
			_mast(anchor,5.4 if high else 3.9,side)
			_mast(anchor+Vector3(side*3.5,-.6,-3.4),7.2,side)
		if compact:
			continue
		for j in 7:
			var z=lerpf(form.start_z+.42,-11.5,j/6.)+rng.randf_range(-.65,.65)
			var bank=form.banks(z)
			var margin=maxf(5.46 if coast else 4.96,absf(bank.x if side<0 else bank.y)+2.74)
			if z< -1.5:margin+=1.76
			var p=Vector3(side*(margin+rng.randf_range(.35,1.25)),-.94,z)
			var h=rng.randf_range(1.,2.3)
			if suspended:
				p.x+=1.85*side
				p.y-=2.1
			rock(p,Vector3(1.7 if coast else 2.14,h,1.86 if coast else 2.38),stone_code)
			var tip=p+Vector3.UP*(h*.9)
			for k in (1 if coast else 3):
				var base=p+Vector3(-side*(1.49+k*.32),.12,rng.randf_range(-1.55,1.55))
				rock(base,Vector3(.54,.33+rng.randf()*.6,.84),stone_code)
			if garden:
				crown(tip,Vector3(1.79,.76,1.8),moss,640)
				if j==2 or (j==4 and high):tree(tip,1.19+rng.randf()*.34)
			elif land in ["ice","deep","void","star","marble","sky"]:
				if (j+lead*sign_x+1)%3==0:_crystals(tip,side)
			elif (land in ["wood","roof","grid"] and j%2==int(high)) or (j%3==1 and land in ["ash","lava","sand"]):
				_mast(tip,1.21+j*.19,side)
			elif land in ["ash","lava","sand"] and j==3:
				_spine(tip,side)
			if land in ["pool","shore"] and j%2==1:
				lilies(Vector3(side*(margin-2.09),water_level,z))
		if not suspended:
			_verge(form,side)
	if compact:_sanctuary(form.species)
	elif not moving:_craft(form)
	if (compact and (garden or form.species=="mireloth")) or (not compact and not suspended):
		flush()
	else:
		leaf=null

# Older sanctuaries have a shorter sightline. Place the local fossil bed,
# weather station or grove beside the resident instead of across the entrance.
func _sanctuary(id:String):
	var west=Vector3(-5.12,-.51,-3.54)
	var east=Vector3(5.12,-.51,-3.54)
	match id:
		"tyranitar","kretaclaw","glaciopleur","ambrix","pyrotitan","bronzolith":
			var direction=1. if id in ["kretaclaw","bronzolith"] else -1.
			var p=east if direction>0 else west
			if id=="ambrix":p.z-=1.87
			rock(p,Vector3(1.79,1.41,4.35),stone_code)
			_spine(p+Vector3.UP*.61,direction)
			if id=="bronzolith":_aqueduct(west,-1.)
		"zephyrodon","fulguiraptor","aetherwing","accordia","chicxulux","jirachi":
			var stations={
				"zephyrodon":[[-1,0,2.8],[-1,2,4.3],[-1,4,6.4]],
				"fulguiraptor":[[1,-2,4.9],[1,1,3.1],[-1,3,5.7]],
				"aetherwing":[[1,3,5.4],[-1,3,5.4]],
				"accordia":[[-1,1,3.4],[1,1,3.4],[-1,4,4.7],[1,4,4.7]],
				"chicxulux":[[1,-3,2.7],[1,0,4.7]],
				"jirachi":[[-1,-2,2.6],[1,3,4.2]]
			}
			for unit in stations[id]:
				var p=Vector3(unit[0]*(4.54+.29*unit[1]),-.67,-2.-unit[1])
				rock(p,Vector3(1.12,1.03,1.38),stone_code)
				_mast(p+Vector3.UP*.38,unit[2],unit[0])
			if id in ["accordia","aetherwing"]:_aqueduct(west+Vector3(2,.43,-2.21),1.)
		"sylvasaur","mireloth","lapras","dragonite":
			for side in [-1,1]:
				var p=west if side<0 else east
				p.z+=side*1.51
				rock(p,Vector3(2.14,1.21,2.26),stone_code)
				if id=="lapras":
					_falls(p+Vector3(0,.09,.83),2.48,false)
					_crystals(p+Vector3.UP*.83,side)
				else:
					if side==-1 or id=="sylvasaur":tree(p+Vector3.UP*.97,.93)
					crown(p+Vector3.UP*.83,Vector3(1.92,.51,1.68),Color("478438"),960)
					for i in 4:lilies(Vector3(p.x-side*(i*.43),-.41,p.z+1.29*i))
		"ochregeist":
			_aqueduct(west+Vector3(0,.52,-1.03),1.)
			_spine(east,1.)

func _verge(form,side:float):
	# Keep the planting outside the collision ribbon even on a tight turn.
	for i in 76:
		var z=rng.randf_range(-1.15,8.3)
		var edges=form.banks(z)
		var x=(edges.y if side>0. else edges.x)+side*rng.randf_range(.19,.54)
		var base=Vector3(x,-.64,z)
		if garden or land in ["ash","sand","pool"]:
			if i%4==0:
				rock(base,Vector3(.37,.61,.54),stone_code)
			if land in ["grass","grove","wood"]:base.y=-.19
			elif i%4==0:base.y=-.11
			else:continue
			tuft(base,13,moss if garden else Color("ad955b"),.22,rng.randf_range(.16,.43))
			if garden and i%5==0:bloom(base,.38,i)
		elif i%3==0:
			tuft(Vector3(side*5.5,-.33,z),7,Color(stone_code),.13,.23)

func _falls(p:Vector3,h:float,hot:bool):
	var node=MeshInstance3D.new()
	var quad=QuadMesh.new()
	quad.size=Vector2(2.38,h+.48)
	node.mesh=quad
	node.position=p+Vector3(0,h*.5,1.08)
	node.rotation.x=deg_to_rad(-12)
	var mat=ShaderMaterial.new()
	mat.shader=preload("res://shaders/mineral_falls.gdshader")
	mat.set_shader_parameter("molten",hot)
	mat.set_shader_parameter("tint",Color("ff6829" if hot else "70c8e5"))
	mat.set_shader_parameter("phase",rng.randf()*14.)
	node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	for s in [-1,1]:
		rock(p+Vector3(s*1.31,.06,1.24),Vector3(.86,h*.93,1.09),stone_code)
	rock(p+Vector3(0,h-.05,.42),Vector3(1.79,.31,.74),stone_code)

func _crystals(at:Vector3,side:float):
	var tint=hue.lerp(Color("9de4fa"),.53) if coast else hue
	var crystal=material(tint.to_html(false),4,.53)
	for i in 5:
		var p=at+Vector3((i-2)*.34,-.29,rng.randf()*.32)
		var v=Vector3((i-2)*.18+side*.2,rng.randf_range(.65,2.12),.18)
		bar(p,p+v,.26,crystal,.17)
		bar(p+v,p+v*1.21,.17,crystal,.01)
		if i==2:bar(p+v*.72,p+v*.79,.23,guide_light,.21)

func _mast(p:Vector3,h:float,side:float):
	var cap=p+Vector3.UP*h
	bar(p+Vector3.DOWN*.33,cap,.46,weathered,.27)
	for k in [.21,.73,.97]:
		var v=p+Vector3.UP*h*k
		bar(v,v+Vector3.UP*.095,.53-k*.14,bronze)
	bar(cap,cap+Vector3.UP*.44,.26,guide_light,.19)
	bar(cap+Vector3.UP*.44,cap+Vector3.UP*.71,.42,weathered,.055)
	if h>3. or land=="grid":
		var b=cap-Vector3.UP*.48
		bar(b,b+Vector3(-side*1.35,.51,0),.12,bronze,.04)
		for i in 4:
			var start=p+Vector3(0,h*(.49+.088*i),0)
			bar(start,start+Vector3.UP*.036,.49-i*.043,guide_light)
		bar(p+Vector3(0,.16,.42),cap+Vector3(0,-.43,.27),.041,guide_light)

func _spine(p:Vector3,side:float):
	# A half-exposed fossil ribcage curves over the outer escarpment.
	for i in 8:
		var foot=p+Vector3(side*1.23,-1.,i*.68)
		var size=1.-.023*pow(i-3.5,2.)
		var a=foot
		for j in range(1,8):
			var t=j*.27
			var b=foot+Vector3(side*(cos(t)-1.)*2.42,3.86*sin(t*.78),.27*t)*size
			bar(a,b,.18-.017*j,fossil,.16-.018*j)
			a=b

func _aqueduct(p:Vector3,side:float):
	var beam=material("54372c",5,.65)
	for i in 4:
		var foot=p+Vector3(side*(i-1)*2.33,-2.,0)
		bar(foot,foot+Vector3.UP*5.,.33,weathered)
		for j in 3:
			bar(foot+Vector3.UP*(4.1+.33*j),foot+Vector3.UP*(4.3+.33*j),.43,bronze)
		if i>0:
			var a=foot+Vector3.UP*2.76
			for j in range(1,10):
				var b=foot+Vector3(-side*1.165*(1.-cos(j*PI/9)),2.76+sin(j*PI/9)*1.84,0)
				bar(a,b,.24,weathered)
				a=b
	box(p+Vector3(side*1.16,3.11,0),Vector3(9.,.31,.91),beam)


# Sample both sides of each survey line. The moving sections stay entirely free
# of rails so that their arrival above the void remains visible.
func _craft(form):
	if land not in ["roof","wood","shore","marble","grid","sand","grove","sky","lava"]:return
	var rail=material("523322" if land in ["roof","wood","shore","grove"] else "5b5758",5,.73)
	var masonry=material("998771",4,.57)
	var is_shrine=land=="roof"
	var is_stone=land in ["marble","sand","sky"]
	var powerline=land=="grid"
	for side in [-1.,1.]:
		var last=Vector3.ZERO
		for i in range(1,form.road.size()-1):
			var row=form.road[i]
			var p=Vector3((row.x if side<0 else row.y)-side*.096,form.elevation(row.z),row.z)
			var gate=is_shrine and i%3==0
			var tall=(.72 if is_stone else .61) if not gate else 1.79
			var lit=gate or ((i+int(side>0))%3==0)
			if land in ["grove","lava"] and not lit:continue
			if is_stone:
				box(p+Vector3.UP*.32,Vector3(.32,.81,.32),masonry)
				box(p+Vector3.UP*.72,Vector3(.41,.1,.41),bronze)
			else:
				bar(p-Vector3.UP*.16,p+Vector3.UP*tall,.092,rail,.074)
				bar(p+Vector3.UP*(tall-.14),p+Vector3.UP*(tall-.07),.111,bronze)
			if lit:
				var b=p+Vector3.UP*tall
				bar(b,b+Vector3.UP*.24,.11,guide_light,.132)
				bar(b+Vector3.UP*.24,b+Vector3.UP*.33,.17,bronze,.055)
			if gate:
				var b=p+Vector3.UP*1.73
				var e=b+Vector3(side*.83,.19,0)
				bar(b-Vector3.RIGHT*side*.16,e,.085,rail)
				bar(e,e-Vector3.UP*.37,.025,bronze)
				bar(e-Vector3.UP*.32,e-Vector3.UP*.56,.081,bronze,.159)
			if i>1 and land not in ["grove","lava"] and not (is_stone and land!="sand"):
				var a=last
				for j in range(1,7):
					var t=j/6.
					var z=lerpf(last.z,p.z,t)
					var edges=form.banks(z)
					var b=Vector3((edges.x if side<0 else edges.y)-side*.096,form.elevation(z),z)
					var sag=.15 if land in ["wood","shore"] else 0.
					var u=Vector3.UP*(.49-sag*sin((j-1)*PI/6.))
					var v=Vector3.UP*(.49-sag*sin(j*PI/6.))
					bar(a+u,b+v,.023 if powerline or sag>0 else .063,guide_light if powerline else rail)
					a=b
			last=p
