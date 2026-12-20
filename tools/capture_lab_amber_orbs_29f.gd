extends Node

## GPU Visual Verification Capture: Professor's Lab Starter Amber Orbs Prop Swap
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29f_lab_amber_orbs_fix.png (1152x720)
## Verifies:
##  1. Three original faceted golden Amber Orbs (with fossil/ammonite core motif & warm glow) replace the 3 Poké Balls
##  2. Subtle elemental pedestal glow rings & uplights hint at Kindlony (ember-orange), Finnyx (aqua-blue), Cycylo (emerald-green)
##  3. Professor Von Valencius's face remains cleanly unobstructed & TEXTURE_FILTER_NEAREST pixel-art standards stay intact

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29f_lab_amber_orbs_fix.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(16.6, true)

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style("scout_a", false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.set_flag("lab_intro_seen", true, false)
	GameState.party = []

	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	add_child(lab)
	await _wait_frames(10)

	var lab_ribbon := lab.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(lab_ribbon):
		lab_ribbon.visible = false
	if is_instance_valid(lab.player):
		lab.player.global_position = Vector2(0.0, 56.0)
		lab.player.set_facing(Vector2.UP)
		lab.player.set_movement_locked(true)
		lab.player.sync_active_player_avatar()

	await _wait_frames(45)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE 29F] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	lab.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
