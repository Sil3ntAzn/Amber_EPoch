extends Node

## GPU Visual Verification Capture: TitleScreen Polish (42a)
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/42a_title_screen_polish.png (1152x720)
## Verifies:
##  1. BootValidator passes with 0 errors
##  2. Uniform pixel-font kerning across subtitle, buttons & bottom prompt bar
##  3. Translucent lowered menu panel (alpha ~0.88, y >= 124) letting volcano caldera reflection & shoreline breathe
##  4. Rising caldera pixel embers, cliffside amber crystal emissive pulse & active cursor horizontal bob + glow

const OUT_42A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/42a_title_screen_polish.png"
const TMP_NO_SAVE := "user://qa_42a_no_save.json"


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

	var boot_res := BootValidator.run_validation(false)
	var boot_errs := int(boot_res.get("error_count", -1))
	print("[CAPTURE 42A] BootValidator: %d errors (%d checks)" % [boot_errs, int(boot_res.get("checks_run", 0))])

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

	# Sample cursor x & crystal pulse alpha across time to verify real live animation
	var cur_x0 := ts._focus_cursor.position.x
	var cry_a0 := ts._crystal_glow_sprites[1].modulate.a if ts._crystal_glow_sprites.size() > 1 else 0.0
	await get_tree().create_timer(0.35).timeout
	await _wait_frames(4)
	var cur_x1 := ts._focus_cursor.position.x
	var cry_a1 := ts._crystal_glow_sprites[1].modulate.a if ts._crystal_glow_sprites.size() > 1 else 0.0

	var menu_sb := ts._menu_card.get_theme_stylebox("panel") as StyleBoxFlat
	var menu_alpha := menu_sb.bg_color.a if menu_sb != null else 1.0
	var menu_rect := Rect2(ts._menu_card.position, ts._menu_card.size)
	var caldera_ok := is_instance_valid(ts._caldera_ember_gpu) and ts._caldera_ember_gpu.emitting
	var crystal_ok := ts._crystal_glow_sprites.size() == 3 and absf(cry_a1 - cry_a0) > 0.005
	var cursor_ok := ts._focus_cursor.visible and absf(cur_x1 - cur_x0) > 0.15 and is_instance_valid(ts._cursor_glow_sprite) and ts._cursor_glow_sprite.visible
	var alpha_ok := menu_alpha >= 0.84 and menu_alpha <= 0.91
	var pos_ok := menu_rect.position.y >= 122.0 and menu_rect.end.y <= 214.0

	print("[CAPTURE 42A] menu_rect=%s alpha=%.2f | caldera_embers=%s | crystals=%d (%.3f->%.3f) | cursor_bob=(%.2f->%.2f) glow=%s" % [
		str(menu_rect),
		menu_alpha,
		str(caldera_ok),
		ts._crystal_glow_sprites.size(),
		cry_a0,
		cry_a1,
		cur_x0,
		cur_x1,
		str(is_instance_valid(ts._cursor_glow_sprite) and ts._cursor_glow_sprite.visible),
	])

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_42A)
	print("[CAPTURE 42A] Saved %s (%dx%d)" % [OUT_42A, img.get_width(), img.get_height()])

	var all_ok := boot_errs == 0 and caldera_ok and crystal_ok and cursor_ok and alpha_ok and pos_ok
	print("[CAPTURE 42A] ALL ASSERTIONS OK=%s" % str(all_ok))
	get_tree().quit(0 if all_ok else 1)
