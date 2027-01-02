extends "res://tools/verify_cameo_legend_access.gd"

## Run with isolated user data. Uses the same player shape and detection checks
## as the cameo route audit, including the fork that returns from Bellwick.
const Train = preload("res://scripts/quests/last_train.gd")
const Kit = preload("res://ui/field_kit.gd")
const TOWN := "res://scenes/overworld/bellwick.tscn"
const BRIDGE := "res://scenes/overworld/whaleback_viaduct.tscn"


func _photo(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://.godot/bellwick_" + label + ".png")


func _route(scene: String, gate: String, dest: String) -> void:
	var area := load(scene).instantiate() as OverworldZone2D
	get_tree().root.add_child(area)
	get_tree().current_scene = area
	for i in 5:
		await get_tree().physics_frame
	var cells := _paths(area)
	var warp := area.get_node("Warps/" + gate) as OverworldWarp
	var next := load(dest).instantiate() as OverworldZone2D
	var marker := next.get_node_or_null("SpawnMarkers/" + warp.target_spawn_id) as Marker2D
	_check(warp.target_scene_path == dest and marker != null, "return marker " + gate)
	if marker:
		for other in next.get_node("Warps").get_children():
			_check(marker.position.distance_to(other.position) > 48, "spawn outside door " + gate)
	next.free()
	var exit_ok := false
	for pos: Vector2 in cells:
		if pos.distance_to(warp.position) < 14:
			exit_ok = true
			break
	_check(exit_ok, "walkable exit " + gate)
	var player := area.player
	var saved := player.position
	for node in area.ysort_entities.get_children():
		player.position = saved
		if node is DynamicLoreNPC and node.get_effective_dialogue_id() in [Train.KIT, "bellwick_pier", "bellwick_entry", "bellwick_ledger", "bellwick_turn", "bellwick_diver", "bellwick_runner", "bellwick_transcript"]:
			_check(_approach(player, node, cells), "unreachable " + str(node.name))
		if node is OverworldBuilding:
			_check(ResourceLoader.exists(node.interior_scene_path) and node.building_id in BuildingInterior.RESIDENCE_PROFILES, "missing interior " + node.building_id)
			_check(_approach(player, node, cells), "door " + node.building_id)
	player.position = saved
	print("PATHS ", gate, " ", cells.size(), " points")
	if scene == TOWN:
		var gus := area.ysort_entities.get_node("FishermanGus") as OverworldTrainer
		_check(_approach(player, gus, cells), "can challenge Gus from the deck")
		_check(not gus.can_spot_player(player), "Gus leaves the crossing open")
		if DisplayServer.get_name() == "headless":
			var battle := {}
			gus.auto_launch_battle = false
			gus.challenge_started.connect(func(_id, ctx): battle.merge(ctx))
			gus.interact(player)
			_check(battle.get("mode") == "trainer" and battle.get("trainer_id") == "trainer_bellwick_gus", "optional trainer battle")
			_check(battle.get("party_roster", []).size() == 2, "Gus sends both partners")
			battle.clear()
			gus.mark_defeated(false)
			gus.interact(player)
			_check(gus.is_defeated() and battle.is_empty(), "Gus remembers the result")
		var team := gus.build_battle_roster()
		_check(team.size() == 2, "bridge trainer team")
		for member in team:
			var data := GameState.get_species_data(member.species_id)
			_check("water" in str(data.get("types", [])).to_lower() and not member.moves.is_empty(), "water roster " + member.species_id)
		var clear := true
		for x in range(344, 538, 4):
			if not _hits(player, Vector2(x, 236)).is_empty():
				clear = false
		_check(clear, "clear path across north bridge")
		player.position = saved
		for spot in [["pier", Vector2(636,467)], ["archive", Vector2(643,200)], ["bridge", Vector2(439,230)], ["loft",Vector2(142,420)], ["works",Vector2(228,206)]]:
			player.position = spot[1]
			player.set_facing(Vector2.UP)
			await _photo(spot[0])
	get_tree().current_scene = self
	area.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


func _run() -> void:
	GameState.reset_for_new_game(false)
	GameState.select_starter("kindlony", false)
	ZoneManager.auto_launch_roamer_battles = false
	_check(not OverworldManager.can_fast_travel_to_node("bellwick"), "unvisited fast travel")
	for stop in ["bellwick", "whaleback_viaduct"]:
		var entry := GameState.get_world_map_node(stop)
		var graph := OverworldManager.get_map_node(stop)
		_check(entry.scene_path == graph.scene_path and entry.fast_travel_spawn_id == graph.spawn_id, "map mismatch " + stop)
		for linked in entry.connected_ids:
			_check(GameState.get_world_map_node(linked).connected_ids.has(stop) and OverworldManager.get_map_node(linked).adjacent_routes.has(stop), "return edge " + linked)
	await _route(BRIDGE, "NorthToBellwick", TOWN)
	await _route(TOWN, "SouthToViaduct", BRIDGE)
	_check(Kit.candidates("basalt_haven", false).any(func(row): return row[0] == "bellwick"), "Mover after arrival")
	_check(Kit.candidates("bellwick", false).any(func(row): return row[0] == "basalt_haven"), "Mover home")
	_check(not OverworldManager.can_fast_travel_to_node("whaleback_viaduct"), "no teleport into bridge")
	for species in ["manaphy", "phione", "meloetta"]:
		var bp := preload("res://scripts/world/legendary_trail.gd").blueprint(species)
		_check(bp.departure == "bellwick", "trail missing " + species)
	var before := int(GameState.bag.get("dive_ball", 0))
	Train.talk("bellwick_pier")
	_check(not QuestManager.is_quest_active(Train.JOB), "premature activation")
	Train.talk(Train.KIT)
	var visited := {}
	for id in ["archive", "shop", "loft"]:
		var name_id := "bellwick_" + str(id)
		var state := QuestManager.get_quest_state(Train.JOB)
		_check(GameState.field_objective(state).zone_id == "bellwick", "map objective " + id)
		Train.talk("bellwick_pier")
		_check(QuestManager.get_quest_state(Train.JOB).stage == state.stage, "out-of-order pier " + id)
		var profile: Dictionary = BuildingInterior.RESIDENCE_PROFILES[name_id]
		_check(profile.resident_id == Train.STEPS[visited.size()], "quest host " + id)
		visited[id] = true
		GameState.set_last_building_exit(TOWN, Vector2(248,528), Vector2.DOWN, name_id, false)
		var room := load("res://overworld/interiors/residence_workshop_interior.tscn").instantiate() as BuildingInterior
		add_child(room)
		await get_tree().physics_frame
		_check(room.find_child("WorkshopSpecialist",true,false).npc_id == profile.resident_id, "live host " + id)
		await _photo("inside_" + id)
		var resident := room.find_child("WorkshopSpecialist",true,false) as DynamicLoreNPC
		if id == "archive":
			room.player.position = Vector2(-24, -43)
			room.player.set_facing(Vector2.LEFT)
			await get_tree().physics_frame
			await get_tree().physics_frame
			_check(room.player.get_detected_interactable() == resident, "Archive poster steals interaction with Joan")
		var prior := int(QuestManager.get_quest_state(Train.JOB).stage)
		var result := resident.interact(room.player)
		_check(not result.is_empty() and int(QuestManager.get_quest_state(Train.JOB).stage) == prior + 1, "live talk " + id)
		resident._close_dialogue(false)
		room.queue_free()
		await get_tree().process_frame
		GameState.clear_last_building_exit()
	for i in range(3, Train.STEPS.size()):
		var state := QuestManager.get_quest_state(Train.JOB)
		var objective := GameState.field_objective(state)
		_check(int(state.stage) == i and objective.zone_id == ("whaleback_viaduct" if i == 4 else "bellwick"), "objective %d" % i)
		Train.talk(Train.STEPS[(i + 1) % Train.STEPS.size()])
		_check(QuestManager.get_quest_state(Train.JOB).stage == i, "out-of-order " + str(i))
		_check(not Train.talk(Train.STEPS[i]).is_empty(), "missing story " + str(i))
	Train.talk(Train.KIT)
	_check(QuestManager.is_quest_completed(Train.JOB) and int(GameState.bag.get("dive_ball",0)) == before + 3, "one reward")
	if DisplayServer.get_name() != "headless":
		var chart := load("res://ui/WorldMapUI.tscn").instantiate() as WorldMapUI
		chart.perform_scene_change = false
		add_child(chart)
		chart.set_overview_mode(true, false)
		chart.select_node("bellwick", false)
		await _photo("map")
		chart.queue_free()
	print("BELLWICK: ", failures, " failures")
	get_tree().quit(1 if failures else 0)
