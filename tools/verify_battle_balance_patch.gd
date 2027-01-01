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

	var stock := {"great_ball": 11, "great_orb": 3, "amber_orb": 5, "potion": 2}
	_chk(PokeBallDatabase.owned_quantity(stock, "great_ball") == 14 and
		PokeBallDatabase.owned_quantity(stock, "great_orb") == 14 and
		PokeBallDatabase.owned_quantity(stock, "amber_orb") == 5 and
		PokeBallDatabase.owned_quantity(stock, "potion") == 2, "Shop combines ball aliases without mixing medicine")

	# Reuse a slot just as a party switch does, including the case where the
	# ArenaBattler node is reused with new stats. Incoming shots still travel.
	eng.setup_match(p_b, e_b, 240.0)
	p_f = eng.get_focused_player_fighter()
	e_f = eng.get_targeted_enemy_fighter()
	p_f.windup_move = mv_proj
	eng._execute_windup_release(p_f)
	e_f.windup_move = mv_proj
	eng._execute_windup_release(e_f)
	_chk(eng.active_attacks.size() == 2, "Both fighters launched their moves")
	p_f.bind_battler(p_b, 1, 0)
	eng._step_attacks(0.001)
	_chk(eng.active_attacks.size() == 1 and eng.active_attacks[0]["attacker"] == e_f,
		"A switch cancels only the departing fighter's projectile")
	e_f.bind_battler(e_b, -1, 1)
	eng._step_attacks(0.001)
	_chk(eng.active_attacks.is_empty(), "Opponent replacements also discard outgoing projectiles")

	var beam := MoveVFXData.create_move("qa_beam", "Test Beam", "Fire", MoveVFXData.Category.SPECIAL, 100, 2.0)
	beam.vfx_style = "beam"
	eng._begin_move_windup(p_f, beam)
	eng._execute_windup_release(p_f)
	_chk(eng.active_attacks.size() == 1, "Beam is active before the knockout")
	eng.notify_slot_fainted(false, 0)
	e_f.bind_battler(e_b, -1, 2)
	eng._step_attacks(0.001)
	_chk(eng.active_attacks.is_empty(), "A KO ends the beam before the enemy replacement enters")
	eng._begin_move_windup(e_f, beam)
	_chk(e_f.windup_attack_uid > 0, "A windup reserves its order before release")
	eng.notify_slot_fainted(true, 0)
	p_f.bind_battler(p_b, 2, 0)
	eng._execute_windup_release(e_f)
	_chk(eng.active_attacks.is_empty(), "A pre-KO windup cannot hit the player replacement")
	eng._begin_move_windup(p_f, mv_proj)
	eng._execute_windup_release(p_f)
	eng._step_attacks(0.001)
	_chk(eng.active_attacks.size() == 1, "Fresh attacks work after both replacements")

	# A tall fighter at Basil's far rail used to disappear under the HP bars.
	var cam := BattleCamera.new()
	add_child(cam)
	var pair: Array[BattleFighterNode] = [p_f, e_f]
	var height := cam.get_viewport().get_visible_rect().size.y
	for rail in [-7.0, 7.0]:
		p_f.arena_pos_xz = Vector2(9.8, rail)
		e_f.arena_pos_xz = Vector2(10.0, rail + 0.2)
		cam.update_tracking(0.0, pair)
		var top := cam.unproject_position(Vector3(9.8, 2.8, rail)).y / height
		var foot := cam.unproject_position(Vector3(9.8, 0.0, rail)).y / height
		_chk(p_f.is_alive() and top >= 0.21 and foot <= 0.74, "Side camera clears the HUD at rail %d" % rail,
			"top=%.3f foot=%.3f" % [top, foot])
	cam.queue_free()
	_check_overkill()
	_check_tower_desk()
	_check_partner_orders()
	_check_run_command()
	var arena := ArenaBattleScene.new()
	var banners: Array[Rect2] = [Rect2(16, 61, 120, 15), Rect2(16, 80, 90, 12)]
	var bubble := arena._clear_banner_space(Rect2(40, 59, 44, 17), banners)
	_chk(bubble.position.y == 94 and arena._clear_banner_space(Rect2(250, 59, 40, 17), banners).position.y == 59,
		"Trainer speech clears stacked move notices without moving the opposite side")
	banners.append(Rect2(112, 124, 56, 23))
	var hit := arena._place_hit_notice(Rect2(122, 126, 36, 22), banners, 179.0)
	banners.append(hit)
	var badge := arena._place_hit_notice(Rect2(76, 116, 128, 30), banners, 179.0)
	_chk(hit.has_area() and badge.has_area() and not hit.intersects(banners[2]) and not badge.intersects(hit)
		and not badge.intersects(banners[2]) and badge.end.y <= 179, "Damage, K.O. and effectiveness clear one another and the action bar")
	arena.free()
	_check_tower_banner()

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


