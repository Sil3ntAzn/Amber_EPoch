extends Node

## Verification & Visual Capture Runner for the "Living Towns" Pass.
## Runs BootValidator, live reactive NPC / Notice Board / Ambient Audio checks,
## and captures 48a_fernhollow_living.png, 48b_tideglass_cove_living.png,
## and 48c_sparkcrag_living.png at 1152x720.

const OUT_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"

const CAPTURES: Array[Dictionary] = [
	{
		"scene": "res://scenes/overworld/fernhollow.tscn",
		"out": "48a_fernhollow_living.png",
		"player_pos": Vector2(404.0, 326.0),
		"is_hd2d": true,
		"cam_pull": Vector3(0.0, 4.2, 6.2),
		"cam_look": Vector3(25.2, 0.8, 17.5),
		"expected_ambient": "amb_coastal_waves",
	},
	{
		"scene": "res://scenes/overworld/tideglass_cove.tscn",
		"out": "48b_tideglass_cove_living.png",
		"player_pos": Vector2(432.0, 316.0),
		"cam_pos": Vector2(452.0, 260.0),
		"zoom": Vector2(0.51, 0.51),
		"is_hd2d": false,
		"expected_ambient": "amb_coastal_waves",
	},
	{
		"scene": "res://scenes/overworld/sparkcrag_city.tscn",
		"out": "48c_sparkcrag_living.png",
		"player_pos": Vector2(400.0, 312.0),
		"is_hd2d": true,
		"cam_pull": Vector3(0.0, 4.0, 6.0),
		"cam_look": Vector3(25.0, 0.9, 16.5),
		"expected_ambient": "amb_mountain_wind",
	},
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_all")


func _run_all() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	if GameState != null:
		GameState.set_flag("starter_chosen", true, false)
		GameState.set_flag("apex_trial_1_cleared", true, false)
		GameState.active_lure_steps = 0
		GameState.active_repel_steps = 0
		if GameState.party.is_empty():
			GameState.add_creature_to_party(GameState.create_creature_instance("kindlony", 16))

	# 1. Run BootValidator across all 12 settlements + 2 rest houses
	if BootValidator != null:
		var rep: Dictionary = BootValidator.run_validation(true)
		print("[CAPTURE48] BootValidator passed=%s errors=%d warnings=%d checks=%d" % [
			str(rep.get("passed", false)),
			int(rep.get("error_count", -1)),
			int(rep.get("warning_count", -1)),
			int(rep.get("checks_run", 0)),
		])

	# 2. Capture & runtime-verify 48a, 48b, 48c
	for item in CAPTURES:
		var spath: String = str(item["scene"])
		var out_path: String = OUT_DIR + str(item["out"])
		var ps := ResourceLoader.load(spath) as PackedScene
		if ps == null:
			push_error("[CAPTURE48] Failed to load %s" % spath)
			continue
		var zone := ps.instantiate() as OverworldZone2D
		add_child(zone)
		for _i in range(6):
			await get_tree().process_frame

		if is_instance_valid(zone.player):
			zone.player.global_position = item["player_pos"] as Vector2
			zone.player.facing_dir = Vector2.DOWN
			zone.player.snap_follower_to_player()

		# Verify ambient soundscape, reactive NPC dialogue & Notice Board runtime behavior
		var amb_id := AudioManager.current_ambient_id if AudioManager != null else ""
		var nb := zone.ysort_entities.get_node_or_null("TownNoticeBoard") as TownNoticeBoard
		var walker_count: int = 0
		var reactive_sample: String = ""
		for ch in zone.ysort_entities.get_children():
			if ch is TownWalkerNPC:
				walker_count += 1
				var w := ch as TownWalkerNPC
				if reactive_sample.is_empty() and w.reactive_mode != "none":
					var d := w.resolve_active_dialogue()
					var ls := d.get("lines", PackedStringArray()) as PackedStringArray
					if not ls.is_empty():
						reactive_sample = ls[ls.size() - 1]
		print("[CAPTURE48] Zone=%s ambient=%s (exp=%s) walkers=%d notice_board=%s reactive='%s'" % [
			zone.zone_id, amb_id, str(item["expected_ambient"]), walker_count,
			str(nb != null), reactive_sample.left(78)
		])

		# Advance ~32 frames so roaming NPCs, hatchling chase, wind-wheels, buoys & sky gliders animate vividly!
		for _s in range(32):
			await get_tree().process_frame

		if bool(item["is_hd2d"]):
			if is_instance_valid(zone.hd2d_stage):
				var cam3d := _find_camera_3d(zone.hd2d_stage)
				if cam3d != null:
					zone.hd2d_stage.set_process(false)
					cam3d.fov = 48.0
					if cam3d.attributes is CameraAttributesPractical:
						(cam3d.attributes as CameraAttributesPractical).dof_blur_far_enabled = false
						(cam3d.attributes as CameraAttributesPractical).dof_blur_near_enabled = false
					cam3d.position += item["cam_pull"] as Vector3
					cam3d.look_at(item["cam_look"] as Vector3, Vector3.UP)
		else:
			if is_instance_valid(zone.active_camera):
				zone.active_camera.zoom = item["zoom"] as Vector2
				zone.active_camera.limit_left = 0
				zone.active_camera.limit_top = 0
				var map_sz := zone.get_map_pixel_size()
				zone.active_camera.limit_right = int(map_sz.x)
				zone.active_camera.limit_bottom = int(map_sz.y)
				zone.active_camera.global_position = item["cam_pos"] as Vector2
				zone.active_camera.reset_smoothing()

		for _k in range(6):
			await get_tree().process_frame

		var img := get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			var err := img.save_png(out_path)
			print("[CAPTURE48] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])
		else:
			push_error("[CAPTURE48] Empty viewport image for %s" % spath)

		zone.queue_free()
		for _m in range(4):
			await get_tree().process_frame

	print("[CAPTURE48] ALL_DONE")
	get_tree().quit(0)


func _find_camera_3d(n: Node) -> Camera3D:
	if n is Camera3D:
		return n as Camera3D
	for ch in n.get_children():
		var found := _find_camera_3d(ch)
		if found != null:
			return found
	return null
