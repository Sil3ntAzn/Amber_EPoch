extends Node

## Verification & Visual Capture Harness for Task 62:
##  - BootValidator (0 errors)
##  - Notice Board HUD overlap fix (active LURE + REPEL pills hidden while open, restored on close)
##  - Handcrafted 9-slice Timber/Bronze Notice Board + Brass-Pinned Field-Posting Card + Pixel Reward Icons + Compact Directory Pills
##  - Mathematically smooth, optically centered Basalt Haven Ammonite Spiral Plaza mosaic
##  - Captures:
##      _visual_check/62a_notice_board_overhaul.png
##      _visual_check/62b_basalt_haven_ammonite_plaza.png

const OUT_BOARD := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/62a_notice_board_overhaul.png"
const OUT_PLAZA := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/62b_basalt_haven_ammonite_plaza.png"


func _ready() -> void:
	await get_tree().process_frame
	var all_ok := true

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	print("[62_VERIFY] BootValidator errors=%d checks=%d" % [errs.size(), int(rep.get("checks_run", 0))])
	if not errs.is_empty():
		all_ok = false
		for e in errs:
			print("[62_VERIFY] BOOT_ERR: %s" % str(e))

	# 2. Prepare live party with Fire-type Kindlony + active LURE & REPEL pills!
	GameState.trainer_name = "Aurora"
	GameState.gold = 2450
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag("mq_completed_mq_basalt_forge_heat", false, false)
	GameState.set_flag("mq_accepted_mq_basalt_forge_heat", false, false)
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.party.append(GameState.create_creature("tricerock", 12))
	GameState.active_lure_steps = 150
	GameState.active_repel_steps = 100
	GameState.current_zone_id = "basalt_haven"
	GameState.current_overworld_weather = GameState.Weather.NONE
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(12.5, true)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)

	var basalt_ps := ResourceLoader.load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var zone := basalt_ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(12)
	GameState.current_overworld_weather = GameState.Weather.NONE
	if zone.has_method("_refresh_ecosystem_hud_pills"):
		zone.call("_refresh_ecosystem_hud_pills")
	await _wait_frames(4)

	# Confirm LURE + REPEL pills are visible BEFORE opening Notice Board
	var eco_box := zone.find_child("EcosystemStatusPills", true, false) as Control
	var lure_pill := zone.find_child("AmberLurePill", true, false) as Control
	var repel_pill := zone.find_child("RepelPill", true, false) as Control
	var pre_hud_ok := is_instance_valid(eco_box) and eco_box.visible and is_instance_valid(lure_pill) and lure_pill.visible and is_instance_valid(repel_pill) and repel_pill.visible
	print("[62_VERIFY] Pre-Modal HUD Pills Visible: eco=%s lure=%s repel=%s ok=%s" % [
		str(is_instance_valid(eco_box) and eco_box.visible),
		str(is_instance_valid(lure_pill) and lure_pill.visible),
		str(is_instance_valid(repel_pill) and repel_pill.visible),
		str(pre_hud_ok),
	])
	if not pre_hud_ok:
		all_ok = false

	# Position player cleanly in the central courtyard facing north so the background behind the modal looks great
	if is_instance_valid(zone.player):
		zone.player.global_position = Vector2(352.0, 326.0)
		zone.player.set_facing(Vector2.UP)
	if is_instance_valid(zone.follower):
		zone.follower.global_position = Vector2(326.0, 326.0)
	await _wait_frames(8)

	# 3. Open Basalt Haven Town Notice Board & verify zero HUD overlap + all UI elements!
	var board := zone.ysort_entities.get_node_or_null("TownNoticeBoard") as TownNoticeBoard
	if board == null:
		print("[62_VERIFY] FAIL: TownNoticeBoard not found in Basalt Haven")
		get_tree().quit(1)
		return

	board.interact(zone.player)
	await _wait_frames(8)

	var hud_hidden_ok := (not eco_box.visible) and (not lure_pill.visible) and (not repel_pill.visible) and TownNoticeBoard.is_any_open()
	var modal := board._modal_layer
	var has_backdrop := is_instance_valid(modal) and modal.find_child("NoticeBoardBackdrop", true, false) != null
	var has_crest := is_instance_valid(modal) and modal.find_child("HeaderCrestIcon", true, false) != null
	var has_pinned := is_instance_valid(modal) and modal.find_child("HelpDeskPinnedCard", true, false) != null
	var has_ribbon := is_instance_valid(modal) and modal.find_child("QuestStatusRibbon", true, false) != null
	var has_rewards := is_instance_valid(modal) and modal.find_child("RewardIconsRow", true, false) != null
	var has_cta := is_instance_valid(modal) and modal.find_child("HelpDeskCTAButton", true, false) != null
	var pills_box := modal.find_child("FacilityPillsContainer", true, false) as HBoxContainer if is_instance_valid(modal) else null
	var pill_labels: Array[String] = []
	if is_instance_valid(pills_box):
		for ch in pills_box.get_children():
			for sub_n in ch.find_children("*", "Label", true, false):
				pill_labels.append((sub_n as Label).text)
	var pills_ok := pill_labels == ["LAB", "MED-BAY", "SMITHY", "FERRY", "AMBERBOX"]
	var modal_ok := hud_hidden_ok and has_backdrop and has_crest and has_pinned and has_ribbon and has_rewards and has_cta and pills_ok
	print("[62_VERIFY] Notice Board Modal | hud_hidden=%s backdrop=%s crest=%s pinned=%s ribbon=%s rewards=%s cta=%s pills=%s ok=%s" % [
		str(hud_hidden_ok), str(has_backdrop), str(has_crest), str(has_pinned), str(has_ribbon), str(has_rewards), str(has_cta), str(pill_labels), str(modal_ok)
	])
	if not modal_ok:
		all_ok = false

	# Capture 62a: Overhauled Notice Board (zero LURE/REPEL bleed-through!)
	await _snap(OUT_BOARD)

	# 4. Close Notice Board & verify LURE / REPEL pills restore immediately!
	board._close_modal()
	await _wait_frames(6)
	var restored_ok := eco_box.visible and lure_pill.visible and repel_pill.visible and (not TownNoticeBoard.is_any_open())
	print("[62_VERIFY] Post-Close HUD Restored: eco=%s lure=%s repel=%s ok=%s" % [
		str(eco_box.visible), str(lure_pill.visible), str(repel_pill.visible), str(restored_ok)
	])
	if not restored_ok:
		all_ok = false

	# 5. Clear LURE/REPEL pills and frame the Basalt Haven Ammonite Spiral Plaza cleanly!
	GameState.active_lure_steps = 0
	GameState.active_repel_steps = 0
	if zone.has_method("_refresh_ecosystem_hud_pills"):
		zone.call("_refresh_ecosystem_hud_pills")
	if is_instance_valid(zone.player):
		zone.player.global_position = Vector2(352.0, 344.0)
		zone.player.set_facing(Vector2.DOWN)
	if is_instance_valid(zone.follower):
		zone.follower.global_position = Vector2(318.0, 342.0)
		zone.follower.sync_with_lead_party_member()
	# Move any nearby roaming NPCs slightly clear of the ammonite centerpiece so the entire spiral is unobstructed
	for ch in zone.ysort_entities.get_children():
		if ch is TownWalkerNPC:
			var np := ch as TownWalkerNPC
			if np.global_position.distance_to(Vector2(352.0, 288.0)) < 58.0:
				np.patrol_waypoints = PackedVector2Array([Vector2(282.0, 278.0)])
				np.global_position = Vector2(282.0, 278.0)
				np.facing_dir = Vector2.RIGHT
	# Dismiss the timed location banner or leave it crisp? Wait 10 frames so camera settles dead-center on plaza!
	await _wait_frames(14)
	await _snap(OUT_PLAZA)

	zone.queue_free()
	await _wait_frames(2)

	print("[62_VERIFY] ALL_62_OK=%s" % str(all_ok))
	get_tree().quit(0 if all_ok else 1)


func _snap(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(abs_path.get_base_dir())
	var err := img.save_png(abs_path)
	print("[62_VERIFY] Saved %s (err=%d size=%dx%d)" % [abs_path.get_file(), err, img.get_width(), img.get_height()])


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
