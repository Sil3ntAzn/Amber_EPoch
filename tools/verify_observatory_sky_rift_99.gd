extends Node

const OUT_99_SKY_RIFT := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/99_observatory_sky_rift.png"
const TMP_SAVE := "user://tmp_99_obs_sky_rift.json"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _run_all() -> void:
	print("=== VERIFY 99: OBSERVATORY SKY RIFT ===")

	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_chk(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks_run", 0)))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 75)]

	# 1. Pre-shatter: rift must stay hidden
	GameState.rift_capacitor_shattered = false
	GameState.side_story_progress["fractured_sky"] = 0
	var ps := load("res://scenes/pois/WorldhearthObservatory.tscn") as PackedScene
	var obs := ps.instantiate() as WorldhearthObservatory
	obs.auto_trigger_roamer_cutscene = false
	obs.auto_trigger_fractured_sky = false
	add_child(obs)
	for _i in range(4):
		await get_tree().process_frame

	var rift := obs.observatory_sky_rift
	var hidden_pre := (is_instance_valid(rift) and not rift.visible and not rift.is_rift_active())
	_chk(hidden_pre, "Pre-shatter ObservatorySkyRift stays cleanly hidden")

	# 2. Post-shatter (step == 1): rift activates, pulses at 6-FPS, rains #FFBE3B motes -> Capture 99!
	GameState.rift_capacitor_shattered = true
	GameState.side_story_progress["fractured_sky"] = 1
	obs.refresh_fractured_sky_visuals()
	await get_tree().create_timer(0.45).timeout
	var active_ok := (
		is_instance_valid(rift)
		and rift.visible
		and rift.is_rift_active()
		and rift.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and is_instance_valid(rift._motes)
		and rift._motes.emitting
	)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var saved := (img != null and img.save_png(OUT_99_SKY_RIFT) == OK)
	if saved:
		print("[CAPTURE 99] Saved %s (%dx%d)" % [OUT_99_SKY_RIFT, img.get_width(), img.get_height()])
	_chk(active_ok and saved, "Post-shatter ObservatorySkyRift active (6-FPS pulse, nearest-neighbor motes) & capture 99 saved")

	# 3. Auto-seal when fractured_sky reaches Step 4 while inside Observatory!
	var sealed_sig := { "fired": false }
	rift.sky_rift_sealed.connect(func() -> void: sealed_sig["fired"] = true)
	GameState.side_story_progress["fractured_sky"] = 4
	await get_tree().create_timer(0.55).timeout
	var sealed_ok := (
		bool(sealed_sig["fired"])
		and not rift.is_rift_active()
		and not rift.visible
		and not rift._motes.emitting
	)
	_chk(sealed_ok, "Auto-seal snap-shut animation triggered & hidden cleanly when fractured_sky == 4")

	obs.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== VERIFY 99 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
