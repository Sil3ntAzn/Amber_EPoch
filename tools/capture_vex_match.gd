extends Node

const OUT_DIR: String = "res://_visual_check"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run")


func _wait_frames(n: int = 8) -> void:
	for _i in range(n):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _run() -> void:
	GameState.reset_for_new_game(false)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	GameState.party.clear()
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.set_flag("starter_chosen", false, false)

	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	add_child(lab)
	await _wait_frames(10)
	if is_instance_valid(lab.player) and is_instance_valid(lab.rival_vex_actor):
		lab.player.global_position = lab.rival_vex_actor.position + Vector2(-24.0, 14.0)
		lab.player.set_facing(Vector2.RIGHT)
	await _wait_frames(8)
	if is_instance_valid(lab.rival_vex_actor):
		lab.rival_vex_actor.interact(lab.player)
	await _wait_frames(6)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var abs_p := ProjectSettings.globalize_path("%s/01e_vex_sprite_dialogue_match.png" % OUT_DIR)
		img.save_png(abs_p)
		print("[VEX VISUAL] Captured %s (%dx%d)" % [abs_p, img.get_width(), img.get_height()])
	lab.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
