extends Control
signal departed(context:Dictionary)
const Stage = preload("res://scripts/expedition/landscape.gd")
const Logbook = Stage.Journey
const Atlas = Logbook.Atlas
const GOLD = Color("ffd282")
const MINT = Color("85f7d1")
const INK = Color("101928f5")
const WHITE = Color("fff6db")
var font:Font
var land
var vp:SubViewport
var chapter:String
var pos=Vector2(0,6)
var dir=Vector2.UP
var mode="walk"
var title=""
var text=""
var puzzle=0
var tooth=0
var focus=0
var choose_index=0
var album=[]
var events=[]
var locks=[]
var following=false
var elapsed=0.0
var warp=0.0
var fade_to=""
var closing=false
var plans=[]
var note=""
var selected=0
var echo_clock := 0.0
var echo_played := 0
var answer: Array[int] = []

func visit(host:Node,id:String) -> Dictionary:
	var layer=CanvasLayer.new()
	layer.layer=115
	layer.process_mode=Node.PROCESS_MODE_ALWAYS
	layer.name="ShoreLeave"
	host.add_child(layer)
	layer.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	font=MesozoicUIStyle.get_pixel_font(ThemeDB.fallback_font)
	var old=get_tree().paused
	MesozoicUIStyle.push_modal_overlay(self)
	get_tree().paused=true
	vp=SubViewport.new()
	vp.own_world_3d=true
	vp.size=Vector2i(1152,720)
	vp.msaa_3d=Viewport.MSAA_2X
	add_child(vp)
	arrive(id)
	var result:Dictionary=await departed
	MesozoicUIStyle.pop_modal_overlay(self)
	get_tree().paused=old
	layer.queue_free()
	return result

func arrive(id:String):
	if land:
		land.queue_free()
	chapter=id
	pos=Vector2(0,6)
	dir=Vector2.UP
	mode="walk"
	land=Stage.new()
	vp.add_child(land)
	land.build(id)
	pos=land.stops[0]
	land.focus=pos
	land.following=pos+Vector2(0,.68)
	var destination=Logbook.step(id)
	if id!="ranch" and destination>0 and destination<5:
		pos=land.stops[destination]+Vector2(0,.48 if id in Atlas.SPANS else 1.13)
		land.focus=pos
		land.following=pos+Vector2(-0.84,0)
	var intro=Logbook.outing(id)
	if id in Atlas.SIGNAL or id in Atlas.REQUESTS:
		intro = Logbook.goal(id)+"   M opens the route map."
	if id=="ranch":intro="E beside a partner to visit. B opens the building book. Change groups with A or D in the book."
	if id in Atlas.MAINLAND and not destination:
		intro="The wild partner near the landing can be challenged. Follow the gold arrow to continue the expedition."
	say(Atlas.SITES[id][0],intro if intro else Logbook.goal(id))
	warp=0.48

func say(who:String,line:String,next="talk"):
	mode=next
	title=Logbook.name(who)
	text=GameState.format_story_text(line)
	queue_redraw()

func leave(context:Dictionary={}):
	if closing:return
	closing=true
	set_process_input(false)
	set_process(false)
	departed.emit(context)

func move(dt:float):
	var v=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if Input.is_key_pressed(KEY_W):v.y-=1
	if Input.is_key_pressed(KEY_S):v.y+=1
	if Input.is_key_pressed(KEY_A):v.x-=1
	if Input.is_key_pressed(KEY_D):v.x+=1
	v=v.limit_length()
	var old=pos
	if v.length_squared()>0.01:
		dir=v.normalized()
		var step=v*minf(dt,0.08)*(6.5 if Input.is_key_pressed(KEY_SHIFT) else 4.65)
		for axis in [Vector2.RIGHT*step.x,Vector2.DOWN*step.y]:
			if land.can_walk(pos+axis):pos+=axis
	return old!=pos

func ring_bell(pitch: int) -> void:
	var hit := AudioManager.play_sfx("sfx_hammer",0.,-7.)
	if is_instance_valid(hit):
		hit.pitch_scale = .76 if pitch==0 else 1.14


func play_call() -> void:
	answer.clear()
	echo_played=0
	echo_clock=0.
	note="Listen and watch the brass keys."


func answer_call(pitch: int) -> void:
	if echo_clock < 1.65:return
	ring_bell(pitch)
	if pitch!=locks[answer.size()]:
		play_call()
		note="Listen again. Start with the low bell."
		return
	answer.append(pitch)
	if answer.size()==locks.size():
		complete()


