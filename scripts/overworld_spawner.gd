class_name OverworldEcosystemSpawner
extends Node3D

## Infinite Fusion 2-style visible overworld wild spawner.
## Spawns both Amber Epoch Mesozoic Primal creatures AND sprinkled IF2 Pokemon
## (plus rare wild Amber Fusions!) dynamically based on Biome + Weather.

@export var biome_id: String = "giant_fern_basin"
@export var current_weather: String = "lush"
@export var max_active_creatures: int = 8
@export var sprite_loader: IF2SpriteLoader

var _encounters: Dictionary = {}

func _ready() -> void:
	var txt := FileAccess.get_file_as_string("res://data/mesozoic_encounters.json")
	var parsed = JSON.parse_string(txt)
	if parsed is Dictionary:
		_encounters = parsed.get("biomes", {})

func roll_wild_encounter() -> Dictionary:
	var table: Array = _encounters.get(biome_id, {}).get(current_weather, [])
	if table.is_empty():
		return {}
	var total_weight := 0
	for entry in table:
		total_weight += int(entry.get("weight", 1))
	var pick := randi_range(1, max(1, total_weight))
	var acc := 0
	for entry in table:
		acc += int(entry.get("weight", 1))
		if pick <= acc:
			var lv := randi_range(int(entry.get("min_lv", 6)), int(entry.get("max_lv", 10)))
			var raw_id := str(entry["id"])
			var parts := raw_id.split(".")
			var head_id := parts[0]
			var body_id := parts[1] if parts.size() > 1 else parts[0]
			return {
				"head_id": head_id,
				"body_id": body_id,
				"is_fused": parts.size() > 1,
				"name": entry.get("name", head_id.capitalize()),
				"source": entry.get("source", "amber_epoch"),
				"level": lv,
				"behavior": entry.get("behavior", "wander"),
				"texture": sprite_loader.get_battler_texture(head_id, body_id) if sprite_loader else null,
			}
	return {}
