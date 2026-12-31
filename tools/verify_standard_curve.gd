extends Node
## Run with an isolated QA profile, since this checks the real blackout flow.
var failures := 0


func verify(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	GameState.reset_new_game()
	var spark := MoveDatabase.get_move("spark_charge")
	verify(spark.power == 60 and spark.priority == 0, "Spark Charge must respect Speed")
	verify(spark.dash_telegraph_sec >= 0.3, "Spark Charge warning too short")
	var zone := HabitatEncounterTables.field_pool_id("basalt_caldera", "caldera_flats")
	verify(zone == "caldera_flats", "Caldera uses the route-specific level range")
	verify(HabitatEncounterTables.field_pool_id("basalt_caldera", "ashcradle") == "basalt_caldera", "Kilnwick keeps its original pool")
	for i in 64:
		var encounter := HabitatEncounterTables.roll_habitat_encounter(zone)
		verify(int(encounter.get("level", 0)) in range(14, 19), "First visit level out of bounds")
	for location in ["basalt_caldera", "fernhollow_camp"]:
		var ctx := {"habitat_id": location, "weather": GameState.Weather.SUN}
		FieldEffectManager.configure_gym(ctx, "trial_02_mirei")
		verify(ctx.weather == GameState.Weather.NONE and ctx.overworld_weather == "clear", "Outdoor weather in Volt Gym")
		verify(FieldEffectManager.begin_battle_field(ctx) == FieldEffectManager.FIELD_NONE, "Outdoor field in Volt Gym")
	var tiers := {"trial_01_taro": 0.0, "trial_02_mirei": 0.0, "trial_03_garrick": 50.0,
		"trial_04_soren": 50.0, "trial_05_yara": 100.0}
	for trial in tiers:
		verify(ApexWardenNPC.ace_entry_charge(trial, false, false) == tiers[trial], "First clear " + trial)
		verify(ApexWardenNPC.ace_entry_charge(trial, true, false) == 100.0, "Rematch " + trial)
		verify(ApexWardenNPC.ace_entry_charge(trial, false, true) == 100.0, "Hard " + trial)
	var battle := BattleController.new()
	battle.enemy_battler = ArenaBattler.new()
	battle.roster_xp_kind = "warden"
	var config := BalanceConfig.get_active()
	for id in ElementalTrialGym.GYM_GAMEPLAY_SPECS:
		var num := int(str(id).split("_")[1])
		if num < 4:
			continue
		var previous := 30 + 8 * (num - 4)
		var levels: Array[int] = []
		for trainer in ElementalTrialGym.GYM_GAMEPLAY_SPECS[id].trainers:
			for opponent in trainer.roster:
				levels.append(int(opponent.level))
		verify(levels.size() == 8 and levels.front() == previous and levels.back() == previous + 6, str(id))
		for idx in range(1, levels.size()):
			verify(levels[idx] - levels[idx - 1] in [0, 1], "Trainer jump in " + str(id))
	for gap in range(0, 10):
		var full := config.compute_scaled_recipient_xp(1000, 42, 42 - gap)
		var share := config.compute_scaled_recipient_xp(1000, 42, 42 - gap, true)
		verify(share <= full and share >= full * 0.5 - 1, "Share bounds at gap %d" % gap)
		if gap == 0:
			verify(share == 500, "Equal-level share")
		elif gap >= 6:
			verify(share >= full * 0.74, "Catch-up share")
	var last_reward := 1000
	for gap in range(1, 12):
		var smaller := config.compute_scaled_recipient_xp(1000, 42, 42 + gap)
		verify(smaller > 0 and smaller <= last_reward, "Weaker opponents at gap %d" % gap)
		last_reward = smaller
	for level in [14, 22, 30, 38, 46, 54, 62, 70, 78]:
		var cost := GameState.get_exp_for_next_level(level)
		var xp := config.compute_battle_base_xp(level, "trainer")
		verify(xp > cost * 0.58 and xp < cost * 0.85, "Trainer XP at %d" % level)
		verify(config.compute_battle_base_xp(level, "warden") > xp, "Warden XP at %d" % level)
	battle.base_exp_reward = config.compute_battle_base_xp(10, "warden")
	for lv in [10, 12, 11]:
		battle.enemy_battler.level = lv
		verify(battle.victory_exp() == config.compute_battle_base_xp(lv, "warden"), "XP per KO at level %d" % lv)
	verify(battle.victory_exp(0) == 0, "Zero XP override")
	battle.is_simulated_bout = true
	battle.base_exp_reward = 0
	verify(battle.victory_exp() == 0, "Simulated reward")
	battle.enemy_battler.free()
	battle.free()
	var lab := ValenciusLabInterior.new()
	var gate := RivalVexOverworldEncounter.new()
	gate.encounter_mode = "basalt_departure_battle"
	var route := Route1RivalVexEncounter.new()
	var pairs := {
		"finnyx": ["cycylo", "pound", "leer", "leafage"],
		"kindlony": ["finnyx", "tackle", "tail_whip", "water_gun"],
		"cycylo": ["kindlony", "scratch", "growl", "ember"]
	}
	for starter in pairs:
		GameState.party.clear()
		GameState.select_starter(starter, false)
		var expected: Array = pairs[starter]
		for context in [lab.build_rival_first_battle_context(), gate.build_battle_context()]:
			var ace: Dictionary = context.party_roster[0]
			GameState.tier_opponent_moves(ace)
			verify(ace.species_id == expected[0] and ace.level == 5, "Opening counter for " + starter)
			verify(ace.moves == expected.slice(1, 3), "Tutorial moves for " + starter + ": " + str(ace.moves))
		var rival: Dictionary = route.build_battle_context().party_roster[0]
		GameState.tier_opponent_moves(rival)
		verify(rival.level == 7 and expected[3] in rival.moves, "Route 1 counter for " + starter)
	var funds := GameState.wallet
	GameState.party[0].hp = 0
	var result := GameState.handle_party_blackout(lab.build_rival_first_battle_context(), false, 0.01)
	verify(result.get("fee_deducted", -1) == 0 and GameState.wallet == funds, "Practice loss charged a fee")
	verify(not GameState.is_trainer_defeated("rival_vex_lab_first"), "Practice loss recorded as a win")
	verify(bool(GameState.get_flag(GameState.StoryFlags.ACT1_VEX_TOWN_BATTLE_DONE, false)), "Repeated town battle")
	GameState.cleared_apex_trials.assign(["trial_01_taro", "t2", "t3", "t4", "t5", "t6", "t7", "t8"])
	GameState.set_flag(GameState.StoryFlags.ACT2_VESPERA_REVEAL_SEEN, true, false)
	GameState.current_zone_id = "caldera_flats"
	verify(GameState.get_active_story_marker().get("zone_id") == "amberlink_hub", "Travel from Galvona after eight badges")
	GameState.current_zone_id = "storm_glass_lattice"
	verify("mosaic" in GameState.get_active_story_marker().get("detail", ""), "Local directions to March")
	GameState.set_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, true, false)
	verify(GameState.get_active_story_marker().get("zone_id") == "geyserwind_hall", "League after March")
	for i in 90:
		await get_tree().process_frame
	lab.free()
	route.free()
	gate.free()
	print("Standard curve failures: ", failures)
	get_tree().quit(int(failures > 0))
