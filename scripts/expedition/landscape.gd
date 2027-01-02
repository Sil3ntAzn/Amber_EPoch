extends Node3D

const E = preload("res://scripts/hd2d/hd2d_environment.gd")
const Journey = preload("res://scripts/expedition/journey.gd")
const Atlas = Journey.Atlas
const TILE = "res://assets/tiles/bw2/"
# Verge, path, stone tint, ambient light and horizon.
const BIOME = {
	"meadow":["lush_grass_hd2d","mossy_cobble_hd2d","bae88e","ffe9c3","71bcdc"],
	"grove":["lush_grass_hd2d","mossy_cobble_hd2d","8ce7ad","d4ffcb","49b394"],
	"quarry":["cliff_rock_bw2","ancient_basalt_arena","ffbf78","ffdcab","bd815c"],
	"kiln":["ancient_basalt_arena","stone_ruin_bw2","ff907b","ffbea6","ed8051"],
	"lagoon":["mossy_cobble_hd2d","bridge_planks_bw2","ffebbb","fdfada","50c5db"],
	"marsh":["lush_grass_hd2d","bridge_planks_bw2","97e2bc","ffc88e","489798"],
	"city":["lab_obsidian_deck","carved_masonry_hd2d","8da8c9","8cd5ff","534d85"],
	"royal":["ancient_basalt_arena","carved_masonry_hd2d","dfb45c","ffe3b7","a289cd"],
	"snow":["carved_masonry_hd2d","bridge_planks_bw2","cdf9ff","c2daff","6aabc5"],
	"fog":["mossy_cobble_hd2d","bridge_planks_bw2","95b6d4","b4a5ef","375078"],
	"night":["lab_obsidian_deck","bridge_planks_bw2","8787c9","dfb7ef","574083"],
	"orchard":["lush_grass_hd2d","mossy_cobble_hd2d","eaadd2","ffe3b7","df878e"],
	"vault":["carved_masonry_hd2d","ancient_basalt_arena","ffdcaf","f7d985","776888"],
	"storm":["ancient_basalt_arena","bridge_planks_bw2","849aca","acd3ff","394289"],
	"deep":["mossy_cobble_hd2d","lab_obsidian_deck","8effdf","76cdf5","194590"],
	"walking":["lush_grass_hd2d","bridge_planks_bw2","d3e897","ffdab1","99c99b"],
}
const Gardens=preload("res://scripts/expedition/river_gardens.gd")
const Coil=preload("res://scripts/expedition/survey_coil.gd")
var coils=[]
var foreground=[]
var crossing
var site:String
var biome:String
var course:Array
var stops:Array[Vector2] = []
var segments:Array = []
var mat = {}
var actors = []
var footprints: Array[Rect2] = []
var plots: Array[Vector3] = []
var bank: Image
var lilies: Array = []
var shore_lights: Array = []
var eggs: Array[MeshInstance3D] = []
var actor_shadows: Array = []
var hatchlings: Array[Sprite3D] = []
var dawn_car
var glide_time := 0.0
var members = []
var camera:Camera3D
var player:Sprite3D
var partner:Sprite3D
var marker:Node3D
var sun:DirectionalLight3D
var rng = RandomNumberGenerator.new()
var time = 0.0
var focus = Vector2(0,6)
var following = Vector2(-0.7,6.5)
var friend:Sprite3D
var steam = []
var critter:Sprite3D
var species = ""
var wild_at = Vector2.ZERO
var herd = []
var predators = []

func xyz(at:Vector2,h:=0.0) -> Vector3:
	return Vector3(at.x,h+(crossing.height(at.x) if crossing else 0.),at.y)

func layout(id:String):
	site=id
	biome=Atlas.SITES[id][3]
	course=Atlas.COURSES[Atlas.SITES[id][4]]
	segments.clear()
	stops.clear()
	footprints.clear()
	plots.clear()
	var spread := 1.0 if id in Atlas.SPANS or id in Atlas.SIGNAL or id=="ranch" else 1.21
	for i in 6:
		stops.append(Vector2(course[i][0],course[i][1])*spread)
		if i>0:segments.append([stops[i-1],stops[i]])
	for extra in course.slice(6):
		for i in range(2,extra.size(),2):
			segments.append([Vector2(extra[i-2],extra[i-1])*spread,Vector2(extra[i],extra[i+1])*spread])
	if site=="ranch" or site in Atlas.SPANS:return
	for k in 5:
		var role=Atlas.SITES[id][5][k][0]
		if role in ["boat","train","lab","arch"]:
			var center := stops[k+1]+Vector2(0,-2.25 if role=="lab" else -1.05)
			var size := Vector2(5.0,3.6 if role=="lab" else 1.9)
			footprints.append(Rect2(center-size*.5,size))
	if site=="rattle":
		footprints.append(Rect2(stops[4]-Vector2(2.94,2.58),Vector2(5.88,2.32)))
	if site in ["rail","aurora","marsh"]:
		footprints.append(Rect2(stops[0]+Vector2(-.98,-2.62),Vector2(4.84,1.92)))


# Reserve flat soil under every support. Keep the footprint clear of shrubs
# and require separation between neighbours even where two routes meet.
func on_plot(p:Vector2,margin:float) -> bool:
	for pad in footprints:
		if pad.grow(margin).has_point(p):return true
	return false


func depth_at(p:Vector2) -> float:
	var ix := Vector2i((p*5.).round())+Vector2i(77,77)
	if not Rect2i(0,0,155,155).has_point(ix):return 6.
	return bank.get_pixelv(ix).r*7.-1.04


func reserve_plot(p:Vector2,radius:float) -> bool:
	if on_plot(p,radius):return false
	for plot in plots:
		if Vector2(plot.x,plot.y).distance_squared_to(p)<pow(radius+plot.z,2.):return false
	plots.append(Vector3(p.x,p.y,radius))
	return true

func distance(p:Vector2) -> float:
	var r = 100.0
	for line in segments:
		r = minf(r,p.distance_to(Geometry2D.get_closest_point_to_segment(p,line[0],line[1])))
	return r

func can_walk(p:Vector2) -> bool:
	if site=="lock":return absf(p.x)<(2.02 if absf(p.y)<6.3 else 5.4) and absf(p.y)<8.1
	if site in ["swing","archway"]:return absf(p.x)<8.45 and absf(p.y)<(2.0 if absf(p.x)>6.25 else (.81 if site=="swing" else 1.22))
	if site=="elder":return p.length()<3.54 or (p.x>0 and p.x<9.19 and absf(p.y)<.79)
	if site=="ranch":return absf(p.x)<7.45 and absf(p.y+0.25)<7.4
	if distance(p)<1.49:return true
	for pos in stops:
		if p.distance_squared_to(pos)<4.49:return true
	return false

