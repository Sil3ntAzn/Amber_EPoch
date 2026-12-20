extends Node

## Verification & Visual Capture Harness for Task 76:
## Overhaul of Pause / Active Party Menu + Amber Arcade Token Exchange Desk.
## Verifies:
##  1. BootValidator (0 errors)
##  2. Live HD-2D Basalt Haven overworld behind both modals with ZERO blurry DOF
##  3. Pause / Active Party Menu carved bronze/basalt frames, spark icon, 8 carved mini crests,
##     burnished-amber cards/buttons, beveled type pills, [WASD]/[TAB]/[ESC] navigation, zero overflow
##  4. Amber Arcade Token Exchange Desk carved bronze/basalt frame, warm bronze header banner,
##     overlapping bronze-and-cyan gear medallion + hexagonal amber token, recessed balance plaque,
##     burnished-amber/dark-slate token cards, raised bronze keycaps, crimson LEAVE DESK button,
##     [W/S]/[ENTER]/[ESC] navigation & live token purchase!
##  5. Captures 76a_pause_party_menu_polish.png & 76b_amber_arcade_exchange_polish.png.

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const OUT_76A := OUT_DIR + "76a_pause_party_menu_polish.png"
const OUT_76B := OUT_DIR + "76b_amber_arcade_exchange_polish.png"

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


func _send_key(kc: Key, action_override: String = "") -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = true
	if not action_override.is_empty():
		Input.parse_input_event(ev)
	else:
		get_viewport().push_input(ev)


func _check_no_clipping(root: Node, label_ctx: String) -> void:
	var clipped := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var nd: Node = stack.pop_back() as Node
		if nd is Label:
			var l := nd as Label
			if l.is_visible_in_tree() and not l.text.is_empty() and l.size.x > 4.0 and l.size.y > 2.0:
				var min_sz := l.get_combined_minimum_size()
				if l.size.y + 1.5 < min_sz.y:
					clipped += 1
					print("    [CLIP_V] ", label_ctx, " ", l.name, " text='", l.text, "' size=", l.size, " min=", min_sz)
		for ch in nd.get_children():
			stack.append(ch)
	_check(clipped == 0, "%s has zero vertical text clipping" % label_ctx, "clipped=%d" % clipped)


