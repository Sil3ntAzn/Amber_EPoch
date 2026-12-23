class_name GameModeConfig
extends RefCounted

## New Game Replayability Mode & Seeded Randomizer Engine (res://scripts/core/game_mode_config.gd).
## Stored per save slot in GameState.game_mode & GameState.game_mode_config:
##  - CLASSIC: Hand-crafted Kindle Isles Mesozoic progression & encounter tables.
##  - REMIX_WILD_FUSIONS: Expanded route pools with natural Wild Fusions in tall grass/caves
##    and remixed Warden/Gym team compositions.
##  - RANDOMIZER: Seeded randomizer with granular toggles for Wild Encounters, Starters,
##    Gift/Static Creatures, and Item Pickups while strictly protecting Key Items & story bosses.

const MODE_CLASSIC: String = "CLASSIC"
const MODE_REMIX_WILD_FUSIONS: String = "REMIX_WILD_FUSIONS"
const MODE_RANDOMIZER: String = "RANDOMIZER"

const VALID_MODES: Array[String] = [
	MODE_CLASSIC,
	MODE_REMIX_WILD_FUSIONS,
	MODE_RANDOMIZER,
]

## Key Items & Progression Essentials strictly protected from Randomizer item swaps (zero softlocks!)
const PROTECTED_KEY_ITEMS: Array[String] = [
	"ptero_whistle",
	"paleo_bike",
	"bicycle",
	"amber_cutter",
	"tide_raft",
	"cliff_claw",
	"old_paleo_rod",
	"good_paleo_rod",
	"super_paleo_rod",
	"old_amber_rod",
	"good_amber_rod",
	"super_amber_rod",
	"amber_gourd_pail",
	"challenger_beacon",
	"shiny_charm",
	"running_shoes",
	"thermal_skimmer",
	"sonic_breaker",
	"conduit_grapple",
	"amber_drive_sprocket",
	"starlight_tablet",
	"dna_splicer",
]

## Mandatory Story Bosses strictly protected from Randomizer swaps
const PROTECTED_STORY_BOSS_SPECIES: Array[String] = [
	"ignition_fossil",
	"conduit_fossil",
	"extinction_fossil",
]

## Curated non-starter, non-legendary Basin + Canon pool for safe seeded Randomizer / Remix Fusion swaps
const SAFE_SPECIES_POOL: Array[String] = [
	"microrapt",
	"trilobug",
	"sapshell",
	"archaeoplume",
	"velorix",
	"tricerock",
	"pteravolt",
	"nautilore",
	"thalassor",
	"spinosurge",
	"amberglow",
	"nectaraptor",
	"resinmaw",
	"cycadwing",
	"gildodon",
	"ashenmaw",
	"monsoodon",
	"fulgurops",
	"pikachu",
	"eevee",
	"cranidos",
	"shieldon",
	"tyrunt",
	"amaura",
	"aerodactyl",
	"omanyte",
	"kabuto",
	"anorith",
	"lileep",
	"relicanth",
	"larvitar",
	"gible",
]

## Safe consumable / held item pickup pool for Randomizer item swaps (never overwrites Key Items!)
const SAFE_PICKUP_ITEM_POOL: Array[String] = [
	"amber_orb",
	"great_orb",
	"ultra_orb",
	"super_potion",
	"hyper_potion",
	"scent_repel",
	"super_repel",
	"max_repel",
	"amber_lure",
	"oran_sap_berry",
	"amber_sitrus_berry",
	"lum_amber_berry",
	"leftovers",
	"life_orb",
	"focus_sash",
	"amber_bottle_cap",
	"ability_capsule",
	"adamant_mint",
	"modest_mint",
	"jolly_mint",
	"timid_mint",
]

## Natural Wild Fusion rate inside tall grass/caves during REMIX_WILD_FUSIONS mode
const REMIX_WILD_FUSION_CHANCE: float = 0.35


static func default_config() -> Dictionary:
	return {
		"mode": MODE_CLASSIC,
		"seed": 20260401,
		"randomize_wild_encounters": true,
		"randomize_starters": true,
		"randomize_gifts_statics": false,
		"randomize_item_pickups": false,
		"protect_key_items_and_bosses": true,
		"extinction_mode": false,
		"difficulty_mode": DifficultyManager.DIFFICULTY_STANDARD,
		"soft_level_caps_enabled": false,
		"minimal_grinding_enabled": false,
	}


