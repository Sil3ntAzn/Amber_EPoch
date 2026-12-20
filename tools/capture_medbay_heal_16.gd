extends Node

## GPU Visual Verification Capture: Med-Bay Final Visual Polish & Fast Mid-Heal Party Orb Sequence
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/16_hd2d_med_bay_heal_sequence.png (1152x720)
## Displays:
##  - Mid-heal active state: 3 glowing golden-green Capture Orbs (Amber/Great/Ultra tiers) on the 6-slot tray,
##    both dual vital-sign monitors behind the counter pulsing golden-green in sync, golden-green sparkles & bloom
##  - Distinct right-side Lounge Visitor NPC (scout_female) vs left-side Tech-Mart Clerk (lab_assistant_m)
##  - Softened honey-oak floor planks (~22% softer seams, shimmer-free)
##  - Rich warm golden-hour sunset window (#D4743E -> #F2A652 -> #FFD680) + angled sunlight shaft (zero whiteout)
##  - Warm dark-stained walnut wood Tech-Mart left shelf (matching right-hand bookshelf)
##  - Clean Mart awning clearance from the glowing amber 2F Lift archway behind it!

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/16_hd2d_med_bay_heal_sequence.png"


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
	var m1 := GameState.create_starter_instance("kindlony", 14)
	m1["caught_orb"] = "amber_orb"
	var m2 := GameState.create_starter_instance("finnyx", 13)
	m2["caught_orb"] = "great_orb"
	var m3 := GameState.create_starter_instance("cycylo", 12)
	m3["caught_orb"] = "ultra_orb"
	GameState.party = [m1, m2, m3]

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

	# Hide zone location ribbon cleanly so the 2F lift & awning clearance are 100% unobstructed
	var ribbon := med.find_child("ZoneLocationRibbon", true, false) as CanvasItem
	if is_instance_valid(ribbon):
		ribbon.visible = false

	var stage: HD2DInteriorStage = med._trial_hd2d_stage
	var idle_orbs := stage.medbay_healing_tray.get_visible_orb_count() if (is_instance_valid(stage) and is_instance_valid(stage.medbay_healing_tray)) else -1

	# Pose mid-heal state with 3 glowing golden-green party orbs & synchronized dual vital monitors!
	if is_instance_valid(stage) and is_instance_valid(stage.medbay_healing_tray):
		stage.medbay_healing_tray.pose_mid_heal_state(3, ["amber_orb", "great_orb", "ultra_orb"], 1.0)
	# Let golden-green healing sparkles emit for ~0.45s so they rise visibly above the glowing orbs!
	await get_tree().create_timer(0.45).timeout
	await _wait_frames(4)

	var mid_orbs := stage.medbay_healing_tray.get_visible_orb_count() if (is_instance_valid(stage) and is_instance_valid(stage.medbay_healing_tray)) else -1
	print("[CAPTURE 16] idle_orbs=%d | mid_heal_orbs=%d" % [idle_orbs, mid_orbs])

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	med.queue_free()
	await _wait_frames(3)
	get_tree().quit(0)