func build(id:String):
	layout(id)
	rng.seed=absi(site.hash())
	var b=BIOME[biome]
	var night=site=="postbag" or biome in ["night","storm","fog","deep","city"]
	var env=E.build_world_env_and_sun(self,"basalt_haven",18)
	sun=env.sun
	# The screen lens does the far defocus here. Avoid stacking camera blur
	# over it when a bridge camera looks across the far landing.
	env.camera_attributes.dof_blur_far_enabled=false
	env.camera_attributes.dof_blur_near_enabled=false
	sun.directional_shadow_max_distance=32.0
	sun.shadow_normal_bias=.48
	sun.rotation_degrees=Vector3(-52,-34,0)
	sun.light_energy=0.42 if night else 0.69
	sun.light_color=Color(b[3]).lerp(Color.WHITE,0.32)
	var sky:Environment=env.world_env.environment
	sky.adjustment_contrast=1.025
	sky.adjustment_saturation=0.94
	sky.tonemap_exposure=0.87
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color=Color(b[3]).lerp(Color.WHITE,0.34)
	sky.ambient_light_energy=0.44 if night else 0.48
	sky.fog_enabled=true
	sky.fog_light_color=Color(b[4])
	sky.fog_density=0.012 if night else 0.003
	sky.fog_height=-1.8
	sky.fog_height_density=0.25
	if site=="postbag":
		sun.light_color=Color("9dacff")
		sun.light_energy=.26
		sky.ambient_light_color=Color("759bda")
		sky.ambient_light_energy=.34
		sky.fog_light_color=Color("344575")
		sky.fog_density=.013
	camera=Camera3D.new()
	add_child(camera)
	camera.fov=34
	camera.current=true
	mat.soil=E.make_pixel_mat(TILE+b[0]+".png",Color(b[2]).lerp(Color.WHITE,0.25),Vector3.ONE)
	mat.track=E.make_pixel_mat(TILE+b[1]+".png",Color("ffe5b5") if biome in ["meadow","grove","orchard"] else Color.WHITE)
	mat.wall=E.make_pixel_mat("res://assets/textures/hd2d_exterior/tex_slate_roof_shingles.png",Color("b99f89"))
	mat.stone=E.make_pixel_mat(TILE+"carved_masonry_hd2d.png",Color(b[2]),Vector3.ONE,0.64,true)
	mat.wood=E.make_interior_wood_mat(Color("8e624b"),Vector3.ONE)
	mat.gold=E.make_interior_wood_mat(Color("d99f50"),Vector3.ONE)
	mat.dark=E.make_interior_wood_mat(Color("35405a"),Vector3.ONE)
	mat.red=E.make_interior_wood_mat(Color("963c42"),Vector3.ONE)
	mat.glow=E.make_emissive_mat(Color("ffcf62"),1.55)
	mat.teal=E.make_emissive_mat(Color("73fcec"),1.25)
	mat.bone=E.make_interior_plaster_mat(Color("ffeac3"))
	if b[0]=="mossy_cobble_hd2d":
		mat.soil=E.make_pixel_mat("res://assets/textures/hd2d_exterior/tex_cobble_plaza_stone.png",Color(b[2]).darkened(0.16))
	if b[1]=="mossy_cobble_hd2d":
		mat.track=E.make_pixel_mat("res://assets/textures/hd2d_exterior/tex_cobble_plaza_stone.png",Color("e0c696"))
	mat.soil.albedo_color=mat.soil.albedo_color.darkened(0.15)
	mat.track.albedo_color=mat.track.albedo_color.darkened(0.14)
	mat.soil.uv1_scale=Vector3(1.75,1.75,1)
	mat.track.uv1_scale=Vector3(1.75,1.75,1)
	Gardens.optics(self,site in Atlas.SPANS,site in ["archway","elder","baths"])
	if site in Atlas.SPANS:
		crossing=Gardens.new()
		add_child(crossing)
		crossing.build(site)
		crossing.power(Journey.step(site)>=3)
		var dusk=site in ["elder","archway"]
		sun.light_color=Color("ffd398" if dusk else "fff1cb")
		sun.light_energy=0.57 if dusk else 0.76
		sun.rotation_degrees=Vector3(-45,-46,0)
		sky.ambient_light_color=Color("91a1be" if dusk else "c4d3dd")
		sky.ambient_light_energy=.32 if dusk else .47
		sky.fog_light_color=Color("657782" if site=="elder" else ("887552" if dusk else "83b1bb"))
		sky.fog_density=.009 if dusk else .003
		sky.fog_height=-6.2
		camera.fov=29
	else:
		ground()
		shoreline()
		scatter()
		if site in Atlas.REQUESTS: request_scenery()
	if site=="ranch": ranch()
	else:
		for i in 5:
			var role=Atlas.SITES[site][5][i][0]
			# Rory and Pearl walk ahead after their first conversation.
			if site in ["prints","treaty"]:
				var first=0 if site=="prints" else 1
				if i==(first if Journey.step(site)>=3 else 3):continue
			if role!="trace":prop(role,stops[i+1]+Vector2(0,-0.55),Atlas.SITES[site][5][i][1])
		if Journey.done(id):
			finish()
	if site=="rattle":
		dawn_car=preload("res://scripts/hd2d/saltwind_line.gd").new()
		dawn_car.parked=true
		dawn_car.position=xyz(stops[4]+Vector2(0,1.52))
		add_child(dawn_car)
		foreground.append([stops[4]+Vector2(0,-1.38),1.38,2.65])
	if site=="hush" and Journey.step(site)>=3:
		hatch()
		glide_time=-10.
	if Atlas.MAINLAND.has(id):
		ecology()
	player=person(OverworldPlayer.resolve_active_player_role(),Vector3(0,0,6))
	var slot=GameState.get_first_battle_ready_party_index()
	if slot>=0 and TrainerSettings.follow_partner_enabled:
		partner=animal(GameState.party[slot],xyz(following),0.84 if crossing else 0.93)
	if Journey.value("companion") and site not in ["prints","ranch","treaty","stampede","hush"]:
		friend=person("vex",Vector3(1,0,6))
	marker=E.build_piling_ripple_ring(Vector3.ZERO,0.91)
	add_child(marker)
	update_view(0.0,focus,Vector2.UP,false,1)