# Recreate the desk for every floor, as the live scene transition does.
func _check_tower_desk() -> void:
	GameState.reset_new_game()
	for species in ["gildodon", "microrapt", "velorix", "frillfern"]:
		GameState.party.append(GameState.create_creature(species, 83))
	GameState.party[0]["exp"] = 5000
	var start_bp: int = GameState.battle_points
	var expected_bp: int = start_bp
	var expected_shards: int = GameState.get_relic_shards()
	var rating_before_loss := 0
	var expected_fields := [
		FieldEffectManager.FIELD_NONE, FieldEffectManager.FIELD_NONE,
		FieldEffectManager.FIELD_BASALT_STADIUM, FieldEffectManager.FIELD_GRASSY,
		FieldEffectManager.FIELD_GLITCH_LAB, FieldEffectManager.FIELD_WATER_SURFACE,
		FieldEffectManager.FIELD_NONE,
	]
	expected_fields.append_array([
		FieldEffectManager.FIELD_NONE, FieldEffectManager.FIELD_BASALT_STADIUM, FieldEffectManager.FIELD_GRASSY,
		FieldEffectManager.FIELD_GLITCH_LAB, FieldEffectManager.FIELD_WATER_SURFACE,
		FieldEffectManager.FIELD_NONE, FieldEffectManager.FIELD_NONE,
	])
	expected_fields.append_array([
		FieldEffectManager.FIELD_BASALT_STADIUM, FieldEffectManager.FIELD_GRASSY,
		FieldEffectManager.FIELD_GLITCH_LAB, FieldEffectManager.FIELD_WATER_SURFACE,
		FieldEffectManager.FIELD_NONE, FieldEffectManager.FIELD_NONE, FieldEffectManager.FIELD_NONE,
	])
	expected_fields.append_array([
		FieldEffectManager.FIELD_GRASSY, FieldEffectManager.FIELD_GLITCH_LAB,
		FieldEffectManager.FIELD_WATER_SURFACE, FieldEffectManager.FIELD_NONE,
		FieldEffectManager.FIELD_NONE, FieldEffectManager.FIELD_BASALT_STADIUM, FieldEffectManager.FIELD_NONE,
	])
	var boss_bp := {7: 16, 14: 17, 21: 18, 28: 19}
	var fields_match := true
	var legal_items := true
	var rematch_lines := true
	var ratings_match := true
	var restored := true
	var floor_ok := true
	for floor_num in range(1, 30):
		var desk := BattleTowerManager.new()
		desk.start_tower_run([], false)
		var ctx := desk.prepare_next_round_context()
		desk.free()
		floor_ok = floor_ok and int(ctx.tower_round) == floor_num and bool(ctx.is_tower_boss) == (floor_num in boss_bp)
		floor_ok = floor_ok and GameState.party[0].level == 50 and GameState.party[0].exp == 0
		for mon in ctx.party_roster:
			if mon.held_item == "assault_vest":
				for move_id in mon.moves:
					legal_items = legal_items and MoveDatabase.get_move(move_id).category != MoveVFXData.Category.STATUS
		if floor_num >= 15 and floor_num <= 28:
			var prior := BattleTowerManager.standard_floor({20: 8, 21: 14, 27: 15, 28: 21}.get(floor_num, floor_num - 6))
			rematch_lines = rematch_lines and ctx.opening_line != prior.opening_line and ctx.in_battle_defeat_line != prior.in_battle_defeat_line
		if floor_num <= expected_fields.size():
			var actual := FieldEffectManager.begin_battle_field(ctx)
			fields_match = fields_match and actual == expected_fields[floor_num - 1] and ctx.weather == GameState.Weather.NONE
			fields_match = fields_match and ctx.overworld_weather == "clear" and ctx.hazard_preset_id == ""
			var venue := preload("res://scripts/hd2d/battle_venue.gd").choose(ctx, "rimwatch_camp")
			fields_match = fields_match and venue == ctx.tower_venue and not ctx.allow_items
		if floor_num in boss_bp:
			var species := []
			for partner in ctx.party_roster:
				species.append(partner.species_id)
			_chk(ctx.trainer_name == "Tower Tycoon Kronos" and ctx.ai_tier == "superboss_apex"
				and species == ["pyrodon", "tidalyx", "verdalo"], "Kronos keeps the full evolved starter team and apex AI")
			_chk(ctx.bp_reward == boss_bp[floor_num] and ctx.shard_reward == 5, "Both Tycoon bonuses on floor %d" % floor_num)
			if floor_num == 14:
				var debut := BattleTowerManager.standard_floor(7)
				_chk(ctx.opening_line != debut.opening_line and ctx.in_battle_defeat_line != debut.in_battle_defeat_line, "Kronos remembers the previous fight")
		var won := floor_num < 29
		var rating := int(GameState.tower_run.ranked_rating)
		var stats := {"parries_landed": 1, "tag_ins": 1, "player_kos": 1}
		GameState.set_meta("last_battle_telemetry", stats)
		var preview := BattleTowerManager.ranked_delta(rating, won, stats, ctx.is_tower_boss)
		if won:
			expected_bp += boss_bp.get(floor_num, 3 + floori(float(floor_num - 1) / 7.0))
			expected_shards += 5 if floor_num in boss_bp else 2
		else:
			rating_before_loss = int(GameState.tower_run.ranked_rating)
		GameState.resolve_battle_exit("win" if won else "loss", ctx, false)
		ratings_match = ratings_match and int(GameState.tower_run.ranked_rating) == rating + preview
		if floor_num == 28:
			_chk(GameState.tower_run.floor == 29 and GameState.tower_run.desk_streak == 28 and GameState.tower_run.milestones_hit == [7, 14, 21, 28],
				"Fourth Kronos win unlocks floor 29 and keeps all four milestones")
		if floor_num == 21:
			_chk(GameState.tower_run.floor == 22 and GameState.tower_run.desk_streak == 21 and GameState.tower_run.milestones_hit == [7, 14, 21],
				"Third Kronos win unlocks floor 22 and keeps all three milestones")
		if floor_num == 14:
			_chk(GameState.tower_run.floor == 15 and GameState.tower_run.desk_streak == 14 and GameState.tower_run.milestones_hit == [7, 14],
				"Tycoon rematch unlocks floor 15 and retains both milestones")
		restored = restored and GameState.party.size() == 4 and GameState.party[0].level == 83 and GameState.party[0].exp == 5000
	FieldEffectManager.reset_field()
	_chk(legal_items, "No Tower vest disables a trainer move")
	_chk(rematch_lines, "Returning trainers remember earlier encounters through floor 28")
	_chk(ratings_match and BattleTowerManager.ranked_delta(602, false, {}, false) == -2,
		"Displayed RP matches settlement for wins, boss fights, losses and the rating minimum")
	_chk(fields_match, "Published Tower fields match the indoor arenas with no outside weather or extra hazards")
	_chk(GameState.get_relic_shards() == expected_shards, "Shards credited once per win and never on loss")
	_chk(int(GameState.tower_run.ranked_rating) < rating_before_loss and not GameState.tower_run.has("desk_streak"),
		"Losing at the desk records the rating loss and resets the next registration")
	_chk(floor_ok and restored, "Tower desk resumes next floor, preserves original team and resets temporary XP")
	_chk(GameState.battle_points == expected_bp, "Tower BP credited exactly once per win")
	_chk(GameState.tower_best_streak == 28 and GameState.tower_current_streak == 0 and GameState.tower_total_wins == 28,
		"Tower loss resets the current streak but keeps total wins and personal best")
	_chk(int(GameState.get_research_milestone_progress("bounty_tower_10_wins").get("current", -1)) == 10,
		"Tower wins update the research board")


