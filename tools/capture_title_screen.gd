extends Node

## GPU Visual Verification Capture: Cinematic Two-Stage HD-2D Title Screen
## Saves:
##  1. _visual_check/00a_title_screen_vista.png (Stage 1: Golden-hour cliff vista + 3 starters + logo + PRESS ANY KEY)
##  2. _visual_check/00b_title_screen_menu.png  (Stage 2: Left-aligned Obsidian & Gold menu + Save Preview Pill + right diorama)

const OUT_VISTA := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/00a_title_screen_vista.png"
const OUT_MENU := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/00b_title_screen_menu.png"
const TMP_SAVE := "user://capture_title_screen_preview.json"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_captures")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	# Ensure a crisp 1280x720 screenshot
	var win := get_window()
	if win != null:
		win.size = Vector2i(1280, 720)
	await _wait_frames(4)

	# 1. STAGE 1 — Clean "Press Any Key" Vista (No save -> Kindlony, Finnyx & Cycylo on the sunset cliff!)
	for rm_p: String in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(rm_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(rm_p))
	GameState.title_entry_white_flash = false
	GameState.is_prime_sovereign = false

	var ts_ps := load("res://ui/title_screen.tscn") as PackedScene
	var ts1 := ts_ps.instantiate() as TitleScreen
	ts1.save_file_path = TMP_SAVE
	ts1.perform_scene_change = false
	ts1.allow_process_quit = false
	add_child(ts1)

	# Wait for entry tween + GPUParticles3D smoke/embers to settle into full golden beauty
	await get_tree().create_timer(1.15).timeout
	await _wait_frames(6)
	# Ensure "PRESS ANY KEY TO BEGIN" is caught near peak pulse brightness for clean visual review
	if is_instance_valid(ts1._press_start_label):
		ts1._press_start_label.modulate.a = 0.98
	await _wait_frames(2)

	var img1 := get_viewport().get_texture().get_image()
	img1.save_png(OUT_VISTA)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_VISTA, img1.get_width(), img1.get_height()])

	ts1.queue_free()
	await _wait_frames(4)

	# 2. STAGE 2 — Sleek Obsidian & Gold Menu Overlay with real Save Preview Pill & Lead Partner on Right 55%
	GameState.trainer_name = "Aurora"
	GameState.playtime_seconds = 5140.0
	GameState.party = [
		GameState.create_creature("kindlony", 14),
		GameState.create_creature("finnyx", 13),
		GameState.create_creature("microrapt", 11),
		GameState.create_creature("eevee", 12),
	]
	GameState.cleared_apex_trials = ["triassic_trial", "jurassic_trial", "obsidian_trial"]
	for sid: String in ["kindlony", "finnyx", "cycylo", "microrapt", "sapshell", "trilobug", "eevee", "pikachu", "growlithe", "psyduck", "nautilore", "rockruff"]:
		GameState.paleodex[sid] = {"seen": true, "caught": true}
	GameState.last_saved_scene_path = "res://scenes/overworld/basalt_haven.tscn"
	GameState.save_game(TMP_SAVE)

	var ts2 := ts_ps.instantiate() as TitleScreen
	ts2.save_file_path = TMP_SAVE
	ts2.perform_scene_change = false
	ts2.allow_process_quit = false
	add_child(ts2)
	await _wait_frames(8)

	# Transition cleanly from Stage 1 -> Stage 2 via real key trigger and wait for the 0.35s camera ease + menu slide
	var key_ev := InputEventKey.new()
	key_ev.keycode = KEY_SPACE
	key_ev.pressed = true
	ts2._unhandled_input(key_ev)
	await get_tree().create_timer(0.85).timeout
	await _wait_frames(6)

	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(OUT_MENU)
	print("[CAPTURE] Saved %s (%dx%d)" % [OUT_MENU, img2.get_width(), img2.get_height()])

	ts2.queue_free()
	for rm_p2: String in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(rm_p2):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(rm_p2))
	await _wait_frames(3)
	get_tree().quit(0)
