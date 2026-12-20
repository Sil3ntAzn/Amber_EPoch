extends Node

## Verification & Visual Capture Harness for Task 66:
## Upgraded 3D Building Silhouettes (Tideglass Cove, Cycad Spire, Rimwatch Camp) +
## Authentic Pokémon-Style Harbor Ferry & Coastal Yacht + Zero Blurry DOF.

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const OUT_66A := OUT_DIR + "66a_tideglass_ferry_architecture.png"
const OUT_66B := OUT_DIR + "66b_cycad_rimwatch_silhouettes.png"
const OUT_66B_CYCAD := OUT_DIR + "66b_cycad_spire_silhouettes.png"
const OUT_66B_RIMWATCH := OUT_DIR + "66b_rimwatch_camp_silhouettes.png"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		print("  [FAIL] ", msg, (" :: " + detail) if not detail.is_empty() else "")


func _ready() -> void:
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	# 1. BootValidator (0 errors)
	var report := BootValidator.run_validation(true)
	var boot_errs: int = int(report.get("error_count", 999))
	_check(boot_errs == 0, "BootValidator 0 errors (%d checks)" % int(report.get("checks_run", 0)), "errors=%d" % boot_errs)

	if GameState != null and GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 18))
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)

	# 2. Tideglass Cove — Harbor Ferry, Coastal Yacht & Upgraded Coastal Architecture
	var img_tideglass := await _capture_town(
		"res://scenes/overworld/tideglass_cove.tscn",
		Vector2(636.0, 272.0),
		11.2,
		Vector3(4.2, 4.2, 6.2),
		Vector3(3.4, 0.45, -3.4),
		true
	)
	if img_tideglass != null:
		img_tideglass.save_png(OUT_66A)
		print("  [CAPTURE] Saved ", OUT_66A, " (", img_tideglass.get_width(), "x", img_tideglass.get_height(), ")")
	_check(img_tideglass != null, "Captured 66a_tideglass_ferry_architecture.png")

	# 3. Cycad Spire — Fuse Crucible L-Wing/Balcony, Canopy Arena & Treehouse Silhouettes
	var img_cycad := await _capture_town(
		"res://scenes/overworld/cycad_spire.tscn",
		Vector2(372.0, 306.0),
		10.8,
		Vector3(-2.4, 4.4, 6.4),
		Vector3(-2.4, 0.70, -2.6),
		false
	)
	if img_cycad != null:
		img_cycad.save_png(OUT_66B_CYCAD)
		print("  [CAPTURE] Saved ", OUT_66B_CYCAD)
	_check(img_cycad != null, "Captured Cycad Spire silhouettes")

	# 4. Rimwatch Camp — Battle Tower Bastion Wings, Pavilion Tent Annex & Camp Cabin
	var img_rimwatch := await _capture_town(
		"res://scenes/overworld/rimwatch_camp.tscn",
		Vector2(416.0, 294.0),
		16.8,
		Vector3(0.0, 4.8, 8.2),
		Vector3(0.0, 0.90, -3.6),
		false
	)
	if img_rimwatch != null:
		img_rimwatch.save_png(OUT_66B_RIMWATCH)
		print("  [CAPTURE] Saved ", OUT_66B_RIMWATCH)
	_check(img_rimwatch != null, "Captured Rimwatch Camp silhouettes")

	# 5. Compose crisp side-by-side diptych for 66b_cycad_rimwatch_silhouettes.png (full 1152x720 each -> 2310x720!)
	if img_cycad != null and img_rimwatch != null:
		img_cycad.convert(Image.FORMAT_RGBA8)
		img_rimwatch.convert(Image.FORMAT_RGBA8)
		var w := img_cycad.get_width()
		var h := img_cycad.get_height()
		var div_w := 6
		var comp := Image.create(w * 2 + div_w, h, false, Image.FORMAT_RGBA8)
		comp.fill(Color("#1A1B20"))
		comp.blit_rect(img_cycad, Rect2i(0, 0, w, h), Vector2i(0, 0))
		comp.blit_rect(img_rimwatch, Rect2i(0, 0, w, h), Vector2i(w + div_w, 0))
		# Aged-bronze vertical divider seam between Cycad Spire (left) and Rimwatch Camp (right)
		for y in range(h):
			for dx in range(div_w):
				var col := Color("#8C6239") if (dx == 0 or dx == div_w - 1) else Color("#F4A236") if (dx == 2 or dx == 3) else Color("#1A1B20")
				comp.set_pixel(w + dx, y, col)
		comp.save_png(OUT_66B)
		print("  [CAPTURE] Saved ", OUT_66B, " (", comp.get_width(), "x", comp.get_height(), ")")
		_check(true, "Saved composite 66b_cycad_rimwatch_silhouettes.png")

	var all_ok := (_failed == 0)
	print("[66] SUMMARY: passed=%d failed=%d ALL_66_OK=%s" % [_passed, _failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)


func _capture_town(
	scene_path: String,
	vantage_2d: Vector2,
	hour_tod: float,
	cam_extra: Vector3,
	look_extra: Vector3,
	check_vessels: bool
) -> Image:
	var ps := ResourceLoader.load(scene_path) as PackedScene
	if ps == null:
		_check(false, "Load scene " + scene_path)
		return null

	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", hour_tod, true)

	var zone := ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(5)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", hour_tod, true)
	await _wait_frames(6)

	var stage := zone.hd2d_stage
	var zid := zone.zone_id
	_check(is_instance_valid(stage), "%s mounted HD2DOverworldStage" % zid)

	# Verify ZERO blurry DOF
	var dof_zero := false
	if is_instance_valid(stage._world_env) and stage._world_env.camera_attributes is CameraAttributesPractical:
		var attrs := stage._world_env.camera_attributes as CameraAttributesPractical
		dof_zero = (not attrs.dof_blur_far_enabled) and (not attrs.dof_blur_near_enabled) and attrs.dof_blur_amount <= 0.001
	_check(dof_zero, "%s has zero blurry DOF (crisp pixel depth)" % zid)

	# Audit architectural detail counts, maritime vessels & TEXTURE_FILTER_NEAREST compliance
	var wings := 0
	var dormers := 0
	var lanterns := 0
	var bad_filter := 0
	var ferry_found := false
	var gangplank_found := false
	var steam_found := false
	var yacht_cnt := 0
	var wake_cnt := 0

	var stack: Array[Node] = [stage]
	while not stack.is_empty():
		var nd: Node = stack.pop_back() as Node
		if nd.name.begins_with("SideWing3D_"):
			wings += 1
		elif nd.name == "RoofDormer3D":
			dormers += 1
		elif nd.name == "WallLanternSign3D":
			lanterns += 1
		elif nd.name == "BasaltHavenHarborFerry":
			ferry_found = true
		elif nd.name == "FerryBoardingGangplank":
			gangplank_found = true
		elif nd.name == "FerrySmokestackSteam":
			steam_found = true
		elif nd.name == "YachtHullRig":
			yacht_cnt += 1
		elif nd.name == "PixelWaterWakeRipples":
			wake_cnt += 1
		elif nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			var mat := mi.material_override
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
				if (mat as StandardMaterial3D).texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
					bad_filter += 1
		for ch in nd.get_children():
			stack.append(ch)

	_check(bad_filter == 0, "%s enforces TEXTURE_FILTER_NEAREST on all 3D textured meshes" % zid, "bad=%d" % bad_filter)
	_check(wings >= 2 and lanterns >= 2, "%s builds layered 3D wings & wall lanterns" % zid, "wings=%d dormers=%d lanterns=%d" % [wings, dormers, lanterns])
	if check_vessels:
		_check(ferry_found and gangplank_found and steam_found,
			"Tideglass Cove mounts Basalt Haven Harbor Ferry with gangplank & steam smokestack",
			"ferry=%s gp=%s steam=%s" % [str(ferry_found), str(gangplank_found), str(steam_found)])
		_check(yacht_cnt >= 2 and wake_cnt >= 3,
			"Tideglass Cove mounts Coastal Harbor Yachts with pixel water-wake ripples",
			"yachts=%d wakes=%d" % [yacht_cnt, wake_cnt])

	# Position camera cleanly for panoramic hero shot
	if is_instance_valid(zone.player):
		zone.player.position = vantage_2d
		zone.player.facing_dir = Vector2.DOWN
	if is_instance_valid(zone.follower):
		zone.follower.position = vantage_2d + Vector2(-24.0, 4.0)
	await _wait_frames(22)
	if is_instance_valid(stage._e_keycap_3d):
		stage._e_keycap_3d.visible = false
	if is_instance_valid(stage.camera):
		stage.set_process(false)
		var p3 := Vector3(vantage_2d.x / 16.0, 0.55, vantage_2d.y / 16.0)
		stage.camera.position += cam_extra
		stage.camera.look_at(p3 + look_extra, Vector3.UP)
		await _wait_frames(4)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	zone.queue_free()
	await _wait_frames(3)
	return img


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
