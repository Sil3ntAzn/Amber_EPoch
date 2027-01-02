extends RefCounted

## Expeditions preserve the authored early-game pools and the one-time
## encounters. A Champion can deliberately track a missing species on foot.
const Trail = preload("res://scripts/world/legendary_trail.gd")
const Towns = preload("res://scripts/quests/guardian_trails.gd")
const SITES := {
	"Normal": ["fernhollow", "grove", "Orchard Verge", "cycad_trail"],
	"Grass": ["cycad_spire", "grove", "Seedfall Walk", "sunlit_canopy"],
	"Bug": ["fernhollow", "mire", "Cicada Bend", "amber_marsh"],
	"Flying": ["drakeperch", "tower", "Kite Steps", "obsidian_peak"],
	"Dragon": ["drakeperch", "caldera", "The Moult", "obsidian_peak"],
	"Water": ["tideglass_cove", "lagoon", "Ebbtide Nursery", "tidepool_coast"],
	"Fire": ["ashcradle", "crater", "Kiln Fields", "basalt_caldera"],
	"Rock": ["ochrebasin", "cave", "Chisel Quarry", "basalt_caldera"],
	"Ground": ["basalt_haven", "cave", "Burrow Cut", "basalt_caldera"],
	"Fighting": ["rimwatch_camp", "ruins", "Old Drill Yard", "obsidian_peak"],
	"Electric": ["sparkcrag", "turbine", "Relay Ridge", "obsidian_peak"],
	"Steel": ["sparkcrag", "foundry", "The Scrap Line", "storm_caverns"],
	"Poison": ["bogstilt", "mire", "Copper Fen", "amber_marsh"],
	"Ghost": ["ochrebasin", "vault", "The Powder Store", "basalt_caldera"],
	"Dark": ["bogstilt", "ruins", "Last Lantern", "amber_marsh"],
	"Ice": ["frosthearth", "ice", "Drift Shelf", "obsidian_peak"],
	"Fairy": ["cycad_spire", "grove", "Moon Orchard", "sunlit_canopy"],
	"Psychic": ["rimwatch_camp", "lab", "Quiet Array", "storm_caverns"],
	"Synapse": ["basalt_haven", "rift", "Chasm Nursery", "obsidian_peak"],
}
const RESERVES := {
	"monsoodon":"Water", "fulgurops":"Electric", "ashenmaw":"Fire",
	"gondwaroot":"Grass", "glaciomast":"Ice", "voltaeryx":"Electric",
	"solatitan":"Fire", "tarwraith":"Ghost", "quetzalquaza":"Grass",
	"chronofossil":"Psychic", "calderex":"Fire", "chicxulith":"Rock",
	"aetheronyx":"Dragon", "aurevoir":"Fairy", "audino":"Normal",
	"nautilore":"Water", "thalassor":"Water",
}


static func route(id: String) -> Dictionary:
	var data := GameState.get_species_data(id)
	var types: Array = data.get("types", [])
	var group := str(RESERVES.get(id, str(types[0]).capitalize() if not types.is_empty() else "Normal"))
	if TyranidSpeciesDB.is_tyranid(id):
		group = "Synapse"
	elif not RESERVES.has(id) and types.size() > 1:
		# Prefer a relevant specialist habitat for large mixed families.
		var second := str(types[1]).capitalize()
		if second in ["Flying", "Ice", "Ghost", "Steel", "Dragon", "Poison", "Fairy"]:
			group = second
	var site: Array = SITES[group]
	var bp: Dictionary = Trail.blueprint(id)
	var fixed := ChronoRiftManager.has_canon_domain(id)
	var rare := GameState.is_legendary_species(id) or fixed
	var level := 76 if rare else (61 if group == "Synapse" else 54)
	return {
		"species": id, "label": str(data.get("display_name", id.capitalize())),
		"group": "Lost trails" if fixed else group, "types": " / ".join(types),
		"departure": str(bp.get("departure", site[0])), "trail": str(bp.get("trail", site[1])),
		"domain_name": str(bp.get("domain_name", site[2])), "habitat": str(site[3]),
		"level": level, "fixed": fixed, "legendary": rare,
	}


# The national catalog also includes legendary survey targets without
# a dedicated 3D domain. Keep those in the same destination index.
static func legendary_routes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in GameState.get_national_paleodex_catalog():
		var id := str(entry.id)
		if ChronoRiftManager.has_canon_domain(id) or GameState.is_legendary_species(id):
			result.append(route(id))
	return result


static func catalog() -> Dictionary:
	var groups := {}
	var rifts := {}
	for tier in ChronoRiftManager.get_rift_tiers():
		for entry in ChronoRiftManager.get_available_rift_species(tier.tier_id, false):
			rifts[entry.species_id] = true
	for spec in GameState.get_national_paleodex_catalog():
		var id := str(spec.id)
		if rifts.has(id): continue
		var info := route(id)
		var group: String = info.group
		if not groups.has(group): groups[group] = []
		var mark := "+ " if GameState.is_species_caught(id) else ""
		groups[group].append([id, mark + info.label, info])
	for group in groups:
		groups[group].sort_custom(func(a, b): return a[2].label < b[2].label)
	return groups


static func restriction(info: Dictionary, town: String) -> String:
	if not GameState.is_prime_sovereign and not GameState.get_flag("champion_defeated", false):
		return "Win the League to lead field surveys."
	if info.group == "Synapse" and not GameState.get_flag("synapse_swarmlord_resolved", false):
		return "Resolve Operation Synapse at the chasm."
	if info.species == "quetzalquaza" and SideStoryManager.get_step(SideStoryManager.STORY_SUN_PLUME) < 3:
		return "Follow the Sun Plume Covenant in Cycadia first."
	if info.legendary and GameState.is_species_caught(info.species):
		return "Already recorded."
	if town != info.departure: return "Depart from " + Towns.town(info.departure) + "."
	if GameState.get_first_battle_ready_party_index() < 0: return "Rest your party first."
	return ""


static func battle(info: Dictionary) -> Dictionary:
	# A fixed domain rolls its own encounter on arrival. Starting a hike
	# must not mark a sighting or consume a second shiny roll.
	var encounter := GameState.create_creature(info.species, info.level) if info.fixed else GameState.prepare_wild_encounter(info.species, info.level)
	var ctx := {
		"mode":"wild", "source":"field_survey", "encounter":encounter,
		"enemy_species_id":info.species, "enemy_level":info.level, "is_legendary":info.legendary,
		"habitat_id":info.habitat, "arena_theme":info.habitat, "domain_trail":info.trail,
		"allow_catch":true, "enter_canon_domain":info.fixed,
	}
	# The lookout can be in a different biome from the departure town.
	ctx.field_effect_id = preload("res://scripts/hd2d/battle_venue.gd").domain_field(info.trail)
	if MissionManager.WEATHER_EXCLUSIVES.has(info.species):
		# A separate habitat roll would hide the required storm on the HUD.
		ctx.weather = GameState.Weather.NONE
		ctx.overworld_weather = MissionManager.WEATHER_EXCLUSIVES[info.species]
	return ctx