func _ready() -> void:
	await _wait_frames(2)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var boot_errs: int = int(rep.get("error_count", 999))
	_check(boot_errs == 0, "BootValidator 0 errors (%d checks)" % int(rep.get("checks_run", 0)), "errors=%d" % boot_errs)

	# Setup canonical AURORA state matching the visual target
	GameState.reset_for_new_game(false)
	GameState.trainer_name = "AURORA"
	GameState.currency = 17350
	GameState.wallet = 17350
	GameState.game_tokens = 0
	GameState.select_starter("kindlony", false)
	GameState.party[0]["level"] = 18
	GameState.party[0]["hp"] = 20
	GameState.party[0]["max_hp"] = 20
	GameState.party.append(GameState.create_starter_instance("finnyx", 17))
	GameState.party.append(GameState.create_starter_instance("cycylo", 17))
	GameState.complete_apex_trial("trial_01_taro", false)
	GameState.complete_apex_trial("trial_02_mirei", false)
	GameState.complete_apex_trial("trial_03_garrick", false)
	GameState.currency = 17350
	GameState.wallet = 17350
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", 12.2, true)

	# Mount live HD-2D Basalt Haven overworld behind both modals
	var bh_ps := ResourceLoader.load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(12)

	# Verify ZERO blurry DOF on live overworld behind menus
	var dof_zero := false
	if is_instance_valid(bh.hd2d_stage) and is_instance_valid(bh.hd2d_stage._world_env):
		var attrs := bh.hd2d_stage._world_env.camera_attributes
		if attrs is CameraAttributesPractical:
			var cap := attrs as CameraAttributesPractical
			dof_zero = (not cap.dof_blur_far_enabled) and (not cap.dof_blur_near_enabled) and cap.dof_blur_amount <= 0.001
	_check(dof_zero, "Underlying HD-2D overworld has ZERO blurry DOF behind menus")

	# ==========================================================================
	# PART 1: PAUSE & ACTIVE PARTY MENU
	# ==========================================================================
	var pm := bh.find_child("OverworldPauseMenu", true, false) as OverworldPauseMenu
	_check(is_instance_valid(pm), "OverworldPauseMenu found in Basalt Haven")
	if is_instance_valid(pm):
		pm.open_menu()
		await get_tree().create_timer(0.32, true).timeout
		await _wait_frames(5)

		var spark_ico := pm.find_child("ActivePartySparkIcon", true, false) as TextureRect
		_check(spark_ico != null and spark_ico.texture != null, "ACTIVE PARTY header mounts glowing amber 4-point spark icon")

		var crest_row := pm.find_child("CarvedCrestsRow", true, false) as HBoxContainer
		var crest_tex_cnt := 0
		if crest_row != null:
			for ch in crest_row.get_children():
				if ch is TextureRect and (ch as TextureRect).texture != null:
					crest_tex_cnt += 1
		_check(crest_tex_cnt == 8, "Trainer summary replaces flat squares with 8 carved mini Crest icons (%d/8)" % crest_tex_cnt)

		_check_no_clipping(pm, "OverworldPauseMenu")

		# Capture clean default open state (PARTY highlighted in burnished amber + Kindlony lead card!)
		await RenderingServer.frame_post_draw
		var img_a := get_viewport().get_texture().get_image()
		var err_a := img_a.save_png(OUT_76A)
		_check(err_a == OK, "Saved 76a_pause_party_menu_polish.png (%dx%d)" % [img_a.get_width(), img_a.get_height()])

		# Test smooth [WASD] & [TAB] navigation across Command Menu and Active Party cards
		var f0 := get_viewport().gui_get_focus_owner()
		_check(f0 != null and f0.name == "DrawerBtn_party", "Pause Menu focuses PARTY command initially", f0.name if f0 else "null")

		_send_key(KEY_S)
		await _wait_frames(2)
		var f1 := get_viewport().gui_get_focus_owner()
		_check(f1 != null and f1.name == "DrawerBtn_bag", "[S] moves command focus to BAG", f1.name if f1 else "null")

		_send_key(KEY_W)
		await _wait_frames(2)
		var f2 := get_viewport().gui_get_focus_owner()
		_check(f2 != null and f2.name == "DrawerBtn_party", "[W] moves command focus back to PARTY", f2.name if f2 else "null")

		_send_key(KEY_TAB)
		await _wait_frames(2)
		var fp0 := get_viewport().gui_get_focus_owner()
		_check(fp0 != null and fp0.name == "PartyCard_0", "[TAB] switches focus cleanly to Active Party slot 0", fp0.name if fp0 else "null")

		_send_key(KEY_S)
		await _wait_frames(2)
		var fp1 := get_viewport().gui_get_focus_owner()
		_check(fp1 != null and fp1.name == "PartyCard_1", "[S] inside Active Party moves focus cleanly to slot 1", fp1.name if fp1 else "null")

		_send_key(KEY_TAB)
		await _wait_frames(2)
		var fb := get_viewport().gui_get_focus_owner()
		_check(fb != null and fb.name == "DrawerBtn_party", "[TAB] switches focus cleanly back to Command Menu", fb.name if fb else "null")

		_send_key(KEY_ESCAPE)
		await _wait_frames(4)
		_check(not pm.is_menu_open(), "[ESC] cleanly closes Pause Menu")

	await _wait_frames(4)

	# ==========================================================================
	# PART 2: AMBER ARCADE — TOKEN EXCHANGE DESK
	# ==========================================================================
	# Ensure exact ₽17,350 wallet & 0 tokens for crisp comparison screenshot
	GameState.currency = 17350
	GameState.wallet = 17350
	GameState.game_tokens = 0

	var desk := ArcadeTokenDeskPopup.new()
	desk.auto_save_on_purchase = false
	add_child(desk)
	await get_tree().create_timer(0.26, true).timeout
	await _wait_frames(5)

	var med := desk.find_child("PaleoTechTokenMedallion", true, false) as Control
	var hdr_b := desk.find_child("CarvedBronzeHeaderBanner", true, false) as PanelContainer
	_check(med != null and hdr_b != null, "Token Exchange Desk mounts carved-bronze header banner & Paleo-Tech Token Medallion")
	_check_no_clipping(desk, "ArcadeTokenDeskPopup")

	var p0 := desk.find_child("PackageBtn_0", true, false) as Button
	var p1 := desk.find_child("PackageBtn_1", true, false) as Button
	var cbtn := desk.find_child("CloseButton", true, false) as Button
	var arr0 := p0.find_child("SelectionArrow", true, false) as TextureRect if p0 else null
	var arr1 := p1.find_child("SelectionArrow", true, false) as TextureRect if p1 else null

	_check(get_viewport().gui_get_focus_owner() == p0 and arr0 != null and arr0.modulate.a > 0.9 and arr1 != null and arr1.modulate.a < 0.1,
		"50 TOKENS card starts selected with golden arrow visible and 500 TOKENS unselected")

	# Capture Token Exchange Desk screenshot
	await RenderingServer.frame_post_draw
	var img_b := get_viewport().get_texture().get_image()
	var err_b := img_b.save_png(OUT_76B)
	_check(err_b == OK, "Saved 76b_amber_arcade_exchange_polish.png (%dx%d)" % [img_b.get_width(), img_b.get_height()])

	# Verify smooth [W/S] / [ENTER] / [ESC] navigation & live token exchange purchase!
	_send_key(KEY_S)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == p1 and arr1.modulate.a > 0.9 and arr0.modulate.a < 0.1,
		"[S] moves focus cleanly to 500 TOKENS card and shifts golden arrow")

	_send_key(KEY_S)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == cbtn and arr1.modulate.a < 0.1,
		"[S] moves focus cleanly to LEAVE DESK crimson button")

	_send_key(KEY_W)
	await _wait_frames(2)
	_send_key(KEY_W)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == p0, "[W] navigates cleanly back to 50 TOKENS card")

	var bal_before := GameState.currency
	var tok_before := GameState.game_tokens
	_send_key(KEY_ENTER)
	await _wait_frames(3)
	_check(GameState.currency == bal_before - 1000 and GameState.game_tokens == tok_before + 50,
		"[ENTER] purchases 50 TOKENS cleanly (₽%d -> ₽%d, tokens=%d)" % [bal_before, GameState.currency, GameState.game_tokens])

	var closed_state := { "closed": false }
	desk.closed.connect(func() -> void: closed_state["closed"] = true)
	_send_key(KEY_ESCAPE)
	await _wait_frames(3)
	_check(bool(closed_state["closed"]), "[ESC] cleanly closes Token Exchange Desk")

	bh.queue_free()
	await _wait_frames(3)

	var all_ok := (_failed == 0)
	print("[76] SUMMARY: passed=%d failed=%d ALL_76_OK=%s" % [_passed, _failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)
