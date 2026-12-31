extends Node
const QA = preload("res://tools/verify_guardian_trails.gd")
const Trails = preload("res://scripts/quests/guardian_trails.gd")
var errors := 0

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	call_deferred("_run")

func verify(value: bool, detail: String) -> void:
	if not value:
		errors += 1
		print("[FAIL] ",detail)
	else:
		print("[PASS] ",detail)

func _run() -> void:
	GameState.reset_for_new_game(false)
	GameState.select_starter("kindlony",false)
	GameState.set_flag("prof_valencia_intro_done",true,false)
	GameState.set_flag("battle_tutorial_complete",true,false)
	GameState.set_flag("battle_tutorial_completed",true,false)
	GameState.defer_post_battle_popups = true
	for i in 8:
		var tid := str(GameState.APEX_TRIALS[i].trial_id)
		GameState.current_gym_trial_id = tid
		GameState.set_flag(GameState.StoryFlags.get_gym_puzzle_solved_flag(tid),true,false)
		var path := "res://overworld/interiors/" + ("apex_trial_1" if i==0 else "trial_arena_interior") + ".tscn"
		var gym := (load(path) as PackedScene).instantiate() as WardenGymBase
		# Match the actual transition, where the current scene already has
		# the destination path when the player's _ready runs.
		var original_path := scene_file_path
		scene_file_path = path
		GameState.snapshot_overworld_return_state(path, Vector2(10, 83), Vector2.LEFT)
		add_child(gym)
		scene_file_path = original_path
		verify(gym._restored_from_battle_return and gym.player.position.is_equal_approx(Vector2(10,83)), tid + " returns to the trainer after battle")
		var leader := gym.find_child("ApexTrialWarden", true, false) as ApexWardenNPC
		if i > 0:
			verify(is_instance_valid(leader) and leader.pre_battle_lines.size() == 2 and leader.build_warden_battle_context().get("trainer_role") == leader.get_meta("character_role") and WardenIntroDirector.get_warden_portrait(tid) != null, tid + " leader has consistent field, portrait and battle art")
		if i == 1:
			var kira := gym.find_child("GymTrainer_gym2_volt_ace_kira", true, false) as OverworldTrainer
			verify(is_instance_valid(kira) and kira.get_resolved_archetype_id() == "storm_chaser", "Kira uses the scout portrait")
		await get_tree().process_frame
		verify(gym.trial_id == tid and not gym.chamber_complete(), tid + " selects the correct room")
		gym.enter_chamber()
		if not is_instance_valid(gym.chamber):
			verify(false,tid+" opening")
		else:
			gym.chamber._leave(false)
			await get_tree().process_frame
			verify(not get_tree().paused and not gym.chamber_complete() and gym.player.position.y > -117,tid+" safe retreat")
			gym.enter_chamber()
			for c in QA.ROUTES[i]:
				gym.chamber.move(QA.DIRS[c])
			verify(gym.chamber_complete() and not get_tree().paused and gym.player.position.y < -120,tid + " warden reached")
		gym.queue_free()
		await get_tree().process_frame
		GameState.complete_apex_trial(tid,false)
	for mode in ["turn_based","realtime"]:
		var id := "tri_epoch_sovereign" if mode == "turn_based" else "fossil_tricore_sovereign"
		Trails.advance(id,2)
		var ctx := Trails.context(id,Trails.TRAILS[id].site)
		ctx["skip_intro"] = true
		ctx["no_intro"] = true
		TrainerSettings.set_battle_style(mode,false)
		GameState.party = [GameState.create_creature("pyrodon",75)]
		GameState.pending_battle_context = ctx
		var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
		arena.perform_exit_scene_change = false
		arena.blackout_perform_scene_change = false
		arena.show_level_up_ui = false
		add_child(arena)
		for i in 6: await get_tree().process_frame
		var boss := arena.triple_boss_controller
		verify(is_instance_valid(boss) and boss.is_active() and boss.heads.size()==3,mode+" three heads")
		verify(not CaptureSystem.can_throw_orb(arena._battle_context).get("allowed",true), mode+" protected guardian")
		if mode=="turn_based":
			var ctrl := arena.classic_turn_controller
			ctrl.turn_number = 4
			verify(ctrl._default_prompt_text().contains("Amber Requiem"), "Attack warning")
			var mv := ctrl._choose_enemy_classic_move(arena.enemy_battler,arena.player_battler,0)
			verify(mv.move_id=="amber_requiem" and not boss.is_winding_tri_convergence,"Classic fourth turn")
		else:
			boss.tick(18.5)
			verify(boss.is_winding_tri_convergence,"Real-time windup")
		for head_index in 3:
			boss.select_target_head(head_index)
			boss.apply_damage_to_targeted_head(10000)
		for i in 6: await get_tree().process_frame
		verify(Trails.stage(id) == 3 and GameState.is_triple_fusion_unlocked(id), mode+" victory advances the report")
		arena.queue_free()
		await get_tree().process_frame
	# A defeat in a different building should never relocate the nurse's door.
	var med := "res://overworld/interiors/med_bay_interior.tscn"
	var town := "res://scenes/overworld/fernhollow.tscn"
	GameState.current_zone_id = "fernhollow"
	GameState.set_last_building_exit(town,Vector2(156,380),Vector2.DOWN,"fernhollow_med_bay",false)
	GameState.set_last_healing_hub(med,Vector2(0,-6),"Fernhollow Med-Bay",false)
	GameState.set_last_building_exit(town,Vector2(392,162),Vector2.DOWN,"fernhollow_trial_02_moss",false)
	GameState.from_save_dict(GameState.to_save_dict())
	await GameState.execute_blackout_respawn({},false)
	verify(GameState.last_building_exit.get("exit_pos") == Vector2(156,380), "Blackout keeps nurse's front door across save/load")
	verify(GameState.last_saved_scene_path == med, "Continue resumes at the Med-Bay after a defeat")
	print("INTEGRATION SUMMARY ",errors," failures")
	get_tree().quit(1 if errors else 0)
