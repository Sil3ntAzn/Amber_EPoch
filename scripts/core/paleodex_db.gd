class_name PaleodexDB
extends Object

## Static Paleodex database query facade backed by GameState.PALEODEX_CATALOG.


static func get_total_species_count() -> int:
	if GameState != null:
		return GameState.PALEODEX_CATALOG.size()
	return 0


static func get_basin_species_count() -> int:
	if GameState != null:
		return GameState.get_basin_paleodex_catalog().size()
	return 0


static func get_caught_species_count() -> int:
	if GameState != null:
		return int(GameState.get_paleodex_counts().get("caught", 0))
	return 0


static func is_complete() -> bool:
	var total := get_total_species_count()
	return total > 0 and get_caught_species_count() >= total
