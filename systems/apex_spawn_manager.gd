class_name ApexSpawnManager
extends RefCounted

## Legends: Arceus-Inspired Alpha / Apex Wild Spawns & Mass Outbreak Director
## (res://systems/apex_spawn_manager.gd).
##  - Apex Wild Spawns: Oversized (1.35x) overworld creatures with glowing crimson eyes &
##    dark-amber aura, higher level (+3..+5), guaranteed 3+ perfect IVs (31), rare Egg/Tutor
##    Move, and guaranteed Exp. Candy + Amber Shard drops on defeat or capture!
##  - Mass Outbreaks: Dynamic periodic alerts on [M] Map ("A Mass Outbreak of [Species] has
##    been spotted near [Route]!"), spawning 6–8 clustered creatures with +4x Shiny AND
##    +4x Anomaly Variant odds until cleared or the in-game day rolls over.

const APEX_SCALE_MULT: float = 1.35
const APEX_MIN_PERFECT_IVS: int = 3
const OUTBREAK_CLUSTER_MIN: int = 6
const OUTBREAK_CLUSTER_MAX: int = 8
const OUTBREAK_SHINY_ANOMALY_MULT: float = 4.0

const APEX_ROUTE_SPECIES: Dictionary = {
	"route_1": ["velorix", "tricerock", "archaeoplume"],
	"caldera_flats": ["pyrodon", "ashenmaw", "tricerock"],
	"fernwood_canopy": ["verdalo", "resinmaw", "monsoodon"],
	"storm_glass_lattice": ["pteravolt", "fulgurops", "aerodactyl"],
	"kpg_central_spire": ["spinosurge", "gildodon", "tyrunt"],
}

const APEX_EXP_CANDY_DROPS: Array[String] = [
	"exp_candy_m",
	"exp_candy_l",
]


static func create_apex_wild_encounter(
	zone_id: String,
	route_avg_level: int = 10,
	species_override: String = "",
	force_shiny: bool = false
) -> Dictionary:
	## Spawns a fully configured Alpha / Apex Wild Creature (Section 2B):
	##  - 1.35x visual scale flag, glowing crimson eyes & crimson Alpha aura metadata
	##  - +6 to +8 levels above zone wild cap
	##  - >= 3 perfect IVs (31)
	##  - Injected rare/mastered move outside normal level-up pool
	##  - Guaranteed 1-2 Relic Shards + Exp. Candy drop payload on defeat or capture!
	var cfg := BalanceConfig.get_active()
	var clean_z := zone_id.strip_edges().to_lower()
	var pool: Array = APEX_ROUTE_SPECIES.get(clean_z, APEX_ROUTE_SPECIES["route_1"]) as Array
	var sp := species_override.strip_edges().to_lower()
	if sp.is_empty() or (GameState != null and not GameState.has_species(sp)):
		sp = str(pool[randi() % pool.size()])
		if GameState != null and not GameState.has_species(sp):
			sp = "velorix"

	var is_sh: bool = cfg.roll_alpha_is_shiny(GameState.has_shiny_charm() if GameState != null else false, force_shiny)
	var base_enc := GameState.prepare_wild_encounter(sp, maxi(6, route_avg_level), GameState.BASE_SHINY_ODDS, is_sh, true)
	base_enc["is_shiny"] = is_sh
	var apex := GameState.upgrade_encounter_to_alpha(base_enc, maxi(6, route_avg_level))
	apex["is_apex_wild"] = true
	apex["is_alpha"] = true
	apex["overworld_scale"] = cfg.alpha_sprite_scale
	apex["battle_scale"] = cfg.alpha_sprite_scale
	apex["has_crimson_eyes"] = true
	apex["has_dark_amber_aura"] = true
	apex["has_alpha_aura"] = true
	return apex


static func grant_apex_victory_drops(encounter: Dictionary) -> Array[String]:
	## Grants 1-2 Relic Shards + Exp. Candy & bonus loot on defeating or capturing an Alpha spawn!
	var awarded: Array[String] = []
	if GameState == null or not (bool(encounter.get("is_alpha", false)) or bool(encounter.get("is_apex_wild", false))):
		return awarded
	var cfg := BalanceConfig.get_active()
	var shards := clampi(int(encounter.get("alpha_relic_shards", randi_range(cfg.alpha_relic_shards_min, cfg.alpha_relic_shards_max))), cfg.alpha_relic_shards_min, cfg.alpha_relic_shards_max)
	GameState.add_relic_shards(shards, false)
	for _s in range(shards):
		awarded.append("relic_shard")
	var drops: Array = encounter.get("guaranteed_drops", ["exp_candy_m", "amber_shard"]) as Array
	for raw_d in drops:
		var item_id := str(raw_d).strip_edges().to_lower()
		if not item_id.is_empty():
			GameState.bag[item_id] = int(GameState.bag.get(item_id, 0)) + 1
			awarded.append(item_id)
	return awarded


static func trigger_mass_outbreak_alert(
	zone_id: String = "",
	species_id: String = "",
	cluster_count: int = -1
) -> Dictionary:
	## Triggers a Mass Outbreak (6–8 spawns, +4x Shiny & Anomaly Variant odds) and emits the canonical
	## [M] Map alert text: "A Mass Outbreak of [Species] has been spotted near [Route]!"
	var ob := MassOutbreakManager.trigger_mass_outbreak(zone_id, species_id, cluster_count)
	if ob.is_empty():
		return {}
	ob["anomaly_mult"] = OUTBREAK_SHINY_ANOMALY_MULT
	ob["shiny_mult"] = OUTBREAK_SHINY_ANOMALY_MULT
	ob["alert_text"] = "A Mass Outbreak of %s has been spotted near %s!" % [
		str(ob.get("display_name", "Mesozoic")),
		str(ob.get("route_label", "Route 1")),
	]
	if GameState != null:
		GameState.active_mass_outbreak = ob.duplicate(true)
	return ob


static func get_outbreak_shiny_and_anomaly_multiplier(zone_id: String) -> float:
	var ob := MassOutbreakManager.get_active_outbreak_for_zone(zone_id)
	if ob.is_empty():
		return 1.0
	return OUTBREAK_SHINY_ANOMALY_MULT


static func on_day_rollover() -> void:
	## Clears stale Mass Outbreaks cleanly when the in-game day rolls over!
	MassOutbreakManager.clear_outbreak()


static func count_perfect_ivs(mon: Dictionary) -> int:
	var ivs: Variant = mon.get("ivs", {})
	if not (ivs is Dictionary):
		return 0
	var cnt := 0
	for v in (ivs as Dictionary).values():
		if int(v) >= 31:
			cnt += 1
	return cnt
