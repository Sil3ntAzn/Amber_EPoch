extends Node

var _passed: int = 0
var _failed: int = 0


func _chk(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("  [FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
		print("  [FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== VERIFY 6-POINT BATTLE BALANCE PATCH ===")
	if GameState != null:
		GameState.reset_new_game()
		GameState.set_weather(GameState.Weather.NONE, 0.0)
		GameState.clear_side_screens("player")
		GameState.clear_side_screens("enemy")

	# ------------------------------------------------------------------
	# 1. AI Per-Attack Reaction Gating (no 60Hz reroll spam!)
	# ------------------------------------------------------------------
	var eng := PBRankedArenaEngine.new()
	add_child(eng)
	var p_b := _make_battler("kindlony", 50, 200, 120, 100, 120, 100, 110, ["Fire"], true)
	var e_b := _make_battler("garchomp", 50, 220, 130, 100, 90, 90, 105, ["Dragon", "Ground"], false)
	eng.setup_match(p_b, e_b, 240.0)
	eng.set_enemy_ai_profile(BossAIProfile.create_for_tier(BossAIProfile.Tier.SUPERBOSS_APEX, "superboss_cynthia"))
	var e_f := eng.get_targeted_enemy_fighter()
	var p_f := eng.get_focused_player_fighter()
	var mv_proj := MoveVFXData.create_move("qa_ember_shot", "Ember Shot", "Fire", MoveVFXData.Category.SPECIAL, 60, 2.0)

	# Simulate 200 distinct incoming projectiles approaching inside parry range (dist=1.4m) across 6 frames each
	var parry_triggers := 0
	var trials := 200
	for t_idx in range(trials):
		e_f.guarded_attack_uids.clear()
		e_f.ai_evaluated_attack_uids.clear()
		e_f.ai_parry_evaluated_uids.clear()
		e_f.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE)
		e_f.guard_cd = 0.0
		e_f.guard_timer = 0.0
		e_f.guard_elapsed = 0.0
		e_f.guard_whiff_recovery_timer = 0.0
		e_f.guard_caught_hit = false
		e_f.guard_was_manual = false
		e_f.dodge_charges = 2
		e_f.dodge_cd = 0.0
		e_f.dodge_iframe = 0.0
		e_f.dodge_endlag_timer = 0.0
		e_f.dodge_fatigue_timer = 0.0
		e_f.hit_stun_timer = 0.0
		e_f.sync_pos_from_xz(Vector2(2.0, 0.0))
		p_f.sync_pos_from_xz(Vector2(-2.0, 0.0))
		eng.active_attacks.clear()
		var uid := 10000 + t_idx
		eng.active_attacks.append({
			"uid": uid,
			"is_player": true,
			"attacker": p_f,
			"target_fighter": e_f,
			"kind": "projectile",
			"is_spread": false,
			"is_sustained": false,
			"move": mv_proj,
			"origin": Vector2(0.0, 0.0),
			"pos": Vector2(0.70, 0.0), # dist = 1.30m (< 1.65m parry range)
			"dir": Vector2.RIGHT,
			"speed": 12.2,
			"radius": 0.56,
			"life": 0.5,
			"max_life": 0.5,
			"undodgeable": false,
			"unblockable": false,
			"hit_targets": {},
			"beam_hits_per_target": {},
		})
		var parried_this_atk := false
		for _frame in range(6):
			eng._step_ai_fighter(e_f, 1.0 / 60.0, false, true)
			if e_f.guard_timer > 0.0 and e_f.guard_was_manual:
				parried_this_atk = true
				break
		if parried_this_atk:
			parry_triggers += 1
	var parry_rate := float(parry_triggers) / float(trials)
	_chk(
		parry_rate >= 0.34 and parry_rate <= 0.64 and e_f.ai_parry_evaluated_uids.size() <= 1,
		"Superboss reactive parry rolls ONCE per attack UID (~48%%, not 99%%)",
		"observed=%.1f%% (%d/%d)" % [parry_rate * 100.0, parry_triggers, trials]
	)

	# ------------------------------------------------------------------
	# 2. Sustained 3-Tick Beam Single-Trigger Protection (Focus Sash + Life Orb)
	# ------------------------------------------------------------------
	var beam_atk := _make_battler("mewtwo", 85, 300, 150, 120, 260, 130, 180, ["Psychic"], true)
	beam_atk.held_item = "life_orb"
	var beam_def := _make_battler("pikachu", 50, 120, 90, 60, 90, 60, 110, ["Electric"], false)
	beam_def.held_item = "focus_sash"
	var mv_beam := MoveVFXData.create_move("qa_hyper_beam", "Psychic Beam", "Psychic", MoveVFXData.Category.SPECIAL, 150, 4.0)
	mv_beam.vfx_style = "beam"
	var beam_uid := 55501
	var hp_before_orb := beam_atk.hp
	beam_atk.resolve_pb_ranked_hit(mv_beam, beam_def, 1.0 / 3.0, false, beam_uid)
	beam_atk.resolve_pb_ranked_hit(mv_beam, beam_def, 1.0 / 3.0, true, beam_uid)
	beam_atk.resolve_pb_ranked_hit(mv_beam, beam_def, 1.0 / 3.0, true, beam_uid)
	var orb_recoil := hp_before_orb - beam_atk.hp
	var expected_single_recoil := int(round(float(beam_atk.max_hp) * RelicManager.LIFE_ORB_RECOIL_RATIO))
	_chk(
		beam_def.hp == 1,
		"Focus Sash survives all 3 ticks of a lethal sustained beam (1 HP)",
		"defender_hp=%d" % beam_def.hp
	)
	_chk(
		orb_recoil <= expected_single_recoil + 2 and orb_recoil >= expected_single_recoil - 2,
		"Life Orb applies 8%% recoil ONCE per 3-tick beam cast (never 24%%)",
		"recoil=%d expected~%d" % [orb_recoil, expected_single_recoil]
	)

	# ------------------------------------------------------------------
	# 3. PB Ranked Speed-Control & Status Cooldowns
	# ------------------------------------------------------------------
	var cd_mon := _make_battler("finnyx", 50, 200, 110, 100, 110, 100, 100, ["Water"], true)
	cd_mon.pb_ranked_rules_enabled = true
	cd_mon.ability = "swift_swim"
	var mv_std := MoveVFXData.create_move("qa_surf", "Surf", "Water", MoveVFXData.Category.SPECIAL, 90, 3.0)
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	var base_pb_cd := cd_mon.start_move_cooldown(mv_std)
	cd_mon.reset_move_cooldowns()
	GameState.set_weather(GameState.Weather.RAIN, 15.0)
	var rain_pb_cd := cd_mon.start_move_cooldown(mv_std)
	cd_mon.reset_move_cooldowns()
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	cd_mon.status = ArenaBattler.StatusCondition.PARALYSIS
	var para_pb_cd := cd_mon.start_move_cooldown(mv_std)
	cd_mon.clear_status()
	cd_mon.reset_move_cooldowns()
	GameState.set_side_screen("player", "tailwind", 15.0)
	var tw_pb_cd := cd_mon.start_move_cooldown(mv_std)
	GameState.clear_side_screens("player")
	_chk(
		rain_pb_cd < base_pb_cd * 0.72 and para_pb_cd > base_pb_cd * 1.40 and tw_pb_cd < base_pb_cd * 0.80,
		"PB Ranked start_move_cooldown applies Swift Swim, Paralysis, and Tailwind",
		"base=%.2fs rain=%.2fs para=%.2fs tailwind=%.2fs" % [base_pb_cd, rain_pb_cd, para_pb_cd, tw_pb_cd]
	)

	# ------------------------------------------------------------------
	# 4. Level-Normalized Auto-Dodge
	# ------------------------------------------------------------------
	var tank85 := _make_battler("chonk_2_0", 85, 420, 160, 220, 80, 160, 115, ["Normal", "Rock"], true)
	var fast85 := _make_battler("deoxys", 85, 220, 240, 120, 240, 120, 290, ["Psychic"], true)
	var d_tank := tank85.get_pb_ranked_auto_dodge_chance()
	var d_fast := fast85.get_pb_ranked_auto_dodge_chance()
	_chk(
		d_tank < 0.30 and d_fast > d_tank + 0.25 and d_fast <= 0.5501,
		"Lv.85 Auto-Dodge cleanly separates slow tank vs fast sweeper (<= 55%% cap)",
		"tank85=%.1f%% fast85=%.1f%%" % [d_tank * 100.0, d_fast * 100.0]
	)

	# ------------------------------------------------------------------
	# 5. Relic Balance: Apex Scarf tradeoff + Weakness Policy Hazeable stages + Offense soft-cap
	# ------------------------------------------------------------------
	var attacker := _make_battler("kindlony", 50, 200, 130, 100, 130, 100, 120, ["Fire"], true)
	var defender := _make_battler("sapshell", 50, 260, 100, 120, 100, 120, 80, ["Grass"], false)
	var mv_norm := MoveVFXData.create_move("qa_slash", "Slash", "Normal", MoveVFXData.Category.PHYSICAL, 70, 2.0)
	defender.held_item = ""
	var dmg_plain := attacker._calculate_move_damage(mv_norm, defender, false, 1.0)
	defender.held_item = "apex_scarf"
	var dmg_apex := attacker._calculate_move_damage(mv_norm, defender, false, 1.0)
	_chk(
		dmg_apex > dmg_plain and float(dmg_apex) / float(maxi(1, dmg_plain)) >= 1.10,
		"Apex Scarf applies +15%% incoming damage glass-cannon tradeoff",
		"plain=%d apex_scarf=%d (%.2fx)" % [dmg_plain, dmg_apex, float(dmg_apex) / float(maxi(1, dmg_plain))]
	)

	var wp_mon := _make_battler("tyranitar", 50, 260, 140, 130, 110, 120, 80, ["Rock", "Dark"], false)
	wp_mon.held_item = "weakness_policy"
	wp_mon.try_trigger_weakness_policy(2.0)
	var wp_atk_stage := int(wp_mon.stat_stages.get("atk", 0))
	var wp_spa_stage := int(wp_mon.stat_stages.get("sp_atk", 0))
	wp_mon.execute_haze()
	var after_haze_atk := int(wp_mon.stat_stages.get("atk", 0))
	_chk(
		wp_atk_stage == 2 and wp_spa_stage == 2 and after_haze_atk == 0,
		"Weakness Policy grants Hazeable +2 Atk / +2 Sp. Atk stages (not raw un-Hazeable x2)",
		"stages=(+%d/+%d) after_haze=%d" % [wp_atk_stage, wp_spa_stage, after_haze_atk]
	)

	# ------------------------------------------------------------------
	# 6. Battle Bag Medicine Limits & Battle Tower Lockout
	# ------------------------------------------------------------------
	var bag_tower := BagPopup.new()
	bag_tower.in_battle_mode = true
	bag_tower.battle_medicine_allowed = false
	bag_tower.battle_medicine_block_reason = "NO BAG ITEMS IN BATTLE TOWER"
	add_child(bag_tower)
	var hp_pre := int(GameState.party[0].get("hp", 10)) if not GameState.party.is_empty() else 10
	bag_tower._party_target_mode = "use"
	bag_tower._party_target_item = { "id": "potion", "name": "Potion", "kind": "recovery" }
	bag_tower._apply_item_to_party_slot(0)
	_chk(
		bag_tower._feedback_lbl.text.contains("BATTLE TOWER"),
		"Battle Tower locks out Battle Bag medicine cleanly",
		"msg=%s" % bag_tower._feedback_lbl.text
	)
	bag_tower.queue_free()

	var bag_cap := BagPopup.new()
	bag_cap.in_battle_mode = true
	bag_cap.battle_medicine_allowed = true
	bag_cap.battle_medicine_cap = 3
	bag_cap.battle_medicine_uses_left = 0
	add_child(bag_cap)
	bag_cap._party_target_mode = "use"
	bag_cap._party_target_item = { "id": "potion", "name": "Potion", "kind": "recovery" }
	bag_cap._apply_item_to_party_slot(0)
	_chk(
		bag_cap._feedback_lbl.text.contains("0/3"),
		"Battle Bag enforces 3/3 medicine cap per battle",
		"msg=%s" % bag_cap._feedback_lbl.text
	)
	bag_cap.queue_free()

	print("==========================================================================")
	print("BATTLE BALANCE PATCH VERIFICATION: %d passed | %d failed" % [_passed, _failed])
	print("==========================================================================")
	get_tree().quit(0 if _failed == 0 else 1)


func _make_battler(
	sp: String, lv: int, mhp: int, a: int, d: int, sa: int, sd: int, s: int, t: Array[String], is_p: bool
) -> ArenaBattler:
	var b := ArenaBattler.new()
	b.species_id = sp
	b.display_name = sp.capitalize()
	b.level = lv
	b.max_hp = mhp
	b.hp = mhp
	b.atk = a
	b.def = d
	b.sp_atk = sa
	b.sp_def = sd
	b.spd = s
	b.types = t
	b.is_player = is_p
	b.pb_ranked_rules_enabled = true
	add_child(b)
	return b
