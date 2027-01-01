extends Node
# Run with --fixed-fps 24 in an isolated profile. Save the unscaled game
# viewport so the moving water and the travelling camera can be reviewed.
const Tour=preload("res://scripts/expedition/tour.gd")
const DIR="res://.godot/shore_motion/"
func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func run():
	GameState.reset_for_new_game(false)
	GameState.select_starter("cycylo",false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	var frame=0
	for id in ["lock","swing","elder","archway","works"]:
		var t=Tour.new()
		t.visit(self,id)
		await get_tree().process_frame
		t.mode="walk"
		t.pos={"lock":Vector2(0,4.3),"swing":Vector2(-5.3,0),"elder":Vector2(-2,0),"archway":Vector2(-5.5,0),"works":Vector2(2.8,-5)}[id]
		t.dir=Vector2.UP if id=="lock" else Vector2.RIGHT
		t.land.focus=t.pos
		t.land.following=t.pos-t.dir
		var action="ui_up" if id=="lock" else "ui_right"
		for i in 8:await RenderingServer.frame_post_draw
		for i in 96:
			if i==6 or i==61:Input.action_press(action)
			if i=={"lock":28,"swing":33,"elder":16,"archway":34,"works":17}[id] or i==82:Input.action_release(action)
			if id=="works" and i==60:action="ui_left"
			if i==39:
				if t.land.crossing:t.land.crossing.power(true)
				for c in t.land.coils:c.power(true)
			await RenderingServer.frame_post_draw
			var im=t.vp.get_texture().get_image()
			if im.save_jpg(DIR+"%04d.jpg"%frame,.97)!=OK:
				get_tree().quit(1)
				return
			frame+=1
		print("CHECK ",id," ",t.pos)
		t.leave()
		await get_tree().process_frame
	print("RESULT ",frame," frames")
	get_tree().quit()
