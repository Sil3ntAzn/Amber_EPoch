extends Node

## Automated GPU Screenshot Capture for Title Screen 100% Polish Pass:
##   1. _visual_check/01a_title_vista_final.png (Stage 1 Press-Any-Key Vista: 3 grounded starters,
##      grounded amber crystal clusters, high-contrast pixel prompt, softened logo glint)
##   2. _visual_check/01b_title_menu_final.png  (Stage 2 Main Menu: Aurora save w/ 6-slot Continue card,
##      location + emblems + dex, softened logo glint, amber gradient cursor, obsidian footer pill)

const TMP_SAVE_PATH: String = "user://capture_title_final_01ab.json"
const OUT_DIR: String = "res://_visual_check"


func _ready() -> void:
	call_deferred("_run_capture")


func _run_capture() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_cleanup_tmp_save()

	# --- SHOT 1: Stage 1 Press-Any-Key Vista (No Save -> Kindlony, Finnyx & Cycylo on grass ridge) ---
	var ts_packed := load("res://ui/title_screen.tscn") as PackedScene
	var ts := ts_packed.instantiate() as TitleScreen
	ts.save_file_path = TMP_SAVE_PATH
	ts.perform_scene_change = false
	ts.allow_process_quit = false
	GameState.title_entry_white_flash = false
	add_child(ts)

	# Let entry animation finish and particles/shadows settle cleanly
	await _wait_seconds(0.95)
	if is_instance_valid(ts._press_start_label):
		# Capture at peak crisp breathing contrast
		ts._press_start_label.modulate = Color(1.0, 0.985, 0.91, 1.0)
	await _wait_frames(3)
	await _save_shot("01a_title_vista_final.png")

	# --- SHOT 2: Stage 2 Main Menu (Realistic Aurora save at Basalt Haven with 4 creatures + 2 empty orb slots) ---
	var saved_tn := GameState.trainer_name
	var saved_pt := GameState.playtime_seconds
	var saved_tr := GameState.cleared_apex_trials.duplicate()
	var saved_party := GameState.party.duplicate(true)
	var saved_dex := GameState.paleodex.duplicate(true)
	var saved_sc := GameState.last_saved_scene_path

	GameState.trainer_name = "Aurora"
	GameState.playtime_seconds = 5100.0 # 01:25
	GameState.cleared_apex_trials = ["trial_triassic_forge", "trial_fernwood_canopy", "trial_amber_spire"]
	GameState.last_saved_scene_path = "res://scenes/overworld/basalt_haven.tscn"
	GameState.party = [
		GameState.create_creature("kindlony", 16),
		GameState.create_creature("finnyx", 14),
		GameState.create_creature("cycylo", 12),
		GameState.create_creature("eevee", 10),
	]
	GameState.paleodex.clear()
	for i in range(23):
		GameState.paleodex["dex_cap_%d" % i] = { "seen": true, "caught": true }
	GameState.save_game(TMP_SAVE_PATH)

	# Restore live GameState immediately
	GameState.trainer_name = saved_tn
	GameState.playtime_seconds = saved_pt
	GameState.cleared_apex_trials = saved_tr
	GameState.party = saved_party
	GameState.paleodex = saved_dex
	GameState.last_saved_scene_path = saved_sc

	ts.confirm_press_start(true)
	await _wait_seconds(0.45)
	if is_instance_valid(ts._continue_btn):
		ts._continue_btn.grab_focus()
	await _wait_frames(4)
	await _save_shot("01b_title_menu_final.png")

	ts.queue_free()
	_cleanup_tmp_save()
	await _wait_frames(2)
	get_tree().quit(0)


func _cleanup_tmp_save() -> void:
	for p: String in [TMP_SAVE_PATH, GameState.get_backup_save_path(TMP_SAVE_PATH)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := ProjectSettings.globalize_path(OUT_DIR.path_join(filename))
	var err := img.save_png(full_path)
	print("[CAPTURE_TITLE_FINAL] saved %s (%dx%d) err=%d" % [full_path, img.get_width(), img.get_height(), err])


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _wait_seconds(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
