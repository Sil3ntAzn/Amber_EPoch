class_name EncounterQoL
extends RefCounted

## Wild Encounter QoL & Sneak Back-Strike Helper (res://scripts/core/encounter_qol.gd).
## Centralizes:
##  1. Party-Wide Exp. Share (50% XP to all non-fainted bench members when OptionsMenu toggle is On).
##  2. Scent Repel / Super Repel / Max Repel level-suppression & 1-click "Use another Repel?" lookup.
##  3. Amber Lure +2x Shiny & Anomaly encounter odds multiplier.
##  4. Sneak Back-Strike bonus (1.5s opening stun + 1.5x first-orb capture rate multiplier).

const EXP_SHARE_BENCH_RATIO: float = 0.50
const BACK_STRIKE_STUN_SEC: float = 1.50
const BACK_STRIKE_CATCH_MULT: float = 1.50
const LURE_SHINY_ANOMALY_MULT: float = 2.0

const REPEL_PRIORITY: Array[String] = [
	"scent_repel",
	"repel",
	"super_repel",
	"max_repel",
]


static func _is_apex_self_fusion(mon: Dictionary) -> bool:
	if not bool(mon.get("is_fused", false)) or bool(mon.get("is_triple_fused", false)):
		return false
	if bool(mon.get("is_self_fusion", false)):
		return true
	var h := str(mon.get("head_species_id", mon.get("head_id", ""))).strip_edges().to_lower()
	var b := str(mon.get("body_species_id", mon.get("body_id", ""))).strip_edges().to_lower()
	return (not h.is_empty()) and (h == b)


static func is_exp_share_enabled() -> bool:
	if TrainerSettings != null:
		return bool(TrainerSettings.exp_share_enabled)
	return true


static func distribute_battle_exp(
	active_party_index: int,
	base_exp: int,
	auto_save: bool = true,
	enemy_level: int = -1
) -> Dictionary:
	## Distributes battle XP cleanly respecting OptionsMenu's Exp. Share (Party-Wide) toggle
	## and BalanceConfig (res://data/balance_config.tres):
	##  - Active participant earns 100% XP (with Gen 5 level-difference scaling when enemy_level > 0).
	##  - When Exp. Share is ON, all other non-fainted, non-egg party members earn bench_exp_share_ratio (50%) XP,
	##    also level-scaled against enemy_level so early bench members never over-level the party.
	##  - When Exp. Share is OFF, only the active participant earns XP.
	var exp_share_on := is_exp_share_enabled()
	var active_res: Dictionary = {}
	var shared_results: Dictionary = {}
	if GameState == null or GameState.party.is_empty():
		return {
			"active_index": active_party_index,
			"active_result": active_res,
			"exp_share_enabled": exp_share_on,
			"shared_results": shared_results,
		}

	var cfg: BalanceConfig = BalanceConfig.get_active()
	var clean_active := clampi(active_party_index, 0, GameState.party.size() - 1)
	var clean_base := maxi(0, int(round(float(maxi(0, base_exp)) * DifficultyManager.get_xp_bonus_multiplier())))
	var active_mon: Dictionary = GameState.party[clean_active]
	var active_lv := int(active_mon.get("level", 1))
	var active_exp := cfg.compute_scaled_recipient_xp(clean_base, enemy_level, active_lv, false) if enemy_level > 0 else clean_base
	if _is_apex_self_fusion(active_mon) and active_exp > 0:
		active_exp = int(round(float(active_exp) * 1.25))
	active_res = GameState.award_party_exp(clean_active, active_exp, false)

	if exp_share_on and clean_base > 0:
		var bench_ratio := cfg.bench_exp_share_ratio if cfg != null else EXP_SHARE_BENCH_RATIO
		for i in range(GameState.party.size()):
			if i == clean_active:
				continue
			var member: Dictionary = GameState.party[i]
			if bool(member.get("is_egg", false)):
				continue
			if int(member.get("hp", 0)) <= 0:
				continue
			var bench_lv := int(member.get("level", 1))
			var bench_exp := cfg.compute_scaled_recipient_xp(clean_base, enemy_level, bench_lv, true) if enemy_level > 0 else maxi(1, int(round(float(clean_base) * bench_ratio)))
			if _is_apex_self_fusion(member) and bench_exp > 0:
				bench_exp = int(round(float(bench_exp) * 1.25))
			shared_results[i] = GameState.award_party_exp(i, bench_exp, false)

	if auto_save:
		GameState.save_game()

	return {
		"active_index": clean_active,
		"active_result": active_res,
		"exp_share_enabled": exp_share_on,
		"shared_results": shared_results,
	}


static func get_lead_party_level() -> int:
	if GameState == null or GameState.party.is_empty():
		return 1
	for mon in GameState.party:
		if not (mon is Dictionary):
			continue
		if bool((mon as Dictionary).get("is_egg", false)):
			continue
		if int((mon as Dictionary).get("hp", 0)) > 0:
			return maxi(1, int((mon as Dictionary).get("level", 1)))
	return maxi(1, int(GameState.party[0].get("level", 1)))


static func should_repel_suppress_encounter(encounter_level: int) -> bool:
	if GameState == null or GameState.active_repel_steps <= 0:
		return false
	return encounter_level < get_lead_party_level()


static func find_next_repel_item_in_bag(preferred_item: String = "") -> String:
	if GameState == null:
		return ""
	var pref := preferred_item.strip_edges().to_lower()
	if not pref.is_empty() and int(GameState.bag.get(pref, 0)) > 0:
		return pref
	for rid in REPEL_PRIORITY:
		if int(GameState.bag.get(rid, 0)) > 0:
			return rid
	return ""


static func get_lure_shiny_anomaly_multiplier() -> float:
	if GameState != null and GameState.is_amber_lure_active():
		return LURE_SHINY_ANOMALY_MULT
	return 1.0


static func build_back_strike_payload(is_sneaking: bool, approached_from_behind: bool) -> Dictionary:
	var triggered := is_sneaking and approached_from_behind
	return {
		"is_back_strike": triggered,
		"banner_text": "BACK-STRIKE!" if triggered else "",
		"opening_stun_sec": BACK_STRIKE_STUN_SEC if triggered else 0.0,
		"catch_rate_multiplier": BACK_STRIKE_CATCH_MULT if triggered else 1.0,
	}
