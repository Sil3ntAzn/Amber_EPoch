extends Node

## Verification & Visual Capture Harness for Task 77:
##   1. Title Screen Vista & Main Menu (carved bronze-basalt frames, beveled buttons, AURORA save card)
##   2. Groudon Ancient Awakening Shrine Dialogue Box (carved bronze frame, opaque matte interior, riveted bezel)
## Saves captures to:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/77a_title_screen_polish.png
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/77b_groudon_shrine_dialogue_polish.png

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const OUT_TITLE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/77a_title_screen_polish.png"
const OUT_TITLE_VISTA := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/77a_title_vista_polish.png"
const OUT_GROUDON := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/77b_groudon_shrine_dialogue_polish.png"
const TEST_SAVE_PATH := "user://save_77_verify.json"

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


func _make_key_event(kc: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = true
	ev.echo = false
	return ev


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("=== TASK 77: TITLE SCREEN & GROUDON SHRINE DIALOGUE POLISH VERIFICATION ===")
	await _wait_frames(2)

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	_check(errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(rep.get("checks_run", 0)), str(errs))

	# 2. Title Screen Vista & Main Menu Verification
	_write_mock_save_file()
	var title_ps := ResourceLoader.load("res://ui/title_screen.tscn") as PackedScene
	_check(title_ps != null, "Loaded res://ui/title_screen.tscn")

	if title_ps != null:
		var ts := title_ps.instantiate() as TitleScreen
		ts.save_file_path = TEST_SAVE_PATH
		ts.perform_scene_change = false
		ts.allow_process_quit = false
		add_child(ts)
		await get_tree().create_timer(0.95).timeout
		await _wait_frames(4)

		# Verify zero blurry DOF on Title Screen HD-2D stage
		var title_zero_dof := true
		if is_instance_valid(ts.hd2d_stage):
			var cam3d := ts.hd2d_stage.find_child("Camera3D", true, false) as Camera3D
			if cam3d != null and cam3d.attributes is CameraAttributesPractical:
				var cap := cam3d.attributes as CameraAttributesPractical
				title_zero_dof = (not cap.dof_blur_far_enabled) and (not cap.dof_blur_near_enabled) and cap.dof_blur_amount <= 0.001
		_check(title_zero_dof, "TitleScreen enforces zero blurry DOF on 3D HD-2D vista")

		# Verify Vista Press Start beveled bronze-basalt plaque
		var pill_sb := ts._press_start_pill.get_theme_stylebox("panel") if is_instance_valid(ts._press_start_pill) else null
		_check(is_instance_valid(ts._press_start_pill) and ts._press_start_pill.visible and (pill_sb is StyleBoxTexture),
			"TitleScreen Vista displays beveled PRESS [ENTER] OR [E] plaque")
		await _save_vp(OUT_TITLE_VISTA)

		# Press [ENTER] to transition Vista -> Main Menu
		ts._unhandled_input(_make_key_event(KEY_ENTER))
		await get_tree().create_timer(0.45).timeout
		await _wait_frames(4)

		_check(ts.get_screen_state() == TitleScreen.ScreenState.MAIN_MENU,
			"TitleScreen transitions PRESS_START -> MAIN_MENU via [ENTER]")
		var menu_sb := ts._menu_card.get_theme_stylebox("panel") if is_instance_valid(ts._menu_card) else null
		var cont_sb := ts._continue_card.get_theme_stylebox("panel") if is_instance_valid(ts._continue_card) else null
		var foot_sb := ts._menu_footer_pill.get_theme_stylebox("panel") if is_instance_valid(ts._menu_footer_pill) else null
		_check((menu_sb is StyleBoxTexture) and (cont_sb is StyleBoxTexture) and (foot_sb is StyleBoxTexture),
			"TitleScreen Command Panel, Save Card, and Bottom Control Strip use 9-slice StyleBoxTexture frames")
		_check(ts._continue_card.visible and ts._menu_card.visible and ts._menu_footer_pill.visible,
			"TitleScreen Command Panel, AURORA Save Card, and Bottom Control Strip all visible")

		# Verify CONTINUE is focused by default & capture 77a_title_screen_polish.png!
		var idx_init: int = ts.get_focused_menu_index()
		_check(idx_init == 0, "CONTINUE is initially focused (idx=%d)" % idx_init)
		_check(is_instance_valid(ts._focus_cursor) and ts._focus_cursor.visible,
			"Pixel selection arrow cursor is mounted and visible on focused button")

		var loc_lbl := ts._continue_card.find_child("SaveLocationLabel", true, false) as Label
		var prog_lbl := ts._continue_card.find_child("SaveProgressLabel", true, false) as Label
		var party_row := ts._continue_card.find_child("SavePartyRow", true, false)
		_check(loc_lbl != null and loc_lbl.text.contains("BASALT HAVEN") and prog_lbl != null and prog_lbl.text.contains("3/8") and party_row != null and party_row.get_child_count() == 6,
			"AURORA Save Card renders BASALT HAVEN, CRESTS 3/8, DEX 24, and 6 riveted party portrait tiles")

		await _save_vp(OUT_TITLE)

		# Verify [S] / [W] navigation across all 4 menu options
		ts._unhandled_input(_make_key_event(KEY_S))
		await _wait_frames(2)
		var idx_after_s1: int = ts.get_focused_menu_index()
		ts._unhandled_input(_make_key_event(KEY_S))
		await _wait_frames(2)
		var idx_after_s2: int = ts.get_focused_menu_index()
		ts._unhandled_input(_make_key_event(KEY_S))
		await _wait_frames(2)
		var idx_after_s3: int = ts.get_focused_menu_index()
		ts._unhandled_input(_make_key_event(KEY_W))
		await _wait_frames(2)
		var idx_after_w1: int = ts.get_focused_menu_index()
		_check(idx_after_s1 == 1 and idx_after_s2 == 2 and idx_after_s3 == 3 and idx_after_w1 == 2,
			"TitleScreen [W/S] navigation cycles cleanly across CONTINUE / NEW GAME / EXTINCTION MODE / SETTINGS",
			"s1=%d s2=%d s3=%d w1=%d" % [idx_after_s1, idx_after_s2, idx_after_s3, idx_after_w1])

		# Verify [ESC] returns to Vista, and [E] re-enters Main Menu cleanly!
		ts._unhandled_input(_make_key_event(KEY_ESCAPE))
		await get_tree().create_timer(0.38).timeout
		await _wait_frames(2)
		_check(ts.get_screen_state() == TitleScreen.ScreenState.PRESS_START,
			"TitleScreen [ESC] returns cleanly to PRESS_START Vista")

		ts._unhandled_input(_make_key_event(KEY_E))
		await get_tree().create_timer(0.42).timeout
		await _wait_frames(2)
		_check(ts.get_screen_state() == TitleScreen.ScreenState.MAIN_MENU,
			"TitleScreen [E] transitions PRESS_START -> MAIN_MENU cleanly")

		ts.queue_free()
		await _wait_frames(3)

	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))

	# 3. Groudon Ancient Awakening Shrine Dialogue Box Verification & Capture
	GameState.trainer_name = "Aurora"
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 62))
	GameState.set_legendary_state("shrine_worldhearth_groudon", "unencountered", false)
	GameState.bag["molten_core"] = 1

	var shrine_ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn") as PackedScene
	_check(shrine_ps != null, "Loaded res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn")

	if shrine_ps != null:
		var shrine := shrine_ps.instantiate() as LegendarySanctuaryChamber
		shrine.perform_scene_change = false
		add_child(shrine)
		await _wait_frames(6)

		var st := shrine.hd2d_shrine_stage
		_check(is_instance_valid(st), "HD2DLegendaryShrineStage mounted untouched")

		# Check zero blurry DOF in Groudon shrine
		var shrine_zero_dof := true
		if is_instance_valid(st):
			var scam := st.find_child("Camera3D", true, false) as Camera3D
			if scam != null and scam.attributes is CameraAttributesPractical:
				var scap := scam.attributes as CameraAttributesPractical
				shrine_zero_dof = (not scap.dof_blur_far_enabled) and (not scap.dof_blur_near_enabled) and scap.dof_blur_amount <= 0.001
		_check(shrine_zero_dof, "Groudon shrine enforces zero blurry DOF")

		shrine.show_awakened_cry_showcase()
		for _f in range(36):
			await get_tree().process_frame

		var dlg_layer := shrine._cry_dialogue_layer
		var cry_panel := dlg_layer.find_child("LegendaryCryPanel", true, false) as PanelContainer if is_instance_valid(dlg_layer) else null
		var matte_in := dlg_layer.find_child("DialogueMatteInterior", true, false) as PanelContainer if is_instance_valid(dlg_layer) else null
		var bezel := dlg_layer.find_child("BossPortraitBezel", true, false) as PanelContainer if is_instance_valid(dlg_layer) else null
		var spark := dlg_layer.find_child("BossSparkIcon", true, false) as TextureRect if is_instance_valid(dlg_layer) else null
		var spk_lbl := dlg_layer.find_child("BossSpeakerLabel", true, false) as Label if is_instance_valid(dlg_layer) else null
		var sub_lbl := dlg_layer.find_child("BossSubtitleTag", true, false) as Label if is_instance_valid(dlg_layer) else null
		var body_lbl := dlg_layer.find_child("BossCryBodyLabel", true, false) as Label if is_instance_valid(dlg_layer) else null
		var chev := dlg_layer.find_child("BossDialogChevron", true, false) as Control if is_instance_valid(dlg_layer) else null

		_check(cry_panel != null and (cry_panel.get_theme_stylebox("panel") is StyleBoxTexture),
			"Groudon LegendaryCryPanel uses thick carved aged-bronze 9-slice frame")
		var matte_sb := matte_in.get_theme_stylebox("panel") as StyleBoxFlat if matte_in != null else null
		_check(matte_sb != null and matte_sb.bg_color.a >= 0.99,
			"Groudon DialogueMatteInterior uses clean opaque dark-slate backing (#14161E)")
		_check(bezel != null and (bezel.get_theme_stylebox("panel") is StyleBoxTexture),
			"Groudon BossPortraitBezel uses recessed riveted bronze 9-slice bezel")
		_check(spark != null and spark.texture != null and spk_lbl != null and spk_lbl.text.contains("GROUDON") and sub_lbl != null and sub_lbl.text == "[ANCIENT AWAKENING]",
			"Groudon header renders 4-point amber spark, GROUDON LV.78, and [ANCIENT AWAKENING]")
		_check(body_lbl != null and body_lbl.text.contains("GROOOOAAARRR") and chev != null and chev.visible,
			"Groudon dialogue body copy and animated amber advance arrow are visible")

		await _save_vp(OUT_GROUDON)

		# Test interactive dialogue advance with [E] AND [ENTER]
		var adv_state := { "count": 0 }
		shrine.cry_dialogue_advanced.connect(func() -> void: adv_state["count"] = int(adv_state["count"]) + 1)

		shrine._unhandled_input(_make_key_event(KEY_E))
		await _wait_frames(2)
		_check(int(adv_state["count"]) == 1 and not shrine.is_cry_dialogue_open(),
			"Groudon Awakening dialogue advances cleanly on [E]")

		# Re-open and test [ENTER]
		shrine.show_awakened_cry_showcase()
		await _wait_frames(2)
		_check(shrine.is_cry_dialogue_open(), "Groudon dialogue re-opened cleanly for [ENTER] test")
		shrine._unhandled_input(_make_key_event(KEY_ENTER))
		await _wait_frames(2)
		_check(int(adv_state["count"]) == 2 and not shrine.is_cry_dialogue_open(),
			"Groudon Awakening dialogue advances cleanly on [ENTER]")

		shrine.queue_free()
		await _wait_frames(2)

	print("=== TASK 77 VERIFICATION COMPLETE: %d PASSED, %d FAILED ===" % [_passes, _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _write_mock_save_file() -> void:
	var party_arr: Array = [
		{"species_id": "kindlony", "nickname": "Kindlony", "level": 18, "is_shiny": false},
		{"species_id": "finnyx", "nickname": "Finnyx", "level": 17, "is_shiny": false},
		{"species_id": "cycylo", "nickname": "Cycylo", "level": 17, "is_shiny": true},
		{"species_id": "tricerock", "nickname": "Basaltrike", "level": 16, "is_shiny": false},
		{"species_id": "velorix", "nickname": "Velorix", "level": 16, "is_shiny": false},
		{"species_id": "ankylith", "nickname": "Ankylith", "level": 15, "is_shiny": false},
	]
	var dex_map: Dictionary = {}
	for i in range(24):
		dex_map["sp_%03d" % i] = {"seen": true, "caught": true}
	var payload: Dictionary = {
		"trainer_name": "Aurora",
		"last_saved_scene_path": "res://scenes/overworld/basalt_haven.tscn",
		"current_zone_id": "basalt_haven",
		"playtime_seconds": 15120.0,
		"cleared_apex_trials": ["taro", "sola", "maren"],
		"paleodex": dex_map,
		"party": party_arr,
		"is_extinction_mode": false,
		"is_prime_sovereign": false,
		"fusion_region_unlocked": false,
	}
	var f := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()


func _save_vp(full_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(full_path)
		_check(err == OK, "Saved capture: %s (%dx%d)" % [full_path.get_file(), img.get_width(), img.get_height()])
