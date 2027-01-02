extends Node

## Infinite Fusion-Style Kindle Guild Mission System Autoload (res://autoload/mission_manager.gd).
## Tracked persistently in GameState.missions (`active`, `ready_to_turn_in`, `completed_ids`,
## `total_completed_count`, `claimed_milestones`, `progress`).
## Event-driven hooks listen cleanly to berry harvest, botany blending, rare captures,
## battle completions, fossil revivals, and the Basalt Wheelworks Paleo-Bike Quest (MISSION_PALEO_BIKE).

signal mission_accepted(mission_id: String)
signal mission_progress_updated(mission_id: String, current: int, target: int)
signal mission_ready_to_turn_in(mission_id: String)
signal mission_completed(mission_id: String, reward_summary: String)
signal milestone_unlocked(threshold: int, reward_summary: String)

const MISSION_PALEO_BIKE: String = "mission_paleo_bike"
const MISSION_WAKE_CHONK: String = "mission_wake_chonk"
const MISSION_SPIRITOMB_CAIRN: String = "mission_spiritomb_cairn"
const MISSION_SUN_PLUME: String = "mission_sun_plume_covenant"

const HONEY_TREE_EXCLUSIVES: PackedStringArray = [
	"amberglow", "nectaraptor", "resinmaw", "cycadwing", "gildodon",
]
const WEATHER_EXCLUSIVES: Dictionary = {
	"ashenmaw":  "volcanic_ashfall",
	"monsoodon": "tropical_rain",
	"fulgurops": "amber_storm",
}

