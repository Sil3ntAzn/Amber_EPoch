extends Node

## Verification & Visual Capture Harness for Task 80:
## Real Reusable Carved Bronze-and-Basalt 9-Slice StyleBoxTexture Refactor of VendingMachineUI.
## Verifies:
##  1. BootValidator (0 errors)
##  2. All 8 PNG assets & .tres StyleBoxTexture resources exist in res://assets/ui/paleo_tech/
##  3. ZERO StyleBoxFlat overrides anywhere inside VendingMachineUI (100% StyleBoxTexture PNGs!)
##  4. Solid carved-bronze header plate + recessed ₽2,650 pill + recessed mint-emerald feedback strip
##  5. Exact integer 2x bottle sprites (22x22), tightened center-left (+HP) spacing,
##     golden ▸ pointer cleanly outside the left bevel, and compact centered LEAVE MACHINE [ESC] button
##  6. Zero blurry DOF on Tideglass Cove behind modal + zero text clipping
##  7. KBM regression test: [W/S] nav, single-charge [ENTER] & [E] buy, ₽0 guard, [ESC] close
##  8. Saves _visual_check/80a_vending_machine_9slice_polish.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/80a_vending_machine_9slice_polish.png"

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
	var rel := InputEventKey.new()
	rel.keycode = kc
	rel.physical_keycode = kc
	rel.pressed = false
	get_viewport().push_input(rel)