func _process(dt):
	if not land or closing:return
	elapsed+=dt
	if mode=="echo":
		echo_clock+=dt
		if echo_played<locks.size() and echo_clock>=.32+echo_played*.42:
			ring_bell(locks[echo_played])
			echo_played+=1
		if echo_clock>=1.65:note="Your turn. Repeat the three knocks."
	warp=maxf(0,warp-dt)
	var moving=mode=="walk" and move(dt)
	var target=Logbook.step(chapter)+1 if chapter!="ranch" else 0
	land.update_view(dt,pos,dir,moving,target)
	queue_redraw()

func _input(event):
	if not land or closing:return
	if not (event is InputEventKey or event is InputEventJoypadButton):return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():return
	var key=event.keycode if event is InputEventKey else 0
	var back=event.is_action_pressed("ui_cancel") or key==KEY_H
	var confirm=event.is_action_pressed("ui_accept") or key==KEY_E
	var horizontal=int(event.is_action_pressed("ui_right") or key==KEY_D)-int(event.is_action_pressed("ui_left") or key==KEY_A)
	var vertical=int(event.is_action_pressed("ui_down") or key==KEY_S)-int(event.is_action_pressed("ui_up") or key==KEY_W)
	if back:
		if mode=="walk":leave()
		else:mode="walk"
		return
	match mode:
		"walk":
			if confirm:inspect()
			elif key==KEY_B and chapter=="ranch": mode="build"
			elif key==KEY_M:mode="map"
			elif key==KEY_P:photo()
		"talk":
			if confirm:mode="walk"
		"album":
			choose_index=wrapi(choose_index+horizontal+vertical,0,album.size())
			if confirm:mode="walk"
		"map":
			if confirm or key==KEY_M:mode="walk"
		"fight":
			if confirm:
				if GameState.get_first_battle_ready_party_index()<0:say("Rest stop","Heal a partner before battling.")
				else:leave(Logbook.duel(chapter))
		"wild":
			if confirm:
				if GameState.get_first_battle_ready_party_index()<0:
					say("Rest stop","Heal a partner before battling.")
					return
				var lv=wild_level()
				var s=land.species
				Logbook.put("watch_"+chapter,int(Logbook.value("watch_"+chapter))+1)
				var region=Logbook.AREAS[land.biome]
				leave({"mode":"wild","source":"lost_continent","encounter":GameState.prepare_wild_encounter(s,lv),"enemy_species_id":s,"enemy_level":lv,"habitat_id":region,"arena_theme":region,"allow_catch":true})
		"echo":
			if confirm:play_call()
			elif horizontal:answer_call(1 if horizontal>0 else 0)
		"dial":
			if horizontal:
				# A solved ring has no white pointer and cannot be turned.
				for offset in range(1, locks.size()+1):
					var candidate := wrapi(tooth + horizontal * offset, 0, locks.size())
					if locks[candidate] >= 0:
						tooth = candidate
						break
			if horizontal or vertical:
				note="Match each ring to its arrow."
			puzzle=wrapi(puzzle-vertical,0,4)
			if confirm:
				if puzzle!=locks[tooth]:
					note="Line the white tip up with the gold mark."
				else:
					note="Locked. Match the next ring."
					locks[tooth]=-1
					tooth=0
					while tooth<3 and locks[tooth]<0:tooth+=1
					if tooth==3:complete()
					else:note="Locked. Set the next ring."
		"grow":
			if confirm:say("Fossil lab",Logbook.growth())
		"choice":
			choose_index=wrapi(choose_index+horizontal+vertical,0,2)
			if confirm:
				Logbook.put("consent",choose_index+1)
				complete()
		"next":
			if confirm:arrive(fade_to)
		"build":
			selected=wrapi(selected+vertical,0,6)
			if horizontal:
				var n=maxi(1,ceili(Logbook.critters().size()/6.0))
				Logbook.put("page",wrapi(int(Logbook.value("page"))+horizontal,0,n),true)
				remodel()
			if confirm:
				if Logbook.upgrade(selected):
					remodel()
					AudioManager.play_jingle("key_item")
				elif Logbook.value("build"+str(selected)):
					if selected==5:
						Logbook.put("guest",(int(Logbook.value("guest"))+1)%4,true)
						remodel()
					elif selected==4:display_team()
					elif selected==3:research()
					else:say("Pasture","Built. Your partners can visit here whenever they like.")
				else:say("Pasture","Complete a town project or story to earn a building permit.")

func wild_level():
	return 64+Atlas.MAINLAND.find(chapter)*2

