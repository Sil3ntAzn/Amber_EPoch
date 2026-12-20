extends Node

## Verification & Visual Capture Harness for Task 60 (HD-2D 3D Town Migration, True 3D Architecture & DOF Refinement).
## Runs BootValidator (0 errors), tests camera movement, building collisions, and door-open cues in
## Tideglass Cove, Cycad Spire, and Rimwatch Camp, and captures hero frames to _visual_check/60a/60b/60c.

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	await get_tree().process_frame
	var ok_all := true

	# 1. BootValidator Full Project Audit (must be 0 errors!)
	var report := BootValidator.run_validation(true)
	var errs: Array = report.get("errors", []) as Array
	print("[60_VERIFY] BootValidator errors=%d checks=%d" % [errs.size(), int(report.get("checks_run", 0))])
	if not errs.is_empty():
		ok_all = false
		for e in errs:
			print("[60_VERIFY] BOOT_ERR: %s" % str(e))

	# Prepare a clean daytime / golden-hour showcase state with Kindlony follower
	if GameState != null and GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 18))
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)

	# 2. Verify Ochrebasin also upgraded to true 3D buildings & refined DOF (zero flat standees!)
	var ochre_ok := await _verify_zone("res://scenes/overworld/ochrebasin.tscn", "", Vector2.ZERO, 11.0, false)
	if not ochre_ok:
		ok_all = false

	# 3. Verify & Capture 60a: Tideglass Cove (Coastal Harbor City — Reef Arena, Maritime Museum, Boardwalk, Boats & Bay)
	var ok_a := await _verify_zone(
		"res://scenes/overworld/tideglass_cove.tscn",
		OUT_DIR + "/60a_tideglass_cove_hd2d.png",
		Vector2(604.0, 300.0),
		11.0,
		true,
		Vector3(2.2, 2.8, 3.8),
		Vector3(1.4, 0.5, -3.2)
	)
	if not ok_a:
		ok_all = false

	# 4. Verify & Capture 60b: Cycad Spire (Canopy Highlands — Canopy Arena, Fuse Crucible, Walkways & Stilt Treehouse)
	var ok_b := await _verify_zone(
		"res://scenes/overworld/cycad_spire.tscn",
		OUT_DIR + "/60b_cycad_spire_hd2d.png",
		Vector2(364.0, 316.0),
		10.5,
		true,
		Vector3(-2.6, 3.4, 4.8),
		Vector3(-2.8, 0.6, -2.4)
	)
	if not ok_b:
		ok_all = false

	# 5. Verify & Capture 60c: Rimwatch Camp (Expedition Outpost — Battle Tower, Canvas Tents, Palisades & Crackling Campfire)
	var ok_c := await _verify_zone(
		"res://scenes/overworld/rimwatch_camp.tscn",
		OUT_DIR + "/60c_rimwatch_camp_hd2d.png",
		Vector2(416.0, 296.0),
		17.3,
		true,
		Vector3(0.0, 4.2, 7.0),
		Vector3(0.0, 0.85, -3.6)
	)
	if not ok_c:
		ok_all = false

	print("[60_VERIFY] ALL_60_OK=%s" % str(ok_all))
	get_tree().quit(0 if ok_all else 1)


