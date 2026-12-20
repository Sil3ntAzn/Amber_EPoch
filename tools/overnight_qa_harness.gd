extends Node

## Unattended Overnight Stress, Balance & Resource Hygiene Harness
## (res://tools/overnight_qa_harness.gd)
## Runs:
##   1. Save/Load Round-Trip Stress Test (berry_plots, honey_trees, missions,
##      world_time_hours, current_weather, custom nicknames, 2-move Lv.5 starter kits)
##   2. 50-Match Headless PB Ranked 1v1 AI Balance Simulation (--fixed-fps 60)
##      across 3 starters, 5 Honey-Tree exclusives & 3 Weather exclusives
##   3. Repeated Scene-Transition Orphan Node & Resource Leak Audit
##      (Basalt Haven <-> Med-Bay 1F <-> Med-Bay 2F <-> Battle Arena)

const REPORT_PATH: String = "res://_visual_check/overnight_headless_report.json"
const TMP_SAVE_PATH: String = "user://_overnight_save_roundtrip.json"
const SIM_DT: float = 1.0 / 60.0
const MAX_MATCH_SEC: float = 90.0

const SIM_ROSTER: Array[String] = [
	# 3 Starters
	"kindlony", "finnyx", "cycylo",
	# 5 Honey-Tree Exclusives
	"amberglow", "nectaraptor", "resinmaw", "cycadwing", "gildodon",
	# 3 Weather Exclusives
	"ashenmaw", "monsoodon", "fulgurops",
]

var _report: Dictionary = {
	"save_load_roundtrip": {},
	"pb_ranked_sim": {},
	"orphan_leak_audit": {},
	"overall_passed": false,
	"errors": [],
}


func _ready() -> void:
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_visual_check"))
	call_deferred("_run_all")


func _tick(frames: int = 3) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _run_all() -> void:
	print("[OVERNIGHT] Starting unattended Save/Load, 50-Match AI Sim & Orphan Leak Suite...")
	var sl_ok := await _run_save_load_roundtrip()
	var sim_ok := await _run_50_match_balance_sim()
	var leak_ok := await _run_orphan_leak_audit()

	_report["overall_passed"] = sl_ok and sim_ok and leak_ok
	var abs_out := ProjectSettings.globalize_path(REPORT_PATH)
	var f := FileAccess.open(abs_out, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_report, "  ") + "\n")
		f.close()

	print("[OVERNIGHT] Report saved -> %s" % abs_out)
	print("[OVERNIGHT] SUMMARY: save_load=%s | pb_sim=%s | orphan_audit=%s | overall=%s" % [
		str(sl_ok), str(sim_ok), str(leak_ok), str(_report["overall_passed"])
	])
	get_tree().quit(0 if bool(_report["overall_passed"]) else 1)


# ==============================================================================
# 1. Save/Load Round-Trip Stress Test
# ==============================================================================

