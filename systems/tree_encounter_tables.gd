class_name TreeEncounterTables
extends RefCounted

## Tree & Forage Encounter Tables (Mixed Original Amber Epoch Mesozoic + Canon Pokémon, ZERO Starters!):
##   1. Canopy Ambush Pool (Gen 8 Berry Tree shake ambushes):
##        Original: microrapt, trilobug, archaoplume, sapshell
##        Canon:    pineco, cherubi, burmy
##   2. Amber-Honey Tree Pool (Gen 4 Amber-Honey Trees — +2x Shiny Odds & 50% Rare Berry Hold):
##        Original: amberglow (19), nectaraptor (18), resinmaw (12), cycadwing (10), gildodon (5)
##        Canon:    combee (18), heracross (13), munchlax (5)
##      With spiced_honey_bait:
##        Doubles raw weights of ALL rare & ultra-rare species (gildodon, munchlax, cycadwing, resinmaw, heracross), then normalizes!

const CANOPY_AMBUSH_EARLY: Array[String] = ["microrapt", "trilobug", "pineco", "cherubi", "burmy"]
const CANOPY_AMBUSH_MID_LATE: Array[String] = ["archaoplume", "sapshell", "pineco", "cherubi", "burmy"]

const HONEY_COMMON_POOL: Array[String] = ["amberglow", "nectaraptor", "combee"]
const HONEY_RARE_POOL: Array[String] = ["resinmaw", "cycadwing", "heracross", "munchlax"]
const HONEY_ULTRA_RARE_SPECIES: String = "gildodon"

const HONEY_SPECIES_TABLE: Array[Dictionary] = [
	{ "species_id": "gildodon",    "tier": "ultra_rare", "base_weight": 5.0,  "spiced_mult": 2.0 },
	{ "species_id": "munchlax",    "tier": "ultra_rare", "base_weight": 5.0,  "spiced_mult": 2.0 },
	{ "species_id": "cycadwing",   "tier": "rare",       "base_weight": 10.0, "spiced_mult": 2.0 },
	{ "species_id": "resinmaw",    "tier": "rare",       "base_weight": 12.0, "spiced_mult": 2.0 },
	{ "species_id": "heracross",   "tier": "rare",       "base_weight": 13.0, "spiced_mult": 2.0 },
	{ "species_id": "nectaraptor", "tier": "common",     "base_weight": 18.0, "spiced_mult": 1.0 },
	{ "species_id": "amberglow",   "tier": "common",     "base_weight": 19.0, "spiced_mult": 1.0 },
	{ "species_id": "combee",      "tier": "common",     "base_weight": 18.0, "spiced_mult": 1.0 },
]

const HONEY_RARE_HELD_BERRIES: Array[String] = [
	"amber_sitrus_berry",
	"lum_amber_berry",
	"swift_salac_berry",
]

const ZONE_LEVEL_RANGES: Dictionary = {
	"basalt_haven":         Vector2i(5, 8),
	"route_1":              Vector2i(5, 8),
	"sparkcrag_city":       Vector2i(9, 13),
	"caldera_flats":        Vector2i(16, 22),
	"amberlink_hub":        Vector2i(22, 28),
	"fernwood_canopy":      Vector2i(26, 33),
	"canopy_basin":         Vector2i(26, 33),
	"storm_glass_lattice":  Vector2i(36, 44),
	"stormcrest_highlands": Vector2i(36, 44),
}


static func get_canopy_pool_for_zone(zone_id: String, era_theme: String = "Triassic") -> Array[String]:
	var z := zone_id.strip_edges().to_lower()
	var e := era_theme.strip_edges().to_lower()
	var raw_pool: Array[String] = CANOPY_AMBUSH_MID_LATE if (z in ["fernwood_canopy", "canopy_basin", "amberlink_hub", "storm_glass_lattice", "stormcrest_highlands", "drakeperch_summit"] or e in ["jurassic", "cretaceous"]) else CANOPY_AMBUSH_EARLY
	var out: Array[String] = []
	PortedDexLoader.ensure_loaded()
	for sp in raw_pool:
		if GameState == null or GameState.has_species(sp):
			out.append(sp)
		else:
			push_warning("[TreeEncounterTables] Missing canopy ambush species '%s' in species_data." % sp)
	return out if not out.is_empty() else ["microrapt"]


static func get_all_honey_exclusive_species() -> Array[String]:
	return ["amberglow", "nectaraptor", "resinmaw", "cycadwing", "gildodon", "combee", "heracross", "munchlax"]


static func get_all_daytime_honey_exclusive_mesozoic_species() -> Array[String]:
	return ["amberglow", "nectaraptor", "resinmaw", "cycadwing", "gildodon"]


static func get_all_tree_exclusive_species() -> Array[String]:
	var out: Array[String] = []
	for s in CANOPY_AMBUSH_EARLY:
		if not out.has(s):
			out.append(s)
	for s in CANOPY_AMBUSH_MID_LATE:
		if not out.has(s):
			out.append(s)
	for s in get_all_honey_exclusive_species():
		if not out.has(s):
			out.append(s)
	return out


static func get_zone_level(zone_id: String) -> int:
	var z := zone_id.strip_edges().to_lower()
	if ZONE_LEVEL_RANGES.has(z):
		var r: Vector2i = ZONE_LEVEL_RANGES[z] as Vector2i
		return randi_range(r.x, r.y)
	var cap: int = GameState.get_current_level_cap() if GameState != null else 12
	return clampi(cap - randi_range(4, 7), 5, 65)


