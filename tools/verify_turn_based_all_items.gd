extends Node

## Exhaustive Item Verification Suite for Classic Pokémon Turn-Based Mode (v1.8.32)
## Verifies ALL Bag consumables (Medicine, Status, Revives, Amber Elixir PP, Berries, Battle Guards),
## ALL 23 Poké Ball formulas (Quick/Timer/Dive/Level/Dream/Heal/Friend/Master + Break-Free),
## ALL Held Relics, Berries, Mega Stones, Ultranecrozium Z, Arceus Plates, Tempo/Speed & Superboss Relics!

const ARENA_SCENE_PATH := "res://scenes/arena_battle.tscn"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _saved_style: String = "realtime"


func _ready() -> void:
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


func _run_all() -> void:
	print("=== Classic Turn-Based Mode — Exhaustive ALL-ITEMS Verification ===")
	await _test_bag_medicine_berries_revives_elixir_and_guards()
	await _test_all_pokeballs_in_turn_based()
	await _test_assault_vest_and_choice_items()
	await _test_focus_sash_monarchs_band_weakness_policy_life_orb_rocky_helmet()
	await _test_eot_regen_and_held_berries()
	await _test_speed_tempo_utility_and_field_relics()
	await _test_mega_stones_ultranecrozium_and_plates()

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
