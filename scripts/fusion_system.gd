class_name FusionSystem
extends Node

## Infinite Fusion 2-inspired Head + Body DNA Splicing Engine for Amber Epoch.
## Head contributes 2/3 HP, SpA, SpD + Primary Type + Head Palette/Crest.
## Body contributes 2/3 Atk, Def, Spd + Secondary Type + Silhouette/Tail.

static func splice_monsters(head_mon: Dictionary, body_mon: Dictionary, is_prime_splicer: bool = false) -> Dictionary:
	var h_stats: Dictionary = head_mon["base_stats"]
	var b_stats: Dictionary = body_mon["base_stats"]

	var fused_base := {
		"hp":  int((2 * h_stats["hp"]  + b_stats["hp"])  / 3),
		"spa": int((2 * h_stats["spa"] + b_stats["spa"]) / 3),
		"spd": int((2 * h_stats["spd"] + b_stats["spd"]) / 3),
		"atk": int((2 * b_stats["atk"] + h_stats["atk"]) / 3),
		"def": int((2 * b_stats["def"] + h_stats["def"]) / 3),
		"spe": int((2 * b_stats["spe"] + h_stats["spe"]) / 3),
	}

	var h_types: Array = head_mon["types"]
	var b_types: Array = body_mon["types"]
	var t1: String = h_types[0]
	var t2: String = b_types[1] if b_types.size() > 1 else b_types[0]
	if t2 == t1:
		t2 = b_types[0]
	var fused_types: Array = [t1] if t1 == t2 else [t1, t2]

	var level: int = maxi(head_mon["level"], body_mon["level"]) if is_prime_splicer else int((head_mon["level"] + body_mon["level"]) / 2)
	var fused_name: String = str(head_mon.get("prefix", head_mon["name"].left(4))) + str(body_mon.get("suffix", body_mon["name"].right(4)))

	var combined_moves: Array = []
	for mv in head_mon.get("moves", []):
		if not combined_moves.has(mv):
			combined_moves.append(mv)
	for mv in body_mon.get("moves", []):
		if not combined_moves.has(mv):
			combined_moves.append(mv)

	var is_head_shiny: bool = bool(head_mon.get("shiny", false))
	var is_body_shiny: bool = bool(body_mon.get("shiny", false))
	var is_double_shiny: bool = is_head_shiny and is_body_shiny
	if is_double_shiny:
		fused_base["atk"] += 1 # Double-Shiny DNA Fusion Bonus (SHINIES_HIDDEN_GRASS_EXPORT)

	return {
		"is_fused": true,
		"head_id": head_mon["id"],
		"body_id": body_mon["id"],
		"name": fused_name,
		"types": fused_types,
		"level": max(1, level),
		"base_stats": fused_base,
		"shiny": is_head_shiny or is_body_shiny,
		"double_shiny": is_double_shiny,
		"abilities": [head_mon.get("ability", ""), body_mon.get("ability", "")],
		"active_ability": head_mon.get("ability", ""),
		"moves": combined_moves.slice(0, 4),
		"parents": [head_mon.duplicate(true), body_mon.duplicate(true)],
	}

## Helix Reverser (DNA Reverser): swaps Head and Body without defusing.
static func reverse_fusion(fused_mon: Dictionary) -> Dictionary:
	if not fused_mon.get("is_fused", false) or not fused_mon.has("parents"):
		return fused_mon
	var parents: Array = fused_mon["parents"]
	var reversed := splice_monsters(parents[1], parents[0], false)
	reversed["level"] = fused_mon["level"]
	return reversed

## Resin Extractor: safely splits a fused creature back into both parents.
static func defuse_monster(fused_mon: Dictionary) -> Array:
	if not fused_mon.get("is_fused", false) or not fused_mon.has("parents"):
		return [fused_mon]
	return fused_mon["parents"]