func _check_partner_orders() -> void:
	var engine := PBRankedArenaEngine.new()
	add_child(engine)
	var allies: Array[ArenaBattler] = []
	var rivals: Array[ArenaBattler] = []
	var move := MoveVFXData.create_move("qa_spark", "Spark", "Fire", MoveVFXData.Category.SPECIAL, 60, 2.0)
	for slot in 2:
		allies.append(_make_battler("kindlony", 50, 200, 100, 100, 100, 100, 100, ["Fire"], true))
		rivals.append(_make_battler("finnyx", 50, 200, 100, 100, 100, 100, 100, ["Water"], false))
		allies[slot].moves = [move]
	engine.setup_format_match(allies, rivals, PBRankedArenaEngine.BattleFormat.DOUBLES_2V2)
	engine.auto_attacks_enabled = false
	engine.auto_guard_enabled = false
	engine.control_mode = PBRankedArenaEngine.ControlMode.MANUAL
	var other := engine.player_fighters[1]
	other.ai_think_timer = 0.0
	engine.queued_player_move = move
	engine.queued_enemy_move = move
	var clock := engine.match_time_left
	engine.exchange_locked = true
	for tick in 60:
		engine.step(1.0 / 60.0)
	_chk(engine.match_time_left == clock and engine.queued_player_move == null and engine.queued_enemy_move == null,
		"Recall stops the clock and clears pending orders on both teams")
	_chk(not engine.request_player_move(move).ok and not engine.request_enemy_move(move).ok
		and not engine.trigger_guard(true) and not engine.trigger_dodge(true), "Inputs cannot skip the entry cry or queue a free attack")
	engine.exchange_locked = false
	for tick in 120:
		engine.step(1.0 / 60.0)
	_chk(engine.match_time_left < clock and other.ai_think_timer <= 0.0 and other.windup_move == null
		and rivals[0].hp == 200 and rivals[1].hp == 200, "Off-focus doubles partner waits for an order with assists off")
	_chk(engine.request_player_move(move).ok, "Manual orders are accepted after the pause")
	var uid := engine._next_attack_uid - 1
	engine.notify_slot_fainted(false, 0)
	engine.enemy_fighters[0].bind_battler(rivals[0], -1, 2)
	var targets := engine._get_opponents_for(other, uid)
	_chk(targets.size() == 1 and targets[0] == engine.enemy_fighters[1],
		"An existing doubles attack can still hit the surviving partner")

	var wind := MoveDatabase.get_move("tailwind")
	var foe := engine.enemy_fighters[1]
	var rival := foe.battler
	rival.moves = [wind]
	var side := rival.get_battle_side()
	GameState.clear_side_screen(side, "tailwind")
	_chk(engine._pick_best_ai_move(foe, other) == wind, "A trainer can open with Tailwind")
	GameState.set_side_screen(side, "tailwind", 12.0)
	_chk(engine._pick_best_ai_move(foe, other) == null, "AI waits rather than recasting an active Tailwind")
	rival.moves = [wind, move]
	_chk(engine._pick_best_ai_move(foe, other) == move, "A partner's Tailwind leaves the AI free to attack")
	GameState.clear_side_screen(side, "tailwind")
	rival.moves = [wind]
	_chk(engine._pick_best_ai_move(foe, other) == wind, "Tailwind is available to the AI again after it ends")


