extends Node

## GPU Visual Verification Capture: Relocated Basalt Wheelworks (Sparkcrag City) + Amber Syndicate Heist
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/17_wheelworks_syndicate_heist.png (1152x720)
## Displays:
##  - Relocated Basalt Wheelworks in Town #2 (Sparkcrag City) with Master Cog, spinning gears & warm sparks
##  - Textured pixel-art paneled/dithered amber-cream Med-Bay roof dome (SparkcragMedBay) cleanly in upper-left background
##  - Two Amber Syndicate Grunts confronting Aurora & Master Cog and snatching the Paleo-Bike off the stand
##  - Sleek top-right "YOUR GOLD: 2,450 G" Wallet Pill
##  - Spaced pixel dialogue ("1,000,000G PALEO-BIKE!") with +1px char / +2px space spacing (zero crowding)
##  - Overhead '!' bubble cleanly hidden/faded out during dialogue (NPCInteractionIndicator)!

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/17_wheelworks_syndicate_heist.png"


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
	GameState.gold = 2450
	GameState.revoke_bicycle()
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.MET_WHEELWRIGHT, false, false)
	GameState.set_flag(GameState.StoryFlags.BIKE_HEIST_ACTIVE, false, false)
	GameState.set_flag(GameState.StoryFlags.ACT1_VEX_SPARKCRAG_REMATCH_DONE, true, false)
	GameState.set_flag(GameState.StoryFlags.ACT1_SYNDICATE_INTRO_SEEN, true, false)
	GameState.party = [
		GameState.create_starter_instance("kindlony", 14),
		GameState.create_starter_instance("finnyx", 13),
	]
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(14.8, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var ps := load("res://scenes/overworld/sparkcrag_city.tscn") as PackedScene
	var sp := ps.instantiate() as OverworldZone2D
	add_child(sp)
	await _wait_frames(6)

	var cog := sp.ysort_entities.get_node_or_null("BasaltWheelworksMasterCog") as WheelwrightNPC
	# Position Aurora & Kindlony cleanly in front of Basalt Wheelworks so BOTH Sparkcrag Med-Bay's textured dome
	# (upper-left) AND Basalt Wheelworks + Master Cog + the two Syndicate Grunts fill the frame!
	if is_instance_valid(sp.player):
		sp.player.global_position = Vector2(286.0, 244.0)
		sp.player.set_facing(Vector2.RIGHT)
		sp.player.set_movement_locked(true)
	if is_instance_valid(sp.follower):
		sp.follower.sync_with_lead_party_member()
		sp.follower.set_physics_process(false)
		sp.follower.global_position = Vector2(256.0, 258.0)

	# Hide auto-fading location ribbon so the scene & top-right YOUR GOLD pill read cleanly
	var ribbon := sp.find_child("ZoneLocationRibbon", true, false) as CanvasItem
	if is_instance_valid(ribbon):
		ribbon.visible = false

	# Pose live 3D Amber Syndicate Heist confrontation + open spaced dialogue + YOUR GOLD wallet pill!
	if is_instance_valid(cog) and is_instance_valid(sp.hd2d_stage):
		var cpos3 := sp.hd2d_stage._map_2d(cog.position)
		cog.force_show_heist_confrontation_for_preview()
		sp.hd2d_stage.pose_heist_confrontation_3d(cpos3)

	# Advance ~0.45s so NPCInteractionIndicator cleanly fades Master Cog's overhead '!' to alpha=0.0!
	await get_tree().create_timer(0.45).timeout
	# Slightly widen/pull back camera framing for the showcase capture so BOTH the full textured Med-Bay dome
	# (upper-left) AND Basalt Wheelworks + Syndicate Grunts + Aurora/Kindlony read together cleanly!
	if is_instance_valid(sp.hd2d_stage) and is_instance_valid(sp.hd2d_stage.camera):
		sp.hd2d_stage.set_process(false)
		sp.hd2d_stage.camera.fov = 40.5
		sp.hd2d_stage.camera.position += Vector3(0.4, 1.70, 1.05)
	await _wait_frames(4)

	var ind_vis := false
	if is_instance_valid(sp.hd2d_stage):
		var cbb := sp.hd2d_stage.find_child("HD2DWheelwright_BasaltWheelworksMasterCog", true, false)
		var ind := cbb.get_node_or_null("NPCInteractionIndicator") as NPCInteractionIndicator if is_instance_valid(cbb) else null
		ind_vis = ind.is_indicator_visible() if is_instance_valid(ind) else false
	print("[CAPTURE 17] wallet_pill='%s' | cog_indicator_visible_during_dlg=%s" % [
		cog.get_wallet_pill_text() if is_instance_valid(cog) else "", str(ind_vis)
	])

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	sp.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
