extends Node
class_name WorldContentManager
## Manages overworld NPCs, Side-Quests, visible Ground Item Balls (Amber Capsules),
## Hidden Ground Items (Dowsing sparkles), Fossil Revival, Move Tutoring, and In-Game Trades.

signal item_picked_up(item_id: String, item_name: String, qty: int, was_hidden: bool)
signal npc_talked(npc_id: String, total_talked: int)
signal quest_updated(quest_id: String, status: String)
signal quest_completed(quest_id: String, reward: Dictionary)

const DATA_PATH := "res://data/world_npcs_and_quests.json"

var catalog: Dictionary = {}
var collected_ground_items: Dictionary = {}   # item_id -> true
var talked_npcs: Dictionary = {}              # npc_id -> true
var defeated_trainers: Dictionary = {}        # npc_id -> true
var quest_states: Dictionary = {}             # quest_id -> { "status": "active"|"completed", "progress": int }
var claimed_gifts: Dictionary = {}            # npc_id -> true

func _ready() -> void:
	load_catalog()

func load_catalog() -> void:
	if not FileAccess.file_exists(DATA_PATH):
		push_warning("WorldContentManager: missing " + DATA_PATH)
		return
	var text := FileAccess.get_file_as_string(DATA_PATH)
	var parsed = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		catalog = parsed

func get_ground_items_for_zone(zone_name: String) -> Array:
	var out: Array = []
	for entry in catalog.get("ground_items", []):
		if entry.get("zone", "") == zone_name and not collected_ground_items.has(entry.get("id", "")):
			out.append(entry)
	return out

func get_npcs_for_zone(zone_name: String) -> Array:
	var out: Array = []
	for entry in catalog.get("npcs", []):
		if entry.get("zone", "") == zone_name:
			out.append(entry)
	return out

func pickup_ground_item(item_id: String) -> Dictionary:
	if collected_ground_items.has(item_id):
		return {}
	for entry in catalog.get("ground_items", []):
		if entry.get("id", "") == item_id:
			collected_ground_items[item_id] = true
			var item_name: String = entry.get("item", "Amber Relic")
			var qty: int = int(entry.get("qty", 1))
			var was_hidden: bool = bool(entry.get("hidden", false))
			emit_signal("item_picked_up", item_id, item_name, qty, was_hidden)
			_advance_quest_progress("quest_ground_scavenger", collected_ground_items.size())
			return entry
	return {}

func detect_nearby_hidden_items(player_pos: Vector2, radius: float = 3.2) -> Array:
	var hits: Array = []
	for entry in catalog.get("ground_items", []):
		if not bool(entry.get("hidden", false)):
			continue
		if collected_ground_items.has(entry.get("id", "")):
			continue
		var pos := Vector2(float(entry.get("x", 0.0)), float(entry.get("z", 0.0)))
		if pos.distance_to(player_pos) <= radius:
			hits.append(entry)
	return hits

func record_npc_talk(npc_id: String) -> void:
	talked_npcs[npc_id] = true
	emit_signal("npc_talked", npc_id, talked_npcs.size())
	_advance_quest_progress("quest_field_survey", talked_npcs.size())

func record_trainer_defeated(npc_id: String) -> void:
	defeated_trainers[npc_id] = true
	if npc_id in ["grunt_bridge", "grunt_steppe"]:
		var count := 0
		for gid in ["grunt_bridge", "grunt_steppe"]:
			if defeated_trainers.has(gid):
				count += 1
		_advance_quest_progress("quest_syndicate_watch", count)

func start_quest(quest_id: String) -> void:
	if quest_states.has(quest_id):
		return
	quest_states[quest_id] = { "status": "active", "progress": 0 }
	emit_signal("quest_updated", quest_id, "active")

func _advance_quest_progress(quest_id: String, current_count: int) -> void:
	var def := _find_quest(quest_id)
	if def.is_empty():
		return
	if not quest_states.has(quest_id):
		quest_states[quest_id] = { "status": "active", "progress": 0 }
	var st: Dictionary = quest_states[quest_id]
	if st.get("status", "") == "completed":
		return
	st["progress"] = current_count
	if current_count >= int(def.get("target_count", 1)):
		st["status"] = "completed"
		emit_signal("quest_completed", quest_id, def.get("reward", {}))
	else:
		emit_signal("quest_updated", quest_id, "active")

func _find_quest(quest_id: String) -> Dictionary:
	for q in catalog.get("side_quests", []):
		if q.get("id", "") == quest_id:
			return q
	return {}

func get_exploration_summary() -> Dictionary:
	return {
		"ground_items_found": collected_ground_items.size(),
		"ground_items_total": catalog.get("ground_items", []).size(),
		"npcs_met": talked_npcs.size(),
		"npcs_total": catalog.get("npcs", []).size(),
		"trainers_defeated": defeated_trainers.size(),
		"quests_completed": quest_states.values().filter(func(q): return q.get("status", "") == "completed").size(),
		"quests_total": catalog.get("side_quests", []).size()
	}

func serialize() -> Dictionary:
	return {
		"collected_ground_items": collected_ground_items.duplicate(),
		"talked_npcs": talked_npcs.duplicate(),
		"defeated_trainers": defeated_trainers.duplicate(),
		"quest_states": quest_states.duplicate(true),
		"claimed_gifts": claimed_gifts.duplicate()
	}

func deserialize(data: Dictionary) -> void:
	collected_ground_items = data.get("collected_ground_items", {}).duplicate()
	talked_npcs = data.get("talked_npcs", {}).duplicate()
	defeated_trainers = data.get("defeated_trainers", {}).duplicate()
	quest_states = data.get("quest_states", {}).duplicate(true)
	claimed_gifts = data.get("claimed_gifts", {}).duplicate()
