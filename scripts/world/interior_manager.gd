extends Node
class_name InteriorManager
## Handles Pokémon Black 2 & White 2 building door transitions, interior scene warps,
## Poké Mart Buy/Sell transactions with ₽ Pokédollars, and Nurse Joy healing sequences.

signal entered_interior(interior_id: String, title: String)
signal exited_interior(return_pos: Vector3)
signal money_changed(new_amount: int)
signal item_purchased(item_id: String, qty: int, total_cost: int)

const DATA_PATH := "res://data/interiors_and_pokemart.json"

var catalog: Dictionary = {}
var money: int = 3500
var current_interior_id: String = ""
var return_overworld_pos: Vector3 = Vector3(10.5, 0.0, 34.5)

func _ready() -> void:
	if FileAccess.file_exists(DATA_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			catalog = parsed
			money = int(catalog.get("starting_money", 3500))

func get_mart_items() -> Array:
	return catalog.get("pokemart_catalog", [])

func get_interior_info(interior_id: String) -> Dictionary:
	return catalog.get("interiors", {}).get(interior_id, {})

func enter_interior(interior_id: String, player_world_pos: Vector3) -> bool:
	var info := get_interior_info(interior_id)
	if info.is_empty():
		return false
	return_overworld_pos = player_world_pos
	current_interior_id = interior_id
	emit_signal("entered_interior", interior_id, str(info.get("title", interior_id)))
	return true

func exit_to_overworld() -> Vector3:
	current_interior_id = ""
	emit_signal("exited_interior", return_overworld_pos)
	return return_overworld_pos

func buy_item(item_id: String, qty: int, bag: Dictionary) -> Dictionary:
	for entry in get_mart_items():
		if entry.get("id", "") == item_id:
			var cost := int(entry.get("price", 200)) * maxi(1, qty)
			if money < cost:
				return { "ok": false, "reason": "Not enough ₽ Pokédollars!" }
			money -= cost
			bag[item_id] = int(bag.get(item_id, 0)) + maxi(1, qty)
			emit_signal("money_changed", money)
			emit_signal("item_purchased", item_id, qty, cost)
			return { "ok": true, "cost": cost, "item_name": entry.get("name", item_id) }
	return { "ok": false, "reason": "Item not stocked." }

func add_money(amount: int) -> void:
	money = maxi(0, money + amount)
	emit_signal("money_changed", money)