static func sanitize_mode(raw_mode: String) -> String:
	var k := raw_mode.strip_edges().to_upper()
	if k == "REMIX" or k == "WILD_FUSIONS" or k == "REMIX_WILD_FUSIONS":
		return MODE_REMIX_WILD_FUSIONS
	if k == "RANDOM" or k == "RANDOMIZER":
		return MODE_RANDOMIZER
	return MODE_CLASSIC


static func normalize_config(raw: Dictionary) -> Dictionary:
	var out := default_config()
	if raw.is_empty():
		return out
	out["mode"] = sanitize_mode(str(raw.get("mode", MODE_CLASSIC)))
	var s_val := int(raw.get("seed", 20260401))
	out["seed"] = maxi(1, absi(s_val)) if s_val != 0 else 20260401
	out["randomize_wild_encounters"] = bool(raw.get("randomize_wild_encounters", true))
	out["randomize_starters"] = bool(raw.get("randomize_starters", true))
	out["randomize_gifts_statics"] = bool(raw.get("randomize_gifts_statics", false))
	out["randomize_item_pickups"] = bool(raw.get("randomize_item_pickups", false))
	out["protect_key_items_and_bosses"] = true
	out["extinction_mode"] = bool(raw.get("extinction_mode", false))
	out["difficulty_mode"] = DifficultyManager.sanitize_difficulty(str(raw.get("difficulty_mode", DifficultyManager.DIFFICULTY_STANDARD)))
	out["soft_level_caps_enabled"] = bool(raw.get("soft_level_caps_enabled", false))
	out["minimal_grinding_enabled"] = bool(raw.get("minimal_grinding_enabled", false))
	return out


static func get_active_mode() -> String:
	if GameState != null:
		return sanitize_mode(str(GameState.game_mode))
	return MODE_CLASSIC


static func get_active_config() -> Dictionary:
	if GameState != null and GameState.game_mode_config is Dictionary:
		return normalize_config(GameState.game_mode_config)
	return default_config()


static func is_key_item_protected(item_id: String) -> bool:
	var k := item_id.strip_edges().to_lower()
	return PROTECTED_KEY_ITEMS.has(k) or k.begins_with("key_")


static func is_story_boss_protected(species_id: String) -> bool:
	return PROTECTED_STORY_BOSS_SPECIES.has(species_id.strip_edges().to_lower())


static func _deterministic_index(seed_val: int, salt: String, modulo: int) -> int:
	if modulo <= 0:
		return 0
	var combined := "%d::%s" % [seed_val, salt]
	var h: int = 2166136261
	for i in range(combined.length()):
		h = int((h ^ combined.unicode_at(i)) * 16777619) & 0x7FFFFFFF
	return absi(h) % modulo


static func _get_valid_species_pool() -> Array[String]:
	var pool: Array[String] = []
	for sp in SAFE_SPECIES_POOL:
		if GameState == null or GameState.has_species(sp):
			pool.append(sp)
	if pool.is_empty():
		pool.append("microrapt")
	return pool


static func apply_mode_to_wild_encounter(
	zone_id: String,
	base_enc: Dictionary,
	force_remix_fusion_roll: float = -1.0
) -> Dictionary:
	## Transforms a rolled wild encounter according to active GameState.game_mode:
	##  - CLASSIC: returns hand-crafted encounter unchanged.
	##  - REMIX_WILD_FUSIONS: spawns natural Wild Fusions in tall grass/caves!
	##  - RANDOMIZER: deterministic seeded species swap (when randomize_wild_encounters is On).
	if base_enc.is_empty():
		return base_enc
	var cfg := get_active_config()
	var mode := str(cfg["mode"])
	var sp := str(base_enc.get("species_id", "microrapt")).strip_edges().to_lower()
	if is_story_boss_protected(sp):
		return base_enc

	if mode == MODE_CLASSIC:
		return base_enc

	var lv := clampi(int(base_enc.get("level", 5)), 2, 95)
	var is_sh := bool(base_enc.get("is_shiny", false))
	var pool := _get_valid_species_pool()

	if mode == MODE_REMIX_WILD_FUSIONS:
		var r_val := force_remix_fusion_roll if force_remix_fusion_roll >= 0.0 else randf()
		if r_val < REMIX_WILD_FUSION_CHANCE and pool.size() >= 2:
			var partner_idx := _deterministic_index(int(cfg["seed"]) + randi() % 97, "remix:%s:%s" % [zone_id, sp], pool.size())
			var body_sp := pool[partner_idx]
			if body_sp == sp:
				body_sp = pool[(partner_idx + 1) % pool.size()]
			var fused := PostgameEncounterManager.create_fused_creature(sp, body_sp, lv, is_sh, false)
			fused["is_wild_remix_fusion"] = true
			fused["time_phase"] = str(base_enc.get("time_phase", "day"))
			fused["weather"] = int(base_enc.get("weather", 0))
			return fused
		return base_enc

	if mode == MODE_RANDOMIZER and bool(cfg.get("randomize_wild_encounters", true)):
		var idx := _deterministic_index(int(cfg["seed"]), "wild:%s:%s" % [zone_id.to_lower(), sp], pool.size())
		var new_sp := pool[idx]
		var rand_mon := GameState.create_creature(new_sp, lv) if GameState != null else base_enc.duplicate(true)
		rand_mon["is_shiny"] = is_sh
		rand_mon["is_randomized"] = true
		rand_mon["original_species_id"] = sp
		rand_mon["time_phase"] = str(base_enc.get("time_phase", "day"))
		rand_mon["weather"] = int(base_enc.get("weather", 0))
		return rand_mon

	return base_enc


