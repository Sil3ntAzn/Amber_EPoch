extends Node

## Verification & Visual Capture Harness for Task 68:
##  1. BootValidator (0 errors)
##  2. Overhauled Weathered-Timber & Aged-Bronze Town Notice Board Modal:
##     - Zero UI clipping inside 384x240 viewport & zero HUD bleed (LURE/REPEL hidden while open)
##     - 26x26 golden-amber logarithmic Ammonite crest, pinned LOCAL TIP & BULLETIN placards
##     - Isolated brass-tacked Help-Desk Card ("KILN CHECK: BRING THE HEAT!"), stitched emerald
##       [READY TO CLAIM!] ribbon, official Pokédollar currency (₽600 + Pokédollar coin icon),
##       chunky beveled CTA button, 5 interactive Town Directory facility buttons, exact footer copy
##  3. Active claim-state GPU screenshot -> _visual_check/68a_notice_board_pokedollars.png
##  4. Interactive Arrow-Key directory inspection, [SPACE] reward claim (+₽600 & +3 Heavy Ball),
##     and [ESC] smooth fade/scale dismissal + HUD restoration.

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/68a_notice_board_pokedollars.png"


func _ready() -> void:
	await get_tree().process_frame
	var all_ok := true

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	print("[68_VERIFY] BootValidator errors=%d checks=%d" % [errs.size(), int(rep.get("checks_run", 0))])
	if not errs.is_empty():
		all_ok = false
		for e in errs:
			print("[68_VERIFY] BOOT_ERR: %s" % str(e))

	# 2. Prepare Basalt Haven scene with Fire-type Kindlony ready to claim KILN CHECK!
	GameState.trainer_name = "Aurora"
	GameState.pok_dollars = 2450
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag("mq_completed_mq_basalt_forge_heat", false, false)
	GameState.set_flag("mq_accepted_mq_basalt_forge_heat", false, false)
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 14))
	GameState.party.append(GameState.create_creature("tricerock", 12))
	GameState.bag["heavy_ball"] = 0
	GameState.active_lure_steps = 150
	GameState.active_repel_steps = 100
	GameState.current_zone_id = "basalt_haven"
	GameState.current_overworld_weather = GameState.Weather.NONE
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(12.5, true)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear", true, false)

	var basalt_ps := ResourceLoader.load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var zone := basalt_ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(12)
	GameState.current_overworld_weather = GameState.Weather.NONE
	if zone.has_method("_refresh_ecosystem_hud_pills"):
		zone.call("_refresh_ecosystem_hud_pills")
	if is_instance_valid(zone.player):
		zone.player.global_position = Vector2(352.0, 326.0)
		zone.player.set_facing(Vector2.UP)
	if is_instance_valid(zone.follower):
		zone.follower.global_position = Vector2(326.0, 326.0)
	await _wait_frames(8)

	var eco_box := zone.find_child("EcosystemStatusPills", true, false) as Control
	var board := zone.ysort_entities.get_node_or_null("TownNoticeBoard") as TownNoticeBoard
	if board == null:
		print("[68_VERIFY] FAIL: TownNoticeBoard not found")
		get_tree().quit(1)
		return

	# 3. Open Basalt Haven Town Notice Board and allow open tween (0.14s) to settle completely
	board.interact(zone.player)
	await get_tree().create_timer(0.24).timeout
	await _wait_frames(4)

	var modal := board._modal_layer
	var frame := modal.find_child("NoticeBoardFrame", true, false) as Control if is_instance_valid(modal) else null
	var rect := frame.get_global_rect() if is_instance_valid(frame) else Rect2()
	var bounds_ok := is_instance_valid(frame) and rect.position.x >= 0.0 and rect.position.y >= 0.0 and rect.end.x <= 384.0 and rect.end.y <= 240.0

	var title_lbl := modal.find_child("BoardTitleLabel", true, false) as Label
	var sub_lbl := modal.find_child("BoardSubtitleLabel", true, false) as Label
	var crest_tr := modal.find_child("HeaderCrestIcon", true, false) as TextureRect
	var tip_strip := modal.find_child("LocalTipPlacard", true, false) as Control
	var bul_strip := modal.find_child("TownBulletinPlacard", true, false) as Control
	var ribbon_lbl := modal.find_child("QuestStatusRibbonLabel", true, false) as Label
	var pd_lbl := modal.find_child("RewardPokedollarChip_Label", true, false) as Label
	var pd_icon := modal.find_child("RewardPokedollarChip_Icon", true, false) as TextureRect
	var cta_btn := modal.find_child("HelpDeskCTAButton", true, false) as Button
	var foot_lbl := modal.find_child("BoardFooterLabel", true, false) as Label
	var pills_box := modal.find_child("FacilityPillsContainer", true, false) as HBoxContainer

	var fac_labels: Array[String] = []
	var all_fac_buttons := true
	if is_instance_valid(pills_box):
		for ch in pills_box.get_children():
			if not (ch is Button):
				all_fac_buttons = false
			for sl in ch.find_children("*", "Label", true, false):
				fac_labels.append((sl as Label).text)

	var hud_hidden_ok := (not is_instance_valid(eco_box)) or (not eco_box.visible)
	var crest_ok := is_instance_valid(crest_tr) and crest_tr.texture != null and crest_tr.texture.get_width() == 26
	var pd_ok := is_instance_valid(pd_lbl) and pd_lbl.text == "₽600" and is_instance_valid(pd_icon) and pd_icon.texture != null
	var ui_ok := (
		bounds_ok
		and hud_hidden_ok
		and crest_ok
		and is_instance_valid(tip_strip) and is_instance_valid(bul_strip)
		and is_instance_valid(title_lbl) and title_lbl.text == "BASALT HAVEN — TOWN NOTICE BOARD"
		and is_instance_valid(sub_lbl) and sub_lbl.text == "Southwest Harbor & Apricorn Smithy"
		and is_instance_valid(ribbon_lbl) and ribbon_lbl.text == "[READY TO CLAIM!]"
		and pd_ok
		and is_instance_valid(cta_btn) and cta_btn.text == "[SPACE] TURN IN & CLAIM REWARD"
		and is_instance_valid(foot_lbl) and foot_lbl.text == "[SPACE] REQUEST ACTION  ·  [E / ESC] CLOSE"
		and all_fac_buttons
		and fac_labels == ["LAB", "MED-BAY", "SMITHY", "FERRY", "AMBERBOX"]
	)
	print("[68_VERIFY] UI Check rect=%s bounds_ok=%s crest_ok=%s pd='%s' fac=%s ui_ok=%s" % [
		str(rect), str(bounds_ok), str(crest_ok), pd_lbl.text if is_instance_valid(pd_lbl) else "", str(fac_labels), str(ui_ok)
	])
	if not ui_ok:
		all_ok = false

	# Capture fresh active claim-state screenshot!
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var save_err := img.save_png(OUT_PATH)
	print("[68_VERIFY] Saved %s (err=%d size=%dx%d)" % [OUT_PATH.get_file(), save_err, img.get_width(), img.get_height()])
	if save_err != OK:
		all_ok = false

	# 4. Verify Left/Right Arrow Key Town Directory Facility Inspection
	board._lockout = 0.0
	var right_ev := InputEventKey.new()
	right_ev.keycode = KEY_RIGHT
	right_ev.pressed = true
	board._unhandled_input(right_ev)
	board._unhandled_input(right_ev)
	await _wait_frames(2)
	var inspect_banner := modal.find_child("FacilityInspectBanner", true, false) as Control
	var inspect_lbl := modal.find_child("FacilityInspectLabel", true, false) as Label
	var dir_nav_ok := (
		modal.get_selected_facility_index() == 1
		and is_instance_valid(inspect_banner) and inspect_banner.visible
		and is_instance_valid(inspect_lbl) and inspect_lbl.text.contains("MED-BAY")
	)
	print("[68_VERIFY] DirectoryNav idx=%d visible=%s txt='%s' ok=%s" % [
		modal.get_selected_facility_index(),
		str(is_instance_valid(inspect_banner) and inspect_banner.visible),
		inspect_lbl.text if is_instance_valid(inspect_lbl) else "",
		str(dir_nav_ok),
	])
	if not dir_nav_ok:
		all_ok = false

	# 5. Verify [SPACE] Claim Flow: +₽600 Pokédollars + 3x Heavy Ball + Completed Status
	var pd_before := GameState.pok_dollars
	var balls_before := int(GameState.bag.get("heavy_ball", 0))
	board._lockout = 0.0
	var space_ev := InputEventKey.new()
	space_ev.keycode = KEY_SPACE
	space_ev.pressed = true
	board._unhandled_input(space_ev)
	await _wait_frames(4)
	var pd_after := GameState.pok_dollars
	var balls_after := int(GameState.bag.get("heavy_ball", 0))
	var post_state := board.get_micro_quest_state()
	var flash_lbl := board._modal_layer.find_child("HelpDeskStatusFlash", true, false) as Label if is_instance_valid(board._modal_layer) else null
	var claim_ok := (
		pd_after == pd_before + 600
		and balls_after == balls_before + 3
		and post_state == "completed"
		and is_instance_valid(flash_lbl) and flash_lbl.text.contains("₽600")
	)
	print("[68_VERIFY] ClaimFlow pd=%d->%d heavy_ball=%d->%d state=%s flash='%s' ok=%s" % [
		pd_before, pd_after, balls_before, balls_after, post_state,
		flash_lbl.text if is_instance_valid(flash_lbl) else "", str(claim_ok)
	])
	if not claim_ok:
		all_ok = false

	# 6. Verify [ESC] Smooth Dismissal & Overworld HUD Restoration
	board._lockout = 0.0
	var esc_ev := InputEventKey.new()
	esc_ev.keycode = KEY_ESCAPE
	esc_ev.pressed = true
	board._unhandled_input(esc_ev)
	await get_tree().create_timer(0.20).timeout
	await _wait_frames(4)
	var close_ok := (not TownNoticeBoard.is_any_open()) and (not is_instance_valid(eco_box) or eco_box.visible)
	print("[68_VERIFY] CloseFlow open=%s eco_restored=%s ok=%s" % [
		str(TownNoticeBoard.is_any_open()), str(not is_instance_valid(eco_box) or eco_box.visible), str(close_ok)
	])
	if not close_ok:
		all_ok = false

	zone.queue_free()
	await _wait_frames(2)

	print("[68_VERIFY] ALL_68_OK=%s" % str(all_ok))
	get_tree().quit(0 if all_ok else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
