extends "res://scripts/expedition/river_gardens.gd"

# A local vista, a structural motif, enamel, and signed bay count.
# The sign selects the side carrying the trade mark, not the position of the exit.
const PLACES := {
	"amberlink_med_bay":["ultra_megalopolis_poipole","relay","237484",-4],
	"ashcradle_med_bay":["volcanion_caldera","kiln","a44229",3],
	"bogstilt_med_bay":["scarlet_bog","reed","547a54",-3],
	"drakeperch_med_bay":["dragonspiral_tower","bone","a26543",4],
	"drakeperch_summit_med_bay":["hammerlocke_summit","lens","434577",-5],
	"citadel_approach_med_bay":["hall_of_origin","arcade","563769",-4],
	"fernhollow_med_bay":["forest_of_focus","fern","3e8156",3],
	"frosthearth_med_bay":["lake_acuity","lodge","486883",4],
	"fusion_abyssal_med_bay":["ultra_deep_sea","port","214167",-5],
	"fusion_apex_med_bay":["area_zero_miraidon","lens","855887",3],
	"fusion_splice_med_bay":["aether_conservation_lab","helix","6b5094",-3],
	"fusion_verdant_med_bay":["ultra_jungle","fern","62883b",-5],
	"worldhearth_healing_shrine":["worldhearth_observatory","kiln","784431",5],
	"ochrebasin_med_bay":["relic_castle","bone","97592b",-3],
	"rimwatch_med_bay":["zeraora_canyon","camp","92362a",4],
	"rh_canopy_tent":["ilex_forest_shrine","camp","61773c",-3],
	"rh_mirewatch_cabin":["ballimere_lake","reed","416252",4],
	"sparkcrag_med_bay":["kanto_power_plant","relay","124669",5],
	"stormcrest_med_bay":["dyna_articuno_g","helix","456997",4],
	"tideglass_med_bay":["southern_island","port","207c81",3],
	"amberlink_tech_mart":["ultra_megalopolis_naganadel","lens","147c95",4],
	"cycad_rare_relic_trader":["ruins_abundance","fern","526d37",-4],
	"drakeperch_elite_mart":["crown_calyrex","arcade","6e3c5b",5],
	"drakeperch_tech_mart":["dragonspiral_reshiram","lodge","8a4532",-3],
	"citadel_approach_tech_mart":["spear_pillar","lens","714969",-3],
	"fusion_splice_tech_mart":["area_zero_crater_future","helix","494279",5],
	"ochrebasin_tech_mart":["regi_desert_ruins","bone","9b6d37",5],
	"rimwatch_supply_tent":["ancient_foundry","camp","883b2c",-4],
	"sparkcrag_tech_mart":["clockwork_workshop","relay","335092",-3],
	"sparkcrag_commerce_tower_se":["ultra_plant","helix","186867",-4],
	"tideglass_harbor_mart":["seaside_hollow","port","236977",-4],
	"fernhollow_battle_dojo":["slumbering_weald","reed","4a7450",5],
	"tideglass_battle_dojo":["tower_waters","port","27517c",5],
	"drakeperch_veteran_lodge":["tower_darkness","bone","714028",-4],
	"rimwatch_tournament_tent":["mt_ember","camp","96332d",5],
	"basalt_valencius_lab":["basalt_chasm_rift","bone","284e76",3],
	"cycad_fuse_crucible_lab":["area_zero_underdepths","helix","245466",3],
	"fernhollow_ginkgo_lab":["flower_paradise","fern","477b5c",4],
	"fusion_splice_lab":["p2_laboratory","relay","4c4f83",3],
	"drakeperch_apex_colosseum":["trial_chamber","arcade","654367",3],
	"rimwatch_battle_tower":["ultra_desert","kiln","84432a",-4],
	"worldhearth_geyserwind_hall":["lake_sunne_moone","lens","933733",5]
}

var district: Array
var theme: String
var enamel: Color
var bays: int
var side: int
var dark: Material
var facing: Material
var brass: Material
var gleam: Material
var ivory: Material
var lamp_color: Color

func prepare(address:String):
	district=PLACES[address]
	name="Trade_"+address
	rng.seed=address.hash()
	theme=district[1]
	enamel=Color(district[2])
	bays=absi(district[3])
	side=signi(district[3])
	var cool=theme in ["relay","lens","helix","port"]
	lamp_color=Color("75edef") if cool else Color("ffcd78")
	dark=material("263343" if cool else "472d23",5,.56)
	facing=material(enamel.to_html(false),3,.5)
	brass=material("cd954e",3,.43)
	gleam=E.make_emissive_mat(lamp_color,1.33)
	ivory=material("e6cea0",4,.42)

