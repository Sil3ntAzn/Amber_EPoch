extends Node

## Headless Regression Suite: Zero Stuck Auto-Fading Dialogues (v1.5.9)
## Verifies:
##  1. ValenciusLabInterior.show_lab_banner() displays advance caret & dismisses IMMEDIATELY on [Space]/[E]/Click
##     (never traps player frozen for 4.6s waiting for fade!).
##  2. HD2DDialogueBox.show_quick_dialogue() (FlavorProp, AmbientTownCreature, Berry NPCs, Dojo, Posters, TriCore)
##     opens interactive typewriter box, freezes movement cleanly, closes on confirm without auto-fade,
##     and sets post-dialogue cooldown so [E] never immediately re-opens the prop behind it.
##  3. HD2DDialogueBox.attach_dismiss_on_confirm() (GagEncounterManager Ginkgo Echo, FossilDigSpot, Field Banners)
##     respects 140ms open debounce, then dismisses IMMEDIATELY on [E]/[Space]/[Enter]/Click instead of waiting 3-4s.
##  4. ApexObservatory._build_dialogue_hud() keeps ObservatoryDialogueLayer hidden initially so player is never frozen.

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _tick(frames: int = 2) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _wait_sec(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _send_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	Input.parse_input_event(ev)
	await _tick(2)
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	await _tick(2)


func _send_left_click(pos: Vector2 = Vector2(192.0, 192.0)) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)
	await _tick(2)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	Input.parse_input_event(up)
	await _tick(2)


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
		print("  [FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _run_all() -> void:
	print("=== VERIFY DIALOGUE DISMISS & ZERO STUCK AUTO-FADE (v1.5.9) ===")
	await _test_valencius_lab_banner_instant_dismiss()
	await _test_quick_dialogue_and_retrigger_guard()
	await _test_field_banners_press_to_dismiss()
	await _test_apex_observatory_layer_hidden_on_start()

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	if _failed > 0:
		get_tree().quit(1)
	else:
		get_tree().quit(0)


func _test_valencius_lab_banner_instant_dismiss() -> void:
	print("--- [1/4] VALENCIUS LAB BANNER INSTANT DISMISS ---")
	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as ValenciusLabInterior
	add_child(lab)
	await _tick(6)

	var p := lab.find_child("OverworldPlayer", true, false) as OverworldPlayer
	lab.show_lab_banner("PROF. VON VALENCIUS", "Choose any starter Poké Ball on the table!", Color(0.92, 0.76, 0.34), 4.6, "prof_valencius")
	await _tick(2)
	var bp := lab.find_child("LabDialogueBanner", true, false) as Control
	_check(bp != null and bp.visible, "LabDialogueBanner opens visibly on show_lab_banner()")
	_check(MesozoicUIStyle.is_any_dialogue_open(), "LabDialogueBanner registers as active dialogue while visible")

	var t0 := Time.get_ticks_msec()
	await _send_key(KEY_SPACE)
	var elapsed_ms := Time.get_ticks_msec() - t0
	_check(
		bp != null and not bp.visible and elapsed_ms < 1000,
		"Pressing [Space] dismisses LabDialogueBanner immediately (never stuck for 4.6s!)",
		"elapsed=%dms" % elapsed_ms
	)
	_check(
		not MesozoicUIStyle.is_any_dialogue_open() and (p == null or not p.is_dialogue_or_modal_blocking()),
		"Player unfreezes immediately after dismissing LabDialogueBanner"
	)

	# Verify [E] and Left-Click also dismiss immediately!
	lab.show_lab_banner("RIVAL VEX", "Go ahead and pick first—I'll take the apex counter.", Color(1.0, 0.56, 0.24), 4.2, "vex")
	await _tick(2)
	await _send_key(KEY_E)
	_check(bp != null and not bp.visible, "Pressing [E] dismisses Rival Vex lab dialogue immediately")

	lab.show_lab_banner("PREHISTORIC AQUARIUM", "A sleek Coelacanth drifts past glowing amber coral.", Color(0.18, 0.72, 0.80), 3.4)
	await _tick(2)
	await _send_left_click()
	_check(bp != null and not bp.visible, "Left-Clicking dismisses Aquarium lab dialogue immediately")

	lab.queue_free()
	await _tick(4)


func _test_quick_dialogue_and_retrigger_guard() -> void:
	print("--- [2/4] HD2DDialogueBox.show_quick_dialogue & [E] RE-TRIGGER GUARD ---")
	var f1 := (load("res://scenes/interiors/player_house_f1_interior.tscn") as PackedScene).instantiate() as PlayerHouseF1Interior
	f1.auto_trigger_mom_intro = false
	f1.auto_save_on_mom_intro = false
	add_child(f1)
	await _tick(6)

	var p := f1.player
	p.set_movement_locked(false)
	_check(p != null, "PlayerHouseF1 has OverworldPlayer")

	var done_flag := [false]
	var dlg := HD2DDialogueBox.show_quick_dialogue(
		f1,
		"FIELD BOOKSHELF",
		"A weathered Mesozoic Field Guide describing Basalt Haven's fossil strata and amber tides.",
		"",
		p,
		true,
		func() -> void: done_flag[0] = true
	)
	await _tick(2)
	_check(
		dlg != null and dlg.is_dialogue_open() and p.is_dialogue_or_modal_blocking(),
		"show_quick_dialogue() opens interactive HD2DDialogueBox and locks movement cleanly"
	)

	# Wait open debounce -> finish typing (if typing) -> wait advance debounce -> close!
	await _wait_sec(0.16)
	if dlg.is_typing():
		await _send_key(KEY_E)
		_check(dlg.is_dialogue_open() and not dlg.is_typing(), "First [E] finishes typewriter without skipping")
		await _wait_sec(0.15)
	await _send_key(KEY_E)
	await _tick(2)
	_check(
		not dlg.is_dialogue_open() and done_flag[0] and not p.is_dialogue_or_modal_blocking(),
		"Second [E] closes show_quick_dialogue() cleanly, fires callback & unlocks player"
	)
	_check(
		MesozoicUIStyle.was_dialogue_just_closed(220),
		"Closing dialogue arms post-dialogue interact guard so [E] never immediately re-opens prop/NPC"
	)

	f1.queue_free()
	await _tick(4)


func _test_field_banners_press_to_dismiss() -> void:
	print("--- [3/4] FIELD & REACTION BANNERS INSTANT PRESS-TO-DISMISS ---")
	# A. Prof. Ginkgo Indoor Bike Echo box (GagEncounterManager)
	var echo_layer := GagEncounterManager.show_ginkgo_echo_box("Prof. Ginkgo's words echoed... There's a time and place for everything!", 4.0)
	await _tick(2)
	_check(is_instance_valid(echo_layer), "GinkgoEchoGuardBox opens cleanly")
	# Pressing [E] within 140ms debounce MUST NOT dismiss on the opening frame
	await _send_key(KEY_E)
	_check(is_instance_valid(echo_layer), "GinkgoEchoGuardBox ignores opening-frame press during 140ms debounce")
	await _wait_sec(0.16)
	var t0 := Time.get_ticks_msec()
	await _send_key(KEY_SPACE)
	var elapsed_ms := Time.get_ticks_msec() - t0
	_check(
		not is_instance_valid(echo_layer) and elapsed_ms < 1000,
		"Pressing [Space] dismisses GinkgoEchoGuardBox immediately instead of waiting 4.0s",
		"elapsed=%dms" % elapsed_ms
	)

	# B. FossilDigSpot unearthed banner
	var spot := FossilDigSpot.new()
	add_child(spot)
	await _tick(2)
	spot._show_unearthed_banner("Unearthed an Amber Shard from the basalt crust!")
	await _tick(2)
	var spot_banner := spot._banner_layer
	_check(is_instance_valid(spot_banner), "FossilDigSpot banner spawns cleanly")
	await _wait_sec(0.16)
	await _send_key(KEY_E)
	_check(not is_instance_valid(spot_banner), "Pressing [E] dismisses FossilDigSpot banner immediately")
	spot.queue_free()
	await _tick(3)


func _test_apex_observatory_layer_hidden_on_start() -> void:
	print("--- [4/4] APEX OBSERVATORY DIALOGUE LAYER HIDDEN ON ENTRY ---")
	var obs_ps := load("res://overworld/apex_observatory.tscn") as PackedScene
	var obs := obs_ps.instantiate()
	add_child(obs)
	await _tick(6)

	var dl := obs.find_child("ObservatoryDialogueLayer", true, false) as CanvasLayer
	_check(dl != null and not dl.visible, "ObservatoryDialogueLayer starts hidden so player is never frozen on entry")
	_check(not MesozoicUIStyle.is_any_dialogue_open(), "MesozoicUIStyle.is_any_dialogue_open() is false in Apex Observatory before cutscene")

	obs.queue_free()
	await _tick(4)
