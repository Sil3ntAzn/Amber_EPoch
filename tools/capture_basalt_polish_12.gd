extends Node

## GPU Visual Verification Capture: Basalt Haven Town Square Polish
## Saves:
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/12_hd2d_basalt_haven_polished.png

const OUT_12 := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/12_hd2d_basalt_haven_polished.png"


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
		TimeOfDayManager.set_world_time(15.2, true)

	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.catch_combo_species = ""
	GameState.catch_combo_count = 0
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.DEFEATED_VEX_R1, true, false)
	GameState.set_flag(GameState.StoryFlags.HAS_WATERING_PAIL, false, false) # Shows Botanist Tala's clean '?' icon!
	GameState.party = [GameState.create_starter_instance("kindlony", 8)]

	# Guarantee Basalt Haven's Berry Tree is RIPE and Soil Plot 01 is EMPTY (dressed cedar planter!)
	if GameState.berry_plots.has("tree_basalt_haven_oran_01"):
		var d: Dictionary = GameState.berry_plots["tree_basalt_haven_oran_01"]
		d["stage"] = GameState.BerryPlotStage.RIPE
		GameState.berry_plots["tree_basalt_haven_oran_01"] = d
	if GameState.berry_plots.has("plot_basalt_haven_01"):
		var d2: Dictionary = GameState.berry_plots["plot_basalt_haven_01"]
		d2["stage"] = GameState.BerryPlotStage.EMPTY
		GameState.berry_plots["plot_basalt_haven_01"] = d2

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(10)

	# Position Aurora & Kindlony in the iconic central Ammonite Plaza overlooking:
	# - Carved Basalt Stone Braziers (0 bare ground flames!)
	# - Baked Pixel-Art BASALT HAVEN Wooden Town Sign
	# - Raised Shaded-Cloth Market Stall with Botanist Tala's face clearly visible + clean '?' indicator
	# - Upgraded Lush Triassic Oran-Sap Berry Cycad + Dressed Cedar Berry-Planting Plot on the right
	# - Clamped Ambient NPC speech bubble on Youngster Leo near the left edge (strictly inside 12px margin!)
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(368.0, 326.0) # (23.0, 20.375)
		bh.player.set_facing(Vector2.DOWN)
		bh.player.set_movement_locked(false)
	if is_instance_valid(bh.follower):
		bh.follower.sync_with_lead_party_member()
		bh.follower.set_physics_process(false)
		bh.follower.global_position = Vector2(342.0, 330.0)

	if is_instance_valid(bh.hd2d_stage):
		bh.hd2d_stage._sync_all_actors(0.0)
		bh.hd2d_stage._snap_camera_to_player()

	# Trigger Youngster Leo's ambient chatter bubble so we visually verify 12px viewport clamping!
	var leo := bh.ysort_entities.get_node_or_null("BasaltYoungster")
	var leo_bark: AmbientBarkBubble = bh.hd2d_stage.get_ambient_bark_for_node(leo) if (is_instance_valid(bh.hd2d_stage) and leo != null) else null
	if is_instance_valid(leo_bark):
		leo_bark.reset_cooldown()
		var leo_p3 := Vector3(282.0 / 16.0, 0.0, 284.0 / 16.0)
		leo_bark.update_proximity(0.30, leo_p3 + Vector3(1.2, 0.0, 0.0), leo_p3, 1.0, false)
		leo_bark.update_proximity(0.30, leo_p3 + Vector3(1.2, 0.0, 0.0), leo_p3, 1.3, false)

	await _wait_frames(34)

	if is_instance_valid(leo_bark):
		print("[CAPTURE 12] Leo bark visible=%s clamped=%s rect=%s" % [
			str(leo_bark.visible),
			str(leo_bark.is_clamped_within_viewport(12.0)),
			str(leo_bark.get_clamped_screen_rect()),
		])

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_12)
	print("[CAPTURE 12] Saved %s (%dx%d)" % [OUT_12, img.get_width(), img.get_height()])

	bh.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