func ground():
	# One continuous height field. The river and land share the signed outline,
	# including the taper on peninsulas and the sheltered pools at junctions.
	var shore=biome in ["lagoon","deep","marsh","fog","grove","meadow","snow","orchard"]
	var garden=biome in ["grove","meadow","orchard","snow"]
	var deck=biome in ["lagoon","marsh","fog","walking"]
	var rocky=biome in ["quarry","kiln"]
	var width=3.36 if garden or rocky else (2.52 if shore else 2.84)
	const RES=154
	const DX=0.2
	var verts=PackedVector3Array()
	var uv=PackedVector2Array()
	var tris=PackedInt32Array()
	var mask=Image.create(RES+1,RES+1,false,Image.FORMAT_R8)
	bank=mask
	var pebble=FastNoiseLite.new()
	pebble.seed=site.hash()
	pebble.frequency=0.51
	for z in RES+1:
		for x in RES+1:
			var p=Vector2(x-RES/2,z-RES/2)*DX
			var r=distance(p)
			var head=INF
			for s in stops:head=minf(head,s.distance_squared_to(p))
			head=sqrt(head)
			# Smooth union between the wider stations and the connecting trail.
			var d1=r-width
			var d2=head-(3.12 if garden else 2.5)
			var w=maxf(0.,1.-absf(d1-d2))
			var d=minf(d1,d2)-w*w*.25
			var n=pebble.get_noise_2dv(p)
			if site=="ranch":
				var q=p.abs()-Vector2(7.7,7.6)
				d=q.max(Vector2.ZERO).length()+minf(maxf(q.x,q.y),0.)-1.68
			d+=0.45*n+0.18*sin(p.x*1.46+p.y*0.74)+0.13*cos(p.y*2.3+p.x*.47)
			d=minf(d,minf(head-3.18,r-2.56))
			for pad in footprints:
				d=minf(d,p.distance_to(p.clamp(pad.position,pad.end))-1.08)
			var h=-smoothstep(-0.48,0.43,d)*0.85-1.95*smoothstep(0.28,1.06,d)
			h+=n*0.16*smoothstep(-0.92,-0.45,d)
			if d>1.08:h=-2.85
			mask.set_pixel(x,z,Color(clampf((d+1.04)/7.,0,1),0,0))
			verts.append(xyz(p,h))
			# Ease out into a small landing at each bend. Fade the bend into the
			# exact objective centre so the ring remains on the walking surface.
			var bend=minf(head*.6,1.)*(sin(p.x*1.17+p.y*.52)*.072+cos(p.y*.82-p.x*.34)*.079)
			var trail=minf(r+bend,head-.51)
			uv.append(Vector2(trail,d))
			if x and z:
				var i=z*(RES+1)+x
				var j=i-RES-1
				if d<1.69:
					tris.append_array(PackedInt32Array([j-1,j,i,j-1,i,i-1]))
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=tris
	var src=ArrayMesh.new()
	src.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var st=SurfaceTool.new()
	st.create_from(src,0)
	st.generate_normals()
	var mesh=MeshInstance3D.new()
	mesh.mesh=st.commit()
	var m=ShaderMaterial.new()
	m.shader=preload("res://shaders/expedition_bank.gdshader")
	m.set_shader_parameter("road",mat.track.albedo_texture)
	m.set_shader_parameter("meadow",mat.soil.albedo_texture)
	m.set_shader_parameter("bank",load("res://assets/textures/hd2d_exterior/tex_cobble_plaza_stone.png"))
	m.set_shader_parameter("track",mat.track.albedo_color.lightened(0.12))
	m.set_shader_parameter("turf",mat.soil.albedo_color)
	m.set_shader_parameter("loam",Color("edc18c") if biome in ["lagoon","deep"] else (Color("b38d73") if biome!="snow" else Color("d5e9ff")))
	m.set_shader_parameter("sand",biome in ["lagoon","deep"])
	m.set_shader_parameter("deck",deck)
	m.set_shader_parameter("garden",garden or rocky)
	m.set_shader_parameter("flagstone",not shore and not rocky)
	m.set_shader_parameter("relay",biome in ["storm","city","vault","night"])
	mesh.material_override=m
	add_child(mesh)
	if garden or deck or rocky:verge(mask)
	if biome in ["city","storm","vault","night"]: relay_works()
	if not shore:
		var floor_mat=E.make_pixel_mat(TILE+("lava_fissure_hd2d" if biome=="kiln" else "ancient_basalt_arena")+".png",Color(BIOME[biome][4]),Vector3(14,14,1))
		E.add_box(self,Vector3(80,0.1,75),Vector3(0,-2.5,0),floor_mat,false)
	else:
		var plane=E.build_water_plane(self,Vector2(77,72),Vector3(0,-0.467,0),Vector2(15,15))
		var water:ShaderMaterial=plane.material_override
		water.set_shader_parameter("shore_map",ImageTexture.create_from_image(mask))
		water.set_shader_parameter("shore_bounds",Vector4(-15.5,-15.5,31,31))
		var sea={"lagoon":["0f4169","40cdc3"],"grove":["133e59","4da9a2"],"marsh":["103541","65a298"],"fog":["10183a","748ab9"],"deep":["06224a","15959f"],"snow":["1b4987","80d2e7"]}.get(biome,["145072","46b7bd"])
		if site=="postbag":
			sea=["071833","235782"]
			water.set_shader_parameter("sky_reflect_color",Color("657acf"))
			water.set_shader_parameter("sparkle_strength",.31)
		water.set_shader_parameter("deep_color",Color(sea[0]))
		water.set_shader_parameter("shallow_color",Color(sea[1]))
		water.set_shader_parameter("flow",Vector2(.12,.16) if biome in ["marsh","grove","fog"] else Vector2(.26,.37))
		preload("res://scripts/hd2d/epoch_banks.gd").new().tideline(self,mask,site,biome)
		for i in 244:
			var spot=Vector2(rng.randf_range(-11,11),rng.randf_range(-10,9))
			var q=(spot+Vector2.ONE*15.4)*5
			var depth=mask.get_pixel(int(q.x),int(q.y)).r*7.0-1.0
			if depth<-.37 or depth>.37:continue
			if i%3:
				add_child(E.build_mossy_basalt_boulder(xyz(spot,-0.49),rng.randf_range(0.35,0.83),i%2))
			else:
				add_child(E.build_shore_reeds(xyz(spot,-0.54),0.68,i%2))
	if biome=="deep" or site=="reef":
		for x in range(-12,14,3):
			add_child(E.build_ruined_column(Vector3(x,-0.58,-10+rng.randf()),rng.randf_range(1.5,4.5)))
	if biome=="walking":
		for sign_x in [-1,1]:
			for i in range(5):
				var arch=E.build_fossil_ribcage_arch(Vector3(10*sign_x,-2,-9+i*4),4.0,3.8)
				arch.rotation.y=PI*0.5
				add_child(arch)

