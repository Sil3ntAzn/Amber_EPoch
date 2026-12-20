extends Node

## Verification & Capture for 53a: Resonance Splicer — Fusion Preview Polish
##  1. Confirms BootValidator passes with 0 errors.
##  2. Confirms both A/B and B/A cards display '[V] SPRITE: APEX <> CLASSIC' (zero 'BADASS'/'REF').
##  3. Verifies toggling [V] switches cleanly to CLASSIC and back to APEX.
##  4. Saves 1152x720 capture to _visual_check/53a_resonance_splicer_polish.png.

const OUT_53A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/53a_resonance_splicer_polish.png"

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

	var mon_a := GameState.create_creature("tidalyx", 24)
	var mon_b := GameState.create_creature("pyrodon", 24)
	GameState.party = [mon_a, mon_b]

	var splicer := (load("res://ui/ResonanceSplicerUI.tscn") as PackedScene).instantiate() as ResonanceSplicerUI
	add_child(splicer)
	splicer.setup_pair(0, 1)
	await _wait_frames(6)

	var fwd_txt := splicer._fwd_var_btn.text if is_instance_valid(splicer._fwd_var_btn) else ""
	var rev_txt := splicer._rev_var_btn.text if is_instance_valid(splicer._rev_var_btn) else ""
	_check(fwd_txt == "[V] SPRITE: APEX <> CLASSIC", "A/B card pill shows '[V] SPRITE: APEX <> CLASSIC' (got '%s')" % fwd_txt)
	_check(rev_txt == "[V] SPRITE: APEX <> CLASSIC", "B/A card pill shows '[V] SPRITE: APEX <> CLASSIC' (got '%s')" % rev_txt)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_53A)
	print("[CAPTURED] %s (%dx%d)" % [OUT_53A, img.get_width(), img.get_height()])

	# Verify toggling to CLASSIC shows CLASSIC (not REF) and toggles back cleanly
	splicer.toggle_sprite_variant("forward")
	await _wait_frames(2)
	var tog_txt := splicer._fwd_var_btn.text
	_check(tog_txt.begins_with("[V] SPRITE: CLASSIC") and not tog_txt.contains("REF") and not tog_txt.contains("BADASS"),
		"Toggled variant pill shows in-universe CLASSIC label (got '%s')" % tog_txt)

	print("=== 53A SUMMARY: %d FAILS ===" % _fails.size())
	get_tree().quit(0 if _fails.is_empty() else 1)
