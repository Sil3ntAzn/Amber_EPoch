extends Node2D

## Visual capture & 4-tab layout + BootValidator verification for 55a_summary_modal_b2w2_overhaul.png.

const OUT_OVERVIEW: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/55a_summary_modal_b2w2_overhaul.png"
const SCRATCH_DIR: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/"


func _ready() -> void:
	await _run()


func _run() -> void:
	for _i in range(4):
		await get_tree().process_frame

	var boot_res: Dictionary = BootValidator.run_validation(true)
	var boot_errs: int = int(boot_res.get("error_count", -1))
	var boot_checks: int = int(boot_res.get("checks_run", 0))
	print("BOOT_VALIDATOR_55A errors=%d checks=%d" % [boot_errs, boot_checks])

	# Build a crisp 3-member party led by #001 KINDLONY Lv.10 (1/3) matching the B2W2 dossier spec
	var lead := GameState.create_creature("kindlony", 10, "lax")
	lead["hp"] = 30
	lead["max_hp"] = 30
	lead["exp"] = 0
	lead["ability"] = "blaze"
	lead["held_item"] = ""
	lead["origin_zone"] = "basalt_haven"
	lead["friendship"] = 227
	lead["caught_ball_id"] = "poke_ball"
	lead["evs"] = { "hp": 32, "atk": 96, "def": 48, "sp_atk": 124, "sp_def": 0, "spd": 84 }

	var p2 := GameState.create_creature("finnyx", 10, "timid")
	p2["held_item"] = "primal_fang"
	p2["friendship"] = 140
	var p3 := GameState.create_creature("cycylo", 9, "modest")
	p3["friendship"] = 185

	GameState.party = [lead, p2, p3]
	if GameState.badges.is_empty():
		GameState.badges = ["basalt_badge"]
	GameState.bag["primal_fang"] = maxi(1, int(GameState.bag.get("primal_fang", 0)))

	var sum := CreatureSummaryPopup.new()
	sum.setup(0, null, false, true)
	add_child(sum)
	for _f in range(6):
		await get_tree().process_frame

	var footer_lbl := sum.find_child("SummaryFooterPromptLabel", true, false) as Label
	var paused_b := sum.find_child("SummaryPausedBadge", true, false)
	var vitals_c := sum.find_child("SummaryVitalsCard", true, false)
	var memo_c := sum.find_child("SummaryTrainerMemoCard", true, false)
	var ab_c := sum.find_child("SummaryAbilityCard", true, false)
	var rel_c := sum.find_child("SummaryHeldRelicCard", true, false)
	var marks_c := sum.find_child("SummaryMarksStrip", true, false)
	var loy_c := sum.find_child("SummaryLoyaltyCard", true, false)
	var cry_b := sum.find_child("SummaryCryButton", true, false)
	var spr_b := sum.find_child("ChangeSpriteButton", true, false)

	var overview_ok := (
		paused_b != null
		and vitals_c != null and memo_c != null and ab_c != null and rel_c != null
		and marks_c != null and loy_c != null and cry_b != null and spr_b != null
		and footer_lbl != null
		and footer_lbl.text == "[Q/E] TAB · [←/→] PARTY · [C] CRY · [S] SPRITE · [ESC] CLOSE"
		and _check_no_overflow(sum)
	)

	await RenderingServer.frame_post_draw
	var err0 := get_viewport().get_texture().get_image().save_png(OUT_OVERVIEW)

	# Verify & capture Tabs 1, 2, 3 in scratch for full visual inspection
	var tab_ok: Array[bool] = [overview_ok, false, false, false]
	var tab_files := ["", "55a_tab1_stats.png", "55a_tab2_moveset.png", "55a_tab3_manage.png"]
	for ti in range(1, 4):
		sum.set_tab(ti)
		for _tf in range(5):
			await get_tree().process_frame
		tab_ok[ti] = _check_no_overflow(sum)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(SCRATCH_DIR + tab_files[ti])

	print("CAPTURE_55A err=%d boot_errs=%d tab0=%s tab1=%s tab2=%s tab3=%s member='%s' lv='%s' cnt='%s'" % [
		err0, boot_errs,
		str(tab_ok[0]), str(tab_ok[1]), str(tab_ok[2]), str(tab_ok[3]),
		sum._member_lbl.text if sum._member_lbl != null else "",
		sum._level_lbl.text if sum._level_lbl != null else "",
		sum._count_lbl.text if sum._count_lbl != null else "",
	])

	sum.queue_free()
	await get_tree().process_frame
	var all_ok := (err0 == OK and boot_errs == 0 and tab_ok[0] and tab_ok[1] and tab_ok[2] and tab_ok[3])
	get_tree().quit(0 if all_ok else 1)


func _check_no_overflow(sum: CreatureSummaryPopup) -> bool:
	var frame := sum.find_child("SummaryBasaltFrame", true, false) as Control
	var tray := sum.find_child("SummaryContentTray", true, false) as Control
	if frame == null or tray == null:
		return false
	var vp := get_viewport().get_visible_rect().size
	var fr := frame.get_global_rect()
	var tr := tray.get_global_rect()
	if fr.size.x > vp.x + 1.0 or fr.size.y > vp.y + 1.0:
		print("OVERFLOW frame=", fr, " vp=", vp)
		return false
	if tr.end.y > fr.end.y + 1.0 or tr.end.x > fr.end.x + 1.0:
		print("OVERFLOW tray=", tr, " frame=", fr)
		return false
	return true