# Clusters collect along sheltered banks. Scatter has its own deterministic
# sequence, so editing a lantern will never move a tree into the lane.
# The service shelf follows the actual approach angle, including the skew
# spur at Galvona. Leave crossroads and objective circles unobstructed.
func relay_works():
	var iron=Gardens.new()
	iron.name="InductionWorks"
	add_child(iron)
	var steel=iron.material("4d6070",1,1.4)
	var copper=iron.material("b77a44",3)
	for k in segments.size():
		var a:Vector2=segments[k][0]
		var b:Vector2=segments[k][1]
		var axis=a.direction_to(b)
		var count=maxi(2,ceili(a.distance_to(b)/.92))
		for side in [-1,1]:
			var last=Vector3.ZERO
			for j in range(1,count):
				var p=a.lerp(b,float(j)/count)+axis.orthogonal()*2.16*side
				if distance(p)<1.96 or on_plot(p,.29) or depth_at(p)>-.33:
					last=Vector3.ZERO
					continue
				var foot=xyz(p)
				iron.bar(foot-Vector3.UP*.22,foot+Vector3.UP*.36,.092,steel,.071)
				iron.bar(foot,foot+Vector3.UP*.087,.16,copper)
				iron.bar(foot+Vector3.UP*.32,foot+Vector3.UP*.39,.083,mat.teal if j%3==0 else copper)
				if last!=Vector3.ZERO:
					iron.bar(last+Vector3.UP*.302,foot+Vector3.UP*.302,.047,copper)
					iron.bar(last+Vector3.UP*.14,foot+Vector3.UP*.14,.065,steel)
				last=foot
				if j%2==0:
					var tier=foot+xyz(axis.orthogonal()*side*1.04,-1.5)
					iron.bar(tier-Vector3.UP*1.1,tier,.31,steel)
					iron.bar(tier,foot-Vector3.UP*.09,.15,copper)
					iron.bar(tier,tier+Vector3.UP*.09,.33,steel)

func shoreline():
	var local=RandomNumberGenerator.new()
	local.seed=site.hash()+305
	if biome in ["marsh","grove","meadow","fog","orchard"]:
		for i in 360:
			var center=Vector2(local.randf_range(-12.8,12.8),local.randf_range(-12.2,10.8))
			var depth=depth_at(center)
			if depth<.59 or depth>1.47 or not reserve_plot(center,.86):continue
			for j in 4:
				var p=center if not j else center+Vector2.from_angle(j*2.4+i)*local.randf_range(.37,.61)
				if depth_at(p)<.37:continue
				var leaf=E.build_lily_pad_sprite(xyz(p,-.436),not j,.76 if not j else local.randf_range(.36,.60),local.randf_range(0,360))
				add_child(leaf)
				lilies.append([leaf,leaf.position,local.randf()*TAU])
	if biome in ["lagoon","marsh","fog","royal","vault","night","city","storm"]:
		var low_light=site=="postbag" or biome in ["fog","royal","vault","night","city","storm"]
		var metal=biome in ["vault","city","storm"]
		for k in segments.size():
			var a:Vector2=segments[k][0]
			var b:Vector2=segments[k][1]
			if a.distance_to(b)<3.8:continue
			var normal=a.direction_to(b).orthogonal()*(1 if k%2 else -1)
			var p=a.lerp(b,.46)+normal*1.73
			if distance(p)<1.55 or depth_at(p)>-.7 or not reserve_plot(p,1.03):continue
			var at=xyz(p)
			if not low_light and k%3==0 and p.y<4.85 and biome=="lagoon":
				add_child(E.build_cycad_palm(at,.6,k))
				continue
			var tall=1.25 if low_light else .55
			if metal:
				E.add_box(self,Vector3(.54,.22,.54),at+Vector3.UP*.035,mat.dark)
				E.add_box(self,Vector3(.42,.055,.42),at+Vector3.UP*.15,mat.gold)
			E.add_box(self,Vector3(.19,tall,.19),at+Vector3.UP*(tall*.5),mat.dark if metal else mat.wood)
			for y in [.11,tall-.16,tall-.085]:
				E.add_box(self,Vector3(.226,.043,.226),at+Vector3.UP*y,mat.gold if metal else mat.bone)
			if low_light:
				var lamp=at+Vector3.UP*(tall+.22)
				E.add_box(self,Vector3(.23,.42,.23),lamp,mat.teal if metal else mat.glow,false)
				for sign_y in [-1,1]:
					E.add_box(self,Vector3(.34,.092,.34),lamp+Vector3.UP*sign_y*.219,mat.dark)
				var glow=E.add_omni_glow(self,lamp,Color("51ecfb") if metal else Color("ffb359"),1.62,3.6)
				shore_lights.append(glow)
	if site=="postbag":
		for p in stops:
			E.add_omni_glow(self,xyz(p,1.87),Color("ffac65"),1.36,3.56)


func verge(mask:Image):
	var plants=Gardens.new()
	plants.rng.seed=site.hash()+66
	add_child(plants)
	plants.begin()
	var count=0
	var treetops=0
	var base=Color({"snow":"a5c3a0","kiln":"94583a","quarry":"b68f55","grove":"58914b","marsh":"839143","orchard":"91aa56","fog":"80a483","walking":"558a38"}.get(biome,"6c9f42"))
	for j in 1730:
		var p=Vector2(plants.rng.randf_range(-11,11),plants.rng.randf_range(-10,9))
		var q=(p+Vector2.ONE*15.4)*5
		var d=mask.get_pixel(int(q.x),int(q.y)).r*7.-1.04
		if d>-.62 or distance(p)<1.56 or on_plot(p,.27):continue
		var near=false
		for s in stops:
			if p.distance_to(s)<1.85:near=true
		if near:continue
		var spot=xyz(p,-.015)
		if site=="ranch" and absf(p.x)<7.8 and absf(p.y)<7.8:
			if j%5==0:plants.tuft(spot,10,base,.25,.155)
		elif j%14==2 and d<-.77 and reserve_plot(p,.55):
			plants.crown(spot,Vector3(.62,.56,.64),base.darkened(.18),156)
		elif treetops<6 and j%21==0 and biome in ["meadow","walking","grove","orchard"] and p.y<1.6 and distance(p)>2.3 and reserve_plot(p,1.08):
			plants.tree(spot,.84)
			treetops+=1
		else:
			if j%9==0 and biome in ["grove","orchard","meadow","marsh"]:plants.bloom(spot,.19 if j%2 else .27,j)
			plants.tuft(spot,32,base.lightened(plants.rng.randf()*.16),.36,.14 if biome in ["kiln","quarry"] else .19+.12*sin(p.x*2.6+p.y*1.8))
		count+=1
	if count>0:plants.flush()
	else:plants.queue_free()

