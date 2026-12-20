extends Node

## Verification & Visual Capture for TitleScreen Overhaul + Audio Routing Audit (36a):
##   - Runs BootValidator (0 errors, validates default_bus_layout.tres + data/audio_cues.json)
##   - Verifies AudioServer buses (Master, BGM, SFX, Ambient, Cries) respond to TrainerSettings
##   - Verifies AudioManager.play_bgm() no-restart, rapid transition zero-overlap & ambient cleanup
##   - Verifies 0.06s debounce on rapid UI hover/cursor SFX
##   - Captures 36a_title_screen_overhaul.png (full-bleed dusk panorama, embers, volcano glow,
##     centered floating AMBER EPOCH crest, and single carved-basalt riveted menu panel)

const OUT_36A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/36a_title_screen_overhaul.png"
const TMP_NO_SAVE := "user://qa_36a_no_save.json"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_verify_and_capture")


func _run_verify_and_capture() -> void:
	# 1. BootValidator check
	var boot_res := BootValidator.run_validation(false)
	var boot_errs := int(boot_res.get("error_count", -1))
	print("[36A] BootValidator errors=", boot_errs)

	# 2. Verify dedicated buses + TrainerSettings slider wiring
	var buses_ok := true
	for b in ["Master", "BGM", "SFX", "Ambient", "Cries", "SFX_UI", "SFX_WORLD", "SFX_BATTLE", "SFX_AMBIENT", "SFX_CRY"]:
		if AudioServer.get_bus_index(b) < 0:
			buses_ok = false
			print("[36A] MISSING BUS: ", b)
	var prev_bgm := TrainerSettings.bgm_volume
	TrainerSettings.set_bgm_volume(0.5, false)
	var bgm_db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("BGM"))
	var slider_ok := absf(bgm_db - linear_to_db(0.5)) < 0.25
	TrainerSettings.set_bgm_volume(prev_bgm, false)
	print("[36A] Buses OK=", buses_ok, " BGM slider test db=", snappedf(bgm_db, 0.01), " slider_ok=", slider_ok)

	# 3. Verify Scene-Locked BGM (no restart, rapid switch zero dual-overlap, ambient stop)
	AudioManager.play_bgm("bgm_campfire", 0.0)
	AudioManager.play_ambient_loop("amb_fire_crackle", 0.0, -12.0)
	var camp_amb_was_on := AudioManager.is_ambient_loop_playing()
	for tid in ["battle_wild", "bgm_underground", "route_1", "valencius_lab", "title_theme"]:
		AudioManager.play_bgm(tid, 0.0)
	var deck_cnt := AudioManager.get_playing_bgm_deck_count()
	var amb_cleared := not AudioManager.is_ambient_loop_playing()
	var active_before := AudioManager.get_active_bgm_deck()
	AudioManager.play_bgm("title_theme", 0.6) # Same cue -> must NOT restart or swap decks
	var no_restart_ok := (AudioManager.get_active_bgm_deck() == active_before and AudioManager.current_track_id == "title_theme")
	print(
		"[36A] BGM audit: camp_amb_on=", camp_amb_was_on,
		" amb_cleared_on_title=", amb_cleared,
		" playing_decks=", deck_cnt,
		" no_restart_ok=", no_restart_ok
	)

	# 4. Verify 0.06s UI hover/scroll debounce
	await get_tree().create_timer(0.08).timeout
	var p1 := AudioManager.play_ui_sfx("cursor")
	var p2 := AudioManager.play_ui_sfx("cursor") # Immediate duplicate within < 60ms -> debounced (null)
	var debounce_ok := (p1 != null and p2 == null)
	print("[36A] UI 0.06s debounce ok=", debounce_ok, " first=", p1 != null, " second_blocked=", p2 == null)

	# 5. Mount TitleScreen with NO save file so CONTINUE is visibly auto-disabled & NEW GAME is focused
	if FileAccess.file_exists(TMP_NO_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_NO_SAVE))
	var ts_ps := load("res://ui/title_screen.tscn") as PackedScene
	var ts := ts_ps.instantiate() as TitleScreen
	ts.save_file_path = TMP_NO_SAVE
	ts.perform_scene_change = false
	ts.allow_process_quit = false
	ts.start_in_main_menu = true
	add_child(ts)
	await _wait_frames(10)
	await get_tree().create_timer(0.28).timeout
	await _wait_frames(4)

	var btns := ts.get_primary_menu_buttons()
	var labels: PackedStringArray = PackedStringArray()
	for b in btns:
		labels.append(b.text)
	print(
		"[36A] TitleScreen buttons=", labels,
		" continue_disabled=", ts._continue_btn.disabled,
		" menu_card_rect=", Rect2(ts._menu_card.position, ts._menu_card.size),
		" logo_pos=", ts._logo_anchor.position,
		" ember_gpu=", is_instance_valid(ts._ember_gpu) and ts._ember_gpu.emitting
	)

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_36A)
	print("[36A] Saved ", OUT_36A, " size=", img.get_size())

	var all_ok := (
		boot_errs == 0
		and buses_ok
		and slider_ok
		and deck_cnt <= 1
		and amb_cleared
		and no_restart_ok
		and debounce_ok
		and ts._continue_btn.disabled
		and btns.size() == 4
		and is_instance_valid(ts._ember_gpu)
	)
	print("[36A] ALL ASSERTIONS OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
