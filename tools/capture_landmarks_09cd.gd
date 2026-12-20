extends Node

## GPU Visual Verification Capture: Landmark Buildings Overhaul
## Saves:
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/09c_hd2d_professor_lab_interior.png
##  - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/09d_hd2d_wheelworks_and_dojo.png (crisp side-by-side showcase!)

const OUT_09C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/09c_hd2d_professor_lab_interior.png"
const OUT_09D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/09d_hd2d_wheelworks_and_dojo.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_captures")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(17.2, true)
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.catch_combo_species = ""
	GameState.catch_combo_count = 0
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, false, false)
	GameState.set_flag("starter_chosen", false, false)
	GameState.player_starter_id = ""
	GameState.party = []

	# ==========================================================================
	# 09c: Professor Von Valencius's Amber-Fossil Lab Conservatory (Full 1152x720)
	# ==========================================================================
	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	lab.trigger_immediate_rival_battle = false
	add_child(lab)
	await _wait_frames(10)

	var lab_ribbon := lab.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(lab_ribbon):
		lab_ribbon.visible = false
	if is_instance_valid(lab.player):
		lab.player.global_position = Vector2(0.0, 56.0)
		lab.player.set_facing(Vector2.UP)
		lab.player.set_movement_locked(true)
	if is_instance_valid(lab.hd2d_stage):
		lab.hd2d_stage._sync_actors(0.0)
		# Pull back very slightly to frame BOTH foreground Conservatory Zones (Amber Fossil Showcase + Prof's Study Nook)
		# AND the Starter Dais + Prehistoric Aquarium + 2F Mezzanine Golden-Hour Windows!
		if is_instance_valid(lab.hd2d_stage.camera):
			lab.hd2d_stage.camera.fov = 42.0
			lab.hd2d_stage.camera.position = Vector3(0.0, 5.45, 10.65)
			lab.hd2d_stage.camera.look_at(Vector3(0.0, 1.38, -0.35), Vector3.UP)

	await _wait_frames(45)
	if is_instance_valid(lab.hd2d_stage) and is_instance_valid(lab.hd2d_stage.camera):
		lab.hd2d_stage.camera.position = Vector3(0.0, 5.45, 10.65)
		lab.hd2d_stage.camera.look_at(Vector3(0.0, 1.38, -0.35), Vector3.UP)
	await _wait_frames(2)
	var img_c := get_viewport().get_texture().get_image()
	img_c.save_png(OUT_09C)
	print("[CAPTURE 09c] Saved %s (%dx%d)" % [OUT_09C, img_c.get_width(), img_c.get_height()])

	lab.queue_free()
	await _wait_frames(6)

	# ==========================================================================
	# 09d (Left Panel): Basalt Wheelworks Kinetic Tinkerer's Garage (960x640)
	# ==========================================================================
	if win != null:
		win.size = Vector2i(960, 640)
	await _wait_frames(4)
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(GameState.StoryFlags.DEFEATED_VEX_R1, true, false)
	GameState.party = [GameState.create_starter_instance("kindlony", 10)]
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(17.15, true)

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(8)
	var bh_ribbon := bh.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(bh_ribbon):
		bh_ribbon.visible = false
	if is_instance_valid(bh.player):
		bh.player.global_position = Vector2(468.0, 152.0)
		bh.player.set_facing(Vector2.UP)
		bh.player.set_movement_locked(true)
	if is_instance_valid(bh.follower):
		bh.follower.sync_with_lead_party_member()
		bh.follower.set_physics_process(false)
		bh.follower.global_position = Vector2(448.0, 158.0)
	if is_instance_valid(bh.hd2d_stage):
		bh.hd2d_stage._sync_all_actors(0.0)
		bh.hd2d_stage._snap_camera_to_player()

	await _wait_frames(45)
	var img_ww := get_viewport().get_texture().get_image()
	bh.queue_free()
	await _wait_frames(6)

	# ==========================================================================
	# 09d (Right Panel): Battle Dojo & Martial Training Hall (960x640)
	# ==========================================================================
	var dojo_ps := load("res://overworld/interiors/battle_dojo_interior.tscn") as PackedScene
	var dojo := dojo_ps.instantiate() as BattleDojoInterior
	add_child(dojo)
	await _wait_frames(10)
	var dojo_ribbon := dojo.find_child("ZoneLocationRibbon", true, false) as Control
	if is_instance_valid(dojo_ribbon):
		dojo_ribbon.visible = false
	if is_instance_valid(dojo.player):
		dojo.player.global_position = Vector2(0.0, 46.0)
		dojo.player.set_facing(Vector2.UP)
		dojo.player.set_movement_locked(true)
	if is_instance_valid(dojo.follower):
		dojo.follower.sync_with_lead_party_member()
		dojo.follower.set_physics_process(false)
		dojo.follower.global_position = Vector2(-24.0, 52.0)

	await _wait_frames(45)
	var img_dojo := get_viewport().get_texture().get_image()
	dojo.queue_free()
	await _wait_frames(4)

	# Composite crisp side-by-side showcase with a 4px hammered-amber center divider!
	img_ww.convert(Image.FORMAT_RGBA8)
	img_dojo.convert(Image.FORMAT_RGBA8)
	var cw := img_ww.get_width()
	var ch := img_ww.get_height()
	var comp := Image.create(cw * 2 + 4, ch, false, Image.FORMAT_RGBA8)
	comp.fill(Color("#C89B4B"))
	comp.blit_rect(img_ww, Rect2i(0, 0, cw, ch), Vector2i(0, 0))
	comp.blit_rect(img_dojo, Rect2i(0, 0, img_dojo.get_width(), img_dojo.get_height()), Vector2i(cw + 4, 0))
	comp.save_png(OUT_09D)
	print("[CAPTURE 09d] Saved %s (%dx%d)" % [OUT_09D, comp.get_width(), comp.get_height()])

	get_tree().quit(0)