func _run_save_load_roundtrip() -> bool:
	print("[OVERNIGHT][1/3] Running Save/Load Round-Trip Stress Test...")
	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	if MissionManager != null:
		MissionManager.reset_all_missions()

	# Populate persistent state across every new subsystem
	GameState.trainer_name = "AURORA"
	GameState.player_starter_id = "kindlony"
	GameState.set_flag(GameState.StoryFlags.HAS_STARTER, true, false)
	GameState.bag["oran_sap_berry"] = 5
	GameState.bag["amber_sitrus_berry"] = 3
	GameState.bag["rich_volcanic_mulch"] = 3
	GameState.bag["sweet_amber_honey"] = 3
	GameState.bag["spiced_honey_bait"] = 2

	# 1a. Lv. 5 2-move starter kit + custom nicknames on party & AmberBox via rename_creature()
	var starter5 := GameState.create_creature("kindlony", 5)
	var fin12 := GameState.create_creature("finnyx", 12)
	var cyc10 := GameState.create_creature("cycylo", 10)
	GameState.party = [starter5, fin12]
	GameState.storage_box = [cyc10]
	GameState.rename_creature(0, "PyroFang", false, false)
	GameState.rename_creature(1, "TideFin", false, false)
	GameState.rename_creature(0, "FernWing", true, false)
	GameState.party_changed.emit()

	# 1b. Berry plots (planted + watered + mulched)
	GameState.plant_berry_in_plot("basalt_soil_1", "oran_sap_berry", false, true)
	if GameState.berry_plots.has("basalt_soil_1"):
		GameState.berry_plots["basalt_soil_1"]["is_watered"] = true
		GameState.berry_plots["basalt_soil_1"]["watered_stages"] = 2
		GameState.berry_plots["basalt_soil_1"]["stage"] = 3
	GameState.plant_berry_in_plot("route1_soil_2", "amber_sitrus_berry", false, false)

	# 1c. Honey trees (slathered with sweet_amber_honey + spiced_honey_bait)
	GameState.slather_honey_tree("basalt_honey_1", "sweet_amber_honey", "basalt_haven", false)
	GameState.slather_honey_tree("route1_honey_2", "spiced_honey_bait", "route_1", false)
	if GameState.honey_trees.has("route1_honey_2"):
		GameState.honey_trees["route1_honey_2"]["state"] = GameState.HoneyTreeState.ATTRACTED

	# 1d. Missions (active + completed + milestones + progress)
	if MissionManager != null:
		MissionManager.accept_mission("basalt_harvest", false)
		GameState.missions["progress"]["basalt_harvest"] = 3
		GameState.missions["completed_ids"] = ["amber_sample_run", "route1_scout"]
		GameState.missions["total_completed_count"] = 2
		GameState.missions["claimed_milestones"] = [3]

	# 1e. Day/Night world_time_hours + Dynamic Weather
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(21.75, true)
	else:
		GameState.world_time_hours = 21.75
	if WeatherManager != null:
		WeatherManager.set_weather("amber_storm", true)
	else:
		GameState.current_weather = "amber_storm"

	# Save -> Wipe to defaults -> Reload!
	var saved_ok := GameState.save_game(TMP_SAVE_PATH)

	GameState.reset_for_new_game(false, TMP_SAVE_PATH)
	if MissionManager != null:
		MissionManager.reset_all_missions()
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	GameState.party.clear()
	GameState.storage_box.clear()
	GameState.berry_plots.clear()
	GameState.honey_trees.clear()

	var loaded_ok := GameState.load_game(TMP_SAVE_PATH)

	# Verify every single persistent field!
	var checks: Dictionary = {}
	checks["save_and_load_ok"] = saved_ok and loaded_ok
	checks["berry_plots_survived"] = (
		GameState.berry_plots.has("basalt_soil_1")
		and str(GameState.berry_plots["basalt_soil_1"].get("berry_id", "")) == "oran_sap_berry"
		and bool(GameState.berry_plots["basalt_soil_1"].get("mulched", false))
		and bool(GameState.berry_plots["basalt_soil_1"].get("is_watered", false))
		and int(GameState.berry_plots["basalt_soil_1"].get("stage", 0)) == 3
		and GameState.berry_plots.has("route1_soil_2")
	)
	checks["honey_trees_survived"] = (
		GameState.honey_trees.has("basalt_honey_1")
		and str(GameState.honey_trees["basalt_honey_1"].get("bait_id", "")) == "sweet_amber_honey"
		and GameState.honey_trees.has("route1_honey_2")
		and str(GameState.honey_trees["route1_honey_2"].get("bait_id", "")) == "spiced_honey_bait"
		and int(GameState.honey_trees["route1_honey_2"].get("state", -1)) == GameState.HoneyTreeState.ATTRACTED
	)
	var m_active: Array = GameState.missions.get("active", []) as Array
	var m_comp: Array = GameState.missions.get("completed_ids", []) as Array
	var m_claim: Array = GameState.missions.get("claimed_milestones", []) as Array
	var m_prog: Dictionary = GameState.missions.get("progress", {}) as Dictionary
	checks["missions_survived"] = (
		m_active.has("basalt_harvest")
		and int(m_prog.get("basalt_harvest", 0)) == 3
		and m_comp.has("amber_sample_run") and m_comp.has("route1_scout")
		and int(GameState.missions.get("total_completed_count", 0)) == 2
		and m_claim.has(3)
	)
	checks["world_time_hours_survived"] = is_equal_approx(GameState.world_time_hours, 21.75)
	checks["current_weather_survived"] = GameState.current_weather == "amber_storm"

	var p0: Dictionary = GameState.party[0] if GameState.party.size() >= 1 else {}
	var p1: Dictionary = GameState.party[1] if GameState.party.size() >= 2 else {}
	var b0: Dictionary = GameState.storage_box[0] if GameState.storage_box.size() >= 1 else {}
	var p0_moves: Array = p0.get("moves", []) as Array
	checks["nicknames_survived"] = (
		str(p0.get("nickname", "")) == "PyroFang"
		and str(p1.get("nickname", "")) == "TideFin"
		and str(b0.get("nickname", "")) == "FernWing"
	)
	checks["lv5_two_move_starter_survived"] = (
		int(p0.get("level", 0)) == 5
		and p0_moves.size() == 2
		and str(p0_moves[0]) == "scratch"
		and str(p0_moves[1]) == "growl"
	)

	var abs_tmp := ProjectSettings.globalize_path(TMP_SAVE_PATH)
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)

	var all_pass := true
	for k in checks.keys():
		if not bool(checks[k]):
			all_pass = false
			(_report["errors"] as Array).append("Save/Load check failed: %s" % str(k))
	_report["save_load_roundtrip"] = { "passed": all_pass, "checks": checks }
	print("[OVERNIGHT][1/3] Save/Load Round-Trip: %s (%s)" % ["PASS" if all_pass else "FAIL", str(checks)])
	return all_pass