static func roll_canopy_ambush_encounter(zone_id: String, era_theme: String = "Triassic", level_override: int = -1) -> Dictionary:
	## Rolls a Berry-Tree canopy ambusher (Original Mesozoic + Canon Pineco/Cherubi/Burmy, ZERO starters!).
	var pool := get_canopy_pool_for_zone(zone_id, era_theme)
	var sid: String = pool[randi() % pool.size()]
	var lv: int = level_override if level_override > 0 else get_zone_level(zone_id)
	var enc: Dictionary = GameState.create_creature(sid, lv) if GameState != null else {
		"species_id": sid,
		"display_name": sid.capitalize(),
		"level": lv,
	}
	if GameState != null:
		enc["is_shiny"] = GameState.roll_is_shiny(GameState.BASE_SHINY_ODDS)
	return {
		"species_id": sid,
		"level": lv,
		"pool_tier": "canopy_ambush",
		"encounter": enc,
	}


static func get_honey_species_weights(used_spiced_bait: bool) -> Dictionary:
	## Returns raw weights per species (Spiced Honey Bait strictly doubles ALL Rare & Ultra-Rare species!):
	##   Normal: amberglow=19, nectaraptor=18, combee=18, heracross=13, resinmaw=12, cycadwing=10, munchlax=5, gildodon=5 (sum=100)
	##   Spiced: doubles heracross/resinmaw/cycadwing/munchlax/gildodon (sum=145)
	var weights: Dictionary = {}
	for entry in HONEY_SPECIES_TABLE:
		var sid := str(entry["species_id"])
		var w: float = float(entry["base_weight"]) * (float(entry["spiced_mult"]) if used_spiced_bait else 1.0)
		weights[sid] = w
	return weights


static func get_honey_normalized_odds(used_spiced_bait: bool) -> Dictionary:
	## Returns exact normalized probabilities summing to 1.0!
	var weights := get_honey_species_weights(used_spiced_bait)
	var total := 0.0
	for w in weights.values():
		total += float(w)
	var norm: Dictionary = {}
	for sid in weights.keys():
		norm[sid] = float(weights[sid]) / maxf(1.0, total)
	return norm


static func get_honey_tier_odds(used_spiced_bait: bool) -> Dictionary:
	## Aggregated tier probabilities derived directly from normalized species weights.
	var norm := get_honey_normalized_odds(used_spiced_bait)
	return {
		"common": float(norm.get("amberglow", 0.0)) + float(norm.get("nectaraptor", 0.0)) + float(norm.get("combee", 0.0)),
		"rare": float(norm.get("resinmaw", 0.0)) + float(norm.get("cycadwing", 0.0)) + float(norm.get("heracross", 0.0)),
		"ultra_rare": float(norm.get("gildodon", 0.0)) + float(norm.get("munchlax", 0.0)),
	}


static func roll_honey_tree_encounter(
	zone_id: String,
	used_spiced_bait: bool = false,
	level_override: int = -1,
	forced_roll: float = -1.0
) -> Dictionary:
	## Rolls a Honey-Tree encounter (Original Mesozoic + Canon Combee/Heracross/Munchlax)
	## with +2x Shiny Odds and 50% Chance to hold a Rare Berry (Gildodon ALWAYS holds Lum-Amber Berry!).
	PortedDexLoader.ensure_loaded()
	var norm := get_honey_normalized_odds(used_spiced_bait)
	var r: float = clampf(forced_roll, 0.0, 0.9999) if forced_roll >= 0.0 else randf()
	var acc := 0.0
	var sid := "amberglow"
	var tier := "common"
	for entry in HONEY_SPECIES_TABLE:
		var cand := str(entry["species_id"])
		acc += float(norm.get(cand, 0.0))
		if r < acc:
			sid = cand
			tier = str(entry["tier"])
			break

	if GameState != null and not GameState.has_species(sid):
		push_warning("[TreeEncounterTables] Missing honey species '%s' — substituting 'amberglow'." % sid)
		sid = "amberglow"

	var lv: int = level_override if level_override > 0 else get_zone_level(zone_id)
	var enc: Dictionary = GameState.create_creature(sid, lv) if GameState != null else {
		"species_id": sid,
		"display_name": sid.capitalize(),
		"level": lv,
	}

	# Honey-Tree-Exclusive Bonus 1: Boosted 1/25 pre-Charm (1/12 with Shiny Charm) + Pity Counter!
	var boosted_odds: int = GameState.get_effective_shiny_odds_denominator(GameState.BOOSTED_SHINY_ODDS, true) if GameState != null else 25
	enc["is_shiny"] = GameState.roll_is_shiny(GameState.BOOSTED_SHINY_ODDS, true, true, sid) if GameState != null else ((randi() % 25) == 0)

	# Honey-Tree-Exclusive Bonus 2: Gildodon always holds Lum-Amber Berry; others have 50% Rare Berry hold!
	if sid == HONEY_ULTRA_RARE_SPECIES:
		enc["held_item"] = "lum_amber_berry"
	elif randf() < 0.50:
		enc["held_item"] = HONEY_RARE_HELD_BERRIES[randi() % HONEY_RARE_HELD_BERRIES.size()]

	return {
		"species_id": sid,
		"level": lv,
		"tier": tier,
		"used_spiced_bait": used_spiced_bait,
		"shiny_odds_denominator": boosted_odds,
		"held_item": str(enc.get("held_item", "")),
		"encounter": enc,
	}