func scatter():
	var forest=biome in ["marsh","grove","meadow","orchard","walking","snow"]
	for i in 190:
		var p=Vector2(rng.randf_range(-12,12),rng.randf_range(-12,9))
		var r=distance(p)
		if r<1.72 or on_plot(p,.5):continue
		var near=false
		for s in stops:
			if p.distance_to(s)<2.31:near=true
		if near or site=="ranch" and absf(p.x)<8 and absf(p.y)<8:continue
		var at=xyz(p)
		if site=="ranch":r=2.4
		var rooted=depth_at(p)<-.81
		if forest and r<2.87 and rooted and reserve_plot(p,.5 if r<2.14 else 1.03):
			if r<2.14 or p.y>4.0:
				add_child(E.build_3d_fern_or_tree(at,false,0.38+rng.randf()*0.49))
			elif rng.randf()<0.56:
				var style="triassic_pine" if biome=="snow" else ("triassic_broadleaf" if biome in ["grove","orchard"] else "cycad_palm")
				var tree=E.build_hd2d_tree(style,at,rng.randf_range(0.44,0.74),i,Color(BIOME[biome][2]).lerp(Color.WHITE,0.45))
				add_child(tree)
				if biome=="orchard":
					tree.rotation.z=PI
					# Raised root frames in Kit's orchard carry the inverted canopy.
					var height=3.3
					tree.position.y+=height
					for side in [-1,1]:
						E.add_box(self,Vector3(.115,height,.115),at+Vector3(.88*side,height*.5,0),mat.wood)
					E.add_box(self,Vector3(2.1,.18,.43),at+Vector3.UP*height,mat.wood)
					E.add_box(self,Vector3(.34,.24,.44),at+Vector3.UP*height,mat.gold)
			else: add_child(E.build_flower_bed(at,Vector2(0.82,0.65)))
		elif biome in ["city","night","royal","vault","storm"]:
			if rooted and r<2.12 and i%5==0 and reserve_plot(p,.53):add_child(E.build_3d_streetlamp(at))
			if r>4.55 and p.y<3.8 and i%2==0 and reserve_plot(p,1.42):
				if biome=="royal" or biome=="vault":
					add_child(E.build_ruined_column(at+Vector3.DOWN*2.6,rng.randf_range(3,6),false))
				else:
					var h=rng.randf_range(2.4,6.4)
					E.add_box(self,Vector3(1.8,h,1.8),at+Vector3.UP*(h/2-2.6),mat.dark)
					var roof=at+Vector3.UP*(h-2.6)
					E.add_box(self,Vector3(1.98,.11,1.98),roof,mat.stone)
					E.add_box(self,Vector3(1.34,.47,1.4),roof+Vector3.UP*.24,mat.wall)
					if i%4==0:station(self,roof+Vector3.UP*.48,true)
					for j in int(h/.71):
						var floor_at=roof-Vector3.UP*(.4+.71*j)
						E.add_box(self,Vector3(1.87,.08,1.87),floor_at-Vector3.UP*.21,mat.gold if j==0 else mat.wall)
						for ix in [-2,-1,0,1,2]:
							var light=mat.teal if (i+j)%4 else mat.glow
							if (i+13*j+7*ix)%5>2:light=mat.stone
							E.add_box(self,Vector3(.195,.274,.027),floor_at+Vector3(ix*.32,0,.904),light,false)
							E.add_box(self,Vector3(.027,.274,.195),floor_at+Vector3(-signf(p.x)*.904,0,ix*.32),light,false)
		elif biome in ["quarry","kiln"]:
			if r>3.6 and reserve_plot(p,.91): add_child(E.build_hex_basalt_cluster(at+Vector3.DOWN*2.3,rng.randf_range(0.85,2.2),i%5==0))
			elif rooted and r<2.2 and reserve_plot(p,.54): add_child(E.build_mossy_basalt_boulder(at,0.56,i%2))
		elif r>3.62 and i%3==0 and reserve_plot(p,.83):
			if i%2:add_child(E.build_shore_reeds(at+Vector3.DOWN*0.6,0.88,i%2))
			else:add_child(E.build_mossy_stepping_stone(at+Vector3.DOWN*0.43,1.0,i%4==0))
		elif rooted and r<2.1 and i%3==0 and reserve_plot(p,.4):add_child(E.build_3d_potted_fern(at,0.45))
	for s in stops:
		var pos=xyz(s)+Vector3(-1.72,0,0.22)
		if distance(s+Vector2(-1.72,.22))<1.49 or not reserve_plot(s+Vector2(-1.72,.22),.6):continue
		if biome in ["city","storm","deep","vault","royal"] and s in [stops[0],stops[5]]:
			station(self,pos,true)
		elif s in [stops[0],stops[4]]:add_child(E.build_carved_stone_lantern(pos,.415,false))
		if biome in ["lagoon","fog","marsh"] and s==stops[0]:
			for side in [-1,1]:
				if distance(s+Vector2(side,-1.75))>1.55:add_child(E.build_3d_fence_segment(xyz(s)+Vector3(side,0,-1.75),1.8))

func person(role:String,at:Vector3,who:String="") -> Sprite3D:
	var tex=preload("res://scripts/expedition/cast.gd").named(who,role,site) if who else BW2CharacterSprite.load_sheet(BW2CharacterSprite.resolve_sheet_path(role))
	var sp=E.make_cutout_sprite(tex,4.24 if crossing else 5.15,at)
	sp.hframes=4
	sp.vframes=4
	sp.shaded=false
	sp.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sp.offset=Vector2(0,tex.get_height()*0.1)
	add_child(sp)
	actors.append([sp,at])
	actor_shadows.append([sp,E.add_ground_shadow_decal(self,at,Vector2(.79,.43),.47)])
	return sp

func animal(m:Dictionary,at:Vector3,h:float) -> Sprite3D:
	var sprite=Sprite2D.new()
	FusionSpriteBuilder.apply_creature_visual(sprite,m)
	var tex=sprite.texture
	sprite.free()
	if not tex:return null
	var sp=E.make_cutout_sprite(tex,h*minf(1.0,1.28*tex.get_height()/tex.get_width()),at)
	sp.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sp.shaded=false
	add_child(sp)
	actor_shadows.append([sp,E.add_ground_shadow_decal(self,at,Vector2(.96,.5)*h,.43)])
	return sp