# ==============================================================================
# 2. 50-Match Headless PB Ranked 1v1 AI Balance Simulation
# ==============================================================================

func _run_50_match_balance_sim() -> bool:
	print("[OVERNIGHT][2/3] Running 50-Match Headless PB Ranked 1v1 AI Balance Simulation...")
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	GameState.active_battle_overworld_weather = "clear"

	var stats: Dictionary = {}
	for sp in SIM_ROSTER:
		stats[sp] = {
			"species_id": sp,
			"matches": 0,
			"wins": 0,
			"losses": 0,
			"timeouts": 0,
			"total_dur_sec": 0.0,
			"moves_fired": 0,
		}

	# Deterministic 50-match schedule covering all 11 species evenly across 9-10 bouts each
	var matchups: Array[Array] = []
	var n := SIM_ROSTER.size()
	var step_offsets: Array[int] = [1, 2, 3, 4, 5]
	for off in step_offsets:
		for i in range(n):
			if matchups.size() >= 50:
				break
			var a := SIM_ROSTER[i]
			var b := SIM_ROSTER[(i + off) % n]
			if (matchups.size() % 2) == 1:
				matchups.append([b, a])
			else:
				matchups.append([a, b])

	var null_move_errors: int = 0
	var broken_cd_errors: int = 0
	var stall_incidents: int = 0
	var total_moves_fired: int = 0
	var total_dur_all: float = 0.0

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	for m_idx in range(matchups.size()):
		var sp_p: String = str(matchups[m_idx][0])
		var sp_e: String = str(matchups[m_idx][1])

		GameState.party.clear()
		var p_mon := GameState.create_creature(sp_p, 25)
		GameState.party.append(p_mon)
		GameState.party_changed.emit()

		GameState.pending_battle_context = {
			"mode": "trainer",
			"simulated": true,
			"habitat_id": "route_1",
			"trainer_id": "overnight_sim_%d" % m_idx,
			"trainer_name": "Sim Opponent",
			"party_roster": [GameState.create_creature(sp_e, 25)],
		}
		var arena := arena_ps.instantiate() as ArenaBattleScene
		arena.blackout_perform_scene_change = false
		arena.enable_stun_to_catch = false
		add_child(arena)
		await _tick(3)

		var eng := arena.pb_engine
		var p_b := arena.player_battler
		var e_b := arena.enemy_battler
		if not is_instance_valid(eng) or not is_instance_valid(p_b) or not is_instance_valid(e_b):
			(_report["errors"] as Array).append("Match %d (%s vs %s): missing engine/battler" % [m_idx, sp_p, sp_e])
			arena.queue_free()
			await _tick(1)
			continue

		eng.set_control_mode(PBRankedArenaEngine.ControlMode.AUTO)
		eng.set_auto_attacks_enabled(true)

		# Verify non-empty, non-null movesets on both battlers
		if p_b.moves.is_empty() or e_b.moves.is_empty():
			null_move_errors += 1
		for mv in p_b.moves:
			if mv == null or str(mv.move_id).is_empty():
				null_move_errors += 1
		for mv in e_b.moves:
			if mv == null or str(mv.move_id).is_empty():
				null_move_errors += 1

		var match_moves: Array[int] = [0, 0] # [player, enemy]
		var last_act_t: Array[float] = [0.0, 0.0]
		var sim_t_ref: Array[float] = [0.0]
		eng.move_launched.connect(func(is_p: bool, mv: MoveVFXData, _k: String, _o: Vector2, _d: Vector2) -> void:
			if mv == null:
				null_move_errors += 1
				return
			if is_p:
				match_moves[0] += 1
				last_act_t[0] = sim_t_ref[0]
			else:
				match_moves[1] += 1
				last_act_t[1] = sim_t_ref[0]
		)

		var prev_p_pos := eng.player_pos
		var prev_e_pos := eng.enemy_pos
		var p_stalled := false
		var e_stalled := false
		var steps := 0
		var max_steps := int(MAX_MATCH_SEC / SIM_DT)

		while steps < max_steps and not arena._battle_over and p_b.hp > 0 and e_b.hp > 0:
			sim_t_ref[0] += SIM_DT
			p_b._physics_process(SIM_DT)
			e_b._physics_process(SIM_DT)
			eng.step(SIM_DT, Vector2.ZERO)
			steps += 1

			# Every 30 sim ticks (0.5s), check cooldown hygiene & AI activity
			if (steps % 30) == 0:
				for b_chk in [p_b, e_b]:
					for mv_k in b_chk._move_cooldowns.keys():
						var cd_v := float(b_chk._move_cooldowns[mv_k])
						if is_nan(cd_v) or is_inf(cd_v) or cd_v < -0.05 or cd_v > 35.0:
							broken_cd_errors += 1
				if eng.player_pos.distance_to(prev_p_pos) > 0.15:
					last_act_t[0] = maxf(last_act_t[0], sim_t_ref[0] - 2.0)
					prev_p_pos = eng.player_pos
				if eng.enemy_pos.distance_to(prev_e_pos) > 0.15:
					last_act_t[1] = maxf(last_act_t[1], sim_t_ref[0] - 2.0)
					prev_e_pos = eng.enemy_pos
				if sim_t_ref[0] - last_act_t[0] > 12.0:
					p_stalled = true
				if sim_t_ref[0] - last_act_t[1] > 12.0:
					e_stalled = true

		if p_stalled:
			stall_incidents += 1
		if e_stalled:
			stall_incidents += 1

		var dur: float = sim_t_ref[0]
		total_dur_all += dur
		total_moves_fired += match_moves[0] + match_moves[1]

		var st_p: Dictionary = stats[sp_p] as Dictionary
		var st_e: Dictionary = stats[sp_e] as Dictionary
		st_p["matches"] = int(st_p["matches"]) + 1
		st_e["matches"] = int(st_e["matches"]) + 1
		st_p["total_dur_sec"] = float(st_p["total_dur_sec"]) + dur
		st_e["total_dur_sec"] = float(st_e["total_dur_sec"]) + dur
		st_p["moves_fired"] = int(st_p["moves_fired"]) + match_moves[0]
		st_e["moves_fired"] = int(st_e["moves_fired"]) + match_moves[1]

		var p_ratio := float(maxi(0, p_b.hp)) / float(maxi(1, p_b.max_hp))
		var e_ratio := float(maxi(0, e_b.hp)) / float(maxi(1, e_b.max_hp))
		if p_b.hp > 0 and e_b.hp <= 0:
			st_p["wins"] = int(st_p["wins"]) + 1
			st_e["losses"] = int(st_e["losses"]) + 1
		elif e_b.hp > 0 and p_b.hp <= 0:
			st_e["wins"] = int(st_e["wins"]) + 1
			st_p["losses"] = int(st_p["losses"]) + 1
		elif p_ratio > e_ratio:
			st_p["wins"] = int(st_p["wins"]) + 1
			st_e["losses"] = int(st_e["losses"]) + 1
			st_p["timeouts"] = int(st_p["timeouts"]) + 1
			st_e["timeouts"] = int(st_e["timeouts"]) + 1
		elif e_ratio > p_ratio:
			st_e["wins"] = int(st_e["wins"]) + 1
			st_p["losses"] = int(st_p["losses"]) + 1
			st_p["timeouts"] = int(st_p["timeouts"]) + 1
			st_e["timeouts"] = int(st_e["timeouts"]) + 1
		else:
			st_p["timeouts"] = int(st_p["timeouts"]) + 1
			st_e["timeouts"] = int(st_e["timeouts"]) + 1

		arena.queue_free()
		await _tick(1)

	var per_species_summary: Array[Dictionary] = []
	for sp in SIM_ROSTER:
		var sd: Dictionary = stats[sp] as Dictionary
		var m_cnt := maxi(1, int(sd["matches"]))
		var wr := roundf((float(sd["wins"]) / float(m_cnt)) * 1000.0) / 10.0
		var avg_d := roundf((float(sd["total_dur_sec"]) / float(m_cnt)) * 100.0) / 100.0
		per_species_summary.append({
			"species_id": sp,
			"matches": int(sd["matches"]),
			"wins": int(sd["wins"]),
			"losses": int(sd["losses"]),
			"timeouts": int(sd["timeouts"]),
			"win_rate_pct": wr,
			"avg_duration_sec": avg_d,
			"moves_fired": int(sd["moves_fired"]),
		})

	var sim_ok := (null_move_errors == 0 and broken_cd_errors == 0 and stall_incidents == 0 and total_moves_fired >= 200)
	if not sim_ok:
		(_report["errors"] as Array).append(
			"PB Ranked Sim anomalies: null_moves=%d broken_cd=%d stalls=%d moves_fired=%d" % [
				null_move_errors, broken_cd_errors, stall_incidents, total_moves_fired
			]
		)

	_report["pb_ranked_sim"] = {
		"passed": sim_ok,
		"matches_run": matchups.size(),
		"avg_match_duration_sec": roundf((total_dur_all / float(maxi(1, matchups.size()))) * 100.0) / 100.0,
		"total_moves_fired": total_moves_fired,
		"null_move_errors": null_move_errors,
		"broken_cd_errors": broken_cd_errors,
		"stall_incidents": stall_incidents,
		"species_table": per_species_summary,
	}
	print("[OVERNIGHT][2/3] 50-Match Sim: %s | avg_dur=%.2fs | moves=%d | null=%d cd=%d stalls=%d" % [
		"PASS" if sim_ok else "FAIL",
		float(_report["pb_ranked_sim"]["avg_match_duration_sec"]),
		total_moves_fired, null_move_errors, broken_cd_errors, stall_incidents
	])
	return sim_ok


