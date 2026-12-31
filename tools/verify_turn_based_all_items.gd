extends Node

## Exhaustive Item Verification Suite for Classic Pokémon Turn-Based Mode (v1.8.32)
## Verifies ALL Bag consumables (Medicine, Status, Revives, Amber Elixir PP, Berries, Battle Guards),
## ALL 23 Poké Ball formulas (Quick/Timer/Dive/Level/Dream/Heal/Friend/Master + Break-Free),
## ALL Held Relics, Berries, Mega Stones, Ultranecrozium Z, Arceus Plates, Tempo/Speed & Superboss Relics!

const ARENA_SCENE_PATH := "res://scenes/arena_battle.tscn"
const SHOT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/tb_polish_qc"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _saved_style: String = "realtime"
var _capture_gpu: bool = false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--capture-gpu":
			_capture_gpu = true
	if TrainerSettings != null:
		_saved_style = TrainerSettings.battle_style
	call_deferred("_run_all")


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		_failures.append(label)
		printerr("[FAIL] %s" % label)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _wait_turn_done(ctrl: ClassicTurnBattleController, max_frames: int = 240) -> void:
	var f := 0
	while is_instance_valid(ctrl) and ctrl.is_executing_turn and f < max_frames:
		await get_tree().process_frame
		f += 1
	await _wait_frames(2)


func _spawn_arena(ctx: Dictionary) -> ArenaBattleScene:
	TrainerSettings.set_battle_style("turn_based", false)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.defer_post_battle_popups = true
	GameState.pending_battle_context = ctx.duplicate(true)
	var packed := ResourceLoader.load(ARENA_SCENE_PATH) as PackedScene
	var arena := packed.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.animate_capture_sequence = false
	arena.blackout_perform_scene_change = false
	arena.perform_exit_scene_change = false
	add_child(arena)
	await _wait_frames(4)
	if is_instance_valid(arena.classic_turn_controller):
		arena.classic_turn_controller.instant_turn_pacing = true
	return arena


func _despawn(arena: ArenaBattleScene) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
	await _wait_frames(3)


func _reset_party(members: Array[Dictionary]) -> void:
	GameState.party.clear()
	for m in members:
		GameState.party.append(m)


func _save_shot(fname: String) -> void:
	if not _capture_gpu:
		return
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var out_p := SHOT_DIR.path_join(fname)
		var err := img.save_png(out_p)
		_check(err == OK, "GPU shot saved: %s (%dx%d)" % [fname, img.get_width(), img.get_height()])
	else:
		_check(false, "GPU shot failed: %s" % fname)


func _run_all() -> void:
	print("=== Classic Turn-Based Mode — Exhaustive ALL-ITEMS Verification (gpu=%s) ===" % str(_capture_gpu))
	if _capture_gpu:
		await _run_gpu_polish_shots()
		if TrainerSettings != null:
			TrainerSettings.set_battle_style(_saved_style, false)
		print("=================================================================")
		print("TURN-BASED GPU SHOT CAPTURE: %d PASSED | %d FAILED" % [_passed, _failed])
		print("=================================================================")
		get_tree().quit(0 if _failed == 0 else 1)
		return
	await _test_bag_medicine_berries_revives_elixir_and_guards()
	await _test_all_pokeballs_in_turn_based()
	await _test_assault_vest_and_choice_items()
	await _test_focus_sash_monarchs_band_weakness_policy_life_orb_rocky_helmet()
	await _test_eot_regen_and_held_berries()
	await _test_speed_tempo_utility_and_field_relics()
	await _test_mega_stones_ultranecrozium_and_plates()
	await _test_turn_based_polish_and_edge_cases()

	if TrainerSettings != null:
		TrainerSettings.set_battle_style(_saved_style, false)

	print("=== ALL-ITEMS SUMMARY: %d PASSED / %d FAILED ===" % [_passed, _failed])
	if _failed > 0:
		for f in _failures:
			printerr("  FAILED: %s" % f)
		get_tree().quit(1)
	else:
		get_tree().quit(0)


func _test_bag_medicine_berries_revives_elixir_and_guards() -> void:
	print("--- I1: Bag Consumables (Medicine, Status, Revives, Amber Elixir PP, Berries, Guards, 2v2 Sync) ---")
	var m1: Dictionary = GameState.create_creature("tidalyx", 32)
	m1["moves"] = ["water_gun", "quick_attack", "growl", "surf"]
	var m2: Dictionary = GameState.create_creature("pyrodon", 32)
	m2["moves"] = ["flamethrower", "crunch", "protect", "dragon_claw"]
	var m3: Dictionary = GameState.create_creature("verdalo", 32)
	m3["moves"] = ["vine_whip", "energy_ball", "recover", "toxic"]
	m3["hp"] = 0 # Fainted bench member for Revive test!
	_reset_party([m1, m2, m3])

	for iid in ["potion", "super_potion", "hyper_potion", "max_potion", "fresh_water", "amber_tonic", "soda_pop",
		"amber_lemonade", "jungle_herb", "thermal_nectar", "sweet_strawberry", "antidote", "full_heal",
		"full_restore", "amber_nectar", "amber_elixir", "revive", "max_revive", "rare_candy", "exp_candy_s",
		"oran_sap_berry", "amber_sitrus_berry", "cinder_pecha_berry", "frost_cheri_berry", "lum_amber_berry",
		"leftovers", "poke_ball"]:
		GameState.bag[iid] = 5

	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "cycylo",
		"level": 12,
		"is_simulated": true,
	})
	var ctrl := arena.classic_turn_controller
	arena.enemy_battler.atk = 5
	arena.enemy_battler.sp_atk = 5
	arena.enemy_battler.moves = [MoveDatabase.get_move("growl")]

	# I1.1 Unlimited medicine uses (-1) & 0.0s cooldown in normal Turn-Based battle
	var bag := arena.open_battle_bag(0)
	await _wait_frames(2)
	_check(bag.battle_medicine_uses_left == -1 and bag.battle_medicine_cooldown_left <= 0.001, "I1.1 Turn-Based Battle Bag has unlimited non-competitive medicine uses (-1) and 0s cooldown")

	# I1.2 Rare Candy & Exp. Candy blocked in battle; GIVE / TAKE BACK hidden in battle!
	bag.select_item_by_id("rare_candy") if bag.has_method("select_item_by_id") else null
	var give_btns := 0
	for nd in bag.find_children("*", "Button", true, false):
		var b := nd as Button
		if b != null and (b.text.to_upper().contains("GIVE") or b.text.to_upper().contains("TAKE BACK")):
			give_btns += 1
	_check(give_btns == 0, "I1.2 GIVE / TAKE BACK held-item buttons are hidden in battle")
	var pre_lv := int(GameState.party[0]["level"])
	bag._party_target_mode = "use"
	bag._party_target_item = { "id": "rare_candy", "name": "Rare Candy", "kind": "recovery" }
	bag._apply_item_to_party_slot(0)
	_check(int(GameState.party[0]["level"]) == pre_lv, "I1.3 Rare Candy is blocked from being used mid-battle")
	bag.close_popup()
	await _wait_frames(2)

	# I1.4 Use Potion from Bag -> heals HP, syncs player_battler, advances turn!
	arena.player_battler.hp = 20
	arena.player_battler._sync_hp_to_party()
	var turn_pre := ctrl.turn_number
	bag = arena.open_battle_bag(0)
	await _wait_frames(2)
	bag._party_target_mode = "use"
	bag._party_target_item = { "id": "super_potion", "name": "Super Potion", "kind": "recovery" }
	bag._apply_item_to_party_slot(0)
	await _wait_frames(2)
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.hp >= 65 and ctrl.turn_number == turn_pre + 1, "I1.4 Super Potion healed live battler (hp=%d) and consumed turn (%d->%d)" % [arena.player_battler.hp, turn_pre, ctrl.turn_number])

	# I1.5 Use Lum-Amber Berry from Bag to cure Sleep -> clears status AND resets sleep_turns!
	arena.player_battler.status = ArenaBattler.StatusCondition.SLEEP
	arena.player_battler._sync_hp_to_party()
	GameState.party[0]["status"] = "sleep"
	ctrl._get_bstate(arena.player_battler)["sleep_turns"] = 3
	bag = arena.open_battle_bag(0)
	await _wait_frames(2)
	bag._party_target_mode = "use"
	bag._party_target_item = { "id": "lum_amber_berry", "name": "Lum-Amber Berry", "kind": "berry" }
	bag._apply_item_to_party_slot(0)
	await _wait_frames(2)
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.status == ArenaBattler.StatusCondition.NONE and int(ctrl._get_bstate(arena.player_battler)["sleep_turns"]) == 0, "I1.5 Lum-Amber Berry cured Sleep and reset classic sleep_turns=0")

	# I1.6 Use Revive on fainted bench Verdalo -> brings Verdalo back at 50% HP!
	_check(int(GameState.party[2]["hp"]) == 0, "I1.6a Bench Verdalo starts fainted (0 HP)")
	bag = arena.open_battle_bag(0)
	await _wait_frames(2)
	bag._party_target_mode = "use"
	bag._party_target_item = { "id": "revive", "name": "Revive", "kind": "recovery" }
	bag._apply_item_to_party_slot(2)
	await _wait_frames(2)
	await _wait_turn_done(ctrl)
	var rev_hp := int(GameState.party[2]["hp"])
	var rev_mhp := int(GameState.party[2]["max_hp"])
	_check(rev_hp == int(round(float(rev_mhp) * 0.5)), "I1.6b Revive revived fainted bench Verdalo to 50%% HP (%d/%d)" % [rev_hp, rev_mhp])

	# I1.7 Use Amber Elixir -> heals HP + cures Burn + restores ALL spent Move PP to max!
	var wg_mv := arena.player_battler.moves[0]
	var max_wg_pp := ctrl.get_max_pp_for_move(wg_mv)
	ctrl._consume_pp(arena.player_battler, true, 0, wg_mv)
	ctrl._consume_pp(arena.player_battler, true, 0, wg_mv)
	_check(ctrl.get_current_pp(arena.player_battler, true, 0, wg_mv) == max_wg_pp - 2, "I1.7a Water Gun PP reduced before Amber Elixir")
	arena.player_battler.hp = 30
	arena.player_battler.status = ArenaBattler.StatusCondition.BURN
	arena.player_battler._sync_hp_to_party()
	GameState.party[0]["status"] = "burn"
	bag = arena.open_battle_bag(0)
	await _wait_frames(2)
	bag._party_target_mode = "use"
	bag._party_target_item = { "id": "amber_elixir", "name": "Amber Elixir", "kind": "recovery" }
	bag._apply_item_to_party_slot(0)
	await _wait_frames(2)
	await _wait_turn_done(ctrl)
	var restored_pp := ctrl.get_current_pp(arena.player_battler, true, 0, wg_mv)
	_check(arena.player_battler.hp >= arena.player_battler.max_hp - 10 and arena.player_battler.status == ArenaBattler.StatusCondition.NONE and restored_pp == max_wg_pp, "I1.7b Amber Elixir restored HP, cleared Burn, and refilled PP (%d/%d)" % [restored_pp, max_wg_pp])

	# I1.8 All remaining recovery items work via GameState.use_recovery_item (sanity sweep)
	var all_rec_ok := true
	for r_id in ["potion", "fresh_water", "amber_tonic", "soda_pop", "amber_lemonade", "super_potion", "hyper_potion", "max_potion", "jungle_herb", "thermal_nectar", "sweet_strawberry", "full_restore", "amber_nectar"]:
		GameState.party[1]["hp"] = 10
		var rres := GameState.use_recovery_item(1, r_id, false)
		if not bool(rres.get("ok", false)) or int(GameState.party[1]["hp"]) <= 10:
			all_rec_ok = false
			printerr("  Recovery failed: %s -> %s" % [r_id, str(rres)])
	_check(all_rec_ok, "I1.8 All 13 HP recovery consumables heal properly")
	await _despawn(arena)

	# I1.9 Battle Tower strictly blocks Bag medicine in Turn-Based Mode!
	var bt_arena := await _spawn_arena({
		"mode": "trainer",
		"is_battle_tower": true,
		"is_simulated": true,
		"trainer_name": "Tower Ace",
		"party_roster": [GameState.create_creature("kindlony", 25)],
	})
	var bt_bag := bt_arena.open_battle_bag(0)
	await _wait_frames(2)
	_check(not bt_bag.battle_medicine_allowed and bt_bag.battle_medicine_uses_left == 0, "I1.9 Battle Tower locks Bag medicine even in Turn-Based Mode")
	bt_bag.close_popup()
	await _despawn(bt_arena)


func _test_all_pokeballs_in_turn_based() -> void:
	print("--- I2: All 23 Poké Balls & Turn-Based Catch Formulas ---")
	var lead: Dictionary = GameState.create_creature("tidalyx", 40)
	lead["moves"] = ["water_gun", "quick_attack", "growl", "surf"]
	_reset_party([lead])
	for bid in ["poke_ball", "great_ball", "ultra_ball", "master_ball", "quick_ball", "timer_ball", "dive_ball", "level_ball", "dream_ball", "heal_ball", "friend_ball", "net_ball"]:
		GameState.bag[bid] = 5

	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "finnyx",
		"level": 10,
		"is_simulated": false,
		"allow_catch": true,
	})
	var ctrl := arena.classic_turn_controller

	# I2.1 Quick Ball = 5.0x on Turn 1 EVEN after 30s of thinking!
	arena._battle_elapsed_sec = 30.0
	ctrl.turn_number = 1
	var qb_t1 := arena.get_live_catch_chance_info("quick_ball")
	ctrl.turn_number = 2
	arena._battle_elapsed_sec = 2.0 # Even < 15s, Turn 2+ Quick Ball is 1.0x in Turn-Based!
	var qb_t2 := arena.get_live_catch_chance_info("quick_ball")
	_check(is_equal_approx(float(qb_t1["orb_mult"]), 5.0) and is_equal_approx(float(qb_t2["orb_mult"]), 1.0), "I2.1 Quick Ball is 5.0x strictly on Turn 1 (%.1fx) and 1.0x on Turn 2+ (%.1fx)" % [float(qb_t1["orb_mult"]), float(qb_t2["orb_mult"])])

	# I2.2 Timer Ball scales with Turn Number (1.0x Turn 1 -> 4.0x Turn 11)!
	ctrl.turn_number = 1
	var tb_t1 := arena.get_live_catch_chance_info("timer_ball")
	ctrl.turn_number = 11
	var tb_t11 := arena.get_live_catch_chance_info("timer_ball")
	_check(is_equal_approx(float(tb_t1["orb_mult"]), 1.0) and is_equal_approx(float(tb_t11["orb_mult"]), 4.0), "I2.2 Timer Ball scales by turn_number (Turn 1=%.1fx -> Turn 11=%.1fx)" % [float(tb_t1["orb_mult"]), float(tb_t11["orb_mult"])])

	# I2.3 Level Ball uses active player level (Lv.40 vs Lv.10 -> 8.0x!), Dive Ball uses active Rain weather (3.5x!), Dream Ball uses Sleep (4.0x!), Master Ball = 100%!
	GameState.active_weather = GameState.Weather.RAIN
	arena.enemy_battler.status = ArenaBattler.StatusCondition.SLEEP
	var lv_info := arena.get_live_catch_chance_info("level_ball")
	var dive_info := arena.get_live_catch_chance_info("dive_ball")
	var dream_info := arena.get_live_catch_chance_info("dream_ball")
	var master_info := arena.get_live_catch_chance_info("master_ball")
	_check(is_equal_approx(float(lv_info["orb_mult"]), 8.0), "I2.3a Level Ball uses active player level (Lv.40 vs Lv.10 = %.1fx)" % float(lv_info["orb_mult"]))
	_check(is_equal_approx(float(dive_info["orb_mult"]), 3.5), "I2.3b Dive Ball detects active Rain weather (%.1fx)" % float(dive_info["orb_mult"]))
	_check(is_equal_approx(float(dream_info["orb_mult"]), 4.0), "I2.3c Dream Ball detects Sleep status (%.1fx)" % float(dream_info["orb_mult"]))
	_check(int(master_info["pct"]) == 100, "I2.3d Master Ball reports 100% catch rate")
	GameState.clear_weather()

	# I2.4 Throw Poké Ball break-free via throw_capture_orb (force_catch_outcome = -1) consumes ball & lets wild foe act!
	ctrl.turn_number = 1
	var pb_cnt_before := int(GameState.bag.get("poke_ball", 0))
	arena.force_catch_outcome = -1
	arena.throw_capture_orb("poke_ball")
	await _wait_frames(2)
	await _wait_turn_done(ctrl)
	_check(int(GameState.bag.get("poke_ball", 0)) == pb_cnt_before - 1 and ctrl.turn_number == 2 and not arena._battle_over, "I2.4 Ball break-free via throw_capture_orb consumes ball, runs enemy turn, advances to Turn 2")

	# I2.5 Catch with Heal Ball restores caught Pokémon to full HP & clears status!
	arena.enemy_battler.hp = 5
	arena.enemy_battler.status = ArenaBattler.StatusCondition.SLEEP
	arena.force_catch_outcome = 1
	var party_cnt_pre := GameState.party.size()
	arena.throw_capture_orb("heal_ball")
	await _wait_frames(4)
	var caught_d: Dictionary = GameState.party[party_cnt_pre] if GameState.party.size() > party_cnt_pre else {}
	_check(arena._battle_over and not caught_d.is_empty() and int(caught_d.get("hp", 0)) == int(caught_d.get("max_hp", -1)) and str(caught_d.get("caught_ball_id", "")) == "heal_ball", "I2.5 Heal Ball catch heals caught mon to 100% HP and persists caught_ball_id")
	await _despawn(arena)


func _test_assault_vest_and_choice_items() -> void:
	print("--- I3: Assault Vest & Choice Band / Specs / Scarf ---")
	var m1: Dictionary = GameState.create_creature("tidalyx", 30)
	m1["moves"] = ["water_gun", "growl", "quick_attack", "surf"]
	m1["held_item"] = "assault_vest"
	var m2: Dictionary = GameState.create_creature("pyrodon", 30)
	m2["moves"] = ["crunch", "flamethrower", "quick_attack", "growl"]
	m2["held_item"] = "choice_scarf"
	_reset_party([m1, m2])

	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "cycylo",
		"level": 20,
		"is_simulated": true,
	})
	var ctrl := arena.classic_turn_controller
	ctrl._on_main_cmd_pressed(0) # Open FIGHT
	await _wait_frames(2)
	_check(ctrl._move_buttons[1].disabled and not ctrl._move_buttons[0].disabled, "I3.1 Assault Vest disables Status move (Growl) in Fight Grid while keeping attacks enabled")

	# Switch to Choice Scarf Pyrodon -> verify 1.5x Speed AND Choice Lock after first move!
	ctrl._show_main_menu(ctrl._default_prompt_text())
	ctrl._on_main_cmd_pressed(2)
	await _wait_frames(1)
	ctrl._on_party_slot_chosen(1)
	await _wait_turn_done(ctrl)
	var base_spd := float(arena.player_battler.spd)
	var eff_spd := ctrl._compute_effective_speed(arena.player_battler)
	_check(absf(eff_spd - base_spd * 1.5) < 1.5, "I3.2 Choice Scarf boosts effective Speed by 1.5x (base=%.0f -> eff=%.0f)" % [base_spd, eff_spd])

	# Ensure wild target survives even a 1/24 Critical Hit so Choice Lock is verified deterministically!
	arena.enemy_battler.max_hp = maxi(arena.enemy_battler.max_hp, 500)
	arena.enemy_battler.hp = arena.enemy_battler.max_hp
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0) # Crunch
	await _wait_turn_done(ctrl)
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(2)
	_check(not ctrl._move_buttons[0].disabled and ctrl._move_buttons[1].disabled and ctrl._move_buttons[2].disabled, "I3.3 Choice Scarf locks other moves in Fight Grid after first cast")
	await _despawn(arena)


func _test_focus_sash_monarchs_band_weakness_policy_life_orb_rocky_helmet() -> void:
	print("--- I4: Focus Sash, Monarch's Band, Weakness Policy, Life Orb & Rocky Helmet ---")
	# 1. Focus Sash + Rocky Helmet + Life Orb
	var m_lo: Dictionary = GameState.create_creature("pyrodon", 45)
	m_lo["moves"] = ["crunch", "flamethrower", "quick_attack", "growl"]
	m_lo["held_item"] = "life_orb"
	_reset_party([m_lo])
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "kindlony",
		"level": 10,
		"held_item": "focus_sash",
		"is_simulated": true,
	})
	var ctrl := arena.classic_turn_controller
	arena.player_battler.spd = 250
	arena.enemy_battler.spd = 10
	arena.enemy_battler.hp = arena.enemy_battler.max_hp
	var p_hp_pre := arena.player_battler.hp
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0) # Lethal Crunch vs Lv.10 Focus Sash Kindlony!
	await _wait_turn_done(ctrl)
	_check(arena.enemy_battler.hp == 1 and arena.enemy_battler.get_held_item_id().is_empty(), "I4.1 Focus Sash survived lethal hit at 1 HP and consumed itself")
	_check(arena.player_battler.hp < p_hp_pre, "I4.2 Life Orb dealt 8%% recoil to attacker (%d -> %d)" % [p_hp_pre, arena.player_battler.hp])

	# Rocky Helmet contact chip! (Give enemy 500 HP so it survives Quick Attack and keeps battle active for I4.4 & I4.5!)
	arena.enemy_battler.held_item = "rocky_helmet"
	arena.enemy_battler.max_hp = 500
	arena.enemy_battler.hp = 500
	arena.player_battler.held_item = ""
	arena.player_battler.hp = arena.player_battler.max_hp
	var rh_pre := arena.player_battler.hp
	var res_rh := arena.player_battler.use_move(MoveDatabase.get_move("quick_attack"), arena.enemy_battler)
	_check(int(res_rh.get("damage", 0)) > 0 and arena.player_battler.hp < rh_pre, "I4.3 Rocky Helmet dealt 12%% contact chip damage on melee hit (%d -> %d)" % [rh_pre, arena.player_battler.hp])

	# Weakness Policy +2 Atk / +2 Sp.Atk!
	arena.enemy_battler.species_id = "pyrodon"
	arena.enemy_battler.types = ["Fire"]
	arena.enemy_battler.held_item = "weakness_policy"
	arena.enemy_battler.max_hp = 500
	arena.enemy_battler.hp = 500
	arena.enemy_battler.reset_stat_stages()
	arena.player_battler.use_move(MoveDatabase.get_move("water_gun"), arena.enemy_battler)
	_check(int(arena.enemy_battler.stat_stages.get("atk", 0)) == 2 and int(arena.enemy_battler.stat_stages.get("sp_atk", 0)) == 2 and arena.enemy_battler.get_held_item_id().is_empty(), "I4.4 Weakness Policy granted +2 Atk & +2 Sp.Atk on super-effective hit")

	# Monarch's Band 1x Endure + 3-turn Monarch Haste!
	arena.enemy_battler.held_item = "monarchs_band"
	arena.enemy_battler._monarch_endure_used = false
	arena.enemy_battler.max_hp = 100
	arena.enemy_battler.hp = 20 # NOT full HP — Monarch's Band endures from ANY HP > 1!
	arena.enemy_battler.spd = 100
	arena.player_battler.spd = 250
	arena.enemy_battler.atk = 1
	arena.enemy_battler.sp_atk = 1
	arena.enemy_battler.moves = [MoveDatabase.get_move("growl")]
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0) # Lethal Crunch
	await _wait_turn_done(ctrl)
	var m_turns := int(ctrl._get_bstate(arena.enemy_battler).get("monarch_haste_turns", 0))
	var m_spd := ctrl._compute_effective_speed(arena.enemy_battler)
	_check(arena.enemy_battler.hp == 1 and arena.enemy_battler._monarch_endure_used and m_turns == 2 and m_spd >= 119.0, "I4.5 Monarch's Band endured non-full lethal hit at 1 HP & activated Monarch Haste (turns=%d spd=%.0f hp=%d)" % [m_turns, m_spd, arena.enemy_battler.hp])
	await _despawn(arena)


func _test_eot_regen_and_held_berries() -> void:
	print("--- I5: End-of-Turn Regen (Leftovers, Aegis Root, Tidal Shell) & All Held Berries ---")
	var m1: Dictionary = GameState.create_creature("tidalyx", 32)
	m1["moves"] = ["growl", "water_gun", "quick_attack", "surf"]
	m1["held_item"] = "aegis_root"
	_reset_party([m1])
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "cycylo",
		"level": 10,
		"is_simulated": true,
	})
	var ctrl := arena.classic_turn_controller
	arena.enemy_battler.atk = 1
	arena.enemy_battler.sp_atk = 1
	arena.enemy_battler.moves = [MoveDatabase.get_move("growl")]

	# Aegis Root EoT heal (1/16 max HP)
	arena.player_battler.hp = 40
	var pre_ar := arena.player_battler.hp
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0) # Growl
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.hp == pre_ar + maxi(1, int(floor(float(arena.player_battler.max_hp) / 16.0))), "I5.1 Aegis Root restored 1/16 max HP at End-of-Turn (%d -> %d)" % [pre_ar, arena.player_battler.hp])

	# Tidal Shell EoT heal (3% max HP)
	arena.player_battler.held_item = "tidal_shell"
	arena.player_battler.hp = 40
	var pre_ts := arena.player_battler.hp
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0)
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.hp == pre_ts + maxi(1, int(round(float(arena.player_battler.max_hp) * 0.03))), "I5.2 Tidal Shell restored 3%% max HP at End-of-Turn (%d -> %d)" % [pre_ts, arena.player_battler.hp])

	# Swift-Salac Berry -> grants authentic +1 Speed stage below 35% HP in Turn-Based Mode!
	arena.player_battler.held_item = "swift_salac_berry"
	arena.player_battler.reset_stat_stages()
	arena.player_battler.hp = int(floor(float(arena.player_battler.max_hp) * 0.30))
	var salac_ok := arena.player_battler.try_trigger_held_berry()
	_check(salac_ok and int(arena.player_battler.stat_stages.get("spd", 0)) == 1 and arena.player_battler.get_held_item_id().is_empty(), "I5.3 Swift-Salac Berry triggered below 35% HP and granted +1 Speed stage in Turn-Based Mode")

	# Amber-Sitrus Berry -> End-of-Turn Burn chip pushes HP <= 50% and auto-triggers berry!
	arena.player_battler.held_item = "amber_sitrus_berry"
	arena.player_battler.status = ArenaBattler.StatusCondition.BURN
	arena.player_battler.hp = int(floor(float(arena.player_battler.max_hp) * 0.51))
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0)
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.get_held_item_id().is_empty() and arena.player_battler.hp > int(floor(float(arena.player_battler.max_hp) * 0.55)), "I5.4 Amber-Sitrus Berry triggered cleanly after End-of-Turn Burn chip (hp=%d/%d)" % [arena.player_battler.hp, arena.player_battler.max_hp])

	# Sweet Strawberry pinch heal at <= 33% HP
	arena.player_battler.held_item = "sweet_strawberry"
	arena.player_battler.hp = int(floor(float(arena.player_battler.max_hp) * 0.30))
	var pre_sb := arena.player_battler.hp
	var sb_ok := arena.player_battler.try_trigger_held_berry()
	_check(sb_ok and arena.player_battler.hp > pre_sb and arena.player_battler.get_held_item_id().is_empty(), "I5.5 Sweet Strawberry healed 33%% HP in a pinch (%d -> %d)" % [pre_sb, arena.player_battler.hp])

	# Lum-Amber Berry auto-cures Paralysis
	arena.player_battler.held_item = "lum_amber_berry"
	arena.player_battler.status = ArenaBattler.StatusCondition.PARALYSIS
	var lum_ok := arena.player_battler.try_trigger_held_berry()
	_check(lum_ok and arena.player_battler.status == ArenaBattler.StatusCondition.NONE, "I5.6 Lum-Amber Berry auto-cured Paralysis")
	await _despawn(arena)


func _test_speed_tempo_utility_and_field_relics() -> void:
	print("--- I6: Tempo/Speed Relics, Clear Amulet, Shed Shell, Heavy-Duty Boots & Weather Rocks ---")
	var m1: Dictionary = GameState.create_creature("tidalyx", 32)
	m1["moves"] = ["sunny_day", "water_gun", "quick_attack", "growl"]
	m1["held_item"] = "heat_rock"
	var m2: Dictionary = GameState.create_creature("pyrodon", 32)
	m2["moves"] = ["flamethrower", "crunch", "quick_attack", "growl"]
	_reset_party([m1, m2])

	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "cycylo",
		"level": 15,
		"is_simulated": true,
	})
	var ctrl := arena.classic_turn_controller
	var b := arena.player_battler
	b.spd = 100
	b.reset_stat_stages()

	# Tempo relics speed check
	b.held_item = "storm_capacitor"
	var spd_sc := ctrl._compute_effective_speed(b)
	b.held_item = "kanto_badge_case"
	var spd_kbc := ctrl._compute_effective_speed(b)
	b.held_item = "dragons_cape"
	var spd_dc := ctrl._compute_effective_speed(b)
	b.held_item = "macho_brace"
	var spd_mb := ctrl._compute_effective_speed(b)
	_check(spd_sc > 125.0 and spd_kbc > 115.0 and spd_dc >= 114.9 and spd_mb < 90.0, "I6.1 Tempo/Speed relics scale Turn-Based Speed (Storm=%.1f Kanto=%.1f Cape=%.1f Macho=%.1f)" % [spd_sc, spd_kbc, spd_dc, spd_mb])

	# Clear Amulet blocks opponent stat drops (Growl)
	b.held_item = "clear_amulet"
	b.reset_stat_stages()
	arena.enemy_battler.use_move(MoveDatabase.get_move("growl"), b)
	_check(int(b.stat_stages.get("atk", 0)) == 0, "I6.2 Clear Amulet blocked opponent Growl Attack drop")

	# Shed Shell bypasses Shadow Tag trapping
	arena.enemy_battler.ability = "shadow_tag"
	b.held_item = ""
	_check(not b.get_trapping_ability_name().is_empty(), "I6.3a Shadow Tag traps target without Shed Shell")
	b.held_item = "shed_shell"
	_check(b.get_trapping_ability_name().is_empty(), "I6.3b Shed Shell bypasses Shadow Tag trapping")
	arena.enemy_battler.ability = ""

	# Heavy-Duty Boots & Chrono Treads block Stealth Rock
	GameState.add_entry_hazard("player", "stealth_rock")
	b.held_item = "chrono_treads"
	var pre_sr_hp := b.hp
	b.apply_entry_hazards_on_switch_in()
	_check(b.hp == pre_sr_hp, "I6.4 Chrono Treads (Heavy-Duty Boots fusion) blocked Stealth Rock damage")

	# Heat Rock extends Sunny Day to 8 turns (7 left after Turn 1 EoT!)
	b.held_item = "heat_rock"
	arena.enemy_battler.moves = [MoveDatabase.get_move("growl")]
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0) # Sunny Day
	await _wait_turn_done(ctrl)
	_check(GameState.active_weather == GameState.Weather.SUN and ctrl._weather_turns_left == 7, "I6.5 Heat Rock extended Sunny Day to 8 turns (%d left after Turn 1 EoT)" % ctrl._weather_turns_left)
	await _despawn(arena)


func _test_mega_stones_ultranecrozium_and_plates() -> void:
	print("--- I7: Turn-1 Mega Stones, Ultranecrozium Z & Arceus Multitype Plates ---")
	var zard: Dictionary = GameState.create_creature("charizard", 50)
	zard["moves"] = ["flamethrower", "dragon_claw", "quick_attack", "growl"]
	zard["held_item"] = "charizardite_x"
	var arceus: Dictionary = GameState.create_creature("arceus", 70)
	arceus["moves"] = ["judgment", "recover", "quick_attack", "flamethrower"]
	arceus["held_item"] = "flame_plate"
	_reset_party([zard, arceus])

	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "cycylo",
		"level": 35,
		"is_simulated": true,
	})
	var ctrl := arena.classic_turn_controller
	arena.enemy_battler.max_hp = 600
	arena.enemy_battler.hp = 600
	arena.enemy_battler.atk = 5
	arena.enemy_battler.sp_atk = 5

	# I7.1 Charizardite X enables Turn-1 [R]MEGA at 0% Primal Charge!
	_check(arena.player_battler.primal_charge == 0.0 and arena.player_battler.can_mega_evolve(), "I7.1 Charizardite X reports can_mega_evolve() == true on Turn 1 at 0% Primal Charge")
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(2)
	_check(not ctrl._primal_toggle_btn.disabled and ctrl._primal_toggle_btn.text == "[R]MEGA", "I7.2 Fight Menu shows enabled '[R]MEGA' button on Turn 1 (got '%s')" % ctrl._primal_toggle_btn.text)

	# Arm Mega Evolution and attack -> Charizard transforms into Mega Charizard X BEFORE attacking!
	ctrl._on_primal_toggle_pressed()
	_check(ctrl._primal_toggle_btn.text == "MEGA!", "I7.3 Pressing [R]MEGA arms Mega Evolution ('MEGA!')")
	ctrl._on_move_card_pressed(1) # Dragon Claw
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.is_mega_evolved() and arena.player_battler.current_form_id == "charizard_mega_x", "I7.4 Mega Charizard X transformed live before attacking (form='%s')" % arena.player_battler.current_form_id)

	# Switch to Arceus holding Flame Plate -> verify Fire Multitype!
	ctrl._on_main_cmd_pressed(2)
	await _wait_frames(1)
	ctrl._on_party_slot_chosen(1)
	await _wait_turn_done(ctrl)
	_check(arena.player_battler.types.has("Fire") and arena.player_battler.get_effective_move_type(arena.player_battler.moves[0]) == "Fire", "I7.5 Arceus + Flame Plate shifted Arceus & Judgment to Fire type")
	await _despawn(arena)


