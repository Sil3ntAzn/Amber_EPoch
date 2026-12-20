extends Node

## GPU Visual Verification Capture: Lively HD-2D Town Exteriors & Scarlet & Violet Home Interior
## Saves:
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/09a_hd2d_lively_town_exteriors.png
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/09b_hd2d_player_house_interior.png

const OUT_09A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/09a_hd2d_lively_town_exteriors.png"
const OUT_09B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/09b_hd2d_player_house_interior.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_captures")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag("mom_intro_seen", true, false)
	GameState.party = [
		GameState.create_starter_instance("kindlony", 8),
	]

	# ==========================================================================
	# 09a: Basalt Haven Lively Building Exteriors at Golden Hour (17.55h)
	# ==========================================================================
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(17.55, true)
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	var bh_ribbon := bh.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(bh_ribbon):
		bh_ribbon.visible = false

	# Frame Player's House exterior: FULL roof + stone chimney + puffing smoke + ArchaeoPlume,
	# glowing amber windows, swaying striped awning, flowerboxes, hanging cottage sign, welcome mat,
	# stacked firewood, watering can, potted ferns, sunlit porch Trilobug & sniffing Microrapt!
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(180.0, 416.0)
		bh.player.set_facing(Vector2.UP)
		bh.player.set_movement_locked(true)
	if is_instance_valid(bh.follower):
		bh.follower.sync_with_lead_party_member()
		bh.follower.set_physics_process(false)
		bh.follower.global_position = Vector2(204.0, 424.0)
	if is_instance_valid(bh.hd2d_stage):
		bh.hd2d_stage._sync_all_actors(0.0)
		bh.hd2d_stage._snap_camera_to_player()

	# Let chimney smoke GPUParticles3D wisps and sway shaders settle visibly
	await _wait_frames(55)
	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png(OUT_09A)
	print("[CAPTURE 09a] Saved %s (%dx%d)" % [OUT_09A, img_a.get_width(), img_a.get_height()])

	bh.queue_free()
	await _wait_frames(6)

	# ==========================================================================
	# 09b: Player's House 1F — Scarlet & Violet Multi-Zone Lived-In Interior
	# ==========================================================================
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(16.8, true)
	var f1_ps := load("res://scenes/interiors/player_house_f1_interior.tscn") as PackedScene
	var f1 := f1_ps.instantiate() as PlayerHouseF1Interior
	add_child(f1)
	await _wait_frames(8)

	var f1_ribbon := f1.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(f1_ribbon):
		f1_ribbon.visible = false

	if is_instance_valid(f1.player):
		f1.player.global_position = Vector2(206.0, 158.0)
		f1.player.set_facing(Vector2.LEFT)
		f1.player.set_movement_locked(true)

	# Let simmering hearth stew cooking steam GPUParticles3D & indoor dust motes rise visibly!
	await _wait_frames(55)
	var img_b := get_viewport().get_texture().get_image()
	img_b.save_png(OUT_09B)
	print("[CAPTURE 09b] Saved %s (%dx%d)" % [OUT_09B, img_b.get_width(), img_b.get_height()])

	f1.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