func remodel():
	land.queue_free()
	land=Stage.new()
	vp.add_child(land)
	land.build(chapter)
	land.focus=pos
	land.following=pos+Vector2(0.85,0)

func photo():
	var n=1+int(Logbook.value("photo"))
	var file="user://pasture_%d_%d.png"%[GameState.get_active_save_path().hash(),n%8]
	var img=vp.get_texture().get_image()
	if img and img.save_png(file)==OK:
		Logbook.put("photo",n)
		Logbook.put("frame"+str(n%8),[file,Atlas.SITES[chapter][0]],true)
		say("Ranch gallery","Field photo saved. View your eight most recent photos in the ranch trophy gallery.")

func display_team():
	var names=[]
	for s in Logbook.value("second_team",Logbook.value("defending_team",[])):
		names.append(GameState.get_species_data(s).get("display_name",str(s).capitalize()))
	say("Wall of champions"," • ".join(names) if names else "A space for your title defence team. Press P while walking to take a field photo.")
	album=[]
	for i in mini(8,int(Logbook.value("photo"))):
		var entry=Logbook.value("frame"+str((int(Logbook.value("photo"))-i)%8),[])
		if entry is Array and entry.size()==2 and str(entry[0]).begins_with("user://pasture_") and not ".." in str(entry[0]) and FileAccess.file_exists(entry[0]):
			var img=Image.load_from_file(entry[0])
			if img:album.append([ImageTexture.create_from_image(img),entry[1]])
	if album:
		mode="album"
		choose_index=0

func research():
	if not Logbook.done("cradle"):
		say("Fossil lab","Complete the stone nursery survey on the Lost Continent to unlock the two alternate growth paths.")
		return
	var target=Logbook.growth_target()
	if target:
		var name=GameState.get_species_data(target).get("display_name",target)
		say("Island evolution","E permanently evolves your lead into %s. Esc keeps your current partner."%name,"grow")
	else:say("Fossil lab",Logbook.growth())

func inspect():
	if chapter=="ranch":
		var nearest=1.84
		var mon={}
		for item in land.members:
			var distance=land.xyz(pos).distance_to(item[0].position)
			if distance<nearest:
				mon=item[1]
				nearest=distance
		if mon:
			say(mon.display_name,str(mon.display_name)+" "+Logbook.habit(mon))
		elif Logbook.value("build5") and pos.distance_to(Vector2(4,5))<2:
			var guest=Logbook.GUESTS[int(Logbook.value("guest"))]
			say(["Mum","Rory","von Valencius","Nell"][int(Logbook.value("guest"))],guest[1])
		else:mode="build"
		return
	var i=Logbook.step(chapter)
	if land.critter and pos.distance_to(land.wild_at)<1.58 and (i>=5 or pos.distance_to(land.stops[i+1])>1.74):
		var label=GameState.get_species_data(land.species).get("display_name",land.species.capitalize())
		say("Wild %s   /   Lv.%d"%[label,wild_level()],"E   Challenge and try to catch it.    Esc   Let it pass.","wild")
		return
	if i>=5:
		var n=Atlas.MAINLAND.find(chapter)
		if n>=0 and n<5 and pos.distance_to(land.stops[5])<2.15:
			fade_to=Atlas.MAINLAND[n+1]
			say("Passage","E   Travel to "+Atlas.SITES[fade_to][0]+".   Esc   Stay here.","next")
			return
		for j in 5:
			if (chapter=="prints" and j==0) or (chapter=="treaty" and j==1):continue
			if pos.distance_to(land.stops[j+1])<1.93:
				var visit=Atlas.SITES[chapter][5][j]
				say(visit[1],Logbook.signal_note(chapter,j))
				return
		say("Field notes","Return to the last stop to cross over." if n>=0 and n<5 else Logbook.goal(chapter))
		return
	if pos.distance_to(land.stops[i+1])>2.05:
		say("Next stop",Logbook.goal(chapter)+"   M opens your map.")
		return
	var row=Atlas.SITES[chapter][5][i]
	var action=row[3] if row.size()>3 else ""
	match action:
		"partner":
			if not Logbook.partner_ready(row[4]):
				var kind := "a Water partner" if row[4]=="water" else "a fused partner"
				say(row[1],"Bring "+kind+" in your party. Leave with Esc and return here. Your progress is saved.")
			else:
				complete()
		"echo":
			locks=row[4].duplicate()
			play_call()
			mode="echo"
		"dial":
			locks=row[4].duplicate()
			puzzle=0
			tooth=0
			note="Match each ring to its arrow."
			mode="dial"
		"choice":
			choose_index=0
			mode="choice"
		"fight":
			var lv=Logbook.ROSTERS[chapter+str(i)][0]
			say(str(row[1])+"   /   Lv."+str(lv),row[2]+"   E   Battle.   Esc   Prepare.","fight")
		_:
			if action in ["up","down"]:
				warp=1.3
				land.camera.fov=60 if action=="up" else 19
				land.sun.light_color=Color("9cb3f9") if action=="down" else Color("ffd88f")
				land.sun.light_energy=0.56 if action=="down" else 1.2
			complete()