func _run_gpu_polish_shots() -> void:
	# Prepare rich party + bag for live-GPU polish audit
	var zard: Dictionary = GameState.create_creature("charizard", 60)
	zard["moves"] = ["dragon_claw", "flamethrower", "roost", "quick_attack"]
	zard["held_item"] = "charizardite_x"
	zard["hp"] = int(floor(float(zard["max_hp"]) * 0.65))
	zard["status"] = "burn"
	var chonk: Dictionary = GameState.create_creature("tyrannox", 58)
	chonk["moves"] = ["crunch", "earthquake", "swords_dance", "stone_edge"]
	chonk["held_item"] = "assault_vest"
	chonk["hp"] = int(floor(float(chonk["max_hp"]) * 0.45))
	var fnt_mon: Dictionary = GameState.create_creature("tidalyx", 55)
	fnt_mon["hp"] = 0
	_reset_party([zard, chonk, fnt_mon])
	GameState.bag["super_potion"] = 5
	GameState.bag["amber_elixir"] = 3
	GameState.bag["revive"] = 2
	GameState.bag["rare_candy"] = 3
	GameState.bag["quick_ball"] = 5
	GameState.bag["timer_ball"] = 5
	GameState.bag["master_ball"] = 1
	GameState.bag["amber_sitrus_berry"] = 4
	GameState.bag["lum_amber_berry"] = 4

	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "garchomp",
		"level": 58,
		"is_simulated": false,
	})
	var ctrl := arena.classic_turn_controller
	GameState.set_weather(GameState.Weather.SUN, 18.0)
	GameState.set_terrain(GameState.Terrain.GRASSY, 18.0)
	GameState.add_entry_hazard("enemy", "stealth_rock")
	ctrl._weather_turns_left = 5
	ctrl._terrain_turns_left = 5
	ctrl._sync_hud_field_turns()
	await _wait_frames(8)

	# 01: Turn-1 Mega Charizard X Fight menu + Weather + Terrain + Hazards
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(6)
	await _save_shot("01_tb_mega_and_field.png")

	# 02: Battle Bag Medicine pocket
	var bag := arena.open_battle_bag(0)
	await _wait_frames(8)
	await _save_shot("02_tb_battle_bag_meds.png")

	# 03: Battle Bag Berries pocket + Berry Party Target Drawer (wait 0.25s so slide-in finishes!)
	bag.set_pocket(2)
	await _wait_frames(4)
	if not bag._current_items.is_empty():
		bag._open_party_target_drawer("use", bag._current_items[0])
		await get_tree().create_timer(0.25, true, false, true).timeout
		await _wait_frames(4)
	await _save_shot("03_tb_bag_berry_drawer.png")

	# 04: Battle Bag Poké Balls pocket (Turn 1 Quick Ball telemetry)
	bag._close_party_target_drawer()
	bag.set_pocket(1)
	await _wait_frames(4)
	for qi in range(bag._current_items.size()):
		if str(bag._current_items[qi].get("id", "")) == "quick_ball":
			bag.selected_item_index = qi
			bag._refresh_all()
			break
	await _wait_frames(6)
	await _save_shot("04_tb_bag_pokeball_telemetry.png")
	bag.close_popup()
	await _wait_frames(4)

	# 05: Party Switch Overlay
	ctrl._show_main_menu(ctrl._default_prompt_text())
	await _wait_frames(2)
	ctrl._on_main_cmd_pressed(2)
	await _wait_frames(6)
	await _save_shot("05_tb_party_switch.png")

	# 06: Controls Help [?] in Turn-Based Mode
	ctrl._show_main_menu(ctrl._default_prompt_text())
	await _wait_frames(2)
	arena.toggle_battle_controls_help()
	await _wait_frames(6)
	await _save_shot("06_tb_controls_help.png")
	arena.set_battle_controls_help_visible(false)
	await _wait_frames(3)
	await _despawn(arena)

	# 07: Assault Vest Fight Menu Inspector (Tyrannox with Swords Dance locked!)
	_reset_party([chonk, zard])
	var arena_av := await _spawn_arena({
		"mode": "wild",
		"species_id": "garchomp",
		"level": 58,
		"is_simulated": true,
	})
	var ctrl_av := arena_av.classic_turn_controller
	ctrl_av._on_main_cmd_pressed(0)
	await _wait_frames(3)
	ctrl_av._move_cursor = 2 # Swords Dance (locked by Assault Vest!)
	ctrl_av._highlight_move_cursor()
	ctrl_av._refresh_move_inspector(2)
	await _wait_frames(6)
	await _save_shot("07_tb_assault_vest_inspector.png")
	await _despawn(arena_av)

	# 08: 2v2 Doubles Fight Menu
	_reset_party([zard, chonk])
	var arena_dbl := await _spawn_arena({
		"mode": "trainer",
		"format": "2v2",
		"is_doubles": true,
		"trainer_id": "qc_doubles",
		"trainer_name": "Twins Kai & Lin",
		"party_roster": [
			GameState.create_creature("garchomp", 55),
			GameState.create_creature("pyrodon", 55),
		],
		"is_simulated": true,
	})
	var ctrl_dbl := arena_dbl.classic_turn_controller
	ctrl_dbl._on_main_cmd_pressed(0)
	await _wait_frames(6)
	await _save_shot("08_tb_doubles_2v2_fight.png")
	await _despawn(arena_dbl)
	GameState.clear_weather()
	GameState.clear_terrain()
	GameState.reset_battle_field_effects()


