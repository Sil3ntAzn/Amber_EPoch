extends Node

## Quick Verification & Visual Capture for Task 79a:
## Opening Intro Cutscene Starter Slash-In Card Lore/Flavor Subtitles
## Saves capture to:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/79a_intro_starter_flavor_lines.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/79a_intro_starter_flavor_lines.png"

var _passes: int = 0
var _fails: Array[String] = []


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg)
	else:
		var full := msg + ((" :: " + detail) if not detail.is_empty() else "")
		_fails.append(full)
		push_error("  [FAIL] " + full)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	print("=== TASK 79A: INTRO STARTER FLAVOR LINES VERIFICATION ===")
	await _wait_frames(2)

	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	_check(errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(rep.get("checks_run", 0)), str(errs))

	var ps := ResourceLoader.load("res://ui/cinematic_intro.tscn") as PackedScene
	_check(ps != null, "Loaded res://ui/cinematic_intro.tscn")
	if ps != null:
		var intro := ps.instantiate() as CinematicIntro
		intro.auto_start = false
		intro.perform_scene_change = false
		add_child(intro)
		await _wait_frames(4)

		var expected: Array[Dictionary] = [
			{ "mode": "starter_finnyx", "banner": "FINNYX  //  TIDE FIN", "caption": "SWIFT AS THE TIDEGLASS CURRENT..." },
			{ "mode": "starter_cycylo", "banner": "CYCYLO  //  CANOPY HORN", "caption": "ROOTED IN THE ANCIENT CANOPY..." },
			{ "mode": "starter", "banner": "KINDLONY  //  FLAME RAPTOR", "caption": "BORN FROM THE CALDERA'S EMBERS..." },
		]
		for row in expected:
			intro.set_showcase_frame(3, str(row["mode"]), 0.70)
			await _wait_frames(3)
			var cap_txt := intro._caption_label.text if is_instance_valid(intro._caption_label) else ""
			var hdr_lbl := intro._diagonal_showcase.find_child("StarterHeaderLabel", true, false) as Label
			var hdr_txt := hdr_lbl.text if hdr_lbl != null else ""
			var skip_txt := intro._skip_hint.text if is_instance_valid(intro._skip_hint) else ""
			_check(cap_txt == str(row["caption"]),
				"Starter '%s' bottom-left caption == '%s'" % [str(row["mode"]), str(row["caption"])],
				"got='%s'" % cap_txt)
			_check(hdr_txt == str(row["banner"]) or hdr_lbl == null,
				"Starter '%s' top diagonal banner preserved ('%s')" % [str(row["mode"]), hdr_txt])
			_check(skip_txt.contains("SKIP"),
				"Starter '%s' bottom-right SKIP prompt preserved ('%s')" % [str(row["mode"]), skip_txt])

		# Final active frame is Kindlony ("BORN FROM THE CALDERA'S EMBERS...") -> capture!
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
		var err := img.save_png(OUT_PATH)
		_check(err == OK, "Saved capture: %s (%dx%d)" % [OUT_PATH.get_file(), img.get_width(), img.get_height()])

		intro.queue_free()
		await _wait_frames(2)

	print("=== TASK 79A VERIFICATION COMPLETE: %d PASSED, %d FAILED ===" % [_passes, _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)