func _verify_zone(
	scene_path: String,
	capture_path: String,
	vantage_2d: Vector2,
	hour_tod: float,
	do_capture: bool,
	cam_extra_offset: Vector3 = Vector3.ZERO,
	look_extra_offset: Vector3 = Vector3(0.0, 0.65, -2.0)
) -> bool:
	var ps := ResourceLoader.load(scene_path) as PackedScene
	if ps == null:
		print("[60_VERIFY] FAIL: Could not load %s" % scene_path)
		return false
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", hour_tod, true)

	var zone := ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(4)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", hour_tod, true)
	await _wait_frames(6)

	var zid := zone.zone_id
	var stage := zone.hd2d_stage
	if stage == null or not is_instance_valid(stage):
		print("[60_VERIFY] FAIL (%s): HD2DOverworldStage not mounted!" % zid)
		zone.queue_free()
		await _wait_frames(2)
		return false

	# A. Check active Camera3D & refined DOF (~25-30% less far blur!)
	var cam := stage.camera
	var dof_ok := false
	var dof_amt := -1.0
	var dof_far := -1.0
	if is_instance_valid(stage._world_env) and stage._world_env.camera_attributes is CameraAttributesPractical:
		var attrs := stage._world_env.camera_attributes as CameraAttributesPractical
		dof_amt = attrs.dof_blur_amount
		dof_far = attrs.dof_blur_far_distance
		dof_ok = attrs.dof_blur_far_enabled and dof_amt <= 0.042 and dof_far >= 23.0

	# B. Count true 3D building structures vs. flat Sprite3D cutouts & floating roof Label3Ds
	var flat_cutout_cnt := 0
	var floating_roof_lbl_cnt := 0
	var arch_3d_cnt := 0
	var mesh_shadow_cnt := 0
	var bad_filter_cnt := 0
	var stack: Array[Node] = [stage]
	while not stack.is_empty():
		var nd: Node = stack.pop_back() as Node
		if nd.name == "FacadeSprite3D":
			flat_cutout_cnt += 1
		if nd.name.begins_with("HD2DArch3D_") or nd.name.begins_with("HD2DAmberCoreMedBay_") or nd.name.begins_with("HD2DValenciusLab_"):
			arch_3d_cnt += 1
			# Verify no Label3D floating directly inside building roofs
			for sub in _collect_descendants(nd):
				if sub is Label3D:
					floating_roof_lbl_cnt += 1
				elif sub is MeshInstance3D:
					var mi := sub as MeshInstance3D
					if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
						mesh_shadow_cnt += 1
					var mat := mi.material_override
					if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
						if (mat as StandardMaterial3D).texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
							bad_filter_cnt += 1
		for c in nd.get_children():
			stack.append(c)

	# C. Test Camera Follow Movement
	var cam_before := cam.position
	if is_instance_valid(zone.player):
		var orig_p := zone.player.position
		zone.player.position = orig_p + Vector2(64.0, 24.0)
		await _wait_frames(10)
		var cam_moved := cam.position.distance_to(cam_before) > 1.2
		zone.player.position = orig_p
		await _wait_frames(6)
		if not cam_moved:
			print("[60_VERIFY] FAIL (%s): Camera did not follow player movement!" % zid)
			zone.queue_free()
			await _wait_frames(2)
			return false

	# D. Test Building Footprint Collision, Live Door Area2D Trigger & Animated Door-Open Light Spill
	var collision_ok := false
	var door_area_ok := false
	var door_trigger_ok := false
	var valid_interiors := 0
	var total_buildings := 0
	if zone.ysort_entities != null:
		for ch in zone.ysort_entities.get_children():
			if ch is OverworldBuilding:
				var b := ch as OverworldBuilding
				total_buildings += 1
				if not b.interior_scene_path.is_empty() and ResourceLoader.exists(b.interior_scene_path):
					valid_interiors += 1
				for sub_b in _collect_descendants(b):
					if sub_b is Area2D and (sub_b as Area2D).monitoring:
						door_area_ok = true
						break
				if not collision_ok and is_instance_valid(zone.player):
					# Place player beside doorway (offset left into solid building wall, clear of center warp trigger) & test wall collision!
					var wall_probe := b.position + Vector2(-b.footprint_size.x * 0.34, 16.0)
					zone.player.position = wall_probe
					await get_tree().physics_frame
					var col := zone.player.move_and_collide(Vector2(0.0, -34.0), true)
					if col != null:
						collision_ok = true
				if not door_trigger_ok:
					b.door_opened.emit()
					await _wait_frames(12)
					var doors: Array = stage._arch_anim_registry.get("animated_doors", []) as Array
					for de_v in doors:
						var de: Dictionary = de_v as Dictionary
						if float(de.get("open_cur", 0.0)) > 0.35:
							door_trigger_ok = true
							break
					b.door_closed.emit()
					await _wait_frames(4)

	print("[60_VERIFY] %s | arch3d=%d shadow_meshes=%d flat_cutouts=%d roof_lbls=%d bad_filter=%d dof_ok=%s (amt=%.3f far=%.1f) col=%s door_area=%s door_anim=%s interiors=%d/%d" % [
		zid, arch_3d_cnt, mesh_shadow_cnt, flat_cutout_cnt, floating_roof_lbl_cnt, bad_filter_cnt,
		str(dof_ok), dof_amt, dof_far, str(collision_ok), str(door_area_ok), str(door_trigger_ok), valid_interiors, total_buildings
	])

	var passed := (
		dof_ok
		and flat_cutout_cnt == 0
		and floating_roof_lbl_cnt == 0
		and bad_filter_cnt == 0
		and arch_3d_cnt >= 3
		and mesh_shadow_cnt >= 40
		and collision_ok
		and door_area_ok
		and door_trigger_ok
		and valid_interiors == total_buildings
	)

	# E. Capture Crisp Panoramic Hero Screenshot
	if do_capture and not capture_path.is_empty():
		if is_instance_valid(zone.player):
			zone.player.position = vantage_2d
			zone.player.facing_dir = Vector2.DOWN
		if is_instance_valid(zone.follower):
			zone.follower.position = vantage_2d + Vector2(-24.0, 4.0)
		# Hide transient [E] prompt bubble & let NPCs, sailboats, buoys, campfire particles & clear lighting settle!
		await _wait_frames(22)
		if is_instance_valid(stage._e_keycap_3d):
			stage._e_keycap_3d.visible = false
		if cam_extra_offset != Vector3.ZERO and is_instance_valid(cam):
			stage.set_process(false)
			var p3 := Vector3(vantage_2d.x / 16.0, 0.55, vantage_2d.y / 16.0)
			cam.position += cam_extra_offset
			cam.look_at(p3 + look_extra_offset, Vector3.UP)
			await _wait_frames(4)
		var img := get_viewport().get_texture().get_image()
		if img != null:
			DirAccess.make_dir_recursive_absolute(OUT_DIR)
			var err := img.save_png(capture_path)
			print("[60_VERIFY] Saved %s (err=%d size=%dx%d)" % [capture_path.get_file(), err, img.get_width(), img.get_height()])
			if err != OK:
				passed = false

	zone.queue_free()
	await _wait_frames(3)
	return passed


func _collect_descendants(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	var st: Array[Node] = [node]
	while not st.is_empty():
		var cur: Node = st.pop_back() as Node
		for c in cur.get_children():
			out.append(c)
			st.append(c)
	return out


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
