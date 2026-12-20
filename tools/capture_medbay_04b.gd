extends Node

## GPU Visual Verification Capture: Polished HD-2D Amber-Core Med-Bay 1F (Post-Toast Auto-Fade)
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/04b_hd2d_med_bay_polished.png
## Displays:
##  - 0 floating Label3D nodes (baked Healing Crest / Capture-Orb plaque, Up-Stairs & Guild Crest plaque, clean PC)
##  - Soft warm honey-oak floor planks (zero high-contrast shimmering grid)
##  - Warm golden-hour sunset window (#FFF2C6 -> #F5B971) with soft sunlit shaft
##  - Location Toast naturally faded/slid out after 2.8s hold so the 2F doorway is 100% unobstructed
##  - Bottom control hint bar rendered in authentic Gen 5 Pokémon BW2 pixel RPG font!

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/04b_hd2d_med_bay_polished.png"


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
	GameState.trainer_style = "scout_b"
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.party = [
		GameState.create_starter_instance("kindlony", 12),
		GameState.create_starter_instance("finnyx", 11),
		GameState.create_starter_instance("cycylo", 10),
	]

	var ps := load("res://overworld/interiors/med_bay_interior.tscn") as PackedScene
	var med := ps.instantiate() as BuildingInterior
	add_child(med)
	await _wait_frames(6)

	if is_instance_valid(med.player):
		med.player.global_position = Vector2(0.0, 22.0)
		med.player.set_facing(Vector2.UP)
		med.player.set_movement_locked(true)
	if is_instance_valid(med.follower):
		med.follower.sync_with_lead_party_member()
		med.follower.set_physics_process(false)
		med.follower.global_position = Vector2(22.0, 30.0)

	# Quick scratch preview while Location Toast is visible (0.65s) to verify BW2 pixel typography
	await get_tree().create_timer(0.65).timeout
	await _wait_frames(2)
	var scratch_dir := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch"
	DirAccess.make_dir_recursive_absolute(scratch_dir)
	var toast_img := get_viewport().get_texture().get_image()
	toast_img.save_png(scratch_dir + "/medbay_toast_preview.png")

	# Wait naturally for the 2.8s Location Toast to hold and gracefully fade/slide out!
	await get_tree().create_timer(3.15).timeout
	await _wait_frames(4)

	var l3d_count := med.find_children("*", "Label3D", true, false).size()
	var ribbon := med.find_child("ZoneLocationRibbon", true, false) as ZoneBannerRibbon
	var toast_visible := is_instance_valid(ribbon) and ribbon.visible
	print("[CAPTURE 04b] Label3D count=%d | LocationToast visible after 3.75s=%s" % [l3d_count, str(toast_visible)])

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	med.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