# ==============================================================================
# 3. Repeated Scene-Transition Orphan Node & Leak Audit
# ==============================================================================

func _run_orphan_leak_audit() -> bool:
	print("[OVERNIGHT][3/3] Running Repeated Scene-Transition Orphan Node Audit...")
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 12))
	GameState.party_changed.emit()

	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var m1_ps := load("res://overworld/interiors/med_bay_interior.tscn") as PackedScene
	var m2_ps := load("res://overworld/interiors/medbay_2f.tscn") as PackedScene
	var ar_ps := load("res://scenes/arena_battle.tscn") as PackedScene

	await _tick(4)
	var baseline_orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var baseline_nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var cycle_orphans: Array[int] = []
	var cycle_nodes: Array[int] = []

	for cyc in range(3):
		var bh := bh_ps.instantiate()
		add_child(bh)
		await _tick(4)
		bh.queue_free()
		await _tick(3)

		var m1 := m1_ps.instantiate()
		add_child(m1)
		await _tick(4)
		m1.queue_free()
		await _tick(3)

		var m2 := m2_ps.instantiate()
		add_child(m2)
		await _tick(4)
		m2.queue_free()
		await _tick(3)

		GameState.pending_battle_context = { "mode": "wild", "simulated": true, "habitat_id": "route_1", "species_id": "finnyx", "level": 10 }
		var ar := ar_ps.instantiate() as ArenaBattleScene
		ar.blackout_perform_scene_change = false
		ar.enable_stun_to_catch = false
		add_child(ar)
		await _tick(4)
		ar.queue_free()
		await _tick(4)

		cycle_orphans.append(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
		cycle_nodes.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))

	var orphan_growth_c1_to_c3: int = cycle_orphans[2] - cycle_orphans[0]
	var node_growth_c1_to_c3: int = cycle_nodes[2] - cycle_nodes[0]
	var leak_ok := orphan_growth_c1_to_c3 <= 0 and node_growth_c1_to_c3 <= 2
	if not leak_ok:
		(_report["errors"] as Array).append(
			"Scene transition leak detected: orphan_growth=%d node_growth=%d (cycles=%s)" % [
				orphan_growth_c1_to_c3, node_growth_c1_to_c3, str(cycle_orphans)
			]
		)

	_report["orphan_leak_audit"] = {
		"passed": leak_ok,
		"baseline_orphans": baseline_orphans,
		"baseline_nodes": baseline_nodes,
		"cycle_orphans": cycle_orphans,
		"cycle_nodes": cycle_nodes,
		"orphan_growth_c1_to_c3": orphan_growth_c1_to_c3,
		"node_growth_c1_to_c3": node_growth_c1_to_c3,
	}
	print("[OVERNIGHT][3/3] Orphan Leak Audit: %s | baseline_orphans=%d | cycles=%s | growth=%d" % [
		"PASS" if leak_ok else "FAIL", baseline_orphans, str(cycle_orphans), orphan_growth_c1_to_c3
	])
	return leak_ok
