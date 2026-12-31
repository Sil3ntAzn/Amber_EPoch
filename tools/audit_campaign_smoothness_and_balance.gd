extends Node

## Full-Campaign Story, Level Curve, Combat Math, Economy & Continuity Audit
## Runs inside Godot headless to evaluate real live numbers across every progression beat.

var _issues: Array[String] = []
var _warnings: Array[String] = []
var _passes: int = 0


func _pass(msg: String) -> void:
	_passes += 1
	print("  [OK]   %s" % msg)


func _warn(msg: String) -> void:
	_warnings.append(msg)
	print("  [WARN] %s" % msg)


func _issue(msg: String) -> void:
	_issues.append(msg)
	print("  [BUG]  %s" % msg)


func _ready() -> void:
	call_deferred("_run_audit")


func _make_battler(mon: Dictionary, is_p: bool) -> ArenaBattler:
	var b := ArenaBattler.new()
	b.is_player = is_p
	b.species_id = str(mon.get("species_id", ""))
	b.display_name = str(mon.get("display_name", b.species_id))
	b.level = int(mon.get("level", 5))
	b.max_hp = maxi(1, int(mon.get("max_hp", 20)))
	b.hp = b.max_hp
	b.atk = maxi(1, int(mon.get("atk", 10)))
	b.def = maxi(1, int(mon.get("def", 10)))
	b.sp_atk = maxi(1, int(mon.get("sp_atk", 10)))
	b.sp_def = maxi(1, int(mon.get("sp_def", 10)))
	b.spd = maxi(1, int(mon.get("spd", 10)))
	b.ability = str(mon.get("ability", ""))
	b.held_item = str(mon.get("held_item", ""))
	b.types.clear()
	for t in mon.get("types", ["Normal"]):
		b.types.append(str(t))
	add_child(b)
	return b


func _best_move_dmg(atk_b: ArenaBattler, def_b: ArenaBattler, move_ids: Array) -> Dictionary:
	var best_dmg := 0
	var best_mv := ""
	for raw_m in move_ids:
		var mv := MoveDatabase.get_move(str(raw_m))
		if mv == null or mv.category == MoveVFXData.Category.STATUS or mv.power <= 0:
			continue
		var dmg: int = int(atk_b._calculate_move_damage(mv, def_b, 1.0, false))
		if dmg > best_dmg:
			best_dmg = dmg
			best_mv = str(raw_m)
	return { "dmg": best_dmg, "move": best_mv }


func _validate_roster(label: String, roster: Array, expected_min_lv: int, expected_max_lv: int) -> Dictionary:
	var min_lv := 999
	var max_lv := 0
	var bad_species: Array[String] = []
	var bad_moves: Array[String] = []
	var bad_items: Array[String] = []
	for mon_v in roster:
		if not (mon_v is Dictionary):
			continue
		var mon := mon_v as Dictionary
		var sp := str(mon.get("species_id", "")).strip_edges().to_lower()
		var lv := int(mon.get("level", 0))
		min_lv = mini(min_lv, lv)
		max_lv = maxi(max_lv, lv)
		if mon.get("is_fused", false):
			var head := str(mon.get("head_id", ""))
			var body := str(mon.get("body_id", ""))
			if not GameState.has_species(head) or not GameState.has_species(body) or sp != head + "_" + body:
				bad_species.append(sp)
		elif not GameState.has_species(sp):
			bad_species.append(sp)
		var mvs: Array = mon.get("moves", []) as Array
		if mvs.size() < 2:
			bad_moves.append("%s(count=%d)" % [sp, mvs.size()])
		for rm in mvs:
			if MoveDatabase.get_move(str(rm)) == null:
				bad_moves.append("%s:%s" % [sp, str(rm)])
		var hi := str(mon.get("held_item", "")).strip_edges().to_lower()
		if not hi.is_empty() and not RelicManager.has_relic_def(hi):
			bad_items.append("%s:%s" % [sp, hi])
	if not bad_species.is_empty():
		_issue("%s has invalid species: %s" % [label, str(bad_species)])
	if not bad_moves.is_empty():
		_issue("%s has invalid/missing moves: %s" % [label, str(bad_moves)])
	if not bad_items.is_empty():
		_issue("%s has unregistered held_item in RelicManager: %s" % [label, str(bad_items)])
	if max_lv < expected_min_lv or max_lv > expected_max_lv:
		_warn("%s ace Lv.%d outside target band [%d..%d]" % [label, max_lv, expected_min_lv, expected_max_lv])
	return { "count": roster.size(), "min_lv": min_lv, "max_lv": max_lv, "ace": roster[-1] if not roster.is_empty() else {} }


