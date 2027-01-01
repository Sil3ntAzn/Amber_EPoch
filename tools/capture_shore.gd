extends Node

const Tour=preload("res://scripts/expedition/tour.gd")
const Kit=preload("res://ui/field_kit.gd")
const Stories=Tour.Logbook
const DIR="res://.godot/shore_views"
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

func run():
	GameState.reset_for_new_game(false)
	GameState.select_starter("cycylo",false)
	GameState.party=[GameState.create_creature("cycylo",72)]
	for name in ["microrapt","trilobug","pyrodon","nautilore","velorix","pteravolt"]:
		GameState.storage_box.append(GameState.create_creature(name,40))
	for i in 6:Stories.put("build"+str(i),1)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	for id in Stories.SITES:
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
			if k==3 and t.land.crossing:
				for j in 30:await RenderingServer.frame_post_draw
				await snap(t,id+"_flow")
		if id in ["strand","ranch","works","aurora"]:
			get_viewport().get_texture().get_image().save_png(DIR+"/"+id+"_hud.png")
			t.mode="map"
			for i in 3:await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(DIR+"/"+id+"_map.png")
		t.leave()
		await get_tree().process_frame
	print("RESULT ",snaps," views / ",issues," issues")
	get_tree().quit(issues)
