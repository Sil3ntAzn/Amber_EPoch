extends Node

## GPU Visual Verification Capture: Basalt Haven Player's House Roof & Ambient Grounding Fix
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29e_basalt_haven_roof_fix.png (1152x720)
## Verifies:
##  1. PlayerHouse's red terracotta roof in Basalt Haven is completely clear (0 fiery lizard/dino on roof!)
##  2. AmbientGardenArchaeoPlume, AmbientPorchTrilobug & AmbientFlowerboxMicrorapt sit cleanly grounded on walkable grass/path tiles
##  3. Existing Basalt Haven architecture, foliage, collisions & golden-hour HD-2D atmosphere stay intact

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29e_basalt_haven_roof_fix.png"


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

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style("scout_a", false)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.party = [
		GameState.create_starter_instance("kindlony", 6),
	]
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(15.2, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(6)

	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(176.0, 422.0)
		bh.player.set_facing(Vector2.DOWN)
		bh.player.set_movement_locked(true)
		bh.player.sync_active_player_avatar()
	if is_instance_valid(bh.follower):
		bh.follower.sync_with_lead_party_member()
		bh.follower.set_physics_process(false)
		bh.follower.global_position = Vector2(194.0, 424.0)

	# Hide auto-fading zone ribbon so the full house roof & front yard are unobstructed
	var ribbon := bh.find_child("ZoneLocationRibbon", true, false) as CanvasItem
	if is_instance_valid(ribbon):
		ribbon.visible = false

	await _wait_frames(6)

	# Gently frame PlayerHouse's red roof AND front/side yard so both empty roof & grounded ArchaeoPlume are crystal clear!
	if is_instance_valid(bh.hd2d_stage) and is_instance_valid(bh.hd2d_stage.camera):
		bh.hd2d_stage.set_process(false)
		var house_ctr3 := bh.hd2d_stage._map_2d(Vector2(170.0, 392.0))
		bh.hd2d_stage.camera.fov = 38.0
		bh.hd2d_stage.camera.position = house_ctr3 + Vector3(0.0, 6.2, 7.6)
		bh.hd2d_stage.camera.look_at(house_ctr3 + Vector3(0.0, 0.9, 0.2), Vector3.UP)
	await _wait_frames(5)

	var amb_summary: PackedStringArray = []
	for ch in bh.ysort_entities.get_children():
		if ch is AmbientTownCreature:
			var ac := ch as AmbientTownCreature
			amb_summary.append("%s@%s(y=%.2f)" % [ac.name, str(ac.position), ac.elevation_m])
	print("[CAPTURE 29E] Basalt Haven ambient creatures: ", ", ".join(amb_summary))

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE 29E] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	bh.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
