extends Node

## Captures crisp 1152x720 GPU verification screenshots of the overhauled Med-Bay 1F
## (res://overworld/interiors/med_bay_interior.tscn) into res://_visual_check/.

const OUT_DIR: String = "res://_visual_check"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run_capture")


func _wait_frames(count: int = 8) -> void:
	for _i in range(count):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _wait_sec(sec: float) -> void:
	var t := get_tree().create_timer(sec)
	await t.timeout
	await _wait_frames(3)


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("MedBayCapture: Failed to grab viewport image for %s" % filename)
		return
	var abs_path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
	var err := img.save_png(abs_path)
	if err != OK:
		push_error("MedBayCapture: save_png failed (%d) for %s" % [err, abs_path])
	else:
		print("[MEDBAY VISUAL] Captured %s (%dx%d)" % [abs_path, img.get_width(), img.get_height()])


func _run_capture() -> void:
	GameState.reset_for_new_game(false)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_a"
	GameState.party = [
		GameState.create_creature("kindlony", 10),
		GameState.create_creature("finnyx", 9),
		GameState.create_creature("cycylo", 9),
	]
	GameState.party_changed.emit()
	GameState.pending_warp_spawn_id = ""
	if MissionManager != null:
		MissionManager.reset_all_missions()

	var med_ps := load("res://overworld/interiors/med_bay_interior.tscn") as PackedScene
	var med_sc := med_ps.instantiate() as BuildingInterior
	add_child(med_sc)
	await _wait_frames(10)

	if is_instance_valid(med_sc.player):
		med_sc.player.global_position = Vector2(0.0, 22.0)
		med_sc.player.set_facing(Vector2.UP)
		if is_instance_valid(med_sc.follower):
			med_sc.follower.global_position = Vector2(24.0, 34.0)
			med_sc.follower.sync_with_lead_party_member()

	# Let the zone ribbon finish its clean slide-in and trigger the 3-orb HealingTray chime animation!
	await _wait_sec(0.50)
	if is_instance_valid(med_sc._trial_hd2d_stage):
		med_sc._trial_hd2d_stage.play_medbay_heal_lights(3)
	await _wait_sec(0.95)

	await _snap("01c_hd2d_medbay_1f_polished.png")
	await _snap("01c_hd2d_medbay.png")

	# Also capture a close-up of the Nurse + HealingTray + Curved Counter for strict orb inspection
	if is_instance_valid(med_sc._trial_hd2d_stage) and is_instance_valid(med_sc._trial_hd2d_stage.camera):
		var cam: Camera3D = med_sc._trial_hd2d_stage.camera
		med_sc._trial_hd2d_stage.set_process(false)
		cam.global_position = Vector3(-0.85, 2.85, 0.95)
		cam.look_at(Vector3(-0.92, 1.05, -2.08), Vector3.UP)
		if is_instance_valid(med_sc._trial_hd2d_stage.medbay_healing_tray):
			med_sc._trial_hd2d_stage.medbay_healing_tray.play_heal_sequence(3)
		await _wait_sec(0.92)
		await _snap("01c_hd2d_medbay_1f_tray_closeup.png")

	med_sc.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