const MISSION_CATALOG: Dictionary = {
	# --- 1. Foraging & Botany ---
	"basalt_harvest": {
		"id": "basalt_harvest",
		"title": "Basalt Harvest",
		"category": "FORAGING",
		"description": "Harvest 5 berries from a watered Berry Tree patch.",
		"hint": "HINT: Plant a berry in soft soil on Route 1 or Ochre Town, water it, then press [E] once ripe.",
		"progress_label": "Watered Berries Harvested",
		"target": 5,
		"reward_credits": 1200,
		"reward_items": { "rich_volcanic_mulch": 2 },
		"reward_label": "₽1,200 + 2x Rich Volcanic Mulch",
	},
	"sweet_alchemy": {
		"id": "sweet_alchemy",
		"title": "Sweet Alchemy",
		"category": "FORAGING",
		"description": "Blend 1 Amber-Nectar or Spiced Honey Bait at the Berry & Sap Stall.",
		"hint": "HINT: Visit the Berry & Sap Stall in Galvona City or Fernhollow's town square to blend berries and sap.",
		"progress_label": "Blended Recipes",
		"target": 1,
		"reward_credits": 1500,
		"reward_items": { "sweet_amber_honey": 2 },
		"reward_label": "₽1,500 + 2x Sweet Amber-Honey",
	},

	# --- 2. Rare Sightings ---
	"golden_bark_hunter": {
		"id": "golden_bark_hunter",
		"title": "Golden Bark Hunter",
		"category": "RARE SIGHTING",
		"description": "Catch or show the Clerk any Honey-Tree exclusive (Amberglow, Nectaraptor, Resinmaw, Frondart, or Gildodon).",
		"hint": "HINT: Slather Sweet Amber-Honey onto a golden Honey Tree (Route 1, Caldera Flats, or Bogstilt) and interact when it rustles.",
		"progress_label": "Honey-Tree Species",
		"target": 1,
		"reward_credits": 2200,
		"reward_items": { "lum_amber_berry": 1 },
		"reward_label": "₽2,200 + 1x Lum-Amber Berry",
	},
	"storm_chaser": {
		"id": "storm_chaser",
		"title": "Storm Chaser",
		"category": "RARE SIGHTING",
		"description": "Catch Ashenmaw, Monsoodon, or Fulgurops during its active weather.",
		"hint": "HINT: Check the weather forecast on TV! Ashenmaw appears in Volcanic Ashfall, Monsoodon in Tropical Rain, and Fulgurops in Amber Storms.",
		"progress_label": "Weather Exclusive Caught",
		"target": 1,
		"reward_credits": 3000,
		"reward_items": { "fossilized_sap_chunk": 1 },
		"reward_label": "₽3,000 + 1x Fossilized Sap Chunk",
	},

	# --- 3. Field Bounties ---
	"route1_disruption": {
		"id": "route1_disruption",
		"title": "Route 1 Disruption",
		"category": "BOUNTY",
		"description": "Catch or defeat a wild raptor on Route 1 (Cycad Trail).",
		"hint": "HINT: Leave Basalt Haven by the north gate. Look for Microrapt in the tall grass near the berry trees on Route 1.",
		"progress_label": "Raptor Caught or Defeated",
		"target": 1,
		"reward_credits": 1400,
		"reward_items": { "ultra_orb": 3 },
		"reward_label": "₽1,400 + 3x Ultra Ball",
	},
	"lounge_exhibition": {
		"id": "lounge_exhibition",
		"title": "Lounge Exhibition",
		"category": "BOUNTY",
		"description": "Win a 2v2 match against a Daily Challenger in the 2F Med-Bay Sparring Ring.",
		"hint": "HINT: Walk upstairs inside any Med-Bay to the 2F Lounge and speak with the Sparring Ring Attendant.",
		"progress_label": "2v2 Exhibition Won",
		"target": 1,
		"reward_credits": 2400,
		"reward_items": { "amber_sitrus_berry": 2 },
		"reward_label": "₽2,400 + 2x Amber-Sitrus Berry",
	},

	# --- 4. Paleo-Research ---
	"ancient_infusion": {
		"id": "ancient_infusion",
		"title": "Ancient Infusion",
		"category": "RESEARCH",
		"description": "Revive a Fossil with a Primal or Tech Held Relic at Prof. von Valencius's Lab.",
		"hint": "HINT: Visit Prof. von Valencius's Lab in Basalt Haven and use the Fossil Revival Matrix while attaching a Held Relic.",
		"progress_label": "Infused Fossil Revived",
		"target": 1,
		"reward_credits": 2500,
		"reward_items": { "amber_heart": 1 },
		"reward_label": "₽2,500 + 1x Amber Heart",
	},
	"strata_survey": {
		"id": "strata_survey",
		"title": "Basin Strata Survey",
		"category": "RESEARCH",
		"description": "Capture 3 wild creatures across any Kindle Isles habitat to expand Prof. von Valencius's field census.",
		"hint": "HINT: Catch any 3 wild Pokémon or dinosaurs across Triassic, Jurassic, or Cretaceous routes.",
		"progress_label": "Species Logged",
		"target": 3,
		"reward_credits": 1800,
		"reward_items": { "great_orb": 3 },
		"reward_label": "₽1,800 + 3x Great Ball",
	},
	"relic_excavator": {
		"id": "relic_excavator",
		"title": "Fossil Restoration",
		"category": "RESEARCH",
		"description": "Revive any Ancient Fossil specimen at Prof. von Valencius's Paleo-Research Lab.",
		"hint": "HINT: Bring any fossil found in caverns or ruins to Basalt Haven's Lab to restore it.",
		"progress_label": "Fossil Restored",
		"target": 1,
		"reward_credits": 2000,
		"reward_items": { "ultra_orb": 2 },
		"reward_label": "₽2,000 + 2x Ultra Ball",
	},
	"apex_sparring": {
		"id": "apex_sparring",
		"title": "Circuit Field Duel",
		"category": "BOUNTY",
		"description": "Win 2 Trainer, Society, or Warden battles anywhere across the Kindle Isles.",
		"hint": "HINT: Challenge route scouts, Preservation Society raiders, or Arena trainers.",
		"progress_label": "Duels Won",
		"target": 2,
		"reward_credits": 2200,
		"reward_items": { "hyper_potion": 2 },
		"reward_label": "₽2,200 + 2x Hyper Potion",
	},

	# --- 5. Story / Wheelworks & Encounter Hint Quests ---
	"mission_paleo_bike": {
		"id": "mission_paleo_bike",
		"title": "The ₽1,000,000 Ride",
		"category": "STORY QUEST",
		"story_quest": true,
		"description": "Visit Master Cog's Basalt Wheelworks in Fernhollow to inspect the Amber-Drive Paleo-Bike.",
		"hint": "HINT: Enter Basalt Wheelworks in Fernhollow, speak with Master Cog, chase the Preservation Society Grunts in east Fernhollow, and return the bike!",
		"stages": [
			"Visit Master Cog's Basalt Wheelworks in Fernhollow.",
			"Corner the Preservation Society Grunts at Fernhollow's east plaza and recover the stolen Paleo-Bike!",
			"Return the recovered Paleo-Bike to Master Cog at Basalt Wheelworks to claim your reward.",
		],
		"progress_label": "Quest Stage",
		"target": 3,
		"reward_credits": 0,
		"reward_items": {},
		"reward_label": "All-Terrain Paleo-Bike (Key Item)",
	},
	"mission_wake_chonk": {
		"id": "mission_wake_chonk",
		"title": "Wake Sleeping Chonk 2.0",
		"category": "ENCOUNTER HINT",
		"story_quest": true,
		"description": "Find the AMBER FLUTE to wake the colossal Chonk 2.0 blocking Route 1's eastern shortcut bridge.",
		"hint": "HINT: Search the glowing Amber Shrine in Route 1's northwest clearing to find the AMBER FLUTE, then play its melody by the eastern bridge.",
		"stages": [
			"Search the glowing Amber Shrine in Route 1's northwest clearing to find the AMBER FLUTE.",
			"Play the AMBER FLUTE ([E]) in front of the sleeping giant on Route 1's eastern bridge!",
		],
		"progress_label": "Step",
		"target": 2,
		"reward_credits": 0,
		"reward_items": {},
		"reward_label": "Clears Route 1's Eastern Bridge",
	},
	"mission_spiritomb_cairn": {
		"id": "mission_spiritomb_cairn",
		"title": "The Hallowed Cairn",
		"category": "ENCOUNTER HINT",
		"story_quest": true,
		"description": "Find an ODD KEYSTONE to place inside the hollow Hallowed Cairn at the Bone Cathedral.",
		"hint": "HINT: Search among the volcanic basalt rocks of Caldera Flats for the glowing ODD KEYSTONE, then slot it into the Bone Cathedral's Hallowed Cairn!",
		"stages": [
			"Search Caldera Flats for the glowing ODD KEYSTONE.",
			"Bring the ODD KEYSTONE to the Bone Cathedral and press [E] at the Hallowed Cairn!",
		],
		"progress_label": "Step",
		"target": 2,
		"reward_credits": 0,
		"reward_items": {},
		"reward_label": "Uncovers the Hallowed Cairn's Secret",
	},
	"mission_sun_plume_covenant": {
		"id": "mission_sun_plume_covenant",
		"title": "The Sun-Plume Covenant",
		"category": "SIDE STORY",
		"story_quest": true,
		"description": "Uncover Quetzalquaza's ancient Solar-Amber Ziggurat perched above Cycadia.",
		"hint": "HINT: Speak with Sun-Chronicler Itzel on Cycadia's sunlit north terrace, attune the Ancient Sun-Dial Obelisk for the SUN-PLUME CREST, and ascend the Golden Sun-Plume Gate!",
		"stages": [
			"Speak with Sun-Chronicler Itzel and attune Cycadia's Ancient Sun-Dial Obelisk ([E]) to awaken the SUN-PLUME CREST.",
			"Enter Cycadia's Golden Sun-Plume Gate and offer the SUN-PLUME CREST to Quetzalquaza atop the Solar-Amber Ziggurat!",
			"Return to Sun-Chronicler Itzel in Cycadia to claim your temple tribute and museum plaque.",
		],
		"progress_label": "Step",
		"target": 3,
		"reward_credits": 8000,
		"reward_items": { "amber_heart": 1 },
		"reward_label": "+15 Relic Shards, ₽8,000, Amber Heart & Museum Plaque",
	},
}

const MISSION_ORDER: Array[String] = [
	"basalt_harvest",
	"sweet_alchemy",
	"golden_bark_hunter",
	"storm_chaser",
	"route1_disruption",
	"lounge_exhibition",
	"ancient_infusion",
	"strata_survey",
	"relic_excavator",
	"apex_sparring",
]

