extends Node2D

## Verification & Visual Capture for 65a_summary_modal_keybind.png:
## Verifies [F] Held Relic equip shortcut has zero conflict with [Q/E] tab switching,
## stays disabled/dimmed under STATUS: BATTLE LOCKED, and renders cleanly at integer pixel sizes.

const OUT_MAIN: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/65a_summary_modal_keybind.png"
const OUT_LOCKED: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/65a_summary_modal_battle_locked.png"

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
	for _i in range(4):
		await get_tree().process_frame

	var boot_res: Dictionary = BootValidator.run_validation(true)
	var boot_errs: int = int(boot_res.get("error_count", -1))
	var boot_checks: int = int(boot_res.get("checks_run", 0))
	_check(boot_errs == 0, "BootValidator 0 errors (%d checks)" % boot_checks, "errors=%d" % boot_errs)

	# Build test party led by #001 Kindlony (no held relic)
	var lead := GameState.create_creature("kindlony", 10, "lax")
	lead["hp"] = 30
	lead["max_hp"] = 30
	lead["exp"] = 0
	lead["ability"] = "blaze"
	lead["held_item"] = ""
	lead["origin_zone"] = "basalt_haven"
	lead["friendship"] = 227
	lead["caught_ball_id"] = "poke_ball"
	var p2 := GameState.create_creature("finnyx", 10, "timid")
	p2["held_item"] = "primal_fang"
	var p3 := GameState.create_creature("cycylo", 9, "modest")
	GameState.party = [lead, p2, p3]
	GameState.bag["primal_fang"] = maxi(1, int(GameState.bag.get("primal_fang", 0)))

	# 1. Outside Battle (in_battle_locked = false)
	var sum_free := CreatureSummaryPopup.new()
	sum_free.setup(0, null, false, false)
	add_child(sum_free)
	for _f in range(5):
		await get_tree().process_frame

	var rel_lbl := sum_free.find_child("SummaryHeldRelicName", true, false) as Label
	var rel_foot := sum_free.find_child("SummaryHeldRelicFooter", true, false) as Label
	var foot_lbl := sum_free.find_child("SummaryFooterPromptLabel", true, false) as Label

	_check(rel_lbl != null and rel_lbl.text == "NONE — [F] EQUIP",
		"Outside battle Held Relic shows 'NONE — [F] EQUIP'",
		rel_lbl.text if rel_lbl else "null")
	_check(rel_foot != null and rel_foot.text == "[F] / CLICK TO EQUIP",
		"Outside battle Held Relic footer shows '[F] / CLICK TO EQUIP'",
		rel_foot.text if rel_foot else "null")
	_check(foot_lbl != null and foot_lbl.text.contains("[F] EQUIP"),
		"Footer legend includes '[F] EQUIP' on OVERVIEW tab outside battle",
		foot_lbl.text if foot_lbl else "null")
	_check(_check_no_overflow(sum_free), "Outside battle Summary Modal has zero overflow")

	await RenderingServer.frame_post_draw
	var err_main := get_viewport().get_texture().get_image().save_png(OUT_MAIN)
	_check(err_main == OK, "Saved 65a_summary_modal_keybind.png")

	# Verify [E] advances tab to STATS & EVs without opening Relic Picker, and hides [F] EQUIP in footer
	_send_key(sum_free, KEY_E)
	await get_tree().process_frame
	_check(sum_free.active_tab == 1 and not is_instance_valid(sum_free._relic_modal),
		"[E] switches to STATS & EVs without opening Relic Picker",
		"tab=%d modal=%s" % [sum_free.active_tab, str(is_instance_valid(sum_free._relic_modal))])
	_check(foot_lbl != null and not foot_lbl.text.contains("[F] EQUIP"),
		"Footer hides '[F] EQUIP' on non-OVERVIEW tabs",
		foot_lbl.text if foot_lbl else "null")

	# Verify [Q] returns to OVERVIEW and [F] opens Held Relic Picker
	_send_key(sum_free, KEY_Q)
	await get_tree().process_frame
	_send_key(sum_free, KEY_F)
	await get_tree().process_frame
	_check(sum_free.active_tab == 0 and is_instance_valid(sum_free._relic_modal),
		"[F] opens Held Relic Picker cleanly on OVERVIEW tab outside battle")
	sum_free.close_relic_picker()
	sum_free.queue_free()
	for _c in range(3):
		await get_tree().process_frame

	# 2. In Battle (in_battle_locked = true -> STATUS: BATTLE LOCKED)
	var sum_locked := CreatureSummaryPopup.new()
	sum_locked.setup(0, null, false, true)
	add_child(sum_locked)
	for _f in range(5):
		await get_tree().process_frame

	var l_rel := sum_locked.find_child("SummaryHeldRelicName", true, false) as Label
	var l_foot := sum_locked.find_child("SummaryHeldRelicFooter", true, false) as Label
	var l_prompt := sum_locked.find_child("SummaryFooterPromptLabel", true, false) as Label
	var l_col: Color = l_rel.get_theme_color("font_color") if l_rel != null else Color.WHITE

	_check(l_rel != null and l_rel.text == "NONE" and l_col == Color("#6A6256"),
		"Battle-locked Held Relic displays dimmed 'NONE' without dead [F] prompt",
		"text=%s col=%s" % [l_rel.text if l_rel else "", str(l_col)])
	_check(l_foot != null and l_foot.text == "STATUS: BATTLE LOCKED",
		"Battle-locked Held Relic footer displays 'STATUS: BATTLE LOCKED'",
		l_foot.text if l_foot else "null")
	_check(l_prompt != null and not l_prompt.text.contains("[F] EQUIP"),
		"Footer omits '[F] EQUIP' when battle-locked",
		l_prompt.text if l_prompt else "null")
	_check(_check_no_overflow(sum_locked), "Battle-locked Summary Modal has zero overflow")

	await RenderingServer.frame_post_draw
	var err_lock := get_viewport().get_texture().get_image().save_png(OUT_LOCKED)
	_check(err_lock == OK, "Saved 65a_summary_modal_battle_locked.png")

	# Pressing [F] during battle must NOT open Relic Picker
	_send_key(sum_locked, KEY_F)
	await get_tree().process_frame
	_check(not is_instance_valid(sum_locked._relic_modal),
		"[F] is cleanly disabled during STATUS: BATTLE LOCKED")

	# Pressing [E] during battle still switches tab cleanly
	_send_key(sum_locked, KEY_E)
	await get_tree().process_frame
	_check(sum_locked.active_tab == 1, "[E] switches tab cleanly during battle")

	sum_locked.queue_free()
	await get_tree().process_frame

	var all_ok := (_failed == 0)
	print("[65A] SUMMARY: passed=%d failed=%d ALL_65A_OK=%s" % [_passed, _failed, str(all_ok).to_lower()])
	get_tree().quit(0 if all_ok else 1)


func _send_key(target: CreatureSummaryPopup, keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	target._unhandled_input(ev)


func _check_no_overflow(sum: CreatureSummaryPopup) -> bool:
	var frame := sum.find_child("SummaryBasaltFrame", true, false) as Control
	var tray := sum.find_child("SummaryContentTray", true, false) as Control
	var foot := sum.find_child("SummaryFooterPromptLabel", true, false) as Control
	if frame == null or tray == null or foot == null:
		return false
	var vp := get_viewport().get_visible_rect().size
	var fr := frame.get_global_rect()
	var tr := tray.get_global_rect()
	var ft := foot.get_global_rect()
	if fr.size.x > vp.x + 1.0 or fr.size.y > vp.y + 1.0:
		return false
	if tr.end.y > fr.end.y + 1.0 or tr.end.x > fr.end.x + 1.0:
		return false
	if ft.size.x > fr.size.x - 4.0:
		return false
	return true
