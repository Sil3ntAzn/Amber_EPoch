class_name SecretSuperbossManager
extends RefCounted

## Post-Game Secret Superboss — The Silent First Accord Champion (Mt. Silver Red Homage).
##
## - Location: Hidden summit peak above Caldera Ridge ("worldhearth_summit_peak"),
##   strictly gated behind winning the Apex Cup at Camp Cretacea (ACT3_APEX_CUP_CHAMPION
##   or EPOCH_COUNCIL_CLEARED / is_prime_sovereign).
## - Encounter: Silent First Accord Champion stands alone in falling volcanic snow/ash.
##   Speaking yields only "..." before launching a full 6-creature, Lv. 85–90, max-synergy
##   Fusion & Anomaly Boss Battle with a bespoke high-energy theme.
## - Rewards on defeat:
##     1. StoryFlags.POSTGAME_SUPERBOSS_DEFEATED = true
##     2. Champion's Relic Cloak (+ First Accord Gilt palette) unlocked in WardrobeUI
##     3. Golden Apex Legend Statue unlocked in BOTH Trophy Room & Secret Base
##     4. Infinite Resonance Splicers unlocked permanently!

const SUMMIT_ZONE_ID: String = "worldhearth_summit_peak"
const CHAMPION_NAME: String = "First Accord Champion"
const SILENT_DIALOGUE: String = "..."
const BOSS_BGM_ID: String = "battle_champion"

const SUPERBOSS_SPECS: Array[Dictionary] = [
	{
		"head": "lugia", "body": "ashenmaw", "level": 85,
		"anomaly": "eclipse", "item": "weakness_policy", "role": "special",
		"display_name": "Eclipse Lugiamaw",
	},
	{
		"head": "pyrodon", "body": "tyrantrum", "level": 86,
		"anomaly": "primal_rift", "item": "focus_sash", "role": "balanced",
		"display_name": "Primal Pyro-Rex",
	},
	{
		"head": "fulgurops", "body": "metagross", "level": 87,
		"anomaly": "crystal", "item": "scope_lens", "role": "mixed",
		"display_name": "Crystal Volt-Core",
	},
	{
		"head": "tidalyx", "body": "aerodactyl", "level": 88,
		"anomaly": "armored", "item": "leftovers", "role": "bulky",
		"display_name": "Armored Aero-Tide",
	},
	{
		"head": "verdalo", "body": "scizor", "level": 89,
		"anomaly": "", "item": "assault_vest", "role": "balanced",
		"display_name": "Verdant Scizalo",
	},
	{
		"head": "gildodon", "body": "ashenmaw", "level": 90,
		"anomaly": "eclipse", "item": "clear_amulet", "role": "mixed",
		"display_name": "First Accord Apex",
	},
]


static func is_summit_unlocked() -> bool:
	if GameState == null:
		return false
	return (
		bool(GameState.get_flag(StoryFlags.ACT3_APEX_CUP_CHAMPION, false))
		or bool(GameState.get_flag(StoryFlags.EPOCH_COUNCIL_CLEARED, false))
		or GameState.is_prime_sovereign
	)


static func is_superboss_defeated() -> bool:
	return GameState != null and bool(GameState.get_flag(StoryFlags.POSTGAME_SUPERBOSS_DEFEATED, false))