static func resolve_warden_roster_for_mode(trial_id: String, base_roster: Array[Dictionary]) -> Array[Dictionary]:
	## In REMIX_WILD_FUSIONS mode, remixes Apex Warden / Gym teams with cohesive Mesozoic fusions!
	var mode := get_active_mode()
	if mode != MODE_REMIX_WILD_FUSIONS or base_roster.is_empty():
		return base_roster
	var cfg := get_active_config()
	var pool := _get_valid_species_pool()
	var out: Array[Dictionary] = []
	for i in range(base_roster.size()):
		var mon: Dictionary = (base_roster[i] as Dictionary).duplicate(true)
		var h_sp := str(mon.get("species_id", "tricerock")).strip_edges().to_lower()
		if i == base_roster.size() - 1 or (i % 2 == 0):
			var b_idx := _deterministic_index(int(cfg["seed"]), "warden:%s:%d:%s" % [trial_id, i, h_sp], pool.size())
			var b_sp := pool[b_idx]
			if b_sp == h_sp:
				b_sp = pool[(b_idx + 1) % pool.size()]
			var lv := maxi(5, int(mon.get("level", 14)))
			var fused := PostgameEncounterManager.create_fused_creature(h_sp, b_sp, lv, bool(mon.get("is_shiny", false)), false)
			fused["is_remix_warden_ace"] = true
			out.append(fused)
		else:
			out.append(mon)
	return out


static func resolve_starter_choices(default_starters: Array[String] = ["kindlony", "finnyx", "cycylo"]) -> Array[String]:
	var cfg := get_active_config()
	if str(cfg["mode"]) != MODE_RANDOMIZER or not bool(cfg.get("randomize_starters", true)):
		return default_starters.duplicate()
	var pool := _get_valid_species_pool()
	var chosen: Array[String] = []
	for i in range(default_starters.size()):
		var idx := _deterministic_index(int(cfg["seed"]), "starter:%d" % i, pool.size())
		var candidate := pool[idx]
		var guard := 0
		while chosen.has(candidate) and guard < pool.size():
			idx = (idx + 1) % pool.size()
			candidate = pool[idx]
			guard += 1
		chosen.append(candidate)
	return chosen


static func resolve_gift_species(gift_id: String, default_species: String) -> String:
	var clean_def := default_species.strip_edges().to_lower()
	if is_story_boss_protected(clean_def):
		return clean_def
	var cfg := get_active_config()
	if str(cfg["mode"]) != MODE_RANDOMIZER or not bool(cfg.get("randomize_gifts_statics", false)):
		return clean_def
	var pool := _get_valid_species_pool()
	return pool[_deterministic_index(int(cfg["seed"]), "gift:%s:%s" % [gift_id.to_lower(), clean_def], pool.size())]


static func resolve_item_pickup(pickup_id: String, default_item_id: String) -> String:
	var clean_item := default_item_id.strip_edges().to_lower()
	# Softlock Safeguard: NEVER randomize protected Key Items!
	if is_key_item_protected(clean_item):
		return clean_item
	var cfg := get_active_config()
	if str(cfg["mode"]) != MODE_RANDOMIZER or not bool(cfg.get("randomize_item_pickups", false)):
		return clean_item
	return SAFE_PICKUP_ITEM_POOL[_deterministic_index(int(cfg["seed"]), "item:%s:%s" % [pickup_id.to_lower(), clean_item], SAFE_PICKUP_ITEM_POOL.size())]