const MILESTONE_REWARDS: Array[Dictionary] = [
	{
		"threshold": 3,
		"title": "Portable Amber-Pail Upgrade",
		"desc": "Waters all planted Berry Soil patches at once + ₽2,500.",
		"reward_credits": 2500,
		"item_id": "portable_amber_pail",
		"flag": "milestone_portable_amber_pail",
	},
	{
		"threshold": 6,
		"title": "Primal / Tech Relic Kit",
		"desc": "Choice of rare Primal Fang or Chrono Capacitor + 3x Spiced Honey Bait.",
		"choice_items": ["primal_fang", "chrono_capacitor"],
		"bonus_items": { "spiced_honey_bait": 3 },
		"flag": "milestone_relic_kit_6",
	},
	{
		"threshold": 10,
		"title": "Mesozoic Mystery Egg",
		"desc": "Exclusive high-IV Egg hatching a rare starter or Honey-Tree species.",
		"grants_mystery_egg": true,
		"flag": "milestone_mystery_egg_10",
	},
	{
		"threshold": 15,
		"title": "Relic Finder Charm",
		"desc": "Permanent +25% wild held-item and Fossilized Sap Chunk drop rate.",
		"item_id": "relic_finder_charm",
		"flag": "milestone_relic_finder_charm",
	},
	{
		"threshold": 25,
		"title": "Prismatic Amber Charm",
		"desc": "A radiant ancient charm rumored to draw unusually colored creatures.",
		"item_id": "prismatic_amber_charm",
		"flag": "milestone_prismatic_amber_charm",
	},
]

var _toast_layer: CanvasLayer = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if GameState != null:
		_ensure_missions_dict()
		if not GameState.berry_harvested.is_connected(_on_berry_harvested):
			GameState.berry_harvested.connect(_on_berry_harvested)
		if not GameState.botany_item_crafted.is_connected(_on_botany_item_crafted):
			GameState.botany_item_crafted.connect(_on_botany_item_crafted)
		if not GameState.creature_caught.is_connected(_on_creature_caught):
			GameState.creature_caught.connect(_on_creature_caught)
		if not GameState.party_changed.is_connected(_on_party_changed):
			GameState.party_changed.connect(_on_party_changed)
		if not GameState.battle_completed_detail.is_connected(_on_battle_completed_detail):
			GameState.battle_completed_detail.connect(_on_battle_completed_detail)
		if not GameState.fossil_revived.is_connected(_on_fossil_revived):
			GameState.fossil_revived.connect(_on_fossil_revived)
		if not GameState.pause_menu_visibility_changed.is_connected(_on_pause_visibility_changed):
			GameState.pause_menu_visibility_changed.connect(_on_pause_visibility_changed)
		if GameState.has_signal("homage_event_resolved") and not GameState.homage_event_resolved.is_connected(_on_homage_event_resolved):
			GameState.homage_event_resolved.connect(_on_homage_event_resolved)


func _on_pause_visibility_changed(is_open: bool) -> void:
	if is_open and is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null


func _ensure_missions_dict() -> Dictionary:
	if GameState == null:
		return {}
	if not (GameState.missions is Dictionary):
		GameState.missions = {}
	var m: Dictionary = GameState.missions
	if not m.has("active") or not (m["active"] is Array):
		m["active"] = []
	if not m.has("ready_to_turn_in") or not (m["ready_to_turn_in"] is Array):
		m["ready_to_turn_in"] = []
	if not m.has("completed_ids") or not (m["completed_ids"] is Array):
		m["completed_ids"] = []
	if not m.has("claimed_milestones") or not (m["claimed_milestones"] is Array):
		m["claimed_milestones"] = []
	if not m.has("progress") or not (m["progress"] is Dictionary):
		m["progress"] = {}
	if not m.has("total_completed_count"):
		m["total_completed_count"] = 0
	return m


func dismiss_active_toast() -> void:
	if is_instance_valid(_toast_layer):
		_toast_layer.queue_free()
		_toast_layer = null


func reset_all_missions() -> void:
	dismiss_active_toast()
	if GameState == null:
		return
	GameState.missions = {
		"active": [],
		"ready_to_turn_in": [],
		"completed_ids": [],
		"total_completed_count": 0,
		"claimed_milestones": [],
		"progress": {},
	}


func get_mission_def(mission_id: String) -> Dictionary:
	var key := mission_id.strip_edges().to_lower()
	return (MISSION_CATALOG[key] as Dictionary).duplicate(true) if MISSION_CATALOG.has(key) else {}


func get_mission_progress(mission_id: String) -> int:
	var m := _ensure_missions_dict()
	var prog: Dictionary = m["progress"] as Dictionary
	return maxi(0, int(prog.get(mission_id.strip_edges().to_lower(), 0)))


func is_mission_active(mission_id: String) -> bool:
	var m := _ensure_missions_dict()
	return (m["active"] as Array).has(mission_id.strip_edges().to_lower())


func is_mission_ready(mission_id: String) -> bool:
	var m := _ensure_missions_dict()
	return (m["ready_to_turn_in"] as Array).has(mission_id.strip_edges().to_lower())


func is_mission_completed(mission_id: String) -> bool:
	var m := _ensure_missions_dict()
	return (m["completed_ids"] as Array).has(mission_id.strip_edges().to_lower())


func get_total_completed_count() -> int:
	var m := _ensure_missions_dict()
	return maxi(0, int(m.get("total_completed_count", 0)))


func get_available_missions() -> Array[Dictionary]:
	## Fresh Guild contracts list first, followed by repeatable Guild contracts so players can
	## smoothly reach ALL Guild Milestones (3, 6, 10, 15, and 25 Prismatic Amber Charm)!
	var fresh: Array[Dictionary] = []
	var repeatable: Array[Dictionary] = []
	for mid in MISSION_ORDER:
		if is_mission_active(mid) or is_mission_ready(mid):
			continue
		var def := get_mission_def(mid)
		if bool(def.get("story_quest", false)):
			continue
		if is_mission_completed(mid):
			def["is_repeatable_contract"] = true
			def["category"] = "REPEATABLE"
			repeatable.append(def)
		else:
			fresh.append(def)
	fresh.append_array(repeatable)
	return fresh