func station(root:Node3D,at:Vector3,small:=false):
	var coil=Coil.new()
	root.add_child(coil)
	coil.position=at
	coil.build(Journey.done(site) or Journey.step(site)>1,small)
	coils.append(coil)

func model(kind:String,at:Vector3) -> Node3D:
	var root=Node3D.new()
	root.position=at
	add_child(root)
	match kind:
		"boat","train":
			var ship=kind=="boat"
			E.add_box(root,Vector3(3.48,0.26,1.26),Vector3(0,0.37,0),mat.dark)
			E.add_box(root,Vector3(3.55,0.10,1.29),Vector3(0,0.57,0),mat.gold)
			E.add_box(root,Vector3(2.55,0.72,1.05),Vector3(-0.2,0.97,0),mat.bone if ship else mat.red)
			for i in 5:
				E.add_box(root,Vector3(0.34,0.38,1.08),Vector3(-1.17+i*0.48,1.05,0),mat.glow if i!=3 else mat.teal)
			E.add_box(root,Vector3(2.87,0.16,1.24),Vector3(-0.2,1.39,0),mat.red if ship else mat.dark)
			E.add_box(root,Vector3(0.32,0.67,0.38),Vector3(0.65,1.63,0),mat.dark)
			E.add_box(root,Vector3(0.42,0.15,0.46),Vector3(0.65,1.93,0),mat.gold)
			if ship:
				for d in [-1,1]:
					E.add_box(root,Vector3(0.94,0.34,1.14),Vector3(1.66*d,0.39,0),mat.wood,true,Vector3(0,0,26*d))
				# A dry-docked launch rests on two timber cradles.
				for side in [-1,1]:
					E.add_box(root,Vector3(.32,.26,1.66),Vector3(1.17*side,.12,0),mat.wood)
					for edge in [-1,1]:
						E.add_box(root,Vector3(.24,.32,.17),Vector3(1.17*side,.24,.69*edge),mat.gold,true,Vector3(28*edge,0,0))
			else:
				for i in range(-4,5):
					E.add_box(root,Vector3(.19,.066,1.65),Vector3(.51*i,.023,0),mat.wood)
				for side in [-1,1]:
					E.add_box(root,Vector3(4.61,.054,.085),Vector3(0,.078,.56*side),mat.gold)
				for i in [-1,0,1]:
					var wheel=MeshInstance3D.new()
					var roundel=CylinderMesh.new()
					roundel.height=1.34
					roundel.top_radius=0.29
					roundel.bottom_radius=0.29
					wheel.mesh=roundel
					wheel.material_override=mat.dark
					wheel.rotation.x=PI*0.5
					wheel.position=Vector3(i*1.24,0.389,0)
					root.add_child(wheel)
		"dial","relay":
			station(root,Vector3.ZERO)
		"lift","dive":
			E.add_box(root,Vector3(1.28,1.23,0.68),Vector3(0,0.62,0),mat.dark)
			station(root,Vector3(1.78,0,0),true)
			for x in [-0.57,0.57]:
				E.add_box(root,Vector3(0.12,1.36,0.76),Vector3(x,0.68,0),mat.gold)
			for i in 4:
				E.add_box(root,Vector3(0.87,0.095,0.12),Vector3(0,0.54+i*0.16,0.36),mat.teal if i%2 else mat.glow,false)
			E.add_box(root,Vector3(1.47,0.15,0.98),Vector3(0,0.38,0.12),mat.red)
			if kind=="lift" or kind=="dive":
				root.add_child(E.build_fossil_ribcage_arch(Vector3(0,0,-0.3),3.4,2.9))
		"cup","fossil","eggs","bone":
			E.add_box(root,Vector3(1.1,0.66,0.84),Vector3(0,0.34,0),mat.stone)
			E.add_box(root,Vector3(1.21,0.1,0.93),Vector3(0,0.71,0),mat.gold)
			if kind=="eggs":
				for i in 3:
					var egg=MeshInstance3D.new()
					egg.mesh=SphereMesh.new()
					egg.scale=Vector3(.32,.207,.32)
					egg.material_override=mat.bone if i!=1 else mat.gold
					egg.position=Vector3(i*.34-.34,.96,.13 if i==1 else -.1)
					egg.rotation.z=(1-i)*.25
					root.add_child(egg)
					if site=="hush":eggs.append(egg)
				var nest=Gardens.new()
				nest.rng.seed=771
				root.add_child(nest)
				nest.begin()
				for j in 28:
					nest.tuft(Vector3(.48*cos(j*TAU/28),.75,.31*sin(j*TAU/28)),18,Color("a78344"),.13,.19)
				nest.flush()
			elif kind=="cup":root.add_child(E.build_amber_crystal_cluster(Vector3.UP*0.75,0.71,true))
			else:
				var image=load("res://assets/props/fossil_"+("rex_skull_px" if kind=="bone" else "ammonite_px")+".png")
				root.add_child(E.make_cutout_sprite(image,1.06,Vector3.UP*0.78))
		"spring":
			var pool=E.build_water_plane(root,Vector2(3.20,2.46),Vector3.UP*0.15,Vector2(1.5,1.5))
			pool.material_override.set_shader_parameter("basin",1.18)
			pool.material_override.set_shader_parameter("cut_land",true)
			for i in 14:
				root.add_child(E.build_mossy_basalt_boulder(Vector3(sin(i*TAU/14)*1.5,0,cos(i*TAU/14)*1.08),0.5,i%2))
	return root

func prop(role:String,pt:Vector2,who:String=""):
	var broad=role in ["boat","train","lab","lift","dive"]
	var at=xyz(pt,0.)
	if role in ["bone","cup","eggs","fossil","bench","train","boat","crates","dial","relay","lift","dive"]:
		at.z-=.50 if broad else .34
	match role:
		"lamp":add_child(E.build_3d_streetlamp(at))
		"arch":add_child(E.build_fossil_ribcage_arch(at,3.8,3.4))
		"vent":add_child(E.build_3d_stone_brazier(at,0.84))
		"crates":add_child(E.build_3d_supply_crates(at))
		"lab":
			var lab=E.build_3d_building("paleo_lab",at+Vector3.FORWARD*1.7)
			lab.scale=Vector3.ONE*0.64
			add_child(lab)
		"train","boat","dial","lift","relay","dive","cup","fossil","eggs","bone","spring":model(role,at)
		"tree":add_child(E.build_cycad_palm(at,0.92,2))
		"bench":add_child(E.build_3d_park_bench(at))
		"dummy","banner":
			add_child(E.make_cutout_sprite(load("res://assets/interiors/dojo_"+("training_dummy" if role=="dummy" else "honor_banner")+".png"),1.94,at))
		_:
			if role.begins_with("~"):
				animal({"species_id":role.substr(1)},at,1.38)
			else:person(role,at,who)
			return
	if role not in ["spring","arch"]:
		foreground.append([Vector2(at.x,at.z),2.05 if broad else .92,3.55 if broad or role=="tree" else 1.75])

