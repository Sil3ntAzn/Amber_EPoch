extends Node
const Kit = preload("res://ui/field_kit.gd")
var errors := 0
func _ready() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		printerr("[FAIL] " + label)
		errors += 1
	else:
		print("[PASS] ", label)


func shot(id: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://_visual_check/field_" + id + ".png")


func _run() -> void:
	GameState.reset_for_new_game(false)
	GameState.select_starter("finnyx", false)
	for trial in GameState.APEX_TRIALS:
		var manual: Dictionary = TMDistributionDB.get_entry(trial.reward_item_id)
		check(manual.get("source_id") == trial.trial_id, "Warden TM " + str(trial.trial_id))
		var before := GameState.wallet
		GameState.award_battle_prize(trial.reward_currency, false)
		GameState.complete_apex_trial(trial.trial_id, false, true)
		check(GameState.wallet == before + int(trial.reward_currency), "Single prize " + str(trial.trial_id))
		check(GameState.has_tm(trial.reward_item_id), "Received " + str(trial.reward_item_id))
	GameState.reset_for_new_game(false)
	GameState.select_starter("finnyx", false)
	ZoneManager.auto_launch_roamer_battles = false
	for i in 4:
		GameState.complete_apex_trial(GameState.APEX_TRIALS[i].trial_id, false)
	GameState.party = [GameState.create_creature("finnyx", 26), GameState.create_creature("pteravolt", 28)]
	for mon in GameState.party:
		mon.moves = ["tackle", "growl"]
	var z := (load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(z)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var surveys := preload("res://systems/field_surveys.gd")
	for pair in [["fulgurops", FieldEffectManager.FIELD_GLITCH_LAB], ["monsoodon", FieldEffectManager.FIELD_WATER_SURFACE], ["ashenmaw", FieldEffectManager.FIELD_VOLCANIC]]:
		var ctx := surveys.battle(surveys.route(pair[0]))
		check(ctx.field_effect_id == pair[1] and ctx.get("weather", -1) == GameState.Weather.NONE
			and ctx.overworld_weather == MissionManager.WEATHER_EXCLUSIVES[pair[0]], "Survey field and weather for " + pair[0])
	var kit := Kit.new()
	kit.open(z)
	kit.show_page("habitats")
	check(kit.rows[kit.index][0] == "tideglass_cove", "Habitat guide highlights the departure town")
	check(kit.departures.has("nearby"), "Local sea cave entrances remain discoverable on foot")
	if kit.departures.has("nearby"):
		kit.index = 0
		await kit.choose()
		check(kit.trailhead == "nearby" and kit.rows.any(func(row): return row[0] == "kyogre"), "Kyogre route still uses its local relic")
		for i in kit.rows.size():
			kit.index = i
			check(not kit.details().is_empty(), "Walking directions for " + str(kit.rows[i][0]))
		kit._back()
	kit.show_page("habitats")
	check(not kit.rows.any(func(row): return row[0]=="echoes"),"Rift echoes locked before the Swarmlord")
	GameState.set_flag("synapse_swarmlord_resolved",true,false)
	kit.show_page("habitats")
	kit.index=kit.rows.size()-1
	check(kit.rows[kit.index][0]=="echoes","Rift echoes appear in Legendary habitats")
	await kit.choose()
	check(kit.page=="echoes" and kit.rows.size()==5,"All five hunts in live Field Kit")
	var venues := []
	for i in kit.rows.size():
		kit.index=i
		check("Challenge" in kit.details(),"Unresolved echo "+str(i))
		var hunt: Dictionary = kit.rows[i][2]
		var payload := OperationSynapseManager.build_boss_encounter_payload(hunt.species_id, hunt.level, 2, hunt.echo_id)
		var venue := preload("res://scripts/hd2d/battle_venue.gd").choose(payload, "basalt_haven")
		check(payload.zone_id == hunt.zone_id and not venue.is_empty() and not venues.has(venue[0]), "Distinct echo site "+str(hunt.echo_id))
		venues.append(venue[0])
	kit._back()
	check(kit.page=="habitats" and kit.rows[kit.index][0]=="echoes","Back retains echo selection")
	GameState.set_flag("synapse_swarmlord_resolved",false,false)
	GameState.is_prime_sovereign = true
	kit.show_page("habitats")
	kit.index = kit.rows.size()-1
	await kit.choose()
	check(kit.page == "caches" and kit.rows.size() == 6, "Six survey trips without a guardian battle")
	for i in kit.rows.size():
		kit.index = i
		check(not kit.details().is_empty() and not kit.rows[i][2].departure.is_empty(), "Cache directions "+kit.rows[i][0])
	kit._back()
	check(kit.page == "habitats" and kit.rows[kit.index][0] == "caches", "Back retains cache selection")
	GameState.is_prime_sovereign = false
	kit.show_page("journal")
	check(kit.rows.is_empty(), "Journal keeps unaccepted quests hidden")
	kit.show_page("home")
	for i in kit.rows.size():
		kit.index = i
		var key := str(kit.rows[i][0])
		var guide := str(kit.details())
		check(not guide.is_empty(), "Home description for " + key)
		if key == "bike":check("Master Cog" in guide, "Bike description stays on the bike row")
		if key == "expeditions":check("habitat" in guide, "Last row shows field surveys")
	kit.index = 0
	await shot("home")
	var stops := Kit.candidates("tideglass_cove", false)
	check(not stops.is_empty() and Kit.candidates("route_1",false).is_empty(), "Mover requires a town")
	check(Kit.candidates("tideglass_cove",true).is_empty(), "No flight without partner")
	for i in 2:
		kit.show_page("school")
		kit.index = i
		await kit.choose()
		await kit.choose()
	check(Kit.partner_for("dive") == 0 and Kit.partner_for("fly") == 1,"Teach both field moves")
	check(not Kit.candidates("tideglass_cove", true).is_empty(),"Fly to visited landings")
	kit.show_page("coach")
	await shot("coach")
	for sky in [false,true]:
		kit.transit = {"sky": sky, "t": 0.52, "sprite": BW2SpriteAtlas.get_species_texture("pteravolt" if sky else "finnyx"), "title": "Basalt Haven"}
		kit.queue_redraw()
		await shot("flight" if sky else "mover")
	kit.transit = {}
	for town in Kit.STOPS:
		OverworldManager.discover_node(town,false)
		check(OverworldManager.can_fast_travel_to_node(town), "Town landing " + town)
	check(Kit.candidates("tideglass_cove", false).size() == Kit.STOPS.size()-1, "All other Mover towns")
	var passenger := GameState.party[0]
	var ride := OverworldManager.fast_travel_to_node("bogstilt", z, false, true)
	check(ride.get("ok",false) and GameState.current_zone_id == "bogstilt" and GameState.party.size()==2 and GameState.party[0] == passenger, "Mover keeps party")
	var flight := OverworldManager.fast_travel_to_node("tideglass_cove", z, false, true)
	check(flight.get("ok",false) and GameState.current_zone_id=="tideglass_cove", "Return flight")
	var joss := TownWalkerNPC.new()
	joss.name = "BogstiltBoardwalkStroller"
	var first_line := joss._neighbor_story()
	kit.origin = "bogstilt"
	kit.show_page("coach")
	kit.show_page("journal")
	check(kit.rows.size() == 1 and kit.rows[0][0] == Kit.BELL, "Ferry appears after talking to Pip")
	await shot("journal")
	await kit.choose()
	check(GameState.tracked_field_objective().get("zone_id", "") == "tideglass_cove", "Pin targets the dive")
	kit.origin = "tideglass_cove"
	var water_hp: int = GameState.party[0].hp
	GameState.party[0].hp = 0
	kit.show_page("home")
	kit.index = 2
	await kit.choose()
	check(kit.page == "home" and kit.note.contains("Revive") and kit.note.contains(GameState.party[0].display_name), "Name the fainted diver and keep the reef locked")
	GameState.party[0].hp = water_hp
	kit.show_page("home")
	kit.index = 2
	await kit.choose()
	check(kit.page=="reef", "Dive at Nautilus")
	await shot("reef")
	var paths := {Kit.START: []}
	var q := [Kit.START]
	while not q.is_empty():
		var pos: Vector2i = q.pop_front()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var dest: Vector2i = pos + d
			if not paths.has(dest) and Kit.REEF[dest.y][dest.x] != "#":
				q.append(dest)
				paths[dest] = paths[pos]+[d]
	check(paths.has(Kit.BELL_POS),"Reef path to bell")
	var route: Array = paths.get(Kit.BELL_POS,[])
	for d in route: kit.swim(d)
	route.reverse()
	for d in route: kit.swim(-d)
	check(kit.page == "home" and GameState.get_flag("ferry_bell_found",false),"Bell recovered and surfaced")
	check(GameState.tracked_field_objective().get("zone_id", "") == "bogstilt", "Pin follows the bell home")
	check(GameState.get_triggered_map_quests_for_zone("bogstilt").any(func(q): return q.get("quest_id") == Kit.BELL), "Map shows ferry return")
	check(not GameState.get_triggered_map_quests_for_zone("tideglass_cove").any(func(q): return q.get("quest_id") == Kit.BELL), "Old ferry marker cleared")
	kit.origin = "bogstilt"
	var before := GameState.wallet
	kit.show_page("coach")
	kit.show_page("coach")
	check(GameState.wallet == before+2400 and QuestManager.is_quest_completed(Kit.BELL),"One reward on return")
	check(GameState.tracked_field_objective().is_empty(), "Completed job releases pin")
	check(first_line != joss._neighbor_story(), "Ferry changes local dialogue")
	joss.free()
	kit.origin = "ochrebasin"
	kit.show_page("cup")
	await shot("cup")
	check(kit.rows.size()==2 and Kit.Cup.context("bogstilt").is_empty(), "Cup invitation only at the next stop")
	kit.show_page("journal")
	await kit.choose()
	check(GameState.tracked_field_objective().get("zone_id","") == "ochrebasin", "Cup starts in Ochre Town")
	kit.close()
	await get_tree().process_frame
	check(not get_tree().paused, "Kit restores input")
	check(not z.player.toggle_bicycle().ok, "Bike requires Wheelworks reward")
	GameState.grant_bicycle(false)
	var bike_kit := Kit.new()
	bike_kit.open(z)
	bike_kit.index = bike_kit.rows.find_custom(func(row): return row[0] == "bike")
	await bike_kit.choose()
	check(z.player.is_riding_bike, "Field Kit mounts Paleo-Bike")
	check(z.player.toggle_bicycle().ok and not z.player.is_riding_bike, "Bike dismount")
	z.queue_free()
	await get_tree().process_frame
	for sid in ["kindlony", "finnyx", "cycylo"]:
		var mon := GameState.create_starter_instance(sid,15)
		GameState.party = [mon]
		mon.held_item = "everstone"
		GameState.award_party_exp(0,GameState.get_exp_for_next_level(15)-1,false)
		check(mon.level==15,"Experience threshold " + sid)
		GameState.award_party_exp(0,1,false)
		mon.held_item = ""
		check(mon.level==16 and GameState.can_member_evolve_at_level(mon, 16), "Ready at level 16 " + sid)
		var result := GameState.evolve_party_member(0,false)
		check(result.get("ok",false) and GameState.party[0].species_id != sid,"Evolution " + sid)
	var early := GameState.create_creature("kindlony",5)
	early.moves = ["fire_blast","flamethrower","growl"]
	GameState.tier_opponent_moves(early)
	check(not early.moves.has("fire_blast") and early.moves.has("ember"),"Low-level trainer move tier")
	check(not GameState.can_member_learn_tm(early, "tm_rock_slide"),"Low-level TM lock")
	for i in Kit.Cup.STAGES.size():
		var stage: Array = Kit.Cup.STAGES[i]
		if i > 4:
			check(Kit.Cup.context(stage[0]).is_empty(), "Cup emblem gate %d" % i)
			GameState.complete_apex_trial(GameState.APEX_TRIALS[i-1].trial_id, false)
		var battle := Kit.Cup.context(stage[0])
		check(not battle.is_empty() and battle.party_roster.size() == stage[3].size(), "Cup team " + str(stage[1]))
		if battle.is_empty(): break
		for j in battle.party_roster.size():
			var member: Dictionary = battle.party_roster[j]
			check(member.species_id == stage[3][j] and member.level <= stage[2] and not member.moves.is_empty(), "Cup member " + str(member.species_id))
		before = GameState.wallet
		GameState.mark_trainer_defeated(battle.trainer_id, false)
		Kit.Cup.sync_progress()
		if i == 0:
			var path := "user://qa_mover_journey.json"
			check(GameState.save_game(path), "Save after first match")
			GameState.reset_for_new_game(false)
			check(GameState.load_game(path), "Load expedition progress")
			check(GameState.tracked_field_objective().get("zone_id","") == "fernhollow", "Saved pin follows Cup to Otis")
			check(QuestManager.is_quest_completed(Kit.BELL), "Ferry stays complete after reload")
		check(Kit.Cup.stage() == i+1, "Cup progress %d" % i)
	check(QuestManager.is_quest_completed(Kit.Cup.QUEST) and GameState.wallet == before + 9000, "One Cup reward")
	for trial in GameState.APEX_TRIALS:
		var tm := str(trial.reward_item_id)
		check(GameState.has_tm(tm), "Warden gives " + tm)
		var learned := false
		for sid in GameState.SPECIES_LEARNSETS:
			if GameState.can_species_learn_tm(sid,tm):
				var student := GameState.create_creature(sid,55)
				student.moves = ["tackle"]
				GameState.party = [student]
				learned = await GameState.teach_tm_or_tutor_move(0,tm,null,"",-1)
				break
		check(learned and GameState.bag.get(tm,0)==1, "Reusable manual " + tm)
	DynamicLoreNPC.record_tablet_scan("tablet_03_panthalassa_tide")
	DynamicLoreNPC.record_tablet_scan("tablet_01_accord_genesis")
	var tablet := GameState.field_objective(QuestManager.get_quest_state("side_fourth_footprint"))
	check(tablet.zone_id == "ochrebasin" and tablet.progress == 2, "Out-of-order scans target first unread tablet")
	MissionManager.start_paleo_bike_mission(false)
	check(GameState.get_triggered_map_quests_for_zone("fernhollow").any(func(q): return q.get("quest_id") == "mission_paleo_bike"), "Bike marker points to Wheelworks")
	print("FIELD KIT SUMMARY: ",errors," failures")
	get_tree().quit(1 if errors else 0)
