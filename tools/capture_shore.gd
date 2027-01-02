extends Node

const Tour=preload("res://scripts/expedition/tour.gd")
const Kit=preload("res://ui/field_kit.gd")
const Stories=Tour.Logbook
var DIR="res://.godot/shore_views"
var issues=0
var snaps=0

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func test(ok,text):
	if not ok:
		print("FAIL ",text)
		issues+=1

func snap(t,label):
	for i in 5:await RenderingServer.frame_post_draw
	var image=t.vp.get_texture().get_image()
	var error=image.save_png(DIR+"/"+label+".png")
	test(error==OK,label)
	snaps+=1

func press(t,key):
	var e=InputEventKey.new()
	e.keycode=key
	e.pressed=true
	t._input(e)


func exercise(t,id,k):
	t.mode="walk"
	press(t,KEY_E)
	if k==3 and id in ["rattle","hush"]:
		test(t.mode=="echo",id+" bell")
		press(t,KEY_A)
		test(t.answer.is_empty(),"wait through call")
		for i in 103:await RenderingServer.frame_post_draw
		press(t,KEY_D)
		test(t.answer.is_empty() and t.echo_played==0,"wrong note restarts")
		press(t,KEY_E)
		for i in 103:await RenderingServer.frame_post_draw
		press(t,KEY_A)
		get_viewport().get_texture().get_image().save_png(DIR+"/"+id+"_answer.png")
		press(t,KEY_D)
		press(t,KEY_A)
		if id=="hush":
			test(t.land.hatchlings.size()==3,"hatched")
			for i in 91:await RenderingServer.frame_post_draw
			await snap(t,"hush_chicks")
	elif k==3 and id=="postbag":
		test(t.mode=="fight","courier challenge")
		var duel=Stories.duel(id)
		test(not duel.is_empty() and duel.trainer_id=="far_postbag2","correct trainer")
		test(duel.weather==GameState.Weather.RAIN and duel.party_roster.size()==3,"rain relay")
		for i in duel.party_roster.size():
			var member = duel.party_roster[i]
			test(member.level==41+i and member.moves.size()==4,"courier level and move count")
			var valid = member.duplicate(true)
			GameState.tier_opponent_moves(valid)
			test(valid.moves==member.moves,"courier level rules for "+member.species_id)
			for mid in member.moves:
				test(mid in member.learned_moves,"courier learnset "+mid)
		var lead = duel.party_roster[0]
		test("volt_switch" in lead.moves and "roost" not in lead.moves and "thunderbolt" not in lead.moves,"opening pivot")
		test(duel.party_roster[2].held_item=="heavy_duty_boots","final landing")
		lead.moves.clear()
		test(Stories.duel(id).party_roster[0].moves.size()==4,"independent rematch")
		GameState.mark_trainer_defeated(duel.trainer_id,false)
		Stories.win(duel)
	elif k==4 and id=="postbag":
		test(t.mode=="dial","receiver")
		press(t,KEY_E)
		press(t,KEY_A)
		test(t.tooth==2,"skip solved receiver ring")
		press(t,KEY_E)
		var error_note=t.note
		press(t,KEY_D)
		test(t.tooth==1 and t.note!=error_note,"clear stale receiver error")
		for n in [2,1]:
			for i in n:press(t,KEY_W)
			press(t,KEY_E)
	test(Stories.step(id)==k,id+" step "+str(k))
	t.mode="walk"


func run():
	var args=OS.get_cmdline_user_args()
	if args.size():DIR="res://.godot/"+args[0].validate_filename()

	GameState.reset_for_new_game(false)
	GameState.select_starter("cycylo",false)
	GameState.party=[GameState.create_creature("cycylo",72)]
	for name in ["microrapt","trilobug","pyrodon","nautilore","velorix","pteravolt"]:
		GameState.storage_box.append(GameState.create_creature(name,40))
	for i in 6:Stories.put("build"+str(i),1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for id in Stories.SITES:
		if args.has("signal") and id not in Stories.Atlas.SIGNAL:continue
		print("CHECK ",id)
		var t=Tour.new()
		t.visit(self,id)
		await get_tree().process_frame
		t.mode="walk"
		await snap(t,id+"_arrival")
		for k in [1,2,3,4,5]:
			t.pos=t.land.stops[k]
			if t.land.crossing:t.land.crossing.power(k==3)
			else:t.pos+=Vector2(0,1.23)
			t.dir=Vector2.RIGHT if id in ["archway","swing"] else Vector2.DOWN
			t.land.focus=t.pos
			t.land.following=t.pos+Vector2(-0.86,0)
			await snap(t,id+"_"+str(k))
			if id in Stories.Atlas.SIGNAL:await exercise(t,id,k)
			if k==3 and t.land.crossing:
				for j in 30:await RenderingServer.frame_post_draw
				await snap(t,id+"_flow")
		if id in ["strand","ranch","works","aurora","rattle","hush","postbag"]:
			get_viewport().get_texture().get_image().save_png(DIR+"/"+id+"_hud.png")
			t.mode="map"
			for i in 3:await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(DIR+"/"+id+"_map.png")
		t.leave()
		await get_tree().process_frame
	print("RESULT ",snaps," views / ",issues," issues")
	get_tree().quit(issues)