func _ready() -> void:
	await _wait_frames(2)

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var boot_errs: int = int(rep.get("error_count", 999))
	_check(boot_errs == 0, "BootValidator 0 errors (%d checks)" % int(rep.get("checks_run", 0)), "errors=%d" % boot_errs)

	# 2. Verify all reusable paleo-tech 9-slice PNGs & StyleBoxTexture .tres resources exist
	var required_stems := [
		"frame_bronze_outer",
		"header_bronze_bar",
		"recessed_slate_pill",
		"plaque_slate_row",
		"plaque_slate_hover",
		"plaque_amber_selected",
		"btn_crimson_bronze",
		"btn_crimson_bronze_focus",
	]
	var assets_ok := true
	var missing_str := ""
	for stem in required_stems:
		var png_p := "res://assets/ui/paleo_tech/%s.png" % stem
		var tres_p := "res://assets/ui/paleo_tech/%s.tres" % stem
		var tex := ResourceLoader.load(png_p) as Texture2D
		var sb := ResourceLoader.load(tres_p) as StyleBoxTexture
		if tex == null or sb == null or sb.texture == null:
			assets_ok = false
			missing_str += stem + " "
	_check(assets_ok, "All 8 reusable paleo_tech 9-slice PNGs & .tres StyleBoxTextures load cleanly", missing_str)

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

	# 3. Load Tideglass Cove live HD-2D overworld (zero blurry DOF)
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

	# 4. Open Clunky Vending Machine via GagEncounterManager
	var vm: CanvasLayer = GagEncounterManager.open_lucky_vending_machine(zone.player, "Tideglass Cove")
	_check(is_instance_valid(vm) and vm.has_method("apply_dispense_result"), "open_lucky_vending_machine mounts VendingMachineUI.tscn")
	await get_tree().create_timer(0.24, true).timeout
	await _wait_frames(4)

	# Trigger forced lucky bonus dispense (₽2,950 -> ₽2,650, +2 soda_pop)
	var bonus_res := GagEncounterManager.purchase_vending_drink("soda_pop", 1)
	_check(bool(bonus_res.get("ok", false)) and bool(bonus_res.get("got_bonus", false)) and GameState.wallet == 2650,
		"Lucky rattle dispenses Volcanic Soda Pop + 1 FREE BONUS (wallet=₽%d)" % GameState.wallet)
	await get_tree().create_timer(0.22, true).timeout
	await _wait_frames(4)

	# 5. Audit ZERO StyleBoxFlat overrides anywhere inside VendingMachineUI!
	var flat_count := 0
	var tex_box_count := 0
	var non_png_count := 0
	var stack: Array[Node] = [vm]
	while not stack.is_empty():
		var nd: Node = stack.pop_back() as Node
		if nd is PanelContainer:
			var sb := (nd as PanelContainer).get_theme_stylebox("panel")
			if sb is StyleBoxFlat:
				flat_count += 1
			elif sb is StyleBoxTexture:
				tex_box_count += 1
				var st := sb as StyleBoxTexture
				if st.texture == null or not st.texture.resource_path.begins_with("res://assets/ui/paleo_tech/"):
					non_png_count += 1
		elif nd is Button:
			for st_name in ["normal", "hover", "focus", "pressed"]:
				var sb := (nd as Button).get_theme_stylebox(st_name)
				if sb is StyleBoxFlat:
					flat_count += 1
				elif sb is StyleBoxTexture:
					tex_box_count += 1
					var st := sb as StyleBoxTexture
					if st.texture == null or not st.texture.resource_path.begins_with("res://assets/ui/paleo_tech/"):
						non_png_count += 1
		for ch in nd.get_children():
			stack.append(ch)
	_check(flat_count == 0 and non_png_count == 0 and tex_box_count >= 18,
		"ZERO StyleBoxFlat overrides; all %d panel/button boxes use paleo_tech PNG StyleBoxTextures" % tex_box_count,
		"flat=%d non_png=%d tex=%d" % [flat_count, non_png_count, tex_box_count])

	# 6. Verify solid bronze header plate, recessed ₽2,650 badge, 2x bottles, tight (+HP) column, pointer, compact close button
	var panel := vm.find_child("VendingMachinePanel", true, false) as PanelContainer
	var hdr_plate := vm.find_child("VendingHeaderPlate", true, false) as PanelContainer
	var w_lbl := vm.find_child("VendingWalletLabel", true, false) as Label
	var s_lbl := vm.find_child("VendingStatusLabel", true, false) as Label
	var b0 := vm.find_child("VendingBtn_fresh_water", true, false) as Button
	var b1 := vm.find_child("VendingBtn_soda_pop", true, false) as Button
	var b2 := vm.find_child("VendingBtn_amber_lemonade", true, false) as Button
	var cbtn := vm.find_child("VendingCloseButton", true, false) as Button

	_check(hdr_plate != null and hdr_plate.size.y >= 20.0,
		"Solid carved-bronze top header bar wraps title & currency pill (h=%.1f)" % (hdr_plate.size.y if hdr_plate else 0.0))
	_check(w_lbl != null and w_lbl.text == "₽2,650", "Recessed currency pill displays '₽2,650'")
	_check(s_lbl != null and s_lbl.text.contains("CLANG!") and s_lbl.get_theme_color("font_color") == Color("#5CE187"),
		"Recessed feedback strip displays lucky bonus in mint-emerald (#5CE187)")

	var bottle_2x_ok := true
	for b in [b0, b1, b2]:
		var ico := b.find_child("DrinkBottleIcon", true, false) as TextureRect
		if ico == null or ico.texture == null or ico.texture.get_width() != 22 or ico.texture.get_height() != 22:
			bottle_2x_ok = false
	_check(bottle_2x_ok, "All 3 drink bottle sprites are exact integer 2x (22x22) nearest-neighbor")

	var ptr0 := b0.find_child("DrinkPointer", true, false) as TextureRect
	var ptr1 := b1.find_child("DrinkPointer", true, false) as TextureRect
	var ptr2 := b2.find_child("DrinkPointer", true, false) as TextureRect
	_check(ptr0 != null and ptr0.position.x < 0.0 and ptr0.modulate.a > 0.9,
		"Golden ▸ pointer sits cleanly outside left bevel of selected row (x=%.1f)" % (ptr0.position.x if ptr0 else 0.0))

	# Verify tightened (+HP) column sits center-left (not stranded at far right!)
	var heal0 := b0.find_child("DrinkHealLabel", true, false) as Label
	var heal_rel_x := (heal0.global_position.x - b0.global_position.x) / maxf(1.0, b0.size.x)
	_check(heal_rel_x >= 0.40 and heal_rel_x <= 0.56,
		"(+50 HP) column sits tightly center-left beside drink names (rel_x=%.2f)" % heal_rel_x,
		"rel_x=%.2f" % heal_rel_x)

	# Verify LEAVE MACHINE [ESC] button is compact & centered (not full width!)
	var close_ratio := cbtn.size.x / maxf(1.0, panel.size.x)
	var panel_cx := panel.global_position.x + panel.size.x * 0.5
	var close_cx := cbtn.global_position.x + cbtn.size.x * 0.5
	_check(close_ratio < 0.56 and absf(panel_cx - close_cx) <= 2.0,
		"LEAVE MACHINE [ESC] is compact & centered (width_ratio=%.2f, center_err=%.1fpx)" % [close_ratio, absf(panel_cx - close_cx)],
		"w=%.1f panel_w=%.1f" % [cbtn.size.x, panel.size.x])

	# Zero text clipping check
	var clipped := 0
	var stack2: Array[Node] = [vm]
	while not stack2.is_empty():
		var nd: Node = stack2.pop_back() as Node
		if nd is Label:
			var l := nd as Label
			if l.is_visible_in_tree() and not l.text.is_empty() and l.size.y > 2.0:
				if l.size.y + 1.5 < l.get_combined_minimum_size().y:
					clipped += 1
		for ch in nd.get_children():
			stack2.append(ch)
	_check(clipped == 0, "Zero vertical text clipping across entire VendingMachineUI", "clipped=%d" % clipped)

	# 7. Capture 80a_vending_machine_9slice_polish.png!
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT_PATH)
	_check(err == OK, "Saved 80a_vending_machine_9slice_polish.png (%dx%d)" % [img.get_width(), img.get_height()])

	# 8. KBM Regression Check (single-charge [ENTER] & [E], [W/S], ₽0 guard, [ESC])
	_send_key(KEY_S)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == b1 and ptr1.modulate.a > 0.9 and ptr0.modulate.a < 0.1,
		"[S] moves focus & golden pointer to Row 2 (Volcanic Soda Pop)")

	_send_key(KEY_S)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == b2 and ptr2.modulate.a > 0.9,
		"[S] moves focus & golden pointer to Row 3 (Cycad Lemonade)")

	var w_before_enter := GameState.wallet
	var lem_before := int(GameState.bag.get("amber_lemonade", 0))
	_send_key(KEY_ENTER)
	await _wait_frames(3)
	_check(GameState.wallet == w_before_enter - 350 and int(GameState.bag.get("amber_lemonade", 0)) >= lem_before + 1,
		"[ENTER] single-charge dispenses Cycad Lemonade (₽%d -> ₽%d, zero double-buy!)" % [w_before_enter, GameState.wallet],
		"wallet=%d expected=%d" % [GameState.wallet, w_before_enter - 350])

	var w_before_e := GameState.wallet
	_send_key(KEY_E)
	await _wait_frames(3)
	_check(GameState.wallet == w_before_e - 350,
		"[E] single-charge dispenses Cycad Lemonade (₽%d -> ₽%d)" % [w_before_e, GameState.wallet],
		"wallet=%d expected=%d" % [GameState.wallet, w_before_e - 350])

	# ₽0 insufficient funds guard
	GameState.wallet = 0
	GameState.currency = 0
	var bag_before_zero := int(GameState.bag.get("amber_lemonade", 0))
	_send_key(KEY_ENTER)
	await _wait_frames(3)
	_check(GameState.wallet == 0 and int(GameState.bag.get("amber_lemonade", 0)) == bag_before_zero,
		"₽0 insufficient funds blocks purchase cleanly")

	_send_key(KEY_S)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == cbtn and ptr2.modulate.a < 0.1,
		"[S] focuses compact LEAVE MACHINE [ESC] button & hides row pointer")

	_send_key(KEY_W)
	await _wait_frames(2)
	_check(get_viewport().gui_get_focus_owner() == b2, "[W] returns focus cleanly to Cycad Lemonade")

	_send_key(KEY_ESCAPE)
	await _wait_frames(4)
	_check(not is_instance_valid(GagEncounterManager._active_vending_layer), "[ESC] cleanly closes VendingMachineUI")

	zone.queue_free()
	await _wait_frames(3)

	var all_ok := (_failed == 0)
	print("[80A] SUMMARY: passed=%d failed=%d ALL_80A_OK=%s" % [_passed, _failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)
