extends Node

var _passed: int = 0
var _failed: int = 0
var _captured_payload: Dictionary = {}


func start_battle(payload: Dictionary) -> void:
	_captured_payload = payload.duplicate(true)


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY 106: ROTOM MONITOR ENCOUNTER ===")

	await _test_monitor_encounter_flow()
	_test_amberlink_hub_placement()

	print("")
	print("SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _assert_ok(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _test_monitor_encounter_flow() -> void:
	var mon := RotomMonitorEncounter.new()
	add_child(mon)
	await get_tree().process_frame

	_assert_ok(
		mon.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and is_instance_valid(mon._screen_glow)
		and mon._screen_glow.visible,
		"Uncaught RotomMonitorEncounter renders visible nearest-neighbor #63E2FF screen glow"
	)

	# Advance flicker beyond 0.14s step
	mon._process(0.15)
	_assert_ok(mon._screen_glow.color.a >= 0.45 and mon._screen_glow.color.a <= 0.95, "Stepped 0.14s static flicker modulates alpha in [0.45, 0.95]")

	var sig_payload: Dictionary = {}
	mon.rotom_encounter_started.connect(func(p: Dictionary) -> void: sig_payload.merge(p, true))

	_captured_payload.clear()
	await mon.interact()
	_assert_ok(
		str(_captured_payload.get("species_id", "")) == "rotom"
		and int(_captured_payload.get("national_dex_id", 0)) == 479
		and int(_captured_payload.get("level", 0)) == 32
		and bool(_captured_payload.get("is_static", false))
		and str(_captured_payload.get("flag_on_capture", "")) == "rotom_outpost_caught"
		and str(_captured_payload.get("source", "")) == "talon_outpost_monitor"
		and str(sig_payload.get("species_id", "")) == "rotom",
		"Monitor interaction emits rotom_encounter_started and dispatches Lv.32 static Rotom payload"
	)

	# Simulate capture flag persistence (same flag ArenaBattleScene sets from flag_on_capture)
	GameState.set_flag(mon.capture_flag, true)
	mon._refresh_monitor_state()
	_assert_ok(not mon._screen_glow.visible, "Setting rotom_outpost_caught turns screen glow off cleanly")

	_captured_payload.clear()
	await mon.interact()
	_assert_ok(_captured_payload.is_empty(), "Subsequent interaction after capture stays silent and skips battle")

	mon.queue_free()
	await get_tree().process_frame


func _test_amberlink_hub_placement() -> void:
	var ps := ResourceLoader.load("res://scenes/overworld/amberlink_hub.tscn") as PackedScene
	var hub := ps.instantiate()
	var monitor := hub.find_child("TeamTalonRotomMonitor", true, false) as RotomMonitorEncounter
	_assert_ok(
		monitor != null and monitor.position == Vector2(544, 224) and monitor.capture_flag == "rotom_outpost_caught",
		"Central Station hosts TeamTalonRotomMonitor at integer (544, 224)"
	)
	hub.free()