# Half arches, porthole rivets, and the profile of a fossil whorl.
func arc(p:Vector3,w:float,h:float,r:float,m:Material,full:=false):
	var a=p+Vector3.RIGHT*w
	var steps=24 if full else 12
	for i in range(1,steps+1):
		var angle=PI*i/12.
		var b=p+Vector3(cos(angle)*w,sin(angle)*h,0)
		bar(a,b,r,m)
		a=b

func mark(p:Vector3,s:float):
	var base=p-Vector3.UP*s*.53
	match theme:
		"relay","helix":
			for i in 2:
				var a=base+Vector3((i-.5)*s*.68,0,0)
				for j in range(1,9):
					var f=j/8.
					var x=(i-.5)*s*.68
					if theme=="helix":x*=cos(f*TAU)
					var b=base+Vector3(x,s*f,0)
					bar(a,b,s*.051,brass)
					if i==0 and j%2==1:bar(b,b-Vector3.RIGHT*x*2.,s*.037,gleam)
					a=b
		"fern","reed":
			begin()
			for i in 5:
				var a=base+Vector3((i-2)*s*.19,0,0)
				var v=Vector3((i-2)*s*.14,s*(1.-abs(i-2)*.21),0)
				bar(a,a+v,.022,brass,.008)
				for k in range(1,7):
					for d in [-1,1]:
						plant(a+v*k/7.,Vector3(0,.044,.04)*s,Vector3(d*(.29-.022*k),.133,0)*s,Color("9abe53"))
				if theme=="reed":bar(a+v*.7,a+v,s*.045,gleam)
				else:crown(a+v*.72,Vector3(.26,.19,.19)*s,Color("70ac46"),62)
			flush()
		"lodge","camp":
			for d in [-1,1]:
				bar(base+Vector3(d*.51,0,0)*s,base+Vector3(-d*.21,1.05,0)*s,s*.056,ivory)
			bar(base,base+Vector3.UP*.51*s,s*.18,gleam,.036*s)
		"kiln":
			for i in 3:
				var a=base+Vector3((i-1)*s*.32,0,0)
				var top=a+Vector3.UP*s*(1.-abs(i-1)*.27)
				bar(a,top,s*.14,dark,s*.11)
				bar(top,top+Vector3.UP*.095*s,s*.14,brass)
				bar(top-Vector3.UP*.21*s,top-Vector3.UP*.13*s,s*.133,gleam)
		"arcade","bone":
			var a=p
			for i in range(1,32):
				var t=i*.365
				var b=p+Vector3(cos(t),sin(t),.034)*(.016*i*s)
				bar(a,b,s*.056,ivory)
				if i%3==0:bar(b,b+Vector3.BACK*.038,s*.063,brass)
				a=b
		_:
			arc(p,.45*s,.45*s,.052*s,brass,true)
			arc(p,.33*s,.33*s,.029*s,gleam,true)
			for i in bays:
				var d=Vector3(cos(i*TAU/bays),sin(i*TAU/bays),0)
				bar(p+d*s*.08,p+d*s*.51,.034*s,ivory)

