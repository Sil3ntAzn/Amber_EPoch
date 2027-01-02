extends Node

const J = preload("res://scripts/expedition/journey.gd")
const Stage = preload("res://scripts/expedition/landscape.gd")
var issues := 0
func check(test, label):
	if not test:
		print("FAIL ",label)
		issues+=1

func _ready():
	call_deferred("run")

func run():
	GameState.reset_for_new_game(false)
	GameState.add_caught_creature(GameState.create_creature("kindlony",20),false)
	for id in J.Atlas.REQUESTS:
		var site=J.SITES[id]
		var stage = Stage.new()
		add_child(stage)
		stage.build(id)
		for link in stage.segments:
			for s in 81:
				check(stage.can_walk(link[0].lerp(link[1],s/80.0)),id+" walkway")
		stage.focus=stage.stops[1]
		stage.following=stage.focus+Vector2(-1.1,1.32)
		for f in 10:
			stage.update_view(1.0/60.0,stage.stops[1]+Vector2.DOWN,Vector2.UP,false,0)
			await get_tree().process_frame
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://.godot/request_"+id+".png")
		check(J.menu("requests",site[1]).size()==6,id+" menu")
		for i in 5:
			var point=stage.stops[i+1]
			var row=site[5][i]
			check(stage.can_walk(point) or stage.can_walk(point+Vector2(0,0.7)),id+str(i)+" walk")
			if row.size()>3:
				match row[3]:
					"fight":
						check(J.advance(id,i)=="",id+" bypass fight")
						check(J.duel(id).get("far_key","")==id+str(i),id+" trainer")
						GameState.mark_trainer_defeated("far_"+id+str(i),false)
					"partner":
						check(J.advance(id,i)=="",id+" missing partner")
						if row[4]=="water":
							GameState.add_caught_creature(GameState.create_creature("finnyx",12),false)
						else:
							GameState.party[0].is_fused=true
			var note=J.advance(id,i)
			check(not note.is_empty() and J.step(id)==i+1,id+" station "+str(i))
			if i==4:print("JOB ",id," ",note)
		var bag=GameState.bag.duplicate(true)
		check(J.advance(id,4)=="" and GameState.bag==bag,id+" duplicate payout")
		stage.queue_free()
		await get_tree().process_frame
	GameState.load_game()
	check(J.stamp_count()==6,"persist stamps")
	print("REQUESTS ",J.stamp_count()," finished, ",issues," issues")
	get_tree().quit(1 if issues else 0)
