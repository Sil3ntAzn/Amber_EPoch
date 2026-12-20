extends Node

## GPU Visual Verification Capture: Polygon Cleanup & Tree Spacing Pass
## Saves:
##  1. _visual_check/02k_hd2d_spacing_and_props_clean.png (Basalt Haven Berry Tree alcove + Botanist Stall + pixel-art props)
##  2. _visual_check/02k_route1_foraging_alcoves.png (Route 1 Cinder-Pecha Berry Tree + Honey Tree alcoves + decorative Cycad Palms)

const OUT_BASALT := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/02k_hd2d_spacing_and_props_clean.png"
const OUT_ROUTE1 := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/02k_route1_foraging_alcoves.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_captures")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.8, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	GameState.party = [GameState.create_creature("kindlony", 8)]
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)

	# 1. Basalt Haven: Frame Oran-Sap Berry Tree foraging alcove + Botanist Stall + Street Lanterns + Wildflowers + Houses!
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)

	# Put player comfortably beside the Oran-Sap Berry Tree clearing on lush grass!
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(24.6 * 16.0, 24.4 * 16.0)
	var flw1: Node2D = bh.get("follower") as Node2D
	if is_instance_valid(flw1):
		flw1.global_position = Vector2(23.8 * 16.0, 24.8 * 16.0)
	# Ensure BasaltSoilPlot01 shows a lush flowering sapling on damp watered loam pad for visual clarity!
	var plot1 := bh.ysort_entities.get_node_or_null("BasaltSoilPlot01") as BerrySoilPatch
	if plot1 != null:
		GameState.berry_plots[plot1.plot_id] = {
			"berry_id": "cinder_pecha_berry",
			"stage": GameState.BerryPlotStage.SAPLING,
			"watered": true,
			"mulched": true,
			"battles_left": 1,
		}
		plot1.plot_stage_changed.emit(GameState.BerryPlotStage.SAPLING, true)
		plot1.queue_redraw()
	# Let HD2DOverworldStage sync player & follower 3D sprites to the new meadow position BEFORE freezing camera!
	await _wait_frames(5)

	# Hide auto-fading zone card / HUD banner clutter so the HD-2D environment is 100% visible
	for ch in bh.get_children():
		if ch is CanvasLayer and ch.name.contains("HUD"):
			ch.visible = false

	# Position HD-2D camera cleanly to showcase the lush grass Berry Tree clearing, Soil Plot, Botanist Stall, Streetlamps, Wildflowers & Lab!
	if is_instance_valid(bh.hd2d_stage):
		var cam := bh.hd2d_stage.get_viewport().get_camera_3d()
		if cam != null:
			bh.hd2d_stage.set_process(false)
			cam.fov = 34.0
			cam.global_position = Vector3(24.0, 7.2, 32.8)
			cam.look_at(Vector3(24.2, 0.85, 22.4), Vector3.UP)
	await _wait_frames(8)

	var img1 := get_viewport().get_texture().get_image()
	img1.save_png(OUT_BASALT)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_BASALT, img1.get_width(), img1.get_height()])

	bh.queue_free()
	await _wait_frames(6)

	# 2. Route 1: Frame Cinder-Pecha Berry Tree + Golden Honey Tree alcoves + Ribcage Arch + Cycad Palms!
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1 := r1_ps.instantiate() as OverworldZone2D
	add_child(r1)
	await _wait_frames(8)

	if is_instance_valid(r1.player):
		r1.player.global_position = Vector2(33.2 * 16.0, 14.2 * 16.0)
	var flw2: Node2D = r1.get("follower") as Node2D
	if is_instance_valid(flw2):
		flw2.global_position = Vector2(32.2 * 16.0, 14.6 * 16.0)
	var htree := r1.ysort_entities.get_node_or_null("Route1HoneyTree") as HoneyTree
	if htree != null:
		GameState.honey_trees[htree.tree_id] = {
			"state": GameState.HoneyTreeState.SLATHERED,
			"bait_id": "sweet_amber_honey",
			"battles_left": 1,
			"zone_id": "route_1",
		}
		htree.honey_state_changed.emit(htree.tree_id, GameState.HoneyTreeState.SLATHERED)
		htree.queue_redraw()

	if is_instance_valid(r1.hd2d_stage):
		var cam2 := r1.hd2d_stage.get_viewport().get_camera_3d()
		if cam2 != null:
			r1.hd2d_stage.set_process(false)
			cam2.fov = 34.0
			cam2.global_position = Vector3(33.0, 7.8, 22.8)
			cam2.look_at(Vector3(33.0, 0.9, 11.8), Vector3.UP)
	await _wait_frames(10)

	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(OUT_ROUTE1)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_ROUTE1, img2.get_width(), img2.get_height()])

	r1.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
