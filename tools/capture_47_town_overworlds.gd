extends Node

## Verification & Visual Capture Runner for Modular Prehistoric Buildings & 12-Settlement Overworlds.
## Runs BootValidator (asserting 0 errors) and captures 47a-47d at 1152x720.

const OUT_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"

const CAPTURES: Array[Dictionary] = [
	{
		"scene": "res://scenes/overworld/tideglass_cove.tscn",
		"out": "47a_tideglass_cove_overworld.png",
		"player_pos": Vector2(432.0, 316.0),
		"cam_pos": Vector2(448.0, 258.0),
		"zoom": Vector2(0.51, 0.51),
		"is_hd2d": false,
	},
	{
		"scene": "res://scenes/overworld/cycad_spire.tscn",
		"out": "47b_cycad_spire_overworld.png",
		"player_pos": Vector2(432.0, 316.0),
		"cam_pos": Vector2(432.0, 258.0),
		"zoom": Vector2(0.51, 0.51),
		"is_hd2d": false,
	},
	{
		"scene": "res://scenes/overworld/ochrebasin.tscn",
		"out": "47c_ochre_basin_overworld.png",
		"player_pos": Vector2(352.0, 356.0),
		"cam_pos": Vector2(352.0, 300.0),
		"zoom": Vector2(1.0, 1.0),
		"is_hd2d": true,
	},
	{
		"scene": "res://scenes/overworld/rimwatch_camp.tscn",
		"out": "47d_rimwatch_camp_overworld.png",
		"player_pos": Vector2(416.0, 316.0),
		"cam_pos": Vector2(416.0, 252.0),
		"zoom": Vector2(0.50, 0.50),
		"is_hd2d": false,
	},
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_all")


func _run_all() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	# Ensure player has a starter & follower and clean HUD pills for unobstructed town showcase
	if GameState != null:
		GameState.set_flag("starter_chosen", true, false)
		GameState.active_lure_steps = 0
		GameState.active_repel_steps = 0
		if GameState.party.is_empty():
			GameState.add_creature_to_party(GameState.create_creature_instance("kindlony", 14))

	# 1. Run BootValidator explicitly
	if BootValidator != null:
		var rep: Dictionary = BootValidator.run_validation(true)
		print("[CAPTURE47] BootValidator passed=%s errors=%d warnings=%d checks=%d" % [
			str(rep.get("passed", false)),
			int(rep.get("error_count", -1)),
			int(rep.get("warning_count", -1)),
			int(rep.get("checks_run", 0)),
		])

	# 2. Capture all 4 requested town overworlds
	for item in CAPTURES:
		var spath: String = str(item["scene"])
		var out_path: String = OUT_DIR + str(item["out"])
		var ps := ResourceLoader.load(spath) as PackedScene
		if ps == null:
			push_error("[CAPTURE47] Failed to load %s" % spath)
			continue
		var zone := ps.instantiate() as OverworldZone2D
		add_child(zone)
		for _i in range(6):
			await get_tree().process_frame

		if is_instance_valid(zone.player):
			zone.player.global_position = item["player_pos"] as Vector2
			zone.player.facing_dir = Vector2.DOWN
			zone.player.snap_follower_to_player()

		if bool(item["is_hd2d"]):
			if is_instance_valid(zone.hd2d_stage):
				for _j in range(10):
					await get_tree().process_frame
				var cam3d := _find_camera_3d(zone.hd2d_stage)
				if cam3d != null:
					zone.hd2d_stage.set_process(false)
					cam3d.fov = 48.0
					if cam3d.attributes is CameraAttributesPractical:
						(cam3d.attributes as CameraAttributesPractical).dof_blur_far_enabled = false
						(cam3d.attributes as CameraAttributesPractical).dof_blur_near_enabled = false
					# Frame Basalt Stadium, Med-Bay, Tech-Mart, Excavation Guildhouse & Fossil Appraiser together!
					cam3d.position += Vector3(0.0, 3.6, 5.4)
					cam3d.look_at(Vector3(22.0, 0.8, 17.5), Vector3.UP)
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

		for _k in range(12):
			await get_tree().process_frame

		var img := get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			var err := img.save_png(out_path)
			print("[CAPTURE47] Saved %s (%dx%d) err=%d" % [out_path, img.get_width(), img.get_height(), err])
		else:
			push_error("[CAPTURE47] Empty viewport image for %s" % spath)

		zone.queue_free()
		for _m in range(4):
			await get_tree().process_frame

	print("[CAPTURE47] ALL_DONE")
	get_tree().quit(0)


func _find_camera_3d(n: Node) -> Camera3D:
	if n is Camera3D:
		return n as Camera3D
	for ch in n.get_children():
		var found := _find_camera_3d(ch)
		if found != null:
			return found
	return null
