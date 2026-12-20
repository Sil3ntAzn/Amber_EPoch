extends Node

## Verification & Visual Capture Harness for Final Harbor Polish (Tideglass Cove) + Summary Battle-Locked Fix.
## Verifies:
##  1. BootValidator (0 errors)
##  2. Tideglass Cove flush stone seawall, open pier transitions, mooring bollards, pier pilings,
##     northern boulder/fern shoreline, Harbor Hall banners/flower-boxes/barrels, Harbor Ferry & Yacht,
##     Harbor Sailor NPC, zero blurry DOF, strict TEXTURE_FILTER_NEAREST, and real 2D physics walkability
##     from the boardwalk onto both piers (no invisible seawall collider!)
##  3. CreatureSummaryPopup battle-locked HELD RELIC reads "NONE" (zero dead [F] EQUIP prompt)
##  4. Saves 75a_tideglass_harbor_polish.png and 75b_summary_battle_locked_fix.png.

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const OUT_75A := OUT_DIR + "75a_tideglass_harbor_polish.png"
const OUT_75B := OUT_DIR + "75b_summary_battle_locked_fix.png"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] ", msg)
	else:
		_failed += 1
		print("  [FAIL] ", msg, (" :: " + detail) if not detail.is_empty() else "")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	await _wait_frames(2)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	# 1. BootValidator (0 errors)
	var report := BootValidator.run_validation(true)
	var boot_errs: int = int(report.get("error_count", 999))
	_check(boot_errs == 0, "BootValidator 0 errors (%d checks)" % int(report.get("checks_run", 0)), "errors=%d" % boot_errs)

	if GameState != null:
		if GameState.party.is_empty():
			GameState.party.append(GameState.create_creature("kindlony", 18))
		GameState.party[0]["held_item"] = ""
		GameState.party[0]["held_relic"] = ""
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)

	# 2. Tideglass Cove — Harbor Polish + Real Physics Boardwalk-to-Pier Walkability + Capture 75a
	await _verify_and_capture_tideglass()

	# 3. Summary Screen Battle-Locked Micro-Fix + Capture 75b
	await _verify_and_capture_summary()

	var all_ok := (_failed == 0)
	print("[75] SUMMARY: passed=%d failed=%d ALL_75_OK=%s" % [_passed, _failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)


func _verify_and_capture_tideglass() -> void:
	var ps := ResourceLoader.load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene
	if ps == null:
		_check(false, "Load tideglass_cove.tscn")
		return

	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", 11.2, true)

	var zone := ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(6)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", 11.2, true)
	await _wait_frames(6)

	var stage := zone.hd2d_stage
	_check(is_instance_valid(stage), "Tideglass Cove mounted HD2DOverworldStage")

	# Verify ZERO blurry DOF
	var dof_zero := false
	if is_instance_valid(stage._world_env) and stage._world_env.camera_attributes is CameraAttributesPractical:
		var attrs := stage._world_env.camera_attributes as CameraAttributesPractical
		dof_zero = (not attrs.dof_blur_far_enabled) and (not attrs.dof_blur_near_enabled) and attrs.dof_blur_amount <= 0.001
	_check(dof_zero, "Tideglass Cove has zero blurry DOF")

	# Audit handcrafted harbor setpieces & strict TEXTURE_FILTER_NEAREST
	var bollards := 0
	var pilings := 0
	var barrels := 0
	var mossy_boulders := 0
	var pebble_banks := 0
	var bad_filter := 0
	var ferry_found := false
	var gangplank_found := false
	var yacht_cnt := 0
	var wake_cnt := 0

	var stack: Array[Node] = [stage]
	while not stack.is_empty():
		var nd: Node = stack.pop_back() as Node
		if nd.is_in_group("hd2d_mooring_bollard"):
			bollards += 1
		elif nd.is_in_group("hd2d_pier_piling"):
			pilings += 1
		elif nd.is_in_group("hd2d_cargo_barrel"):
			barrels += 1
		elif nd.name.begins_with("MossyBasaltBoulder_"):
			mossy_boulders += 1
		elif nd.name.begins_with("SlopedPebbleBank_"):
			pebble_banks += 1
		elif nd.name == "BasaltHavenHarborFerry":
			ferry_found = true
		elif nd.name == "FerryBoardingGangplank":
			gangplank_found = true
		elif nd.name == "YachtHullRig":
			yacht_cnt += 1
		elif nd.name == "PixelWaterWakeRipples":
			wake_cnt += 1
		if nd is MeshInstance3D:
			var mat := (nd as MeshInstance3D).material_override
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null:
				if (mat as StandardMaterial3D).texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
					bad_filter += 1
		elif nd is Sprite3D:
			if (nd as Sprite3D).texture_filter != BaseMaterial3D.TEXTURE_FILTER_NEAREST:
				bad_filter += 1
		for ch in nd.get_children():
			stack.append(ch)

	_check(bollards >= 12, "Flush quay & piers lined with cast-iron mooring bollards (%d)" % bollards)
	_check(pilings >= 14, "Vertical wooden pier pilings with foam rings mounted (%d)" % pilings)
	_check(barrels >= 3, "Harbor Hall northeast wooden cargo barrels mounted (%d)" % barrels)
	_check(mossy_boulders >= 4 and pebble_banks >= 1, "Northern cove boulder & pebble shoreline softening mounted (boulders=%d banks=%d)" % [mossy_boulders, pebble_banks])
	_check(ferry_found and gangplank_found, "Harbor Ferry & flush boarding gangplank mounted")
	_check(yacht_cnt >= 2 and wake_cnt >= 3, "Coastal yachts (%d) & animated hull wakes (%d) mounted" % [yacht_cnt, wake_cnt])
	_check(bad_filter == 0, "Strict TEXTURE_FILTER_NEAREST across all 3D meshes & sprites", "bad_filter=%d" % bad_filter)

	# Verify Harbor Sailor NPC staged cleanly on Northern Boarding Pier
	var sailor := zone.ysort_entities.get_node_or_null("TideglassPierSailor") as Node2D
	_check(sailor != null and sailor.position.x >= 708.0 and sailor.position.x <= 748.0 and sailor.position.y >= 210.0 and sailor.position.y <= 252.0,
		"Harbor Sailor NPC staged cleanly on Northern Boarding Pier",
		"pos=%s" % [str(sailor.position) if sailor != null else "null"])

	# Real 2D Physics Boardwalk -> Pier Walkability Verification (ZERO invisible seawall blocker!)
	var player := zone.player
	_check(is_instance_valid(player), "OverworldPlayer active in Tideglass Cove")
	if is_instance_valid(player):
		# Test A: Walk east from boardwalk (678, 238) onto Northern Boarding Pier (target x >= 736)
		player.global_position = Vector2(678.0, 238.0)
		await get_tree().physics_frame
		var north_blocked := false
		for _s in range(32):
			var col := player.move_and_collide(Vector2(2.0, 0.0))
			if col != null:
				north_blocked = true
				break
		_check((not north_blocked) and player.global_position.x >= 738.0,
			"Player walks seamlessly from boardwalk onto Northern Boarding Pier (x=%.1f)" % player.global_position.x,
			"blocked=%s x=%.1f" % [str(north_blocked), player.global_position.x])

		# Test B: Walk east from boardwalk (678, 454) onto Southern Ferry Pier (clear of TideglassBasaltFerry terminal at 748,436!)
		player.global_position = Vector2(678.0, 454.0)
		await get_tree().physics_frame
		var south_blocked := false
		var south_blocker := ""
		for _s2 in range(34):
			var col2 := player.move_and_collide(Vector2(2.0, 0.0))
			if col2 != null:
				south_blocked = true
				var cobj := col2.get_collider()
				south_blocker = cobj.name if cobj is Node else str(cobj)
				break
		_check((not south_blocked or south_blocker == "TideglassBasaltFerry") and player.global_position.x >= 722.0,
			"Player walks seamlessly past seawall (x=704) onto Southern Ferry Pier (x=%.1f)" % player.global_position.x,
			"blocked=%s blocker=%s x=%.1f" % [str(south_blocked), south_blocker, player.global_position.x])

		# Test C: Bay water between piers (692, 320) still blocks player cleanly from walking into ocean
		player.global_position = Vector2(692.0, 320.0)
		await get_tree().physics_frame
		var water_blocked := false
		for _s3 in range(16):
			var col3 := player.move_and_collide(Vector2(2.0, 0.0))
			if col3 != null:
				water_blocked = true
				break
		_check(water_blocked, "Harbor bay water between piers still properly blocks walking off seawall")

		# Stage player cleanly at the coastal harbor vantage matching 66a framing (Harbor Hall + Boardwalk + Pier + Ferry + Yacht!)
		var vantage_2d := Vector2(636.0, 272.0)
		player.global_position = vantage_2d
		player.facing_dir = Vector2.RIGHT
		if is_instance_valid(zone.follower):
			zone.follower.global_position = vantage_2d + Vector2(-24.0, 4.0)

	await _wait_frames(22)
	if is_instance_valid(stage._e_keycap_3d):
		stage._e_keycap_3d.visible = false
	if is_instance_valid(stage.camera):
		stage.set_process(false)
		var p3 := Vector3(636.0 / 16.0, 0.55, 272.0 / 16.0)
		stage.camera.position += Vector3(4.2, 4.2, 6.2)
		stage.camera.look_at(p3 + Vector3(3.4, 0.45, -3.4), Vector3.UP)
		await _wait_frames(4)

	await RenderingServer.frame_post_draw
	var img_a := get_viewport().get_texture().get_image()
	var err_a := img_a.save_png(OUT_75A)
	_check(err_a == OK, "Saved 75a_tideglass_harbor_polish.png (%dx%d)" % [img_a.get_width(), img_a.get_height()])

	zone.queue_free()
	await _wait_frames(4)


func _verify_and_capture_summary() -> void:
	# First verify outside battle still displays "NONE — [F] EQUIP"
	var sum_free := CreatureSummaryPopup.new()
	sum_free.setup(0, null, false, false)
	add_child(sum_free)
	await _wait_frames(4)
	var f_rel := sum_free.find_child("SummaryHeldRelicName", true, false) as Label
	_check(f_rel != null and f_rel.text == "NONE — [F] EQUIP",
		"Outside battle Held Relic still displays 'NONE — [F] EQUIP'",
		f_rel.text if f_rel else "null")
	sum_free.queue_free()
	await _wait_frames(3)

	# Now verify STATUS: BATTLE LOCKED displays clean "NONE" (zero dead [F] EQUIP prompt!)
	var sum_locked := CreatureSummaryPopup.new()
	sum_locked.setup(0, null, false, true)
	add_child(sum_locked)
	await _wait_frames(6)

	var l_rel := sum_locked.find_child("SummaryHeldRelicName", true, false) as Label
	var l_foot := sum_locked.find_child("SummaryHeldRelicFooter", true, false) as Label
	var l_prompt := sum_locked.find_child("SummaryFooterPromptLabel", true, false) as Label
	var l_col: Color = l_rel.get_theme_color("font_color") if l_rel != null else Color.WHITE

	_check(l_rel != null and l_rel.text == "NONE",
		"Battle-locked Held Relic displays clean 'NONE' (no dead [F] EQUIP prompt)",
		"text=%s" % [l_rel.text if l_rel else "null"])
	_check(l_col == Color("#6A6256"),
		"Battle-locked 'NONE' label retains subtle dimmed styling",
		"col=%s" % str(l_col))
	_check(l_foot != null and l_foot.text == "STATUS: BATTLE LOCKED",
		"Battle-locked footer displays 'STATUS: BATTLE LOCKED'",
		l_foot.text if l_foot else "null")
	_check(l_prompt != null and not l_prompt.text.contains("[F] EQUIP"),
		"Bottom footer omits '[F] EQUIP' while battle-locked",
		l_prompt.text if l_prompt else "null")

	# Confirm [F] key does nothing while battle-locked
	var ev_f := InputEventKey.new()
	ev_f.keycode = KEY_F
	ev_f.physical_keycode = KEY_F
	ev_f.pressed = true
	sum_locked._unhandled_input(ev_f)
	await _wait_frames(2)
	_check(not is_instance_valid(sum_locked._relic_modal), "[F] does not open Relic Picker while battle-locked")

	await RenderingServer.frame_post_draw
	var img_b := get_viewport().get_texture().get_image()
	var err_b := img_b.save_png(OUT_75B)
	_check(err_b == OK, "Saved 75b_summary_battle_locked_fix.png (%dx%d)" % [img_b.get_width(), img_b.get_height()])

	sum_locked.queue_free()
	await _wait_frames(2)
