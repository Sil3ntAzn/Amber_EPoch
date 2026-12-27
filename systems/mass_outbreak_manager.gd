class_name MassOutbreakManager
extends RefCounted

## Dynamic Overworld Mass Outbreak Manager backed by GameState.active_mass_outbreak.
## Periodically triggers on day rollover or outdoor route transitions (and supports direct QA hooks):
##  - Announces via a sleek toast banner and marks the route with a pulsing amber-crimson icon on TownMapUI.
##  - Spawns 6-8 clustered overworld creatures of a single featured species (rare fossils, weather
##    exclusives, or fan-favorite canon natives) with a 4x Shiny boost.
##  - Clears cleanly once all outbreak spawns are caught/defeated ("The Mass Outbreak has subsided!").

const MIN_CLUSTER_COUNT: int = 6
const MAX_CLUSTER_COUNT: int = 8
const OUTBREAK_SHINY_MULT: float = 4.0

const OUTBREAK_ROUTES: Array[Dictionary] = [
	{ "zone_id": "route_1",             "habitat_id": "cycad_trail",      "label": "Route 1 — Cycad Trail" },
	{ "zone_id": "caldera_flats",       "habitat_id": "basalt_caldera",   "label": "Caldera Flats" },
	{ "zone_id": "fernwood_canopy",     "habitat_id": "sunlit_canopy",    "label": "Canopy Basin" },
	{ "zone_id": "storm_glass_lattice", "habitat_id": "obsidian_peak",    "label": "Stormcrest Highlands" },
	{ "zone_id": "kpg_central_spire",   "habitat_id": "obsidian_peak",    "label": "Drakeperch Summit" },
]

const FEATURED_SPECIES_POOL: PackedStringArray = [
	"archaoplume", "gildodon", "ashenmaw", "monsoodon", "fulgurops",
	"eevee", "riolu", "gible", "audino", "chansey", "velorix", "amberglow",
]


static func get_active_outbreak() -> Dictionary:
	if GameState == null or GameState.active_mass_outbreak.is_empty():
		return {}
	if int(GameState.active_mass_outbreak.get("remaining", 0)) <= 0:
		return {}
	return GameState.active_mass_outbreak


static func get_active_outbreak_for_zone(zone_id: String) -> Dictionary:
	var ob := get_active_outbreak()
	if ob.is_empty():
		return {}
	var clean_z := zone_id.strip_edges().to_lower()
	var ob_z := str(ob.get("zone_id", "")).strip_edges().to_lower()
	if ob_z == clean_z:
		return ob
	if GameState != null and GameState._canonical_map_zone_id(ob_z) == GameState._canonical_map_zone_id(clean_z):
		return ob
	return {}


static func trigger_mass_outbreak(
	zone_id: String = "",
	species_id: String = "",
	cluster_count: int = -1
) -> Dictionary:
	if GameState == null:
		return {}
	PortedDexLoader.ensure_loaded()

	var route_spec: Dictionary = OUTBREAK_ROUTES[0]
	var req_z := zone_id.strip_edges().to_lower()
	if not req_z.is_empty():
		for r in OUTBREAK_ROUTES:
			if str(r["zone_id"]) == req_z:
				route_spec = r
				break
	else:
		# Pick a discovered outdoor route (always includes route_1 as fallback)
		var eligible: Array[Dictionary] = []
		for r in OUTBREAK_ROUTES:
			if GameState.visited_zones.has(str(r["zone_id"])) or str(r["zone_id"]) == "route_1":
				eligible.append(r)
		route_spec = eligible[randi() % eligible.size()] if not eligible.is_empty() else OUTBREAK_ROUTES[0]

	var chosen_sp := species_id.strip_edges().to_lower()
	if chosen_sp.is_empty() or not GameState.has_species(chosen_sp) or HabitatEncounterTables.is_starter_species(chosen_sp):
		var valid_sp: Array[String] = []
		for cand in FEATURED_SPECIES_POOL:
			if GameState.has_species(cand) and not HabitatEncounterTables.is_starter_species(cand):
				valid_sp.append(cand)
		chosen_sp = valid_sp[randi() % valid_sp.size()] if not valid_sp.is_empty() else "archaoplume"

	var cnt: int = clampi(cluster_count, MIN_CLUSTER_COUNT, MAX_CLUSTER_COUNT) if cluster_count > 0 else randi_range(MIN_CLUSTER_COUNT, MAX_CLUSTER_COUNT)
	var sp_meta := GameState.get_species_data(chosen_sp)
	var disp_name := str(sp_meta.get("display_name", chosen_sp.capitalize()))

	GameState.active_mass_outbreak = {
		"zone_id": str(route_spec["zone_id"]),
		"habitat_id": str(route_spec["habitat_id"]),
		"route_label": str(route_spec["label"]),
		"species_id": chosen_sp,
		"display_name": disp_name,
		"total": cnt,
		"remaining": cnt,
		"shiny_mult": OUTBREAK_SHINY_MULT,
		"announced": false,
	}
	var announcement := "MASS OUTBREAK! Wild %s spotted on %s! (Rare Glimmer)" % [disp_name, str(route_spec["label"])]
	GameState.mass_outbreak_changed.emit(GameState.active_mass_outbreak.duplicate(true), announcement)
	return GameState.active_mass_outbreak.duplicate(true)


static func maybe_roll_outbreak_on_transition(current_zone_id: String, force_chance: float = 0.14) -> Dictionary:
	if GameState == null or not get_active_outbreak().is_empty():
		return get_active_outbreak()
	if not bool(GameState.get_flag(GameState.StoryFlags.HAS_STARTER, false)):
		return {}
	if randf() < clampf(force_chance, 0.0, 1.0):
		var target_z := current_zone_id if current_zone_id in ["route_1", "caldera_flats", "fernwood_canopy", "storm_glass_lattice", "kpg_central_spire"] else ""
		return trigger_mass_outbreak(target_z)
	return {}


static func on_outbreak_creature_resolved() -> Dictionary:
	if GameState == null or GameState.active_mass_outbreak.is_empty():
		return { "subsided": false, "remaining": 0, "message": "" }
	var rem: int = maxi(0, int(GameState.active_mass_outbreak.get("remaining", 1)) - 1)
	GameState.active_mass_outbreak["remaining"] = rem
	if rem <= 0:
		GameState.active_mass_outbreak.clear()
		var msg := "The Mass Outbreak has subsided!"
		GameState.mass_outbreak_changed.emit({}, msg)
		return { "subsided": true, "remaining": 0, "message": msg }
	GameState.mass_outbreak_changed.emit(GameState.active_mass_outbreak.duplicate(true), "")
	return { "subsided": false, "remaining": rem, "message": "" }


static func clear_outbreak() -> void:
	if GameState == null:
		return
	if not GameState.active_mass_outbreak.is_empty():
		GameState.active_mass_outbreak.clear()
		GameState.mass_outbreak_changed.emit({}, "The Mass Outbreak has subsided!")