# Compatibility ignores GeometryInstance3D.transparency. Draw only the
# trainer over a blocking landmark while crossing its projected silhouette.
func clear_sightline(pos:Vector2):
	var blocked=false
	for item in foreground:
		var relative:Vector2=item[0]-pos
		if absf(relative.x)<item[1] and relative.y>-.56 and relative.y<item[2]:
			blocked=true
			break
	if player.no_depth_test!=blocked:
		player.alpha_cut=SpriteBase3D.ALPHA_CUT_DISABLED if blocked else SpriteBase3D.ALPHA_CUT_DISCARD
		player.render_priority=10 if blocked else 0
		player.no_depth_test=blocked

# Work sites have equipment of their own, outside the walkable corridor.
func request_scenery():
	if site=="meter":
		# Copper buses follow the two raised walkways to the nest transformer.
		for arm in [-1,1]:
			for side in [-1,1]:
				for unit in 4:
					var p=stops[1]+Vector2(arm*(2.1+unit*1.08),side*1.22)
					var a=xyz(p,.056)
					E.add_box(self,Vector3(1.082,.16,.19),a-Vector3.UP*.098,mat.dark)
					E.add_box(self,Vector3(1.02,.04,.075),a,mat.gold,false)
					E.add_box(self,Vector3(.27,.046,.04),a+Vector3.UP*.03,mat.glow,false)
			var post=stops[1]+Vector2(arm*2.64,-1.16)
			station(self,xyz(post),true)
			foreground.append([post,.62,1.62])
		for k in [2,4]:
			var at=stops[k]+Vector2(-1.28 if k==2 else 1.28,-.36)
			add_child(E.build_3d_potted_fern(xyz(at),.64))
	elif site=="crumb":
		var hub=xyz(stops[3]+Vector2(-1.33,-.37),1.1)
		var wheel=Node3D.new()
		add_child(wheel)
		wheel.position=hub
		for j in 12:
			var a=TAU*j/12.0
			var spoke=Vector3(cos(a),sin(a),0.0)
			E.add_box(wheel,Vector3(1,.075,.12),spoke*.49,mat.wood,true,Vector3(0,0,30*j))
			E.add_box(wheel,Vector3(.12,.54,.48),spoke,mat.wood,true,Vector3(0,0,30*j))
			E.add_box(wheel,Vector3(.15,.09,.5),spoke*.89,mat.gold,true,Vector3(0,0,30*j))
		E.add_box(self,Vector3(.31,1.16,.34),hub+Vector3(0,-.51,-.38),mat.stone)
		E.add_box(self,Vector3(.27,.27,1.02),hub,mat.gold)
		if Journey.step(site)>2:
			wheel.create_tween().set_loops().tween_property(wheel,"rotation:z",TAU,12.0).from(0.)
	elif site=="proof":
		var leg=stops[2]-stops[1]
		var yaw=rad_to_deg(leg.angle())
		for i in range(1,7):
			var pt=stops[1]+leg*float(i)/7.0+leg.normalized().orthogonal()*.36
			for toe in [-1,0,1]:
				var angle=yaw+toe*32.
				var offset=Vector2.from_angle(deg_to_rad(angle))*.105
				E.add_box(self,Vector3(.26,.02,.066),xyz(pt+offset,.026),mat.wood,false,Vector3(0,-angle,0))
	elif site=="foghorn":
		for side in [-1,1]:
			add_child(E.build_carved_stone_lantern(xyz(stops[3]+Vector2(side*1.47,.25)),.57,true))
	elif site=="negative":
		add_child(E.build_fossil_ribcage_arch(xyz(stops[2]+Vector2(0,-.84)),3.68,3.12))
	elif site=="names":
		for side in [-1,1]:
			add_child(E.build_flower_bed(xyz(stops[5]+Vector2(side*1.27,-.38)),Vector2(.96,.65)))

func finish():
	var at=stops[0]+Vector2(3,-1.88)
	var display={"proof":"~microrapt","crumb":"~ottebble","meter":"relay","foghorn":"bench","negative":"fossil","names":"cup","nursery":"eggs","rail":"train","garden":"~microrapt","marsh":"boat","works":"relay","baths":"spring","reef":"~nautilore","aurora":"train","hall":"cup","prints":"~hormite"}
	if site in display:
		if display[site] in ["train","boat"] or not can_walk(at):at=stops[0]+Vector2(1.44,-1.18)
		prop(display[site],at)
	if site=="back":
		prop("tree" if Journey.value("consent")==1 else "relay",stops[0]+Vector2(-1,-1))

func ranch():
	var house=E.build_3d_building("player_house",Vector3(0,0,-6.44))
	house.scale=Vector3.ONE*0.72
	add_child(house)
	for i in 7:
		for side in [-1,1]:add_child(E.build_3d_fence_segment(Vector3((i-3)*2.55,0,8.45*side),2.54))
	for i in 6:
		var at=Vector2([3,-4,-6,6,-3,4][i],[2,5,-4,-4,-1,5][i])
		if not Journey.value("build"+str(i)):
			add_child(E.build_flower_bed(xyz(at),Vector2(1.2,0.92)))
		else:
			if i==1:
				for j in 4:add_child(E.build_flower_bed(xyz(at+Vector2(j%2,0.83*floorf(j/2))),Vector2(1,0.88)))
			else:prop(["spring","tree","arch","lab","cup","bench"][i],at)
			if i==5:
				var guest=int(Journey.value("guest"))
				prop(Journey.GUESTS[guest][0],at+Vector2(0,0.6),["Mum","Rory","von Valencius","Diver Nell"][guest])
	var crew=Journey.critters()
	if crew.is_empty():return
	for i in mini(6,crew.size()):
		var mon=crew[(int(Journey.value("page"))*6+i)%crew.size()]
		var anchor=Vector2([-4,3,-6,5,0,6][i],[1,-2,4,3,3,0][i])
		var sp=animal(mon,xyz(anchor),1.07)
		if sp: members.append([sp,mon,anchor])

func hatch():
	if not hatchlings.is_empty():return
	for i in 3:
		var chick=animal({"species_id":"microrapt"},xyz(stops[3]),.77 if i==1 else .69)
		if chick:hatchlings.append(chick)
	glide_time=time