func _apply_stage_description(d: Dictionary, cur_stage: int) -> Dictionary:
	var stages: Variant = d.get("stages", [])
	if stages is Array and not (stages as Array).is_empty():
		var arr := stages as Array
		var idx := clampi(cur_stage, 0, arr.size() - 1)
		d["description"] = str(arr[idx])
	return d


func get_active_missions() -> Array[Dictionary]:
	var m := _ensure_missions_dict()
	var out: Array[Dictionary] = []
	for raw_id in (m["active"] as Array):
		var d := get_mission_def(str(raw_id))
		if not d.is_empty():
			var cur := get_mission_progress(str(raw_id))
			d["current"] = cur
			out.append(_apply_stage_description(d, cur))
	return out


func get_ready_missions() -> Array[Dictionary]:
	var m := _ensure_missions_dict()
	var out: Array[Dictionary] = []
	for raw_id in (m["ready_to_turn_in"] as Array):
		var d := get_mission_def(str(raw_id))
		if not d.is_empty():
			var tgt := int(d.get("target", 1))
			d["current"] = tgt
			out.append(_apply_stage_description(d, tgt - 1))
	return out


func get_completed_missions() -> Array[Dictionary]:
	var m := _ensure_missions_dict()
	var out: Array[Dictionary] = []
	for raw_id in (m["completed_ids"] as Array):
		var d := get_mission_def(str(raw_id))
		if not d.is_empty():
			var tgt := int(d.get("target", 1))
			d["current"] = tgt
			out.append(_apply_stage_description(d, tgt - 1))
	return out


func get_paleo_bike_stage_objective() -> String:
	var def := get_mission_def(MISSION_PALEO_BIKE)
	var stages: Array = def.get("stages", []) as Array
	if stages.is_empty():
		return ""
	if is_mission_completed(MISSION_PALEO_BIKE):
		return str(stages[stages.size() - 1])
	var cur := get_mission_progress(MISSION_PALEO_BIKE)
	return str(stages[clampi(cur, 0, stages.size() - 1)])


func start_paleo_bike_mission(auto_save: bool = false) -> Dictionary:
	## Activates MISSION_PALEO_BIKE ("The 1,000,000G Ride") after Master Cog's 1,000,000G gag
	## and Sprocket theft discovery -> Stage 2 active (1/3).
	var key := MISSION_PALEO_BIKE
	if is_mission_completed(key):
		return { "ok": false, "reason": "already_completed" }
	var m := _ensure_missions_dict()
	var act: Array = m["active"] as Array
	var rdy: Array = m["ready_to_turn_in"] as Array
	var prog: Dictionary = m["progress"] as Dictionary
	if not act.has(key) and not rdy.has(key):
		act.append(key)
		prog[key] = 1
		mission_accepted.emit(key)
		mission_progress_updated.emit(key, 1, 3)
		var def := get_mission_def(key)
		var stages: Array = def.get("stages", []) as Array
		var obj := str(stages[1]) if stages.size() > 1 else str(def.get("description", ""))
		_show_mission_toast("MISSION ACCEPTED: %s" % str(def["title"]).to_upper(), obj, Color("#FFB020"))
	if auto_save and GameState != null:
		GameState.save_game()
	return { "ok": true, "mission_id": key, "stage": int(prog.get(key, 1)) }


func advance_paleo_bike_sprocket_recovered(auto_save: bool = false) -> bool:
	## Called on defeating the Route 1 Preservation Society grunts & recovering the Amber-Drive Sprocket.
	## Updates MISSION_PALEO_BIKE to Stage 3 ("Return the Sprocket to Master Cog...") and marks Ready.
	var key := MISSION_PALEO_BIKE
	if is_mission_completed(key):
		return false
	var m := _ensure_missions_dict()
	var act: Array = m["active"] as Array
	var rdy: Array = m["ready_to_turn_in"] as Array
	var prog: Dictionary = m["progress"] as Dictionary
	act.erase(key)
	if not rdy.has(key):
		rdy.append(key)
	prog[key] = 2
	mission_progress_updated.emit(key, 2, 3)
	mission_ready_to_turn_in.emit(key)
	var def := get_mission_def(key)
	var stages: Array = def.get("stages", []) as Array
	var obj := str(stages[2]) if stages.size() > 2 else "Return the Sprocket to Master Cog at Basalt Wheelworks!"
	_show_mission_toast("MISSION UPDATED: %s" % str(def["title"]).to_upper(), obj, Color("#5EF2A8"))
	if auto_save and GameState != null:
		GameState.save_game()
	return true


func complete_paleo_bike_mission(auto_save: bool = false) -> Dictionary:
	## Called when Master Cog installs the Sprocket and gifts the Paleo-Bike.
	var key := MISSION_PALEO_BIKE
	if is_mission_completed(key):
		return { "ok": false, "reason": "already_completed" }
	var m := _ensure_missions_dict()
	(m["active"] as Array).erase(key)
	(m["ready_to_turn_in"] as Array).erase(key)
	var cmp: Array = m["completed_ids"] as Array
	if not cmp.has(key):
		cmp.append(key)
	(m["progress"] as Dictionary)[key] = 3
	var prev_total := int(m.get("total_completed_count", 0))
	m["total_completed_count"] = prev_total + 1
	var def := get_mission_def(key)
	var summary := str(def.get("reward_label", "All-Terrain Paleo-Bike (Key Item)"))
	mission_progress_updated.emit(key, 3, 3)
	mission_completed.emit(key, summary)
	_show_mission_toast("MISSION COMPLETE: %s" % str(def["title"]).to_upper(), "Claimed: %s" % summary, Color("#FFB020"))
	_notify_milestone_if_crossed(prev_total, int(m["total_completed_count"]))
	if auto_save and GameState != null:
		GameState.save_game()
	return { "ok": true, "mission_id": key, "reward_summary": summary }


func _on_homage_event_resolved(event_id: String, _outcome: String, _summary: Dictionary) -> void:
	if event_id == "sleeping_snorlax":
		complete_chonk_hint_mission(false)
	elif event_id == "spiritomb_cairn":
		complete_spiritomb_hint_mission(false)


