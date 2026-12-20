class_name AmbreeEvolutionHandler
extends RefCounted

## Direct static handler for evolving Ambree via any of the 17 Arceus Elemental Plates
## or High Friendship (>= 220 -> Primebreon) from res://data/ambree_evolutions.json.

const DATA_PATH: String = "res://data/ambree_evolutions.json"
static var _cache: Dictionary = {}


static func _load_data() -> Dictionary:
	if _cache.is_empty() and FileAccess.file_exists(DATA_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if parsed is Dictionary:
			_cache = parsed as Dictionary
	return _cache


static func try_evolve_with_plate(party_idx: int, plate_item_id: String) -> bool:
	var key := plate_item_id.strip_edges().to_lower()
	if key == "friendship" or key.is_empty():
		return false
	return _evolve_ambree(party_idx, key)


static func try_evolve_friendship(party_idx: int) -> bool:
	if GameState == null or party_idx < 0 or party_idx >= GameState.party.size():
		return false
	var mon: Dictionary = GameState.party[party_idx]
	if str(mon.get("held_item", "")).strip_edges().to_lower() == "everstone":
		return false
	if int(mon.get("friendship", 0)) < AmbreeEvolutionDB.FRIENDSHIP_THRESHOLD:
		return false
	return _evolve_ambree(party_idx, "friendship")


static func _evolve_ambree(party_idx: int, trigger_key: String) -> bool:
	if GameState == null or party_idx < 0 or party_idx >= GameState.party.size():
		return false

	var mon: Dictionary = GameState.party[party_idx]
	if str(mon.get("species_id", "")).strip_edges().to_lower() != AmbreeEvolutionDB.BASE_SPECIES_ID:
		return false

	var evos: Dictionary = _load_data().get("evolutions", {}) as Dictionary
	if not evos.has(trigger_key):
		return false

	var target: Dictionary = evos[trigger_key] as Dictionary
	var new_id: String = str(target.get("species_id", "")).strip_edges().to_lower()
	var new_name: String = str(target.get("name", new_id.capitalize()))
	if new_id.is_empty():
		return false

	var old_disp := str(mon.get("display_name", "Ambree")).strip_edges()
	var is_custom_nick := bool(mon.get("is_nicknamed", false))
	if not is_custom_nick:
		var old_low := old_disp.to_lower()
		is_custom_nick = (not old_low.is_empty() and old_low != "ambree")

	mon["species_id"] = new_id
	if not is_custom_nick:
		mon["display_name"] = new_name
	mon["types"] = [str(target.get("type", "normal")).strip_edges().to_lower().capitalize()]

	# Normalize base stats into GameState's canonical keys and recalculate combat stats
	var raw_stats: Dictionary = target.get("stats", {}) as Dictionary
	mon["base_stats"] = {
		"hp": int(raw_stats.get("hp", 65)),
		"atk": int(raw_stats.get("attack", raw_stats.get("atk", 65))),
		"def": int(raw_stats.get("defense", raw_stats.get("def", 65))),
		"sp_atk": int(raw_stats.get("special_attack", raw_stats.get("sp_atk", 65))),
		"sp_def": int(raw_stats.get("special_defense", raw_stats.get("sp_def", 65))),
		"spd": int(raw_stats.get("speed", raw_stats.get("spd", 65))),
	}
	mon["palette_triad"] = (target.get("palette", []) as Array).duplicate()

	var std_abs := AmbreeEvolutionDB.get_standard_abilities(new_id)
	if not std_abs.is_empty():
		mon["ability"] = std_abs[0]
		mon["ability_id"] = std_abs[0]

	GameState._recalculate_member_stats(mon)
	mon["hp"] = int(mon.get("max_hp", mon.get("hp", 50)))

	# Teach signature STAB move directly into active moveset + learned history
	var sig_move: String = str(target.get("move", "")).strip_edges().to_lower()
	if not sig_move.is_empty():
		if not (mon.get("moves") is Array):
			mon["moves"] = []
		var moves: Array = mon["moves"] as Array
		if not moves.has(sig_move):
			if moves.size() < 4:
				moves.append(sig_move)
			else:
				moves[3] = sig_move
		var learned: Array = (mon.get("learned_moves", []) as Array).duplicate() if mon.get("learned_moves") is Array else []
		if not learned.has(sig_move):
			learned.append(sig_move)
		mon["learned_moves"] = learned
		mon["learned_move_history"] = learned.duplicate()

	# Register in Paleodex and notify party listeners
	GameState.mark_species_caught(new_id, bool(mon.get("is_shiny", false)), false)
	GameState.party_evolved.emit(party_idx, AmbreeEvolutionDB.BASE_SPECIES_ID, new_id)
	GameState.party_changed.emit()

	if HUDToastManager != null and HUDToastManager.has_method("show_toast"):
		HUDToastManager.show_toast("Ambree resonated with the energy and evolved into %s!" % new_name)

	return true
