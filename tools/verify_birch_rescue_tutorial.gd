extends Node

## Verification & Visual QC Suite for the Professor Birch–Style Scripted Route 1
## Rescue Battle & Interactive Step-by-Step How-To-Play Tutorial (v1.6.1).

const SHOT_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/v161_birch_tutorial/"

var _passed: int = 0
var _failed: int = 0
var _capture_shots: bool = false


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		var msg := "[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		print(msg)
		push_error(msg)


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _wait_phys(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _save_shot(filename: String) -> void:
	if not _capture_shots or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(SHOT_DIR + filename)
		print("[SHOT] %s -> err=%d (%dx%d)" % [filename, err, img.get_width(), img.get_height()])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_capture_shots = DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _run() -> void:
	print("=== AMBER EPOCH v1.6.1 VERIFICATION: PROF. BIRCH-STYLE RESCUE & TUTORIAL ===")
	await _wait_frames(3)

	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene

	# ------------------------------------------------------------------
	# 1. PRE-STARTER GATING: Professor asks for help before choosing a starter
	# ------------------------------------------------------------------
	GameState.reset_new_game(false)
	var r1_pre := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_pre)
	await _wait_phys(4)
	var b_pre := r1_pre.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	var b_pre_3d := r1_pre.hd2d_stage.get_node_or_null("HD2DBirchRescue_Route1BirchRescueEncounter") as Node3D if is_instance_valid(r1_pre.hd2d_stage) else null
	_assert_ok(b_pre != null and b_pre.is_rescue_active() and b_pre.is_chaser_visible(), "Pre-starter Professor and chaser appear before the lab visit")
	_assert_ok(b_pre_3d != null and b_pre_3d.visible, "Pre-starter Professor is visible in 3D")
	r1_pre.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 2. POST-STARTER ROUTE 1: Live 3D Prof + Chasing Velorix & Zero-Bypass
	# ------------------------------------------------------------------
	GameState.reset_new_game(false)
	GameState.select_starter("kindlony", false)
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	# Even if Lab Rival battle already marked battle_tutorial_completed=true, Birch Rescue must STILL run!
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	TrainerSettings.battle_tutorial_prompts = true
	GameState.pending_warp_spawn_id = "FromBasaltHaven"

	var r1 := r1_ps.instantiate() as OverworldZone2D
	add_child(r1)
	await _wait_phys(5)

	var birch := r1.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	var birch_3d := r1.hd2d_stage.get_node_or_null("HD2DBirchRescue_Route1BirchRescueEncounter") as Node3D if is_instance_valid(r1.hd2d_stage) else null
	var prof_bb := birch_3d.get_node_or_null("BirchRescueProfBillboard") if is_instance_valid(birch_3d) else null
	var chaser_sp := birch_3d.find_child("BirchRescueVelorixSprite3D", true, false) as Sprite3D if is_instance_valid(birch_3d) else null

	_assert_ok(birch != null and birch.is_rescue_active(), "Post-starter Route 1: Birch Rescue is active & visible")
	_assert_ok(
		birch_3d != null and birch_3d.visible and prof_bb != null and chaser_sp != null
		and chaser_sp.texture != null and chaser_sp.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST,
		"Post-starter Route 1: 3D HD-2D Prof. Von Valencius + crisp NEAREST chasing Velorix mounted"
	)

	# Verify FromBasaltHaven spawn (384, 512) does NOT prematurely fire on frame 0 before walking north!
	var p0 := r1.player.global_position
	var prof_pos_a := birch.prof_2d_pos
	var chaser_pos_a := birch.chaser_2d_pos
	await _wait_phys(8)
	var prof_moved := birch.prof_2d_pos.distance_to(prof_pos_a) > 0.5
	var chaser_moved := birch.chaser_2d_pos.distance_to(chaser_pos_a) > 0.5
	_assert_ok(p0.distance_to(Vector2(384.0, 512.0)) < 4.0 and not birch._is_running, "FromBasaltHaven spawn (384, 512) stays clean before player steps north")
	_assert_ok(prof_moved and chaser_moved, "Live chase animation moves BOTH Prof. Von Valencius & wild Velorix every frame")

	await _save_shot("birch_01_route1_chase.png")

	# Step player north onto the trail -> verify unmissable trigger & scripted battle context!
	birch.auto_launch_battle = false
	birch.auto_advance_for_qa = true
	var trig := [false]
	var launched_ctx := [{}]
	birch.rescue_started.connect(func() -> void: trig[0] = true)
	birch.battle_launched.connect(func(c: Dictionary) -> void: launched_ctx[0] = c)
	r1.player.global_position = Vector2(384.0, 494.0)
	r1.player.set_movement_locked(false)
	await _wait_phys(6)
	await _wait_frames(4)

	var ctx: Dictionary = launched_ctx[0] as Dictionary
	_assert_ok(trig[0], "Walking north from FromBasaltHaven triggers Birch Rescue cleanly")
	_assert_ok(
		not ctx.is_empty()
		and bool(ctx.get("is_birch_rescue_tutorial", false))
		and bool(ctx.get("tutorial_cannot_faint", false))
		and bool(ctx.get("tutorial_guaranteed_catch", false))
		and str(ctx.get("species_id", "")) == "velorix"
		and int(ctx.get("level", 0)) == 3
		and str(ctx.get("mode", "")) == "wild",
		"Birch Rescue launches scripted Lv.3 wild Velorix tutorial context with safety net & guaranteed catch"
	)
	_assert_ok(int(GameState.bag.get("amber_orb", 0)) >= 5, "Birch Rescue ensures >= 5 Amber Orbs before entering battle")
	r1.queue_free()
	await _wait_frames(3)

	# West flank zero-bypass check (player hugging far west grass at x=120, y=476)
	var r1_flank := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_flank)
	await _wait_phys(4)
	var birch_f := r1_flank.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	birch_f.auto_launch_battle = false
	birch_f.auto_advance_for_qa = true
	var flank_trig := [false]
	birch_f.rescue_started.connect(func() -> void: flank_trig[0] = true)
	r1_flank.player.global_position = Vector2(120.0, 476.0)
	r1_flank.player.set_movement_locked(false)
	await _wait_phys(6)
	_assert_ok(flank_trig[0], "Zero-bypass: Birch Rescue stops player trying to skirt west flank (x=120, y=476)")
	r1_flank.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 3. INTERACTIVE BIRCH RESCUE BATTLE: 5 Steps + Safety Net + Catch!
	# ------------------------------------------------------------------
	GameState.pending_battle_context = ctx.duplicate(true)
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.animate_capture_sequence = false
	add_child(arena)
	await _wait_frames(8)

	var tut := arena.battle_tutorial_controller
	var nameplate := tut.find_child("ProfGinkgoNameplate", true, false)
	var np_lbl := nameplate.get_child(0) as Label if (nameplate != null and nameplate.get_child_count() > 0) else null
	_assert_ok(
		is_instance_valid(tut) and tut.is_active and tut.is_birch_rescue_mode
		and tut.current_step_id == "birch_welcome_moves"
		and get_tree().paused,
		"Birch Rescue Battle activates BattleTutorialController in Birch Mode (Step 1/5) and pauses cleanly"
	)
	_assert_ok(np_lbl != null and np_lbl.text == "PROF. VALENCIUS", "Tutorial nameplate shows PROF. VALENCIUS")
	_assert_ok(not is_instance_valid(arena.battle_tutorial), "Legacy BattleTutorialOverlay is cleanly suppressed during Birch Rescue")

	await _save_shot("birch_02_battle_step1_moves.png")

	# Dismiss Step 1 -> verify clean unpause
	tut.dismiss_current_callout()
	await _wait_frames(3)
	_assert_ok(not get_tree().paused and tut.completed_steps.has("birch_welcome_moves"), "Step 1 dismisses & unpauses cleanly")

	# Trigger Step 2 (Dodge on enemy telegraph) -> dismiss
	tut.notify_enemy_telegraph()
	await _wait_frames(3)
	_assert_ok(tut.current_step_id == "birch_dodge" and get_tree().paused, "Step 2 (Dodge Roll [SPACE/Q]) activates on enemy telegraph")
	tut.dismiss_current_callout()
	await _wait_frames(2)

	# Trigger Step 3 (Guard on next telegraph) -> dismiss
	tut.notify_enemy_telegraph()
	await _wait_frames(3)
	_assert_ok(tut.current_step_id == "birch_guard" and get_tree().paused, "Step 3 (Guard & Perfect Parry [SHIFT/G]) activates")
	tut.dismiss_current_callout()
	await _wait_frames(2)

	# Trigger Step 4 (Weaken & Catch when Velorix drops <= 75% HP) -> capture screenshot & dismiss
	arena.enemy_battler.take_damage(maxi(1, int(arena.enemy_battler.max_hp * 0.40)))
	await _wait_frames(4)
	_assert_ok(tut.current_step_id == "birch_weaken_catch" and get_tree().paused, "Step 4 (Weaken & Catch [T] Amber Orb) activates when Velorix is weakened")
	await _save_shot("birch_03_battle_step4_catch.png")
	tut.dismiss_current_callout()
	await _wait_frames(2)

	# Trigger Step 5 (Stun-Catch & Controls Recap) -> dismiss & verify completion!
	tut.notify_enemy_stun_catch()
	await _wait_frames(3)
	_assert_ok(tut.current_step_id == "birch_controls_recap" and get_tree().paused, "Step 5 (Stun-Catch & Field Controls Recap) activates")
	tut.dismiss_current_callout()
	await _wait_frames(3)
	_assert_ok(not tut.is_active and not get_tree().paused and tut.completed_steps.size() == 5, "All 5 Birch Rescue tutorial steps complete with zero stuck pause")

	# Non-Losable Tutorial Safety Net check!
	var safety_fired := [false]
	arena.player_battler.tutorial_safety_heal_triggered.connect(func(_b: ArenaBattler) -> void: safety_fired[0] = true)
	arena.player_battler.hp = maxi(1, int(arena.player_battler.max_hp * 0.5))
	arena.player_battler.take_damage(9999)
	_assert_ok(
		safety_fired[0] and arena.player_battler.hp == arena.player_battler.max_hp,
		"Non-losable safety net: lethal hit triggers Prof. Quick-Potion restoring full HP instead of fainting"
	)

	# Simulate player slightly bruised, then throw Amber Orb -> guaranteed tutorial catch!
	arena.player_battler.hp = maxi(1, arena.player_battler.max_hp - 5)
	GameState.party[0]["hp"] = arena.player_battler.hp
	var injured_hp := arena.player_battler.hp
	var orbs_before := int(GameState.bag.get("amber_orb", 0))
	var pots_before := int(GameState.bag.get("potion", 0))
	arena._on_catch_orb_pressed()
	await _wait_frames(6)

	var caught_velorix := false
	for m in GameState.party:
		if str(m.get("species_id", "")).to_lower() == "velorix":
			caught_velorix = true
			break
	var post_dlg := GameState.pending_post_battle_dialogue
	_assert_ok(caught_velorix, "Throwing Amber Orb during Birch Rescue cleanly catches wild Velorix into party")
	_assert_ok(bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false)), "ACT1_PROF_BIRCH_RESCUE_DONE flag set on resolution")
	_assert_ok(int(GameState.party[0].get("hp", 0)) == injured_hp, "Rescue preserves battle damage until the lab ceremony")
	_assert_ok(GameState.bag.amber_orb == orbs_before - 1 and GameState.bag.potion == pots_before, "No extra Scout supplies before the lab")
	_assert_ok(
		str(post_dlg.get("cutscene_id", "")) == "route1_birch_rescue_post_battle"
		and post_dlg.get("speaker") == "Prof. Von Valencius"
		and post_dlg.get("post_dialogue_transition_spawn") == "PostRescueLabReturn"
		and post_dlg.get("post_dialogue_transition_scene") == "res://overworld/valencius_lab_interior.tscn"
		and post_dlg.lines.size() >= 2,
		"Thank-you dialogue queues the lab ceremony"
	)

	arena.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 4. POST-RESCUE RELOAD & NEW-GAME RESET VERIFICATION
	# ------------------------------------------------------------------
	# The on-screen thank-you pose lasts until the queued dialogue is consumed.
	GameState.pending_post_battle_dialogue.clear()
	var r1_after := r1_ps.instantiate() as OverworldZone2D
	add_child(r1_after)
	await _wait_phys(4)
	var b_after := r1_after.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	var b_after_3d := r1_after.hd2d_stage.get_node_or_null("HD2DBirchRescue_Route1BirchRescueEncounter") as Node3D if is_instance_valid(r1_after.hd2d_stage) else null
	_assert_ok(b_after != null and not b_after.is_rescue_active(), "Post-rescue Route 1 reload: Birch Rescue actor permanently dismissed in 2D")
	_assert_ok(b_after_3d != null and not b_after_3d.visible, "Post-rescue Route 1 reload: Birch Rescue 3D actors permanently hidden")
	r1_after.queue_free()
	await _wait_frames(3)

	GameState.reset_new_game(false)
	_assert_ok(not bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false)), "reset_new_game() cleanly clears ACT1_PROF_BIRCH_RESCUE_DONE")

	print("----------------------------------------------------------------------")
	print("BIRCH RESCUE & TUTORIAL VERIFICATION: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
