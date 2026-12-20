extends Node

## Verification & Capture for 52a: Kindle Campfire Cooking Polish
##  1. Confirms BootValidator passes with 0 errors.
##  2. Tosses the Amber Toy (verifies visible/active), then enters [3] COOK STEW -> STIRRING
##     and verifies the Amber Toy fades out & hides cleanly so it never lingers over ground bars.
##  3. Saves 1152x720 cooking-state capture to _visual_check/52a_kindle_campfire_cook_polish.png.

const OUT_52A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/52a_kindle_campfire_cook_polish.png"

var _fails: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] %s" % msg)
	else:
		_fails.append(msg)
		push_error("[FAIL] %s" % msg)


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

	var bv := BootValidator.run_validation(true)
	_check(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator passed with 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	var k := GameState.create_creature("kindlony", 18)
	k["friendship"] = 240
	var f := GameState.create_creature("finnyx", 16)
	f["friendship"] = 148
	var c := GameState.create_creature("cycylo", 17)
	c["friendship"] = 212
	var a := GameState.create_creature("amberglow", 15)
	a["friendship"] = 122
	GameState.party = [k, f, c, a]
	GameState.bag["cinder_pecha_berry"] = 3
	GameState.bag["oran_sap_berry"] = 3
	GameState.apply_stew_buff("rare_fossil_luck", "Caldera Hearty Stew", 900.0, 1.35, "FOSSIL LUCK +35%", false)

	var camp_scene := load("res://ui/kindle_campfire.tscn") as PackedScene
	var camp := camp_scene.instantiate() as KindleCampfire
	add_child(camp)
	await _wait_frames(8)

	camp.set_time_of_day_override("dusk")
	camp.set_showcase_apex_card({ "species_id": "pyrodon", "level": 29 })
	camp._refresh_buff_pill()
	camp._party_actors[1].force_nap()

	# Toss Amber Toy and confirm it is actively visible before cooking starts
	camp.toss_toy(2, false)
	await get_tree().create_timer(0.45).timeout
	await _wait_frames(3)
	_check(is_instance_valid(camp._tossed_toy_node) and camp._tossed_toy_node.visible,
		"Amber Toy is visible in play area right after tossing")

	# Enter [3] COOK STEW -> verify Amber Toy fades out & hides cleanly
	camp.open_stew_cooking_loop()
	await get_tree().create_timer(0.22).timeout
	await _wait_frames(3)
	_check(not camp._tossed_toy_node.visible and not camp._tossed_toy_node.is_active(),
		"Amber Toy faded out & hid immediately upon entering [3] COOK STEW")

	# Advance into active Stirring state and capture 52a
	camp.start_stew_stirring()
	await _wait_frames(3)
	camp._stir_cursor = 0.52
	camp.tap_stew_stir(true)
	await _wait_frames(5)
	_check(not camp._tossed_toy_node.visible,
		"Amber Toy remains completely cleared during stirring mini-game")

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_52A)
	print("[CAPTURED] %s (%dx%d)" % [OUT_52A, img.get_width(), img.get_height()])

	print("=== 52A SUMMARY: %d FAILS ===" % _fails.size())
	get_tree().quit(0 if _fails.is_empty() else 1)
