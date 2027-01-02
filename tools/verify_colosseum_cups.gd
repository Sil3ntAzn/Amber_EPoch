extends Node

# Exercise the real result handoff with a fresh desk on each side of a battle.
const SAVE := "user://qa_cup_bracket.json"
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func play_round(draft: bool, stage: int, won: bool, format_id := "singles_1v1") -> void:
	var desk := BattleTowerManager.new()
	var lead := str(GameState.party[0].uid)
	var bp := GameState.battle_points
	var ctx := desk.enter_cup_round(draft, format_id)
	desk.free()
	check(ctx.get("tournament_round") == stage, "Unexpected match")
	if ctx.is_empty():
		return
	check(ctx.get("overworld_weather") == "clear" and ctx.has("gym_trial_id"), "Indoor tournament court")
	if draft:
		check(GameState.party.size() == stage and ctx.party_roster.size() == stage, "Draft size")
		if stage > 1:
			check(GameState.party[0].species_id == "pyrodon" and GameState.party[1].species_id == "trilobug", "Recruit and evolution")
	GameState.resolve_battle_exit("win" if won else "loss", ctx, false)
	check(GameState.party.size() == 4 and str(GameState.party[0].uid) == lead and GameState.party[0].level == 85, "Original party restored")
	check(not GameState.is_tower_run_active and GameState.tower_party_backup.is_empty(), "No rental leaked")
	var expected := bp + (int(ctx.bp_reward) if won else 0)
	check(GameState.battle_points == expected, "Wrong BP payout")
	GameState.resolve_battle_exit("win", ctx, false)
	check(GameState.battle_points == expected, "Duplicate reward")


func _ready() -> void:
	await get_tree().process_frame
	GameState.reset_for_new_game(false)
	GameState.select_starter("kindlony", false)
	GameState.party.clear()
	for id in ["finnyx", "cycylo", "ankylith", "velorix"]:
		GameState.party.append(GameState.create_creature(id, 85))
	var draft := BattleTowerManager.new()
	var match_ctx := draft.enter_cup_round(true, "doubles_2v2", "finnyx")
	check(GameState.party[0].species_id == "finnyx" and not match_ctx.is_doubles, "Chosen starter and solo opener")
	GameState.resolve_battle_exit("loss", match_ctx, false)
	draft.free()
	play_round(false, 1, true)
	play_round(true, 1, true)
	play_round(false, 1, true, "doubles_2v2")
	check(GameState.save_game(SAVE), "Save cup")
	GameState.reset_for_new_game(false, SAVE)
	check(GameState.cup_brackets.is_empty(), "Bracket carried into another game")
	check(GameState.load_game(SAVE), "Reload cup")
	play_round(false, 2, false, "doubles_2v2")
	play_round(false, 1, false, "doubles_2v2")
	for stage in [2, 3]:
		play_round(true, stage, true)
		play_round(false, stage, true)
	check(GameState.warden_cups_won == 2 and GameState.cup_brackets.is_empty(), "Cup result or reset")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("COLOSSEUM CUPS   %d failures" % failures)
	get_tree().quit(1 if failures else 0)