func discover_chonk_hint_mission(auto_save: bool = false) -> Dictionary:
	## Logs the Chonk 2.0 / Amber Flute encounter hint into [J] Mission Log when the player inspects sleeping Chonk 2.0.
	var key := MISSION_WAKE_CHONK
	if is_mission_completed(key) or (GameState != null and GameState.sleeping_snorlax_resolved):
		return { "ok": false, "reason": "already_completed" }
	var m := _ensure_missions_dict()
	var act: Array = m["active"] as Array
	var prog: Dictionary = m["progress"] as Dictionary
	var has_flute: bool = GameState != null and GameState.has_amber_flute
	var stage_val: int = 1 if has_flute else 0
	if not act.has(key):
		act.append(key)
		prog[key] = stage_val
		mission_accepted.emit(key)
		mission_progress_updated.emit(key, stage_val, 2)
		_show_mission_toast("MISSION HINT LOGGED [J]", "Find the AMBER FLUTE in Route 1's northwest clearing!", Color("#8CEEFF"))
	elif int(prog.get(key, 0)) < stage_val:
		prog[key] = stage_val
		mission_progress_updated.emit(key, stage_val, 2)
	if auto_save and GameState != null:
		GameState.save_game()
	return { "ok": true, "mission_id": key, "stage": int(prog.get(key, stage_val)) }


func advance_chonk_flute_obtained(auto_save: bool = false) -> bool:
	var key := MISSION_WAKE_CHONK
	if is_mission_completed(key) or (GameState != null and GameState.sleeping_snorlax_resolved):
		return false
	var m := _ensure_missions_dict()
	var act: Array = m["active"] as Array
	var prog: Dictionary = m["progress"] as Dictionary
	if not act.has(key):
		act.append(key)
		mission_accepted.emit(key)
	prog[key] = 1
	mission_progress_updated.emit(key, 1, 2)
	if auto_save and GameState != null:
		GameState.save_game()
	return true


func complete_chonk_hint_mission(auto_save: bool = false) -> bool:
	var key := MISSION_WAKE_CHONK
	if is_mission_completed(key):
		return false
	var m := _ensure_missions_dict()
	(m["active"] as Array).erase(key)
	(m["ready_to_turn_in"] as Array).erase(key)
	if not (m["completed_ids"] as Array).has(key):
		(m["completed_ids"] as Array).append(key)
	(m["progress"] as Dictionary)[key] = 2
	var prev_total := int(m.get("total_completed_count", 0))
	m["total_completed_count"] = prev_total + 1
	mission_progress_updated.emit(key, 2, 2)
	mission_completed.emit(key, "Chonk 2.0 Awakened!")
	_notify_milestone_if_crossed(prev_total, int(m["total_completed_count"]))
	if auto_save and GameState != null:
		GameState.save_game()
	return true


func discover_spiritomb_hint_mission(auto_save: bool = false) -> Dictionary:
	var key := MISSION_SPIRITOMB_CAIRN
	if is_mission_completed(key) or (GameState != null and GameState.spiritomb_cairn_resolved):
		return { "ok": false, "reason": "already_completed" }
	var m := _ensure_missions_dict()
	var act: Array = m["active"] as Array
	var prog: Dictionary = m["progress"] as Dictionary
	var has_ks: bool = GameState != null and GameState.has_odd_keystone
	var stage_val: int = 1 if has_ks else 0
	if not act.has(key):
		act.append(key)
		prog[key] = stage_val
		mission_accepted.emit(key)
		mission_progress_updated.emit(key, stage_val, 2)
		_show_mission_toast("MISSION HINT LOGGED [J]", "Find the ODD KEYSTONE among Caldera Flats rocks!", Color("#C89EFF"))
	if auto_save and GameState != null:
		GameState.save_game()
	return { "ok": true, "mission_id": key, "stage": int(prog.get(key, stage_val)) }


func advance_spiritomb_keystone_obtained(auto_save: bool = false) -> bool:
	var key := MISSION_SPIRITOMB_CAIRN
	if is_mission_completed(key) or (GameState != null and GameState.spiritomb_cairn_resolved):
		return false
	var m := _ensure_missions_dict()
	var act: Array = m["active"] as Array
	var prog: Dictionary = m["progress"] as Dictionary
	if not act.has(key):
		act.append(key)
		mission_accepted.emit(key)
	prog[key] = 1
	mission_progress_updated.emit(key, 1, 2)
	if auto_save and GameState != null:
		GameState.save_game()
	return true


func complete_spiritomb_hint_mission(auto_save: bool = false) -> bool:
	var key := MISSION_SPIRITOMB_CAIRN
	if is_mission_completed(key):
		return false
	var m := _ensure_missions_dict()
	(m["active"] as Array).erase(key)
	(m["ready_to_turn_in"] as Array).erase(key)
	if not (m["completed_ids"] as Array).has(key):
		(m["completed_ids"] as Array).append(key)
	(m["progress"] as Dictionary)[key] = 2
	var prev_total := int(m.get("total_completed_count", 0))
	m["total_completed_count"] = prev_total + 1
	mission_progress_updated.emit(key, 2, 2)
	mission_completed.emit(key, "Hallowed Cairn Awakened!")
	_notify_milestone_if_crossed(prev_total, int(m["total_completed_count"]))
	if auto_save and GameState != null:
		GameState.save_game()
	return true


func ensure_sun_plume_covenant_hint(auto_save: bool = false) -> Dictionary:
	var key := MISSION_SUN_PLUME
	if is_mission_completed(key):
		return { "ok": false, "reason": "already_completed" }
	var m := _ensure_missions_dict()
	var act: Array = m["active"] as Array
	var rdy: Array = m["ready_to_turn_in"] as Array
	var prog: Dictionary = m["progress"] as Dictionary
	var sp_step := SideStoryManager.get_step("sun_plume_covenant") if SideStoryManager != null else 0
	var stage_val := clampi(maxi(0, sp_step - 1), 0, 2)
	if not act.has(key) and not rdy.has(key):
		act.append(key)
		prog[key] = stage_val
		mission_accepted.emit(key)
		mission_progress_updated.emit(key, stage_val, 3)
	sync_sun_plume_covenant_progress(auto_save)
	return { "ok": true, "mission_id": key, "stage": int(prog.get(key, stage_val)) }