func frontage(address:String,width:float,depth:float,clinic:bool):
	prepare(address)
	var inset=clampf(width*.346,1.34,2.26)
	var z=depth*.5+.07
	var h=2.23 if clinic else 2.37
	# The trade sign sits on a through-bracket, outside the moving door.
	var v=Vector3(side*inset,h-.68,z+.13)
	box(v+Vector3(0,0,-.23),Vector3(.97,1.12,.52),dark)
	box(v+Vector3(0,0,.045),Vector3(.88,1.02,.064),facing)
	for y in [-.51,.53]:box(v+Vector3(0,y,.071),Vector3(1.04,.065,.14),brass)
	mark(v+Vector3.BACK*.14,.83)
	if theme in ["camp","lodge","reed","port"]:
		for i in range(-bays,bays+1):
			var x=i*1.51/(bays+.5)
			var cloth=ivory if i%2==0 else facing
			var size=3.05/(bays*2+1)
			box(Vector3(x,h+.04,z+.28),Vector3(size,.084,.98),cloth).rotation.x=.27
			box(Vector3(x,h-.18,z+.74),Vector3(size,.21,.08),cloth)
		for d in [-1,1]:
			bar(Vector3(d*1.49,h-.82,z-.14),Vector3(d*1.49,h-.15,z+.74),.047,brass)
	else:
		for d in [-1,1]:
			var a=Vector3(d*(inset+.53),.06,z-.12)
			bar(a,a+Vector3.UP*h,.105,dark,.077)
			for k in bays:
				var start=a+Vector3.UP*(.28+.31*k)
				bar(start,start+Vector3.UP*.055,.124,gleam if k==bays-1 else brass)
	if not clinic:return
	# A coral healing badge is retained at every branch.
	if theme in ["relay","helix","lens","kiln"]:
		for d in [-1,1]:
			var top=Vector3(d*1.89,3.96,-.33)
			if theme=="kiln":
				for k in 2:
					var foot=top+Vector3(0,-1.23,k*.68)
					var rim=foot+Vector3.UP*(1.66+.41*k)
					bar(foot,rim,.31,dark,.22)
					bar(rim-Vector3.UP*.24,rim,.27,brass)
					bar(rim,rim+Vector3.UP*.1,.21,gleam)
			else:
				bar(top-Vector3.UP,top,.18,dark,.12)
				for k in bays:
					var a=top+Vector3.UP*(k*.165)
					bar(a,a+Vector3.UP*.078,.34-.035*k,gleam if k%2 else brass)
				bar(top,top+Vector3.UP*(bays*.19+.34),.044,brass)
	elif theme in ["fern","reed"]:
		begin()
		for d in [-1,1]:
			for i in 7:
				var p=Vector3(d*(1.53+.48*sin(i*.57)),3.52-.25*sin(i*.57),-1.14+i*.37)
				crown(p,Vector3(.63,.53,.48),enamel.lightened(.075),181)
				bloom(p,.52,i)
		flush()
	else:
		for d in [-1,1]:
			for k in bays:
				var a=Vector3(d*2.61,2.91,-1.36+2.72*k/(bays-1))
				var b=a+Vector3(-d*1.18,1.16,0)
				if theme in ["lodge","camp"]:b+=Vector3.UP*.45
				bar(a,b,.099,ivory if theme=="bone" else brass,.052)
				bar(b,b+Vector3(-d*.32,.024,0),.057,brass)
				if theme=="arcade":bar(a,a+Vector3.UP*.8,.11,facing,.022)

func glazing(center:Vector3,w:float,h:float,count:int):
	# All panes share the same view and mullions follow the opening.
	var glass=StandardMaterial3D.new()
	glass.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture=load("res://assets/tiles/legendary_domains/bg_"+district[0]+".png")
	glass.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	glass.albedo_color=Color("dfd6c3")
	box(center-Vector3.BACK*.09,Vector3(w+.16,h+.18,.16),dark)
	E.add_quad_screen(self,Vector2(w,h),center,glass)
	for d in [-1,1]:
		box(center+Vector3(0,d*h*.5,.05),Vector3(w+.21,.081,.21),brass)
	for i in range(count+1):
		var x=(float(i)/count-.5)*w
		box(center+Vector3(x,0,.04),Vector3(.069,h,.11),dark)
		if theme in ["arcade","lodge","bone","fern","port"] and i<count:
			arc(center+Vector3(x+w*.5/count,h*.18,.073),w*.5/count,h*.31,.034,ivory)
	if theme in ["relay","helix","lens"]:
		for d in [-1,1]:
			box(center+Vector3(0,d*h*.41,.047),Vector3(w,.027,.04),gleam)
	elif theme in ["reed","fern"]:
		begin()
		for i in 19:
			var p=center+Vector3(rng.randf_range(-w*.5,w*.5),h*.5,.13)
			crown(p,Vector3(.285,rng.randf_range(.14,.39),.16),enamel.lightened(.17),47)
		flush()

func inlay(pos:Vector3,span:Vector2):
	var woven=ShaderMaterial.new()
	woven.shader=preload("res://shaders/guild_inlay.gdshader")
	woven.set_shader_parameter("pigment",enamel)
	woven.set_shader_parameter("rays",bays+1)
	var carving=0
	if theme in ["relay","helix","lens"]:carving=1
	elif theme in ["fern","reed","port"]:carving=2
	elif theme in ["camp","lodge","arcade"]:carving=3
	woven.set_shader_parameter("carving",carving)
	var runner=E.add_quad_screen(self,span,pos,woven,Vector3(-90,0,0))
	runner.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# The lab staff, revival apparatus, starter display and observation bench all
