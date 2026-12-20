extends Node

const OUT_98_WARDEN_ASSIST := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/98_warden_descent_assist.png"
const TMP_SAVE := "user://tmp_98_warden_assist_verify.json"

var _passed: int = 0
var _failed: int = 0


class Dummy2DPlayer extends Node2D:
	var input_locked: bool = false
	var lock_history: Array[bool] = []
	func set_input_locked(v: bool) -> void:
		input_locked = v
		lock_history.append(v)


class Dummy2DLiftGate extends Node2D:
	var unlocked: bool = false
	func set_unlocked(v: bool) -> void:
		unlocked = v


func _ready() -> void:
	call_deferred("_run_all")


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _count_stylebox_flats(node: Node) -> int:
	if not is_instance_valid(node):
		return 0
	var n := 0
	if node is Control:
		var c := node as Control
		for sname in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if c.has_theme_stylebox_override(sname) and (c.get_theme_stylebox(sname) is StyleBoxFlat):
				n += 1
	for ch in node.get_children():
		n += _count_stylebox_flats(ch)
	return n


func _run_all() -> void:
	print("=== VERIFY 98: WARDEN DESCENT ASSIST (HD-2D 3D + 2D SIGNATURE) ===")

	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_chk(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks_run", 0)))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 66)]
	GameState.main_story_act = 3
	GameState.syndicate_story_step = 3

	# 1. Verify HD-2D 3D WorldhearthDescent.tscn Warden Assist (6 Grunts, 3 Wardens, Caldera Lift Gate & Capture 98!)
	var desc_ps := load("res://scenes/landmarks/WorldhearthDescent.tscn") as PackedScene
	var desc := desc_ps.instantiate()
	add_child(desc)
	for _i in range(8):
		await get_tree().process_frame

	var cap_ok_holder := { "saved": false, "flats": 0 }
	var on_beat2 := func() -> void:
		for _f in range(6):
			await get_tree().process_frame
		cap_ok_holder["flats"] = _count_stylebox_flats(SyndicateStoryDirector._dialogue_layer)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		cap_ok_holder["saved"] = (img != null and img.save_png(OUT_98_WARDEN_ASSIST) == OK)
		print("[CAPTURE 98] Saved %s (%dx%d, StyleBoxFlats=%d)" % [OUT_98_WARDEN_ASSIST, img.get_width(), img.get_height(), int(cap_ok_holder["flats"])])

	var res3d: Dictionary = await desc.call("trigger_warden_descent_assist", {
		"fast_mode": true,
		"line_hold_sec": 0.03,
		"banner_hold_sec": 0.05,
		"pin_beat2_capture": true,
		"on_beat2_ready": on_beat2,
	})
	# Wait briefly for async aura_pillar VFX to finish cleanly
	await get_tree().create_timer(1.85).timeout
	var leaked_vfx: int = MesozoicVFXManager.get_active_vfx_node_count(desc)
	var gate_ctrl: Node = desc.get("_caldera_lift_gate") as Node
	var gate_ignited: bool = (gate_ctrl != null and bool(gate_ctrl.get("is_unlocked")))
	var ok_3d := (
		bool(res3d.get("ok", false))
		and int(res3d.get("grunts_count", 0)) == 6
		and int(res3d.get("wardens_count", 0)) == 3
		and GameState.syndicate_story_step == 4
		and gate_ignited
		and not SyndicateStoryDirector.is_any_player_input_locked(desc)
		and bool(cap_ok_holder["saved"])
		and int(cap_ok_holder["flats"]) == 0
		and leaked_vfx == 0
	)
	_chk(ok_3d, "HD-2D 3D WorldhearthDescent Warden Assist verified (6 grunts, 3 wardens, lift ignited, step=4, 0 StyleBoxFlats, leaked=%d)" % leaked_vfx)
	desc.queue_free()
	await get_tree().process_frame

	# 2. Verify exact 7-argument 2D signature (player, vex, voss, grunts[6], wardens[3], lift_gate, camera2d)
	GameState.syndicate_story_step = 3
	var host2d := Node2D.new()
	add_child(host2d)
	var p2d := Dummy2DPlayer.new()
	var vex2d := Node2D.new()
	var voss2d := Node2D.new()
	voss2d.position = Vector2(192.0, 90.0)
	var grunts2d: Array[Node2D] = []
	for gi in range(6):
		var g2 := Node2D.new()
		g2.position = Vector2(120.0 + float(gi) * 26.0, 110.0)
		host2d.add_child(g2)
		grunts2d.append(g2)
	var wardens2d: Array[Node2D] = []
	for wi in range(3):
		var w2 := Node2D.new()
		w2.position = Vector2(160.0 + float(wi) * 32.0, 200.0)
		w2.visible = false
		host2d.add_child(w2)
		wardens2d.append(w2)
	var lift2d := Dummy2DLiftGate.new()
	var cam2d := Camera2D.new()
	cam2d.offset = Vector2(4.0, -2.0)
	for n2 in [p2d, vex2d, voss2d, lift2d, cam2d]:
		host2d.add_child(n2)

	var res2d: Dictionary = await SyndicateStoryDirector.play_warden_descent_assist(
		p2d, vex2d, voss2d, grunts2d, wardens2d, lift2d, cam2d,
		{ "fast_mode": true, "line_hold_sec": 0.02, "banner_hold_sec": 0.05 }
	)
	var ok_2d := (
		bool(res2d.get("ok", false))
		and not p2d.input_locked
		and p2d.lock_history.has(true)
		and p2d.lock_history[-1] == false
		and wardens2d[0].visible
		and is_equal_approx(wardens2d[0].position.y, 152.0)
		and is_equal_approx(voss2d.position.x, 224.0)
		and cam2d.offset.is_equal_approx(Vector2(4.0, -2.0))
		and lift2d.unlocked
		and GameState.syndicate_story_step == 4
	)
	_chk(ok_2d, "Exact 7-arg 2D play_warden_descent_assist() verified (lock/unlock, -48px march, +32px Voss shift, cam restored, lift unlocked, step=4)")
	host2d.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== VERIFY 98 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
