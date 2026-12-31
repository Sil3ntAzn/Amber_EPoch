extends Node

const MAPS := ["route_1", "basalt_haven", "ochrebasin", "caldera_flats", "bogstilt",
	"route_rest_mirewatch", "tideglass_cove", "canopy_basin", "drakeperch", "epoch_citadel_approach",
	"drakeperch_summit", "stormcrest_highlands", "fusion_basalt_isles", "fusion_coral_atoll", "fusion_conduit_spire"]

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var errors := []
	GameState.reset_for_new_game(false, "user://qa_roamer_spots.json")
	GameState.party = [GameState.create_creature("kindlony", 36)]
	RoamingLegendaryManager.ensure_initialized()
	var spotted := {}
	for map in MAPS:
		var scene := load("res://scenes/overworld/%s.tscn" % map) as PackedScene
		if scene == null:
			errors.append(map)
			continue
		var zone := scene.instantiate() as OverworldZone2D
		add_child(zone)
		var key := RoamingLegendaryManager.canonicalize_route_id(zone.zone_id)
		if key.is_empty() or zone.wild_spawner == null:
			errors.append("No radar " + map)
			zone.free()
			continue
		var species := ""
		for id in RoamingLegendaryManager.get_all_roamer_ids():
			if key in RoamingLegendaryManager.get_roamer_def(id).allowed_routes:
				species = id
				break
		if species.is_empty():
			errors.append("No eligible roamer " + map)
			zone.free()
			continue
		var state: Dictionary = GameState.roaming_legendaries[species]
		state["current_route_id"] = key
		state["is_unlocked"] = true
		state["is_caught"] = false
		state["current_hp"] = 12
		state["status_id"] = "burn"
		zone.wild_spawner.place_route_roamers()
		zone.wild_spawner.place_route_roamers()
		var count := 0
		for creature in zone.wild_spawner.get_active_wild_creatures():
			if creature.species_id == species and creature.encounter_dict.get("is_roamer", false):
				count += 1
				if creature.encounter_dict.hp != 12 or creature.encounter_dict.status != "burn" or zone.is_point_blocked_for_creature_spawn(creature.position):
					errors.append("Invalid encounter " + map)
		if count != 1:
			errors.append("Expected one at %s, got %s" % [map, count])
		else:
			spotted[key] = true
		state["is_unlocked"] = false
		zone.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	if spotted.size() != MAPS.size(): errors.append("Missing or duplicate radar destinations")
	var pool_ids := {}
	for row in [["cycad_trail","route_1"],["basalt_caldera","caldera_flats"],["sunlit_canopy","fernwood_canopy",31,38],["obsidian_peak","storm_glass_lattice",47,54],["obsidian_peak","kpg_central_spire",61,66]]:
		var pool := HabitatEncounterTables.field_pool_id(row[0],row[1])
		var habitat := HabitatEncounterTables.resolve_habitat_id(pool)
		for hour in [12.0,22.0]:
			for entry in HabitatEncounterTables.get_effective_habitat_pool(habitat, hour):
				pool_ids[entry.species_id] = true
			for sp in HabitatEncounterTables.get_route_encounter_pool_for_zone(pool, habitat):
				pool_ids[sp] = true
			if row.size() == 4:
				for i in range(12):
					var roll := HabitatEncounterTables.roll_habitat_encounter(pool,4096,false,hour,"clear")
					if roll.level < row[2] or roll.level > row[3]: errors.append("Level %s on %s" % [roll.level,pool])
	print("GRASS CENSUS: ",pool_ids.size()," ids, registry ",GameState.ported_species_db.size())
	var domains: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/legendary_canon_domains.json"))
	for zone_id in PostgameEncounterManager.get_all_fusion_habitat_ids():
		for sid in preload("res://systems/field_species.gd").residents(zone_id):
			pool_ids[sid] = true
		for j in range(16):
			var wild := PostgameEncounterManager.roll_fusion_region_encounter(zone_id, false, true)
			if not wild.get("is_shiny", false):
				errors.append("Lost island shiny " + zone_id)
	for field in preload("res://systems/field_species.gd").AREAS.values():
		for id in field.species:
			if not GameState.has_species(id) or domains.has(id) or not pool_ids.has(id) or GameState.get_pokemon_location(id) != field.location:
				errors.append("Bad field record " + id)
	var regular := 0
	for sid in GameState.ported_species_db:
		if domains.has(sid):
			if pool_ids.has(sid): errors.append("Legendary in common pool " + sid)
			continue
		regular += 1
		if not pool_ids.has(sid):
			errors.append("Missing " + sid)
	print("REGISTRY: ",regular," regular entries, ",GameState.ported_species_db.size() - regular," domain entries")
	print("ROAMER SPOTS: ",spotted.size()," routes. Errors ",errors.size(), " ",errors.slice(0,12))
	get_tree().quit(0 if errors.is_empty() else 1)
