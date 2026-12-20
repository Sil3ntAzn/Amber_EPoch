extends Node2D

## Visual capture & functional verification for 39c_trophy_room_polish.png.

const OUT_MAIN: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/39c_trophy_room_polish.png"
const OUT_ALL8: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/39c_all8_crests.png"


func _ready() -> void:
	await _run()


func _run() -> void:
	for _i in range(4):
		await get_tree().process_frame

	# Configure realistic mid-game Trophy Room state (Trials I-III earned, IV-VIII locked carved sockets)
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_mirei", "trial_03_garrick"]
	GameState.tower_best_streak = 14
	GameState.battle_points = 185
	GameState.set_flag("trophy_extinction_survivor", true, false)

	var trophy := EpochMedalsPopup.new()
	add_child(trophy)
	for _f in range(8):
		await get_tree().process_frame

	# Assert key museum widgets exist and dynamic selection updates the engraved bronze nameplate
	var p1 := trophy.find_child("TrialCrestPlinth_1", true, false) as Button
	var p2 := trophy.find_child("TrialCrestPlinth_2", true, false) as Button
	var p4 := trophy.find_child("TrialCrestPlinth_4", true, false) as Button
	var p8 := trophy.find_child("TrialCrestPlinth_8", true, false) as Button
	var plaque := trophy.find_child("EngravedBronzeNameplate", true, false)
	var glass := trophy.find_child("MuseumGlassCaseOverlay", true, false)

	var dyn_ok := false
	if is_instance_valid(p2) and is_instance_valid(p4) and is_instance_valid(p1):
		p2.pressed.emit()
		await get_tree().process_frame
		var title_p2 := trophy._detail_title_lbl.text
		p4.pressed.emit()
		await get_tree().process_frame
		var title_p4 := trophy._detail_title_lbl.text
		p1.pressed.emit()
		for _w in range(10):
			await get_tree().process_frame
		var title_p1 := trophy._detail_title_lbl.text
		dyn_ok = ("VOLT" in title_p2 and "RESONANCE" in title_p4 and "BASALT" in title_p1)

	await RenderingServer.frame_post_draw
	var err_main := get_viewport().get_texture().get_image().save_png(OUT_MAIN)
	print("CAPTURE_39C_MAIN err=%d ok_widgets=%s dyn_plaque=%s" % [
		err_main,
		str(p1 != null and p8 != null and plaque != null and glass != null),
		str(dyn_ok),
	])
	trophy.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Scratch check: All 8 Apex Crests unlocked + 50-win Prism streak so we visually inspect every single crest!
	GameState.cleared_apex_trials = [
		"trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren",
		"trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka",
	]
	GameState.tower_best_streak = 50
	GameState.battle_points = 940
	var trophy8 := EpochMedalsPopup.new()
	add_child(trophy8)
	for _f2 in range(8):
		await get_tree().process_frame
	var p8_all := trophy8.find_child("TrialCrestPlinth_8", true, false) as Button
	if is_instance_valid(p8_all):
		p8_all.pressed.emit()
		for _w2 in range(10):
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var err_all8 := get_viewport().get_texture().get_image().save_png(OUT_ALL8)
	print("CAPTURE_39C_ALL8 err=%d" % err_all8)
	trophy8.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