func complete():
	var i=Logbook.step(chapter)
	var speaker=Atlas.SITES[chapter][5][i][1]
	var words=Logbook.advance(chapter,i)
	if chapter=="hush" and i==2:land.hatch()
	if chapter=="prints" and i==2:remodel()
	if land.crossing and i==2:land.crossing.power(true)
	if i>=1:
		for coil in land.coils:coil.power(true)
	if chapter=="back" and i==3:words="You share the instructions with the islanders and destroy the sample." if Logbook.value("consent")==1 else "You return the sample to the city. The islanders alone hold the key."
	if Logbook.done(chapter):
		land.finish()
		AudioManager.play_jingle("key_item")
		if chapter in Atlas.MAINLAND.slice(0,5):words+="   E here again to sail on."
	else:AudioManager.play_sfx("ui_confirm")
	say(speaker,words)

func label(p:Vector2,s:String,ink:Color,w:float,pt:=10):
	while pt>7 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,pt).x>w:pt-=1
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,w,pt,ink)

func panel(r:Rect2):
	draw_rect(r,INK)
	draw_rect(r.grow(-1.5),Color("996f43"),false,1)
	draw_rect(Rect2(r.position+Vector2(2,2),Vector2(19,1)),GOLD)

func draw_route():
	panel(Rect2(69,22,246,196))
	var center=Vector2(192,119)
	var unit:=9.0
	for link in land.segments:
		for p in link:
			unit=minf(unit,minf(68./maxf(absf(p.y),1.),106./maxf(absf(p.x),1.)))
	for link in land.segments:
		draw_line(center+link[0]*unit,center+link[1]*unit,Color("495d71"),5,true)
	for i in 6:
		var dot=center+land.stops[i]*unit
		draw_circle(dot,6.4,GOLD if i==Logbook.step(chapter)+1 else Color("457279"))
		label(dot+Vector2(-3,3),str(i),INK if i==Logbook.step(chapter)+1 else WHITE,8,9)
	draw_circle(center+pos*unit,3.6,MINT)
	label(Vector2(81,40),Atlas.SITES[chapter][0],GOLD,222,12)
	label(Vector2(81,207),Logbook.goal(chapter),MINT,220)