# have gameplay hooks. Use the unused depth behind them for the branch exhibit.
func _research_bay():
	var sill=Vector3(0,2.54,-2.97)
	box(sill,Vector3(12.3,.13,.15),facing)
	match theme:
		"fern":
			# A pair of trellises rooted in the side beds, framing the vivarium.
			for side_x in [-1,1]:
				var foot=Vector3(side_x*3.26,0,-2.64)
				box(foot+Vector3.UP*.25,Vector3(1.04,.5,.99),dark)
				box(foot+Vector3.UP*.52,Vector3(1.1,.09,1.07),brass)
				for j in 3:
					var root=foot+Vector3((j-1)*.34,.51,0)
					bar(root,root+Vector3.UP*2.03,.048,dark)
				mark(foot+Vector3.UP*1.19,1.38)
			box(sill+Vector3.DOWN*.11,Vector3(8.52,.18,.39),dark)
			begin()
			for j in 40:
				var v=sill+Vector3((j-19.5)*.21,-.19,.17)
				crown(v,Vector3(.33,.18+.1*sin(j*1.17),.23),Color("5f932d"),134)
				if j%5==0:
					for k in 4:
						crown(v+Vector3(.059*sin(k*2.),-.125*k,.031),Vector3(.15-.019*k,.145,.13),Color("93bd40"),52)
			flush()
		"helix":
			for x in [-2.48,0.,2.48]:
				var center=Vector3(x,1.42,-2.84)
				arc(center,.55,.89,.055,brass,true)
				arc(center,.48,.78,.022,gleam,true)
				mark(center,1.23)
				for d in [-1,1]:
					bar(center+Vector3.UP*d*.88,center+Vector3.UP*d*1.03,.23,dark)
			for d in [-1,1]:
				for j in 3:
					var a=sill+Vector3(d*(3.96+j*.61),-.18,0)
					bar(a,a+Vector3(-.47*d,.68,0),.084,brass)
		"relay":
			# A pressure hull with brass ribs and separate portholes.
			for i in range(-1,2):
				var p=Vector3(i*1.91,1.37,-2.92)
				arc(p,.95,.96,.092,dark,true)
				arc(p,.84,.86,.045,gleam,true)
				for j in 8:
					var rivet=p+Vector3(.95*cos(j*PI*.25),.95*sin(j*PI*.25),.04)
					bar(rivet,rivet+Vector3.BACK*.08,.054,brass)
			for d in [-1,1]:
				for j in 4:
					var a=sill+Vector3(d*(1+j*1.19),0,0)
					bar(a,a+Vector3.UP*.48,.06,brass)
					bar(a,a+Vector3.UP*.18,.081,gleam)
		"bone":
			for d in [-1,1]:
				for i in 4:
					var p=sill+Vector3(d*(3.8+.49*i),-.19,0)
					bar(p,p+Vector3(-.32*d,.49,0),.11,ivory,.054)


