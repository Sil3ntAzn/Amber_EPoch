extends "res://tools/verify_legendary_trails.gd"

const Surveys = preload("res://systems/field_surveys.gd")


func _run() -> void:
	GameState.reset_for_new_game(false)
	GameState.bag.clear()
	GameState.bag["amber_orb"] = 2
	GameState.bag["poke_ball"] = 1
	GameState.bag["master_ball"] = 1
	var menu := preload("res://ui/bag_popup.gd").new()
	var rows := menu._collect_items_for_pocket(1)
	check(rows.size() == 2 and rows[0].qty == 3 and rows[0].name == "Pokeball", "One bag row for legacy + new stack")
	for count in [2, 1, 0]:
		var used := CaptureSystem.consume_selected_ball("poke_ball")
		check(used in ["poke_ball", "amber_orb"] and int(GameState.bag.get("amber_orb",0)) == count, "Spend one Pokeball")
	check(CaptureSystem.consume_selected_ball("poke_ball") == "" and GameState.bag.master_ball == 1, "Never silently spend another ball")
	menu.free()
	GameState.reset_for_new_game(false)
	var heatran := PaleodexNewEntryUI._resolve_species_dex_meta("heatran", {})
	check(heatran.types == ["Fire", "Steel"] and heatran.height == "1.7 m" and heatran.weight == "430.0 kg" and heatran.lore.contains("Stark Mountain"), "Heatran field measurements and habitat")
	var giant := PaleodexNewEntryUI._resolve_species_dex_meta("eternatus", {})
	check(giant.height == "20.0 m" and giant.weight == "950.0 kg", "Use real data for the Accord finale")
	for habitat in CanonDomainAssembler.load_all_domain_blueprints().values():
		var terrain := str(habitat.get("battle_habitat", ""))
		check(HabitatEncounterTables.resolve_habitat_id(terrain, false) != "cycad_trail", "Domain fell back to starting meadow: " + terrain)
	var expected := {}
	for item in GameState.get_national_paleodex_catalog():
		check(not expected.has(item.id), "Duplicate in national list: " + item.id)
		expected[item.id] = true
	for pool in [GameState.SPECIES_BASE_DATA.keys(), GameState.ported_species_db.keys(),
			OriginalLegendariesDB.get_all_ids(), TyranidSpeciesDB.get_all_species_ids(),
			AmbreeEvolutionDB.get_all_species_ids(), ElementalRegiDB.get_all_species_ids(),
			ExclusiveAnomaliesDB.get_all_ids(), RoamingLegendaryManager.get_all_roamer_ids(),
			LegendaryFormManager.get_all_base_species_ids()]:
		for id in pool: check(expected.has(id), "Unlisted species " + id)
	# Check both encounter orders, including the forms once treated as aliases.
	for pair in [["zygarde", "zygarde_50"], ["keldeo", "keldeo_ordinary"], ["shaymin", "shaymin_land"],
			["tornadus", "tornadus_incarnate"], ["thundurus", "thundurus_incarnate"],
			["landorus", "landorus_incarnate"], ["enamorus", "enamorus_incarnate"], ["urshifu", "urshifu_single_strike"]]:
		ChronoRiftManager.mark_rift_legendary_caught(pair[1])
		check(not ChronoRiftManager.is_rift_legendary_caught(pair[0]), "Form blocked base entry " + pair[0])
		ChronoRiftManager.mark_rift_legendary_caught(pair[0])
		check(ChronoRiftManager.is_rift_legendary_caught(pair[0]), "Lost rematch protection " + pair[0])
	GameState.reset_for_new_game(false)
	var encounters := {}
	for tier in ChronoRiftManager.get_rift_tiers():
		for item in ChronoRiftManager.get_available_rift_species(tier.tier_id, false):
			var id: String = item.species_id
			var bp: Dictionary = Trail.blueprint(id)
			check(Kit.STOPS.has(bp.departure), "Unknown stop for " + id)
			encounters[id] = ChronoRiftManager.build_rift_battle_context(id, tier.tier_id)
	var rift_count := encounters.size()
	var path := Trail.new()
	var groups := Surveys.catalog()
	for group in groups:
		for entry in groups[group]:
			var id: String = entry[0]
			var info: Dictionary = entry[2]
			check(Kit.STOPS.has(info.departure), "Unknown stop for " + id)
			check(not Surveys.restriction(info, info.departure).is_empty(), "Open before League " + id)
			check(not encounters.has(id), "Duplicate encounter " + id)
			path.configure(id, info)
			var cells := reachable(path)
			check(cells.has(path.goal), "Unreachable lookout " + id)
			check(cells.has(path.marks[0]) or cells.has(path.marks[1]), "Unreachable evidence " + id)
			encounters[id] = Surveys.battle(info)
	path.free()
	print("CENSUS ",expected.size()," ids, ",rift_count," rift and ",encounters.size()-rift_count," survey paths")
	for id in expected:
		check(encounters.has(id), "No source for " + id)
		if not encounters.has(id): continue
		var ctx: Dictionary = encounters[id]
		check(ctx.encounter.species_id == id and not ctx.encounter.moves.is_empty(), "Invalid opponent " + id)
		check(CaptureSystem.can_throw_orb(ctx).allowed, "Ball blocked for " + id)
		var result := CaptureSystem.finalize_capture(ctx.encounter, false, "poke_ball")
		check(result.ok and GameState.is_species_caught(id), "Capture failed " + id)
	check(GameState.save_game("user://survey_test.json"), "Write collection")
	GameState.reset_for_new_game(false)
	check(GameState.load_game("user://survey_test.json"), "Reload collection")
	var stored := {}
	for mon in GameState.storage_box + GameState.party:
		stored[mon.species_id] = true
	for id in expected:
		check(stored.has(id) and GameState.is_species_caught(id), "Lost catch " + id)
	print("COLLECTION ",stored.size()," stored and reloaded, ",checks," checks, ",failures," failures")
	get_tree().quit(int(failures != 0))