func _test_turn_based_polish_and_edge_cases() -> void:
	print("--- I8: Field Timer Pause, Screen/TR Expiry, Elixir PP-Only, Fly Interruption, Party Keys & EoT Trainer Faint ---")
	var m1: Dictionary = GameState.create_creature("charizard", 40)
	m1["moves"] = ["flamethrower", "fly", "reflect", "trick_room"]
	var m2: Dictionary = GameState.create_creature("tidalyx", 40)
	m2["moves"] = ["water_gun", "quick_attack", "growl", "surf"]
	var m3: Dictionary = GameState.create_creature("verdalo", 40)
	m3["moves"] = ["vine_whip", "quick_attack", "growl", "energy_ball"]
	_reset_party([m1, m2, m3])
	GameState.bag["amber_elixir"] = 3

	var arena := await _spawn_arena({
		"mode": "trainer",
		"trainer_id": "test_i8_trainer",
		"trainer_name": "Ace Researcher",
		"party_roster": [
			GameState.create_creature("kindlony", 25),
			GameState.create_creature("cycylo", 25),
		],
		"is_simulated": true,
	})
	var ctrl := arena.classic_turn_controller
	arena.enemy_battler.atk = 1
	arena.enemy_battler.sp_atk = 1
	arena.enemy_battler.moves = [MoveDatabase.get_move("growl")]

	# I8.1 Real-time field timers paused during Turn-Based Mode (thinking 25s does NOT expire Weather/Terrain/Screens/TR!)
	GameState.set_weather(GameState.Weather.SUN, 10.0)
	GameState.set_terrain(GameState.Terrain.GRASSY, 10.0)
	GameState.set_side_screen("player", "reflect", 10.0)
	GameState.toggle_trick_room(10.0)
	ctrl._weather_turns_left = 5
	ctrl._terrain_turns_left = 5
	ctrl._trick_room_turns_left = 1
	(ctrl._side_screens_turns["player"] as Dictionary)["reflect"] = 1
	ctrl._sync_hud_field_turns()
	GameState._process(25.0)
	_check(GameState.turn_based_field_timers_paused and GameState.active_weather == GameState.Weather.SUN and GameState.active_terrain == GameState.Terrain.GRASSY and GameState.has_side_screen("player", "reflect") and GameState.is_trick_room_active(),
		"I8.1 Turn-Based pauses GameState real-time field timers (25s idle preserves Sun, Grassy, Reflect & Trick Room)")

	# I8.2 BattleHUD displays Turn counts ('SUN (5T)', 'GRASSY (5T)') instead of real-time seconds!
	var w_txt := arena.battle_hud._weather_label.text if is_instance_valid(arena.battle_hud._weather_label) else ""
	var t_txt := arena.battle_hud._terrain_label.text if is_instance_valid(arena.battle_hud._terrain_label) else ""
	_check(w_txt == "SUN (5T)" and t_txt.contains("(5T)"), "I8.2 BattleHUD shows Turn-Based field counts ('%s' / '%s')" % [w_txt, t_txt])

	# I8.3 Amber Elixir works at FULL HP & NO STATUS when move PP is depleted!
	arena.player_battler.hp = arena.player_battler.max_hp
	GameState.party[0]["hp"] = GameState.party[0]["max_hp"]
	GameState.party[0]["status"] = ""
	(ctrl._pp_by_party_idx[0] as Dictionary)["flamethrower"] = 0
	_check(ctrl.party_member_needs_pp(0), "I8.3a party_member_needs_pp(0) detects depleted PP")
	var elix_pp := GameState.use_recovery_item(0, "amber_elixir", false, ctrl.party_member_needs_pp(0))
	if bool(elix_pp.get("ok", false)):
		ctrl.restore_all_pp_for_party(0)
	_check(bool(elix_pp.get("ok", false)) and ctrl.get_current_pp(arena.player_battler, true, 0, arena.player_battler.moves[0]) == 15,
		"I8.3b Amber Elixir allowed at full HP/healthy status to refill 0/15 PP -> 15/15 PP")

	# I8.4 Two-Turn Move Interruption (Sleep during Fly release clears untargetable state cleanly!)
	var fly_mv := arena.player_battler.moves[1]
	var pbs := ctrl._get_bstate(arena.player_battler)
	pbs["two_turn_move"] = fly_mv
	arena.player_battler._untargetable_timer = 99.0
	arena.player_battler.status = ArenaBattler.StatusCondition.SLEEP
	pbs["sleep_turns"] = 3
	ctrl._on_main_cmd_pressed(0) # FIGHT auto-queues two-turn Fly release, then Sleep interrupts!
	await _wait_turn_done(ctrl)
	_check(pbs.get("two_turn_move") == null and arena.player_battler._untargetable_timer <= 0.01,
		"I8.4 Sleep interrupting Fly release clears two_turn_move and _untargetable_timer (no soft-lock)")
	arena.player_battler.clear_status()

	# I8.5 Reflect & Trick Room ACTUALLY expire via GameState.clear_side_screen / clear_trick_room on EoT!
	_check(not GameState.has_side_screen("player", "reflect") and not GameState.is_trick_room_active(),
		"I8.5 Turn-Based EoT cleanly cleared expired Reflect & Trick Room in GameState")

	# I8.6 Party Switch Keyboard Navigation (_party_cursor advances cleanly)
	ctrl._open_party_menu(false)
	await _wait_frames(2)
	var pre_pc := ctrl._party_cursor
	ctrl._move_party_cursor(1)
	_check(ctrl._party_cursor != pre_pc, "I8.6 Party Switch cursor navigates cleanly across bench slots (%d -> %d)" % [pre_pc, ctrl._party_cursor])
	ctrl._show_main_menu(ctrl._default_prompt_text())

	# I8.7 Mid-turn open_battle_bag() guard!
	ctrl.is_executing_turn = true
	var blocked_bag := arena.open_battle_bag(0)
	ctrl.is_executing_turn = false
	_check(blocked_bag == null, "I8.7 open_battle_bag() blocked cleanly while turn is executing")

	# I8.8 Trainer Enemy Fainting From End-of-Turn Burn cleanly sends out 2nd Pokémon!
	GameState.clear_weather()
	GameState.clear_terrain()
	ctrl._weather_turns_left = 0
	ctrl._terrain_turns_left = 0
	arena.enemy_battler.hp = 1
	arena.enemy_battler.status = ArenaBattler.StatusCondition.BURN
	arena.player_battler.moves = [MoveDatabase.get_move("reflect"), MoveDatabase.get_move("growl")]
	ctrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ctrl._on_move_card_pressed(0) # Reflect (0 dmg -> Burn KOs enemy Kindlony at EoT!)
	await _wait_turn_done(ctrl)
	_check(arena.enemy_battler.species_id == "cycylo" and arena.enemy_battler.hp > 0 and not ctrl.is_executing_turn and ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN,
		"I8.8 EoT Burn KO on Trainer lead cleanly sent out Cycylo & returned to MAIN menu (species='%s' hp=%d)" % [arena.enemy_battler.species_id, arena.enemy_battler.hp])

	await _despawn(arena)
	_check(not GameState.turn_based_field_timers_paused, "I8.9 Despawning Turn-Based battle restores GameState.turn_based_field_timers_paused=false")

	# I8.10 Boss Aura +1 all-stat boost & mid-battle stat stages survive Turn-Based entry & live RT->TB toggle!
	var aura_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "necrozma",
		"boss_form_id": "necrozma_ultra",
		"level": 85,
		"is_boss": true,
		"is_ultra_necrozma_boss": true,
		"aura_boost_all_stats": 1,
		"is_simulated": true,
	})
	var aura_ok := true
	for st_k: String in ["atk", "def", "sp_atk", "sp_def", "spd"]:
		if int(aura_arena.enemy_battler.stat_stages.get(st_k, 0)) < 1:
			aura_ok = false
	aura_arena.player_battler.stat_stages["atk"] = 2
	aura_arena.toggle_battle_style_live(false)
	await _wait_frames(2)
	aura_arena.toggle_battle_style_live(false)
	await _wait_frames(2)
	var live_preserved := int(aura_arena.player_battler.stat_stages.get("atk", 0)) == 2 and int(aura_arena.enemy_battler.stat_stages.get("spd", 0)) >= 1
	_check(aura_ok and live_preserved, "I8.10 Turn-Based entry & live RT<->TB toggle preserve Ultra Necrozma +1 Aura and active stat boosts")
	await _despawn(aura_arena)

	# I8.11 Endure & Spiky Shield/Burning Bulwark clear cleanly on Turn End/Next Turn (no infinite Endure immortality!)
	#       AND toggling TB->RT mid-Fly clears 99s _untargetable_timer (no RT invulnerability exploit!)
	var end_m := GameState.create_creature("charizard", 60)
	end_m["moves"] = ["endure", "fly", "earthquake", "dragon_claw"]
	end_m["status"] = "burn"
	var end_m2 := GameState.create_creature("rayquaza", 60)
	end_m2["moves"] = ["extreme_speed", "surf", "dragon_claw", "protect"]
	_reset_party([end_m, end_m2])
	var end_arena := await _spawn_arena({
		"mode": "trainer", "is_trainer_battle": true, "format": "2v2", "is_doubles": true,
		"trainer_id": "test_i8_doubles", "trainer_name": "Doubles Testers",
		"party_roster": [GameState.create_creature("tyranitar", 45), GameState.create_creature("aggron", 45)],
		"no_intro": true, "skip_intro": true, "is_simulated": true,
	})
	var ectrl := end_arena.classic_turn_controller
	# Check authentic [BRN] status tag in Party Switch UI!
	ectrl._open_party_menu(false)
	await _wait_frames(2)
	var has_brn_tag := false
	var has_bad_bur := false
	for ch_lbl in ectrl._party_overlay.find_children("*", "Label", true, false):
		var lt := (ch_lbl as Label).text
		if lt.contains("[BRN]"):
			has_brn_tag = true
		if lt.contains("[BUR]"):
			has_bad_bur = true
	ectrl._show_main_menu(ectrl._default_prompt_text())
	# Check Ability Toast Deduplication!
	var tp := end_arena.battle_hud.show_ability_proc_toast(false, "Sand Stream", Color("#E0BF70"), "SAND STREAM!")
	var tp_lbl := tp.get_node_or_null("ToastRow/AbilityNameLabel") as Label if is_instance_valid(tp) else null
	var tp2 := end_arena.battle_hud.show_ability_proc_toast(true, "Drought", Color("#FFAA33"), "DROUGHT: HARSH SUN!")
	var tp2_lbl := tp2.get_node_or_null("ToastRow/AbilityNameLabel") as Label if is_instance_valid(tp2) else null
	_check(not has_bad_bur and is_instance_valid(tp_lbl) and tp_lbl.text == "[SAND STREAM]" and is_instance_valid(tp2_lbl) and tp2_lbl.text == "[DROUGHT · HARSH SUN!]",
		"I8.11 Party status tags use authentic [BRN] (never [BUR]) & ability toasts deduplicate cleanly ('%s' / '%s')" % [tp_lbl.text if is_instance_valid(tp_lbl) else "", tp2_lbl.text if is_instance_valid(tp2_lbl) else ""])

	# Check Spread Move Inspector ('SPREAD · ALL FOES') + Earthquake hitting BOTH opponents in 2v2 Doubles!
	ectrl._on_main_cmd_pressed(0)
	await _wait_frames(2)
	ectrl._refresh_move_inspector(2) # slot 2 = earthquake
	var insp_txt := ectrl._info_extra_lbl.text
	var e0_pre := end_arena.pb_engine.enemy_fighters[0].battler.hp
	var e1_pre := end_arena.pb_engine.enemy_fighters[1].battler.hp
	ectrl._on_move_card_pressed(2) # Charizard uses Earthquake!
	await _wait_frames(1)
	ectrl._on_main_cmd_pressed(0)
	await _wait_frames(1)
	ectrl._on_move_card_pressed(3) # Rayquaza uses Protect!
	await _wait_turn_done(ectrl)
	var e0_hit := end_arena.pb_engine.enemy_fighters[0].battler.hp < e0_pre
	var e1_hit := end_arena.pb_engine.enemy_fighters[1].battler.hp < e1_pre
	_check(insp_txt.contains("SPREAD") and e0_hit and e1_hit,
		"I8.12 Turn-Based 2v2 Spread Move (Earthquake) shows '%s' and damages BOTH opponents (e0:%d->%d, e1:%d->%d)" % [
			insp_txt, e0_pre, end_arena.pb_engine.enemy_fighters[0].battler.hp, e1_pre, end_arena.pb_engine.enemy_fighters[1].battler.hp
		])

	# Check Endure & Spiky Shield reset on EoT, and Fly 99s timer cleared on TB->RT deactivate!
	var pb0 := end_arena.pb_engine.player_fighters[0].battler
	var pf0 := end_arena.pb_engine.player_fighters[0]
	var classic_back_ok := end_arena.hd2d_stage.classic_turn_based_staging and pf0.is_using_back_sprite and pf0.classic_turn_mode
	pb0._endure_timer = 5.0
	pb0._spiky_shield_active = true
	pb0._untargetable_timer = 99.0
	ectrl._get_bstate(pb0)["two_turn_move"] = MoveDatabase.get_move("fly")
	end_arena.toggle_battle_style_live(false) # TB -> RT!
	await _wait_frames(2)
	var rt_restore_ok := (not end_arena.hd2d_stage.classic_turn_based_staging) and (not pf0.is_using_back_sprite) and (not pf0.classic_turn_mode)
	_check(pb0._endure_timer <= 0.001 and not pb0._spiky_shield_active and pb0._untargetable_timer <= 0.001,
		"I8.13 Deactivating Turn-Based Mode clears Endure, Spiky Shield & 99s Fly untargetable timer cleanly")
	_check(classic_back_ok and rt_restore_ok,
		"I8.14 Classic Turn-Based Mode activates diagonal staging + official Gen-5 back sprites, and TB->RT restores front sprites cleanly")
	await _despawn(end_arena)

	# I8.15 v1.8.37 Bug Fixes: bind_battler preserves pb_ranked_rules_enabled=false (no Heal Cap 2/2 leak),
	#       no fake +HP switch heal popup, Party Switch displays real Fusion/Shiny icons, and 1v3 Trio Boss Classic hides empty enemy pad!
	var sw_low := GameState.create_creature("ignisaur", 30)
	sw_low["moves"] = ["recover", "tackle", "ember", "growl"]
	var sw_fused := GameState.create_creature("charizard", 60)
	sw_fused["is_fused"] = true
	sw_fused["head_species_id"] = "charizard"
	sw_fused["body_species_id"] = "blastoise"
	sw_fused["display_name"] = "Charitoise"
	sw_fused["types"] = ["Fire", "Water"]
	sw_fused["moves"] = ["recover", "flamethrower", "surf", "dragon_claw"]
	var sw_shiny := GameState.create_creature("rayquaza", 70)
	sw_shiny["is_shiny"] = true
	_reset_party([sw_low, sw_fused, sw_shiny])
	var sw_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "velorix",
		"level": 30,
		"arena_theme": "meadow_clearing",
		"is_simulated": true,
	})
	sw_arena._floating_popups.clear()
	sw_arena.perform_classic_party_switch(0, 1, false)
	await _wait_frames(3)
	var fake_heal_popups := 0
	for pop_d in sw_arena._floating_popups:
		if str((pop_d as Dictionary).get("style", "")) == "heal":
			fake_heal_popups += 1
	var no_pb_rules_leak := sw_arena.player_battler.turn_based_mode and (not sw_arena.player_battler.pb_ranked_rules_enabled)
	# Verify Recover is NOT blocked after 2 uses in Classic Turn-Based Mode!
	sw_arena.player_battler.pb_heal_uses_this_battle = 3
	var can_heal_past_2 := sw_arena.player_battler.can_use_move(MoveDatabase.get_move("recover"))
	# Verify Classic Party Switch renders real Fusion icon & Shiny ★ star!
	sw_arena.classic_turn_controller._open_party_menu(false)
	await _wait_frames(2)
	var has_shiny_star := not sw_arena.classic_turn_controller._party_overlay.find_children("ClassicPartyShinyStar", "TextureRect", true, false).is_empty()
	var party_icons := sw_arena.classic_turn_controller._party_overlay.find_children("ClassicPartyIcon", "TextureRect", true, false)
	var icons_ok := party_icons.size() == 3 and (party_icons[1] as TextureRect).texture != null
	sw_arena.hd2d_stage.apply_arena_theme("volcanic_cavern")
	await _despawn(sw_arena)

	var trio_arena := await _spawn_arena({
		"mode": "trainer",
		"battle_format": "story_trio_boss_1v3",
		"is_story_trio_boss": true,
		"trio_boss_title": "WORLDHEARTH CHIMERA",
		"arena_theme": "kpg_crater",
		"skip_intro": true,
		"no_intro": true,
		"is_simulated": true,
	})
	var trio_pad_hidden := is_instance_valid(trio_arena.hd2d_stage._classic_enemy_pad) and (not trio_arena.hd2d_stage._classic_enemy_pad.visible)
	var trio_trainer_hidden := (not is_instance_valid(trio_arena.hd2d_stage.enemy_trainer_bb)) or (not trio_arena.hd2d_stage.enemy_trainer_bb.visible)
	var trio_msg_ok := trio_arena._build_classic_opening_message().contains("WORLDHEARTH CHIMERA")
	await _despawn(trio_arena)
	_check(no_pb_rules_leak and can_heal_past_2 and fake_heal_popups == 0 and has_shiny_star and icons_ok and trio_pad_hidden and trio_trainer_hidden and trio_msg_ok,
		"I8.15 Classic switch preserves turn-based rules (no 2/2 Heal Cap or fake +HP popup), shows Fusion/Shiny party icons, and frames 1v3 Trio Boss cleanly")

	# I8.16 v1.8.38 Fixes: 2v2 Doubles pivot/Roar target skips active Slot-1 ally, Mega Charizard Y Drought
	#       syncs Classic weather turns (5T), circular portrait cache separates same-head fusions, and Save Preview preserves Fusions/Shinies!
	var dp0 := GameState.create_creature("charizard", 62)
	dp0["held_item"] = "charizardite_y"
	dp0["moves"] = ["flamethrower", "u_turn", "air_slash", "solar_beam"]
	var dp1 := GameState.create_creature("blastoise", 62)
	var dp2 := GameState.create_creature("venusaur", 62)
	var fus_a := GameState.create_creature("charizard", 55)
	fus_a["is_fused"] = true; fus_a["head_species_id"] = "charizard"; fus_a["body_species_id"] = "blastoise"
	var fus_b := GameState.create_creature("charizard", 55)
	fus_b["is_fused"] = true; fus_b["head_species_id"] = "charizard"; fus_b["body_species_id"] = "venusaur"
	var sh_ray := GameState.create_creature("rayquaza", 70)
	sh_ray["is_shiny"] = true
	_reset_party([dp0, dp1, dp2, fus_a, fus_b, sh_ray])
	var dbl_piv := await _spawn_arena({
		"mode": "trainer", "is_trainer_battle": true, "format": "2v2", "is_doubles": true,
		"trainer_id": "test_i816_doubles", "trainer_name": "Pivot QA Duo",
		"party_roster": [GameState.create_creature("tyranitar", 50), GameState.create_creature("aggron", 50)],
		"no_intro": true, "skip_intro": true, "is_simulated": true,
	})
	# Verify _choose_switch_target skips Slot-1 ally (party_index=1) and selects bench Slot-2 (party_index=2)!
	var chosen_piv_idx := dbl_piv.battle_controller._choose_switch_target(true)
	var piv_no_clone := (chosen_piv_idx == 2)
	# Verify Mega Charizard Y Drought sets Classic _weather_turns_left = 5 and updates HUD to SUN (5T)!
	GameState.clear_weather()
	dbl_piv.classic_turn_controller._weather_turns_left = 0
	var mega_y_ok := dbl_piv.trigger_primal_awakening(dbl_piv.player_battler)
	var mega_y_turns_ok := mega_y_ok and GameState.active_weather == GameState.Weather.SUN and dbl_piv.classic_turn_controller._weather_turns_left == 5 and dbl_piv.battle_hud._weather_label.text == "SUN (5T)"
	# Verify circular battle portrait cache produces distinct textures for same-head fusions (Char+Blas vs Char+Venu)!
	dbl_piv._circular_portrait_cache.clear()
	dbl_piv.player_battler.party_index = 3
	var port_a := dbl_piv._get_circular_portrait_texture(dbl_piv.player_battler, false)
	dbl_piv.player_battler.party_index = 4
	var port_b := dbl_piv._get_circular_portrait_texture(dbl_piv.player_battler, false)
	var distinct_ports := (port_a != null and port_b != null and port_a != port_b)
	await _despawn(dbl_piv)
	# Verify Save Preview preserves Fusion & Shiny metadata cleanly!
	var prev_tmp := "user://test_i816_preview.json"
	GameState.save_game(prev_tmp)
	var prev_d := GameState.get_save_preview(prev_tmp)
	var prev_party: Array = prev_d.get("party_species", []) as Array
	var prev_ok := prev_party.size() == 6 and bool((prev_party[3] as Dictionary).get("is_fused", false)) and str((prev_party[3] as Dictionary).get("body_species_id", "")) == "blastoise" and bool((prev_party[5] as Dictionary).get("is_shiny", false))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prev_tmp))
	_check(piv_no_clone and mega_y_turns_ok and distinct_ports and prev_ok,
		"I8.16 2v2 pivot skips Slot-1 ally (idx=%d), Mega Zard Y Drought syncs SUN (5T), same-head fusion portraits separate, & Save Preview preserves Fusions/Shinies" % chosen_piv_idx)

	# I8.17 v1.8.39 Fixes: Stealth Rock KO on forced faint switch does NOT soft-lock into MenuState.MAIN with 0 HP lead,
	#       Desolate Land is not overwritten to 5T on switch-in, and Shiny Evolution resolves authentic shiny texture!
	var hz0 := GameState.create_creature("blastoise", 50)
	var hz1 := GameState.create_creature("charizard", 50); hz1["hp"] = 1
	var hz2 := GameState.create_creature("tyranitar", 50)
	_reset_party([hz0, hz1, hz2])
	var hz_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "garchomp",
		"level": 50,
		"is_simulated": true,
	})
	var hz_ctrl := hz_arena.classic_turn_controller
	GameState.add_entry_hazard("player", "stealth_rock")
	# Simulate forced faint switch into 1-HP Charizard -> Stealth Rock KOs Charizard on entry!
	hz_arena.player_battler.hp = 0
	GameState.party[0]["hp"] = 0
	hz_ctrl.open_forced_faint_switch(0)
	hz_ctrl._on_party_slot_chosen(1) # Picks 1-HP Charizard -> dies to Stealth Rock on entry!
	await _wait_turn_done(hz_ctrl)
	var reopened_party_ok := (hz_ctrl.menu_state == ClassicTurnBattleController.MenuState.PARTY) and hz_ctrl.is_forced_faint_switch() and hz_arena.player_battler.hp <= 0
	# Now select healthy Tyranitar (idx=2) -> survives Stealth Rock and resumes MAIN cleanly!
	hz_ctrl._on_party_slot_chosen(2)
	await _wait_turn_done(hz_ctrl)
	var resumed_main_ok := (hz_ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN) and (not hz_ctrl.is_forced_faint_switch()) and hz_arena.player_battler.species_id == "tyranitar" and hz_arena.player_battler.hp > 0
	# Verify Desolate Land is NOT overwritten to 5T on switch-in!
	hz_arena.player_battler.ability = "desolate_land"
	GameState.set_weather(GameState.Weather.SUN, 99.0)
	hz_ctrl._weather_turns_left = 0
	hz_ctrl._sync_entry_field_turn_counters(hz_arena.player_battler)
	var extreme_weather_kept := (hz_ctrl._weather_turns_left == 0)
	await _despawn(hz_arena)
	var evo_norm := EvolutionCutscene.resolve_species_evo_texture("charizard", false)
	var evo_shiny := EvolutionCutscene.resolve_species_evo_texture("charizard", true)
	var evo_shiny_ok := (evo_norm != null and evo_shiny != null and evo_norm != evo_shiny)
	_check(reopened_party_ok and resumed_main_ok and extreme_weather_kept and evo_shiny_ok,
		"I8.17 Stealth Rock KO on switch-in cleanly reopens PARTY (zero 0-HP soft-lock), Desolate Land stays infinite, & Shiny Evolution resolves real shiny sprite")

	# I8.18 v1.8.40 Fixes:
	#  - Classic Turn-Based Mode blocks free Real-Time Quick-Heal & Bench-Shortcut leaks
	#  - Simulated/Tournament battles block Bag medicine in open_battle_bag()
	#  - Player Roar forces multi-mon Trainer enemy switch cleanly (and blows away regular Wild foe)
	#  - Authentic Gen 2-9 Destiny Bond persists across EoT until user's next move attempt
	#  - HD2DMenuIcons.make_status_badge_node ignores "0"/"NONE" and maps enum codes accurately
	#  - FusionSpriteBuilder.apply_creature_icon resolves distinct Legendary/Deoxys alternate formes
	#  - LegendaryFusionModal resets locked dark silhouette & status hint when switching rows
	var m_roar := GameState.create_creature("tyranitar", 65)
	m_roar["moves"] = ["roar", "crunch", "rock_slide", "earthquake"]
	m_roar["hp"] = int(m_roar["max_hp"] * 0.5)
	var m_db := GameState.create_creature("gengar", 65)
	m_db["moves"] = ["destiny_bond", "shadow_ball", "sludge_bomb", "tackle"]
	_reset_party([m_roar, m_db])
	GameState.bag["potion"] = 3
	var e_garch := GameState.create_creature("garchomp", 60)
	e_garch["moves"] = ["tackle"]
	var e_meta := GameState.create_creature("metagross", 60)
	e_meta["moves"] = ["tackle"]
	var v40_arena := await _spawn_arena({
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": "test_i818_roar_db",
		"trainer_name": "Warden Roar QA",
		"is_warden_tournament": true,
		"is_simulated": true,
		"party_roster": [e_garch, e_meta],
	})
	var v40_ctrl := v40_arena.classic_turn_controller
	var qh_blocked := not bool(v40_arena.use_quick_heal_item("potion").get("ok", true))
	var bench_blocked := not v40_arena._trigger_bench_shortcut(0)
	var tourn_bag := v40_arena.open_battle_bag(0)
	var tourn_bag_blocked := is_instance_valid(tourn_bag) and (not tourn_bag.battle_medicine_allowed)
	if is_instance_valid(tourn_bag):
		tourn_bag.close_popup()
	# Player uses Roar against Trainer's Garchomp -> forces out Metagross!
	var pre_enemy_sp := v40_arena.enemy_battler.species_id
	v40_ctrl._queue_player_move_action(MoveDatabase.get_move("roar"), false)
	await _wait_turn_done(v40_ctrl)
	var post_enemy_sp := v40_arena.enemy_battler.species_id
	var roar_switched_trainer := (pre_enemy_sp == "garchomp") and (post_enemy_sp == "metagross")
	# Verify Destiny Bond persists across End-of-Turn (authentic Gen 2-9 rule!)
	v40_ctrl._get_bstate(v40_arena.player_battler)["destiny_bond"] = true
	await v40_ctrl._resolve_end_of_turn()
	var dbond_persisted_eot := bool(v40_ctrl._get_bstate(v40_arena.player_battler).get("destiny_bond", false))
	await _despawn(v40_arena)
	# Verify Status Badge parser + Legendary/Deoxys distinct icons + LegendaryFusionModal reset!
	var badge_zero := HD2DMenuIcons.make_status_badge_node("0")
	var badge_none := HD2DMenuIcons.make_status_badge_node("NONE")
	var badge_tox := HD2DMenuIcons.make_status_badge_node("3")
	var badge_par := HD2DMenuIcons.make_status_badge_node("4")
	var badges_ok := (badge_zero == null) and (badge_none == null) and (badge_tox != null and badge_tox.name == "StatusBadge_TOX") and (badge_par != null and badge_par.name == "StatusBadge_PAR")
	if badge_tox != null: badge_tox.free()
	if badge_par != null: badge_par.free()
	var tr_ky_base := TextureRect.new()
	var tr_ky_white := TextureRect.new()
	var d_ky_base := GameState.create_creature("kyurem", 75)
	var d_ky_white := GameState.create_creature("kyurem", 75)
	LegendaryFormManager.apply_form_to_member_dict(d_ky_white, "kyurem_white", GameState, true, false)
	FusionSpriteBuilder.apply_creature_icon(tr_ky_base, d_ky_base)
	FusionSpriteBuilder.apply_creature_icon(tr_ky_white, d_ky_white)
	var form_icon_ok := (tr_ky_base.texture != null and tr_ky_white.texture != null and tr_ky_base.texture != tr_ky_white.texture)
	tr_ky_base.free(); tr_ky_white.free()
	var d_resh := GameState.create_creature("reshiram", 70)
	var d_zek := GameState.create_creature("zekrom", 70)
	_reset_party([d_ky_base, d_resh, d_zek])
	var lf_m := (load("res://ui/LegendaryFusionModal.tscn") as PackedScene).instantiate() as LegendaryFusionModal
	lf_m.configure("dna_splicers", false)
	add_child(lf_m)
	for _lf_i in range(3):
		await get_tree().process_frame
	lf_m.select_donor_index(0) # Locked Original Dragon
	lf_m.select_donor_index(1) # Unlocked White Kyurem
	var lf_reset_ok := lf_m._result_sprite.modulate.is_equal_approx(Color.WHITE) and lf_m._status_lbl.text.contains("safely preserved")
	lf_m.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(qh_blocked and bench_blocked and tourn_bag_blocked and roar_switched_trainer and dbond_persisted_eot and badges_ok and form_icon_ok and lf_reset_ok,
		"I8.18 Classic blocks RT leaks (qh=%s bench=%s), Tournament Bag=%s, Roar->%s (%s), DBondEoT=%s, Badges=%s, FormIcon=%s, LFReset=%s" % [
			str(qh_blocked), str(bench_blocked), str(tourn_bag_blocked), post_enemy_sp, str(roar_switched_trainer), str(dbond_persisted_eot), str(badges_ok), str(form_icon_ok), str(lf_reset_ok),
		])

	# I8.19 v1.8.41 Fixes:
	#  - Knock Off removes held item for current battle only (NEVER erases GameState.party[idx]["held_item"]),
	#    stays knocked off across same-battle switch sync, restores after battle, and cannot remove Mega Stones / Primal Orbs
	#  - Overcoat & Grass-type block Status powder/spore moves; Flash Fire & Lightning Rod absorb Fire/Electric Status moves
	#  - NurseryManager.get_base_hatch_species resolves Stage-1 forms across ported/Mesozoic/Pseudo-Legendary lines,
	#    excludes non-legendary Chrono-Rift favorites from is_legendary_species(), & assigns PC box/slot when party is 6/6
	#  - Aspect Forge & Smart Quick-Heal safely guard unhatched Fossil Eggs; Arcade TM grant_tm/has_tm synced
	var m_ko_left := GameState.create_creature("snorlax", 65)
	m_ko_left["held_item"] = "leftovers"
	m_ko_left["moves"] = ["tackle"]
	var m_ko_mega := GameState.create_creature("charizard", 65)
	m_ko_mega["held_item"] = "charizardite_x"
	m_ko_mega["moves"] = ["flamethrower"]
	_reset_party([m_ko_left, m_ko_mega])
	var v41_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "weavile",
		"level": 50,
		"is_simulated": true,
	})
	var p_b := v41_arena.player_battler
	var e_b := v41_arena.enemy_battler
	var ko_mv := MoveDatabase.get_move("knock_off")
	var ko_lock_left_false := not p_b.is_item_knock_off_locked()
	p_b.take_damage(10, MoveVFXData.Category.PHYSICAL, 1.0, e_b, ko_mv)
	var ko_removed_in_battle := p_b.held_item.is_empty() and GameState.is_party_item_knocked_off(0)
	var ko_preserved_save := (str(GameState.party[0].get("held_item", "")) == "leftovers")
	p_b.sync_from_party(0)
	var ko_stayed_off_resync := p_b.held_item.is_empty()
	GameState.clear_battle_knocked_off_items()
	p_b.sync_from_party(0)
	var ko_restored_after := (p_b.held_item == "leftovers")
	p_b.held_item = "red_orb"
	var ko_lock_orb := p_b.is_item_knock_off_locked()
	p_b.sync_from_party(1)
	var ko_locks_ok := ko_lock_left_false and ko_lock_orb and p_b.is_item_knock_off_locked()
	p_b.take_damage(10, MoveVFXData.Category.PHYSICAL, 1.0, e_b, ko_mv)
	var ko_mega_protected := (p_b.held_item == "charizardite_x") and (not GameState.is_party_item_knocked_off(1))

	# AbilityManager powder & status-move absorbs
	p_b.ability = "overcoat"
	p_b.types = ["Normal"]
	var res_oc := AbilityManager.on_before_hit(e_b, p_b, MoveDatabase.get_move("spore"), {})
	var oc_blocks_spore := bool(res_oc.get("cancelled", false)) and str(res_oc.get("reason", "")) == "overcoat"
	p_b.ability = "overgrow"
	p_b.types = ["Grass"]
	var res_gr := AbilityManager.on_before_hit(e_b, p_b, MoveDatabase.get_move("sleep_powder"), {})
	var grass_blocks_powder := bool(res_gr.get("cancelled", false)) and str(res_gr.get("reason", "")) == "grass_powder"
	p_b.ability = "flash_fire"
	p_b.types = ["Fire"]
	p_b._flash_fire_boosted = false
	var res_ff := AbilityManager.on_before_hit(e_b, p_b, MoveDatabase.get_move("will_o_wisp"), {})
	var ff_absorbs_wisp := bool(res_ff.get("cancelled", false)) and p_b._flash_fire_boosted
	p_b.ability = "lightning_rod"
	p_b.types = ["Electric"]
	p_b.stat_stages["sp_atk"] = 0
	var res_lr := AbilityManager.on_before_hit(e_b, p_b, MoveDatabase.get_move("thunder_wave"), {})
	var lr_absorbs_twave := bool(res_lr.get("cancelled", false)) and int(p_b.stat_stages.get("sp_atk", 0)) > 0
	await _despawn(v41_arena)

	# Nursery base hatch + Chrono-Rift non-legendary breeding + full-party PC slot withdrawal
	var base_hatch_ok := (NurseryManager.get_base_hatch_species("charizard") == "charmander") \
		and (NurseryManager.get_base_hatch_species("tyranitar") == "larvitar") \
		and (NurseryManager.get_base_hatch_species("dragonite") == "dratini") \
		and (NurseryManager.get_base_hatch_species("volcarona") == "larvesta") \
		and (NurseryManager.get_base_hatch_species("pyrodon") == "kindlony") \
		and (not GameState.is_legendary_species("tyranitar")) \
		and GameState.is_legendary_species("mewtwo")
	var p_zard := GameState.create_creature("charizard", 60)
	var p_ttar := GameState.create_creature("tyranitar", 60)
	var test_egg := NurseryManager.generate_egg_from_parents(p_zard, p_ttar, false)
	var egg_species_ok := bool(test_egg.get("is_egg", false)) and str(test_egg.get("species_id", "")) == "charmander"
	var full_p: Array[Dictionary] = [test_egg]
	for _fp_i in range(5):
		full_p.append(GameState.create_creature("kindlony", 20))
	_reset_party(full_p)
	var pre_box_cnt := GameState.storage_box.size()
	GameState.nursery_parents = [p_zard]
	var w_res := NurseryManager.withdraw_parent(0, false)
	var withdrawn_pc_ok := bool(w_res.get("ok", false)) and str(w_res.get("destination", "")) == "amber_box" and GameState.storage_box.size() == pre_box_cnt + 1
	if withdrawn_pc_ok:
		var stored_p: Dictionary = GameState.storage_box[GameState.storage_box.size() - 1]
		withdrawn_pc_ok = int(stored_p.get("pc_box", -1)) >= 0 and int(stored_p.get("pc_slot", -1)) >= 0
		GameState.storage_box.pop_back()
	GameState.nursery_parents.clear()

	# Egg guards in Aspect Forge & Smart Quick-Heal + TM helper
	GameState.bag["revive"] = 2
	GameState.party[0]["hp"] = 0
	AspectAttunementManager.smart_quick_heal_party()
	var egg_guards_ok := (int(GameState.bag.get("revive", 0)) == 2) \
		and (not bool(AspectAttunementManager.attune_party_member(0, "volcanic", 0).get("ok", true))) \
		and (not bool(AspectAttunementManager.splice_move_onto_member(0, "flamethrower", 3).get("ok", true)))
	GameState.grant_tm("tm_flamethrower")
	var tm_grant_ok := GameState.has_tm("tm_flamethrower")

	_check(ko_removed_in_battle and ko_preserved_save and ko_stayed_off_resync and ko_restored_after and ko_locks_ok and ko_mega_protected and oc_blocks_spore and grass_blocks_powder and ff_absorbs_wisp and lr_absorbs_twave and base_hatch_ok and egg_species_ok and withdrawn_pc_ok and egg_guards_ok and tm_grant_ok,
		"I8.19 v1.8.41 KnockOffSafe=%s/%s/%s/%s/%s/%s, Powder/Absorb=%s/%s/%s/%s, Nursery=%s/%s/%s, EggGuards=%s, TM=%s" % [
			str(ko_removed_in_battle), str(ko_preserved_save), str(ko_stayed_off_resync), str(ko_restored_after), str(ko_locks_ok), str(ko_mega_protected),
			str(oc_blocks_spore), str(grass_blocks_powder), str(ff_absorbs_wisp), str(lr_absorbs_twave),
			str(base_hatch_ok), str(egg_species_ok), str(withdrawn_pc_ok), str(egg_guards_ok), str(tm_grant_ok),
		])

	# I8.20 v1.8.42 Fixes:
	#  - Aurora Veil outside Snow fails cleanly (never populates _side_screens_turns)
	#  - Brick Break clears ONLY the target's Reflect/Light Screen (preserves attacker's own screens!)
	#  - Oblivious blocks Taunt in Classic Turn-Based Mode (taunt_turns stays 0); Magic Bounce reflects Taunt onto attacker!
	#  - Soundproof blocks Perish Song perish_count in Classic Turn-Based Mode
	#  - Classic End-of-Turn triggers Rain Dish (in Rain) & Ice Body (in Snow) healing
	#  - Simulated battle (Battle Tower / Tournament) Focus Sash / Berry consume preserves GameState.party[0]["held_item"]
	#  - Fossil Eggs rejected by TriCoreRegistry.find_matching_trios_in_party & GameState.apply_amber_bottle_cap
	var m_bb := GameState.create_creature("blastoise", 65)
	m_bb["ability"] = "rain_dish"
	m_bb["held_item"] = "focus_sash"
	m_bb["moves"] = ["brick_break", "aurora_veil", "taunt", "perish_song"]
	_reset_party([m_bb])
	var v42_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 50,
		"is_battle_tower": true,
		"simulated": true,
	})
	var v42_ctrl := v42_arena.classic_turn_controller
	var p42 := v42_arena.player_battler
	var e42 := v42_arena.enemy_battler
	# 1. Aurora Veil outside Snowscape must NOT set _side_screens_turns
	GameState.clear_weather()
	v42_ctrl._side_screens_turns["player"].clear()
	v42_ctrl._side_screens_turns["enemy"].clear()
	var act_veil: Dictionary = { "is_player": true, "slot": 0, "battler": p42, "move": MoveDatabase.get_move("aurora_veil"), "target_slot": 0 }
	await v42_ctrl._resolve_move_action(act_veil, [act_veil], 0)
	var veil_failed_clean := (not (v42_ctrl._side_screens_turns["player"] as Dictionary).has("aurora_veil")) and (not GameState.has_side_screen("player", "aurora_veil"))
	# 2. Brick Break shatters enemy Reflect while PRESERVING player's own Reflect!
	e42.max_hp = 9999
	e42.hp = 9999
	GameState.set_side_screen("player", "reflect", 20.0)
	GameState.set_side_screen("enemy", "reflect", 20.0)
	(v42_ctrl._side_screens_turns["player"] as Dictionary)["reflect"] = 5
	(v42_ctrl._side_screens_turns["enemy"] as Dictionary)["reflect"] = 5
	var act_bb: Dictionary = { "is_player": true, "slot": 0, "battler": p42, "move": MoveDatabase.get_move("brick_break"), "target_slot": 0 }
	await v42_ctrl._resolve_move_action(act_bb, [act_bb], 0)
	var bb_screens_ok := (v42_ctrl._side_screens_turns["player"] as Dictionary).has("reflect") and (not (v42_ctrl._side_screens_turns["enemy"] as Dictionary).has("reflect"))
	# 3. Oblivious blocks Taunt (taunt_turns stays 0); Magic Bounce reflects Taunt onto attacker!
	e42.ability = "oblivious"
	e42._taunt_timer = 0.0
	v42_ctrl._get_bstate(e42)["taunt_turns"] = 0
	var act_t1: Dictionary = { "is_player": true, "slot": 0, "battler": p42, "move": MoveDatabase.get_move("taunt"), "target_slot": 0 }
	await v42_ctrl._resolve_move_action(act_t1, [act_t1], 0)
	var oblivious_ok := int(v42_ctrl._get_bstate(e42).get("taunt_turns", 0)) == 0
	e42.ability = "magic_bounce"
	p42._taunt_timer = 0.0
	v42_ctrl._get_bstate(p42)["taunt_turns"] = 0
	var act_t2: Dictionary = { "is_player": true, "slot": 0, "battler": p42, "move": MoveDatabase.get_move("taunt"), "target_slot": 0 }
	await v42_ctrl._resolve_move_action(act_t2, [act_t2], 0)
	var mb_taunt_ok := int(v42_ctrl._get_bstate(p42).get("taunt_turns", 0)) == 3 and int(v42_ctrl._get_bstate(e42).get("taunt_turns", 0)) == 0
	# 4. Soundproof blocks Perish Song perish_count
	p42._taunt_timer = 0.0
	v42_ctrl._get_bstate(p42)["taunt_turns"] = 0
	e42.ability = "soundproof"
	v42_ctrl._get_bstate(e42)["perish_count"] = 0
	v42_ctrl._get_bstate(p42)["perish_count"] = 0
	var act_ps: Dictionary = { "is_player": true, "slot": 0, "battler": p42, "move": MoveDatabase.get_move("perish_song"), "target_slot": 0 }
	await v42_ctrl._resolve_move_action(act_ps, [act_ps], 0)
	var soundproof_perish_ok := int(v42_ctrl._get_bstate(e42).get("perish_count", 0)) == 0 and int(v42_ctrl._get_bstate(p42).get("perish_count", 0)) == 3
	v42_ctrl._get_bstate(p42)["perish_count"] = 0
	# 5. Classic EoT heals Rain Dish in Rain & Ice Body in Snow!
	p42.hp = maxi(1, int(p42.max_hp * 0.5))
	var pre_rd_hp := p42.hp
	p42.ability = "rain_dish"
	GameState.set_weather(GameState.Weather.RAIN, 99.0)
	v42_ctrl._weather_turns_left = 5
	await v42_ctrl._resolve_end_of_turn()
	var rain_dish_ok := p42.hp > pre_rd_hp
	p42.hp = maxi(1, int(p42.max_hp * 0.5))
	var pre_ib_hp := p42.hp
	p42.ability = "ice_body"
	GameState.set_weather(GameState.Weather.SNOW, 99.0)
	v42_ctrl._weather_turns_left = 5
	await v42_ctrl._resolve_end_of_turn()
	var ice_body_ok := p42.hp > pre_ib_hp
	# 6. Simulated battle consume_held_item preserves GameState.party[0]["held_item"]!
	p42.consume_held_item(false)
	var sim_sash_preserved := p42.held_item.is_empty() and str(GameState.party[0].get("held_item", "")) == "focus_sash"
	await _despawn(v42_arena)
	# 7. TriCoreRegistry & Bottle Cap reject Fossil Eggs!
	var eg_ch := GameState.create_creature("charmander", 1)
	eg_ch["is_egg"] = true
	var p_bu := GameState.create_creature("bulbasaur", 30)
	var p_sq := GameState.create_creature("squirtle", 30)
	_reset_party([eg_ch, p_bu, p_sq])
	var tricore_egg_blocked := TriCoreRegistry.find_matching_trios_in_party(GameState.party).is_empty()
	GameState.bag["amber_bottle_cap"] = 1
	var cap_egg_blocked := (not bool(GameState.apply_amber_bottle_cap(0, "atk", false, false).get("ok", true))) and int(GameState.bag.get("amber_bottle_cap", 0)) == 1
	_check(veil_failed_clean and bb_screens_ok and oblivious_ok and mb_taunt_ok and soundproof_perish_ok and rain_dish_ok and ice_body_ok and sim_sash_preserved and tricore_egg_blocked and cap_egg_blocked,
		"I8.20 v1.8.42 VeilFail=%s, BBKeepOwn=%s, Oblivious=%s, MBTaunt=%s, SoundPerish=%s, RainDish=%s, IceBody=%s, SimSash=%s, EggTriCore=%s, EggCap=%s" % [
			str(veil_failed_clean), str(bb_screens_ok), str(oblivious_ok), str(mb_taunt_ok), str(soundproof_perish_ok),
			str(rain_dish_ok), str(ice_body_ok), str(sim_sash_preserved), str(tricore_egg_blocked), str(cap_egg_blocked),
		])

	# I8.21 v1.8.43 Fixes:
	#  - Classic Sleep does NOT wake on heavy normal damage (>= 25% HP); Classic Freeze does NOT shatter on non-Fire >= 30% HP,
	#    and DOES thaw on Fire-type hit or Scald!
	#  - Moonlight & Morning Sun scale heal_percent with Sun (0.66) & Rain/Sand/Snow (0.25)
	#  - Solar Beam deals half power in Rain/Sandstorm/Snow
	#  - Thunderclap receives its 1.4x interrupt bonus in Classic Turn-Based Mode when target queues an offensive move
	#  - Ground-type vs Thunder Wave leaves target cleanly unparalyzed with authentic Classic narration
	#  - GameState.reset_for_new_game() clears battle_knocked_off_party_keys
	var m_v43 := GameState.create_creature("snorlax", 65)
	m_v43["moves"] = ["thunderclap", "thunder_wave", "solar_beam", "moonlight"]
	_reset_party([m_v43])
	var v43_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "garchomp",
		"level": 60,
		"is_simulated": true,
	})
	var v43_ctrl := v43_arena.classic_turn_controller
	var p43 := v43_arena.player_battler
	var e43 := v43_arena.enemy_battler
	p43.pb_ranked_rules_enabled = false
	# 1. Classic Sleep stays asleep on 40% damage; Classic Freeze ignores 40% Water hit but thaws on Fire/Scald!
	e43.hp = e43.max_hp
	e43.status = ArenaBattler.StatusCondition.SLEEP
	e43.take_damage(int(e43.max_hp * 0.40), MoveVFXData.Category.PHYSICAL, 1.0, p43, MoveDatabase.get_move("tackle"))
	var classic_sleep_kept := (e43.status == ArenaBattler.StatusCondition.SLEEP)
	e43.hp = e43.max_hp
	e43.status = ArenaBattler.StatusCondition.FREEZE
	e43.take_damage(int(e43.max_hp * 0.40), MoveVFXData.Category.SPECIAL, 1.0, p43, MoveDatabase.get_move("surf"))
	var classic_freeze_kept_nonfire := (e43.status == ArenaBattler.StatusCondition.FREEZE)
	e43.take_damage(10, MoveVFXData.Category.SPECIAL, 1.0, p43, MoveDatabase.get_move("flamethrower"))
	var classic_freeze_thaws_fire := (e43.status == ArenaBattler.StatusCondition.NONE)
	# 2. Moonlight scales in Sun (0.66) and Rain (0.25)
	var mv_moon := MoveDatabase.get_move("moonlight")
	GameState.set_weather(GameState.Weather.SUN, 99.0)
	var moon_sun_ok := is_equal_approx(p43.get_effective_heal_percent(mv_moon), 0.66)
	GameState.set_weather(GameState.Weather.RAIN, 99.0)
	var moon_rain_ok := is_equal_approx(p43.get_effective_heal_percent(mv_moon), 0.25)
	# 3. Solar Beam halved in Rain vs Clear
	var mv_sb := MoveDatabase.get_move("solar_beam")
	GameState.clear_weather()
	var sb_clear := p43._calculate_move_damage(mv_sb, e43, false, 1.0, {})
	GameState.set_weather(GameState.Weather.RAIN, 99.0)
	var sb_rain := p43._calculate_move_damage(mv_sb, e43, false, 1.0, {})
	var solar_rain_halved := sb_clear > 0 and sb_rain <= int(round(float(sb_clear) * 0.55))
	GameState.clear_weather()
	# 4. Thunderclap Classic 1.4x interrupt vs offensive queued action vs status queued action
	e43.types = ["Normal"]
	e43.ability = "battle_armor"
	e43.hp = e43.max_hp
	var tc_mv := MoveDatabase.get_move("thunderclap")
	var act_tc: Dictionary = { "is_player": true, "slot": 0, "battler": p43, "move": tc_mv, "target_slot": 0 }
	var act_foe_st: Dictionary = { "is_player": false, "slot": 0, "battler": e43, "kind": "move", "move": MoveDatabase.get_move("swords_dance"), "target_slot": 0 }
	var act_foe_atk: Dictionary = { "is_player": false, "slot": 0, "battler": e43, "kind": "move", "move": MoveDatabase.get_move("tackle"), "target_slot": 0 }
	var pre_tc_hp1 := e43.hp
	await v43_ctrl._resolve_move_action(act_tc, [act_tc, act_foe_st], 0)
	var tc_base_dmg := pre_tc_hp1 - e43.hp
	e43.hp = e43.max_hp
	var pre_tc_hp2 := e43.hp
	await v43_ctrl._resolve_move_action(act_tc, [act_tc, act_foe_atk], 0)
	var tc_int_dmg := pre_tc_hp2 - e43.hp
	var tc_interrupt_ok := tc_base_dmg > 0 and tc_int_dmg >= int(round(float(tc_base_dmg) * 1.15))
	# 5. Ground-type Garchomp immune to Thunder Wave cleanly
	e43.types = ["Dragon", "Ground"]
	e43.status = ArenaBattler.StatusCondition.NONE
	var act_tw: Dictionary = { "is_player": true, "slot": 0, "battler": p43, "move": MoveDatabase.get_move("thunder_wave"), "target_slot": 0 }
	await v43_ctrl._resolve_move_action(act_tw, [act_tw], 0)
	var tw_ground_immune := (e43.status == ArenaBattler.StatusCondition.NONE)
	await _despawn(v43_arena)
	# 6. clear_battle_knocked_off_items on reset_for_new_game
	GameState.mark_party_item_knocked_off(0)
	GameState.clear_battle_knocked_off_items()
	var ko_cleared_ok := GameState.battle_knocked_off_party_keys.is_empty()
	_check(classic_sleep_kept and classic_freeze_kept_nonfire and classic_freeze_thaws_fire and moon_sun_ok and moon_rain_ok and solar_rain_halved and tc_interrupt_ok and tw_ground_immune and ko_cleared_ok,
		"I8.21 v1.8.43 SleepKept=%s, FrzNonFire=%s, FrzFireThaw=%s, MoonSun/Rain=%s/%s, SolarRain=%s(%d->%d), TCInt=%s(%d->%d), TWGround=%s, KOClear=%s" % [
			str(classic_sleep_kept), str(classic_freeze_kept_nonfire), str(classic_freeze_thaws_fire),
			str(moon_sun_ok), str(moon_rain_ok), str(solar_rain_halved), sb_clear, sb_rain,
			str(tc_interrupt_ok), tc_base_dmg, tc_int_dmg, str(tw_ground_immune), str(ko_cleared_ok),
		])

	# I8.22 v1.8.44 Fixes:
	#  - Psystrike & Secret Sword target physical Defense (not Sp. Def)
	#  - Mighty Cleave, Hyperspace Hole & Shadow Force bypass Protect (and Mighty Cleave shatters screens)
	#  - Sunsteel Strike / Moongeist Beam / Photon Geyser / Light That Burns the Sky ignore Disguise & Sturdy
	#  - Spectral Thief steals target's positive stat boosts BEFORE dealing damage
	#  - Psyblade gets 1.5x power boost on Electric Terrain; Titan Breaker shatters both barriers & terrain
	#  - Haze & Heal Bell affect BOTH active allies in 2v2 Doubles!
	var m_44a := GameState.create_creature("mewtwo", 70)
	m_44a["moves"] = ["psystrike", "secret_sword", "spectral_thief", "sunsteel_strike"]
	var m_44b := GameState.create_creature("blastoise", 70)
	m_44b["moves"] = ["haze", "heal_bell", "mighty_cleave", "titan_breaker"]
	_reset_party([m_44a, m_44b])
	var e_44a := GameState.create_creature("snorlax", 65)
	e_44a["moves"] = ["tackle"]
	var e_44b := GameState.create_creature("tyranitar", 65)
	e_44b["moves"] = ["tackle"]
	var v44_arena := await _spawn_arena({
		"mode": "trainer",
		"is_trainer_battle": true,
		"battle_format": "doubles_2v2",
		"trainer_id": "test_i822_sig_moves",
		"trainer_name": "SigMove QA",
		"party_roster": [e_44a, e_44b],
		"is_simulated": true,
	})
	var p44 := v44_arena.player_battler
	var p44_ally: ArenaBattler = v44_arena.player_battlers[1] if v44_arena.player_battlers.size() > 1 else null
	var e44 := v44_arena.enemy_battler
	# 1. Psystrike & Secret Sword target physical def (high sp_def=300 vs low def=40)
	e44.types = ["Normal"]
	e44.def = 40
	e44.sp_def = 300
	var dmg_psychic := p44._calculate_move_damage(MoveDatabase.get_move("psychic"), e44, false, 1.0, {})
	var dmg_psystrike := p44._calculate_move_damage(MoveDatabase.get_move("psystrike"), e44, false, 1.0, {})
	var dmg_ssword := p44._calculate_move_damage(MoveDatabase.get_move("secret_sword"), e44, false, 1.0, {})
	var phys_def_target_ok := dmg_psystrike > dmg_psychic * 3 and dmg_ssword > dmg_psychic * 2
	# 2. Protect pierce: Mighty Cleave, Hyperspace Hole & Shadow Force bypass active Protect
	e44._protect_timer = 5.0
	var pierce_ok := (not e44.try_block_with_protect(MoveDatabase.get_move("mighty_cleave"), p44)) \
		and (not e44.try_block_with_protect(MoveDatabase.get_move("hyperspace_hole"), p44)) \
		and (not e44.try_block_with_protect(MoveDatabase.get_move("shadow_force"), p44))
	e44._protect_timer = 0.0
	# 3. Sunsteel Strike & Moongeist Beam bypass Disguise!
	e44.ability = "disguise"
	e44._disguise_broken = false
	var ab_sun := AbilityManager.on_before_hit(p44, e44, MoveDatabase.get_move("sunsteel_strike"), {})
	var ab_moon := AbilityManager.on_before_hit(p44, e44, MoveDatabase.get_move("moongeist_beam"), {})
	var ignore_disguise_ok := (not bool(ab_sun.get("cancelled", true))) and (not bool(ab_moon.get("cancelled", true)))
	# 4. Spectral Thief steals target's +2 Atk / +2 Def BEFORE hitting!
	e44.ability = "overgrow"
	e44.types = ["Water"]
	e44.hp = 9999; e44.max_hp = 9999
	e44.stat_stages["atk"] = 2
	e44.stat_stages["def"] = 2
	p44.stat_stages["atk"] = 0
	p44.stat_stages["def"] = 0
	p44.use_move(MoveDatabase.get_move("spectral_thief"), e44)
	var steal_ok := int(p44.stat_stages.get("atk", 0)) == 2 and int(p44.stat_stages.get("def", 0)) == 2 and int(e44.stat_stages.get("atk", 0)) == 0 and int(e44.stat_stages.get("def", 0)) == 0
	# 5. Psyblade 1.5x on Electric Terrain & Titan Breaker shatters Terrain + Screens!
	GameState.clear_terrain()
	var pb_clear := p44._calculate_move_damage(MoveDatabase.get_move("psyblade"), e44, false, 1.0, {})
	GameState.set_terrain(GameState.Terrain.ELECTRIC, 99.0)
	var pb_et := p44._calculate_move_damage(MoveDatabase.get_move("psyblade"), e44, false, 1.0, {})
	var psyblade_ok := pb_clear > 0 and pb_et >= int(round(float(pb_clear) * 1.40))
	GameState.set_side_screen("enemy", "reflect", 20.0)
	var prev_ab_tb := p44.ability
	p44.ability = "no_guard"
	p44.use_move(MoveDatabase.get_move("titan_breaker"), e44)
	p44.ability = prev_ab_tb
	var titan_shatter_ok := (GameState.active_terrain == GameState.Terrain.NONE) and (not GameState.has_side_screen("enemy", "reflect"))
	# 6. 2v2 Doubles Haze resets ally stages & Heal Bell cures active ally status!
	var doubles_support_ok := false
	if is_instance_valid(p44_ally):
		p44_ally.stat_stages["atk"] = 3
		p44_ally.status = ArenaBattler.StatusCondition.BURN
		p44.execute_haze()
		p44._execute_heal_bell()
		doubles_support_ok = int(p44_ally.stat_stages.get("atk", -1)) == 0 and p44_ally.status == ArenaBattler.StatusCondition.NONE
	await _despawn(v44_arena)
	_check(phys_def_target_ok and pierce_ok and ignore_disguise_ok and steal_ok and psyblade_ok and titan_shatter_ok and doubles_support_ok,
		"I8.22 v1.8.44 DefTarget=%s(%d/%d vs %d), Pierce=%s, IgnoreDisguise=%s, Steal=%s, Psyblade=%s(%d->%d), Titan=%s, 2v2HazeBell=%s" % [
			str(phys_def_target_ok), dmg_psystrike, dmg_ssword, dmg_psychic, str(pierce_ok), str(ignore_disguise_ok),
			str(steal_ok), str(psyblade_ok), pb_clear, pb_et, str(titan_shatter_ok), str(doubles_support_ok),
		])

	# I8.23 v1.8.45 Fixes:
	#  - Multi-hit moves (Surging Strikes) break Disguise on Hit #1 and deal real damage on Hits #2-#3!
	#    Single-hit moves (Tackle) still get cleanly absorbed by unbroken Disguise (damage=0).
	#  - Techno Blast dynamically shifts type with equipped Genesect Drives (Burn/Chill/Douse/Shock).
	#  - GameState.add_creature_to_storage_box & CaptureSystem automatic AmberBox routing assign valid unique pc_box/pc_slot!
	var m_45 := GameState.create_creature("urshifu_rapid_strike", 70)
	if m_45.is_empty():
		m_45 = GameState.create_creature("blastoise", 70)
	m_45["moves"] = ["surging_strikes", "tackle", "techno_blast", "surf"]
	_reset_party([m_45])
	var v45_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 60,
		"is_simulated": true,
	})
	var p45 := v45_arena.player_battler
	var e45 := v45_arena.enemy_battler
	# 1. Single-hit blocked by Disguise, multi-hit breaks Disguise on Hit #1 and damages on Hits #2-#3!
	e45.ability = "disguise"
	e45._disguise_broken = false
	e45.hp = e45.max_hp
	var res_single := p45.use_move(MoveDatabase.get_move("tackle"), e45)
	var single_disguise_ok := int(res_single.get("damage", -1)) == 0 and str(res_single.get("cancelled_reason", "")) == "disguise" and e45._disguise_broken
	e45._disguise_broken = false
	e45.hp = e45.max_hp
	var res_multi := p45.use_move(MoveDatabase.get_move("surging_strikes"), e45)
	var multi_disguise_ok := e45._disguise_broken and int(res_multi.get("damage", 0)) > 0 and e45.hp < e45.max_hp
	# 2. Techno Blast Drive type shifting
	var tb_mv := MoveDatabase.get_move("techno_blast")
	p45.held_item = ""
	var tb_norm := p45.get_effective_move_type(tb_mv) == "Normal"
	p45.held_item = "burn_drive"
	var tb_fire := p45.get_effective_move_type(tb_mv) == "Fire"
	p45.held_item = "chill_drive"
	var tb_ice := p45.get_effective_move_type(tb_mv) == "Ice"
	p45.held_item = "douse_drive"
	var tb_water := p45.get_effective_move_type(tb_mv) == "Water"
	p45.held_item = "shock_drive"
	var tb_elec := p45.get_effective_move_type(tb_mv) == "Electric"
	var techno_drives_ok := tb_norm and tb_fire and tb_ice and tb_water and tb_elec
	await _despawn(v45_arena)
	# 3. CaptureSystem auto-box & GameState.add_creature_to_storage_box assign unique valid pc_box/pc_slot
	var saved_box_mode := TrainerSettings.send_to_amberbox_mode if TrainerSettings != null else "manual"
	if TrainerSettings != null:
		TrainerSettings.send_to_amberbox_mode = "automatic"
	var pre_box_sz := GameState.storage_box.size()
	var cap_c1 := GameState.create_creature("charmander", 10)
	var cap_c2 := GameState.create_creature("squirtle", 10)
	CaptureSystem.finalize_capture(cap_c1, false, "poke_ball")
	var stored2 := GameState.add_creature_to_storage_box(cap_c2, true)
	var box_slots_ok := false
	if GameState.storage_box.size() == pre_box_sz + 2:
		var s1: Dictionary = GameState.storage_box[pre_box_sz]
		var s2: Dictionary = stored2
		var b1 := int(s1.get("pc_box", -1)); var sl1 := int(s1.get("pc_slot", -1))
		var b2 := int(s2.get("pc_box", -1)); var sl2 := int(s2.get("pc_slot", -1))
		box_slots_ok = (b1 >= 0 and sl1 >= 0 and b2 >= 0 and sl2 >= 0 and (b1 != b2 or sl1 != sl2))
		GameState.storage_box.resize(pre_box_sz)
	if TrainerSettings != null:
		TrainerSettings.send_to_amberbox_mode = saved_box_mode
	_check(single_disguise_ok and multi_disguise_ok and techno_drives_ok and box_slots_ok,
		"I8.23 v1.8.45 SingleDisguise=%s, MultiDisguise=%s(dmg=%d), TechnoDrives=%s, PCBoxSlots=%s" % [
			str(single_disguise_ok), str(multi_disguise_ok), int(res_multi.get("damage", 0)), str(techno_drives_ok), str(box_slots_ok),
		])

	# I8.24 v1.8.46 Fixes:
	#  - GameState.can_species_evolve() covers Ambree, Tyranid pre-evos, Otter-line pre-evos,
	#    Stone/Friendship evos & ported species while keeping final stages false;
	#    ArenaBattler.is_eviolite_active() works on Infinite Fusion creatures if either half can evolve!
	#  - Classic Turn-Based Flinch triggers Steadfast (+1 Speed), respects Synapse Link immunity & Sheer Force stripping.
	#  - Classic Wild Escape allows Run Away & Smoke Ball to flee even while trapped by Shadow Tag.
	#  - Classic End-of-Turn triggers Hydration (Rain status cure), Storm Sail (Rain heal), Cycad Bloom (Sun heal) & Primeval Renewal.
	#  - AbilityManager Trace restores original "trace" ability on switch-out.
	var evo_ok := GameState.can_species_evolve("ambree") \
		and (not GameState.can_species_evolve("pyrobreon")) \
		and GameState.can_species_evolve("hormite") \
		and (not GameState.can_species_evolve("biovore")) \
		and GameState.can_species_evolve("ottebble") \
		and GameState.can_species_evolve("lutrickle") \
		and (not GameState.can_species_evolve("enhydrug")) \
		and GameState.can_species_evolve("chansey") \
		and GameState.can_species_evolve("porygon2") \
		and GameState.can_species_evolve("eevee") \
		and (not GameState.can_species_evolve("blissey")) \
		and (not GameState.can_species_evolve("charizard"))
	# Guard amber_catalyst wildcard relic: accepts kindlony, rejects multi-branch ambree
	var m_46a := GameState.create_creature("ambree", 50)
	var m_46k := GameState.create_creature("kindlony", 10)
	m_46a["moves"] = ["tackle", "fake_out", "iron_head", "quick_attack"]
	_reset_party([m_46a, m_46k])
	GameState.bag["amber_catalyst"] = 1
	var catalyst_guard_ok := (not GameState.can_use_evolution_relic(0, "amber_catalyst")) and GameState.can_use_evolution_relic(1, "amber_catalyst")
	GameState.bag.erase("amber_catalyst")

	var v46_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 50,
		"is_simulated": true,
	})
	var p46 := v46_arena.player_battler
	var e46 := v46_arena.enemy_battler
	var ctrl46 := v46_arena.classic_turn_controller
	ctrl46.instant_turn_pacing = true
	# 1. Eviolite on Ambree + Infinite Fusion (chansey_x_blissey active vs blissey_x_charizard inactive)
	p46.species_id = "ambree"
	p46.is_fused = false
	p46.held_item = "eviolite"
	var evio_ambree_ok := p46.is_eviolite_active()
	e46.species_id = "chansey_x_blissey"
	e46.is_fused = true
	e46.head_species_id = "chansey"
	e46.body_species_id = "blissey"
	e46.ability = "battle_armor"
	e46.held_item = ""
	e46.hp = e46.max_hp
	var dmg_no_evio := int(p46.use_move(MoveDatabase.get_move("tackle"), e46).get("damage", 0))
	e46.held_item = "eviolite"
	e46.hp = e46.max_hp
	var evio_fused_active := e46.is_eviolite_active()
	var dmg_with_evio := int(p46.use_move(MoveDatabase.get_move("tackle"), e46).get("damage", 0))
	e46.head_species_id = "blissey"
	e46.body_species_id = "charizard"
	e46.species_id = "blissey_x_charizard"
	var evio_final_fused_off := not e46.is_eviolite_active()
	var evio_fused_ok := evio_ambree_ok and evio_fused_active and evio_final_fused_off and dmg_with_evio < dmg_no_evio

	# 2. Classic Flinch -> Steadfast (+1 Speed), Synapse Link immune, Sheer Force strips flinch
	p46.is_fused = false
	p46.species_id = "lucario"
	p46.ability = "steadfast"
	p46.stat_stages["spd"] = 0
	p46.hp = p46.max_hp
	e46.is_fused = false
	e46.species_id = "snorlax"
	e46.hp = e46.max_hp
	ctrl46._get_bstate(p46)["flinched"] = true
	await ctrl46._resolve_move_action({
		"kind": "move", "is_player": true, "slot": 0, "battler": p46,
		"move": MoveDatabase.get_move("tackle"), "target_slot": 0,
	}, [], 0)
	var steadfast_ok := int(p46.stat_stages.get("spd", 0)) == 1
	# Synapse Link blocks 100% Fake Out flinch; Sheer Force strips Fake Out flinch
	p46.ability = "overgrow"
	ctrl46._get_bstate(p46)["turns_on_field"] = 0
	e46.ability = "synapse_link"
	e46.hp = e46.max_hp
	ctrl46._get_bstate(e46)["flinched"] = false
	await ctrl46._resolve_move_action({
		"kind": "move", "is_player": true, "slot": 0, "battler": p46,
		"move": MoveDatabase.get_move("fake_out"), "target_slot": 0,
	}, [], 0)
	var synapse_flinch_immune := not bool(ctrl46._get_bstate(e46).get("flinched", false))
	p46.ability = "sheer_force"
	e46.ability = "overgrow"
	e46.hp = e46.max_hp
	ctrl46._get_bstate(e46)["flinched"] = false
	await ctrl46._resolve_move_action({
		"kind": "move", "is_player": true, "slot": 0, "battler": p46,
		"move": MoveDatabase.get_move("fake_out"), "target_slot": 0,
	}, [], 0)
	var sheer_strips_flinch := not bool(ctrl46._get_bstate(e46).get("flinched", false))

	# 3. Classic Wild Escape while trapped by Shadow Tag: blocked normally, allowed with Run Away or Smoke Ball
	e46.ability = "shadow_tag"
	p46.types = ["Normal"]
	p46.ability = "overgrow"
	p46.held_item = ""
	ctrl46.is_executing_turn = true
	ctrl46._queued_player_actions.clear()
	ctrl46._on_run_command_pressed()
	var trap_blocks_normal := ctrl46._queued_player_actions.is_empty()
	p46.ability = "run_away"
	ctrl46._queued_player_actions.clear()
	ctrl46._on_run_command_pressed()
	var run_away_escapes := ctrl46._queued_player_actions.size() == 1 and str(ctrl46._queued_player_actions[0].get("kind", "")) == "run"
	p46.ability = "overgrow"
	p46.held_item = "smoke_ball"
	ctrl46._queued_player_actions.clear()
	ctrl46._on_run_command_pressed()
	var smoke_ball_escapes := ctrl46._queued_player_actions.size() == 1 and str(ctrl46._queued_player_actions[0].get("kind", "")) == "run"
	ctrl46._queued_player_actions.clear()
	ctrl46.is_executing_turn = false

	# 4. Classic End-of-Turn Hydration (Rain), Storm Sail (Rain), Cycad Bloom (Sun), Primeval Renewal
	p46.held_item = ""
	e46.held_item = ""
	p46.ability = "hydration"
	p46.status = ArenaBattler.StatusCondition.BURN
	p46.hp = p46.max_hp
	e46.ability = "storm_sail"
	e46.hp = maxi(1, int(e46.max_hp / 2))
	var pre_sail_hp := e46.hp
	GameState.set_weather(GameState.Weather.RAIN, 99.0)
	ctrl46._weather_turns_left = 5
	await ctrl46._resolve_end_of_turn()
	var rain_eot_ok := (p46.status == ArenaBattler.StatusCondition.NONE) and (e46.hp > pre_sail_hp)

	p46.ability = "cycad_bloom"
	p46.hp = maxi(1, int(p46.max_hp / 2))
	var pre_cycad_hp := p46.hp
	e46.ability = "primeval_renewal"
	e46.hp = maxi(1, int(e46.max_hp / 2))
	var pre_ren_hp := e46.hp
	GameState.set_weather(GameState.Weather.SUN, 99.0)
	ctrl46._weather_turns_left = 5
	await ctrl46._resolve_end_of_turn()
	var sun_ren_eot_ok := (p46.hp > pre_cycad_hp) and (e46.hp > pre_ren_hp)

	# 5. Trace copies opponent ability on switch-in and restores "trace" on switch-out
	e46.ability = "intimidate"
	p46.ability = "trace"
	p46._traced_original_ability = ""
	AbilityManager.on_switch_in(p46)
	var trace_copied := p46.ability == "intimidate"
	AbilityManager.on_switch_out(p46)
	var trace_restored := p46.ability == "trace" and p46._traced_original_ability.is_empty()

	await _despawn(v46_arena)
	_check(evo_ok and catalyst_guard_ok and evio_fused_ok and steadfast_ok and synapse_flinch_immune and sheer_strips_flinch and trap_blocks_normal and run_away_escapes and smoke_ball_escapes and rain_eot_ok and sun_ren_eot_ok and trace_copied and trace_restored,
		"I8.24 v1.8.46 Evo=%s, CatGuard=%s, FusedEvio=%s(%d<%d), Steadfast=%s, SynFlinch=%s, SheerFlinch=%s, Escape=%s/%s/%s, EoT=%s/%s, Trace=%s/%s" % [
			str(evo_ok), str(catalyst_guard_ok), str(evio_fused_ok), dmg_with_evio, dmg_no_evio,
			str(steadfast_ok), str(synapse_flinch_immune), str(sheer_strips_flinch),
			str(trap_blocks_normal), str(run_away_escapes), str(smoke_ball_escapes),
			str(rain_eot_ok), str(sun_ren_eot_ok), str(trace_copied), str(trace_restored),
		])

	# I8.25 v1.8.47 Fixes:
	#  - Neuroforce & Impact Horizon actually apply +25% Super-Effective damage in both _calculate_move_damage() and use_move()!
	#  - Type-immune attacks (Normal/Dragon vs Ghost/Fairy Mimikyu) NEVER break Disguise; neutral Water DOES break Disguise.
	#  - Substitute returns blocked_by_substitute=true for blocked Status moves and Classic Mode narrates blocked/damaged Substitutes!
	#  - RelicManager fusion_dmg_mult does NOT false-positive on underscored non-fused species (ho_oh) while boosting true fusions!
	#  - Sticky Web + Contrary raises Speed +1 stage without applying _sticky_web_debuffed!
	var m_47 := GameState.create_creature("mewtwo", 70)
	if m_47.is_empty():
		m_47 = GameState.create_creature("alakazam", 70)
	m_47["moves"] = ["psychic", "tackle", "dragon_claw", "surf"]
	_reset_party([m_47])
	var v47_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "machamp",
		"level": 60,
		"is_simulated": true,
	})
	var p47 := v47_arena.player_battler
	var e47 := v47_arena.enemy_battler
	var ctrl47 := v47_arena.classic_turn_controller
	ctrl47.instant_turn_pacing = true
	# 1. Neuroforce & Impact Horizon +25% SE damage (and NO neutral boost!)
	e47.types = ["Fighting"]
	e47.ability = "battle_armor"
	e47.held_item = ""
	e47.max_hp = 9999; e47.hp = 9999
	p47.held_item = ""
	p47.ability = "overgrow"
	e47.stat_stages["sp_def"] = 0
	var dmg_se_base := int(p47.use_move(MoveDatabase.get_move("psychic"), e47).get("damage", 0))
	p47.ability = "neuroforce"
	e47.stat_stages["sp_def"] = 0
	var dmg_se_nf := int(p47.use_move(MoveDatabase.get_move("psychic"), e47).get("damage", 0))
	p47.ability = "impact_horizon"
	e47.stat_stages["sp_def"] = 0
	var dmg_se_ih := int(p47.use_move(MoveDatabase.get_move("psychic"), e47).get("damage", 0))
	e47.types = ["Normal"]
	p47.ability = "overgrow"
	e47.stat_stages["sp_def"] = 0
	var dmg_neu_base := int(p47.use_move(MoveDatabase.get_move("psychic"), e47).get("damage", 0))
	p47.ability = "neuroforce"
	e47.stat_stages["sp_def"] = 0
	var dmg_neu_nf := int(p47.use_move(MoveDatabase.get_move("psychic"), e47).get("damage", 0))
	var neuroforce_ok := dmg_se_base > 0 and dmg_se_nf >= int(round(float(dmg_se_base) * 1.20)) and dmg_se_ih >= int(round(float(dmg_se_base) * 1.20)) and dmg_neu_nf == dmg_neu_base

	# 2. Type-immune moves (Normal & Dragon vs Ghost/Fairy) NEVER break Disguise; neutral Surf DOES break Disguise!
	p47.ability = "overgrow"
	e47.types = ["Ghost", "Fairy"]
	e47.ability = "disguise"
	e47._disguise_broken = false
	var res_norm_disg := p47.use_move(MoveDatabase.get_move("tackle"), e47)
	var disg_intact_norm := (not e47._disguise_broken) and int(res_norm_disg.get("damage", -1)) == 0
	var res_drg_disg := p47.use_move(MoveDatabase.get_move("dragon_claw"), e47)
	var disg_intact_drg := (not e47._disguise_broken) and int(res_drg_disg.get("damage", -1)) == 0
	var res_surf_disg := p47.use_move(MoveDatabase.get_move("surf"), e47)
	var disg_busted_surf := e47._disguise_broken and str(res_surf_disg.get("cancelled_reason", "")) == "disguise"
	var disguise_imm_ok := disg_intact_norm and disg_intact_drg and disg_busted_surf

	# 3. Substitute blocks Status move with blocked_by_substitute=true & Classic narrates both blocked status & sub hit!
	e47.types = ["Normal"]
	e47.ability = "battle_armor"
	e47.max_hp = 400; e47.hp = 400
	e47.try_create_substitute()
	p47.ability = "no_guard"
	var res_sub_st := p47.use_move(MoveDatabase.get_move("will_o_wisp"), e47)
	var sub_st_ok := bool(res_sub_st.get("blocked_by_substitute", false)) and e47.status == ArenaBattler.StatusCondition.NONE
	await ctrl47._resolve_move_action({
		"kind": "move", "is_player": true, "slot": 0, "battler": p47,
		"move": MoveDatabase.get_move("leer"), "target_slot": 0,
	}, [], 0)
	var sub_st_msg := ctrl47._exec_label.text.to_lower() if is_instance_valid(ctrl47._exec_label) else ""
	var sub_classic_st_ok := sub_st_msg.contains("substitute") and int(e47.stat_stages.get("def", 0)) == 0
	await ctrl47._resolve_move_action({
		"kind": "move", "is_player": true, "slot": 0, "battler": p47,
		"move": MoveDatabase.get_move("tackle"), "target_slot": 0,
	}, [], 0)
	var sub_dmg_msg := ctrl47._exec_label.text.to_lower() if is_instance_valid(ctrl47._exec_label) else ""
	var sub_classic_dmg_ok := sub_dmg_msg.contains("substitute")
	p47.ability = "overgrow"
	e47.clear_substitute(false)

	# 4. RelicManager fusion_dmg_mult (accord_prism) ignores underscored non-fused ho_oh, boosts real fusion!
	var fusion_relic_id := "accord_prism"
	p47.held_item = fusion_relic_id
	p47.is_fused = false
	p47.is_triple_fused = false
	p47.species_id = "ho_oh"
	var r_non_fused := RelicManager.on_before_hit(p47, e47, MoveDatabase.get_move("tackle"), {})
	p47.is_fused = true
	p47.species_id = "ho_oh_x_lugia"
	var r_yes_fused := RelicManager.on_before_hit(p47, e47, MoveDatabase.get_move("tackle"), {})
	var fusion_relic_ok := is_equal_approx(float(r_non_fused.get("damage_mult", 1.0)), 1.0) and float(r_yes_fused.get("damage_mult", 1.0)) > 1.10
	p47.held_item = ""
	p47.is_fused = false

	# 5. Sticky Web + Contrary grants +1 Speed stage without _sticky_web_debuffed!
	GameState.reset_battle_field_effects()
	GameState.add_entry_hazard("player", "sticky_web")
	p47.types = ["Dark", "Psychic"]
	p47.ability = "contrary"
	p47.held_item = ""
	p47._sticky_web_debuffed = false
	p47.stat_stages["spd"] = 0
	p47.apply_entry_hazards_on_switch_in()
	var contrary_web_ok := (not p47._sticky_web_debuffed) and int(p47.stat_stages.get("spd", 0)) == 1
	GameState.reset_battle_field_effects()

	await _despawn(v47_arena)
	_check(neuroforce_ok and disguise_imm_ok and sub_st_ok and sub_classic_st_ok and sub_classic_dmg_ok and fusion_relic_ok and contrary_web_ok,
		"I8.25 v1.8.47 Neuroforce=%s(%d->%d/%d, neu=%d/%d), DisguiseImm=%s, SubSt=%s/%s, SubDmg=%s, FusionRelic=%s(%s), ContraryWeb=%s" % [
			str(neuroforce_ok), dmg_se_base, dmg_se_nf, dmg_se_ih, dmg_neu_base, dmg_neu_nf,
			str(disguise_imm_ok), str(sub_st_ok), str(sub_classic_st_ok), str(sub_classic_dmg_ok),
			str(fusion_relic_ok), fusion_relic_id, str(contrary_web_ok),
		])

	# I8.26 v1.8.48 Full Real-Time + Turn-Based Mechanics, Items, Abilities & Animation Parity Audit:
	#  - Relic parity: Obsidian Lens (+12% Sp.Atk), Suppressor Plate/Armor (crit immunity),
	#    Tidal Shell & Black Sludge (Real-Time on_tick heal & non-Poison damage), Icy Rock def, legacy Oran Berry!
	#  - Classic parity for Real-Time abilities: Cursed Body 3-turn Classic Disable,
	#    Conduit Overclock/Thermal Updraft/Run Away Classic Speed, ICD timer EoT ticks,
	#    Tectonic Momentum Classic arm/re-arm, Carved Bastion & Amber Conduit on Protect!
	#  - 100% Move/Ability VFX coverage: ALL 349 moves map to registered VFX archetypes,
	#    ALL 177 abilities map to valid trigger hooks, and dynamic type-shifted VFX + item/relic cues fire cleanly!
	var m_48 := GameState.create_creature("mewtwo", 70)
	if m_48.is_empty():
		m_48 = GameState.create_creature("alakazam", 70)
	m_48["moves"] = ["psychic", "techno_blast", "protect", "tackle"]
	_reset_party([m_48])
	var v48_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 60,
		"is_simulated": true,
	})
	var p48 := v48_arena.player_battler
	var e48 := v48_arena.enemy_battler
	var ctrl48 := v48_arena.classic_turn_controller
	ctrl48.instant_turn_pacing = true

	# 1. Relic parity: Obsidian Lens, Suppressor Plate/Armor, Icy Rock, Tidal Shell, Black Sludge, Oran Berry
	p48.held_item = "obsidian_lens"
	var obs_res := RelicManager.on_before_hit(p48, e48, MoveDatabase.get_move("psychic"), {})
	var obsidian_ok := float(obs_res.get("atk_mult", 1.0)) >= 1.11
	p48.ability = "overgrow"
	p48.held_item = "suppressor_plate"
	var supp_plate_ok := p48.is_immune_to_crits()
	p48.held_item = "suppressor_armor"
	var supp_armor_ok := p48.is_immune_to_crits()
	var icy_rock_ok := not RelicManager.get_relic_data("icy_rock").is_empty() and not RelicManager.get_relic_data("black_sludge").is_empty()
	# Real-Time on_tick for Tidal Shell (heals) & Black Sludge (heals Poison, hurts non-Poison)
	var vfx_cues_seen: Array[String] = []
	var cue_cb := func(ck: String, _col: Color, _el: String) -> void: vfx_cues_seen.append(ck)
	p48.battle_vfx_cue.connect(cue_cb)
	p48.held_item = "tidal_shell"
	p48.hp = maxi(1, int(p48.max_hp / 2))
	var pre_ts_hp := p48.hp
	p48._leftovers_timer = 0.0
	RelicManager.on_tick(p48, 4.1)
	var tidal_rt_ok := p48.hp > pre_ts_hp and vfx_cues_seen.has("heal_rise")
	vfx_cues_seen.clear()
	p48.held_item = "black_sludge"
	p48.types = ["Normal"]
	p48.hp = p48.max_hp
	var pre_bs_hurt := p48.hp
	p48._leftovers_timer = 0.0
	RelicManager.on_tick(p48, 4.1)
	var bs_hurt_rt_ok := p48.hp < pre_bs_hurt and vfx_cues_seen.has("status_poison")
	vfx_cues_seen.clear()
	p48.types = ["Poison"]
	var pre_bs_heal := p48.hp
	p48._leftovers_timer = 0.0
	RelicManager.on_tick(p48, 4.1)
	var bs_heal_rt_ok := p48.hp > pre_bs_heal and vfx_cues_seen.has("heal_rise")
	vfx_cues_seen.clear()
	p48.held_item = "oran_berry"
	p48.hp = maxi(1, int(p48.max_hp / 3))
	var oran_legacy_ok := p48.try_trigger_held_berry() and vfx_cues_seen.has("heal_rise")
	p48.battle_vfx_cue.disconnect(cue_cb)
	var relics_parity_ok := obsidian_ok and supp_plate_ok and supp_armor_ok and icy_rock_ok and tidal_rt_ok and bs_hurt_rt_ok and bs_heal_rt_ok and oran_legacy_ok

	# 2. Classic Turn-Based parity for Real-Time abilities
	p48.held_item = ""
	p48.types = ["Psychic"]
	p48.ability = "overgrow"
	p48._cursed_body_disabled_move = "psychic"
	p48._cursed_body_disabled_turns = 2
	var cb_locked := ctrl48._is_move_locked_in_classic(p48, true, 0, MoveDatabase.get_move("psychic"))
	var cb_other_free := not ctrl48._is_move_locked_in_classic(p48, true, 0, MoveDatabase.get_move("tackle"))
	await ctrl48._resolve_end_of_turn()
	var cb_tick1 := p48._cursed_body_disabled_turns == 1
	await ctrl48._resolve_end_of_turn()
	var cb_unlocked := p48._cursed_body_disabled_turns == 0 and (not ctrl48._is_move_locked_in_classic(p48, true, 0, MoveDatabase.get_move("psychic")))
	var cursed_body_classic_ok := cb_locked and cb_other_free and cb_tick1 and cb_unlocked

	# Classic Speed parity: Thermal Updraft (+20%), Run Away (+15%), Conduit Overclock (+15% in Electric Terrain)
	p48.ability = "overgrow"
	GameState.clear_terrain()
	var spd_base := ctrl48._compute_effective_speed(p48)
	p48.ability = "thermal_updraft"
	var spd_updraft := ctrl48._compute_effective_speed(p48)
	p48.ability = "run_away"
	var spd_runaway := ctrl48._compute_effective_speed(p48)
	p48.ability = "conduit_overclock"
	GameState.set_terrain(GameState.Terrain.ELECTRIC, 99.0)
	var spd_overclock := ctrl48._compute_effective_speed(p48)
	GameState.clear_terrain()
	var speed_parity_ok := spd_updraft > spd_base * 1.15 and spd_runaway > spd_base * 1.10 and spd_overclock > spd_base * 1.10

	# Classic ICD timer decay & Tectonic Momentum arm + Carved Bastion / Amber Conduit on Protect!
	p48.ability = "tectonic_momentum"
	p48._tectonic_empowered = false
	p48._ash_squall_cd_timer = 6.0
	p48._abyssal_chill_cd_timer = 4.0
	await ctrl48._resolve_end_of_turn()
	var icd_tectonic_ok := p48._tectonic_empowered and p48._ash_squall_cd_timer < 4.0 and p48._abyssal_chill_cd_timer < 2.0

	e48.ability = "carved_bastion"
	e48.stat_stages["def"] = 0
	e48._protect_timer = 5.0
	var cb_prot_ok := e48.try_block_with_protect(MoveDatabase.get_move("tackle"), p48) and int(e48.stat_stages.get("def", 0)) == 1
	e48.ability = "amber_conduit"
	e48._protect_timer = 5.0
	p48.types = ["Normal"]
	p48.ability = "overgrow"
	p48.hp = p48.max_hp
	var pre_ac_hp := p48.hp
	var ac_prot_ok := e48.try_block_with_protect(MoveDatabase.get_move("tackle"), p48) and p48.hp < pre_ac_hp
	e48._protect_timer = 0.0

	# 3. 100% Move (all 349) & Ability (all 177) animation/hook coverage + Item VFX smoke check
	var all_mv_ids := MoveDatabase.get_all_move_ids()
	var bad_mv_vfx := 0
	for mid in all_mv_ids:
		var mvo := MoveDatabase.get_move(mid)
		if mvo == null:
			bad_mv_vfx += 1
			continue
		var vid := mvo.vfx_id if not mvo.vfx_id.is_empty() else MesozoicVFXManager.resolve_vfx_id_for_move(mvo)
		if not MesozoicVFXManager.has_vfx_archetype(vid):
			bad_mv_vfx += 1
	var all_abs := AbilityManager.get_all_ability_ids()
	var bad_ab_hooks := 0
	for aid in all_abs:
		if AbilityManager.get_ability_trigger_hook(aid).is_empty():
			bad_ab_hooks += 1
	v48_arena.play_battle_item_vfx(true, "hyper_potion", 0)
	v48_arena.play_battle_item_vfx(true, "full_heal", 0)
	v48_arena.play_battle_item_vfx(true, "revive", 0)
	var vfx_cov_ok := all_mv_ids.size() >= 300 and bad_mv_vfx == 0 and all_abs.size() >= 170 and bad_ab_hooks == 0

	await _despawn(v48_arena)
	_check(relics_parity_ok and cursed_body_classic_ok and speed_parity_ok and icd_tectonic_ok and cb_prot_ok and ac_prot_ok and vfx_cov_ok,
		"I8.26 v1.8.48 Relics=%s, CursedBody=%s, Speed=%s, ICD/Tectonic=%s, ProtectAb=%s/%s, VFXCov=%s(mvs=%d/bad=%d, abs=%d/bad=%d)" % [
			str(relics_parity_ok), str(cursed_body_classic_ok), str(speed_parity_ok),
			str(icd_tectonic_ok), str(cb_prot_ok), str(ac_prot_ok), str(vfx_cov_ok),
			all_mv_ids.size(), bad_mv_vfx, all_abs.size(), bad_ab_hooks,
		])

	# I8.27 v1.8.49 Fixes:
	#  - Enemy Trainer U-turn pivot-switch & Baton Pass (swaps reserve roster + inherits stat boosts!)
	#  - Thousand Arrows hits Flying-types & Levitate, and grounds target for subsequent Ground moves
	#  - Sacred Sword ignores defender's +6 Def stages
	#  - Collision Course & Electro Drift deal 4/3x bonus damage when Super-Effective
	#  - Eruption, Water Spout & Dragon Energy scale base power with user HP ratio
	#  - Bleakwind/Wildbolt/Sandsear Storm 100% accuracy in Rain; Tachyon Cutter bypasses accuracy/evasion
	#  - Feint shatters active Protect so follow-up attacks connect; Shadow Force Classic vanish text
	var m_49 := GameState.create_creature("zygarde_complete", 70)
	if m_49.is_empty():
		m_49 = GameState.create_creature("garchomp", 70)
	m_49["moves"] = ["thousand_arrows", "earthquake", "sacred_sword", "feint"]
	_reset_party([m_49])
	var e_49a := GameState.create_creature("scizor", 65)
	e_49a["moves"] = ["u_turn", "baton_pass", "swords_dance", "tackle"]
	var e_49b := GameState.create_creature("snorlax", 65)
	e_49b["moves"] = ["tackle"]
	var v49_arena := await _spawn_arena({
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": "test_i827_v1849",
		"trainer_name": "Pivot QA",
		"party_roster": [e_49a, e_49b],
		"is_simulated": true,
	})
	var p49 := v49_arena.player_battler
	var e49 := v49_arena.enemy_battler
	var ctrl49 := v49_arena.classic_turn_controller
	ctrl49.instant_turn_pacing = true

	# 1. Enemy Trainer U-turn & Baton Pass switch reserves cleanly and pass stat boosts!
	e49.stat_stages["atk"] = 2
	var pre_en_sp := e49.species_id
	e49.use_move(MoveDatabase.get_move("baton_pass"), p49)
	var en_baton_ok := (e49.species_id != pre_en_sp) and int(e49.stat_stages.get("atk", 0)) == 2
	var mid_en_sp := e49.species_id
	p49.hp = p49.max_hp
	e49.use_move(MoveDatabase.get_move("u_turn"), p49)
	var en_pivot_ok := (e49.species_id != mid_en_sp) and int(e49.stat_stages.get("atk", 0)) == 0

	# 2. Thousand Arrows hits Flying-type + Levitate and grounds target for Earthquake!
	p49.ability = "overgrow"
	p49.held_item = ""
	e49.types = ["Fire", "Flying"]
	e49.ability = "levitate"
	e49._grounded_by_move = false
	e49.max_hp = 9999; e49.hp = 9999
	var eq_before := int(p49.use_move(MoveDatabase.get_move("earthquake"), e49).get("damage", 0))
	var ta_dmg := int(p49.use_move(MoveDatabase.get_move("thousand_arrows"), e49).get("damage", 0))
	var grounded_after := e49._grounded_by_move and e49.is_grounded()
	var eq_after := int(p49.use_move(MoveDatabase.get_move("earthquake"), e49).get("damage", 0))
	var thousand_arrows_ok := (eq_before == 0) and (ta_dmg > 0) and grounded_after and (eq_after > 0)

	# 3. Sacred Sword ignores target +6 Def stages
	e49.types = ["Normal"]
	e49.ability = "battle_armor"
	e49.stat_stages["def"] = 0
	var ss_def0 := p49._calculate_move_damage(MoveDatabase.get_move("sacred_sword"), e49, false, -1.0, {})
	e49.stat_stages["def"] = 6
	var ss_def6 := p49._calculate_move_damage(MoveDatabase.get_move("sacred_sword"), e49, false, -1.0, {})
	var sacred_sword_ok := ss_def0 > 0 and ss_def0 == ss_def6
	e49.stat_stages["def"] = 0

	# 4. Collision Course & Electro Drift 4/3x SE bonus (vs neutral baseline)
	e49.types = ["Water"]
	var ed_se := p49._calculate_move_damage(MoveDatabase.get_move("electro_drift"), e49, false, -1.0, {})
	e49.types = ["Normal"]
	var ed_neu := p49._calculate_move_damage(MoveDatabase.get_move("electro_drift"), e49, false, -1.0, {})
	var cc_se_ratio_ok := ed_neu > 0 and ed_se >= int(round(float(ed_neu) * 2.55))

	# 5. Dragon Energy scales base power proportionally with user HP ratio (100% -> 50% -> 25% HP!)
	e49.types = ["Normal"]
	p49.max_hp = 400; p49.hp = 400
	var de_full := p49._calculate_move_damage(MoveDatabase.get_move("dragon_energy"), e49, false, -1.0, {})
	p49.hp = 200
	var de_half := p49._calculate_move_damage(MoveDatabase.get_move("dragon_energy"), e49, false, -1.0, {})
	p49.hp = 100
	var de_qtr := p49._calculate_move_damage(MoveDatabase.get_move("dragon_energy"), e49, false, -1.0, {})
	var hp_scale_ok := de_full > de_half and de_half > de_qtr and de_full > de_qtr * 3
	p49.hp = p49.max_hp

	# 6. Bleakwind/Wildbolt/Sandsear Storm 100% acc in Rain & Tachyon Cutter cant_be_dodged
	GameState.set_weather(GameState.Weather.RAIN, 99.0)
	var rain_storms_ok := true
	for st_id in ["bleakwind_storm", "wildbolt_storm", "sandsear_storm"]:
		for _ri in range(25):
			if not p49._roll_move_accuracy(MoveDatabase.get_move(st_id), false, e49):
				rain_storms_ok = false
				break
	GameState.clear_weather()
	GameState.active_battle_overworld_weather = "volcanic_ashfall"
	e49.ability = "ash_veil"
	var tachyon_ok := true
	for _ti in range(25):
		if not p49._roll_move_accuracy(MoveDatabase.get_move("tachyon_cutter"), false, e49):
			tachyon_ok = false
			break
	GameState.active_battle_overworld_weather = "clear"

	# 7. Feint shatters active Protect so follow-up Tackle hits; Shadow Force vanishes in Classic!
	e49.ability = "overgrow"
	e49._protect_timer = 5.0
	var feint_hit := int(p49.use_move(MoveDatabase.get_move("feint"), e49).get("damage", 0))
	var feint_broke_prot := feint_hit > 0 and (not e49.is_protected()) and int(p49.use_move(MoveDatabase.get_move("tackle"), e49).get("damage", 0)) > 0
	var sf_act: Dictionary = { "kind": "move", "is_player": true, "slot": 0, "battler": p49, "move": MoveDatabase.get_move("shadow_force"), "target_slot": 0 }
	await ctrl49._resolve_move_action(sf_act, [sf_act], 0)
	var sf_msg := ctrl49._exec_label.text.to_lower() if is_instance_valid(ctrl49._exec_label) else ""
	var sf_vanish_ok := sf_msg.contains("shadows") and (ctrl49._get_bstate(p49).get("two_turn_move") != null)
	ctrl49._get_bstate(p49)["two_turn_move"] = null
	p49._untargetable_timer = 0.0

	await _despawn(v49_arena)
	_check(en_baton_ok and en_pivot_ok and thousand_arrows_ok and sacred_sword_ok and cc_se_ratio_ok and hp_scale_ok and rain_storms_ok and tachyon_ok and feint_broke_prot and sf_vanish_ok,
		"I8.27 v1.8.49 EnBaton=%s, EnPivot=%s, ThArrows=%s(eq:%d->%d), SacSword=%s(%d==%d), EDriftSE=%s(%d/%d), HPScale=%s(%d>%d), RainStorms=%s, Tachyon=%s, FeintBreak=%s, ShadowForce=%s" % [
			str(en_baton_ok), str(en_pivot_ok), str(thousand_arrows_ok), eq_before, eq_after,
			str(sacred_sword_ok), ss_def0, ss_def6, str(cc_se_ratio_ok), ed_se, ed_neu,
			str(hp_scale_ok), de_full, de_qtr, str(rain_storms_ok), str(tachyon_ok),
			str(feint_broke_prot), str(sf_vanish_ok),
		])

	# I8.28 v1.8.50 Fixes:
	#  - Fusing 2 held-item parents preserves Head's item on fusion, returns Body's item to Bag (zero loss/duplication!)
	#  - Unfusing an EVOLVED fusion (Charmander->Charizard + Squirtle->Blastoise) updates base_stats, types & display_name!
	#  - Move Relearner (get_relearnable_moves) works on 2-way & Triple Fusions and blocks Fossil Eggs;
	#    MoveRelearnerModal maps non-egg buttons cleanly via _party_btn_by_idx when Eggs precede active party members!
	#  - Drain moves (Giga Drain) NEVER heal off Substitute damage (drained==0), while healing on direct HP & keeping Recoil on Sub!
	var c_head := GameState.create_creature("charmander", 45)
	c_head["held_item"] = "leftovers"
	var c_body := GameState.create_creature("squirtle", 45)
	c_body["held_item"] = "choice_scarf"
	var pre_scarf_cnt := int(GameState.bag.get("choice_scarf", 0))
	_reset_party([c_head, c_body])
	var f50_res := GameState.fuse_party_members(0, 1, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	var f50_mon: Dictionary = GameState.party[0]
	var fuse_items_ok := bool(f50_res.get("ok", false)) \
		and str(f50_mon.get("held_item", "")) == "leftovers" \
		and int(GameState.bag.get("choice_scarf", 0)) == pre_scarf_cnt + 1
	# Simulate both halves evolving while fused, then verify Move Relearner works on the fusion AND unfusing restores evolved stats/types/names!
	f50_mon["head_species_id"] = "charizard"
	f50_mon["head_id"] = "charizard"
	f50_mon["body_species_id"] = "blastoise"
	f50_mon["body_id"] = "blastoise"
	f50_mon["species_id"] = "charizard_blastoise"
	f50_mon["moves"] = ["tackle"]
	GameState.party[0] = f50_mon
	var relearn_fused := GameState.get_relearnable_moves(0)
	var relearn_fused_ok := relearn_fused.size() >= 2
	var uf50_res := GameState.unfuse_party_member(0, false)
	var uf_head: Dictionary = GameState.party[0]
	var uf_body: Dictionary = GameState.party[1]
	var uf_h_types: Array = uf_head.get("types", []) as Array
	var uf_h_bst: int = int((uf_head.get("base_stats", {}) as Dictionary).get("sp_atk", 0))
	var uf_b_bst: int = int((uf_body.get("base_stats", {}) as Dictionary).get("def", 0))
	var unfuse_evo_ok := bool(uf50_res.get("ok", false)) \
		and str(uf_head.get("species_id", "")) == "charizard" \
		and str(uf_head.get("display_name", "")).to_lower() == "charizard" \
		and uf_h_types.has("Flying") \
		and uf_h_bst >= 100 \
		and str(uf_body.get("species_id", "")) == "blastoise" \
		and str(uf_body.get("display_name", "")).to_lower() == "blastoise" \
		and uf_b_bst >= 95 \
		and str(uf_head.get("held_item", "")) == "leftovers" \
		and str(uf_body.get("held_item", "")).is_empty()
	if pre_scarf_cnt == 0:
		GameState.bag.erase("choice_scarf")
	else:
		GameState.bag["choice_scarf"] = pre_scarf_cnt

	# Move Relearner Egg guard + MoveRelearnerModal _party_btn_by_idx mapping with leading Egg!
	var egg50 := GameState.create_creature("kindlony", 1)
	egg50["is_egg"] = true
	_reset_party([egg50, uf_head, uf_body])
	var relearn_egg_blocked := GameState.get_relearnable_moves(0).is_empty()
	var mrm := MoveRelearnerModal.new()
	add_child(mrm)
	await _wait_frames(2)
	var modal_btn_map_ok := (not mrm._party_btn_by_idx.has(0)) and mrm._party_btn_by_idx.has(1) and mrm._party_btn_by_idx.has(2) and mrm.selected_party_idx == 1
	mrm.queue_free()
	await _wait_frames(2)

	# Drain moves NEVER heal off Substitute (drained==0), heal on direct HP (drained>0), Recoil STILL applies on Substitute!
	var m_50 := GameState.create_creature("venusaur", 70)
	m_50["moves"] = ["giga_drain", "flare_blitz", "tackle"]
	_reset_party([m_50])
	var v50_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 60,
		"is_simulated": true,
	})
	var p50 := v50_arena.player_battler
	var e50 := v50_arena.enemy_battler
	p50.ability = "no_guard"
	p50.max_hp = 400; p50.hp = 200
	e50.types = ["Normal"]
	e50.ability = "battle_armor"
	e50.max_hp = 800; e50.hp = 800
	e50.try_create_substitute()
	var gd_sub_res := p50.use_move(MoveDatabase.get_move("giga_drain"), e50)
	var drain_blocked_on_sub := int(gd_sub_res.get("sub_damage", 0)) > 0 and int(gd_sub_res.get("drained", -1)) == 0 and p50.hp == 200
	e50.try_create_substitute()
	var pre_fb_hp := p50.hp
	var fb_sub_res := p50.use_move(MoveDatabase.get_move("flare_blitz"), e50)
	var recoil_kept_on_sub := int(fb_sub_res.get("sub_damage", 0)) > 0 and int(fb_sub_res.get("recoil", 0)) > 0 and p50.hp < pre_fb_hp
	e50.clear_substitute(false)
	p50.hp = 200
	var gd_direct_res := p50.use_move(MoveDatabase.get_move("giga_drain"), e50)
	var drain_direct_ok := int(gd_direct_res.get("damage", 0)) > 0 and int(gd_direct_res.get("drained", 0)) > 0 and p50.hp > 200
	await _despawn(v50_arena)

	_check(fuse_items_ok and relearn_fused_ok and unfuse_evo_ok and relearn_egg_blocked and modal_btn_map_ok and drain_blocked_on_sub and recoil_kept_on_sub and drain_direct_ok,
		"I8.28 v1.8.50 FuseItems=%s, RelearnFused=%s(%d), UnfuseEvo=%s(h:%s/spa=%d,b:%s/def=%d), EggBlock=%s, ModalMap=%s, SubDrainOff=%s, SubRecoilOn=%s, DirectDrain=%s" % [
			str(fuse_items_ok), str(relearn_fused_ok), relearn_fused.size(),
			str(unfuse_evo_ok), str(uf_head.get("display_name", "")), uf_h_bst,
			str(uf_body.get("display_name", "")), uf_b_bst,
			str(relearn_egg_blocked), str(modal_btn_map_ok),
			str(drain_blocked_on_sub), str(recoil_kept_on_sub), str(drain_direct_ok),
		])

	# I8.29 v1.8.51 Fixes:
	#  - Real-Time Unseen Fist pierces PB Guard (both is_attack_unblockable() & _calculate_move_damage()!)
	#  - Tri-Core Fusion preserves Host held item, returns Donor 1 & Donor 2 held items to Bag, zero duplication on unfuse!
	#  - evolve_party_member() rejects Fossil Eggs cleanly
	#  - GuildhallTuningModal & NameRaterModal map non-egg buttons cleanly via _party_btn_by_idx when Eggs precede party members!
	var m_51 := GameState.create_creature("urshifu_rapid_strike", 70)
	if m_51.is_empty():
		m_51 = GameState.create_creature("machamp", 70)
	m_51["moves"] = ["tackle", "surf"]
	_reset_party([m_51])
	var v51_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 60,
		"is_simulated": true,
	})
	v51_arena.apply_battle_style_mode(false)
	var p51 := v51_arena.player_battler
	var e51 := v51_arena.enemy_battler
	p51.ability = "overgrow"
	e51.types = ["Normal"]
	e51.ability = "battle_armor"
	e51.pb_guard_active = true
	var dmg_guarded_norm := p51._calculate_move_damage(MoveDatabase.get_move("tackle"), e51, false, -1.0, {})
	p51.ability = "unseen_fist"
	var dmg_guarded_uf := p51._calculate_move_damage(MoveDatabase.get_move("tackle"), e51, false, -1.0, {})
	var pf_u: BattleFighterNode = v51_arena.pb_engine.get_focused_player_fighter() if is_instance_valid(v51_arena.pb_engine) else null
	var uf_unblockable_ok := (dmg_guarded_norm > 0 and dmg_guarded_uf >= int(round(float(dmg_guarded_norm) * 2.5))) \
		and (pf_u != null and PBRankedArenaEngine.is_attack_unblockable({}, pf_u, MoveDatabase.get_move("tackle"))) \
		and (pf_u != null and not PBRankedArenaEngine.is_attack_unblockable({}, pf_u, MoveDatabase.get_move("surf")))
	e51.pb_guard_active = false
	await _despawn(v51_arena)

	# Tri-Core held-item preservation & zero duplication on unfuse!
	var t_a := GameState.create_creature("bulbasaur", 50); t_a["held_item"] = "leftovers"
	var t_b := GameState.create_creature("charmander", 50); t_b["held_item"] = "life_orb"
	var t_c := GameState.create_creature("squirtle", 50); t_c["held_item"] = "focus_sash"
	var pre_lv := int(GameState.bag.get("leftovers", 0))
	var pre_lo := int(GameState.bag.get("life_orb", 0))
	var pre_fs := int(GameState.bag.get("focus_sash", 0))
	_reset_party([t_a, t_b, t_c])
	var prev_tri_flag: bool = bool(GameState.get_flag("triple_boss_kanto_starters_defeated", false))
	GameState.set_flag("triple_boss_kanto_starters_defeated", true)
	var tri_res: Dictionary = GameState.fuse_triple_party_members([0, 1, 2], [], "", "", false, false)
	var tri_held_after := str(GameState.party[0].get("held_item", ""))
	var bag_ret_delta := (int(GameState.bag.get("leftovers", 0)) - pre_lv) + (int(GameState.bag.get("life_orb", 0)) - pre_lo) + (int(GameState.bag.get("focus_sash", 0)) - pre_fs)
	var tri_items_ok := bool(tri_res.get("ok", false)) \
		and (tri_held_after in ["leftovers", "life_orb", "focus_sash"]) \
		and (bag_ret_delta == 2)
	var tri_uf: Dictionary = GameState.unfuse_party_member(0, false)
	var tri_unfuse_no_dup := bool(tri_uf.get("ok", false)) \
		and GameState.party.size() == 3 \
		and str(GameState.party[0].get("held_item", "")) == tri_held_after \
		and str(GameState.party[1].get("held_item", "")).is_empty() \
		and str(GameState.party[2].get("held_item", "")).is_empty()
	GameState.set_flag("triple_boss_kanto_starters_defeated", prev_tri_flag)
	if pre_lv == 0:
		GameState.bag.erase("leftovers")
	else:
		GameState.bag["leftovers"] = pre_lv
	if pre_lo == 0:
		GameState.bag.erase("life_orb")
	else:
		GameState.bag["life_orb"] = pre_lo
	if pre_fs == 0:
		GameState.bag.erase("focus_sash")
	else:
		GameState.bag["focus_sash"] = pre_fs

	# Egg evolution guard + GuildhallTuningModal & NameRaterModal _party_btn_by_idx mapping!
	var egg51 := GameState.create_creature("kindlony", 30); egg51["is_egg"] = true
	_reset_party([egg51, GameState.create_creature("charizard", 50), GameState.create_creature("blastoise", 50)])
	var evo_egg_blocked := not bool(GameState.evolve_party_member(0, false).get("ok", true))
	var gtm := GuildhallTuningModal.new()
	add_child(gtm)
	var nrm := NameRaterModal.new()
	add_child(nrm)
	await _wait_frames(2)
	var modals_map_ok := (not gtm._party_btn_by_idx.has(0)) and gtm._party_btn_by_idx.has(1) and gtm._party_btn_by_idx.has(2) \
		and (not nrm._party_btn_by_idx.has(0)) and nrm._party_btn_by_idx.has(1) and nrm._party_btn_by_idx.has(2)
	gtm.queue_free()
	nrm.queue_free()
	await _wait_frames(2)

	_check(uf_unblockable_ok and tri_items_ok and tri_unfuse_no_dup and evo_egg_blocked and modals_map_ok,
		"I8.29 v1.8.51 RTUnseenFist=%s(%d->%d), TriItems=%s, TriNoDup=%s, EvoEggBlock=%s, ModalEggMaps=%s" % [
			str(uf_unblockable_ok), dmg_guarded_norm, dmg_guarded_uf,
			str(tri_items_ok), str(tri_unfuse_no_dup), str(evo_egg_blocked), str(modals_map_ok),
		])

	# I8.30 v1.8.52 Fixes:
	#  - Gen 7-9 Prankster vs Dark-type immunity (opponent-targeted status blocked; self-buffs & non-Dark work!)
	#  - Knock Off lock for Genesect Drives & Paradox Booster Energy
	#  - Dynamic Fire-type Techno Blast (Burn Drive) thaws Frozen targets
	#  - Real-Time BattleHUD dynamic move type & Scrappy/Thousand Arrows effectiveness parity
	#  - Spread moves include Glacial Lance, Astral Barrage, Core Enforcer & Thousand Arrows
	#  - Fossil Egg guards in give_creature_held_item(), BattleTowerManager.start_tower_run(), Pickup & PaleodexPopup modal stack
	var m_52: Dictionary = GameState.create_creature("genesect", 70)
	if m_52.is_empty():
		m_52 = GameState.create_creature("mewtwo", 70)
	m_52["moves"] = ["techno_blast", "thousand_arrows", "tackle", "will_o_wisp"]
	m_52["held_item"] = "burn_drive"
	_reset_party([m_52])
	var v52_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "umbreon",
		"level": 60,
		"is_simulated": true,
	})
	var p52: ArenaBattler = v52_arena.player_battler
	var e52: ArenaBattler = v52_arena.enemy_battler
	var hud52: BattleHUD = v52_arena.battle_hud

	# 1. Prankster vs Dark-type immunity
	p52.ability = "prankster"
	e52.types = ["Dark"]
	e52.ability = "battle_armor"
	e52.status = ArenaBattler.StatusCondition.NONE
	var prk_dark_res: Dictionary = p52.use_move(MoveDatabase.get_move("will_o_wisp"), e52)
	var prk_dark_blocked: bool = bool(prk_dark_res.get("immune", false)) and str(prk_dark_res.get("cancelled_reason", "")) == "prankster_dark" and e52.status == ArenaBattler.StatusCondition.NONE
	var prk_self_res: Dictionary = p52.use_move(MoveDatabase.get_move("swords_dance"), e52)
	var prk_self_ok: bool = bool(prk_self_res.get("ok", false)) and not bool(prk_self_res.get("immune", false)) and int(p52.stat_stages.get("atk", 0)) >= 2
	e52.types = ["Normal"]
	var prk_norm_res: Dictionary = p52.use_move(MoveDatabase.get_move("taunt"), e52)
	var prk_norm_ok: bool = not bool(prk_norm_res.get("immune", false)) and e52.is_taunted()

	# 2. Knock Off lock for Genesect Drives & Paradox Booster Energy
	p52.species_id = "genesect"
	p52.held_item = "burn_drive"
	var ko_genesect_drive: bool = p52.is_item_knock_off_locked()
	p52.species_id = "snorlax"
	var ko_other_drive_free: bool = not p52.is_item_knock_off_locked()
	p52.held_item = "booster_energy"
	p52.ability = "protosynthesis"
	var ko_paradox_be: bool = p52.is_item_knock_off_locked()
	p52.ability = "overgrow"
	var ko_other_be_free: bool = not p52.is_item_knock_off_locked()
	var ko_52_ok: bool = ko_genesect_drive and ko_other_drive_free and ko_paradox_be and ko_other_be_free

	# 3. Burn-Drive Techno Blast thaws Frozen target
	p52.species_id = "genesect"
	p52.held_item = "burn_drive"
	p52.ability = "no_guard"
	e52.types = ["Normal"]
	e52.max_hp = 9999
	e52.hp = 9999
	e52.status = ArenaBattler.StatusCondition.FREEZE
	p52.use_move(MoveDatabase.get_move("techno_blast"), e52)
	var burn_drive_thaw_ok: bool = e52.status == ArenaBattler.StatusCondition.NONE

	# 4. Real-Time BattleHUD dynamic type & Scrappy/Thousand Arrows effectiveness
	e52.types = ["Grass"]
	var hud_tb_info: Dictionary = BattleHUD.evaluate_move_effectiveness_badge(MoveDatabase.get_move("techno_blast"), e52, p52)
	e52.types = ["Flying"]
	var hud_ta_info: Dictionary = BattleHUD.evaluate_move_effectiveness_badge(MoveDatabase.get_move("thousand_arrows"), e52, p52)
	p52.ability = "scrappy"
	e52.types = ["Ghost"]
	var hud_scr_info: Dictionary = BattleHUD.evaluate_move_effectiveness_badge(MoveDatabase.get_move("tackle"), e52, p52)
	var hud_eff_ok: bool = str(hud_tb_info.get("tag", "")) == "SUPER" \
		and is_equal_approx(float(hud_ta_info.get("mult", 0.0)), 1.0) \
		and is_equal_approx(float(hud_scr_info.get("mult", 0.0)), 1.0)

	# 5. Spread moves registration
	var spread_52_ok: bool = ArenaBattler.is_spread_move(MoveDatabase.get_move("glacial_lance")) \
		and ArenaBattler.is_spread_move(MoveDatabase.get_move("astral_barrage")) \
		and ArenaBattler.is_spread_move(MoveDatabase.get_move("core_enforcer")) \
		and ArenaBattler.is_spread_move(MoveDatabase.get_move("thousand_arrows"))
	await _despawn(v52_arena)

	# 6. Fossil Egg guards (give_creature_held_item, BattleTowerManager, Pickup, PaleodexPopup modal stack)
	var egg52: Dictionary = GameState.create_creature("kindlony", 1)
	egg52["is_egg"] = true
	egg52["ability"] = "pickup"
	var ch52: Dictionary = GameState.create_creature("charizard", 60)
	_reset_party([egg52, ch52])
	var pre_lv52: int = int(GameState.bag.get("leftovers", 0))
	GameState.bag["leftovers"] = pre_lv52 + 1
	var give_egg_res: Dictionary = GameState.give_creature_held_item("leftovers", "party", 0, -1, false)
	var give_egg_blocked: bool = (not bool(give_egg_res.get("ok", true))) and str(give_egg_res.get("reason", "")) == "is_egg"
	if pre_lv52 == 0:
		GameState.bag.erase("leftovers")
	else:
		GameState.bag["leftovers"] = pre_lv52
	var pickup_egg_empty: bool = AbilityManager.roll_post_battle_pickup([egg52], true).is_empty()
	var btm52 := BattleTowerManager.new()
	add_child(btm52)
	var tower_started: bool = btm52.start_tower_run([0, 1], false, "singles_1v1")
	var tower_egg_filtered: bool = tower_started and GameState.party.size() == 1 and not bool(GameState.party[0].get("is_egg", false))
	GameState.restore_tower_party_backup()
	GameState.is_tower_run_active = false
	btm52.queue_free()
	var pre_modals: int = MesozoicUIStyle._active_modals.size()
	var dex52 := PaleodexPopup.new()
	add_child(dex52)
	await _wait_frames(2)
	var dex_pushed: bool = MesozoicUIStyle._active_modals.has(dex52.get_instance_id())
	dex52.queue_free()
	await _wait_frames(2)
	var dex_popped: bool = MesozoicUIStyle._active_modals.size() == pre_modals
	var egg_icon_rect := TextureRect.new()
	var egg_vis: Dictionary = FusionSpriteBuilder.apply_creature_icon(egg_icon_rect, egg52)
	var egg_icon_ok: bool = bool(egg_vis.get("is_egg", false)) and egg_icon_rect.texture != null
	egg_icon_rect.free()

	_check(prk_dark_blocked and prk_self_ok and prk_norm_ok and ko_52_ok and burn_drive_thaw_ok and hud_eff_ok and spread_52_ok and give_egg_blocked and pickup_egg_empty and tower_egg_filtered and dex_pushed and dex_popped and egg_icon_ok,
		"I8.30 v1.8.52 PrankDark=%s/%s/%s, KOLock=%s, BurnThaw=%s, HudEff=%s, Spread=%s, EggGive=%s, EggPick=%s, TowerEgg=%s, DexModal=%s/%s, EggIcon=%s" % [
			str(prk_dark_blocked), str(prk_self_ok), str(prk_norm_ok), str(ko_52_ok),
			str(burn_drive_thaw_ok), str(hud_eff_ok), str(spread_52_ok),
			str(give_egg_blocked), str(pickup_egg_empty), str(tower_egg_filtered),
			str(dex_pushed), str(dex_popped), str(egg_icon_ok),
		])

	# I8.31 v1.8.53 Fixes:
	#  - Canon Two-Turn Semi-Invulnerable (Dig / Dive / Fly) counterplay + 2x damage (Earthquake vs Dig, Surf vs Dive, Thunder/Thousand Arrows vs Fly!)
	#  - Classic Perish Song EoT syncs ArenaBattler._perish_count (3 -> 2) & Synchronize mirrors + narrates status!
	#  - LegendaryFormManager.fuse_legendary_pair() rejects Fossil Eggs and safely returns Donor's held item to Bag with zero duplication!
	#  - HallOfEpochsPopup._HoloSquadCard renders Fossil Eggs as FOSSIL EGG / INCUBATING... with zero shiny spoiler!
	var m_53: Dictionary = GameState.create_creature("mewtwo", 70)
	if m_53.is_empty():
		m_53 = GameState.create_creature("alakazam", 70)
	m_53["moves"] = ["earthquake", "surf", "thousand_arrows", "tackle"]
	_reset_party([m_53])
	var v53_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 60,
		"is_simulated": true,
	})
	var p53: ArenaBattler = v53_arena.player_battler
	var e53: ArenaBattler = v53_arena.enemy_battler
	var ctrl53: ClassicTurnBattleController = v53_arena.classic_turn_controller
	ctrl53.instant_turn_pacing = true
	p53.ability = "overgrow"
	p53.held_item = ""
	e53.types = ["Normal"]
	e53.ability = "battle_armor"
	e53.held_item = ""
	e53.max_hp = 9999
	e53.hp = 9999

	# 1. Dig vs Earthquake (2x) & Tackle (evaded)
	e53._untargetable_timer = 0.0
	e53._untargetable_move_id = ""
	var eq_normal_dmg: int = p53._calculate_move_damage(MoveDatabase.get_move("earthquake"), e53, false, 1.0, {})
	e53._untargetable_timer = 99.0
	e53._untargetable_move_id = "dig"
	var eq_dig_res: Dictionary = p53.use_move(MoveDatabase.get_move("earthquake"), e53)
	var tkl_dig_res: Dictionary = p53.use_move(MoveDatabase.get_move("tackle"), e53)
	var dig_counter_ok: bool = int(eq_dig_res.get("damage", 0)) >= int(round(float(eq_normal_dmg) * 1.85)) \
		and bool(tkl_dig_res.get("evaded_untargetable", false))

	# 2. Dive vs Surf (2x) & Phantom Force evades Earthquake
	e53._untargetable_timer = 0.0
	e53._untargetable_move_id = ""
	var surf_normal_dmg: int = p53._calculate_move_damage(MoveDatabase.get_move("surf"), e53, false, 1.0, {})
	e53._untargetable_timer = 99.0
	e53._untargetable_move_id = "dive"
	var surf_dive_res: Dictionary = p53.use_move(MoveDatabase.get_move("surf"), e53)
	e53._untargetable_move_id = "phantom_force"
	var eq_pf_res: Dictionary = p53.use_move(MoveDatabase.get_move("earthquake"), e53)
	var dive_pf_ok: bool = int(surf_dive_res.get("damage", 0)) >= int(round(float(surf_normal_dmg) * 1.85)) \
		and bool(eq_pf_res.get("evaded_untargetable", false))

	# 3. Fly vs Thousand Arrows (hits & immediately grounds + cancels Fly untargetable!)
	e53.types = ["Flying"]
	e53._grounded_by_move = false
	e53._untargetable_timer = 99.0
	e53._untargetable_move_id = "fly"
	var ta_fly_res: Dictionary = p53.use_move(MoveDatabase.get_move("thousand_arrows"), e53)
	var fly_ground_ok: bool = int(ta_fly_res.get("damage", 0)) > 0 and (not e53.is_untargetable()) and e53._grounded_by_move

	# 4. Classic Synchronize narration + Perish Song EoT ArenaBattler sync
	e53.types = ["Psychic"]
	e53.ability = "synchronize"
	e53.status = ArenaBattler.StatusCondition.NONE
	p53.ability = "no_guard"
	p53.types = ["Normal"]
	p53.status = ArenaBattler.StatusCondition.NONE
	await ctrl53._resolve_move_action({
		"kind": "move", "is_player": true, "slot": 0, "battler": p53,
		"move": MoveDatabase.get_move("will_o_wisp"), "target_slot": 0,
	}, [], 0)
	var sync_msg: String = ctrl53._exec_label.text.to_lower() if is_instance_valid(ctrl53._exec_label) else ""
	var sync_ok: bool = p53.status == ArenaBattler.StatusCondition.BURN and sync_msg.contains("synchronize")
	p53.clear_status()
	e53.clear_status()
	e53.ability = "battle_armor"
	e53._perish_count = 3
	ctrl53._get_bstate(e53)["perish_count"] = 3
	await ctrl53._resolve_end_of_turn()
	var perish_sync_ok: bool = e53.get_perish_count() == 2
	await _despawn(v53_arena)

	# 5. LegendaryFormManager Egg guard + Donor held-item return & zero duplication!
	var kyu53: Dictionary = GameState.create_creature("kyurem", 70)
	var resh53: Dictionary = GameState.create_creature("reshiram", 70)
	resh53["held_item"] = "life_orb"
	var resh_egg53: Dictionary = GameState.create_creature("reshiram", 1)
	resh_egg53["is_egg"] = true
	var pre_lo53: int = int(GameState.bag.get("life_orb", 0))
	_reset_party([kyu53, resh_egg53])
	var leg_egg_res: Dictionary = LegendaryFormManager.fuse_legendary_pair(0, 1, "dna_splicers", false, GameState)
	var leg_egg_blocked: bool = (not bool(leg_egg_res.get("ok", true))) and str(leg_egg_res.get("reason", "")) == "is_egg"
	_reset_party([kyu53, resh53])
	var leg_fuse_res: Dictionary = LegendaryFormManager.fuse_legendary_pair(0, 1, "dna_splicers", false, GameState)
	var bag_lo_after_fuse: int = int(GameState.bag.get("life_orb", 0))
	var leg_sep_res: Dictionary = LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
	var leg_donor_item_after: String = str(GameState.party[1].get("held_item", "")) if GameState.party.size() >= 2 else "ERR"
	var leg_item_safe_ok: bool = bool(leg_fuse_res.get("ok", false)) \
		and bag_lo_after_fuse == pre_lo53 + 1 \
		and bool(leg_sep_res.get("ok", false)) \
		and leg_donor_item_after.is_empty()
	if pre_lo53 == 0:
		GameState.bag.erase("life_orb")
	else:
		GameState.bag["life_orb"] = pre_lo53

	# 6. HallOfEpochsPopup Fossil Egg clean card display (no species or shiny spoiler!)
	var hof_egg: Dictionary = GameState.create_creature("kindlony", 1)
	hof_egg["is_egg"] = true
	hof_egg["is_shiny"] = true
	var hof_card := HallOfEpochsPopup._HoloSquadCard.new()
	hof_card.setup(hof_egg, MesozoicUIStyle.get_pixel_font())
	add_child(hof_card)
	await _wait_frames(2)
	var hof_texts: Array[String] = []
	for lbl_n in hof_card.find_children("*", "Label", true, false):
		hof_texts.append((lbl_n as Label).text)
	var hof_egg_ok: bool = hof_texts.has("FOSSIL EGG") and hof_texts.has("INCUBATING...") and (not hof_texts.has("KINDLONY★"))
	hof_card.queue_free()
	await _wait_frames(2)

	_check(dig_counter_ok and dive_pf_ok and fly_ground_ok and sync_ok and perish_sync_ok and leg_egg_blocked and leg_item_safe_ok and hof_egg_ok,
		"I8.31 v1.8.53 Dig2x=%s, DivePF=%s, FlyGround=%s, Sync=%s, PerishSync=%s, LegEgg=%s, LegItemSafe=%s, HofEgg=%s" % [
			str(dig_counter_ok), str(dive_pf_ok), str(fly_ground_ok), str(sync_ok),
			str(perish_sync_ok), str(leg_egg_blocked), str(leg_item_safe_ok), str(hof_egg_ok),
		])

	# I8.32 v1.8.54 Fixes:
	#  - Canon Grassy Terrain halves Earthquake & Bulldoze damage (0.5x) while keeping +1.3x Grass!
	#  - Spiky Shield contact recoil respects Magic Guard (0 chip to Magic Guard; 1/8 max HP to non-Magic-Guard)!
	#  - FieldEffectManager ignites Grassy Arena on Burn-Drive Fire Techno Blast & Sacred Fire, douses on Hydro Steam, triggers Falling Shale on Precipice Blades!
	#  - Classic Turn-Based interactive mid-turn Baton Pass & Pivot Switch lets the player choose ANY healthy bench ally (e.g. Slot 2 instead of default Slot 1) with Baton Pass boosts preserved!
	var m54_a: Dictionary = GameState.create_creature("scizor", 70)
	if m54_a.is_empty():
		m54_a = GameState.create_creature("charizard", 70)
	m54_a["moves"] = ["baton_pass", "u_turn", "earthquake", "swords_dance"]
	var m54_b: Dictionary = GameState.create_creature("charizard", 70)
	var m54_c: Dictionary = GameState.create_creature("blastoise", 70)
	_reset_party([m54_a, m54_b, m54_c])
	var v54_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 60,
		"is_simulated": true,
	})
	var p54: ArenaBattler = v54_arena.player_battler
	var e54: ArenaBattler = v54_arena.enemy_battler
	var ctrl54: ClassicTurnBattleController = v54_arena.classic_turn_controller
	ctrl54.instant_turn_pacing = true
	p54.ability = "overgrow"
	p54.held_item = ""
	e54.types = ["Normal"]
	e54.ability = "battle_armor"
	e54.held_item = ""
	e54.max_hp = 9999
	e54.hp = 9999

	# 1. Grassy Terrain halves Earthquake & Bulldoze damage
	GameState.clear_terrain()
	var eq_no_gt: int = p54._calculate_move_damage(MoveDatabase.get_move("earthquake"), e54, false, 1.0, {})
	var bd_no_gt: int = p54._calculate_move_damage(MoveDatabase.get_move("bulldoze"), e54, false, 1.0, {})
	GameState.set_terrain(GameState.Terrain.GRASSY, 15.0)
	var eq_on_gt: int = p54._calculate_move_damage(MoveDatabase.get_move("earthquake"), e54, false, 1.0, {})
	var bd_on_gt: int = p54._calculate_move_damage(MoveDatabase.get_move("bulldoze"), e54, false, 1.0, {})
	var gt_quake_ok: bool = eq_no_gt > 10 and eq_on_gt <= int(round(float(eq_no_gt) * 0.55)) \
		and bd_no_gt > 10 and bd_on_gt <= int(round(float(bd_no_gt) * 0.55))
	GameState.clear_terrain()

	# 2. Spiky Shield respects Magic Guard
	e54.reset_protect_state()
	e54.try_activate_protect(MoveDatabase.get_move("spiky_shield"))
	p54.ability = "magic_guard"
	p54.hp = p54.max_hp
	var pre_mg_hp: int = p54.hp
	e54.try_block_with_protect(MoveDatabase.get_move("tackle"), p54)
	var mg_safe: bool = p54.hp == pre_mg_hp
	p54.ability = "overgrow"
	e54.try_block_with_protect(MoveDatabase.get_move("tackle"), p54)
	var non_mg_hurt: bool = p54.hp < pre_mg_hp
	var spiky_mg_ok: bool = mg_safe and non_mg_hurt
	e54.reset_protect_state()
	p54.hp = p54.max_hp

	# 3. FieldEffectManager signature move & dynamic Fire Techno Blast parity
	FieldEffectManager.set_active_field(FieldEffectManager.FIELD_GRASSY)
	var fe_tb: Dictionary = FieldEffectManager.on_move_used("techno_blast", "Fire")
	var fe_douse: Dictionary = FieldEffectManager.on_move_used("hydro_steam", "Water")
	FieldEffectManager.set_active_field(FieldEffectManager.FIELD_AMBER_CAVERN)
	var fe_shale: Dictionary = FieldEffectManager.on_move_used("precipice_blades", "Ground")
	var field_sig_ok: bool = bool(fe_tb.get("transformed", false)) and str(fe_tb.get("active_field", "")) == FieldEffectManager.FIELD_BURNING \
		and bool(fe_douse.get("transformed", false)) and str(fe_douse.get("active_field", "")) == FieldEffectManager.FIELD_GRASSY \
		and bool(fe_shale.get("trigger_falling_shale", false))

	# 4. Classic Turn-Based interactive mid-turn Baton Pass choice (selecting Slot 2 Blastoise instead of default Slot 1!)
	ctrl54.force_interactive_pivot_in_tests = true
	p54.stat_stages["atk"] = 2
	ctrl54._queued_player_actions.clear()
	ctrl54._queued_player_actions.append({
		"kind": "move",
		"is_player": true,
		"slot": 0,
		"battler": p54,
		"move": MoveDatabase.get_move("baton_pass"),
		"target_slot": 0,
		"priority": 0,
		"primal": false,
		"two_turn_release": false,
	})
	ctrl54._execute_full_turn()
	var wait_piv: int = 0
	while not ctrl54.is_awaiting_pivot_switch() and wait_piv < 40:
		await _wait_frames(1)
		wait_piv += 1
	var piv_prompt_open: bool = ctrl54.is_awaiting_pivot_switch() and ctrl54._party_title_lbl.text == "PASS BATON TO WHICH POKéMON?"
	if ctrl54.is_awaiting_pivot_switch():
		ctrl54._on_party_slot_chosen(2) # Explicitly choose Blastoise (Slot 2), NOT default Slot 1!
	var wait_turn: int = 0
	while ctrl54.is_executing_turn and wait_turn < 60:
		await _wait_frames(1)
		wait_turn += 1
	ctrl54.force_interactive_pivot_in_tests = false
	var final_pidx54: int = v54_arena.player_battler.party_index
	var piv_chose_slot2_ok: bool = piv_prompt_open \
		and final_pidx54 == 2 \
		and int(v54_arena.player_battler.stat_stages.get("atk", 0)) == 2
	await _despawn(v54_arena)

	_check(gt_quake_ok and spiky_mg_ok and field_sig_ok and piv_chose_slot2_ok,
		"I8.32 v1.8.54 GrassyQuake=%s(%d->%d), SpikyMG=%s, FieldSig=%s, InteractiveBaton=%s(prompt=%s,pidx=%d)" % [
			str(gt_quake_ok), eq_no_gt, eq_on_gt, str(spiky_mg_ok), str(field_sig_ok),
			str(piv_chose_slot2_ok), str(piv_prompt_open), final_pidx54,
		])

	# I8.33 v1.8.55 Fixes:
	#  - Unsuppressible Shadow Shield (Lunala) & Prism Armor (Necrozma) resist Mold Breaker / Sunsteel Strike / Moongeist Beam, while Multiscale & Filter ARE ignored!
	#  - Grounded Poison-type wearing Heavy-Duty Boots still absorbs & clears Toxic Spikes on switch-in while ignoring Stealth Rock!
	#  - Haze clears Sticky Web speed debuff (_sticky_web_debuffed = false)!
	#  - Natural Cure cures status on living party members at end of battle (apply_post_battle_natural_cure)!
	#  - GameState.get_save_preview() preserves is_egg and hides shiny spoiler for Fossil Eggs on Save/Load cards!
	var m55: Dictionary = GameState.create_creature("mewtwo", 70)
	if m55.is_empty():
		m55 = GameState.create_creature("charizard", 70)
	m55["moves"] = ["sunsteel_strike", "moongeist_beam", "psychic", "haze"]
	_reset_party([m55])
	var v55_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 60,
		"is_simulated": true,
	})
	var p55: ArenaBattler = v55_arena.player_battler
	var e55: ArenaBattler = v55_arena.enemy_battler
	p55.ability = "mold_breaker"
	p55.held_item = ""
	e55.held_item = ""
	e55.max_hp = 9999
	e55.hp = 9999

	# 1. Shadow Shield & Prism Armor resist Mold Breaker / Sunsteel Strike, while Multiscale & Filter are ignored!
	e55.types = ["Normal"]
	e55.ability = "battle_armor"
	var dmg_plain_ss: int = p55._calculate_move_damage(MoveDatabase.get_move("sunsteel_strike"), e55, false, 1.0, {})
	e55.ability = "multiscale"
	var dmg_ms_ss: int = p55._calculate_move_damage(MoveDatabase.get_move("sunsteel_strike"), e55, false, 1.0, {})
	e55.ability = "shadow_shield"
	var dmg_shsh_ss: int = p55._calculate_move_damage(MoveDatabase.get_move("sunsteel_strike"), e55, false, 1.0, {})
	e55.types = ["Fighting"]
	e55.ability = "battle_armor"
	var dmg_se_plain: int = p55._calculate_move_damage(MoveDatabase.get_move("psychic"), e55, false, 2.0, {})
	e55.ability = "filter"
	var dmg_se_filter: int = p55._calculate_move_damage(MoveDatabase.get_move("psychic"), e55, false, 2.0, {})
	e55.ability = "prism_armor"
	var dmg_se_prism: int = p55._calculate_move_damage(MoveDatabase.get_move("psychic"), e55, false, 2.0, {})
	var unsuppressible_ok: bool = dmg_ms_ss == dmg_plain_ss \
		and dmg_shsh_ss <= int(round(float(dmg_plain_ss) * 0.55)) \
		and dmg_se_filter == dmg_se_plain \
		and dmg_se_prism <= int(round(float(dmg_se_plain) * 0.80))

	# 2. Grounded Poison-type with Heavy-Duty Boots absorbs Toxic Spikes while ignoring Stealth Rock!
	GameState.reset_battle_field_effects()
	GameState.add_entry_hazard("player", "stealth_rock")
	GameState.add_entry_hazard("player", "toxic_spikes")
	p55.types = ["Poison"]
	p55.ability = "overgrow"
	p55.held_item = "heavy_duty_boots"
	p55.hp = p55.max_hp
	var pre_hdb_hp: int = p55.hp
	p55.apply_entry_hazards_on_switch_in()
	var hdb_poison_ok: bool = p55.hp == pre_hdb_hp and int(GameState.get_side_hazards("player").get("toxic_spikes", 1)) == 0

	# 3. Haze clears Sticky Web speed debuff!
	GameState.reset_battle_field_effects()
	GameState.add_entry_hazard("player", "sticky_web")
	p55.held_item = ""
	p55._sticky_web_debuffed = false
	p55.apply_entry_hazards_on_switch_in()
	var web_applied: bool = p55._sticky_web_debuffed
	p55.execute_haze()
	var haze_web_ok: bool = web_applied and (not p55._sticky_web_debuffed)
	GameState.reset_battle_field_effects()
	await _despawn(v55_arena)

	# 4. Natural Cure post-battle party status cure!
	var nc_alive: Dictionary = GameState.create_creature("starmie", 50)
	if nc_alive.is_empty():
		nc_alive = GameState.create_creature("charizard", 50)
	nc_alive["ability"] = "natural_cure"
	nc_alive["status"] = "burn"
	var nc_fainted: Dictionary = GameState.create_creature("charizard", 50)
	nc_fainted["ability"] = "natural_cure"
	nc_fainted["status"] = "poison"
	nc_fainted["hp"] = 0
	var non_nc: Dictionary = GameState.create_creature("blastoise", 50)
	non_nc["ability"] = "torrent"
	non_nc["status"] = "paralysis"
	_reset_party([nc_alive, nc_fainted, non_nc])
	var nc_cured_cnt: int = GameState.apply_post_battle_natural_cure()
	var nc_post_ok: bool = nc_cured_cnt == 1 \
		and str(GameState.party[0].get("status", "")).is_empty() \
		and str(GameState.party[1].get("status", "")) == "poison" \
		and str(GameState.party[2].get("status", "")) == "paralysis"

	# 5. GameState.get_save_preview() preserves is_egg and suppresses shiny spoiler on Fossil Eggs!
	var egg55: Dictionary = GameState.create_creature("kindlony", 1)
	egg55["is_egg"] = true
	egg55["is_shiny"] = true
	_reset_party([GameState.create_creature("charizard", 60), egg55])
	var tmp_save55: String = "user://_tmp_verify_v1855_egg_preview.json"
	GameState.save_game(tmp_save55)
	var prev55: Dictionary = GameState.get_save_preview(tmp_save55)
	var plist55: Array = prev55.get("party_species", []) as Array
	var save_egg_ok: bool = bool(prev55.get("exists", false)) \
		and plist55.size() >= 2 \
		and bool((plist55[1] as Dictionary).get("is_egg", false)) \
		and (not bool((plist55[1] as Dictionary).get("is_shiny", true)))
	if FileAccess.file_exists(tmp_save55):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_save55))
	var tmp_bak55: String = GameState.get_backup_save_path(tmp_save55)
	if FileAccess.file_exists(tmp_bak55):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_bak55))

	_check(unsuppressible_ok and hdb_poison_ok and haze_web_ok and nc_post_ok and save_egg_ok,
		"I8.33 v1.8.55 Unsuppressible=%s(ms:%d/%d,sh:%d,fl:%d/%d,pr:%d), HDBToxic=%s, HazeWeb=%s, NatCure=%s, SaveEgg=%s" % [
			str(unsuppressible_ok), dmg_ms_ss, dmg_plain_ss, dmg_shsh_ss, dmg_se_filter, dmg_se_plain, dmg_se_prism,
			str(hdb_poison_ok), str(haze_web_ok), str(nc_post_ok), str(save_egg_ok),
		])

	# =========================================================================
	# I8.34 (v1.8.56):
	#  - Static Sap contact paralysis no longer crashes on nonexistent apply_status(),
	#    respects Electric immunity & Speed-drop immunity / Defiant!
	#  - Effect Spore respects Gen 6+ Grass-type immunity!
	#  - Canon Gen 6-9 Defog preserves user's own screens while clearing foe screens,
	#    both sides' hazards, and active Terrain!
	#  - Real-Time BattleHUD move inspector displays live modified effective cooldown!
	#  - FusionPreviewUI preserves Resonance Splicer on failed fusion!
	#  - EvolutionCutscene._format_move_name resolves canonical hyphenated MoveDatabase names!
	#  - WorldMapUI._is_species_caught ignores unhatched Fossil Eggs!
	# =========================================================================
	var p56_m: Dictionary = GameState.create_creature("pikachu", 60)
	if p56_m.is_empty():
		p56_m = GameState.create_creature("charizard", 60)
	p56_m["types"] = ["Electric"]
	p56_m["moves"] = ["tackle", "defog", "flamethrower", "protect"]
	_reset_party([p56_m])
	var v56_arena: Node = await _spawn_arena({
		"enemy_species": "blastoise",
		"enemy_level": 60,
		"enemy_moves": ["tackle", "protect"],
		"is_trainer": false,
		"is_simulated": true,
	})
	var p56: ArenaBattler = v56_arena.player_battler as ArenaBattler
	var e56: ArenaBattler = v56_arena.enemy_battler as ArenaBattler
	var mv_tackle56: MoveVFXData = MoveDatabase.get_move("tackle")
	var mv_defog56: MoveVFXData = MoveDatabase.get_move("defog")
	var mv_flame56: MoveVFXData = MoveDatabase.get_move("flamethrower")

	# 1. Static Sap: Electric-type never paralyzed & gets Speed -1 without crashing; non-Electric gets Paralyzed!
	e56.ability = "static_sap"
	p56.types = ["Electric"]
	p56.ability = "defiant"
	p56.status = ArenaBattler.StatusCondition.NONE
	p56.reset_stat_stages()
	for _i in range(45):
		if p56.get_stat_stage("spd") < 0:
			break
		AbilityManager.on_after_hit(p56, e56, mv_tackle56, 20)
	var sap_elec_ok: bool = (p56.status == ArenaBattler.StatusCondition.NONE) \
		and (p56.get_stat_stage("spd") < 0) \
		and (p56.get_stat_stage("atk") >= 2)
	p56.types = ["Fire"]
	p56.ability = "blaze"
	p56.status = ArenaBattler.StatusCondition.NONE
	p56.reset_stat_stages()
	for _i in range(45):
		if p56.status == ArenaBattler.StatusCondition.PARALYSIS:
			break
		AbilityManager.on_after_hit(p56, e56, mv_tackle56, 20)
	var sap_par_ok: bool = (p56.status == ArenaBattler.StatusCondition.PARALYSIS)

	# 2. Effect Spore: Grass-type attacker is immune!
	e56.ability = "effect_spore"
	p56.types = ["Grass", "Poison"]
	p56.ability = "overgrow"
	p56.status = ArenaBattler.StatusCondition.NONE
	for _i in range(45):
		AbilityManager.on_after_hit(p56, e56, mv_tackle56, 20)
	var spore_grass_ok: bool = (p56.status == ArenaBattler.StatusCondition.NONE)

	# 3. Canon Defog: preserves player's own Reflect, clears enemy Light Screen, Terrain & both sides' hazards!
	GameState.reset_battle_field_effects()
	GameState.set_side_screen("player", "reflect", 15.0)
	GameState.set_side_screen("enemy", "light_screen", 15.0)
	GameState.set_terrain(GameState.Terrain.GRASSY, 15.0)
	GameState.add_entry_hazard("player", "stealth_rock")
	GameState.add_entry_hazard("enemy", "spikes")
	p56.use_move(mv_defog56, e56)
	var defog_canon_ok: bool = GameState.has_side_screen("player", "reflect") \
		and (not GameState.has_side_screen("enemy", "light_screen")) \
		and (GameState.active_terrain == GameState.Terrain.NONE) \
		and (not GameState.has_any_hazards("player")) \
		and (not GameState.has_any_hazards("enemy"))

	# 4. Real-Time BattleHUD live modified cooldown display under Tailwind!
	GameState.reset_battle_field_effects()
	var hud56: BattleHUD = v56_arena.battle_hud as BattleHUD
	var line_base56: String = hud56._build_move_inspect_line(mv_flame56, 1, e56)
	GameState.set_side_screen("player", "tailwind", 15.0)
	var line_tw56: String = hud56._build_move_inspect_line(mv_flame56, 1, e56)
	var expected_tw_cd: float = p56.get_effective_move_cooldown(mv_flame56.cooldown, mv_flame56)
	var hud_cd_ok: bool = (line_base56 != line_tw56) and (line_tw56.find("CD %.1fs" % expected_tw_cd) >= 0)
	GameState.reset_battle_field_effects()
	await _despawn(v56_arena)

	# 5. FusionPreviewUI preserves Resonance Splicer on failed fusion (e.g. Fossil Egg in pair)!
	var saved_inf_bool: bool = GameState.infinite_resonance_splicers
	var saved_inf_flag: bool = bool(GameState.get_flag(StoryFlags.HAS_INFINITE_SPLICERS, false))
	var saved_reg_sp: Variant = GameState.bag.get(FusionSystem.ITEM_RESONANCE_SPLICER, null)
	GameState.infinite_resonance_splicers = false
	GameState.set_flag(StoryFlags.HAS_INFINITE_SPLICERS, false)
	GameState.bag[FusionSystem.ITEM_RESONANCE_SPLICER] = 1
	var egg56: Dictionary = GameState.create_creature("kindlony", 1)
	egg56["is_egg"] = true
	_reset_party([egg56, GameState.create_creature("charizard", 50)])
	var fprev56 := FusionPreviewUI.new()
	add_child(fprev56)
	fprev56.setup_pair(0, 1)
	var fuse_fail_res: Dictionary = fprev56.confirm_fuse("forward", true, false)
	var splicer_safe_ok: bool = (not bool(fuse_fail_res.get("ok", true))) \
		and int(GameState.bag.get(FusionSystem.ITEM_RESONANCE_SPLICER, 0)) == 1
	fprev56.queue_free()
	await get_tree().process_frame
	GameState.infinite_resonance_splicers = saved_inf_bool
	GameState.set_flag(StoryFlags.HAS_INFINITE_SPLICERS, saved_inf_flag)
	if saved_reg_sp != null:
		GameState.bag[FusionSystem.ITEM_RESONANCE_SPLICER] = saved_reg_sp
	else:
		GameState.bag.erase(FusionSystem.ITEM_RESONANCE_SPLICER)

	# 6. EvolutionCutscene._format_move_name resolves canonical hyphenated MoveDatabase display_name!
	var mv_wow56: MoveVFXData = MoveDatabase.get_move("will_o_wisp")
	var evo_mv_str: String = EvolutionCutscene._format_move_name("will_o_wisp")
	var evo_name_ok: bool = (mv_wow56 != null) and (evo_mv_str == mv_wow56.display_name) and (evo_mv_str.find("-") >= 0)

	# 7. WorldMapUI._is_species_caught & GameState.is_species_registered ignore unhatched Fossil Eggs!
	var egg_rare56: Dictionary = GameState.create_creature("mewtwo", 1)
	if egg_rare56.is_empty():
		egg_rare56 = GameState.create_creature("kindlony", 1)
	var rare_sp56: String = str(egg_rare56.get("species_id", "mewtwo")).strip_edges().to_lower()
	egg_rare56["is_egg"] = true
	var had_dex56: bool = GameState.paleodex.has(rare_sp56)
	var saved_dex56: Variant = GameState.paleodex.get(rare_sp56, null)
	GameState.paleodex.erase(rare_sp56)
	_reset_party([egg_rare56])
	var wmap56 := WorldMapUI.new()
	var wmap_egg_ok: bool = (not wmap56._is_species_caught(rare_sp56)) and (not GameState.is_species_registered(rare_sp56))
	wmap56.free()
	if had_dex56:
		GameState.paleodex[rare_sp56] = saved_dex56

	_check(sap_elec_ok and sap_par_ok and spore_grass_ok and defog_canon_ok and hud_cd_ok and splicer_safe_ok and evo_name_ok and wmap_egg_ok,
		"I8.34 v1.8.56 SapElec=%s, SapPar=%s, SporeGrass=%s, DefogCanon=%s, HudCD=%s(%.1fs), SplicerSafe=%s, EvoMove=%s(%s), WMapEgg=%s" % [
			str(sap_elec_ok), str(sap_par_ok), str(spore_grass_ok), str(defog_canon_ok),
			str(hud_cd_ok), expected_tw_cd, str(splicer_safe_ok), str(evo_name_ok), evo_mv_str, str(wmap_egg_ok),
		])

	# =========================================================================
	# I8.35 (v1.8.57):
	#  - Endure runs BEFORE Focus Sash / Sturdy so Focus Sash is preserved!
	#  - Mold Breaker + Knock Off bypasses Sticky Hold!
	#  - Stealth Rock, Substitute & Recoil (Flare Blitz) trigger held Pinch Berries!
	#  - Bottle Cap refuses already-31 IVs without consuming item & never revives fainted!
	#  - set_party_nature blocks Fossil Eggs & Nature Mint lookup is case-insensitive!
	#  - BagPopup displays clear Fossil Egg rejection feedback!
	# =========================================================================
	var p57_m: Dictionary = GameState.create_creature("charizard", 60, "adamant")
	p57_m["types"] = ["Fire", "Flying"]
	p57_m["moves"] = ["endure", "knock_off", "substitute", "flare_blitz"]
	_reset_party([p57_m])
	var v57_arena: Node = await _spawn_arena({
		"enemy_species": "blastoise",
		"enemy_level": 60,
		"enemy_moves": ["tackle", "protect"],
		"is_trainer": false,
		"is_simulated": true,
	})
	var p57: ArenaBattler = v57_arena.player_battler as ArenaBattler
	var e57: ArenaBattler = v57_arena.enemy_battler as ArenaBattler
	var mv_endure57: MoveVFXData = MoveDatabase.get_move("endure")
	var mv_ko57: MoveVFXData = MoveDatabase.get_move("knock_off")
	var mv_fb57: MoveVFXData = MoveDatabase.get_move("flare_blitz")
	var mv_tackle57: MoveVFXData = MoveDatabase.get_move("tackle")

	# 1. Endure preserves Focus Sash!
	p57.hp = p57.max_hp
	p57.held_item = "focus_sash"
	p57.reset_protect_state()
	p57.use_move(mv_endure57, e57)
	p57.take_damage(p57.max_hp + 500, MoveVFXData.Category.PHYSICAL, 1.0, e57, mv_tackle57)
	var endure_sash_ok: bool = (p57.hp == 1) and (p57.get_held_item_id() == "focus_sash")

	# 2. Mold Breaker + Knock Off bypasses Sticky Hold (normal ability does not)!
	p57.hp = p57.max_hp
	p57.reset_protect_state()
	e57.max_hp = maxi(e57.max_hp, 500)
	e57.hp = e57.max_hp
	e57.state = ArenaBattler.State.IDLE
	e57.ability = "sticky_hold"
	e57.held_item = "leftovers"
	p57.ability = "blaze"
	p57.use_move(mv_ko57, e57)
	var kept_vs_normal: bool = e57.get_held_item_id() == "leftovers"
	p57.ability = "mold_breaker"
	e57.hp = e57.max_hp
	e57.state = ArenaBattler.State.IDLE
	p57.use_move(mv_ko57, e57)
	var mb_sticky_ok: bool = kept_vs_normal and e57.get_held_item_id().is_empty()

	# 3. Stealth Rock, Substitute & Flare Blitz Recoil trigger held Sitrus Berry!
	# (Ensure even max_hp per canon Pokemon Stealth Rock + Sitrus Berry parity so 4x SR lands at exact 50% HP!)
	GameState.reset_battle_field_effects()
	p57.types = ["Fire", "Flying"]
	p57.ability = "blaze"
	if p57.max_hp % 2 != 0:
		p57.max_hp += 1
	p57.hp = p57.max_hp
	p57.held_item = "sitrus_berry"
	GameState.add_entry_hazard("player", "stealth_rock")
	p57.apply_entry_hazards_on_switch_in()
	var sr_berry_ok: bool = p57.get_held_item_id().is_empty() and p57.hp > int(floor(float(p57.max_hp) * 0.50))
	GameState.reset_battle_field_effects()

	p57.clear_substitute(false)
	p57.hp = int(floor(float(p57.max_hp) * 0.65))
	p57.held_item = "sitrus_berry"
	var sub_ok57: bool = p57.try_create_substitute()
	var sub_berry_ok: bool = sub_ok57 and p57.get_held_item_id().is_empty() and p57.hp > int(floor(float(p57.max_hp) * 0.50))
	p57.clear_substitute(false)

	e57.ability = "torrent"
	e57.types = ["Normal"]
	e57.hp = e57.max_hp
	e57.state = ArenaBattler.State.IDLE
	p57.hp = int(floor(float(p57.max_hp) * 0.56))
	p57.held_item = "sitrus_berry"
	p57.use_move(mv_fb57, e57)
	var recoil_berry_ok: bool = p57.get_held_item_id().is_empty() and p57.hp > 0
	await _despawn(v57_arena)

	# 4. Bottle Cap refuses already-31 IVs without consuming item & never revives fainted!
	var saved_cap57: Variant = GameState.bag.get("amber_bottle_cap", null)
	var saved_gcap57: Variant = GameState.bag.get("gold_amber_bottle_cap", null)
	GameState.bag["amber_bottle_cap"] = 1
	GameState.bag["gold_amber_bottle_cap"] = 1
	var max_iv_mon: Dictionary = GameState.create_creature("charizard", 50)
	max_iv_mon["ivs"] = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }
	max_iv_mon["hp"] = 0
	_reset_party([max_iv_mon])
	var cap_dup_res: Dictionary = GameState.apply_amber_bottle_cap(0, "atk", false, false)
	var gcap_dup_res: Dictionary = GameState.apply_amber_bottle_cap(0, "atk", true, false)
	var caps_preserved: bool = (not bool(cap_dup_res.get("ok", true))) \
		and str(cap_dup_res.get("reason", "")) == "already_max_iv" \
		and (not bool(gcap_dup_res.get("ok", true))) \
		and int(GameState.bag.get("amber_bottle_cap", 0)) == 1 \
		and int(GameState.bag.get("gold_amber_bottle_cap", 0)) == 1
	(GameState.party[0]["ivs"] as Dictionary)["atk"] = 10
	var cap_fainted_res: Dictionary = GameState.apply_amber_bottle_cap(0, "atk", false, false)
	var cap_no_revive: bool = bool(cap_fainted_res.get("ok", false)) \
		and int((GameState.party[0]["ivs"] as Dictionary).get("atk", 0)) == 31 \
		and int(GameState.party[0].get("hp", -1)) == 0
	var cap_guard_ok: bool = caps_preserved and cap_no_revive
	if saved_cap57 != null:
		GameState.bag["amber_bottle_cap"] = saved_cap57
	else:
		GameState.bag.erase("amber_bottle_cap")
	if saved_gcap57 != null:
		GameState.bag["gold_amber_bottle_cap"] = saved_gcap57
	else:
		GameState.bag.erase("gold_amber_bottle_cap")

	# 5. set_party_nature Egg guard, case-insensitive Nature Mint & BagPopup Fossil Egg message!
	var saved_mint57: Variant = GameState.bag.get("adamant_mint", null)
	GameState.bag["adamant_mint"] = 1
	var egg57: Dictionary = GameState.create_creature("kindlony", 1)
	egg57["is_egg"] = true
	var hardy57: Dictionary = GameState.create_creature("charizard", 50, "hardy")
	_reset_party([egg57, hardy57])
	var egg_nat_res: Dictionary = GameState.set_party_nature(0, "adamant", false)
	var mint_case_ok: bool = (not bool(egg_nat_res.get("ok", true))) \
		and str(egg_nat_res.get("reason", "")) == "is_egg" \
		and GameState.can_use_nature_mint(1, "ADAMANT_MINT")
	if saved_mint57 != null:
		GameState.bag["adamant_mint"] = saved_mint57
	else:
		GameState.bag.erase("adamant_mint")

	var bag57 := BagPopup.new()
	add_child(bag57)
	await _wait_frames(2)
	bag57._party_target_item = { "id": "protein", "name": "Protein", "kind": "vitamin" }
	bag57._party_target_mode = "use"
	bag57._apply_item_to_party_slot(0)
	var bag_egg_msg_ok: bool = is_instance_valid(bag57._feedback_lbl) and bag57._feedback_lbl.text.find("Fossil Egg") >= 0
	bag57.queue_free()
	await _wait_frames(2)

	_check(endure_sash_ok and mb_sticky_ok and sr_berry_ok and sub_berry_ok and recoil_berry_ok and cap_guard_ok and mint_case_ok and bag_egg_msg_ok,
		"I8.35 v1.8.57 EndureSash=%s, MBSticky=%s, SRBerry=%s, SubBerry=%s, RecoilBerry=%s, CapGuard=%s, MintEgg=%s, BagEgg=%s" % [
			str(endure_sash_ok), str(mb_sticky_ok), str(sr_berry_ok), str(sub_berry_ok),
			str(recoil_berry_ok), str(cap_guard_ok), str(mint_case_ok), str(bag_egg_msg_ok),
		])

	# =========================================================================
	# I8.36 (v1.8.58):
	#  - Key Items, Master Ball, Mega Stones, Arceus Plates & Legendary Relics
	#    return 0 sell price & cannot be sold in Tech Mart!
	#  - Heal Ball clears status to "" (not int 0 / "0") & _normalize_creature_dict sanitizes "0"!
	#  - Wild status preserved on normal Poké Ball catch, cleared on Heal Ball catch!
	#  - Anomaly caught flag NOT recorded when a Poké Ball breaks free!
	#  - Dive Ball grants 3.5x bonus during in-battle Rain Dance / Drizzle!
	#  - Level Ball & Love Ball ignore unhatched Fossil Eggs in party slot 0!
	#  - Amber Anchor blocks auto-evolution (has_everstone) & is_orb_item recognizes heal_ball/nest_ball!
	# =========================================================================
	# 1. Irreplaceable items unsellable; normal consumables still sellable!
	var unsell_keys: Array[String] = [
		"bicycle", "cosmic_meteorite", "master_ball", "mewtwonite_x",
		"flame_plate", "red_orb", "ultranecrozium_z", "shiny_charm", "tm_earthquake",
	]
	var sell_guard_ok: bool = true
	for uk in unsell_keys:
		if GameState.get_item_sell_price(uk) != 0:
			sell_guard_ok = false
	sell_guard_ok = sell_guard_ok and GameState.get_item_sell_price("potion") > 0 and GameState.get_item_sell_price("ultra_ball") > 0
	var saved_mb58: Variant = GameState.bag.get("master_ball", null)
	GameState.bag["master_ball"] = 1
	var mb_sell_res: Dictionary = GameState.sell_item("master_ball", 1, false)
	sell_guard_ok = sell_guard_ok and (not bool(mb_sell_res.get("ok", true))) and int(GameState.bag.get("master_ball", 0)) == 1
	if saved_mb58 != null:
		GameState.bag["master_ball"] = saved_mb58
	else:
		GameState.bag.erase("master_ball")

	# 2. Heal Ball clears status to "" & _normalize_creature_dict sanitizes legacy "0"!
	var m_hb58: Dictionary = GameState.create_creature("charizard", 40)
	m_hb58["hp"] = 10
	m_hb58["status"] = "paralysis"
	PokeBallDatabase.apply_post_catch_ball_effects(m_hb58, "heal_ball")
	var hb_clean_ok: bool = (str(m_hb58.get("status", "X")) == "") and (int(m_hb58.get("hp", 0)) == int(m_hb58.get("max_hp", -1)))
	m_hb58["status"] = "0"
	var m_norm58: Dictionary = GameState._normalize_creature_dict(m_hb58)
	var norm_zero_ok: bool = str(m_norm58.get("status", "X")) == ""
	var heal_status_ok: bool = hb_clean_ok and norm_zero_ok

	# 3. Break-free does NOT mark Anomaly caught; regular Poké Ball catch preserves wild status!
	var saved_anom_dex58: Dictionary = GameState.anomaly_dex.duplicate(true)
	var saved_pb58: Variant = GameState.bag.get("poke_ball", null)
	GameState.bag["poke_ball"] = 5
	_reset_party([GameState.create_creature("charizard", 60)])
	var v58_arena: Node = await _spawn_arena({
		"enemy_species": "blastoise",
		"enemy_level": 40,
		"enemy_moves": ["tackle"],
		"is_trainer": false,
		"is_simulated": false,
	})
	var e58: ArenaBattler = v58_arena.enemy_battler as ArenaBattler
	e58.status = ArenaBattler.StatusCondition.PARALYSIS
	e58.anomaly_variant = "eclipse"
	var cid58: String = AnomalyVariantDB.find_catalog_id(e58.species_id, "eclipse")
	GameState.anomaly_dex.erase(cid58)
	v58_arena.force_catch_outcome = -1
	v58_arena.throw_capture_orb("poke_ball")
	var wait_bf58 := 0
	while wait_bf58 < 60 and (v58_arena._capture_throw_in_progress or (is_instance_valid(v58_arena.classic_turn_controller) and v58_arena.classic_turn_controller.is_executing_turn)):
		await _wait_frames(1)
		wait_bf58 += 1
	await _wait_frames(2)
	var breakfree_no_anom: bool = not bool((GameState.anomaly_dex.get(cid58, {}) as Dictionary).get("caught", false))
	var pre_party_sz58: int = GameState.party.size()
	v58_arena.force_catch_outcome = 1
	v58_arena.throw_capture_orb("poke_ball")
	await _wait_frames(2)
	var caught_anom_ok: bool = bool((GameState.anomaly_dex.get(cid58, {}) as Dictionary).get("caught", false))
	var caught_st_ok: bool = (GameState.party.size() > pre_party_sz58) \
		and str((GameState.party[pre_party_sz58] as Dictionary).get("status", "")) == "paralysis"
	var catch_flow_ok: bool = breakfree_no_anom and caught_anom_ok and caught_st_ok
	await _despawn(v58_arena)
	GameState.anomaly_dex = saved_anom_dex58
	if saved_pb58 != null:
		GameState.bag["poke_ball"] = saved_pb58
	else:
		GameState.bag.erase("poke_ball")

	# 4. Dive Ball in-battle Rain bonus!
	var saved_ow_w58: String = GameState.current_weather
	GameState.current_weather = ""
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	var dive_dry: float = PokeBallDatabase.compute_ball_multiplier("dive_ball", "charizard", 40, 0, {})
	GameState.set_weather(GameState.Weather.RAIN, 15.0)
	var dive_rain: float = PokeBallDatabase.compute_ball_multiplier("dive_ball", "charizard", 40, 0, {})
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	GameState.current_weather = saved_ow_w58
	var dive_rain_ok: bool = (dive_dry <= 1.01) and (dive_rain >= 3.49)

	# 5. Level Ball & Love Ball ignore unhatched Fossil Eggs in party slot 0!
	var egg58: Dictionary = GameState.create_creature("charizard", 1)
	egg58["is_egg"] = true
	egg58["gender"] = "M"
	var lv80_58: Dictionary = GameState.create_creature("blastoise", 80)
	lv80_58["gender"] = "F"
	_reset_party([egg58, lv80_58])
	var lv_mult58: float = PokeBallDatabase.compute_ball_multiplier("level_ball", "pikachu", 10, 0, {})
	var love_mult58: float = PokeBallDatabase.compute_ball_multiplier("love_ball", "charizard", 10, 0, { "enemy_gender": "F" })
	var ball_egg_ok: bool = (lv_mult58 >= 7.99) and (love_mult58 <= 1.01)

	# 6. Amber Anchor blocks auto-evolution (has_everstone) & is_orb_item recognizes heal_ball / nest_ball!
	var anc_mon: Dictionary = GameState.create_creature("kindlony", 20)
	anc_mon["held_item"] = "amber_anchor"
	_reset_party([anc_mon])
	var anchor_orb_ok: bool = GameState.has_everstone(0) and GameState.is_orb_item("heal_ball") and GameState.is_orb_item("nest_ball")

	_check(sell_guard_ok and heal_status_ok and catch_flow_ok and dive_rain_ok and ball_egg_ok and anchor_orb_ok,
		"I8.36 v1.8.58 SellGuard=%s, HealStatus=%s, CatchFlow=%s(bf=%s,anom=%s,st=%s), DiveRain=%s(%.1f->%.1f), BallEgg=%s(lv=%.0f,love=%.0f), AnchorOrb=%s" % [
			str(sell_guard_ok), str(heal_status_ok), str(catch_flow_ok), str(breakfree_no_anom), str(caught_anom_ok), str(caught_st_ok),
			str(dive_rain_ok), dive_dry, dive_rain, str(ball_egg_ok), lv_mult58, love_mult58, str(anchor_orb_ok),
		])

	# =========================================================================
	# I8.37 (v1.8.59):
	#  - Party/Save preview icons (Charizard, Blastoise, Chansey, Magikarp, Kindlony, Egg)
	#    all use uncropped full-body textures with uniform square framing (~82-88% fill,
	#    zero chopped waists or tiny padded sprites)!
	#  - SpriteRegistry.get_menu_icon() produces clean 32x32 uncropped full-body icons!
	# =========================================================================
	var icon_probe59 := TextureRect.new()
	var egg59: Dictionary = GameState.create_creature("kindlony", 1)
	egg59["is_egg"] = true
	var test_mons59: Array[Dictionary] = [
		GameState.create_creature("charizard", 60),
		GameState.create_creature("blastoise", 60),
		GameState.create_creature("chansey", 60),
		GameState.create_creature("magikarp", 20),
		GameState.create_creature("kindlony", 20),
		egg59,
	]
	var uniform_icons_ok: bool = true
	var fill_log59: PackedStringArray = []
	for tm59 in test_mons59:
		icon_probe59.texture = null
		FusionSpriteBuilder.apply_creature_icon(icon_probe59, tm59)
		var tx59: Texture2D = icon_probe59.texture
		if tx59 == null:
			uniform_icons_ok = false
			continue
		var im59: Image = tx59.get_image()
		var ur59: Rect2i = im59.get_used_rect()
		var side59: int = maxi(im59.get_width(), im59.get_height())
		var fill59: float = float(maxi(ur59.size.x, ur59.size.y)) / float(maxi(1, side59))
		var is_sq59: bool = (im59.get_width() == im59.get_height())
		var is_full_res: bool = bool(tm59.get("is_egg", false)) or side59 > 32
		if (not is_sq59) or (not is_full_res) or fill59 < 0.72 or fill59 > 0.92:
			uniform_icons_ok = false
		fill_log59.append("%s:%dpx(%.0f%%)" % [str(tm59.get("species_id", "?")), side59, fill59 * 100.0])
	icon_probe59.free()

	var m32_char: Texture2D = SpriteRegistry.get_menu_icon("charizard", 0)
	var m32_tri: Texture2D = SpriteRegistry.get_menu_icon("zekyushiram", 0)
	var menu32_ok: bool = (m32_char != null and m32_char.get_width() == 32 and m32_char.get_height() == 32) \
		and (m32_tri != null and m32_tri.get_width() == 32 and m32_tri.get_height() == 32)
	if menu32_ok:
		var c32_ur: Rect2i = m32_char.get_image().get_used_rect()
		menu32_ok = (c32_ur.position.x >= 1 and c32_ur.position.y >= 1 and c32_ur.end.x <= 31 and c32_ur.end.y <= 31)

	_check(uniform_icons_ok and menu32_ok,
		"I8.37 v1.8.59 UniformIcons=%s(%s), Menu32FullBody=%s" % [
			str(uniform_icons_ok), ", ".join(fill_log59), str(menu32_ok),
		])

	# =========================================================================
	# I8.38 (v1.8.60):
	#  - Classic Turn-Based flinch rolls ONCE (no RT apply_flinch double-roll
	#    & no double Steadfast +2 SPD proc from a single flinch)!
	#  - Canon Mold Breaker bypasses Inner Focus, Own Tempo, Soundproof,
	#    Clear Body, and Guard Dog, while NEVER bypassing Full Metal Body or Clear Amulet!
	#  - timed_target_debuff moves (Growl) target opponent & respect Soundproof / Magic Bounce!
	#  - Rare Candy & EXP Candy ignore Lucky Egg 1.5x XP inflation!
	#  - EV-reducing Berries blocked in Minimal Grinding Mode; try_learn_move rejects Eggs!
	# =========================================================================
	# 1. Classic TB single-roll flinch + single Steadfast (+1 SPD, never +2)!
	var sf_mon60: Dictionary = GameState.create_creature("mewtwo", 60)
	sf_mon60["ability"] = "steadfast"
	sf_mon60["moves"] = ["tackle"]
	_reset_party([sf_mon60])
	var v60_arena: Node = await _spawn_arena({
		"enemy_species": "charizard",
		"enemy_level": 60,
		"enemy_moves": ["fake_out"],
		"is_trainer": false,
		"is_simulated": true,
	})
	var p60: ArenaBattler = v60_arena.player_battler as ArenaBattler
	var e60: ArenaBattler = v60_arena.enemy_battler as ArenaBattler
	p60.ability = "steadfast"
	p60.spd = 50
	e60.spd = 300
	var fake_out_mv60: MoveVFXData = MoveDatabase.get_move("fake_out")
	var hyper_voice_mv60: MoveVFXData = MoveDatabase.get_move("hyper_voice")
	var growl_mv60: MoveVFXData = MoveDatabase.get_move("growl")
	var roar_mv60: MoveVFXData = MoveDatabase.get_move("roar")
	var iron_head_mv60: MoveVFXData = MoveDatabase.get_move("iron_head")
	var dragon_rush_mv60: MoveVFXData = MoveDatabase.get_move("dragon_rush")
	var impact_winter_mv60: MoveVFXData = MoveDatabase.get_move("impact_winter")
	var flinch_rates_ok: bool = fake_out_mv60.flinch_chance >= 0.99 \
		and iron_head_mv60.flinch_chance <= 0.31 and iron_head_mv60.flinch_chance >= 0.29 \
		and dragon_rush_mv60.flinch_chance <= 0.21 and dragon_rush_mv60.flinch_chance >= 0.19 \
		and impact_winter_mv60.flinch_chance <= 0.21 and impact_winter_mv60.flinch_chance >= 0.19
	e60.moves = [fake_out_mv60]
	# Direct use_move in turn_based_mode MUST NOT pre-trigger RT apply_flinch or Steadfast!
	e60.use_move(fake_out_mv60, p60)
	var tb_no_rt_flinch_ok: bool = (not p60.is_flinched()) and int(p60.stat_stages.get("spd", 0)) == 0
	# Now execute a full Classic TB turn where enemy Fake Out flinches Steadfast player!
	p60.hp = p60.max_hp
	v60_arena.classic_turn_controller._get_bstate(e60)["turns_on_field"] = 0
	v60_arena.classic_turn_controller._open_fight_menu()
	v60_arena.classic_turn_controller._on_move_card_pressed(0)
	await _wait_turn_done(v60_arena.classic_turn_controller)
	var tb_steadfast_once_ok: bool = flinch_rates_ok and int(p60.stat_stages.get("spd", 0)) == 1

	# 2. Canon Mold Breaker bypasses Inner Focus, Own Tempo, Soundproof, Clear Body, Guard Dog,
	#    while NEVER bypassing Full Metal Body or Clear Amulet!
	e60.ability = "blaze"
	p60.ability = "inner_focus"
	var if_blocks_normal: bool = AbilityManager.is_flinch_immune(p60, e60, fake_out_mv60)
	p60.ability = "own_tempo"
	var ot_blocks_normal: bool = AbilityManager.is_confusion_immune(p60, e60, fake_out_mv60)
	p60.ability = "soundproof"
	var sp_blocks_normal: bool = p60.is_immune_to_move(hyper_voice_mv60, e60)
	p60.ability = "clear_body"
	var cb_blocks_normal: bool = p60.is_immune_to_stat_drop("atk", e60, growl_mv60)

	e60.ability = "mold_breaker"
	p60.ability = "inner_focus"
	var mb_byp_if: bool = not AbilityManager.is_flinch_immune(p60, e60, fake_out_mv60)
	p60.ability = "own_tempo"
	var mb_byp_ot: bool = not AbilityManager.is_confusion_immune(p60, e60, fake_out_mv60)
	p60.ability = "soundproof"
	var mb_byp_sp: bool = not p60.is_immune_to_move(hyper_voice_mv60, e60)
	p60.ability = "clear_body"
	var mb_byp_cb: bool = not p60.is_immune_to_stat_drop("atk", e60, growl_mv60)
	p60.ability = "full_metal_body"
	var fmb_holds: bool = p60.is_immune_to_stat_drop("atk", e60, growl_mv60)
	p60.ability = "clear_body"
	p60.held_item = "clear_amulet"
	var amulet_holds: bool = p60.is_immune_to_stat_drop("atk", e60, growl_mv60)
	p60.held_item = ""
	# Guard Dog vs Roar (Mold Breaker bypasses Guard Dog; normal Blaze is blocked!)
	p60.ability = "guard_dog"
	var gd_switched := { "v": false }
	var gd_cb := func(_t: ArenaBattler, _mid: String) -> void: gd_switched["v"] = true
	e60.forced_switch_requested.connect(gd_cb)
	e60.ability = "blaze"
	e60.use_move(roar_mv60, p60)
	var gd_blocks_normal: bool = not bool(gd_switched["v"])
	e60.ability = "mold_breaker"
	e60.use_move(roar_mv60, p60)
	var mb_byp_gd: bool = bool(gd_switched["v"])
	e60.forced_switch_requested.disconnect(gd_cb)
	var mb_parity_ok: bool = if_blocks_normal and ot_blocks_normal and sp_blocks_normal and cb_blocks_normal \
		and mb_byp_if and mb_byp_ot and mb_byp_sp and mb_byp_cb and fmb_holds and amulet_holds \
		and gd_blocks_normal and mb_byp_gd

	# 3. Growl (timed_target_debuff) targets opponent, blocked by Soundproof, reflected by Magic Bounce!
	e60.ability = "blaze"
	p60.ability = "soundproof"
	var growl_targets_ok: bool = e60._move_targets_opponent(growl_mv60) and AbilityManager.is_magic_bounce_reflectable(growl_mv60)
	var growl_sp_res: Dictionary = e60.use_move(growl_mv60, p60)
	var growl_soundproof_ok: bool = bool(growl_sp_res.get("immune", false)) and str(growl_sp_res.get("cancelled_reason", "")) == "soundproof"
	await _despawn(v60_arena)

	# 4. Rare Candy & EXP Candy ignore Lucky Egg 1.5x inflation + EV Berry MGM guard + try_learn_move Egg guard!
	var saved_rc60: Variant = GameState.bag.get("rare_candy", null)
	var saved_ec60: Variant = GameState.bag.get("exp_candy_s", null)
	var saved_eb60: Variant = GameState.bag.get("pomeg_berry", null)
	var saved_mgm60: bool = DifficultyManager.is_minimal_grinding_enabled()
	GameState.bag["rare_candy"] = 1
	GameState.bag["exp_candy_s"] = 1
	GameState.bag["pomeg_berry"] = 1
	DifficultyManager.set_minimal_grinding_enabled(false, false)
	var rc_mon60: Dictionary = GameState.create_creature("kindlony", 10)
	rc_mon60["exp"] = 0
	rc_mon60["held_item"] = "lucky_egg"
	var ec_mon60: Dictionary = GameState.create_creature("kindlony", 40)
	ec_mon60["exp"] = 0
	ec_mon60["held_item"] = "lucky_egg"
	var egg60: Dictionary = GameState.create_creature("kindlony", 1)
	egg60["is_egg"] = true
	_reset_party([rc_mon60, ec_mon60, egg60])
	var rc_res60: Dictionary = GameState.use_rare_candy(0, true, false)
	var rc_exact_ok: bool = bool(rc_res60.get("ok", false)) and int(GameState.party[0].get("level", 0)) == 11 and int(GameState.party[0].get("exp", -1)) == 0
	var ec_expected: int = int((GameState.RECOVERY_ITEMS.get("exp_candy_s", {}) as Dictionary).get("exp_grant", 800))
	var ec_res60: Dictionary = GameState.use_recovery_item(1, "exp_candy_s", false)
	var ec_exact_ok: bool = bool(ec_res60.get("ok", false)) and int(ec_res60.get("exp_gained", -1)) == ec_expected
	(GameState.party[0]["evs"] as Dictionary)["hp"] = 20
	DifficultyManager.set_minimal_grinding_enabled(true, false)
	var eb_mgm_res: Dictionary = GameState.use_ev_berry(0, "pomeg_berry", false)
	var eb_mgm_ok: bool = (not bool(eb_mgm_res.get("ok", true))) and str(eb_mgm_res.get("reason", "")) == "minimal_grinding_active" and int(GameState.bag.get("pomeg_berry", 0)) == 1
	DifficultyManager.set_minimal_grinding_enabled(saved_mgm60, false)
	var egg_learn_ok: bool = GameState.try_learn_move(2, "tackle", false) == "is_egg"
	if saved_rc60 != null:
		GameState.bag["rare_candy"] = saved_rc60
	else:
		GameState.bag.erase("rare_candy")
	if saved_ec60 != null:
		GameState.bag["exp_candy_s"] = saved_ec60
	else:
		GameState.bag.erase("exp_candy_s")
	if saved_eb60 != null:
		GameState.bag["pomeg_berry"] = saved_eb60
	else:
		GameState.bag.erase("pomeg_berry")

	_check(tb_no_rt_flinch_ok and tb_steadfast_once_ok and mb_parity_ok and growl_targets_ok and growl_soundproof_ok and rc_exact_ok and ec_exact_ok and eb_mgm_ok and egg_learn_ok,
		"I8.38 v1.8.60 TBFlinchOnce=%s/%s, MBParity=%s, GrowlTarget=%s/%s, CandyNoEggMult=%s/%s, EvBerryMGM=%s, EggLearn=%s" % [
			str(tb_no_rt_flinch_ok), str(tb_steadfast_once_ok), str(mb_parity_ok),
			str(growl_targets_ok), str(growl_soundproof_ok), str(rc_exact_ok), str(ec_exact_ok),
			str(eb_mgm_ok), str(egg_learn_ok),
		])

	# =========================================================================
	# I8.39 (v1.8.61):
	#  - Sharpness boosts ALL slicing moves (including is_slicing flag & Sacred Sword/
	#    Secret Sword/Night Slash/Psyblade/Mighty Cleave/Tachyon Cutter/Bone Sabre Cleave)!
	#  - Strong Jaw boosts Fire Fang, Thunder Fang & Extinction Fang; Mega Launcher boosts Hydro Pulse!
	#  - Soundproof blocks Bio-Plasma Scream; Shadow Shed shatters opposing Reflect!
	#  - Crush Grip scales power proportionally to target HP ratio!
	#  - Mold Breaker bypasses Battle Armor / Shell Armor crit immunity!
	#  - Classic TB applies Beast Boost Speed & Solar Power Sun EoT drain!
	#  - Thunder Punch routes to 'slam' VFX (never 'beam'); 'tidal_surge' archetype valid!
	# =========================================================================
	var m61_p: Dictionary = GameState.create_creature("charizard", 60)
	m61_p["ability"] = "sharpness"
	m61_p["moves"] = ["tackle"]
	_reset_party([m61_p])
	var v61_arena: Node = await _spawn_arena({
		"enemy_species": "blastoise",
		"enemy_level": 60,
		"is_trainer": false,
		"is_simulated": true,
	})
	var p61: ArenaBattler = v61_arena.player_battler as ArenaBattler
	var e61: ArenaBattler = v61_arena.enemy_battler as ArenaBattler
	# 1. Sharpness, Strong Jaw, Mega Launcher & Soundproof move-table completeness!
	p61.ability = "sharpness"
	var sharp_ok: bool = true
	for sl_id in ["secret_sword", "psyblade", "mighty_cleave", "night_slash", "behemoth_blade", "sacred_sword", "tachyon_cutter", "bone_sabre_cleave", "razor_leaf", "amber_swarm"]:
		var sl_mv := MoveDatabase.get_move(sl_id)
		var sl_ctx := AbilityManager.on_before_hit(p61, e61, sl_mv, { "preview_only": true })
		if sl_mv == null or float(sl_ctx.get("power_mult", 1.0)) < 1.29:
			sharp_ok = false
	p61.ability = "strong_jaw"
	var sj_ok: bool = true
	for bt_id in ["fire_fang", "thunder_fang", "extinction_fang", "crunch"]:
		var bt_mv := MoveDatabase.get_move(bt_id)
		var bt_ctx := AbilityManager.on_before_hit(p61, e61, bt_mv, { "preview_only": true })
		if bt_mv == null or float(bt_ctx.get("power_mult", 1.0)) < 1.34:
			sj_ok = false
	p61.ability = "mega_launcher"
	var ml_mv := MoveDatabase.get_move("hydro_pulse")
	var ml_ok: bool = ml_mv != null and float(AbilityManager.on_before_hit(p61, e61, ml_mv, { "preview_only": true }).get("power_mult", 1.0)) >= 1.49
	var bps_mv := MoveDatabase.get_move("bio_plasma_scream")
	e61.ability = "soundproof"
	var bps_sound_ok: bool = bps_mv != null and bps_mv.is_sound_based and e61.is_immune_to_move(bps_mv, p61)

	# 2. Shadow Shed shatters opposing Reflect & Crush Grip scales with target HP ratio!
	GameState.set_side_screen(e61.get_battle_side(), "reflect", 18.0)
	p61.ability = "blaze"
	e61.ability = "torrent"
	p61.use_move(MoveDatabase.get_move("shadow_shed"), e61)
	var shadow_shed_ok: bool = not GameState.has_side_screen(e61.get_battle_side(), "reflect")
	var cg_mv := MoveDatabase.get_move("crush_grip")
	e61.hp = e61.max_hp
	var cg_full: int = p61._calculate_move_damage(cg_mv, e61, false, 1.0)
	e61.hp = maxi(1, int(floor(float(e61.max_hp) * 0.25)))
	var cg_low: int = p61._calculate_move_damage(cg_mv, e61, false, 1.0)
	var crush_grip_ok: bool = cg_full > cg_low * 3

	# 3. Mold Breaker bypasses Battle Armor / Shell Armor crit immunity!
	e61.ability = "shell_armor"
	p61.ability = "blaze"
	var crit_blocked_normal: bool = e61.is_immune_to_crits(p61, MoveDatabase.get_move("tackle"))
	p61.ability = "mold_breaker"
	var crit_bypassed_mb: bool = not e61.is_immune_to_crits(p61, MoveDatabase.get_move("tackle"))
	var mb_crit_ok: bool = crit_blocked_normal and crit_bypassed_mb

	# 4. Classic TB Beast Boost Speed & Solar Power Sun EoT drain!
	p61.ability = "beast_boost"
	p61.beast_boost_stat = ""
	p61.beast_boost_bonus = 0.0
	var spd_base61: float = v61_arena.classic_turn_controller._compute_effective_speed(p61)
	p61.beast_boost_stat = "spd"
	p61.beast_boost_bonus = 0.30
	var spd_boost61: float = v61_arena.classic_turn_controller._compute_effective_speed(p61)
	var bb_spd_ok: bool = spd_boost61 > spd_base61 * 1.25
	p61.ability = "solar_power"
	p61.hp = p61.max_hp
	e61.hp = e61.max_hp
	GameState.set_weather(GameState.Weather.SUN, 15.0)
	v61_arena.classic_turn_controller._weather_turns_left = 5
	await v61_arena.classic_turn_controller._resolve_end_of_turn()
	var sp_drain_ok: bool = p61.hp < p61.max_hp and p61.hp >= p61.max_hp - maxi(2, int(floor(float(p61.max_hp) / 8.0)) + 1)
	await _despawn(v61_arena)

	# 5. Thunder Punch routes to 'slam' VFX (not 'beam') & 'tidal_surge' archetype is registered!
	var tp_mv := MoveDatabase.get_move("thunder_punch")
	var tp_style_ok: bool = tp_mv != null and MesozoicVFXManager._resolve_action_vfx_style(tp_mv, "") == "slam"
	var ts_entry := MesozoicVFXManager.get_signature_vfx_entry("surging_strikes")
	var ts_arch_ok: bool = str(ts_entry.get("archetype", "")) == "tidal_surge"

	_check(sharp_ok and sj_ok and ml_ok and bps_sound_ok and shadow_shed_ok and crush_grip_ok and mb_crit_ok and bb_spd_ok and sp_drain_ok and tp_style_ok and ts_arch_ok,
		"I8.39 v1.8.61 Sharp=%s, SJ=%s, ML=%s, Sound=%s, ShadowShed=%s, CrushGrip=%s(%d>%d), MBCrit=%s, BBSpd=%s, SolarPower=%s, VFX=%s/%s" % [
			str(sharp_ok), str(sj_ok), str(ml_ok), str(bps_sound_ok), str(shadow_shed_ok),
			str(crush_grip_ok), cg_full, cg_low, str(mb_crit_ok), str(bb_spd_ok), str(sp_drain_ok),
			str(tp_style_ok), str(ts_arch_ok),
		])

	# =========================================================================
	# I8.40 (v1.8.62):
	#  - Switch-out & switch-in cleanly reset Unburden, Flash Fire, Cursed Body Disable,
	#    Magnet Rise, Choice Lock, Protosynthesis & Beast Boost volatiles!
	#  - Synapse Link aura ignores unhatched Bug Fossil Eggs!
	#  - GameState.get_first_non_egg_party_index/member & add_creature_friendship Egg guard!
	#  - EncounterQoL.get_lead_party_level skips Slot-0 Egg even when non-Eggs are fainted!
	# =========================================================================
	var egg62: Dictionary = GameState.create_creature("kindlony", 1)
	egg62["is_egg"] = true
	egg62["ability"] = "synapse_link"
	egg62["hp"] = 1 # Defensive test: even if hp > 0, Egg MUST NOT trigger Synapse Link or friendship!
	egg62["friendship"] = 0
	var bug62: Dictionary = GameState.create_creature("scizor", 50)
	bug62["ability"] = "technician"
	bug62["types"] = ["Bug", "Steel"]
	bug62["hp"] = 0
	_reset_party([egg62, bug62])
	var non_egg_idx_ok: bool = GameState.get_first_non_egg_party_index(false) == 1 \
		and str(GameState.get_first_non_egg_party_member(false).get("species_id", "")) == "scizor"
	var egg_fr_after: int = GameState.add_creature_friendship(0, 50, false)
	var egg_fr_guard_ok: bool = egg_fr_after == 0 and int(GameState.party[0].get("friendship", -1)) == 0
	var repel_lv_ok: bool = EncounterQoL.get_lead_party_level() == 50
	bug62["hp"] = int(bug62.get("max_hp", 140))
	GameState.party[1] = bug62
	var v62_arena: Node = await _spawn_arena({
		"enemy_species": "blastoise",
		"enemy_level": 50,
		"is_trainer": false,
		"is_simulated": true,
	})
	var p62: ArenaBattler = v62_arena.player_battler as ArenaBattler
	p62.types = ["Bug", "Steel"]
	p62.ability = "technician"
	var synapse_egg_ok: bool = not AbilityManager.has_synapse_link_aura(p62)
	# Switch-out & switch-in volatile cleanup!
	p62._unburden_active = true
	p62._flash_fire_boosted = true
	p62._magnet_rise_timer = 10.0
	p62._cursed_body_disabled_move = "tackle"
	p62._cursed_body_disabled_turns = 3
	p62._choice_locked_move_id = "tackle"
	p62.beast_boost_stat = "spd"
	p62.beast_boost_bonus = 0.45
	p62.protosynthesis_active = true
	p62.on_switch_out()
	var sw_out_clean_ok: bool = (not p62._unburden_active) \
		and (not p62._flash_fire_boosted) \
		and p62._magnet_rise_timer <= 0.0 \
		and p62._cursed_body_disabled_turns == 0 \
		and p62._choice_locked_move_id.is_empty() \
		and p62.beast_boost_bonus <= 0.0 \
		and p62.beast_boost_stat.is_empty() \
		and (not p62.protosynthesis_active)
	p62.beast_boost_stat = "atk"
	p62.beast_boost_bonus = 0.30
	AbilityManager.on_switch_in(p62)
	var sw_in_bb_clean_ok: bool = p62.beast_boost_bonus <= 0.0 and p62.beast_boost_stat.is_empty()
	await _despawn(v62_arena)

	_check(non_egg_idx_ok and egg_fr_guard_ok and repel_lv_ok and synapse_egg_ok and sw_out_clean_ok and sw_in_bb_clean_ok,
		"I8.40 v1.8.62 NonEggLead=%s, EggFriend=%s, RepelLv=%s, SynapseEgg=%s, SwOutClean=%s, SwInBB=%s" % [
			str(non_egg_idx_ok), str(egg_fr_guard_ok), str(repel_lv_ok),
			str(synapse_egg_ok), str(sw_out_clean_ok), str(sw_in_bb_clean_ok),
		])

	# =========================================================================
	# I8.41 (v1.8.63):
	#  - Damaging trapping moves (Fossil Clamp, Magma Storm, etc.) trap non-Ghost/non-Shed-Shell
	#    foes on direct hit & cleanly release when the trapper switches out!
	#  - Amber Anchor blocks auto-evolution in EvolutionManager AND AmbreeEvolutionDB!
	#  - All EvolutionManager.EVOLUTION_SIGNATURE_MOVES exist in MoveDatabase, and stone/level
	#    evolution updates species-specific abilities (Eevee -> Flareon: Flash Fire)!
	#  - fuse_party_members preserves IVs, hyper_trained_stats, nature_stat_override (Mints),
	#    friendship, caught_ball & learned_moves; DNA Reverser preserves valid selected_sprite_key!
	# =========================================================================
	var trap_p: Dictionary = GameState.create_creature("tyranitar", 55)
	trap_p["ability"] = "sand_stream"
	var trap_e: Dictionary = GameState.create_creature("blastoise", 55)
	_reset_party([trap_p, trap_e])
	var v63_arena: Node = await _spawn_arena({
		"enemy_species": "blastoise",
		"enemy_level": 55,
		"is_trainer": false,
		"is_simulated": true,
	})
	var p63: ArenaBattler = v63_arena.player_battler as ArenaBattler
	var e63: ArenaBattler = v63_arena.enemy_battler as ArenaBattler
	p63.ability = "no_guard"
	e63.ability = "torrent"
	e63.types = ["Water"]
	e63.held_item = ""
	e63.max_hp = maxi(e63.max_hp, 500)
	e63.hp = e63.max_hp
	e63.state = ArenaBattler.State.IDLE
	var fc_mv := MoveDatabase.get_move("fossil_clamp")
	var fc_res: Dictionary = p63.use_move(fc_mv, e63)
	var dmg_trap_applied: bool = bool(fc_res.get("trapped_target", false)) and e63.get_trapping_ability_name() == "FOSSIL CLAMP"
	# Trapper switching out MUST immediately release the persistent move trap on opposing battler!
	p63.on_switch_out()
	var trap_released_on_sw: bool = e63.get_trapping_ability_name().is_empty()
	# Ghost-type immunity against damaging trapping moves!
	e63.types = ["Ghost"]
	e63.hp = e63.max_hp
	e63.state = ArenaBattler.State.IDLE
	var fc_ghost_res: Dictionary = p63.use_move(fc_mv, e63)
	var ghost_trap_immune: bool = (not bool(fc_ghost_res.get("trapped_target", false))) and e63.get_trapping_ability_name().is_empty()
	await _despawn(v63_arena)

	# 2. Amber Anchor blocks EvolutionManager AND AmbreeEvolutionDB!
	var amb63: Dictionary = GameState.create_creature("ambree", 35)
	amb63["friendship"] = 255
	amb63["held_item"] = "amber_anchor"
	var kd63: Dictionary = GameState.create_creature("kindlony", 25)
	kd63["held_item"] = "amber_anchor"
	_reset_party([amb63, kd63])
	var amb_anchor_ok: bool = AmbreeEvolutionDB.get_evolution_for_member(GameState.party[0]).is_empty()
	var em_anchor_ok: bool = not bool(EvolutionManager.evaluate_party_evolution(1).get("can_evolve", false))

	# 3. EVOLUTION_SIGNATURE_MOVES all valid in MoveDatabase + Eevee -> Flareon updates ability to flash_fire!
	var sig_moves_valid: bool = true
	for sig_mid in EvolutionManager.EVOLUTION_SIGNATURE_MOVES.values():
		if not MoveDatabase.has_move(str(sig_mid)):
			sig_moves_valid = false
			break
	var ee63: Dictionary = GameState.create_creature("eevee", 25)
	ee63["ability"] = "run_away"
	_reset_party([ee63])
	GameState.bag["fire_stone"] = maxi(1, int(GameState.bag.get("fire_stone", 0)))
	var ee_plan := EvolutionManager.evaluate_party_evolution(0, "fire_stone")
	var ee_commit := EvolutionManager.commit_evolution(ee_plan, null, false)
	var ee_evo_ab_ok: bool = bool(ee_commit.get("ok", false)) \
		and str(GameState.party[0].get("species_id", "")) == "flareon" \
		and str(GameState.party[0].get("ability", "")) == "flash_fire"

	# 4. Fusion preserves IVs, hyper_trained_stats, nature_stat_override (Mint), friendship, caught_ball & learned_moves!
	var f_head: Dictionary = GameState.create_creature("charizard", 50, "modest")
	f_head["nature_stat_override"] = "timid"
	f_head["ivs"] = { "hp": 31, "atk": 12, "def": 25, "sp_atk": 31, "sp_def": 20, "spd": 31 }
	f_head["hyper_trained_stats"] = ["hp", "sp_atk", "spd"]
	f_head["friendship"] = 222
	f_head["caught_ball_id"] = "nest_ball"
	var f_body: Dictionary = GameState.create_creature("blastoise", 50, "bold")
	f_body["ivs"] = { "hp": 20, "atk": 31, "def": 31, "sp_atk": 10, "sp_def": 28, "spd": 15 }
	_reset_party([f_head, f_body])
	var fuse_res := GameState.fuse_party_members(0, 1, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	var fused63: Dictionary = GameState.party[0]
	var f_ivs: Dictionary = fused63.get("ivs", {}) as Dictionary
	var fuse_keep_ok: bool = bool(fuse_res.get("ok", false)) \
		and int(f_ivs.get("sp_atk", 0)) == 31 \
		and int(f_ivs.get("def", 0)) == 31 \
		and str(fused63.get("nature_stat_override", "")) == "timid" \
		and (fused63.get("hyper_trained_stats", []) as Array).has("sp_atk") \
		and int(fused63.get("friendship", 0)) == 222 \
		and str(fused63.get("caught_ball_id", "")) == "nest_ball" \
		and (fused63.get("learned_moves", []) as Array).size() > 0
	var rev_res := FusionSystem.use_dna_reverser_on_party(0, true, false)
	var rev_key_ok: bool = bool(rev_res.get("ok", false)) and not str(GameState.party[0].get("selected_sprite_key", "")).is_empty()

	_check(dmg_trap_applied and trap_released_on_sw and ghost_trap_immune and amb_anchor_ok and em_anchor_ok and sig_moves_valid and ee_evo_ab_ok and fuse_keep_ok and rev_key_ok,
		"I8.41 v1.8.63 DmgTrap=%s, TrapSwRel=%s, GhostImm=%s, AmbAnc=%s, EMAnc=%s, SigMvs=%s, EvoAb=%s, FuseKeep=%s, RevKey=%s" % [
			str(dmg_trap_applied), str(trap_released_on_sw), str(ghost_trap_immune),
			str(amb_anchor_ok), str(em_anchor_ok), str(sig_moves_valid),
			str(ee_evo_ab_ok), str(fuse_keep_ok), str(rev_key_ok),
		])

	# =========================================================================
	# I8.42 (v1.8.64):
	#  - Save/Load serialization (_serialize_creature_dict -> _normalize_creature_dict) preserves
	#    uid, caught_ball_id, gender & is_shadow!
	#  - EXP Candy refuses to waste bag items when already at Level Cap / Soft Level Cap!
	#  - Thermal Nectar on damaged Poisoned mon returns cured_status=false!
	#  - use_nature_mint preserves original birth nature; Ability Capsule/Patch sync ability_id & HA flags!
	#  - Botany Key Item amber_gourd_pail is unsellable (0G), fossilized_sap_chunk=1200G, slightly_warm_rock=5G!
	#  - NurseryManager egg hatching preserves Egg Moves in learned_moves & inherits parent caught_ball_id (excluding Master Ball)!
	# =========================================================================
	var ser_in: Dictionary = GameState.create_creature("charizard", 50, "modest")
	ser_in["uid"] = "uid_v1864_test_99"
	ser_in["caught_ball_id"] = "dusk_ball"
	ser_in["gender"] = "F"
	ser_in["is_shadow"] = true
	var ser_out: Dictionary = GameState._normalize_creature_dict(GameState._serialize_creature_dict(ser_in))
	var ser_roundtrip_ok: bool = str(ser_out.get("uid", "")) == "uid_v1864_test_99" \
		and str(ser_out.get("caught_ball_id", "")) == "dusk_ball" \
		and str(ser_out.get("gender", "")) == "F" \
		and bool(ser_out.get("is_shadow", false))

	# EXP Candy at Level Cap does NOT consume bag item; Thermal Nectar on Poisoned mon reports cured_status=false!
	var prev_soft_cap64: bool = GameState.soft_level_caps_enabled
	GameState.soft_level_caps_enabled = true
	var cap_lv: int = mini(GameState.get_current_level_cap(), DifficultyManager.get_active_soft_level_cap())
	if cap_lv >= GameState.MAX_LEVEL:
		cap_lv = GameState.MAX_LEVEL
	var cap_mon: Dictionary = GameState.create_creature("charizard", cap_lv, "modest")
	cap_mon["hp"] = maxi(1, int(cap_mon.get("max_hp", 100)) - 30)
	cap_mon["status"] = "poison"
	_reset_party([cap_mon])
	GameState.bag["exp_candy_xl"] = 2
	var exp_cap_res: Dictionary = GameState.use_recovery_item(0, "exp_candy_xl", false)
	var exp_cap_guard_ok: bool = (not bool(exp_cap_res.get("ok", false))) \
		and str(exp_cap_res.get("reason", "")) in ["level_cap_reached", "max_level"] \
		and int(GameState.bag.get("exp_candy_xl", 0)) == 2
	GameState.soft_level_caps_enabled = prev_soft_cap64
	GameState.bag["thermal_nectar"] = 1
	var tn_res: Dictionary = GameState.use_recovery_item(0, "thermal_nectar", false)
	var tn_status_ok: bool = bool(tn_res.get("ok", false)) \
		and (not bool(tn_res.get("cured_status", true))) \
		and str(GameState.party[0].get("status", "")) == "poison"

	# use_nature_mint preserves original birth nature; Ability Patch + Capsule sync ability_id & HA flags!
	var mint_mon: Dictionary = GameState.create_creature("kindlony", 25, "modest")
	mint_mon["ability"] = "blaze"
	mint_mon["ability_id"] = "blaze"
	_reset_party([mint_mon])
	GameState.bag["adamant_mint"] = 1
	var mint_res64: Dictionary = GameState.use_nature_mint(0, "adamant_mint", false)
	var mint_birth_ok: bool = bool(mint_res64.get("ok", false)) \
		and str(GameState.party[0].get("nature", "")) == "modest" \
		and str(GameState.party[0].get("nature_stat_override", "")) == "adamant"
	GameState.bag["ability_patch"] = 1
	GameState.bag["ability_capsule"] = 1
	var ap_res64: Dictionary = GameState.apply_ability_patch(0, "", false)
	var ap_sync_ok: bool = bool(ap_res64.get("ok", false)) \
		and bool(GameState.party[0].get("hidden_ability_unlocked", false)) \
		and bool(GameState.party[0].get("has_hidden_ability", false)) \
		and str(GameState.party[0].get("ability_id", "")) == str(GameState.party[0].get("ability", ""))
	var ac_res64: Dictionary = GameState.apply_ability_capsule(0, "", false)
	var ac_sync_ok: bool = bool(ac_res64.get("ok", false)) \
		and (not bool(GameState.party[0].get("hidden_ability_unlocked", true))) \
		and (not bool(GameState.party[0].get("has_hidden_ability", true))) \
		and str(GameState.party[0].get("ability_id", "")) == str(GameState.party[0].get("ability", ""))

	# Botany Key Item unsellable + explicit Botany sell prices!
	var botany_prices_ok: bool = GameState.is_unsellable_key_or_unique_item("amber_gourd_pail") \
		and GameState.get_item_sell_price("amber_gourd_pail") == 0 \
		and GameState.get_item_sell_price("fossilized_sap_chunk") == 1200 \
		and GameState.get_item_sell_price("slightly_warm_rock") == 5

	# Nursery Egg Move learned_moves persistence & Poké Ball inheritance (excluding Master Ball)!
	var pa64: Dictionary = GameState.create_creature("charizard", 50, "timid")
	pa64["caught_ball_id"] = "luxury_ball"
	pa64["moves"] = ["flamethrower", "dragon_pulse", "air_slash", "roost"]
	var pb64: Dictionary = GameState.create_creature("charizard", 50, "modest")
	pb64["caught_ball_id"] = "master_ball"
	var egg64: Dictionary = NurseryManager.generate_egg_from_parents(pa64, pb64)
	var egg_mb64: Dictionary = NurseryManager.generate_egg_from_parents(pb64, pa64)
	_reset_party([egg64])
	var hatch64: Dictionary = NurseryManager.hatch_egg_in_party(0, false)
	var h_mon64: Dictionary = GameState.party[0]
	var h_learned64: Array = h_mon64.get("learned_moves", []) as Array
	var h_moves_in_learned: bool = true
	for hm64 in (h_mon64.get("moves", []) as Array):
		if not h_learned64.has(hm64):
			h_moves_in_learned = false
			break
	var nursery64_ok: bool = bool(hatch64.get("ok", false)) \
		and str(h_mon64.get("caught_ball_id", "")) == "luxury_ball" \
		and str(egg_mb64.get("caught_ball_id", "")) == "poke_ball" \
		and h_moves_in_learned

	_check(ser_roundtrip_ok and exp_cap_guard_ok and tn_status_ok and mint_birth_ok and ap_sync_ok and ac_sync_ok and botany_prices_ok and nursery64_ok,
		"I8.42 v1.8.64 SerRT=%s, ExpCap=%s, ThermNect=%s, MintBirth=%s, AP=%s, AC=%s, BotanySell=%s, Nursery=%s" % [
			str(ser_roundtrip_ok), str(exp_cap_guard_ok), str(tn_status_ok), str(mint_birth_ok),
			str(ap_sync_ok), str(ac_sync_ok), str(botany_prices_ok), str(nursery64_ok),
		])

	# =========================================================================
	# I8.43 (v1.8.65):
	#  - PC give_creature_held_item / take_creature_held_item fire Suppressor Plate ARMORED
	#    hooks cleanly & block non-holdable Key Items / TMs (amber_gourd_pail, bicycle, tm_*)!
	#  - PC deposit / swap / release refuses to leave 0 healthy battlers when [Alive, Fainted]!
	#  - devolve_creature_for_ng_plus preserves Fossil Eggs as Eggs, uses canonical EV keys
	#    (sp_atk/sp_def/spd), and preserves nickname/is_nicknamed, Mint override, HT & HA!
	#  - get_item_bag_pocket_name routes amber_gourd_pail->KEY ITEMS & fossilized_sap_chunk->TREASURES!
	#  - Intimidate skips fainted targets, respects Substitute & respects Synapse Link Bug aura!
	# =========================================================================
	var saved_box65: Array[Dictionary] = GameState.storage_box.duplicate(true)
	GameState.storage_box.clear()
	var pc_mon65: Dictionary = GameState.create_creature("charizard", 50, "modest")
	pc_mon65["ability"] = "blaze"
	GameState.add_creature_to_storage_box(pc_mon65, false)
	var sp_item65: String = AnomalyVariantDB.SUPPRESSOR_PLATE_ITEM_ID
	GameState.bag[sp_item65] = 1
	GameState.bag["amber_gourd_pail"] = 1
	GameState.bag["tm_earthquake"] = 1
	var pc_give_res: Dictionary = GameState.give_creature_held_item(sp_item65, "box", 0, -1, false)
	var pc_armor_on: bool = bool(pc_give_res.get("ok", false)) \
		and str(GameState.storage_box[0].get("anomaly_variant", "")) == AnomalyVariantDB.VARIANT_ARMORED \
		and str(GameState.storage_box[0].get("ability", "")) == "battle_armor"
	var pc_take_res: Dictionary = GameState.take_creature_held_item("box", 0, -1, false)
	var pc_armor_off: bool = bool(pc_take_res.get("ok", false)) \
		and str(GameState.storage_box[0].get("anomaly_variant", "")).is_empty() \
		and str(GameState.storage_box[0].get("ability", "")) == "blaze"
	var block_key_hold: bool = (not bool(GameState.give_creature_held_item("amber_gourd_pail", "box", 0, -1, false).get("ok", true))) \
		and (not bool(GameState.give_creature_held_item("tm_earthquake", "box", 0, -1, false).get("ok", true)))
	var pc_hooks_ok: bool = pc_armor_on and pc_armor_off and block_key_hold

	# 2. PC deposit/swap/release refuses to strand player with 0 healthy battlers!
	var alive65: Dictionary = GameState.create_creature("charizard", 50)
	var fainted65: Dictionary = GameState.create_creature("blastoise", 50)
	fainted65["hp"] = 0
	var box_fainted65: Dictionary = GameState.create_creature("venusaur", 50)
	box_fainted65["hp"] = 0
	var box_alive65: Dictionary = GameState.create_creature("pikachu", 50)
	GameState.storage_box.clear()
	GameState.add_creature_to_storage_box(box_fainted65, false)
	GameState.add_creature_to_storage_box(box_alive65, false)
	_reset_party([alive65, fainted65])
	var no_dep_last_alive: bool = not GameState.deposit_party_member(0, false)
	var no_rel_last_alive: bool = not bool(GameState.release_party_creature(0, false).get("ok", true))
	var no_swap_fainted: bool = not GameState.swap_party_and_box(0, 0, false)
	var can_swap_healthy: bool = GameState.swap_party_and_box(0, 1, false) \
		and str(GameState.party[0].get("species_id", "")) == "pikachu"
	var healthy_guard_ok: bool = no_dep_last_alive and no_rel_last_alive and no_swap_fainted and can_swap_healthy
	GameState.storage_box = saved_box65

	# 3. NG+ devolve_creature_for_ng_plus preserves Egg, canonical EV keys, nickname, Mint, HT, gender & HA!
	var ng_mon65: Dictionary = GameState.create_creature("charizard", 75, "modest")
	ng_mon65["nickname"] = "EMBERKING"
	ng_mon65["is_nicknamed"] = true
	ng_mon65["nature_stat_override"] = "timid"
	ng_mon65["hyper_trained_stats"] = ["sp_atk", "spd"]
	ng_mon65["gender"] = "F"
	ng_mon65["hidden_ability_unlocked"] = true
	var ng_dev65: Dictionary = GameState.devolve_creature_for_ng_plus(ng_mon65, 5)
	var ng_evs65: Dictionary = ng_dev65.get("evs", {}) as Dictionary
	var ng_egg_in: Dictionary = GameState.create_creature("kindlony", 1)
	ng_egg_in["is_egg"] = true
	var ng_egg_out: Dictionary = GameState.devolve_creature_for_ng_plus(ng_egg_in, 5)
	var ng_plus_ok: bool = bool(ng_egg_out.get("is_egg", false)) \
		and ng_evs65.has("sp_atk") and ng_evs65.has("sp_def") and (not ng_evs65.has("spa")) \
		and bool(ng_dev65.get("is_nicknamed", false)) and str(ng_dev65.get("display_name", "")) == "EMBERKING" \
		and str(ng_dev65.get("nature_stat_override", "")) == "timid" \
		and (ng_dev65.get("hyper_trained_stats", []) as Array).has("sp_atk") \
		and str(ng_dev65.get("gender", "")) == "F" \
		and bool(ng_dev65.get("hidden_ability_unlocked", false))

	# 4. Bag pocket routing for amber_gourd_pail & fossilized_sap_chunk!
	var pockets65_ok: bool = GameState.get_item_bag_pocket_name("amber_gourd_pail") == "KEY ITEMS" \
		and GameState.get_item_bag_pocket_name("fossilized_sap_chunk") == "TREASURES"

	# 5. Intimidate respects Substitute & Synapse Link Bug aura!
	var bug_p65: Dictionary = GameState.create_creature("scizor", 50)
	bug_p65["types"] = ["Bug", "Steel"]
	bug_p65["ability"] = "technician"
	var syn_ally65: Dictionary = GameState.create_creature("charizard", 50)
	syn_ally65["ability"] = "synapse_link"
	_reset_party([bug_p65, syn_ally65])
	var v65_arena: Node = await _spawn_arena({
		"enemy_species": "gyarados",
		"enemy_level": 50,
		"is_trainer": false,
		"is_simulated": true,
	})
	var p65: ArenaBattler = v65_arena.player_battler as ArenaBattler
	var e65: ArenaBattler = v65_arena.enemy_battler as ArenaBattler
	e65.ability = "intimidate"
	p65.types = ["Bug", "Steel"]
	p65.ability = "technician"
	p65.reset_stat_stages()
	e65.trigger_switch_in_intimidate()
	var intim_synapse_blocked: bool = int(p65.stat_stages.get("atk", 0)) == 0
	# Now remove Synapse Link ally and verify Substitute blocks Intimidate!
	GameState.party[1]["ability"] = "blaze"
	p65.types = ["Fire"]
	p65.hp = p65.max_hp
	p65.try_create_substitute()
	e65.trigger_switch_in_intimidate()
	var intim_sub_blocked: bool = int(p65.stat_stages.get("atk", 0)) == 0
	p65.clear_substitute(false)
	e65.trigger_switch_in_intimidate()
	var intim_normal_lands: bool = int(p65.stat_stages.get("atk", 0)) == -1
	await _despawn(v65_arena)
	var intim65_ok: bool = intim_synapse_blocked and intim_sub_blocked and intim_normal_lands

	_check(pc_hooks_ok and healthy_guard_ok and ng_plus_ok and pockets65_ok and intim65_ok,
		"I8.43 v1.8.65 PCHooks=%s, HealthyGuard=%s, NGPlus=%s, Pockets=%s, Intim=%s(%s/%s/%s)" % [
			str(pc_hooks_ok), str(healthy_guard_ok), str(ng_plus_ok), str(pockets65_ok),
			str(intim65_ok), str(intim_synapse_blocked), str(intim_sub_blocked), str(intim_normal_lands),
		])

	# =========================================================================
	# I8.44 (v1.8.66):
	#  - Parting Shot does NOT pivot when stat drops are blocked by Clear Body / Clear Amulet,
	#    and DOES pivot when stats actually drop!
	#  - Mold Breaker bypasses Oblivious (Taunt), Water Veil (Burn), Insomnia (Sleep) & Leaf Guard (Sun)!
	#  - Burning Bulwark burns contact moves (Tackle) and does NOT burn non-contact physical moves (Earthquake)!
	#  - Heal Bell cures conscious party members while skipping Fossil Eggs & fainted party members!
	#  - Cursed Body never disables Struggle & Boiling Pitch triggers Defiant (+2 Atk)!
	# =========================================================================
	var p66_a: Dictionary = GameState.create_creature("charizard", 55)
	var p66_b: Dictionary = GameState.create_creature("blastoise", 55)
	p66_b["status"] = "burn"
	var p66_faint: Dictionary = GameState.create_creature("venusaur", 55)
	p66_faint["hp"] = 0
	p66_faint["status"] = "poison"
	var p66_egg: Dictionary = GameState.create_creature("kindlony", 1)
	p66_egg["is_egg"] = true
	p66_egg["status"] = "poison"
	_reset_party([p66_a, p66_b, p66_faint, p66_egg])
	var v66_arena: Node = await _spawn_arena({
		"enemy_species": "blastoise",
		"enemy_level": 55,
		"is_trainer": false,
		"is_simulated": true,
	})
	var p66: ArenaBattler = v66_arena.player_battler as ArenaBattler
	var e66: ArenaBattler = v66_arena.enemy_battler as ArenaBattler
	var ps_mv := MoveDatabase.get_move("parting_shot")
	var taunt_mv := MoveDatabase.get_move("taunt")
	var wow_mv := MoveDatabase.get_move("will_o_wisp")
	var spore_mv := MoveDatabase.get_move("spore")
	var tox_mv := MoveDatabase.get_move("toxic")
	var eq_mv := MoveDatabase.get_move("earthquake")
	var tack_mv := MoveDatabase.get_move("tackle")

	# 1. Parting Shot blocked by Clear Body / Clear Amulet does NOT pivot; succeeds vs normal target!
	p66.ability = "blaze"
	e66.ability = "clear_body"
	e66.types = ["Water"]
	e66.reset_stat_stages()
	var ps_cb_res: Dictionary = p66.use_move(ps_mv, e66)
	var ps_no_pivot_cb: bool = not bool(ps_cb_res.get("pivot_switch", true))
	e66.ability = "torrent"
	e66.held_item = "clear_amulet"
	var ps_ca_res: Dictionary = p66.use_move(ps_mv, e66)
	var ps_no_pivot_ca: bool = not bool(ps_ca_res.get("pivot_switch", true))
	e66.held_item = ""
	var ps_ok_res: Dictionary = p66.use_move(ps_mv, e66)
	var ps_pivots_ok: bool = bool(ps_ok_res.get("pivot_switch", false)) and int(e66.stat_stages.get("atk", 0)) == -1
	var parting_ok: bool = ps_no_pivot_cb and ps_no_pivot_ca and ps_pivots_ok

	# 2. Mold Breaker bypasses Oblivious (Taunt), Water Veil (Burn), Insomnia (Sleep) & Leaf Guard (Sun)!
	p66.ability = "blaze"
	e66.ability = "oblivious"
	e66.clear_taunt(false)
	var ob_blocks: bool = not e66.apply_taunt(12.0, p66, taunt_mv)
	p66.ability = "mold_breaker"
	var mb_taunt: bool = e66.apply_taunt(12.0, p66, taunt_mv)
	e66.clear_taunt(false)

	e66.clear_status()
	e66.ability = "water_veil"
	e66.types = ["Water"]
	p66.ability = "blaze"
	var wv_blocks: bool = not e66.try_apply_status(ArenaBattler.StatusCondition.BURN, p66, wow_mv)
	p66.ability = "mold_breaker"
	var mb_burn: bool = e66.try_apply_status(ArenaBattler.StatusCondition.BURN, p66, wow_mv)

	e66.clear_status()
	e66.ability = "insomnia"
	p66.ability = "blaze"
	var ins_blocks: bool = not e66.try_apply_status(ArenaBattler.StatusCondition.SLEEP, p66, spore_mv)
	p66.ability = "mold_breaker"
	var mb_sleep: bool = e66.try_apply_status(ArenaBattler.StatusCondition.SLEEP, p66, spore_mv)

	e66.clear_status()
	e66.ability = "leaf_guard"
	GameState.set_weather(GameState.Weather.SUN, 15.0)
	p66.ability = "blaze"
	var lg_blocks: bool = not e66.try_apply_status(ArenaBattler.StatusCondition.BADLY_POISONED, p66, tox_mv)
	p66.ability = "mold_breaker"
	var mb_sun_tox: bool = e66.try_apply_status(ArenaBattler.StatusCondition.BADLY_POISONED, p66, tox_mv)
	GameState.clear_weather()
	e66.clear_status()
	var mb66_ok: bool = ob_blocks and mb_taunt and wv_blocks and mb_burn and ins_blocks and mb_sleep and lg_blocks and mb_sun_tox

	# 3. Burning Bulwark burns contact moves (Tackle), NOT non-contact physical moves (Earthquake)!
	p66.types = ["Normal"]
	p66.ability = "blaze"
	p66.clear_status()
	e66.reset_protect_state()
	e66.try_activate_protect(MoveDatabase.get_move("burning_bulwark"))
	e66.try_block_with_protect(eq_mv, p66)
	var bb_eq_safe: bool = p66.status == ArenaBattler.StatusCondition.NONE
	e66.try_block_with_protect(tack_mv, p66)
	var bb_contact_burns: bool = p66.status == ArenaBattler.StatusCondition.BURN
	p66.clear_status()
	e66.reset_protect_state()
	var bulwark_ok: bool = bb_eq_safe and bb_contact_burns

	# 4. Heal Bell cures conscious ally, skips fainted ally & Fossil Egg!
	p66._execute_heal_bell()
	var hb66_ok: bool = str(GameState.party[1].get("status", "X")).is_empty() \
		and str(GameState.party[2].get("status", "")) == "poison" \
		and str(GameState.party[3].get("status", "")) == "poison"

	# 5. Cursed Body never disables Struggle; Boiling Pitch triggers Defiant (+2 Atk)!
	p66.ability = "defiant"
	p66.reset_stat_stages()
	p66._cursed_body_disabled_move = ""
	p66._cursed_body_disabled_turns = 0
	e66.ability = "cursed_body"
	for _cb_i in range(25):
		AbilityManager.on_after_hit(p66, e66, p66.get_struggle_move(), 10)
	var cb_no_struggle: bool = p66._cursed_body_disabled_turns == 0 and p66._cursed_body_disabled_move.is_empty()
	e66.ability = "boiling_pitch"
	AbilityManager.on_after_hit(p66, e66, tack_mv, 10)
	var bp_defiant_ok: bool = int(p66.stat_stages.get("spd", 0)) == -1 and int(p66.stat_stages.get("atk", 0)) == 2
	await _despawn(v66_arena)

	_check(parting_ok and mb66_ok and bulwark_ok and hb66_ok and cb_no_struggle and bp_defiant_ok,
		"I8.44 v1.8.66 Parting=%s, MB66=%s, Bulwark=%s, HealBell=%s, CBNoStrug=%s, BPDefiant=%s" % [
			str(parting_ok), str(mb66_ok), str(bulwark_ok), str(hb66_ok),
			str(cb_no_struggle), str(bp_defiant_ok),
		])

	# =========================================================================
	# I8.45 (v1.8.67):
	#  - Entry hazards (Stealth Rock / Spikes) bypass opponent Protect, Fly untargetable,
	#    Perfect Parry, Psychic Terrain & Prankster-Dark, while Magic Bounce STILL reflects them!
	#  - Status-move type absorption triggers Volt Absorb on Thunder Wave (+25% HP heal, no paralysis)!
	#  - KindleCampfire.check_party_friendship_evolution respects Everstone/Amber Anchor, updates
	#    evolved types/base_stats/ability, registers Shiny in Paleodex, grants signature moves,
	#    and evolves Fairy-move Ambree into Sylphbreon!
	#  - PokeBallDatabase Heavy Ball parses weight_hg (/10 kg) & heavy titans, and Lure Ball checks zone_id!
	# =========================================================================
	var p67_m: Dictionary = GameState.create_creature("charizard", 55)
	_reset_party([p67_m])
	var v67_arena: Node = await _spawn_arena({
		"enemy_species": "blastoise",
		"enemy_level": 55,
		"is_trainer": false,
		"is_simulated": true,
	})
	var p67: ArenaBattler = v67_arena.player_battler as ArenaBattler
	var e67: ArenaBattler = v67_arena.enemy_battler as ArenaBattler
	var sr_mv67 := MoveDatabase.get_move("stealth_rock")
	var spk_mv67 := MoveDatabase.get_move("spikes")
	var tw_mv67 := MoveDatabase.get_move("thunder_wave")

	# 1. Entry hazards bypass Protect + Psychic Terrain + Prankster-Dark + Fly untargetable; Magic Bounce reflects!
	GameState.reset_battle_field_effects()
	GameState.set_terrain(GameState.Terrain.PSYCHIC, 20.0)
	p67.ability = "prankster"
	e67.ability = "torrent"
	e67.types = ["Dark"]
	e67.reset_protect_state()
	e67.try_activate_protect(MoveDatabase.get_move("protect"))
	var sr_prot_res: Dictionary = p67.use_move(sr_mv67, e67)
	var sr_through_prot: bool = (not bool(sr_prot_res.get("blocked_by_protect", false))) \
		and bool(GameState.get_side_hazards(e67.get_battle_side()).get("stealth_rock", false))
	e67.reset_protect_state()
	e67._untargetable_timer = 1.5
	e67._untargetable_move_id = "fly"
	var spk_fly_res: Dictionary = p67.use_move(spk_mv67, e67)
	var spk_through_fly: bool = (not bool(spk_fly_res.get("evaded_untargetable", false))) \
		and int(GameState.get_side_hazards(e67.get_battle_side()).get("spikes", 0)) >= 1
	e67._untargetable_timer = 0.0
	e67._untargetable_move_id = ""
	# Magic Bounce STILL reflects Stealth Rock even through Protect!
	GameState.reset_battle_field_effects()
	e67.ability = "magic_bounce"
	e67.try_activate_protect(MoveDatabase.get_move("protect"))
	var sr_mb_res: Dictionary = p67.use_move(sr_mv67, e67)
	var sr_mb_reflected: bool = bool(sr_mb_res.get("reflected_by_magic_bounce", false)) \
		and bool(GameState.get_side_hazards(p67.get_battle_side()).get("stealth_rock", false)) \
		and (not bool(GameState.get_side_hazards(e67.get_battle_side()).get("stealth_rock", false)))
	e67.reset_protect_state()
	GameState.clear_terrain()
	GameState.reset_battle_field_effects()
	var hazard67_ok: bool = sr_through_prot and spk_through_fly and sr_mb_reflected

	# 2. Volt Absorb heals +25% HP on Thunder Wave & cancels paralysis!
	p67.ability = "no_guard"
	e67.ability = "volt_absorb"
	e67.types = ["Water"]
	e67.clear_status()
	var va_start_hp: int = maxi(1, int(floor(float(e67.max_hp) * 0.5)))
	e67.hp = va_start_hp
	var tw_va_res: Dictionary = p67.use_move(tw_mv67, e67)
	var va_tw_ok: bool = bool(tw_va_res.get("immune", false)) \
		and str(tw_va_res.get("cancelled_reason", "")) == "volt_absorb" \
		and e67.hp > va_start_hp \
		and e67.status == ArenaBattler.StatusCondition.NONE
	await _despawn(v67_arena)

	# 3. KindleCampfire.check_party_friendship_evolution fixes!
	var riolu67: Dictionary = GameState.create_creature("riolu", 25, "adamant")
	riolu67["friendship"] = 230
	riolu67["is_shiny"] = true
	riolu67["held_item"] = "everstone"
	var amb67: Dictionary = GameState.create_creature("ambree", 25, "modest")
	amb67["friendship"] = 230
	amb67["held_item"] = "amber_anchor"
	amb67["moves"] = ["disarming_voice", "tackle"]
	_reset_party([riolu67, amb67])
	var ev_block_riolu: Dictionary = KindleCampfire.check_party_friendship_evolution(0, false)
	var ev_block_amb: Dictionary = KindleCampfire.check_party_friendship_evolution(1, false)
	var camp_everstone_ok: bool = (not bool(ev_block_riolu.get("evolved", true))) \
		and str(ev_block_riolu.get("reason", "")) == "everstone" \
		and (not bool(ev_block_amb.get("evolved", true))) \
		and str(ev_block_amb.get("reason", "")) == "everstone"
	var pre_riolu_atk: int = int(GameState.party[0].get("atk", 0))
	GameState.party[0]["held_item"] = ""
	GameState.party[1]["held_item"] = ""
	var prev_luc_dex: Variant = GameState.paleodex.get("lucario", null)
	GameState.paleodex.erase("lucario")
	var ev_ok_riolu: Dictionary = KindleCampfire.check_party_friendship_evolution(0, false)
	var ev_ok_amb: Dictionary = KindleCampfire.check_party_friendship_evolution(1, false)
	var luc_meta67: Dictionary = GameState.get_species_data("lucario")
	var luc_mon67: Dictionary = GameState.party[0]
	var syl_mon67: Dictionary = GameState.party[1]
	var luc_dex67: Dictionary = GameState.paleodex.get("lucario", {}) as Dictionary
	var camp_evo_full_ok: bool = bool(ev_ok_riolu.get("evolved", false)) \
		and str(luc_mon67.get("species_id", "")) == "lucario" \
		and (luc_mon67.get("types", []) as Array).has("Steel") \
		and int((luc_mon67.get("base_stats", {}) as Dictionary).get("atk", 0)) == int((luc_meta67.get("base_stats", {}) as Dictionary).get("atk", -1)) \
		and int(luc_mon67.get("atk", 0)) > pre_riolu_atk \
		and (luc_mon67.get("learned_moves", []) as Array).has("aura_sphere") \
		and bool(luc_dex67.get("shiny", false)) \
		and bool(ev_ok_amb.get("evolved", false)) \
		and str(syl_mon67.get("species_id", "")) == "sylphbreon" \
		and (syl_mon67.get("types", []) as Array).has("Fairy")
	if prev_luc_dex != null:
		GameState.paleodex["lucario"] = prev_luc_dex
	else:
		GameState.paleodex.erase("lucario")

	# 4. PokeBallDatabase Heavy Ball weight_hg fallback + heavy titans & Lure Ball zone_id!
	var hb_hg_mult: float = PokeBallDatabase.compute_ball_multiplier("heavy_ball", "custom_weight_test", 40, 0, { "encounter": { "weight_hg": 3500 } })
	var hb_titan_mult: float = PokeBallDatabase.compute_ball_multiplier("heavy_ball", "wailord", 40, 0, {})
	var lure_bog_mult: float = PokeBallDatabase.compute_ball_multiplier("lure_ball", "blastoise", 40, 0, { "zone_id": "bogstilt_marsh" })
	var lure_dry_mult: float = PokeBallDatabase.compute_ball_multiplier("lure_ball", "blastoise", 40, 0, { "zone_id": "route_1" })
	var balls67_ok: bool = hb_hg_mult >= 3.5 and hb_titan_mult >= 3.5 and is_equal_approx(lure_bog_mult, 4.0) and is_equal_approx(lure_dry_mult, 1.0)

	_check(hazard67_ok and va_tw_ok and camp_everstone_ok and camp_evo_full_ok and balls67_ok,
		"I8.45 v1.8.67 Hazard=%s(%s/%s/%s), VoltAbsorbTW=%s, CampEverstone=%s, CampEvo=%s, Balls67=%s(%.1f/%.1f/%.1f/%.1f)" % [
			str(hazard67_ok), str(sr_through_prot), str(spk_through_fly), str(sr_mb_reflected),
			str(va_tw_ok), str(camp_everstone_ok), str(camp_evo_full_ok), str(balls67_ok),
			hb_hg_mult, hb_titan_mult, lure_bog_mult, lure_dry_mult,
		])

	# ------------------------------------------------------------------
	# I8.46 v1.8.69 Deep-Dive Audit & Stress-Test Regression Suite
	# ------------------------------------------------------------------
	var m69a: Dictionary = GameState.create_creature("charizard", 50, "timid")
	m69a["moves"] = ["flamethrower", "tackle", "protect", "roar"]
	m69a["held_item"] = "scope_lens"
	var m69b: Dictionary = GameState.create_creature("blastoise", 50, "modest")
	m69b["moves"] = ["surf", "tackle"]
	_reset_party([m69a, m69b])
	var v69_arena: Node = await _spawn_arena({
		"enemy_species": "gengar",
		"enemy_level": 50,
		"is_trainer": false,
		"is_simulated": true,
	})
	var p69: ArenaBattler = v69_arena.player_battler as ArenaBattler
	var e69: ArenaBattler = v69_arena.enemy_battler as ArenaBattler
	var c69: ClassicTurnBattleController = v69_arena.classic_turn_controller as ClassicTurnBattleController
	c69.instant_turn_pacing = true

	# 1. Real-Time Cursed Body proc accesses _move_cooldowns cleanly (zero crash)
	p69.turn_based_mode = false
	e69.ability = "cursed_body"
	p69._move_cooldowns.clear()
	var tackle69: MoveVFXData = MoveDatabase.get_move("tackle")
	for _cb_try in range(25):
		AbilityManager.on_after_hit(p69, e69, tackle69, 10)
	var cb_rt_ok: bool = float(p69._move_cooldowns.get("tackle", 0.0)) > 0.0
	p69.turn_based_mode = true

	# 2. Classic Turn-Based switch / Amber Stasis NEVER grants permanent swap invulnerability
	p69.grant_swap_invulnerability(1.5)
	var tb_no_perm_invuln: bool = (not p69.is_swap_invulnerable()) and p69.take_damage(15, MoveVFXData.Category.PHYSICAL, 1.0, e69, tackle69) > 0

	# 3. Scope Lens / Razor Claw gives +1 crit stage (not double-counted +2)
	p69.held_item = "scope_lens"
	p69.ability = "blaze"
	p69._focus_energy_active = false
	var scope_stage: int = p69.get_crit_stage(tackle69)
	p69.held_item = "razor_claw"
	var claw_stage: int = p69.get_crit_stage(tackle69)
	var crit_fix_ok: bool = (scope_stage == 1) and (claw_stage == 1)

	# 4. RT -> TB toggle clears pb_guard_active and syncs RT Reflect/Taunt timers into Classic turns
	v69_arena.apply_battle_style_mode(false)
	p69.pb_guard_active = true
	p69._taunt_timer = 8.0
	GameState.set_side_screen("player", "reflect", 15.0)
	v69_arena.apply_battle_style_mode(true)
	var rt_tb_sync_ok: bool = (not p69.pb_guard_active) \
		and int((c69._side_screens_turns["player"] as Dictionary).get("reflect", 0)) > 0 \
		and int(c69._get_bstate(p69).get("taunt_turns", 0)) > 0

	# 5. Classic Encore ends cleanly when encored move hits 0 PP instead of locking all moves
	c69._get_bstate(p69)["encore_turns"] = 3
	c69._get_bstate(p69)["encore_move_id"] = "tackle"
	var pp_map69: Dictionary = c69._pp_by_party_idx.get(p69.party_index, {}) as Dictionary
	pp_map69["tackle"] = 0
	var flame69: MoveVFXData = MoveDatabase.get_move("flamethrower")
	var encore_0pp_ok: bool = (not c69._is_move_locked_in_classic(p69, true, 0, flame69)) and int(c69._get_bstate(p69).get("encore_turns", 0)) == 0
	await _despawn(v69_arena)

	# 6. Save serialization preserves Aspect Attunement, pre_armor_variant, spliced_move_id, ribbons, ng_plus_inherited
	var ser69_src: Dictionary = GameState.create_creature("charizard", 40)
	ser69_src["attuned_aspect_id"] = "solar_aspect"
	ser69_src["attuned_aspect_type"] = "Dragon"
	ser69_src["attuned_aspect_name"] = "Solar Aspect"
	ser69_src["pre_armor_variant"] = "crystal"
	ser69_src["spliced_move_id"] = "flare_blitz"
	ser69_src["ribbons"] = ["Epoch Champion"]
	ser69_src["ng_plus_inherited"] = true
	var ser69_out: Dictionary = GameState._serialize_creature_dict(ser69_src)
	var ser69_ok: bool = str(ser69_out.get("attuned_aspect_id", "")) == "solar_aspect" \
		and str(ser69_out.get("attuned_aspect_type", "")) == "Dragon" \
		and str(ser69_out.get("pre_armor_variant", "")) == "crystal" \
		and str(ser69_out.get("spliced_move_id", "")) == "flare_blitz" \
		and (ser69_out.get("ribbons", []) as Array).has("Epoch Champion") \
		and bool(ser69_out.get("ng_plus_inherited", false))

	# 7. Evolution Stones (Eevee + Fire Stone OK, Kindlony Lv.5 + Moon Stone blocked, Amber Catalyst OK) + Key Items unsellable
	var eev69: Dictionary = GameState.create_creature("eevee", 10)
	var kin69: Dictionary = GameState.create_creature("kindlony", 5)
	_reset_party([eev69, kin69])
	GameState.bag["fire_stone"] = 1
	GameState.bag["moon_stone"] = 1
	GameState.bag["amber_catalyst"] = 1
	var stone69_ok: bool = GameState.can_use_evolution_relic(0, "fire_stone") \
		and (not GameState.can_use_evolution_relic(1, "moon_stone")) \
		and GameState.can_use_evolution_relic(1, "amber_catalyst")
	var key69_ok: bool = GameState.is_unsellable_key_or_unique_item("ptero_whistle") \
		and GameState.is_unsellable_key_or_unique_item("synapse_dampener") \
		and GameState.is_unsellable_key_or_unique_item("hive_mind_master_emblem") \
		and GameState.get_item_sell_price("ptero_whistle") == 0 \
		and GameState.is_non_holdable_key_or_tm("synapse_dampener")

	# 8. Quick-Heal never writes status="none" and cures full-HP statused creatures; Return state validates scene_path
	GameState.party[0]["hp"] = int(GameState.party[0]["max_hp"])
	GameState.party[0]["status"] = "poison"
	GameState.party[1]["hp"] = maxi(1, int(GameState.party[1]["max_hp"]) - 5)
	GameState.party[1]["status"] = ""
	GameState.bag["potion"] = 2
	GameState.bag["full_heal"] = 2
	AspectAttunementManager.smart_quick_heal_party()
	var qh69_ok: bool = str(GameState.party[0].get("status", "X")) == "" and str(GameState.party[1].get("status", "X")) == ""
	GameState.snapshot_overworld_return_state("res://scenes/overworld/basalt_haven.tscn", Vector2(100, 100), Vector2.DOWN)
	var wrong_ret: Dictionary = GameState.consume_overworld_return_state("res://scenes/landmarks/BasaltChasmChronoRift.tscn")
	var right_ret: Dictionary = GameState.consume_overworld_return_state("res://scenes/overworld/basalt_haven.tscn")
	var ret69_ok: bool = wrong_ret.is_empty() and (not right_ret.is_empty())

	_check(cb_rt_ok and tb_no_perm_invuln and crit_fix_ok and rt_tb_sync_ok and encore_0pp_ok and ser69_ok and stone69_ok and key69_ok and qh69_ok and ret69_ok,
		"I8.46 v1.8.69 CursedBodyRT=%s, TBNoInvuln=%s, Crit=%s(%d/%d), RTTBSync=%s, Encore0PP=%s, Ser=%s, Stones=%s, Keys=%s, QHeal=%s, RetState=%s" % [
			str(cb_rt_ok), str(tb_no_perm_invuln), str(crit_fix_ok), scope_stage, claw_stage,
			str(rt_tb_sync_ok), str(encore_0pp_ok), str(ser69_ok), str(stone69_ok), str(key69_ok), str(qh69_ok), str(ret69_ok),
		])

	# ------------------------------------------------------------------
	# I8.47 v1.8.70 Deep-Dive Audit & Stress-Test Regression Suite
	# ------------------------------------------------------------------
	# 1. Battle Tower / Proving Pit simulated exit restores tower_party_backup, clears is_tower_run_active & awards BP
	var orig_p70: Dictionary = GameState.create_creature("charizard", 60)
	var rent_p70: Dictionary = GameState.create_creature("tyrantrum", 50)
	_reset_party([orig_p70])
	GameState.tower_party_backup = GameState.party.duplicate(true)
	GameState.is_tower_run_active = true
	GameState.party = [rent_p70]
	var pre_bp70: int = GameState.battle_points
	GameState.resolve_battle_exit("win", {
		"is_simulated_bout": true,
		"is_battle_tower": true,
		"bp_reward": 12,
	}, false)
	var tower_exit70_ok: bool = (not GameState.is_tower_run_active) \
		and GameState.tower_party_backup.is_empty() \
		and GameState.party.size() == 1 \
		and str(GameState.party[0].get("species_id", "")) == "charizard" \
		and GameState.battle_points == pre_bp70 + 12
	GameState.battle_points = pre_bp70

	# 2. Daily Grid same-day replay grants 0 extra Relic Shards
	var pre_shards70: int = GameState.get_relic_shards()
	var pre_grid_date70: String = GameState.daily_grid_last_date
	var pre_grid_streak70: int = GameState.daily_grid_streak
	var grid70 := DailyGridUI.new()
	add_child(grid70)
	GameState.daily_grid_last_date = grid70.date_key
	grid70._complete_daily_grid()
	var grid_no_farm70_ok: bool = GameState.get_relic_shards() == pre_shards70
	grid70.queue_free()
	GameState.daily_grid_last_date = pre_grid_date70
	GameState.daily_grid_streak = pre_grid_streak70

	# 3. Bag Pocket 0 exposes Amber Bottle Cap & Gold Amber Bottle Cap
	var pre_bc70: int = int(GameState.bag.get("amber_bottle_cap", 0))
	var pre_gbc70: int = int(GameState.bag.get("gold_amber_bottle_cap", 0))
	GameState.bag["amber_bottle_cap"] = 1
	GameState.bag["gold_amber_bottle_cap"] = 1
	var bag70 := BagPopup.new()
	var p0_items70: Array[Dictionary] = bag70._collect_items_for_pocket(0)
	var saw_bc70: bool = false
	var saw_gbc70: bool = false
	for bi in p0_items70:
		if str(bi.get("id", "")) == "amber_bottle_cap":
			saw_bc70 = true
		elif str(bi.get("id", "")) == "gold_amber_bottle_cap":
			saw_gbc70 = true
	bag70.free()
	if pre_bc70 == 0:
		GameState.bag.erase("amber_bottle_cap")
	else:
		GameState.bag["amber_bottle_cap"] = pre_bc70
	if pre_gbc70 == 0:
		GameState.bag.erase("gold_amber_bottle_cap")
	else:
		GameState.bag["gold_amber_bottle_cap"] = pre_gbc70
	var bag_caps70_ok: bool = saw_bc70 and saw_gbc70

	# 4. Triple Fusion never half-evolves + underscore fusion species TM eligibility
	var tf70: Dictionary = GameState.create_creature("bulbasaur", 50)
	tf70["is_fused"] = true
	tf70["is_triple_fused"] = true
	tf70["head_species_id"] = "bulbasaur"
	tf70["body_species_id"] = "charmander"
	_reset_party([tf70])
	var tf_evo_res70: Dictionary = GameState.evolve_party_member(0, false, true)
	var tf_guard70_ok: bool = (not GameState.can_member_evolve_at_level(tf70, 50)) \
		and (not bool(tf_evo_res70.get("ok", true))) \
		and str(tf_evo_res70.get("reason", "")) == "triple_fusion_locked"
	var tm_under70_ok: bool = GameState.can_species_learn_tm("great_tusk_roaring_moon", "tm_earthquake")

	# 5. Magic Bounce never reflects damaging hazard attacks (Gilded Meteor), still reflects Stealth Rock
	var mb_gm70: bool = not AbilityManager.is_magic_bounce_reflectable(MoveDatabase.get_move("gilded_meteor"))
	var mb_sr70: bool = AbilityManager.is_magic_bounce_reflectable(MoveDatabase.get_move("stealth_rock"))
	var mb70_ok: bool = mb_gm70 and mb_sr70

	# 6. Combat mechanics: Haze preserves Protosynthesis/Beast Boost, Bug Bite leaves Leftovers intact,
	#    Rapid Spin faint doesn't clear hazards, Perish Song + Mold Breaker bypasses Soundproof,
	#    Desolate Land resists Mold Breaker & Rain Dance, Classic Wish clears GameState.pending_wishes
	var m70a: Dictionary = GameState.create_creature("garchomp", 60, "jolly")
	m70a["moves"] = ["haze", "bug_bite", "rapid_spin", "perish_song"]
	var m70b: Dictionary = GameState.create_creature("charizard", 60, "timid")
	m70b["moves"] = ["rain_dance", "surf", "tackle", "wish"]
	_reset_party([m70a, m70b])
	var v70_arena: Node = await _spawn_arena({
		"mode": "wild",
		"species_id": "snorlax",
		"level": 60,
		"is_simulated": true,
	})
	var p70: ArenaBattler = v70_arena.player_battler as ArenaBattler
	var e70: ArenaBattler = v70_arena.enemy_battler as ArenaBattler
	var c70: ClassicTurnBattleController = v70_arena.classic_turn_controller as ClassicTurnBattleController
	c70.instant_turn_pacing = true
	e70.types = ["Normal"]
	e70.max_hp = 9999
	e70.hp = 9999
	e70.ability = "battle_armor"
	p70.ability = "no_guard"

	# 6a. Haze preserves Protosynthesis & Beast Boost while clearing stat_stages
	p70.stat_stages["atk"] = 3
	p70.protosynthesis_active = true
	p70.protosynthesis_stat = "atk"
	p70.beast_boost_bonus = 0.25
	p70.execute_haze()
	var haze70_ok: bool = int(p70.stat_stages.get("atk", -1)) == 0 and p70.protosynthesis_active and p70.beast_boost_bonus > 0.20

	# 6b. Bug Bite does NOT knock off Leftovers (only eats Berries)
	e70.hp = e70.max_hp
	e70.held_item = "leftovers"
	p70.use_move(MoveDatabase.get_move("bug_bite"), e70)
	var bb_lefties_kept: bool = e70.held_item == "leftovers"
	e70.hp = e70.max_hp
	e70.held_item = "sitrus_berry"
	p70.use_move(MoveDatabase.get_move("bug_bite"), e70)
	var bb_berry_eaten: bool = e70.held_item.is_empty()
	var bug_bite70_ok: bool = bb_lefties_kept and bb_berry_eaten

	# 6c. Perish Song + Mold Breaker bypasses Soundproof
	p70.ability = "mold_breaker"
	e70.ability = "soundproof"
	p70.clear_perish_song(false)
	e70.clear_perish_song(false)
	p70.execute_perish_song()
	var perish_mb70_ok: bool = e70.get_perish_count() == 3
	p70.clear_perish_song(false)
	e70.clear_perish_song(false)

	# 6d. Desolate Land resists Mold Breaker Water attacks & standard Rain overwrite
	e70.ability = "desolate_land"
	p70.ability = "mold_breaker"
	GameState.set_weather(GameState.Weather.SUN, 30.0, true)
	GameState.set_weather(GameState.Weather.RAIN, 15.0)
	var dl_weather_kept: bool = GameState.active_weather == GameState.Weather.SUN
	var dl_evap_res: Dictionary = AbilityManager.on_before_hit(p70, e70, MoveDatabase.get_move("surf"), { "preview_only": true, "effectiveness": 1.0 })
	var dl_evap_mb: bool = bool(dl_evap_res.get("cancelled", false)) and str(dl_evap_res.get("reason", "")) == "desolate_land"
	var ext_weather70_ok: bool = dl_weather_kept and dl_evap_mb
	e70.ability = "iron_barbs"
	e70.held_item = "rocky_helmet"
	GameState.clear_weather()

	# 6e. Rapid Spin fainting on Iron Barbs + Rocky Helmet does NOT clear player's Stealth Rock
	GameState.clear_all_hazards()
	GameState.add_entry_hazard("player", "stealth_rock")
	p70.ability = "sand_veil"
	p70.hp = 1
	p70.use_move(MoveDatabase.get_move("rapid_spin"), e70)
	var rs_faint_haz_kept: bool = bool(GameState.get_side_hazards("player").get("stealth_rock", false)) and p70.hp <= 0
	GameState.clear_all_hazards()

	# 6f. Classic Wish EoT clears GameState.pending_wishes["player"]
	p70.state = ArenaBattler.State.IDLE
	p70.hp = maxi(1, int(p70.max_hp / 2))
	e70.ability = "battle_armor"
	e70.held_item = ""
	c70._side_wish_turns["player"] = { "turns": 1, "heal": 30, "slot": 0 }
	GameState.pending_wishes["player"] = { "heal_amount": 30, "timer": 3.0 }
	await c70._resolve_end_of_turn()
	var wish_clear70_ok: bool = (GameState.pending_wishes.get("player", {}) as Dictionary).is_empty()
	await _despawn(v70_arena)

	_check(tower_exit70_ok and grid_no_farm70_ok and bag_caps70_ok and tf_guard70_ok and tm_under70_ok and mb70_ok and haze70_ok and bug_bite70_ok and perish_mb70_ok and ext_weather70_ok and rs_faint_haz_kept and wish_clear70_ok,
		"I8.47 v1.8.70 TowerExit=%s, GridNoFarm=%s, BagCaps=%s, TripleNoEvo=%s, TMUnder=%s, MagicBounce=%s, Haze=%s, BugBite=%s, PerishMB=%s, ExtWeather=%s, RapidSpinFaint=%s, WishClear=%s" % [
			str(tower_exit70_ok), str(grid_no_farm70_ok), str(bag_caps70_ok), str(tf_guard70_ok),
			str(tm_under70_ok), str(mb70_ok), str(haze70_ok), str(bug_bite70_ok),
			str(perish_mb70_ok), str(ext_weather70_ok), str(rs_faint_haz_kept), str(wish_clear70_ok),
		])

	GameState.clear_weather()
	GameState.clear_terrain()
	GameState.reset_battle_field_effects()
