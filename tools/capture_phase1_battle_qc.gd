extends Node

## Phase 1 PB Ranked Battle System Visual QC Capture Script (res://tools/capture_phase1_battle_qc.gd)
## Captures apples-to-apples BEFORE / AFTER live-GPU screenshots into _visual_check/phase_1/.
## Pass user arg `--tag=before` or `--tag=after` (or env PHASE1_TAG).

var _tag: String = "before"
var _out_dir: String = ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.substr(6).strip_edges().to_lower()
	var env_tag := OS.get_environment("PHASE1_TAG").strip_edges().to_lower()
	if not env_tag.is_empty():
		_tag = env_tag
	_out_dir = ProjectSettings.globalize_path("res://_visual_check/phase_1")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := _out_dir.path_join(filename)
		var err := img.save_png(path)
		print("[PHASE1_QC] Saved %s (%dx%d err=%d)" % [path, img.get_width(), img.get_height(), err])


func _run() -> void:
	print("=== PHASE 1 BATTLE VISUAL QC (%s) ===" % _tag.to_upper())
	GameState.reset_for_new_game(false, "user://phase1_qc_tmp_save.json")
	var mon0 := GameState.create_creature("kindlony", 28, "jolly")
	mon0["nickname"] = "Ignis"
	mon0["held_item"] = "scope_lens"
	mon0["ability"] = "blaze"
	mon0["moves"] = ["flamethrower", "flame_charge", "quick_attack", "protect"]
	var mon1 := GameState.create_creature("finnyx", 28, "modest")
	mon1["nickname"] = "Ripplix"
	mon1["held_item"] = "leftovers"
	mon1["ability"] = "torrent"
	mon1["moves"] = ["surf", "ice_beam", "aqua_jet", "protect"]
	var mon2 := GameState.create_creature("cycylo", 28, "timid")
	mon2["nickname"] = "Sylva"
	mon2["held_item"] = "focus_sash"
	GameState.party = [mon0, mon1, mon2]
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("first_battle_tutorial_done", true, false)

	# 1. Live PB Ranked Arena Combat + Heavy/Unblockable Windup Telegraph & Guard Strain HUD
	var enemy_ace := GameState.create_creature("tricerock", 28, "adamant")
	enemy_ace["held_item"] = "weakness_policy"
	enemy_ace["moves"] = ["rock_slide", "earthquake", "flare_blitz", "stone_edge"]
	GameState.pending_battle_context = {
		"mode": "trainer",
		"is_apex_trial": true,
		"is_simulated_bout": true,
		"trial_id": "trial_01_taro",
		"trainer_id": "phase1_qc_warden",
		"trainer_name": "Warden Monty",
		"party_roster": [enemy_ace],
		"arena_theme": "volcanic_cavern",
		"hazard_preset_id": "caldera_vents",
		"skip_warden_intro": true,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.animate_capture_sequence = false
	add_child(arena)
	await _wait_frames(12)

	var pb: PBRankedArenaEngine = arena.pb_engine
	if is_instance_valid(pb) and not pb.player_fighters.is_empty() and not pb.enemy_fighters.is_empty():
		var pf := pb.player_fighters[0]
		var ef := pb.enemy_fighters[0]
		# Simulate active combat state: partial HP damage, Guard Strain, active weather + hazard, heavy unblockable windup!
		pf.battler.hp = int(pf.battler.max_hp * 0.78)
		ef.battler.hp = int(ef.battler.max_hp * 0.62)
		pf.guard_strain = 42.0
		pf.dodge_charges = 1
		GameState.set_weather(GameState.Weather.SUN, 18.0)
		GameState.add_entry_hazard("enemy", "stealth_rock")

		# Perform a real hit & perfect parry so telemetry (when present) and combat VFX are live
		var mv_flame := MoveDatabase.get_move("flamethrower")
		pb._apply_attack_hit(pf, ef, { "uid": 7001, "move": mv_flame, "dir": Vector2.RIGHT, "kind": "beam" }, 1.0)
		pb.trigger_guard_for_fighter(pf, true)
		pf.guard_elapsed = 0.06
		var mv_heavy := MoveDatabase.get_move("flare_blitz")
		pb._apply_attack_hit(ef, pf, { "uid": 7002, "move": mv_heavy, "dir": Vector2.LEFT, "kind": "lunge", "unblockable": true }, 1.0)
		await _wait_frames(5)

		# Now put enemy into an active heavy unblockable windup so the ground telegraph + warning signifier are clearly visible!
		ef.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE, 0.0)
		ef.hit_stun_timer = 0.0
		ef.battler.reset_move_cooldowns()
		var mv_sig := MoveDatabase.get_move("hyper_beam")
		if mv_sig == null:
			mv_sig = MoveDatabase.get_move("flare_blitz")
		pb.request_fighter_move(ef, mv_sig, true)
		await _wait_frames(4)
		await _snap("%s_01_battle_telegraph_combat.png" % _tag)

		# 2. Trigger Tag-In swap & victory summary box with telemetry!
		arena._switch_to_party_member(1)
		await _wait_frames(4)
		arena._clear_switch_pause()
		if is_instance_valid(pb.player_fighters[0]):
			var pf2 := pb.player_fighters[0]
			var mv_surf := MoveDatabase.get_move("surf")
			ef.battler.hp = 18
			pb._apply_attack_hit(pf2, ef, { "uid": 7003, "move": mv_surf, "dir": Vector2.RIGHT, "kind": "spread" }, 1.0)
		await _wait_frames(6)
		# Present victory box cleanly for visual inspection
		arena._pending_victory_summary = {
			"exp_total": 1480,
			"prize_total": 2400,
			"portrait_species_id": "finnyx",
			"portrait_shiny": false,
			"trainer_name": "Warden Monty",
			"trainer_quote": "Sharp parries and clean Tag-In momentum—what a bout!",
		}
		arena._present_victory_panel("Warden Monty was defeated! Your squad controlled the tempo!", 0.0, "★ VICTORY! ★")
		await _wait_frames(8)
		await _snap("%s_02_victory_telemetry.png" % _tag)

	arena.queue_free()
	await _wait_frames(4)

	# 3. Battle Tower / PB Ranked Ladder Streak & Telemetry Modal
	var tower_payload := {
		"floor": 7,
		"streak": 7,
		"best_streak": 12,
		"bp_awarded": 18,
		"relic_shards_awarded": 5,
		"total_bp": 64,
		"total_relic_shards": 21,
		"ai_tier_label": "SUPERBOSS_APEX",
		"mode_label": "RANKED LADDER",
		"was_boss": true,
		"ranked_rating": 1485,
		"ranked_delta": 38,
		"ranked_tier": "GOLD II",
		"telemetry": {
			"total_damage": 312,
			"parries_landed": 2,
			"dodges_evaded": 3,
			"tag_ins": 2,
			"super_effective_hits": 4,
			"mvp_name": "Ripplix",
			"mvp_species_id": "finnyx",
			"mvp_score": 492,
		},
	}
	var modal_ps := load("res://ui/BattleTowerStreakModal.tscn") as PackedScene
	var modal := (modal_ps.instantiate() as BattleTowerStreakModal) if modal_ps != null else BattleTowerStreakModal.new()
	add_child(modal)
	modal.show_streak_reward(tower_payload)
	await _wait_frames(8)
	await _snap("%s_03_battle_tower_ranked_modal.png" % _tag)
	modal.queue_free()
	await _wait_frames(2)

	print("=== PHASE 1 BATTLE VISUAL QC (%s) COMPLETE ===" % _tag.to_upper())
	get_tree().quit(0)