func sync_sun_plume_covenant_progress(auto_save: bool = false) -> void:
	var key := MISSION_SUN_PLUME
	if is_mission_completed(key):
		return
	var m := _ensure_missions_dict()
	var act: Array = m["active"] as Array
	var rdy: Array = m["ready_to_turn_in"] as Array
	var prog: Dictionary = m["progress"] as Dictionary
	var sp_step := SideStoryManager.get_step("sun_plume_covenant") if SideStoryManager != null else 0
	if sp_step >= 4:
		complete_sun_plume_covenant_mission(auto_save)
		return
	if sp_step >= 3:
		act.erase(key)
		if not rdy.has(key):
			rdy.append(key)
		prog[key] = 2
		mission_progress_updated.emit(key, 2, 3)
		mission_ready_to_turn_in.emit(key)
	elif sp_step >= 1:
		if not act.has(key) and not rdy.has(key):
			act.append(key)
			mission_accepted.emit(key)
		var st := 1 if sp_step >= 2 else 0
		prog[key] = st
		mission_progress_updated.emit(key, st, 3)
	if auto_save and GameState != null:
		GameState.save_game()


func complete_sun_plume_covenant_mission(auto_save: bool = false) -> bool:
	var key := MISSION_SUN_PLUME
	if is_mission_completed(key):
		return false
	var m := _ensure_missions_dict()
	(m["active"] as Array).erase(key)
	(m["ready_to_turn_in"] as Array).erase(key)
	if not (m["completed_ids"] as Array).has(key):
		(m["completed_ids"] as Array).append(key)
	(m["progress"] as Dictionary)[key] = 3
	var prev_total := int(m.get("total_completed_count", 0))
	m["total_completed_count"] = prev_total + 1
	mission_progress_updated.emit(key, 3, 3)
	mission_completed.emit(key, "+15 Relic Shards, ₽8,000, Amber Heart & Museum Plaque")
	_notify_milestone_if_crossed(prev_total, int(m["total_completed_count"]))
	if auto_save and GameState != null:
		GameState.save_game()
	return true


func _notify_milestone_if_crossed(prev_total: int, new_total: int) -> void:
	var m := _ensure_missions_dict()
	var claimed: Array = m["claimed_milestones"] as Array
	for entry in MILESTONE_REWARDS:
		var th: int = int(entry.get("threshold", 999))
		if prev_total < th and new_total >= th and not claimed.has(th):
			_show_mission_toast(
				"GUILD MILESTONE (%d) READY!" % th,
				"%s — Claim from any 2F Med-Bay Guild Clerk!" % str(entry.get("title", "Milestone Reward")),
				Color("#FFD26A")
			)
			break


func get_claimable_milestones() -> Array[Dictionary]:
	var m := _ensure_missions_dict()
	var total := get_total_completed_count()
	var claimed: Array = m["claimed_milestones"] as Array
	var out: Array[Dictionary] = []
	for entry in MILESTONE_REWARDS:
		var th: int = int(entry.get("threshold", 999))
		if total >= th and not claimed.has(th):
			out.append(entry.duplicate(true))
	return out


func has_clerk_alert() -> bool:
	for r in get_ready_missions():
		if not bool(r.get("story_quest", false)):
			return true
	return not get_claimable_milestones().is_empty()


func accept_mission(mission_id: String, auto_save: bool = false) -> Dictionary:
	var key := mission_id.strip_edges().to_lower()
	if not MISSION_CATALOG.has(key):
		return { "ok": false, "reason": "unknown_mission" }
	var def := get_mission_def(key)
	if is_mission_active(key) or is_mission_ready(key):
		return { "ok": false, "reason": "already_tracked" }
	if is_mission_completed(key) and bool(def.get("story_quest", false)):
		return { "ok": false, "reason": "already_completed" }

	var m := _ensure_missions_dict()
	(m["active"] as Array).append(key)
	(m["progress"] as Dictionary)[key] = 0
	mission_accepted.emit(key)

	_show_mission_toast("MISSION ACCEPTED: %s" % str(def["title"]).to_upper(), str(def["description"]), Color("#FFB020"))

	# Auto-check "show the Clerk" species requirement immediately on accept!
	if key == "golden_bark_hunter" and _party_has_honey_tree_exclusive():
		record_progress(key, 1, true)

	if auto_save and GameState != null:
		GameState.save_game()
	return { "ok": true, "mission_id": key }


func record_progress(mission_id: String, amount: int = 1, show_toast: bool = true) -> bool:
	var key := mission_id.strip_edges().to_lower()
	if amount <= 0 or not is_mission_active(key):
		return false
	var def := get_mission_def(key)
	if def.is_empty():
		return false

	var m := _ensure_missions_dict()
	var prog: Dictionary = m["progress"] as Dictionary
	var target: int = maxi(1, int(def.get("target", 1)))
	var cur: int = mini(target, maxi(0, int(prog.get(key, 0))) + amount)
	prog[key] = cur
	mission_progress_updated.emit(key, cur, target)

	if cur >= target:
		(m["active"] as Array).erase(key)
		if not (m["ready_to_turn_in"] as Array).has(key):
			(m["ready_to_turn_in"] as Array).append(key)
		mission_ready_to_turn_in.emit(key)
		if show_toast:
			_show_mission_toast(
				"MISSION READY TO TURN IN!",
				"%s (%d/%d) — Return to any 2F Med-Bay Guild Clerk!" % [str(def["title"]), cur, target],
				Color("#5EF2A8")
			)
	elif show_toast:
		_show_mission_toast(
			"MISSION PROGRESS: %s" % str(def["title"]).to_upper(),
			"%d/%d %s" % [cur, target, str(def.get("progress_label", "Done"))],
			Color("#4AC8E8")
		)
	return true


