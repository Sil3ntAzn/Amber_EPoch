extends Node

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _is_valid_villain_mon(mon: Dictionary, bad_out: Array[String], tag: String) -> bool:
	var sid := str(mon.get("species_id", "")).strip_edges().to_lower()
	var is_tri := bool(mon.get("is_triple_fused", false)) or bool(mon.get("is_unstable_chimera", false))
	if not is_tri:
		if sid.is_empty() or not GameState.has_species(sid):
			bad_out.append("%s:missing_species(%s)" % [tag, sid])
			return false
		if HabitatEncounterTables.is_starter_species(sid):
			bad_out.append("%s:starter_leak(%s)" % [tag, sid])
			return false
	var mvs: Variant = mon.get("moves", [])
	if mvs is Array:
		for mv_v in (mvs as Array):
			var mid := str(mv_v).strip_edges().to_lower()
			if not mid.is_empty() and MoveDatabase.get_move(mid) == null:
				bad_out.append("%s:%s:missing_move(%s)" % [tag, sid, mid])
				return false
	return true


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: SOCIETY VILLAIN & RAID GRUNT OVERHAUL VERIFICATION ===")
	PortedDexLoader.ensure_loaded()
	GameState.reset_new_game(false)
	GameState.party = [GameState.create_creature("kindlony", 72)]

	# ------------------------------------------------------------------
	# 1. Signature Act 1-3 Syndicate Grunt Pools (valid species, 0 starters)
	# ------------------------------------------------------------------
	var pool_bad: Array[String] = []
	var pool_counts: Array[int] = []
	for act in [1, 2, 3]:
		var pool := SyndicateStoryDirector.get_grunt_species_pool(act)
		pool_counts.append(pool.size())
		for sid in pool:
			if not GameState.has_species(sid):
				pool_bad.append("act%d:missing(%s)" % [act, sid])
			if HabitatEncounterTables.is_starter_species(sid):
				pool_bad.append("act%d:starter(%s)" % [act, sid])
		var sample := SyndicateStoryDirector.build_grunt_party(act, 15 * act, 3, "verify_act_%d" % act)
		if sample.size() != 3:
			pool_bad.append("act%d:sample_size=%d" % [act, sample.size()])
		for m in sample:
			_is_valid_villain_mon(m, pool_bad, "pool_act%d" % act)
	_check(
		pool_bad.is_empty() and pool_counts[0] >= 10 and pool_counts[1] >= 12 and pool_counts[2] >= 12,
		"Act 1-3 signature Society Grunt pools populated with verified non-starter villain species",
		"sizes=%s bad=%s" % [str(pool_counts), str(pool_bad)]
	)

	# ------------------------------------------------------------------
	# 2. Overworld Grunt Ambushes (Route 1 Sprocket & Fernhollow Bike Heist)
	# ------------------------------------------------------------------
	var r1_amb := Route1SprocketAmbush.new()
	var r1_ctx := r1_amb.build_battle_context()
	r1_amb.free()
	var r1_roster: Array = r1_ctx.get("party_roster", []) as Array
	var r1_sids: Array[String] = []
	var ow_bad: Array[String] = []
	for m in r1_roster:
		r1_sids.append(str((m as Dictionary).get("species_id", "")))
		_is_valid_villain_mon(m as Dictionary, ow_bad, "route1_ambush")

	var bike_q := PaleoBikeQuest.new()
	var bike_ctx := bike_q.build_battle_context()
	bike_q.free()
	var bike_roster: Array = bike_ctx.get("party_roster", []) as Array
	var bike_sids: Array[String] = []
	for m in bike_roster:
		bike_sids.append(str((m as Dictionary).get("species_id", "")))
		_is_valid_villain_mon(m as Dictionary, ow_bad, "bike_heist")

	_check(
		ow_bad.is_empty() and r1_sids == ["velorix", "zubat"] and bike_sids == ["houndour", "koffing"],
		"Route 1 Sprocket Ambush & Paleo-Bike Heist deploy distinct signature villain grunt duos",
		"route1=%s bike=%s bad=%s" % [str(r1_sids), str(bike_sids), str(ow_bad)]
	)

	# ------------------------------------------------------------------
	# 3. Overhauled Admin Korr, Admin Sera, Director Vespera & Fallback (0 starters!)
	# ------------------------------------------------------------------
	var boss_bad: Array[String] = []
	var boss_summary: Array[String] = []
	for bid in ["admin_korr", "admin_sera", "director_vespera", "none"]:
		var trig := SyndicateEventTrigger.new()
		trig.boss_id = bid
		trig.event_flag_to_set = "verify_" + bid
		var roster := trig.build_boss_roster()
		trig.free()
		var sids: Array[String] = []
		for m in roster:
			_is_valid_villain_mon(m, boss_bad, "trig_" + bid)
			sids.append("tri_core_chimera" if bool(m.get("is_unstable_chimera", false)) else str(m.get("species_id", "")))
		boss_summary.append("%s=%s" % [bid, str(sids)])
		if bid == "director_vespera":
			var ace: Dictionary = roster[roster.size() - 1]
			if not bool(ace.get("is_unstable_chimera", false)):
				boss_bad.append("vespera:missing_chimera_ace")

	for chapter in {"admin_korr": 1, "admin_sera": 3, "director_vespera": 6}:
		var gate := SyndicateEventTrigger.new()
		gate.boss_id = chapter
		gate.required_trials_count = {"admin_korr": 1, "admin_sera": 3, "director_vespera": 6}[chapter]
		var roster := gate.build_boss_roster()
		var floor_lv: int = GameState.LEVEL_CAP_BY_TRIALS[gate.required_trials_count - 1]
		var ceiling_lv: int = GameState.LEVEL_CAP_BY_TRIALS[gate.required_trials_count]
		for member in roster:
			var lv := int(member["level"])
			_check(lv >= floor_lv and lv <= ceiling_lv, "%s Lv.%d within chapter" % [chapter, lv])
		gate.free()

	# Spire Climax Korr & Sera 2v2 Doubles
	var spire := SpireClimaxController.new()
	spire.auto_launch_battle = false
	add_child(spire)
	await get_tree().process_frame
	var duo_ctx: Dictionary = await spire.start_korr_sera_doubles_battle(null)
	var duo_sids: Array[String] = []
	for m in (duo_ctx.get("party_roster", []) as Array):
		_is_valid_villain_mon(m as Dictionary, boss_bad, "spire_duo")
		duo_sids.append(str((m as Dictionary).get("species_id", "")))
	spire.queue_free()

	# Ashcradle Foundry Admin Sera Rescue Battle
	var fnd_ps := load("res://scenes/landmarks/AshcradleFoundry.tscn") as PackedScene
	var fnd := fnd_ps.instantiate() as AshcradleFoundry
	fnd.perform_scene_change = false
	add_child(fnd)
	await get_tree().process_frame
	var sera_res := fnd.trigger_admin_sera_rescue_battle()
	var sera_sids: Array[String] = []
	for m in (sera_res.get("party_roster", []) as Array):
		_is_valid_villain_mon(m as Dictionary, boss_bad, "foundry_sera")
		sera_sids.append(str((m as Dictionary).get("species_id", "")))
	fnd.queue_free()
	await get_tree().process_frame

	# Main Obsidian Syndicate Leaders (obsidian_syndicate.json)
	for tid in SyndicateStoryDirector.get_all_trainer_ids():
		var bctx := SyndicateStoryDirector.build_syndicate_battle_context(tid)
		for m in (bctx.get("party_roster", []) as Array):
			_is_valid_villain_mon(m as Dictionary, boss_bad, "leader_" + tid)

	_check(
		boss_bad.is_empty() and duo_sids == ["aggron", "mismagius", "rhyperior", "pteravolt"] and sera_sids == ["ashenmaw", "monsoodon", "chandelure"],
		"Foreman Angus, Webb, Dr. March (+ Specimen Zero), Foundry Webb, Spire 2v2 & fallback have bespoke zero-starter villain rosters",
		"duo=%s foundry_sera=%s triggers=%s bad=%s" % [str(duo_sids), str(sera_sids), ", ".join(PackedStringArray(boss_summary)), str(boss_bad)]
	)

	# ------------------------------------------------------------------
	# 4. All 6 Syndicate Raid Landmarks host 12 Battleable Act 1-3 Grunts!
	# ------------------------------------------------------------------
	var landmark_expectations: Array[Dictionary] = [
		{ "scene": "res://scenes/landmarks/SparkcragCaverns.tscn", "step": 0, "act": 1, "expected": ["grunt_caverns_rig_guard"] },
		{ "scene": "res://scenes/landmarks/SparkcragSanctum.tscn", "step": 0, "act": 1, "expected": ["grunt_sanctum_drill_a", "grunt_sanctum_drill_b"] },
		{ "scene": "res://scenes/landmarks/AshcradleFoundry.tscn", "step": 1, "act": 2, "expected": ["grunt_foundry_boiler_a", "grunt_foundry_boiler_b"] },
		{ "scene": "res://scenes/landmarks/GeyserwindHall.tscn", "step": 2, "act": 2, "expected": ["grunt_geyserwind_relay_a", "grunt_geyserwind_relay_b"] },
		{ "scene": "res://scenes/landmarks/WorldhearthDescent.tscn", "step": 3, "act": 3, "expected": ["grunt_descent_vanguard_a", "grunt_descent_vanguard_b", "grunt_descent_perimeter"] },
		{ "scene": "res://scenes/landmarks/WorldhearthCaldera.tscn", "step": 4, "act": 3, "expected": ["grunt_caldera_elite_a", "grunt_caldera_elite_b"] },
	]
	var raid_bad: Array[String] = []
	var total_grunts_verified := 0
	var distinct_grunt_species: Dictionary = {}

	for spec in landmark_expectations:
		GameState.syndicate_story_step = int(spec["step"])
		GameState.main_story_act = int(spec["act"])
		GameState.rift_capacitor_shattered = false
		var ps := load(str(spec["scene"])) as PackedScene
		var inst := ps.instantiate() as LandmarkStageBase
		inst.perform_scene_change = false
		if "auto_trigger_roamer_cutscene" in inst:
			inst.set("auto_trigger_roamer_cutscene", false)
		add_child(inst)
		await get_tree().process_frame

		var und := inst.get_undefeated_raid_grunt_ids()
		var exp_ids: Array = spec["expected"] as Array
		for raw_gid in exp_ids:
			var gid := str(raw_gid)
			if not und.has(gid):
				raid_bad.append("missing_in_scene:%s" % gid)
				continue
			var bctx := inst.challenge_raid_grunt(gid, false)
			var roster: Array = bctx.get("party_roster", []) as Array
			if not bool(bctx.get("ok", false)) or roster.size() < 3 or str(bctx.get("battle_bgm", "")) != "battle_syndicate_grunt":
				raid_bad.append("bad_ctx:%s" % gid)
				continue
			for m in roster:
				_is_valid_villain_mon(m as Dictionary, raid_bad, gid)
				distinct_grunt_species[str((m as Dictionary).get("species_id", ""))] = true
			SyndicateStoryDirector.mark_raid_grunt_defeated(gid, false)
			inst.refresh_raid_grunt_states()
			var re_ch := inst.challenge_raid_grunt(gid, false)
			if str(re_ch.get("reason", "")) != "already_defeated":
				raid_bad.append("not_marked_defeated:%s" % gid)
				continue
			total_grunts_verified += 1
		inst.queue_free()
		await get_tree().process_frame

	_check(
		raid_bad.is_empty() and total_grunts_verified == 12 and distinct_grunt_species.size() >= 22,
		"All 12 battleable Act 1-3 Society Raid Grunts verified across all 6 landmarks",
		"verified=%d/12 distinct_species=%d bad=%s" % [total_grunts_verified, distinct_grunt_species.size(), str(raid_bad)]
	)

	# Verify New Game reset clears all 12 raid grunt defeat states!
	GameState.reset_new_game(false)
	var leftover_defeated: Array[String] = []
	for gid in SyndicateStoryDirector.get_all_raid_grunt_ids():
		if SyndicateStoryDirector.is_raid_grunt_defeated(gid):
			leftover_defeated.append(gid)
	_check(
		leftover_defeated.is_empty(),
		"New Game reset cleanly clears all 12 Society Raid Grunt defeat flags",
		"leftover=%s" % str(leftover_defeated)
	)

	# ------------------------------------------------------------------
	# 5. Live BattleArena smoke test vs Raid Grunt (Act 3 Core Guard)
	# ------------------------------------------------------------------
	GameState.party = [GameState.create_creature("kindlony", 72)]
	GameState.set_flag("battle_tutorial_complete", true)
	var elite_ctx := SyndicateStoryDirector.build_raid_grunt_battle_context("grunt_caldera_elite_a")
	GameState.pending_battle_context = elite_ctx.duplicate(true)
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	add_child(arena)
	for _f in range(6):
		await get_tree().process_frame
	var arena_ok := (
		is_instance_valid(arena.enemy_battler)
		and arena.enemy_battler.species_id == "klinklang"
		and arena.enemy_battler.level == 64
		and arena.enemy_battler.moves.size() == 4
	)
	arena.queue_free()
	await get_tree().process_frame
	_check(arena_ok, "Live BattleArena boots Act 3 Society Core Guard (Klinklang Lv.64 + 4 verified moves)")

	print("======================================================================")
	print("SOCIETY VILLAIN OVERHAUL SUMMARY: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
