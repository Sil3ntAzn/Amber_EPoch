extends Node

## Verification & Visual Capture Harness for Task 76c:
## Overhaul of Clunky Vending Machine UI (VendingMachineUI.tscn / vending_machine_ui.gd).
## Verifies:
##  1. BootValidator (0 errors)
##  2. Tideglass Cove live HD-2D overworld behind modal with ZERO blurry DOF
##  3. Carved aged-bronze outer frame, gold header + recessed ₽2,650 currency badge,
##     recessed feedback strip with #5CE187 mint-emerald lucky rattle text,
##     3 beveled drink rows with custom 14x14 pixel bottle icons & aligned columns,
##     beveled crimson LEAVE MACHINE [ESC] button, and zero text clipping
##  4. Smooth [WASD] row selection, [ENTER] item dispensing & wallet deduction, and [ESC] close
##  5. Captures _visual_check/76c_vending_machine_polish.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/76c_vending_machine_polish.png"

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


func _send_key(kc: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = true
	get_viewport().push_input(ev)


func _ready() -> void:
	await _wait_frames(2)

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var boot_errs: int = int(rep.get("error_count", 999))
	_check(boot_errs == 0, "BootValidator 0 errors (%d checks)" % int(rep.get("checks_run", 0)), "errors=%d" % boot_errs)

	GameState.reset_for_new_game(false)
	GameState.trainer_name = "AURORA"
	GameState.select_starter("kindlony", false)
	# Start at ₽2,950 so forced lucky Volcanic Soda Pop dispense (₽300) leaves exact ₽2,650!
	GameState.currency = 2950
	GameState.wallet = 2950
	GameState.bag["fresh_water"] = 0
	GameState.bag["soda_pop"] = 0
	GameState.bag["amber_lemonade"] = 0
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)
	if TimeOfDayManager != null and TimeOfDayManager.has_method("set_world_time"):
		TimeOfDayManager.call("set_world_time", 11.4, true)

	# 2. Load Tideglass Cove live overworld (zero blurry DOF)
	var tc_ps := ResourceLoader.load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene
	var zone := tc_ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(12)

	var dof_zero := false
	if is_instance_valid(zone.hd2d_stage) and is_instance_valid(zone.hd2d_stage._world_env):
		var attrs := zone.hd2d_stage._world_env.camera_attributes
		if attrs is CameraAttributesPractical:
			var cap := attrs as CameraAttributesPractical
			dof_zero = (not cap.dof_blur_far_enabled) and (not cap.dof_blur_near_enabled) and cap.dof_blur_amount <= 0.001
	_check(dof_zero, "Tideglass Cove overworld behind VendingMachineUI has ZERO blurry DOF")

	# Verify VendingMachineUI.tscn loads cleanly as well
	var vm_ps := ResourceLoader.load("res://ui/VendingMachineUI.tscn") as PackedScene
	_check(vm_ps != null, "VendingMachineUI.tscn loads cleanly")

	# 3. Open Clunky Vending Machine via GagEncounterManager
	var vm: CanvasLayer = GagEncounterManager.open_lucky_vending_machine(zone.player, "Tideglass Cove")
	_check(is_instance_valid(vm) and vm.has_method("apply_dispense_result"), "open_lucky_vending_machine mounts VendingMachineUI")
	await get_tree().create_timer(0.24, true).timeout
	await _wait_frames(4)

	# Trigger a forced lucky bonus dispense of Volcanic Soda Pop (₽2,950 -> ₽2,650, +2 soda_pop)
	var bonus_res := GagEncounterManager.purchase_vending_drink("soda_pop", 1)
	_check(bool(bonus_res.get("ok", false)) and bool(bonus_res.get("got_bonus", false)) and int(GameState.bag.get("soda_pop", 0)) == 2,
		"Lucky rattle dispenses Volcanic Soda Pop + 1 FREE BONUS (bag=%d, wallet=₽%d)" % [int(GameState.bag.get("soda_pop", 0)), GameState.wallet])
	await get_tree().create_timer(0.22, true).timeout
	await _wait_frames(4)

	# Verify all visual structure, mint-emerald feedback text, 3 bottle icons, and Row 1 selection!
	var w_lbl := vm.find_child("VendingWalletLabel", true, false) as Label
	var s_lbl := vm.find_child("VendingStatusLabel", true, false) as Label
	var b0 := vm.find_child("VendingBtn_fresh_water", true, false) as Button
	var b1 := vm.find_child("VendingBtn_soda_pop", true, false) as Button
	var b2 := vm.find_child("VendingBtn_amber_lemonade", true, false) as Button
	var cbtn := vm.find_child("VendingCloseButton", true, false) as Button

	_check(w_lbl != null and w_lbl.text == "₽2,650", "Recessed currency badge displays '₽2,650'", w_lbl.text if w_lbl else "null")
	var s_col: Color = s_lbl.get_theme_color("font_color") if s_lbl != null else Color.WHITE
	_check(s_lbl != null and s_lbl.text.contains("CLANG!") and s_col == Color("#5CE187"),
		"Feedback strip shows lucky rattle message in mint-emerald (#5CE187)",
		"txt='%s' col=%s" % [s_lbl.text if s_lbl else "", str(s_col)])

	var bottle_icons_ok := true
	for b in [b0, b1, b2]:
		var ico := b.find_child("DrinkBottleIcon", true, false) as TextureRect if b != null else null
		if ico == null or ico.texture == null or ico.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			bottle_icons_ok = false
	_check(bottle_icons_ok, "All 3 drink rows display crisp TEXTURE_FILTER_NEAREST pixel-art bottle icons")

	var ptr0 := b0.find_child("DrinkPointer", true, false) as TextureRect if b0 != null else null
	var ptr1 := b1.find_child("DrinkPointer", true, false) as TextureRect if b1 != null else null
	var ptr2 := b2.find_child("DrinkPointer", true, false) as TextureRect if b2 != null else null
	_check(get_viewport().gui_get_focus_owner() == b0 and ptr0 != null and ptr0.modulate.a > 0.9,
		"Row 1 (Fresh Water) is focused with golden ▸ selection pointer")

	# Check zero vertical text clipping across all labels
	var clipped := 0
	var stack: Array[Node] = [vm]
	while not stack.is_empty():
		var nd: Node = stack.pop_back() as Node
		if nd is Label:
			var l := nd as Label
			if l.is_visible_in_tree() and not l.text.is_empty() and l.size.y > 2.0:
				if l.size.y + 1.5 < l.get_combined_minimum_size().y:
					clipped += 1
		for ch in nd.get_children():
			stack.append(ch)
	_check(clipped == 0, "VendingMachineUI has zero vertical text clipping", "clipped=%d" % clipped)

	# Capture 76c_vending_machine_polish.png!
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT_PATH)
	_check(err == OK, "Saved 76c_vending_machine_polish.png (%dx%d)" % [img.get_width(), img.get_height()])

	# 4. Verify [WASD] row selection, [ENTER] dispensing, and [ESC] close!
	_send_key(KEY_S)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == b1 and ptr1.modulate.a > 0.9 and ptr0.modulate.a < 0.1,
		"[S] moves focus cleanly to Row 2 (Volcanic Soda Pop) and shifts golden pointer")

	_send_key(KEY_S)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == b2 and ptr2.modulate.a > 0.9 and ptr1.modulate.a < 0.1,
		"[S] moves focus cleanly to Row 3 (Cycad Lemonade) and shifts golden pointer")

	var wallet_before_lem := GameState.wallet
	var lem_before := int(GameState.bag.get("amber_lemonade", 0))
	_send_key(KEY_ENTER)
	await _wait_frames(3)
	var lem_after := int(GameState.bag.get("amber_lemonade", 0))
	_check(GameState.wallet == wallet_before_lem - 350 and lem_after >= lem_before + 1,
		"[ENTER] dispenses Cycad Lemonade cleanly (₽%d -> ₽%d, bag+%d)" % [wallet_before_lem, GameState.wallet, lem_after - lem_before])

	_send_key(KEY_S)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == cbtn and ptr2.modulate.a < 0.1,
		"[S] moves focus cleanly to LEAVE MACHINE [ESC] button")

	_send_key(KEY_W)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == b2, "[W] returns focus cleanly to Cycad Lemonade")

	_send_key(KEY_ESCAPE)
	await _wait_frames(4)
	_check(not is_instance_valid(GagEncounterManager._active_vending_layer), "[ESC] cleanly closes VendingMachineUI")

	zone.queue_free()
	await _wait_frames(3)

	var all_ok := (_failed == 0)
	print("[76C] SUMMARY: passed=%d failed=%d ALL_76C_OK=%s" % [_passed, _failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)