func turn_in_mission(mission_id: String, auto_save: bool = false) -> Dictionary:
	var key := mission_id.strip_edges().to_lower()
	if not is_mission_ready(key):
		return { "ok": false, "reason": "not_ready" }
	var def := get_mission_def(key)
	if bool(def.get("story_quest", false)):
		return { "ok": false, "reason": "story_quest_turn_in_at_npc" }
	var m := _ensure_missions_dict()
	(m["ready_to_turn_in"] as Array).erase(key)
	if not (m["completed_ids"] as Array).has(key):
		(m["completed_ids"] as Array).append(key)
	var prev_total := int(m.get("total_completed_count", 0))
	m["total_completed_count"] = prev_total + 1

	var credits: int = int(def.get("reward_credits", 0))
	if credits > 0 and GameState != null:
		GameState.add_currency(credits, false)
	var r_items: Dictionary = def.get("reward_items", {}) as Dictionary
	if GameState != null:
		for raw_k in r_items.keys():
			var ik := str(raw_k).strip_edges().to_lower()
			var qty := maxi(1, int(r_items[raw_k]))
			GameState.add_item(ik, qty, false)

	var summary := str(def.get("reward_label", "Mission Reward Claimed"))
	if AudioManager != null:
		AudioManager.play_jingle("item_found")
	mission_completed.emit(key, summary)
	_show_mission_toast("MISSION COMPLETE: %s" % str(def["title"]).to_upper(), "Earned: %s" % summary, Color("#FFB020"))
	_notify_milestone_if_crossed(prev_total, int(m["total_completed_count"]))

	if auto_save and GameState != null:
		GameState.save_game()
	return {
		"ok": true,
		"mission_id": key,
		"reward_summary": summary,
		"total_completed_count": int(m["total_completed_count"]),
		"claimable_milestones": get_claimable_milestones(),
	}


func claim_milestone(threshold: int, choice_item_id: String = "primal_fang", auto_save: bool = false) -> Dictionary:
	var m := _ensure_missions_dict()
	var total := get_total_completed_count()
	var claimed: Array = m["claimed_milestones"] as Array
	if total < threshold:
		return { "ok": false, "reason": "threshold_not_reached" }
	if claimed.has(threshold):
		return { "ok": false, "reason": "already_claimed" }

	var spec: Dictionary = {}
	for entry in MILESTONE_REWARDS:
		if int(entry.get("threshold", -1)) == threshold:
			spec = entry
			break
	if spec.is_empty():
		return { "ok": false, "reason": "invalid_threshold" }

	claimed.append(threshold)
	var summary := str(spec.get("title", "Milestone Unlocked"))

	if GameState != null:
		var flag_k := str(spec.get("flag", ""))
		if not flag_k.is_empty():
			GameState.set_flag(flag_k, true, false)
		var r_cred := int(spec.get("reward_credits", 0))
		if r_cred > 0:
			GameState.add_currency(r_cred, false)
		var single_item := str(spec.get("item_id", ""))
		if not single_item.is_empty():
			GameState.add_item(single_item, 1, false)
			if single_item == "prismatic_amber_charm":
				GameState.bag["shiny_charm"] = maxi(1, int(GameState.bag.get("shiny_charm", 0)))
				GameState.shiny_charm_awarded = true
		var choices: Array = spec.get("choice_items", []) as Array
		if not choices.is_empty():
			var pick := choice_item_id.strip_edges().to_lower()
			if not choices.has(pick):
				pick = str(choices[0])
			GameState.add_item(pick, 1, false)
			summary = "%s + 3x Spiced Honey Bait" % pick.replace("_", " ").capitalize()
		var bonus_items: Dictionary = spec.get("bonus_items", {}) as Dictionary
		for bk in bonus_items.keys():
			var b_id := str(bk).strip_edges().to_lower()
			GameState.add_item(b_id, maxi(1, int(bonus_items[bk])), false)
		if bool(spec.get("grants_mystery_egg", false)):
			var egg := _create_mesozoic_mystery_egg()
			if GameState.party.size() < GameState.MAX_PARTY_SIZE:
				GameState.party.append(egg)
				GameState.party_changed.emit()
			else:
				GameState.add_creature_to_storage_box(egg, true)
		if auto_save:
			GameState.save_game()

	if AudioManager != null:
		AudioManager.play_jingle("item_found")
	milestone_unlocked.emit(threshold, summary)
	_show_mission_toast("GUILD MILESTONE (%d) UNLOCKED!" % threshold, summary, Color("#FFD26A"))
	return { "ok": true, "threshold": threshold, "reward_summary": summary }


func _create_mesozoic_mystery_egg() -> Dictionary:
	var pool: Array[String] = ["kindlony", "finnyx", "cycylo", "gildodon", "amberglow", "nectaraptor"]
	var chosen_sp: String = pool[randi() % pool.size()]
	var base := GameState.create_creature(chosen_sp, 1)
	# Guaranteed 3x31 high-IV gift egg!
	var ivs: Dictionary = base.get("ivs", { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }) as Dictionary
	ivs["hp"] = 31
	ivs["atk"] = 31
	ivs["sp_atk"] = 31
	ivs["spd"] = 31
	return {
		"is_egg": true,
		"species_id": chosen_sp,
		"display_name": "Mesozoic Mystery Egg",
		"level": 1,
		"hatch_steps_total": 120,
		"hatch_steps_remaining": 120,
		"ivs": ivs,
		"nature": str(base.get("nature", "hardy")),
		"ability": str(base.get("ability", "")),
		"moves": (base.get("moves", []) as Array).duplicate(),
		"origin_zone": "kindle_guild_milestone",
	}


# ==============================================================================
# Event-Driven Mission Hooks
# ==============================================================================

func _party_has_honey_tree_exclusive() -> bool:
	if GameState == null:
		return false
	for mon in GameState.party:
		if bool((mon as Dictionary).get("is_egg", false)):
			continue
		var sid := str((mon as Dictionary).get("species_id", "")).strip_edges().to_lower()
		if HONEY_TREE_EXCLUSIVES.has(sid):
			return true
	return false


func _on_berry_harvested(_plot_id: String, _berry_id: String, quantity: int, was_watered: bool) -> void:
	if was_watered and quantity > 0:
		record_progress("basalt_harvest", quantity, true)


