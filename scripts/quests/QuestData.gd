class_name QuestData
extends Resource

## Reusable Quest & Side-Mission Data Resource (res://scripts/quests/QuestData.gd).
## Used by QuestManager to track Acts 1–3 Main-Story Set-Piece Landmarks and
## Side-Mission POIs across the Kindle Isles with persistent GameState serialization.

@export_group("Quest Identity")
@export var quest_id: String = ""
@export var title: String = ""
@export_enum("MAIN_STORY", "SIDE_MISSION", "POI_FACILITY") var category: String = "MAIN_STORY"
@export_range(1, 3) var act_number: int = 1
@export var landmark_id: String = ""
@export var scene_path: String = ""

@export_group("Objectives & Rewards")
@export_multiline var summary: String = ""
@export var objectives: Array[String] = []
@export_range(1, 99) var target_count: int = 1
@export var reward_credits: int = 0
@export var reward_items: Dictionary = {}
@export var reward_label: String = ""
@export var next_quest_id: String = ""


func get_era_name() -> String:
	match act_number:
		1:
			return "TRIASSIC"
		2:
			return "JURASSIC"
		_:
			return "CRETACEOUS"


func get_objective_text(stage_idx: int) -> String:
	if objectives.is_empty():
		return summary
	var idx := clampi(stage_idx, 0, objectives.size() - 1)
	return objectives[idx]


func to_dict() -> Dictionary:
	return {
		"quest_id": quest_id,
		"title": title,
		"category": category,
		"act_number": act_number,
		"era_name": get_era_name(),
		"landmark_id": landmark_id,
		"scene_path": scene_path,
		"summary": summary,
		"objectives": objectives.duplicate(),
		"target_count": target_count,
		"reward_credits": reward_credits,
		"reward_items": reward_items.duplicate(true),
		"reward_label": reward_label,
		"next_quest_id": next_quest_id,
	}


static func from_dict(d: Dictionary) -> QuestData:
	var q := QuestData.new()
	q.quest_id = str(d.get("quest_id", "")).strip_edges().to_lower()
	q.title = str(d.get("title", q.quest_id.capitalize()))
	q.category = str(d.get("category", "MAIN_STORY")).strip_edges().to_upper()
	q.act_number = clampi(int(d.get("act_number", 1)), 1, 3)
	q.landmark_id = str(d.get("landmark_id", "")).strip_edges().to_lower()
	q.scene_path = str(d.get("scene_path", "")).strip_edges()
	q.summary = str(d.get("summary", ""))
	q.objectives.clear()
	for raw_obj in (d.get("objectives", []) as Array):
		q.objectives.append(str(raw_obj))
	q.target_count = maxi(1, int(d.get("target_count", maxi(1, q.objectives.size()))))
	q.reward_credits = maxi(0, int(d.get("reward_credits", 0)))
	q.reward_items = (d.get("reward_items", {}) as Dictionary).duplicate(true) if d.get("reward_items") is Dictionary else {}
	q.reward_label = str(d.get("reward_label", ""))
	q.next_quest_id = str(d.get("next_quest_id", "")).strip_edges().to_lower()
	return q