func _draw():
	if not land or not font:return
	draw_texture_rect(vp.get_texture(),Rect2(0,0,384,240),false)
	var weather=land.biome
	if weather in ["snow","storm","deep","fog","orchard","kiln"]:
		for i in 52:
			var x=fposmod(i*51.74+sin(elapsed+i)*5,384)
			var y=fposmod(i*79.2+elapsed*(118 if weather=="storm" else (-16 if weather in ["deep","kiln"] else 13))*(1.0+0.2*sin(i)),240)
			if weather=="storm":draw_line(Vector2(x,y),Vector2(x-1.2,y+6),Color("d0eeff95"),0.63)
			else:draw_circle(Vector2(x,y),0.68+sin(i)*0.36,Color("ffab61bc") if weather=="kiln" else Color("fff5edba"))
	if warp>0.5:
		draw_rect(Rect2(0,0,384,240),Color(0.05,0.1,0.16,clampf(warp-0.5,0,1)))
	var s=Atlas.SITES[chapter]
	var i=Logbook.step(chapter)
	var active=i<5 and chapter!="ranch"
	var next=land.stops[i+1] if active else Vector2.ZERO
	if mode=="album":
		draw_texture_rect(album[choose_index][0],Rect2(0,0,384,240),false)
		panel(Rect2(8,189,368,44))
		label(Vector2(17,205),str(album[choose_index][1])+"     A / D   Photos     E   Close",GOLD,350)
		label(Vector2(17,222),text,WHITE,350)
		return
	if mode=="map":
		draw_route()
		return
	if mode=="build":
		panel(Rect2(58,17,268,206))
		label(Vector2(72,37),"RANCH       %d  permits     A / D   Group %d"%[Logbook.value("lumber"),int(Logbook.value("page"))+1],GOLD,238,11)
		for j in 6:
			var c=Logbook.value("build"+str(j))
			var line=Logbook.PROJECTS[j]
			if c:line+="   /   "+["Built","Built","Built","Research","Photos","Invite next guest"][j]
			if selected==j:draw_rect(Rect2(70,52+j*20,241,18),GOLD)
			label(Vector2(78,65+j*20),line,INK if selected==j else WHITE,219)
		label(Vector2(72,191),"Earn a permit for each finished story.",MINT,245)
		label(Vector2(72,209),"E   Build or use     Esc   Back",WHITE,245)
		return
	panel(Rect2(6,5,191,32))
	label(Vector2(14,18),str(s[0]).to_upper(),GOLD,176)
	label(Vector2(14,30),Logbook.goal(chapter) if chapter!="ranch" else "B   Build      P   Photo      E   Visit",MINT,176,9)
	if mode=="walk":
		if active:
			var pixel=land.camera.unproject_position(land.xyz(next,1.8))/3
			var tip=pixel.clamp(Vector2(16,50),Vector2(367,205))
			var d=(pixel-tip).normalized() if pixel.distance_to(tip)>1 else Vector2.DOWN
			tip+=d*sin(elapsed*4)*1.65
			var left=tip-d*8+d.orthogonal()*5
			var right=tip-d*8-d.orthogonal()*5
			draw_colored_polygon(PackedVector2Array([left,tip,right]),GOLD)
			draw_polyline(PackedVector2Array([left,tip,right,left]),INK,1)
		var hint="M   Map     P   Photo      Shift   Run     Esc   Leave"
		if active and pos.distance_to(next)<2.05:hint="E   "+Logbook.name(s[5][i][1])
		elif land.critter and pos.distance_to(land.wild_at)<1.58:hint="E   Wild encounter   /   Lv.%d"%wild_level()
		elif chapter in Atlas.MAINLAND.slice(0,5) and not active:hint="E   Sail on at the last stop     M   Map     Esc   Home"
		panel(Rect2(64,215,256,20))
		label(Vector2(73,229),hint,WHITE,239)
	elif mode=="echo":
		panel(Rect2(51,81,282,124))
		label(Vector2(66,101),note,GOLD,252,11)
		for k in 3:
			var x=131+k*61
			var lit=k<echo_played
			var ink=MINT if k<answer.size() else (GOLD if lit else Color("576782"))
			var y=137 if not lit or locks[k]==0 else 122
			draw_line(Vector2(x,150),Vector2(x,y),ink,2.)
			draw_circle(Vector2(x,y),7.,ink)
			if lit:label(Vector2(x-11,165),"LOW" if locks[k]==0 else "HIGH",ink,35)
		label(Vector2(67,187),"A   Low       D   High       E   Replay       Esc   Back",WHITE,252,9)
	elif mode=="dial":
		panel(Rect2(49,55,286,128))
		label(Vector2(62,73),note,GOLD,260,11)
		for j in 3:
			var x=109+82*j
			draw_circle(Vector2(x,117),23,Color("2f4d5f"))
			draw_arc(Vector2(x,117),22,0,TAU,36,GOLD if tooth==j else MINT,2)
			if locks[j]<0:label(Vector2(x-7,121),"OK",MINT,25)
			else:
				var center=Vector2(x,117)
				draw_line(center,center+Vector2.UP.rotated(locks[j]*PI/2)*20,GOLD,3)
				if tooth==j:
					var tip=center+Vector2.UP.rotated(puzzle*PI/2)*12
					draw_line(center,tip,WHITE,2)
					draw_circle(tip,2,WHITE)
		label(Vector2(61,166),"A/D   Ring     W/S   Turn     E   Lock     Esc   Back",WHITE,263,9)
	elif mode=="choice":
		panel(Rect2(28,120,328,105))
		label(Vector2(43,141),"Who keeps the last sample?",GOLD,295,12)
		for j in 2:
			if choose_index==j:draw_rect(Rect2(39,149+j*22,305,19),MINT)
			label(Vector2(48,163+j*22),["Share the research. Destroy the vial.","Give the sealed vial to the city."][j],INK if choose_index==j else WHITE,287)
		label(Vector2(43,211),"W / S   Choose    E   Commit    Esc   Wait",GOLD,289)
	else:
		panel(Rect2(9,152,366,81))
		label(Vector2(20,168),title,GOLD,274,11)
		label(Vector2(299,168),"E   Next",MINT,70,9)
		draw_multiline_string(font,Vector2(20,184),text,HORIZONTAL_ALIGNMENT_LEFT,343,10,4,WHITE)