func ecology():
	var pool=Journey.WILD[site]
	var choice=int(Journey.value("watch_"+site))%pool.size()
	species=pool[choice]
	critter=animal({"species_id":species},xyz(stops[0]),1.34)
	var anchor=stops[2]
	for i in 3:
		var sp=animal({"species_id":pool[0]},xyz(anchor),0.72 if i==1 else 1.17)
		if sp:herd.append(sp)
	if site in ["stampede","back","cradle"]:
		var sp=animal({"species_id":"velorix"},xyz(stops[1]),1.05)
		if sp:predators.append(sp)

func walk_frame(sprite:Sprite3D,dir:Vector2,moving:bool):
	var row= (1 if dir.x<0 else 2) if absf(dir.x)>absf(dir.y) else (3 if dir.y<0 else 0)
	sprite.frame=4*row+(int(time*10)%4 if moving else 0)

func update_view(dt:float,pos:Vector2,dir:Vector2,moving:bool,target:int):
	time+=dt
	camera.fov=lerpf(camera.fov,29 if crossing else 34,clampf(dt*6,0,1))
	clear_sightline(pos)
	player.position=xyz(pos)
	walk_frame(player,dir,moving)
	if partner:
		var length=pos.distance_to(following)
		var leash=1.36 if crossing else 1.05
		if not moving and length<.86:
			var rest=pos+Vector2(-1.1,.32)
			if not can_walk(rest): rest=pos+Vector2(1.1,.32)
			if can_walk(rest):following=following.move_toward(rest,dt*5)
		if length>leash:following=following.move_toward(pos,minf(length-leash,dt*7))
		if not can_walk(following):following=pos.lerp(focus,.45) if can_walk(pos.lerp(focus,.45)) else pos
		partner.position=xyz(following,0.04+absf(sin(time*7))*(0.11 if moving else 0.03))
		partner.flip_h=following.x<pos.x
	if friend:
		var next_pos=pos+Vector2(.98,.42)
		if not can_walk(next_pos):next_pos=pos-Vector2(.98,.42)
		if not can_walk(next_pos):next_pos=pos
		var move=Vector2(friend.position.x,friend.position.z).move_toward(next_pos,dt*6.2)
		friend.position=xyz(move if can_walk(move) else next_pos)
		walk_frame(friend,dir,moving)
	for item in members:
		item[0].position=xyz(item[2]+Vector2(sin(time*0.67+item[2].x),cos(time*0.58+item[2].y))*1.24,0.06*absf(sin(time*4)))
		item[0].flip_h=cos(time*0.67+item[2].x)>0
	for pair in actors:
		var sp=pair[0]
		if sp==friend or sp==player:continue
		var t=time*0.74+pair[1].z
		var dx=clampf(1.5*sin(t),-1,1)
		sp.position=pair[1]+Vector3.RIGHT*dx*0.55
		walk_frame(sp,Vector2.RIGHT*signf(cos(t)) if absf(dx)<1 else Vector2.DOWN,absf(dx)<1)
	for entry in lilies:
		var t=time*1.23+entry[2]
		entry[0].position=entry[1]+Vector3(.023*sin(t*.7),.009*sin(t),.016*cos(t))
	for i in shore_lights.size():
		shore_lights[i].light_energy=1.55+.16*sin(time*2.5+i*3)+.054*sin(time*5.1+i)
	if dawn_car:
		dawn_car.cabin.rotation.z=-dawn_car.truck.rotation.z+.024*sin(time*1.81)
		for j in dawn_car.lamps.size():
			var pulse=fposmod(time,4.4)-.42*j
			dawn_car.lamps[j].albedo_color=Color("76f7eb") if pulse>=0 and pulse<.28 else Color("603a3e")
	# The eggs open in sequence. Each chick hops from the actual nest to
	# its own landing, then takes a separate lane out to the keeper.
	for i in hatchlings.size():
		var age=time-glide_time-i*.31
		var sp=hatchlings[i]
		sp.visible=age>0
		if age<=0:continue
		var jump=clampf(age/.52,0.,1.)
		var start=stops[3]+Vector2((i-1)*.34,-.89)
		var landing=stops[3]+Vector2([-1.48,.94,1.72][i],-.32)
		var along=clampf((age-1.76)*.167,0.,1.)
		var perch=landing.lerp(stops[4]+Vector2((i-1)*.92,.57),along)
		var pos2=start.lerp(perch,jump)
		var hop=absf(sin(age*9.))*(.12 if along>0 and along<1 else .028)
		sp.position=xyz(pos2,(1.-jump)*.97+2.12*jump*(1.-jump)+hop)
		sp.scale=Vector3.ONE*minf(1.,age*6.)
		sp.flip_h=bool(i>0 and age<1.5)
		if i<eggs.size():
			var egg=eggs[i]
			egg.position.y=lerpf(.96,.81,jump)
			egg.scale.y=lerpf(.207,.061,jump)
			egg.rotation.z=lerpf((1-i)*.25,.18,jump)
	for i in herd.size():
		var offset=stops[2].direction_to(stops[3])
		var at=stops[2].lerp(stops[3],sin(time*.4)*.35+.5)+offset*(i-1)*1.08
		at+=offset.orthogonal()*(.68 if i!=1 else -.49)
		herd[i].position=xyz(at,.08*absf(sin(time*5+i)))
		herd[i].flip_h=offset.x*cos(time*.4)>0
	for stalker in predators:
		var at=stops[1].lerp(stops[2],0.48+0.48*sin(time*0.285))
		stalker.position=xyz(at,0.05*absf(sin(time*3)))
	if critter:
		wild_at=stops[0].lerp(stops[1],0.34+0.2*sin(time*0.4))+Vector2(0,0.53)
		critter.position=xyz(wild_at,0.08*absf(sin(time*4)))
	for pair in actor_shadows:
		var at=pair[0].position
		pair[1].visible=pair[0].visible
		pair[1].position=xyz(Vector2(at.x,at.z),.029)
	marker.visible=target>0 and target<6 and not crossing
	if marker.visible:marker.position=xyz(stops[target],0.046)
	focus=focus.lerp(pos,1.0-exp(-9.0*dt))
	var aim=xyz(focus,0.51)
	camera.position=aim+Vector3(0,10.83,11.4)
	if crossing:
		crossing.update(time)
		var offset={"lock":Vector3(0,9.7,13.6),"swing":Vector3(5.6,7.3,14.6),"elder":Vector3(1.5,8.9,14.5),"archway":Vector3(.25,7.2,16.8)}
		camera.position=aim+offset[site]
	camera.look_at(aim)
