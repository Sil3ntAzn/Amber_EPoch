extends Node

var failures := 0
var checks := 0


func _ready() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("[FAIL] ", label)


func _run() -> void:
	var save := GameState.to_save_dict()
	save.erase("cast_revision")
	save["rival_name"] = "Vex"
	save["active_quests"] = {
		"msq_act1_fuse_crucible": {"stage": 1, "progress": 1, "objective": "Team up with Rival Vex."},
		"unknown": {"objective": "Keep this."}
	}
	GameState.from_save_dict(save.duplicate(true))
	_check(GameState.get_rival_name() == "Rory", "Old default rival")
	var journal: Dictionary = GameState.active_quests.msq_act1_fuse_crucible
	_check(journal.progress == 1 and journal.stage == 1 and journal.objective.contains("Rory"), "Old journal refresh")
	_check(GameState.active_quests.unknown.objective == "Keep this.", "Unknown objectives survive")
	save["rival_name"] = "Juniper"
	GameState.from_save_dict(save.duplicate(true))
	_check(GameState.format_story_text("Rory RORY rival_vex") == "Juniper JUNIPER rival_vex", "Personalized dialogue and stable IDs")
	GameState.set_rival_name("Vex")
	GameState.from_save_dict(GameState.to_save_dict())
	_check(GameState.get_rival_name() == "Vex", "Deliberate choice on a new save")
	for label in ["Professor Arthur von Valencius", "Rory", "Dr. Florence March", "Dr. Bonnie Webb"]:
		var id := CharacterArchetypeRegistry.resolve_archetype_id(label)
		print(label, " => ", id)
		_check(not id.is_empty(), "Portrait for " + label)
	var trios := TriCoreRegistry.get_all_trios()
	print("Trio count ", trios.size())
	for trio in trios:
		var calc := GameState.compute_triple_fusion_stats(trio.species, 50)
		_check(calc.get("ok", false) and calc.types.size() <= 2 and not calc.ability_pool.is_empty() and calc.moves.size() in range(1, 5), trio.display_name)
	var signatures := {}
	for id in TriCoreRegistry.get_all_ten_triple_boss_ids():
		var data: Dictionary = TripleFusionBossController.BOSS_TEMPLATES[id]
		var move := str(data.tri_convergence_move)
		_check(MoveDatabase.has_move(move), "Registered convergence for " + id + " / " + move)
		signatures[move] = true
	_check(signatures.size() == 10, "Distinct convergence per guardian")
	var a := GameState.create_creature("kindlony", 24)
	var b := GameState.create_creature("finnyx", 5)
	var c := GameState.create_creature("cycylo", 5)
	a.moves = ["fire_blast", "ember"]
	b.moves = ["water_gun"]
	c.moves = ["vine_whip"]
	var ids := ["kindlony", "finnyx", "cycylo"]
	var picks := ["fire_blast", "psychic", "water_gun"]
	var calc := GameState.compute_triple_fusion_stats(ids, 11, [a, b, c])
	_check(not calc.move_pool.has("fire_blast") and calc.move_pool.has("water_gun"), "Level cap in preview")
	var direct := FusionSystem.splice_trio_monsters(a, b, c, picks)
	_check(not direct.moves.has("fire_blast") and direct.moves.has("water_gun") and not direct.moves.has("psychic"), "Direct fusion move selection")
	var anomaly := c.duplicate(true)
	anomaly["anomaly_variant"] = "PRIMAL_RIFT"
	var anomalous := FusionSystem.splice_trio_monsters(a, b, anomaly)
	_check(not anomalous.move_pool.has("temporal_rift"), "Anomaly respects level cap")
	GameState.party = [a, b, c]
	GameState.defeated_triple_bosses[TriCoreRegistry.resolve_triple_fusion_id(ids)] = true
	var fused := GameState.fuse_triple_party_members([0, 1, 2], picks, "", "", false, false)
	_check(fused.get("ok", false) and GameState.party.size() == 1, "Party fusion")
	if GameState.party.size() == 1:
		var mon: Dictionary = GameState.party[0]
		print("Mixed levels produced Lv.", mon.level, " ", mon.moves)
		_check(mon.moves.has("water_gun") and not mon.moves.has("fire_blast") and not mon.moves.has("psychic"), "Level cap in party")
		var pool := GameState.get_creature_manageable_move_pool(mon)
		var learned: Array = pool.map(func(row: Dictionary): return row.move_id)
		_check(learned.has("leafage") and not learned.has("razor_leaf"), "Third parent's current learnset")
		GameState.set_flag("champion_cleared", true, false)
		GameState.award_party_exp(0, GameState.get_exp_for_next_level(11), false, true)
		_check(mon.level == 12 and mon.learned_moves.has("razor_leaf"), "Third parent contributes through XP")
		var older := mon.duplicate(true)
		older.learned_moves = []
		older.learned_move_history = []
		var later := GameState.get_creature_manageable_move_pool(older)
		_check(later.any(func(row: Dictionary): return row.move_id == "razor_leaf"), "Cycylo contributes Razor Leaf at Lv.12")
		GameState._unfuse_triple_party_member(0, false)
		_check(GameState.party.size() == 3 and GameState.party[0].moves.has("fire_blast"), "Reversible parent moves")
	GameState.reset_new_game()
	QuestManager.start_quest("msq_act1_sparkcrag_caverns", false)
	QuestManager.set_quest_progress("msq_act1_sparkcrag_caverns", 1, 1, false)
	QuestManager.complete_quest("msq_act1_fuse_crucible", false)
	_check(GameState.active_quests.msq_act1_sparkcrag_caverns.progress == 1, "Lab preserves the existing cavern objective")
	_check(WorldProgression._has_story_event("act2_fuse_crucible_cleared"), "Crucible job follows the rescue")
	_check(not WorldProgression._has_story_event("act2_admin_korr_base_defeated"), "Cavern entrance alone gives no credit")
	QuestManager.complete_quest("msq_act1_sparkcrag_caverns", false)
	_check(QuestManager.is_quest_active("msq_act2_drakeperch_spire"), "Cavern handoff opens the spire objective")
	_check(WorldProgression._has_story_event("act2_admin_korr_base_defeated"), "Angus victory earns board credit")
	QuestManager.complete_quest("msq_act2_ashcradle_foundry", false)
	QuestManager.complete_quest("msq_act2_drakeperch_spire", false)
	_check(not QuestManager.is_quest_active("msq_act2_ashcradle_foundry"), "Completed destinations stay closed")
	print("CAST/TRIOS SUMMARY ", checks, " checks, ", failures, " failures")
	get_tree().quit(1 if failures else 0)