func _check_run_command() -> void:
	var scene := ArenaBattleScene.new()
	scene.perform_exit_scene_change = false
	var key := InputEventKey.new()
	key.keycode = KEY_0
	key.pressed = true
	scene._battle_context = {"mode": "wild"}
	_chk(scene.is_wild_run_available() and scene._run_shortcut_pressed(key), "Wild encounters accept the displayed Run key")
	key.echo = true
	_chk(not scene._run_shortcut_pressed(key), "Holding Run cannot queue repeated attempts")
	key.echo = false
	for context in [{"mode": "trainer"}, {"mode": "trainer", "is_simulated_bout": true, "is_battle_tower": true},
			{"mode": "wild", "is_story_boss": true}]:
		scene._battle_context = context
		scene._finish_and_exit_battle("flee")
		_chk(not scene.is_wild_run_available() and not scene._run_shortcut_pressed(key) and not scene._exit_started,
			"Protected battle rejects Run at both the input and exit layers", str(context))
	scene.free()


func _check_overkill() -> void:
	var attacker := _make_battler("verdalo", 50, 200, 100, 100, 150, 100, 100, ["Grass"], false)
	var target := _make_battler("finnyx", 50, 180, 100, 100, 100, 80, 100, ["Water"], false)
	attacker.hp = 70
	target.hp = 6
	var drain := MoveVFXData.create_move("qa_drain", "Drain", "Grass", MoveVFXData.Category.SPECIAL, 120, 2.0)
	drain.drain_percent = 0.5
	var result := attacker.resolve_pb_ranked_hit(drain, target)
	_chk(target.hp == 0 and result.damage == 6, "A finishing blow only credits the remaining HP")
	_chk(attacker.hp == 73, "Drain heals from actual damage on a KO", "HP %d" % attacker.hp)