func inside(address:String,kind:String):
	prepare(address)
	var high=kind in ["battle_dojo","med_bay_2f"]
	var half=5.29 if high else (4.32 if kind=="med_bay" else 3.88)
	var z=-3.23 if high else (-2.98 if kind=="med_bay" else -2.68)
	var top=3.54 if high else (3.43 if kind=="med_bay" else 3.08)
	match kind:
		"med_bay":
			var center=Vector3(0,2.14,z)
			var ward=preload("res://scripts/hd2d/service_plan.gd").clinic(address)
			inlay(Vector3(ward.shift.x/48.,.039,1.11),Vector2(1.46+bays*.19,1.57+bays*.114))
			if theme in ["port","lens","arcade"]:
				glazing(center,3.68,1.38,bays)
				arc(center+Vector3.BACK*.13,.73,.73,.07,brass,true)
			elif theme in ["relay","helix","kiln"]:
				glazing(center,3.46,1.31,bays)
				for d in [-1,1]:
					for i in 3:
						box(center+Vector3(d*1.83,-.38+.36*i,.06),Vector3(.12,.28,.11),gleam)
			else:
				glazing(center,3.84,1.41,bays)
			# Keep the center's familiar medical cross clear over the view.
			var med=center+Vector3(0,.047,.155)
			for shape in [Vector3(.77,.93,.073),Vector3(.93,.77,.073)]:
				box(med,shape,facing)
			for shape in [Vector3(.19,.68,.086),Vector3(.68,.19,.086)]:
				box(med+Vector3.BACK*.04,shape,gleam)
		"med_bay_2f":
			inlay(Vector3(.35,.059,-.68),Vector2(2.11,2.11))
			var balcony=Vector3(.23,1.82,z+.12)
			if theme in ["reed","fern","port"]:
				box(balcony,Vector3(5.82,.12,.31),dark)
				begin()
				for j in 26:
					var moss=balcony+Vector3(j*.22-2.75,.1,.04)
					crown(moss,Vector3(.22,.13+.13*sin(j*.95),.24),Color("6d9b44"),84)
				flush()
			elif theme in ["helix","relay","kiln"]:
				for d in [-1,1]:
					for j in bays:
						var col=balcony+Vector3(d*(2.95+.16*j),0,0)
						bar(col,col+Vector3.UP*(1.48-.18*j),.053,brass)
						bar(col,col+Vector3.UP*(.7-.1*j),.062,gleam)
			else:
				for j in bays:
					arc(balcony+Vector3(((j+.5)/bays-.5)*5.56,.61,0),2.78/bays,.67,.052,ivory)
			for table in preload("res://scripts/hd2d/service_plan.gd").tables(address):
				inlay(Vector3(table.x/32.,.04,table.y/32.+.28),Vector2(1.56,1.86))
			glazing(Vector3(.23,2.52,z),5.29+.11*bays,1.32,bays)
			mark(Vector3(side*2.64,2.53,z+.19),.83)
		"tech_mart","battle_dojo":
			var x=3.85 if high else 2.41
			for d in [-1,1]:
				glazing(Vector3(d*x,2.43 if high else 1.99,z),1.36+bays*.105,1.42 if high else 1.26,bays-1)
		"valencius_lab":
			_research_bay()
			for x in [-4.95,-1.75,1.75,4.95]:
				glazing(Vector3(x,4.62,-5.51),2.16,1.44,2)
			if theme=="fern":
				begin()
				for i in 15:
					crown(Vector3(-5.4+i*.76,3.04,-3.47),Vector3(.53,.28,.27),Color("56823e"),100)
				flush()
			else:
				for d in [-1,1]:
					mark(Vector3(d*3.34,4.56,-5.42),.96)
			return
	# Dress the roof structure over the side aisles. Everything sits outside the
	# shoulder-height travel corridor between the lift and the service counter.
	for d in [-1,1]:
		var edge=Vector3(d*half,top,z+.12)
		var end=edge-Vector3(d*(1.37+bays*.16),0,0)
		if theme in ["bone","arcade","port","lens"]:
			for i in range(bays-1):
				var a=edge+Vector3(0,-1.21,i*.52)
				for j in range(1,8):
					var t=j*PI/14.
					var b=edge+Vector3(-d*1.32*(1.-cos(t)),1.22*(sin(t)-1.),i*.52)
					bar(a,b,.077,ivory if theme=="bone" else brass)
					a=b
			box(edge+Vector3(-d*1.32,0,.26*(bays-2)),Vector3(.123,.1,.52*(bays-2)+.15),dark)
		elif theme in ["fern","reed","lodge","camp"]:
			bar(edge-Vector3.UP*.99,end,.113,dark)
			bar(edge,end,.103,facing)
			if theme in ["fern","reed"]:
				begin()
				for i in 10:
					var p=edge.lerp(end,i*.1)
					crown(p,Vector3(.29,rng.randf_range(.26,.56),.36),enamel,81)
				flush()
		else:
			for j in range(bays):
				var o=Vector3(0,-.11*j,.061)
				bar(edge+o,end+o+Vector3(d*.135*j,0,0),.042,brass if j%2 else gleam)
		if d==side:
			var sign_pos=edge+Vector3(-d*1.08,-.65,.84)
			bar(edge,edge+Vector3.BACK*.84,.083,dark)
			bar(edge+Vector3.BACK*.84,sign_pos+Vector3.UP*.65,.055,brass)
			var back=box(sign_pos,Vector3(.79,.83,.095),facing)
			back.rotation.z=PI*.25 if theme in ["lens","relay"] else 0.
			bar(sign_pos,sign_pos+Vector3.UP*.65,.031,brass)
			mark(sign_pos+Vector3.BACK*.099,.74)
