extends "res://tools/verify_cameo_legend_access.gd"
## Run under a disposable user profile. Exercise the real walls, tools and lab.
const DIGS := {
	"fusion_verdant_hollow": ["frond_fossil", "tropius"],
	"canopy_basin": ["lace_fossil", "yanma"],
	"whaleback_viaduct": ["scale_fossil", "relicanth"],
	"stormcrest_highlands": ["quill_fossil", "tuftalon"],
	"fusion_basalt_isles": ["kiln_fossil", "cindlet"],
	"fusion_abyssal_trench": ["lamp_fossil", "glimray"],
	"tideglass_cove": ["helix_fossil", "omanyte"],
	"bellwick": ["dome_fossil", "kabuto"],
	"drakeperch": ["old_amber", "aerodactyl"],
	"fusion_coral_atoll": ["root_fossil", "lileep"],
	"bogstilt": ["claw_fossil", "anorith"],
	"ochrebasin": ["skull_fossil", "cranidos"],
	"fernhollow": ["armor_fossil", "shieldon"],
	"ashcradle": ["jaw_fossil", "tyrunt"],
	"frosthearth": ["sail_fossil", "amaura"],
}

func _photo(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png("res://.godot/" + label + ".png")


func _run() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.reset_for_new_game(false)
	GameState.select_starter("kindlony", false)
	ZoneManager.auto_launch_roamer_battles = false
	TimeOfDayManager.is_paused = true
	TimeOfDayManager.set_world_time(11.5, true)
	for place in DIGS:
		await _mine(place)
	await _splice_lab()
	await _lab()
	_check_lineages()
	_check_legacy_marks()
	print("RESULT regional deposits ", DIGS.size(), ", failures ", failures)
	get_tree().quit(1 if failures else 0)


func _check_legacy_marks() -> void:
	var candidate := GameState.create_creature("cranidos", 12)
	candidate["origin_zone"] = "basalt_haven"
	candidate["species_id"] = "rampardos"
	var saved := GameState.to_save_dict()
	saved.erase("regional_revival_history")
	saved.party = []
	saved.amber_box = [candidate]
	saved.fossils_revived_count = 1
	for site in DIGS.values():
		saved.story_flags.erase("revived_" + site[0])
	GameState.from_save_dict(saved.duplicate(true))
	_check(GameState.get_flag("revived_skull_fossil", false), "legacy evolved partner")
	_check(not GameState.get_flag("revived_armor_fossil", false), "unrelated wall counted")
	_check(GameState.to_save_dict().has("regional_revival_history"), "migration marker")
	candidate.origin_zone = "route_1"
	GameState.from_save_dict(saved)
	_check(not GameState.get_flag("revived_skull_fossil", false), "wild partner counted")


func _mine(place: String) -> void:
	var zone := load("res://scenes/overworld/" + place + ".tscn").instantiate() as OverworldZone2D
	get_tree().root.add_child(zone)
	get_tree().current_scene = zone
	for i in 6:
		await get_tree().physics_frame
	var fid: String = DIGS[place][0]
	var info: Dictionary = GameState.FOSSIL_CATALOG[fid]
	var found := false
	for n in zone.ysort_entities.get_children():
		if not n is FossilDigSpot or n.fossil_item_id != fid:
			continue
		found = true
		var spot := n as FossilDigSpot
		spot.auto_save_on_dig = false
		var player := zone.player
		var reachable := _paths(zone)
		_check(_approach(player, spot, reachable), place + " approach")
		for child in zone.ysort_entities.get_children():
			if child is OverworldBuilding:
				_check(_approach(player, child, reachable), place + " building " + child.name)
		_check(_approach(player, spot, reachable), place + " interaction ray")
		_check(spot.dig_wall_site_id == info.deposit, place + " deposit id")
		await _photo("site_" + place)
		spot.interact(player)
		var wall := spot._active_dig_ui
		_check(wall != null, place + " playable wall")
		if not wall:
			break
		wall.close_minigame()
		_check(spot.can_excavate() and not player.movement_locked, "leave without digging")
		spot.interact(player)
		wall = spot._active_dig_ui
		wall.wall_durability = 1
		wall.strike_cell(0, 0)
		_check(wall.outcome == "wall_collapsed" and spot.can_excavate(), place + " retry after collapse")
		wall.close_minigame()
		spot.interact(player)
		wall = spot._active_dig_ui
		for seed_value in range(1, 33):
			wall.generate_wall(info.deposit, seed_value)
			_check(wall.hidden_treasures[0].item_id == fid, place + " local fossil")
		for cell: Vector2i in wall.hidden_treasures[0].cells:
			for hit in 2:
				if wall.grid_layers[cell.y][cell.x] > 0:
					wall.strike_cell(cell.x, cell.y, FossilExcavation.Tool.CHISEL)
		_check(fid in wall.excavated_loot, place + " excavation")
		if place == "bellwick":
			await _photo("regional_wall")
		wall.close_minigame()
		_check(GameState.bag.get(fid, 0) == 1 and not spot.can_excavate(), place + " single award")
		_check(GameState.is_pickup_collected(spot.dig_spot_id), place + " completion")
		_check(not player.movement_locked, place + " release")
		print("CHECK ", place, " ", fid, " ", reachable.size())
	_check(found, place + " dig site")
	get_tree().current_scene = self
	zone.queue_free()
	await get_tree().physics_frame
	await get_tree().process_frame


func _splice_lab() -> void:
	GameState.set_last_building_exit("res://scenes/overworld/fusion_splice_port.tscn", Vector2(208, 200), Vector2.DOWN, "fusion_splice_lab", false)
	var lab = load("res://overworld/interiors/paleo_lab_interior.tscn").instantiate()
	add_child(lab)
	await _photo("splice_lab")
	var terminal := lab.find_child("RevivalMatrixTerminal", true, false) as RevivalMatrixTerminal
	_check(is_instance_valid(terminal), "Splice Port matrix")
	if terminal:
		terminal.interact(lab.player)
		var panel := terminal.active_popup
		_check(panel.lab_name == "SPLICE PORT" and panel._owned_fossils.size() == DIGS.size(), "Splice Port specimen list")
		panel.close()
		_check(not lab.player.movement_locked, "terminal trapped the player")
	lab.queue_free()
	await get_tree().process_frame
	GameState.clear_last_building_exit()


func _lab() -> void:
	var lab = load("res://overworld/valencius_lab_interior.tscn").instantiate()
	add_child(lab)
	for i in 5:
		await get_tree().physics_frame
	var terminal := lab.find_child("RevivalMatrixTerminal", true, false) as RevivalMatrixTerminal
	_check(is_instance_valid(terminal), "lab terminal")
	if not terminal:
		return
	terminal.interact(lab.player)
	var ui := terminal.active_popup
	ui.revival_anim_duration = 0.12
	ui.auto_save_on_revive = false
	await _photo("regional_lab")
	for place in DIGS:
		var fid: String = DIGS[place][0]
		var species: String = DIGS[place][1]
		_check(fid in ui._owned_fossils, "specimen in matrix " + fid)
		if fid not in ui._owned_fossils:
			continue
		ui.select_fossil_index(ui._owned_fossils.find(fid))
		if species in ["glimray", "cindlet", "tuftalon"]:
			await _photo("matrix_" + species)
		_check(not GameState.get_flag("revived_" + fid, false), "dig alone must not count as a revival " + fid)
		var party_space := GameState.party.size() < GameState.MAX_PARTY_SIZE
		var revived := {}
		ui.revival_completed.connect(func(result): revived.merge(result), CONNECT_ONE_SHOT)
		await ui.initiate_revival()
		_check(revived.get("species_id", "") == species and revived.get("creature", {}).get("species_id", "") == species, "revive " + fid)
		_check(GameState.get_flag("revived_" + fid, false), "revival marked in field guide " + fid)
		_check(revived.get("destination") == ("party" if party_space else "storage_box"), "destination " + fid)
		_check(not revived.get("creature", {}).get("moves", []).is_empty(), "moves " + fid)
		_check(GameState.bag.get(fid, 0) == 0, "consumption " + fid)
		_check(not GameState.revive_fossil(fid, "", false, false).ok, "no double revival")
		print("CHECK restored ", species, " ", revived.get("destination"))
		ui._dismiss_summary_card()
		await get_tree().process_frame
	for i in 170:
		await get_tree().process_frame
	await _photo("regional_notes")
	ui.close()
	lab.queue_free()
	await get_tree().process_frame

func _check_lineages() -> void:
	for id in GameState.FOSSIL_FIELD_MOVES:
		var original := GameState._authored_learnset(id).duplicate(true)
		var learnset := GameState.get_species_learnset(id)
		for lv in GameState.FOSSIL_FIELD_MOVES[id]:
			var move = GameState.FOSSIL_FIELD_MOVES[id][lv]
			var unlocked := maxi(lv, GameState.move_training_level(move))
			_check(MoveDatabase.has_move(move), "missing " + move)
			_check(learnset.filter(func(entry): return entry.move_id == move and entry.level == unlocked).size() == 1, id + " unlock " + move)
		_check(GameState._authored_learnset(id) == original, "source intact " + id)
		for level in [5, 10, 17, 25, 34, 42, 60]:
			var moves := GameState.get_default_moves_for_level(id, level)
			for move in moves:
				_check(GameState.move_training_level(move) <= level, id + " early move " + move)
			if level >= 25:
				_check(moves.size() == 4, id + " incomplete moves at " + str(level))
	var numbers := {}
	for row in GameState.get_basin_paleodex_catalog():
		if row.id in GameState.EXCAVATION_SPECIES:
			_check(not numbers.has(row.dex_no), "dex number " + row.id)
			numbers[row.dex_no] = row.id
	_check(numbers.size() == 6, "new entries in basin index")
	for id in GameState.EXCAVATION_SPECIES:
		var texture := BW2SpriteAtlas.get_species_texture(id)
		_check(texture != null and texture.get_size() == Vector2(96,96),id+" cutout")
		var cry = load("res://assets/audio/cries/"+id+".ogg")
		_check(cry is AudioStream and cry.get_length()>0.25,id+" cry")
		var member = GameState.create_creature(id,10)
		_check(member.get("ability",member.get("ability_id","")) in GameState.SPECIES_STANDARD_ABILITIES[id],id+" ability")
		var evo = GameState.get_species_evolution_entry(id)
		if evo.is_empty():continue
		_check(not GameState.can_evolve_at_level(id,evo.level-1) and GameState.can_evolve_at_level(id,evo.level),id+" threshold")
		GameState.party[0] = GameState.create_creature(id,evo.level)
		var result = GameState.evolve_party_member(0,false)
		_check(result.ok and GameState.party[0].species_id == evo.into,id+" evolution")
		print("CHECK evolution ",id," -> ",GameState.party[0].species_id)
