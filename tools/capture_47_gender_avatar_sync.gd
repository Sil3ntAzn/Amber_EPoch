extends Node

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const INTRO_SCENE := preload("res://ui/professor_intro.tscn")
const TOWN_SCENE := preload("res://scenes/overworld/basalt_haven.tscn")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_checks")


func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _stitch(img_l: Image, img_r: Image) -> Image:
	if img_l.get_format() != Image.FORMAT_RGBA8:
		img_l.convert(Image.FORMAT_RGBA8)
	if img_r.get_format() != Image.FORMAT_RGBA8:
		img_r.convert(Image.FORMAT_RGBA8)
	var w := img_l.get_width() + img_r.get_width() + 8
	var h := maxi(img_l.get_height(), img_r.get_height())
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color("#121016"))
	out.blit_rect(img_l, Rect2i(Vector2i.ZERO, img_l.get_size()), Vector2i(0, 0))
	out.blit_rect(img_r, Rect2i(Vector2i.ZERO, img_r.get_size()), Vector2i(img_l.get_width() + 8, 0))
	for py in range(h):
		for dx in range(3, 5):
			out.set_pixel(img_l.get_width() + dx, py, Color("#C89B4B"))
	return out


func _run_checks() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(4)
	var ok := true
	var fails: Array[String] = []

	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	print("[CAPTURE 47] BootValidator errors=%d checks=%d" % [bv_errs.size(), int(bv.get("checks_run", 0))])
	if not bv_errs.is_empty():
		ok = false
		fails.append("BootValidator errors=%d" % bv_errs.size())

	# 1. Mount ProfessorIntro at Beat 5 (Male/Female Picker + Live Overworld Sprite Preview)
	var intro := INTRO_SCENE.instantiate() as ProfessorIntro
	intro.auto_start = false
	intro.perform_scene_change = false
	intro.auto_save_on_complete = false
	add_child(intro)
	await _wait_frames(4)
	intro._begin_beat_5()
	# Fast-forward tween positions so spotlight & panels are fully settled
	intro._kill_active_tweens()
	intro._fade_rect.color.a = 0.0
	intro._partner.visible = false
	intro._valencius.position = Vector2(342.0, 92.0)
	intro._valencius.modulate.a = 0.22
	intro.theater_backdrop.spotlight_strength = 1.0
	intro.theater_backdrop.spotlight_center_x = 66.0
	intro.theater_backdrop.spotlight_radius_x = 84.0
	intro._player_actor.visible = true
	intro._player_actor.position = Vector2(54.0, 92.0)
	intro._id_holder.visible = true
	intro._id_holder.modulate.a = 1.0
	if is_instance_valid(intro._overworld_preview_panel):
		intro._overworld_preview_panel.visible = true
		intro._overworld_preview_panel.modulate.a = 1.0

	# 1A. Select MALE -> capture picker
	intro.select_gender("male", true)
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_picker_male := get_viewport().get_texture().get_image()
	intro.confirm_trainer_id()
	if GameState.trainer_gender != "male" or GameState.trainer_style != "scout_a" or OverworldPlayer.resolve_active_player_role(false) != "player_male" or OverworldPlayer.resolve_active_player_role(true) != "player_male_bike":
		ok = false
		fails.append("Male selection failed to map to player_male / player_male_bike")
	if not GameState.get_trainer_portrait_path().ends_with("intro_trainer_a.png"):
		ok = false
		fails.append("Male portrait mismatch: %s" % GameState.get_trainer_portrait_path())

	# 1B. Select FEMALE -> capture picker
	intro._is_id_setup_active = true
	intro._id_holder.visible = true
	intro._id_holder.modulate.a = 1.0
	if is_instance_valid(intro._overworld_preview_panel):
		intro._overworld_preview_panel.visible = true
		intro._overworld_preview_panel.modulate.a = 1.0
	intro.select_gender("female", true)
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_picker_female := get_viewport().get_texture().get_image()
	intro.confirm_trainer_id()
	if GameState.trainer_gender != "female" or GameState.trainer_style != "scout_b" or OverworldPlayer.resolve_active_player_role(false) != "player_female" or OverworldPlayer.resolve_active_player_role(true) != "player_female_bike":
		ok = false
		fails.append("Female selection failed to map to player_female / player_female_bike")
	if not GameState.get_trainer_portrait_path().ends_with("intro_trainer_b.png"):
		ok = false
		fails.append("Female portrait mismatch: %s" % GameState.get_trainer_portrait_path())

	intro.queue_free()
	await _wait_frames(4)

	# 2. Mount Basalt Haven Overworld & verify BOTH Male and Female match 1:1 live!
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.party = [GameState.create_creature("kindlony", 7)]
	GameState.trainer_gender = "male"
	var town := TOWN_SCENE.instantiate() as OverworldZone2D
	add_child(town)
	await _wait_frames(8)
	if is_instance_valid(town.player):
		town.player.set_facing(Vector2.DOWN)
	await _wait_frames(4)
	var ow_role_male := str(town.hd2d_stage.player_billboard.get_meta("active_avatar_role", ""))
	if ow_role_male != "player_male":
		ok = false
		fails.append("Basalt Haven overworld billboard mismatch for male: %s" % ow_role_male)
	await RenderingServer.frame_post_draw
	var img_ow_male := get_viewport().get_texture().get_image()

	# Switch live to Female -> verify instant overworld billboard update!
	GameState.trainer_gender = "female"
	await _wait_frames(6)
	if is_instance_valid(town.player):
		town.player.set_facing(Vector2.DOWN)
	await _wait_frames(4)
	var ow_role_female := str(town.hd2d_stage.player_billboard.get_meta("active_avatar_role", ""))
	if ow_role_female != "player_female":
		ok = false
		fails.append("Basalt Haven overworld billboard mismatch for female: %s" % ow_role_female)
	await RenderingServer.frame_post_draw
	var img_ow_female := get_viewport().get_texture().get_image()

	town.queue_free()
	await _wait_frames(3)

	_stitch(img_picker_male, img_ow_male).save_png(OUT_DIR + "47a_male_picker_and_overworld.png")
	_stitch(img_picker_female, img_ow_female).save_png(OUT_DIR + "47b_female_picker_and_overworld.png")
	print("[CAPTURE 47] Saved 47a_male_picker_and_overworld.png & 47b_female_picker_and_overworld.png")

	if not fails.is_empty():
		for f in fails:
			push_error("[CAPTURE 47 FAIL] " + f)
	print("[CAPTURE 47] ALL CHECKS PASSED=%s" % str(ok))
	get_tree().quit(0 if ok else 1)