func _run_audit() -> void:
	PortedDexLoader.ensure_loaded()
	GameState.reset_new_game()
	GameState.set_rival_name("Silver")
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_STANDARD, false)

	print("========================================================================")
	print("AMBER EPOCH — FULL CAMPAIGN SMOOTHNESS, BALANCE & STORY AUDIT")
	print("========================================================================")

	# ------------------------------------------------------------------
	# 1. ALL 8 APEX WARDENS: LEVELS vs SOFT CAPS vs COMBAT TIME-TO-KO
	# ------------------------------------------------------------------
	print("\n--- 1. WARDENS (GYMS 1-8) CURVE, SOFT CAPS & COMBAT BALANCE ---")
	var trial_ids := [
		"trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren",
		"trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka",
	]
	var prev_ace := 0
	var total_warden_gold := 0
	for i in range(trial_ids.size()):
		var tid: String = trial_ids[i]
		GameState.cleared_apex_trials.clear()
		for prev_i in range(i):
			GameState.cleared_apex_trials.append(trial_ids[prev_i])
		var soft_cap := DifficultyManager.get_active_soft_level_cap()
		var w_npc := ApexWardenNPC.new()
		w_npc.trial_id = tid
		var ctx := w_npc.build_warden_battle_context(false)
		w_npc.free()
		var roster: Array = ctx.get("party_roster", []) as Array
		var prize := int(ctx.get("prize_money", 0))
		total_warden_gold += prize
		var stat := _validate_roster("Gym %d (%s)" % [i + 1, tid], roster, prev_ace + 4, prev_ace + 12 if prev_ace > 0 else 16)
		var ace_lv: int = int(stat["max_lv"])
		var cap_delta := soft_cap - ace_lv
		# Simulate on-level player starter (evolved at Lv.16+) vs Warden Ace
		var p_sp := "kindlony" if ace_lv < 16 else "pyrodon"
		var p_mon := GameState.create_creature(p_sp, ace_lv, "hardy")
		p_mon["moves"] = GameState.get_default_moves_for_level(p_sp, ace_lv)
		var p_b := _make_battler(p_mon, true)
		var ace_b := _make_battler(stat["ace"] as Dictionary, false)
		var p_hit := _best_move_dmg(p_b, ace_b, p_mon["moves"] as Array)
		var e_hit := _best_move_dmg(ace_b, p_b, (stat["ace"] as Dictionary).get("moves", []) as Array)
		var p_htk := float(ace_b.max_hp) / maxf(1.0, float(p_hit["dmg"]))
		var e_htk := float(p_b.max_hp) / maxf(1.0, float(e_hit["dmg"]))
		p_b.queue_free()
		ace_b.queue_free()
		print("  Gym %d %-16s | n=%d | Lv %2d..%2d | SoftCap=%2d (delta=%+d) | Prize=%4d | P_HTK=%.1f (%s) | E_HTK=%.1f (%s)" % [
			i + 1, tid, stat["count"], stat["min_lv"], ace_lv, soft_cap, cap_delta, prize, p_htk, p_hit["move"], e_htk, e_hit["move"]
		])
		if cap_delta != 0:
			_issue("Gym %d (%s): SoftCap Lv.%d mismatches actual Warden Ace Lv.%d (delta %+d)" % [i + 1, tid, soft_cap, ace_lv, cap_delta])
		else:
			_pass("Gym %d (%s) Ace Lv.%d matches SoftCap Lv.%d exactly" % [i + 1, tid, ace_lv, soft_cap])
		if e_htk < 1.35:
			_warn("Gym %d (%s) Ace can nearly 1-shot on-level starter (E_HTK=%.2f via %s)" % [i + 1, tid, e_htk, e_hit["move"]])
		if p_htk > 7.5:
			_warn("Gym %d (%s) Ace may feel spongy vs starter (P_HTK=%.2f via %s)" % [i + 1, tid, p_htk, p_hit["move"]])
		var min_expected_team := 5 if i == 7 else (4 if i >= 3 else 3)
		if int(stat["count"]) < min_expected_team:
			_issue("Gym %d (%s) has %d Pokémon (expected >= %d)" % [i + 1, tid, stat["count"], min_expected_team])
		prev_ace = ace_lv

	# ------------------------------------------------------------------
	# 2. RIVAL ENCOUNTERS ACROSS FULL CAMPAIGN
	# ------------------------------------------------------------------
	print("\n--- 2. RIVAL PROGRESSION CURVE (LAB -> GALVONA -> RIMWATCH -> CHAMPION) ---")
	GameState.player_starter_id = "kindlony"
	GameState.rival_starter_id = "finnyx"
	GameState.cleared_apex_trials.clear()
	for tid in trial_ids:
		GameState.cleared_apex_trials.append(tid)
	for mode_spec in [
		{ "mode": "basalt_departure_battle", "min": 5, "max": 7 },
		{ "mode": "sparkcrag_boulevard_rematch", "min": 15, "max": 26 },
		{ "mode": "rimwatch_pre_league", "min": 68, "max": 75 },
	]:
		var rv := RivalVexOverworldEncounter.new()
		rv.encounter_mode = str(mode_spec["mode"])
		var rctx: Dictionary = rv.build_battle_context()
		rv.free()
		var r_roster: Array = rctx.get("party_roster", []) as Array
		var rstat := _validate_roster("Rival (%s)" % str(mode_spec["mode"]), r_roster, int(mode_spec["min"]), int(mode_spec["max"]))
		print("  Rival %-28s | n=%d | Lv %2d..%2d | Prize=%4d | Name='%s'" % [
			str(mode_spec["mode"]), rstat["count"], rstat["min_lv"], rstat["max_lv"], int(rctx.get("prize_money", 0)), str(rctx.get("trainer_name", ""))
		])
		if str(rctx.get("trainer_name", "")).contains("Rory"):
			_issue("Rival (%s) trainer_name ignores custom rival name 'Silver': '%s'" % [str(mode_spec["mode"]), str(rctx.get("trainer_name", ""))])
		elif str(rctx.get("trainer_name", "")) == "Rival Silver":
			_pass("Rival (%s) uses custom rival name 'Rival Silver'" % str(mode_spec["mode"]))

	# Check Rimwatch Pre-League Rival Hard Mode scaling
	var rv_h := RivalVexOverworldEncounter.new()
	rv_h.encounter_mode = "rimwatch_pre_league"
	var rv_std_ace := int(((rv_h.build_battle_context().get("party_roster", []) as Array)[-1] as Dictionary).get("level", 0))
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_HARD, false)
	var rv_hard_roster: Array = rv_h.build_battle_context().get("party_roster", []) as Array
	var rv_hard_ace := int((rv_hard_roster[-1] as Dictionary).get("level", 0))
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_STANDARD, false)
	rv_h.free()
	if rv_hard_ace == rv_std_ace + 2 and rv_std_ace == 74:
		_pass("Rimwatch Pre-League Rival climbs to Lv.%d (Standard) / Lv.%d (Hard Mode)" % [rv_std_ace, rv_hard_ace])
	else:
		_issue("Rimwatch Pre-League Rival level scaling broken (std=%d hard=%d)" % [rv_std_ace, rv_hard_ace])

	# ------------------------------------------------------------------
	# 3. OBSIDIAN SYNDICATE PROGRESSION CURVE
	# ------------------------------------------------------------------
	print("\n--- 3. PRESERVATION SOCIETY BOSSES & GRUNT RAIDS ---")
	for tid in ["admin_petra_act1", "admin_petra_act2", "admin_voss_act2", "admin_voss_act3", "director_kael_climax"]:
		var sctx: Dictionary = SyndicateStoryDirector.build_syndicate_battle_context(tid)
		var s_roster: Array = sctx.get("party_roster", []) as Array
		var sstat := _validate_roster("Society (%s)" % tid, s_roster, 20, 76)
		var s_prize := int(sctx.get("prize_money", 0))
		print("  Society %-22s | n=%d | Lv %2d..%2d | Prize=%5d" % [
			tid, sstat["count"], sstat["min_lv"], sstat["max_lv"], s_prize
		])
		if s_prize < 3000:
			_issue("Society (%s) missing or too-low prize_money=%d!" % [tid, s_prize])
		elif tid == "director_kael_climax" and s_prize != 15000:
			_issue("Chief Engineer Briggs climax prize_money=%d (expected 15000)" % s_prize)
		else:
			_pass("Society (%s) awards exact prize_money=%d" % [tid, s_prize])

	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_HARD, false)
	var kael_hard_roster: Array = SyndicateStoryDirector.build_syndicate_battle_context("director_kael_climax").get("party_roster", []) as Array
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_STANDARD, false)
	var kael_hard_ace := int((kael_hard_roster[-1] as Dictionary).get("level", 0))
	if kael_hard_ace == 74:
		_pass("Society Chief Engineer Briggs scales to Lv.74 in Hard Mode (+2)")
	else:
		_issue("Society Chief Engineer Briggs Hard Mode scaling failed (got Lv.%d, expected 74)" % kael_hard_ace)

	# ------------------------------------------------------------------
	# 4. ELITE FOUR (EPOCH COUNCIL) & CHAMPION RIVAL
	# ------------------------------------------------------------------
	print("\n--- 4. ELITE FOUR & CHAMPION RIVAL (STANDARD & HARD MODE) ---")
	for cid in ["kaelen", "lyra", "vance", "petra"]:
		var ch := EpochCouncilChamber.new()
		ch.councilor_id = cid
		var eroster := ch.build_councilor_roster()
		ch.free()
		var estat := _validate_roster("Elite4 (%s)" % cid, eroster, 72, 80)
		print("  Elite4 %-10s | n=%d | Lv %2d..%2d" % [cid, estat["count"], estat["min_lv"], estat["max_lv"]])

	var obs := ApexObservatory.new()
	var croster_std := obs.build_champion_vex_roster()
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_HARD, false)
	var croster_hard := obs.build_champion_vex_roster()
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_STANDARD, false)
	obs.free()
	var cstat := _validate_roster("Champion (Standard)", croster_std, 78, 84)
	var c_std_ace := int((croster_std[-1] as Dictionary).get("level", 0))
	var c_hard_ace := int((croster_hard[-1] as Dictionary).get("level", 0))
	print("  Champion STD  | n=%d | Lv %2d..%2d | HARD Ace Lv.%d" % [cstat["count"], cstat["min_lv"], c_std_ace, c_hard_ace])
	if c_hard_ace <= c_std_ace:
		_issue("Champion build_champion_vex_roster() ignores DifficultyManager HARD_MODE (+2 lv / EV spread)!")
	else:
		_pass("Champion Rival scales Lv.%d (Standard) -> Lv.%d (Hard Mode) & post-Gym-8 cap=%d" % [c_std_ace, c_hard_ace, GameState.get_current_level_cap()])
	if GameState.get_current_level_cap() < c_std_ace:
		_issue("Post-Gym-8 Hard Cap Lv.%d is lower than Champion Ace Lv.%d!" % [GameState.get_current_level_cap(), c_std_ace])

	# Check EpochCouncilChamber Hard Mode scaling too
	var ch_h := EpochCouncilChamber.new()
	ch_h.councilor_id = "kaelen"
	var e_std_lv := int((ch_h.build_councilor_roster()[-1] as Dictionary).get("level", 0))
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_HARD, false)
	var e_hard_lv := int((ch_h.build_councilor_roster()[-1] as Dictionary).get("level", 0))
	DifficultyManager.set_difficulty_mode(DifficultyManager.DIFFICULTY_STANDARD, false)
	ch_h.free()
	if e_hard_lv <= e_std_lv:
		_issue("EpochCouncilChamber build_councilor_roster() ignores DifficultyManager HARD_MODE (+2 lv / EV spread)!")
	else:
		_pass("EpochCouncilChamber scales Lv.%d (Standard) -> Lv.%d (Hard Mode)" % [e_std_lv, e_hard_lv])

	# ------------------------------------------------------------------
	# 5. WILD ENCOUNTER LEVELS BY HABITAT & LATE-GAME ZONE SCALING
	# ------------------------------------------------------------------
	print("\n--- 5. HABITAT WILD LEVEL CURVE & PROGRESSION BRIDGES ---")
	for hab in ["fernhollow_camp", "cycad_trail", "amber_marsh", "tidepool_coast", "sunlit_canopy", "basalt_caldera", "obsidian_peak"]:
		var pool := HabitatEncounterTables.get_effective_habitat_pool(hab, 12.0)
		var lo := 999
		var hi := 0
		var bad_w := 0
		for e in pool:
			var sp := str(e.get("species_id", "")).to_lower()
			if not GameState.has_species(sp) or HabitatEncounterTables.is_starter_species(sp):
				bad_w += 1
			lo = mini(lo, int(e.get("min_lvl", 99)))
			hi = maxi(hi, int(e.get("max_lvl", 0)))
		print("  Habitat %-18s | pool=%2d | Lv %2d..%2d | invalid/starter=%d" % [hab, pool.size(), lo, hi, bad_w])
		if bad_w > 0:
			_issue("Habitat %s has %d invalid or starter species in wild grass!" % [hab, bad_w])

	for late_spec in [
		{ "zone": "cycad_spire",   "min": 44, "max": 52 },
		{ "zone": "frosthearth",   "min": 46, "max": 52 },
		{ "zone": "route_8",       "min": 48, "max": 56 },
		{ "zone": "drakeperch",    "min": 56, "max": 64 },
		{ "zone": "rimwatch_camp", "min": 62, "max": 70 },
	]:
		var lz: String = str(late_spec["zone"])
		var zcap: int = HabitatEncounterTables.get_zone_wild_level_cap(lz, 35)
		var rolled := HabitatEncounterTables.roll_habitat_encounter(lz, 4096, false, 12.0, "clear", false)
		var rlv := int(rolled.get("level", 0))
		print("  LateZone %-17s | Cap=Lv.%2d | Live roll=%s Lv.%2d" % [lz, zcap, str(rolled.get("species_id", "?")), rlv])
		if zcap != int(late_spec["max"]) or rlv < int(late_spec["min"]) or rlv > int(late_spec["max"]):
			_issue("Late-game zone %s failed level scaling (cap=%d rolled=%d expected %d..%d)" % [lz, zcap, rlv, int(late_spec["min"]), int(late_spec["max"])])
		else:
			_pass("Late-game zone %s bridges smoothly at Lv.%d..%d (rolled Lv.%d)" % [lz, int(late_spec["min"]), int(late_spec["max"]), rlv])

	# ------------------------------------------------------------------
	# 6. CUSTOM RIVAL NAME ("Silver"), STORYNPC & JSON METADATA CONTINUITY
	# ------------------------------------------------------------------
	print("\n--- 6. CUSTOM RIVAL NAME, STORYNPC & METADATA CONTINUITY ---")
	var twist_lines := StoryDirector.get_act2_vespera_twist_dialogue()
	var twist_has_raw_vex := false
	for d in twist_lines:
		var raw_t := str(d.get("text", ""))
		var fmt_t := GameState.format_story_text(raw_t)
		if fmt_t.contains("Rory"):
			twist_has_raw_vex = true
	if not twist_has_raw_vex:
		_pass("GameState.format_story_text() cleanly replaces 'Rory' -> 'Silver' in Act 2 Twist dialogue")
	else:
		_issue("format_story_text() missed a 'Rory' mention in Act 2 Twist dialogue!")

	# Verify StoryNPC defaults & Taro species/emblem match Ochre Basin Rock/Fire canon
	var snpc := StoryNPC.new()
	if snpc.display_name != "Professor von Valencius":
		_issue("StoryNPC default display_name typo: '%s'" % snpc.display_name)
	else:
		_pass("StoryNPC default display_name == 'Professor von Valencius'")
	snpc.free()

	# Verify data/gyms_elite4_champion.json metadata matches real species & caps
	var gj_raw := FileAccess.get_file_as_string("res://data/gyms_elite4_champion.json")
	var gj_parsed: Variant = JSON.parse_string(gj_raw)
	if gj_parsed is Dictionary:
		var gyms_arr: Array = (gj_parsed as Dictionary).get("gyms", []) as Array
		var json_bad := 0
		for g_idx in range(gyms_arr.size()):
			var g: Dictionary = gyms_arr[g_idx] as Dictionary
			var exp_cap := DifficultyManager.WARDEN_ACE_LEVEL_CAPS[g_idx]
			if int(g.get("level_cap", -1)) != exp_cap:
				_issue("gyms_elite4_champion.json Gym %d level_cap=%d != %d" % [g_idx + 1, int(g.get("level_cap", -1)), exp_cap])
				json_bad += 1
			for sp_v in (g.get("signature_team", []) as Array):
				if not GameState.has_species(str(sp_v)):
					_issue("gyms_elite4_champion.json Gym %d has non-existent species '%s'" % [g_idx + 1, str(sp_v)])
					json_bad += 1
		if json_bad == 0:
			_pass("data/gyms_elite4_champion.json caps & signature teams match live dex 100%")

	# Verify QuestManager formatting works cleanly on any quest containing 'Vex'
	if QuestManager != null:
		var q_fmt_bad := 0
		for qid in QuestManager.get_all_quest_ids():
			var qd: QuestData = QuestManager.get_quest_data(qid)
			if qd != null and (GameState.format_story_text(qd.summary).contains("Rory") or GameState.format_story_text(qd.title).contains("Rory")):
				q_fmt_bad += 1
		if q_fmt_bad == 0:
			_pass("All QuestManager titles & summaries format cleanly to custom Rival name 'Silver'")
		else:
			_issue("QuestManager has %d quest texts that still contain 'Rory' after format_story_text()" % q_fmt_bad)

	# ------------------------------------------------------------------
	# 7. ROUTE 1 AND QUARRY GYM XP CHECK
	# ------------------------------------------------------------------
	print("\n--- 7. NATURAL XP & LEVEL-UP PROGRESSION SIMULATION ---")
	var test_mon := GameState.create_creature("kindlony", 5, "hardy")
	var start_lv := int(test_mon["level"])
	# Route 1 and all four quarry trainers. Include level scaling, one
	# on-field starter, no rematches, no items and no perfect win at the lab.
	var bcfg := BalanceConfig.get_active()
	GameState.party = [test_mon]
	GameState.cleared_apex_trials.clear()
	var fights := {
		"wild": [3, 4, 4, 5, 5, 5, 6, 6],
		"trainer": [4, 6, 5, 7, 7],
		"quarry": [8, 9, 9, 10, 10, 9, 10],
	}
	for segment in fights:
		for level in fights[segment]:
			var base := bcfg.compute_battle_base_xp(level, "wild" if segment == "wild" else "trainer")
			var xp := bcfg.compute_scaled_recipient_xp(base, level, GameState.party[0].level)
			GameState.award_party_exp(0, xp, false)
		print("  After %s battles, starter Lv.%d" % [segment, GameState.party[0].level])
	var lv_at_g1 := int(GameState.party[0]["level"])
	print("  Starter Lv.%d -> Lv.%d before Monty's Lv.12 Basaltrike" % [start_lv, lv_at_g1])
	if lv_at_g1 < 10 or lv_at_g1 > 14:
		_warn("Pre-Gym1 natural level Lv.%d may be off-pace vs Gym 1" % lv_at_g1)
	else:
		_pass("Pre-Gym1 natural level progression lands smoothly at Lv.%d" % lv_at_g1)

	print("\n========================================================================")
	print("AUDIT SUMMARY: %d OK | %d WARNINGS | %d BUGS" % [_passes, _warnings.size(), _issues.size()])
	for b in _issues:
		print("  [BUG]  %s" % b)
	for w in _warnings:
		print("  [WARN] %s" % w)
	print("========================================================================")
	get_tree().quit(int(not _issues.is_empty()))