func _on_botany_item_crafted(item_id: String, quantity: int) -> void:
	var clean := item_id.strip_edges().to_lower()
	if clean in ["amber_nectar", "spiced_honey_bait"]:
		record_progress("sweet_alchemy", maxi(1, quantity), true)


func _on_creature_caught(creature: Dictionary, _destination: String) -> void:
	var sid := str(creature.get("species_id", "")).strip_edges().to_lower()
	record_progress("strata_survey", 1, true)
	if HONEY_TREE_EXCLUSIVES.has(sid):
		record_progress("golden_bark_hunter", 1, true)
	if WEATHER_EXCLUSIVES.has(sid):
		var req_w: String = str(WEATHER_EXCLUSIVES[sid])
		var cur_w: String = GameState.active_battle_overworld_weather if GameState != null else "clear"
		if cur_w == "clear" and WeatherManager != null:
			cur_w = WeatherManager.current_weather
		if cur_w == req_w:
			record_progress("storm_chaser", 1, true)


func _on_party_changed() -> void:
	if is_mission_active("golden_bark_hunter") and _party_has_honey_tree_exclusive():
		record_progress("golden_bark_hunter", 1, true)


func _on_battle_completed_detail(outcome: String, battle_context: Dictionary) -> void:
	var clean_out := outcome.strip_edges().to_lower()
	if not (clean_out in ["win", "victory", "catch", "caught"]):
		return
	var zone_id := str(battle_context.get("zone_id", GameState.current_zone_id if GameState != null else "")).strip_edges().to_lower()
	var hab_id := str(battle_context.get("habitat_id", "")).strip_edges().to_lower()
	var enemy_sp := str(battle_context.get("species_id", battle_context.get("enemy_species_id", ""))).strip_edges().to_lower()
	if enemy_sp.is_empty() and battle_context.get("encounter") is Dictionary:
		enemy_sp = str((battle_context["encounter"] as Dictionary).get("species_id", "")).strip_edges().to_lower()
	if enemy_sp.is_empty() and battle_context.get("enemy_creature") is Dictionary:
		enemy_sp = str((battle_context["enemy_creature"] as Dictionary).get("species_id", "")).strip_edges().to_lower()
	# Route 2 and Fernhollow share the same habitat but are outside the contract.
	var on_route_one := zone_id in ["route_1", "route_1_triassic_basin", "cycad_trail"] or (zone_id.is_empty() and hab_id == "cycad_trail")
	if on_route_one and str(battle_context.get("mode", "wild")) == "wild" and not bool(battle_context.get("is_trainer_battle", false)):
		if enemy_sp in ["microrapt", "velorix", "kindlony", "pyroraptor", "voltraptor", "nectaraptor"] or bool(battle_context.get("is_rogue_raptor", false)):
			record_progress("route1_disruption", 1, true)
	if bool(battle_context.get("is_trainer_battle", false)) or str(battle_context.get("mode", "")) == "trainer":
		record_progress("apex_sparring", 1, true)
	if bool(battle_context.get("is_lounge_challenger", false)) and bool(battle_context.get("is_doubles", false)):
		record_progress("lounge_exhibition", 1, true)


func _on_fossil_revived(_fossil_item_id: String, creature: Dictionary, _destination: String) -> void:
	record_progress("relic_excavator", 1, true)
	var relic := str(creature.get("held_item", "")).strip_edges()
	if relic.is_empty():
		relic = str(creature.get("revival_relic", "")).strip_edges()
	if not relic.is_empty():
		record_progress("ancient_infusion", 1, true)


# ==============================================================================
# Non-Intrusive Auto-Fading Carved-Bronze 9-Slice Toast (0 StyleBoxFlat!)
# ==============================================================================

func _show_mission_toast(title_txt: String, sub_txt: String, accent: Color = Color("#FFB020")) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	dismiss_active_toast()
	if SyndicateStoryDirector != null and SyndicateStoryDirector.has_method("dismiss_syndicate_story_banner"):
		SyndicateStoryDirector.dismiss_syndicate_story_banner()
	if SideStoryManager != null and SideStoryManager.has_method("dismiss_side_story_banner"):
		SideStoryManager.dismiss_side_story_banner()
	if QuestManager != null and QuestManager.has_method("dismiss_quest_toast"):
		QuestManager.dismiss_quest_toast()
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_toast"):
		HUDToastManager.dismiss_toast()
	EpochMedalManager.dismiss_active_toast()

	_toast_layer = CanvasLayer.new()
	_toast_layer.name = "MissionProgressToastLayer"
	_toast_layer.layer = 72
	add_child(_toast_layer)

	var panel := PanelContainer.new()
	panel.name = "MissionProgressToastPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_theme_stylebox_override("panel", MesozoicUIStyle.load_paleo_tech_stylebox("frame_bronze_outer", 10.0, 6.0, 10.0, 6.0))

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 2)
	panel.add_child(vb)

	var fnt := MesozoicUIStyle.get_pixel_font()
	var tl := Label.new()
	tl.text = title_txt.to_upper()
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_theme_font_override("font", MesozoicUIStyle.get_title_font())
	tl.add_theme_font_size_override("font_size", 6)
	tl.add_theme_color_override("font_color", accent.lightened(0.18))
	tl.add_theme_color_override("font_shadow_color", Color("#0A0806"))
	tl.add_theme_constant_override("shadow_offset_x", 1)
	tl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(tl)

	var sl := Label.new()
	sl.text = sub_txt
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.custom_minimum_size = Vector2(162.0, 0.0)
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sl.add_theme_font_override("font", fnt)
	sl.add_theme_font_size_override("font_size", 5)
	sl.add_theme_color_override("font_color", Color("#F5EFE6"))
	sl.add_theme_color_override("font_shadow_color", Color("#090A0E"))
	sl.add_theme_constant_override("shadow_offset_x", 1)
	sl.add_theme_constant_override("shadow_offset_y", 1)
	vb.add_child(sl)

	_toast_layer.add_child(panel)
	panel.reset_size()
	panel.position = Vector2(maxf(8.0, 384.0 - panel.size.x - 8.0), 8.0)
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.22)
	tw.tween_interval(2.6)
	tw.tween_property(panel, "modulate:a", 0.0, 0.40)
	tw.tween_callback(dismiss_active_toast)