static func build_superboss_roster() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	for spec in SUPERBOSS_SPECS:
		var h_id: String = str(spec["head"])
		var b_id: String = str(spec["body"])
		var lv: int = int(spec["level"])
		var calc := GameState.compute_fusion_stats(h_id, b_id, lv)
		var mon: Dictionary = GameState.create_creature(h_id, lv)
		mon["is_fused"] = true
		mon["head_species_id"] = h_id
		mon["body_species_id"] = b_id
		mon["head_id"] = h_id
		mon["body_id"] = b_id
		mon["display_name"] = str(spec["display_name"])
		mon["types"] = (calc.get("types", ["Dragon", "Fire"]) as Array).duplicate()
		mon["base_stats"] = (calc.get("base_stats", mon.get("base_stats", {})) as Dictionary).duplicate(true)
		mon["moves"] = (calc.get("moves", GameState.get_default_moves_for_level(h_id, lv)) as Array).duplicate()
		mon["held_item"] = str(spec["item"])
		mon["ivs"] = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }
		var anom := str(spec.get("anomaly", ""))
		if not anom.is_empty():
			mon["anomaly_variant"] = anom
			var ab_ov := AnomalyVariantDB.get_ability_override(anom)
			if not ab_ov.is_empty():
				mon["ability"] = ab_ov
			var sig_mvs := AnomalyVariantDB.get_signature_moves(anom)
			if not sig_mvs.is_empty():
				var mvs: Array = (mon["moves"] as Array).duplicate()
				if not mvs.has(sig_mvs[0]):
					if mvs.size() < 4:
						mvs.append(sig_mvs[0])
					else:
						mvs[0] = sig_mvs[0]
				mon["moves"] = mvs
		DifficultyManager.apply_hard_mode_ev_spread(mon, str(spec.get("role", "mixed")))
		roster.append(mon)
	return roster


static func build_superboss_battle_context() -> Dictionary:
	return {
		"mode": "trainer",
		"is_superboss": true,
		"is_boss": true,
		"trainer_id": "first_accord_champion",
		"trainer_name": CHAMPION_NAME,
		"party_roster": build_superboss_roster(),
		"bgm_id": BOSS_BGM_ID,
		"habitat_id": "obsidian_peak",
		"zone_id": SUMMIT_ZONE_ID,
		"field_effect_id": FieldEffectManager.FIELD_VOLCANIC,
		"weather_preset": "volcanic_snow_ash",
		"show_spectators": false,
		"ai_profile": DifficultyManager.get_ai_tactical_profile({ "is_superboss": true }),
		"prize_money": 25000,
	}


static func interact_with_champion() -> Dictionary:
	if not is_summit_unlocked():
		return {
			"ok": false,
			"reason": "summit_locked",
			"message": "A swirling curtain of volcanic snow blocks the upper peak. Win the Apex Cup at Camp Cretacea first.",
		}
	return {
		"ok": true,
		"speaker": "???",
		"dialogue": [SILENT_DIALOGUE],
		"launches_battle": true,
		"location": SUMMIT_ZONE_ID,
		"battle_context": build_superboss_battle_context(),
	}


static func on_superboss_defeated(auto_save: bool = false) -> Dictionary:
	if GameState == null:
		return { "ok": false, "reason": "no_game_state" }
	GameState.set_flag(StoryFlags.POSTGAME_SUPERBOSS_DEFEATED, true, false)
	GameState.set_flag(StoryFlags.HAS_INFINITE_SPLICERS, true, false)
	GameState.infinite_resonance_splicers = true

	# 1. Unlock Champion's Relic Cloak + First Accord Gilt palette in Wardrobe
	WardrobeUI.unlock_cosmetic("jacket", "champions_relic_cloak", false, false)
	WardrobeUI.unlock_cosmetic("palette", "first_accord_gilt", false, false)

	# 2. Unlock golden Apex Legend Statue in Trophy Room & Secret Base
	GameState.anomaly_trophies["apex_legend_statue"] = {
		"id": "apex_legend_statue",
		"name": "Apex Legend Statue",
		"description": "Awarded for defeating the silent First Accord Champion atop Caldera Ridge.",
		"unlocked": true,
	}
	SecretBaseManager.unlock_decoration("apex_legend_statue", 1, false)

	if auto_save:
		GameState.save_game()
	return {
		"ok": true,
		"flag_set": StoryFlags.POSTGAME_SUPERBOSS_DEFEATED,
		"unlocked_cloak": "champions_relic_cloak",
		"unlocked_statue": "apex_legend_statue",
		"infinite_splicers": true,
		"message": "The Champion fastens a gold clasp at your shoulder. A nod toward the ring promises a rematch. You earned the Relic Cloak, Apex Legend Statue and Infinite Resonance Splicers!",
	}
