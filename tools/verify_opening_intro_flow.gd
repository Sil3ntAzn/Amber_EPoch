extends Node

## Live-GPU & End-to-End Verification of the New Opening Flow:
##   1. Find Prof. Von Valencius on Route 1 (no starter yet) -> he asks for help -> go to Lab
##   2. Enter Lab (Prof absent, Rival waiting) -> pick starter -> NO rival battle yet -> return to Route 1
##   3. Return to Route 1 with starter -> Rescue Velorix battle -> Battle Instructions activate!
##   4. Post-rescue on Route 1 -> Prof stands calmly & thanks you -> transitions to Lab
##   5. Back in Lab -> Prof gives Paleodex, Rival challenges, Prof HEALS starter to 100% HP FIRST -> Rival Battle!

const OUT_DIR: String = "res://_visual_check/opening_intro"

var _passed: int = 0
var _failed: int = 0
var _abs_out: String = ""


func _ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		var msg := "[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		print(msg)
		push_error(msg)


func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _wait_phys(n: int = 5) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _snap(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := _abs_out.path_join(filename)
		var err := img.save_png(path)
		print("[INTRO_SHOT] Saved %s (%dx%d err=%d)" % [path, img.get_width(), img.get_height(), err])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_abs_out = ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(_abs_out)
	call_deferred("_run")


func _run() -> void:
	print("=== OPENING INTRO FLOW VERIFICATION ===")
	if TimeOfDayManager != null:
		TimeOfDayManager.is_paused = true
		if TimeOfDayManager.has_method("set_time_hours"):
			TimeOfDayManager.set_time_hours(10.5)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.set_weather("clear", true)

	# ------------------------------------------------------------------
	# 1. Brand-new game: Basalt Haven North Gate open & Lab has NO Professor yet
	# ------------------------------------------------------------------
	GameState.reset_for_new_game(false, "user://opening_intro_verify_tmp.json")
	TrainerSettings.battle_tutorial_prompts = true

	var bh := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_phys(5)
	var intercept := bh.get_node_or_null("Warps/Route1InterceptGate") as Route1ProfessorIntercept
	var r1_gate := bh.get_node_or_null("YSortEntities/Route1StarterGate")
	_ok(intercept != null and not intercept.is_gate_active(), "Basalt Haven Route1InterceptGate does NOT block player from finding Prof on Route 1")
	_ok(r1_gate != null and str(r1_gate.get("required_flag")) == "", "Basalt Haven Route1StarterGate is open so player can walk to Route 1")
	bh.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 2. Route 1 BEFORE picking starter: Prof Von Valencius chased -> asks for help!
	# ------------------------------------------------------------------
	GameState.pending_warp_spawn_id = "FromBasaltHaven"
	var r1a := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1a)
	await _wait_phys(6)
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	var birch_a := r1a.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	var birch_a_3d := r1a.hd2d_stage.get_node_or_null("HD2DBirchRescue_Route1BirchRescueEncounter") as Node3D if is_instance_valid(r1a.hd2d_stage) else null
	_ok(birch_a != null and birch_a.is_rescue_active(), "Pre-starter Route 1: Prof von Valencius & wild Velorix ARE active & visible")
	_ok(birch_a_3d != null and birch_a_3d.visible, "Pre-starter Route 1: 3D HD-2D Prof + Velorix billboards visible")

	var help_emitted := [false]
	birch_a.help_requested.connect(func() -> void: help_emitted[0] = true)
	r1a.player.global_position = Vector2(384.0, 494.0)
	r1a.player.set_movement_locked(false)
	var dlg_wait := 0
	while not is_instance_valid(birch_a._active_hd2d_dlg) and dlg_wait < 45:
		await _wait_frames(2)
		dlg_wait += 1
	await _wait_frames(4)
	if is_instance_valid(birch_a._active_hd2d_dlg):
		birch_a._active_hd2d_dlg._visible_chars = 9999.0
		birch_a._active_hd2d_dlg._is_typing = false
		if is_instance_valid(birch_a._active_hd2d_dlg.body_label):
			birch_a._active_hd2d_dlg.body_label.visible_characters = -1
	await _wait_frames(3)
	await _snap("01_route1_find_professor_no_starter.png")
	_ok(help_emitted[0] and bool(GameState.get_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, false)), "Prof asks player to go to Lab and sets ACT1_PROF_ROUTE1_HELP_REQUESTED")
	if is_instance_valid(birch_a._active_hd2d_dlg):
		birch_a._active_hd2d_dlg.close_dialogue(true)
	await _wait_frames(4)
	r1a.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 3. Enter Lab to pick Pokémon: Prof ABSENT, Rival waiting, NO rival battle yet!
	# ------------------------------------------------------------------
	var lab1 := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as ValenciusLabInterior
	lab1.auto_advance_for_qa = true
	lab1.auto_launch_battle = false
	lab1.auto_save_on_choice = false
	add_child(lab1)
	await _wait_frames(10)
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	var prof_hidden_3d := (lab1.hd2d_stage == null) or (lab1.hd2d_stage.prof_billboard == null) or (not lab1.hd2d_stage.prof_billboard.visible)
	_ok(not lab1.valencius_npc.visible and prof_hidden_3d, "Lab during Route 1 help: Prof von Valencius is ABSENT in 2D & 3D")
	_ok(lab1.rival_vex_actor.visible and not lab1.is_exit_unlocked(), "Lab during Route 1 help: Rival Rory is waiting & exit requires picking starter")
	await _snap("02_lab_pick_starter_no_prof.png")

	var rival_fired_early := [false]
	lab1.rival_first_battle_triggered.connect(func(_c: Dictionary) -> void: rival_fired_early[0] = true)
	await lab1._run_starter_claim_choreography("kindlony")
	await _wait_frames(6)
	_ok(bool(GameState.get_flag("starter_chosen", false)) and GameState.party.size() == 1, "Picked Kindlony at Lab cleanly")
	_ok(not rival_fired_early[0] and lab1.is_exit_unlocked(), "NO premature Rival Battle yet; exit unlocked to return to Route 1")
	lab1.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 4. Return to Route 1 with Starter -> Rescue Battle + Instructions Activate!
	# ------------------------------------------------------------------
	GameState.pending_warp_spawn_id = "FromBasaltHaven"
	var r1b := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1b)
	await _wait_phys(5)
	var birch_b := r1b.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	birch_b.auto_launch_battle = false
	birch_b.auto_advance_for_qa = true
	var rescue_ctx_box := [{}]
	birch_b.battle_launched.connect(func(c: Dictionary) -> void: rescue_ctx_box[0] = c)
	r1b.player.global_position = Vector2(384.0, 494.0)
	r1b.player.set_movement_locked(false)
	await _wait_phys(6)
	await _wait_frames(6)
	var rescue_ctx: Dictionary = rescue_ctx_box[0] as Dictionary
	_ok(bool(rescue_ctx.get("is_birch_rescue_tutorial", false)), "Returning to Route 1 with starter launches Birch Rescue tutorial battle")
	r1b.queue_free()
	await _wait_frames(4)

	# Mount BattleArena with rescue_ctx -> verify Battle Instructions activate!
	GameState.pending_battle_context = rescue_ctx.duplicate(true)
	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(arena)
	await _wait_frames(14)
	_ok(
		is_instance_valid(arena.battle_tutorial_controller)
		and arena.battle_tutorial_controller.is_active
		and arena.battle_tutorial_controller.is_birch_rescue_mode,
		"Battle Instructions (5-step Birch Rescue Tutorial) activate during Route 1 rescue battle"
	)
	await _snap("03_route1_rescue_battle_instructions.png")
	arena.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 5. Finish Rescue Battle with injured starter -> Route 1 Thank-You -> Lab Return
	# ------------------------------------------------------------------
	var max_hp: int = int(GameState.party[0].get("max_hp", 20))
	GameState.party[0]["hp"] = maxi(1, int(max_hp * 0.55))
	var injured_hp: int = int(GameState.party[0]["hp"])
	GameState.resolve_battle_exit("victory", rescue_ctx, false)
	_ok(
		int(GameState.party[0].get("hp", 0)) == injured_hp,
		"Post-rescue preserves battle HP until Prof heals player at the Lab",
		"hp=%d/%d" % [int(GameState.party[0].get("hp", 0)), max_hp]
	)
	_ok(
		str(GameState.pending_post_battle_dialogue.get("post_dialogue_transition_scene", "")) == "res://overworld/valencius_lab_interior.tscn",
		"Post-rescue thank-you dialogue queues seamless transition back to von Valencius Lab"
	)

	GameState.pending_warp_spawn_id = "FromBasaltHaven"
	var r1c := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1c)
	await _wait_phys(6)
	await _wait_frames(10)
	for ch in r1c.get_children():
		if ch is HD2DDialogueBox:
			ch._visible_chars = 9999.0
			ch._is_typing = false
			if is_instance_valid(ch.body_label):
				ch.body_label.visible_characters = -1
	await _wait_frames(4)
	var birch_c := r1c.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	_ok(birch_c != null and birch_c.is_rescue_active() and not birch_c.is_chaser_visible(), "Post-rescue Route 1: Prof stands calmly thanking you with Velorix gone")
	await _snap("04_route1_post_rescue_thanks.png")
	r1c.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 6. Back at the Lab: Prof present, Rival waiting, Prof HEALS FIRST -> Rival Battle!
	# ------------------------------------------------------------------
	GameState.pending_warp_spawn_id = "PostRescueLabReturn"
	var orbs_before_lab := int(GameState.bag.get("amber_orb", 0))
	var potions_before_lab := int(GameState.bag.get("potion", 0))
	var lab2 := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as ValenciusLabInterior
	lab2.auto_advance_for_qa = false
	lab2.auto_launch_battle = false
	lab2.auto_save_on_choice = false
	add_child(lab2)
	await _wait_frames(16)
	if is_instance_valid(lab2._banner_text):
		lab2._dialogue_typing_active = false
		lab2._banner_text.visible_characters = -1
	await _wait_frames(3)
	var prof_visible_3d := is_instance_valid(lab2.hd2d_stage) and is_instance_valid(lab2.hd2d_stage.prof_billboard) and lab2.hd2d_stage.prof_billboard.visible
	var rival_visible_3d := is_instance_valid(lab2.hd2d_stage) and is_instance_valid(lab2.hd2d_stage.rival_billboard) and lab2.hd2d_stage.rival_billboard.visible
	_ok(lab2.valencius_npc.visible and prof_visible_3d, "Post-rescue Lab: Prof von Valencius is BACK behind table in 2D & 3D")
	_ok(lab2.rival_vex_actor.visible and rival_visible_3d, "Post-rescue Lab: Rival Rory is waiting in 2D & 3D")
	await _snap("05_lab_post_rescue_ceremony.png")

	# Now fast-run the post-rescue ceremony and verify Prof heals starter BEFORE rival battle launches!
	lab2.auto_advance_for_qa = true
	lab2._waiting_for_dialogue_ack = false
	lab2._dialogue_typing_active = false
	var rival_ctx_box := [{}]
	var hp_at_rival_launch := [-1]
	lab2.rival_first_battle_triggered.connect(func(c: Dictionary) -> void:
		rival_ctx_box[0] = c
		hp_at_rival_launch[0] = int(GameState.party[0].get("hp", 0))
	)
	var wait_guard := 0
	while rival_ctx_box[0].is_empty() and wait_guard < 120:
		lab2._waiting_for_dialogue_ack = false
		lab2._dialogue_typing_active = false
		await _wait_frames(2)
		wait_guard += 1

	var r_ctx: Dictionary = rival_ctx_box[0] as Dictionary
	_ok(not r_ctx.is_empty(), "Post-rescue Lab ceremony triggers Rival Rory challenge battle cleanly")
	_ok(
		hp_at_rival_launch[0] == max_hp,
		"Prof. von Valencius HEALED starter to 100% HP BEFORE Rival Battle launched",
		"before=%d -> at_launch=%d/%d" % [injured_hp, hp_at_rival_launch[0], max_hp]
	)
	_ok(bool(GameState.get_flag("pokedex_obtained", false)), "Prof. von Valencius gifted the Paleodex during post-rescue Lab ceremony")
	_ok(GameState.bag.amber_orb == orbs_before_lab + 5 and GameState.bag.potion == potions_before_lab + 3, "Lab delivers all five Orbs and three Potions on top of existing supplies")
	_ok(not lab2._give_scout_supplies() and GameState.bag.amber_orb == orbs_before_lab + 5 and GameState.bag.potion == potions_before_lab + 3, "Repeating the ceremony cannot duplicate supplies")
	_ok(not BattleTutorialController.should_activate_for_battle(r_ctx), "NO duplicate battle tutorial fires during Rival Rory battle after Route 1 rescue")
	lab2.queue_free()
	await _wait_frames(4)

	print("=== OPENING INTRO FLOW RESULT: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
