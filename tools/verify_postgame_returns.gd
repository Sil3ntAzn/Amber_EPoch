extends Node

var checks := 0
var failed := 0

func check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failed += 1
		push_error("FAIL " + label)


func _ready() -> void:
	await get_tree().process_frame
	var hall := preload("res://scenes/pois/HearthstoneMessHall.tscn").instantiate() as HearthstoneMessHall
	add_child(hall)
	var guest := hall.challenge_daily_guest(1, false).duplicate(true)
	var before := int(GameState.bag.get(guest.reward_relic_id, 0))
	GameState.resolve_battle_exit("flee", guest, false)
	check(QuestManager.feast_wins().is_empty(), "leaving counts as no win")
	for slot in [1, 1, 0]:
		GameState.resolve_battle_exit("win", hall.challenge_daily_guest(slot, false), false)
	check(int(GameState.bag.get(guest.reward_relic_id, 0)) == before + 1, "one relic")
	check(QuestManager.feast_wins().size() == 2 and not QuestManager.is_quest_completed("side_hearthstone_mess_hall"), "two seats cleared")
	GameState.resolve_battle_exit("win", hall.challenge_daily_guest(2, false), false)
	check(QuestManager.is_quest_completed("side_hearthstone_mess_hall"), "third seat completes Feast")
	QuestManager.advance_save_day()
	check(QuestManager.feast_wins().is_empty(), "menu rotates")
	hall.queue_free()
	await get_tree().process_frame
	var pit := preload("res://scenes/pois/ProvingPitRental.tscn").instantiate() as ProvingPitRental
	add_child(pit)
	for slot in 3:
		pit.toggle_draft_pick(slot)
	var match1 := pit.confirm_draft_team(false)
	var bp := GameState.battle_points
	GameState.resolve_battle_exit("win", match1.battle_context, false)
	pit.resume_exchange(GameState.pending_rental_exchange)
	pit.open_rental_draft_ui()
	check(pit.current_streak == 1 and pit.draft_pool.size() == 6, "exchange populated")
	pit.toggle_draft_pick(1)
	pit.toggle_draft_pick(2)
	pit.toggle_draft_pick(3)
	pit.toggle_draft_pick(4)
	check(pit.selected_indices.size() == 2, "reject second swap")
	pit.toggle_draft_pick(2)
	var match2 := pit.confirm_draft_team(false)
	check(match2.team[1].species_id == "fulgurops" and match2.battle_context.party_roster[0].species_id == "flygon", "next round")
	GameState.resolve_battle_exit("win", match2.battle_context, false)
	check(GameState.battle_points == bp + 24 and GameState.factory_best_streak == 2, "exactly 12 BP per battle")
	pit.queue_free()
	await get_tree().process_frame
	GameState.party = [GameState.create_creature("fulgurops", 44)]
	var press := InputEventKey.new()
	press.pressed = true
	press.keycode = KEY_L
	for path in ["landmarks/SparkcragCaverns", "landmarks/AshcradleFoundry", "landmarks/RimwatchAscent", "pois/GildedAnomalyOutskirts"]:
		var station = load("res://scenes/" + path + ".tscn").instantiate()
		add_child(station)
		if path.begins_with("pois"):
			station._unhandled_input(press)
			check(not station.amber_lift.is_unlocked, "no early Pteros skip")
			station.close_dialogue()
			GameState.mark_zone_visited("drakeperch", false)
		station._unhandled_input(press)
		check(station.amber_lift.is_unlocked, path)
		check(station.amber_lift.destination_scene_path.get_file().get_basename() == station.amber_lift.destination_zone_id, path + " destination")
		station.queue_free()
		await get_tree().process_frame
	check(QuestManager.is_quest_completed("side_dormant_amber_lifts"), "four lifts")
	print("SUMMARY postgame returns ", checks, " checks, ", failed, " failed")
	get_tree().quit(failed)
