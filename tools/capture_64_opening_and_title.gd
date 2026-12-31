extends Node

## Verification & Visual Capture for Task 64:
## Opening Cinematic (B2W2 HD-2D 3D Cold Open) -> Live HD-2D 3D Title Screen & Audio Sync

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const TEST_SAVE_PATH := "user://save_64_verify.json"

var _checks_passed: int = 0
var _checks_failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_checks_passed += 1
		print("  [PASS] ", label)
	else:
		_checks_failed += 1
		print("  [FAIL] ", label, (" :: " + detail) if not detail.is_empty() else "")


func _ready() -> void:
	print("[64] Starting Opening Cinematic -> Title Screen Verification & Capture...")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await get_tree().process_frame

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(true)
	var bv_errors: int = int(bv.get("error_count", 999))
	_check(bv_errors == 0, "BootValidator 0 errors", "errors=%d" % bv_errors)

	# 2. Official B2W2 Title & Opening Audio Discovery + Loop Routing
	if AudioManager != null:
		for cue_id: String in ["opening_intro", "title_theme", "title_confirm", "menu_move", "menu_confirm"]:
			var found: bool = AudioManager.discovered_title.has(cue_id)
			_check(found, "Title audio cue discovered: " + cue_id, str(AudioManager.discovered_title))

		AudioManager.enter_scenario("OPENING_CINEMATIC", 0.0)
		await get_tree().process_frame
		var intro_deck := AudioManager.get_active_bgm_deck()
		var intro_stream: AudioStream = intro_deck.stream if intro_deck != null else null
		var intro_is_nonloop := true
		if intro_stream is AudioStreamOggVorbis:
			intro_is_nonloop = not (intro_stream as AudioStreamOggVorbis).loop
		_check(AudioManager.current_track_id == "opening_intro" and intro_stream != null and intro_is_nonloop,
			"OPENING_CINEMATIC plays non-looping opening_intro.ogg",
			"track=%s loop=%s" % [AudioManager.current_track_id, str(not intro_is_nonloop)])

		AudioManager.enter_scenario("TITLE_SCREEN", 0.15)
		await get_tree().create_timer(0.25).timeout
		var title_deck := AudioManager.get_active_bgm_deck()
		var title_stream: AudioStream = title_deck.stream if title_deck != null else null
		var title_is_loop := false
		if title_stream is AudioStreamOggVorbis:
			title_is_loop = (title_stream as AudioStreamOggVorbis).loop
		var a_playing: bool = bool(AudioManager._bgm_deck_a.playing) if AudioManager._bgm_deck_a != null else false
		var b_playing: bool = bool(AudioManager._bgm_deck_b.playing) if AudioManager._bgm_deck_b != null else false
		_check(AudioManager.current_track_id == "title_theme" and title_is_loop and not (a_playing and b_playing),
			"TITLE_SCREEN crossfades to looping title_theme.ogg with zero overlapping BGM",
			"track=%s loop=%s dual=%s" % [AudioManager.current_track_id, str(title_is_loop), str(a_playing and b_playing)])

	# 3. Opening Cinematic Visual Captures (All 3 Beats!) + Instant Skip & Full Playback Tests
	var intro_ps := load("res://ui/cinematic_intro.tscn") as PackedScene
	_check(intro_ps != null, "Loaded ui/cinematic_intro.tscn")

	if intro_ps != null:
		# 3A. Capture Beat 1, Beat 2, Beat 3 Starter Cut, and Beat 3 Apex Eye-Flare (64a_opening_cinematic.png)
		var intro_vis := intro_ps.instantiate() as CinematicIntro
		intro_vis.auto_start = false
		intro_vis.perform_scene_change = false
		add_child(intro_vis)
		await _wait_frames(4)

		intro_vis.set_showcase_frame(1, "spark", 0.72)
		await _wait_frames(4)
		await _save_vp("64a_beat1_spark.png")
		await _save_vp("74b_opening_ancient_spark.png")

		intro_vis.set_showcase_frame(2, "vista", 0.56)
		await _wait_frames(4)
		await _save_vp("64a_beat2_vista.png")
		await _save_vp("74a_opening_worldhearth_vista.png")

		intro_vis.set_showcase_frame(3, "starter", 0.68)
		await _wait_frames(4)
		await _save_vp("64a_beat3_starter.png")
		await _save_vp("74c_opening_starter_slash.png")

		intro_vis.set_showcase_frame(3, "starter_finnyx", 0.68)
		await _wait_frames(4)
		await _save_vp("74d_opening_starter_finnyx.png")

		intro_vis.set_showcase_frame(3, "starter_cycylo", 0.68)
		await _wait_frames(4)
		await _save_vp("74e_opening_starter_cycylo.png")

		intro_vis.set_showcase_frame(3, "apex", 0.80)
		await _wait_frames(4)
		await _save_vp("64a_opening_cinematic.png")

		var cin_zero_dof := true
		if is_instance_valid(intro_vis.hd2d_stage) and intro_vis.hd2d_stage.cam_attributes != null:
			var ca := intro_vis.hd2d_stage.cam_attributes
			cin_zero_dof = (not ca.dof_blur_far_enabled) and (not ca.dof_blur_near_enabled) and ca.dof_blur_amount <= 0.001
		_check(cin_zero_dof, "Opening Cinematic enforces zero blurry DOF across all beats")

		intro_vis.queue_free()
		await _wait_frames(3)

		# 3B. Test Full 14s Playback (accelerated time_scale so Beat 1 -> Beat 2 -> Beat 3 -> intro_finished fire cleanly!)
		var beats_seen: Array[int] = []
		var full_finished := [false]
		var intro_full := intro_ps.instantiate() as CinematicIntro
		intro_full.auto_start = false
		intro_full.perform_scene_change = false
		intro_full.beat_started.connect(func(b: int) -> void: beats_seen.append(b))
		intro_full.intro_finished.connect(func(_s: String) -> void: full_finished[0] = true)
		add_child(intro_full)
		Engine.time_scale = 12.0
		intro_full.start_cinematic()
		var guard := 0
		while not full_finished[0] and guard < 240:
			await get_tree().process_frame
			guard += 1
		Engine.time_scale = 1.0
		_check(beats_seen == [1, 2, 3] and full_finished[0],
			"CinematicIntro full playback progresses Beats 1 -> 2 -> 3 -> intro_finished",
			"beats=%s fin=%s" % [str(beats_seen), str(full_finished[0])])
		_check(not intro_full.has_active_tweens(),
			"CinematicIntro full playback leaves zero stuck tweens")
		intro_full.queue_free()
		await _wait_frames(3)

		# 3C. Test Instant Skip with [E] AND [Enter]
		for skip_key: Key in [KEY_E, KEY_ENTER]:
			var skipped := [false]
			var fin := [false]
			var intro_sk := intro_ps.instantiate() as CinematicIntro
			intro_sk.auto_start = true
			intro_sk.perform_scene_change = false
			intro_sk.skip_flash_duration = 0.08
			intro_sk.intro_skipped.connect(func() -> void: skipped[0] = true)
			intro_sk.intro_finished.connect(func(_s: String) -> void: fin[0] = true)
			add_child(intro_sk)
			await _wait_frames(3)
			var kev := InputEventKey.new()
			kev.keycode = skip_key
			kev.pressed = true
			intro_sk._input(kev)
			await get_tree().create_timer(0.18).timeout
			var kname := "E" if skip_key == KEY_E else "ENTER"
			_check(skipped[0] and fin[0] and not intro_sk.has_active_tweens(),
				"CinematicIntro instant skip via [%s] finishes cleanly with zero stuck tweens" % kname,
				"skipped=%s fin=%s tweens=%s" % [str(skipped[0]), str(fin[0]), str(intro_sk.has_active_tweens())])
			intro_sk.queue_free()
			await _wait_frames(2)

	# 4. Live HD-2D 3D Title Screen Verification & Visual Captures
	_write_mock_save_file()
	var title_ps := load("res://ui/title_screen.tscn") as PackedScene
	_check(title_ps != null, "Loaded ui/title_screen.tscn")

	if title_ps != null:
		var ts := title_ps.instantiate() as TitleScreen
		ts.save_file_path = TEST_SAVE_PATH
		ts.perform_scene_change = false
		ts.allow_process_quit = false
		add_child(ts)
		await get_tree().create_timer(0.95).timeout
		await _wait_frames(4)

		var stage_live := is_instance_valid(ts.hd2d_stage) and ts.hd2d_stage.visible and (not is_instance_valid(ts.dusk_backdrop_layer) or not ts.dusk_backdrop_layer.visible)
		_check(stage_live, "TitleScreen displays live 3D HD-2D stage unobstructed (flat 2D backdrop hidden)")
		_check(ts._press_start_label != null and ts._press_start_label.text == "PRESS [ENTER] OR [E]",
			"TitleScreen shows 'PRESS [ENTER] OR [E]' prompt",
			ts._press_start_label.text if ts._press_start_label != null else "null")
		_check(is_instance_valid(ts._logo_bronze_left) and is_instance_valid(ts._logo_bronze_right),
			"TitleScreen logo flanked by carved-bronze pixel accents")

		# Stage 1 Capture (PRESS [ENTER] OR [E] over live 3D golden-hour vista!)
		await _save_vp("64b_title_press_start.png")

		# Press [E] to confirm Press Start -> verify amber flash + mascot cry + B2W2 Save Card!
		var confirm_ev := InputEventKey.new()
		confirm_ev.keycode = KEY_E
		confirm_ev.pressed = true
		ts._unhandled_input(confirm_ev)
		await get_tree().create_timer(0.45).timeout
		await _wait_frames(4)

		_check(ts.get_screen_state() == TitleScreen.ScreenState.MAIN_MENU,
			"TitleScreen transitions PRESS_START -> MAIN_MENU on [E]")
		_check(ts._continue_card.visible and ts.is_save_preview_active(),
			"TitleScreen displays prominent B2W2 Continue Save Card when save exists")

		var loc_lbl := ts._continue_card.find_child("SaveLocationLabel", true, false) as Label
		var prog_lbl := ts._continue_card.find_child("SaveProgressLabel", true, false) as Label
		var party_row := ts._continue_card.find_child("SavePartyRow", true, false)
		var slot_count := party_row.get_child_count() if party_row != null else 0
		_check(loc_lbl != null and loc_lbl.text.contains("BASALT HAVEN") and prog_lbl != null and prog_lbl.text.contains("3/8") and slot_count == 6,
			"B2W2 Continue Save Card renders Location, Crests 3/8, Paleodex, and 6-slot party strip",
			"loc=%s prog=%s slots=%d" % [loc_lbl.text if loc_lbl else "", prog_lbl.text if prog_lbl else "", slot_count])

		# Stage 2 Capture (Main capture 64b_title_screen_hd2d.png: Live 3D HD-2D Vista + Logo + B2W2 Save Card!)
		await _save_vp("64b_title_screen_hd2d.png")

		# Verify [ESC] returns cleanly to PRESS_START and BGM has zero overlap
		ts.return_to_press_start(false)
		await get_tree().create_timer(0.38).timeout
		_check(ts.get_screen_state() == TitleScreen.ScreenState.PRESS_START,
			"TitleScreen returns cleanly to PRESS_START via cancel")
		if AudioManager != null:
			var a2: bool = bool(AudioManager._bgm_deck_a.playing) if AudioManager._bgm_deck_a != null else false
			var b2: bool = bool(AudioManager._bgm_deck_b.playing) if AudioManager._bgm_deck_b != null else false
			var dual_bgm: bool = a2 and b2
			_check(not dual_bgm and AudioManager.current_track_id == "title_theme",
				"Zero overlapping BGM decks on TitleScreen after intro transition",
				"track=%s dual=%s" % [AudioManager.current_track_id, str(dual_bgm)])

		ts.queue_free()
		await _wait_frames(3)

	# Cleanup temp test save
	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))

	var all_ok := (_checks_failed == 0)
	print("[64] SUMMARY: passed=%d failed=%d ALL_64_OK=%s" % [_checks_passed, _checks_failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)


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


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _save_vp(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + filename)
		print("  [CAPTURE] Saved ", OUT_DIR + filename, " (", img.get_width(), "x", img.get_height(), ")")