func _check_tower_banner() -> void:
	var font := BattleHUD.get_display_font()
	var fits := true
	for floor_num in range(15, 29):
		var info := BattleTowerManager.standard_floor(floor_num)
		var opening := "%s: %s" % [info.trainer_name, info.opening_line]
		var notice := ArenaBattleScene._wrap_tower_notice(opening, font, 112.0)
		fits = fits and notice.replace("\n", " ") == opening
		for line in notice.split("\n"):
			fits = fits and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x <= 112.0
	_chk(fits, "All rematch Tower introductions keep every word within the center column")
	var hud := BattleHUD.new()
	hud._root = Control.new()
	hud.add_child(hud._root)
	hud._side_mode_host = Control.new()
	hud._root.add_child(hud._side_mode_host)
	hud._side_mode_host.offset_left = 10
	hud._side_mode_panel = PanelContainer.new()
	hud._side_mode_host.add_child(hud._side_mode_panel)
	hud._side_mode_panel.custom_minimum_size = Vector2(116, 10)
	hud._top_banner_stack = VBoxContainer.new()
	hud._root.add_child(hud._top_banner_stack)
	var notice := Control.new()
	hud._top_banner_stack.add_child(notice)
	notice.position = Vector2(106, 50)
	notice.size = Vector2(172, 13)
	var bottom := hud.place_side_mode_banner(47)
	_chk(bottom >= 75 and hud._side_mode_host.offset_top >= 65, "Long send-out notices clear the Tower streak")
	notice.hide()
	_chk(hud.place_side_mode_banner(47) == 59, "Streak returns to its original height after the notice")
	hud._build_field_status_strip()
	var hazards := {"stealth_rock": true, "spikes": 3, "toxic_spikes": 2, "sticky_web": true}
	hud._on_hazards_changed("player", hazards)
	hud._on_hazards_changed("enemy", hazards)
	var left := hud.place_hazard_badges(true, 49)
	var right := hud.place_hazard_badges(false, 37)
	_chk(left > 51 and right > 39 and hud._player_hazards_box.position.y >= 51
		and hud._enemy_hazards_box.position.y >= 39 and hud._player_hazards_box.get_rect().end.x < hud._enemy_hazards_box.position.x,
		"Full entry hazard rows clear player defenses, enemy stats and one another")
	_chk(hud.place_side_mode_banner(left) > left + 10, "The streak sits below active entry hazards")
	hud._on_hazards_changed("player", {})
	_chk(hud.place_hazard_badges(true, 49) == 49 and hud.is_side_hazards_badge_visible("enemy"),
		"Removing player hazards frees space without moving the enemy badges")
	hud.free()
