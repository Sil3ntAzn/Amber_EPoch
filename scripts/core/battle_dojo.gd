class_name BattleDojo
extends Node

## Paleo-Tech Battle Dojo Manager.
## 1. Rematch Registry dynamically pulling all 8 Wardens from GameState.APEX_TRIALS,
##    Rival Rory, and the Epoch Council — scaling rosters cleanly to GameState.get_current_level_cap().
## 2. Repeatable EV/EXP Training Bout Mode with zero story-flag side effects and non-lethal
##    simulated combat (safe even under Extinction Mode).

signal rematch_prepared(opponent_id: String, battle_context: Dictionary)
signal rematch_completed(opponent_id: String, rewards: Dictionary)
signal training_bout_prepared(drill_id: String, battle_context: Dictionary)

const WARDEN_ROSTER_SPECIES: Dictionary = {
	"trial_01_taro":    ["sapshell", "trilobug", "tricerock"],
	"trial_02_mirei":   ["pteravolt", "ankylith", "fulgurops"],
	"trial_03_garrick": ["velorix", "tricerock", "ashenmaw"],
	"trial_04_soren":   ["sapshell", "tentacruel", "resinmaw"],
	"trial_05_yara":    ["lutrickle", "nautilore", "monsoodon"],
	"trial_06_cael":    ["cryobreon", "weavile", "cryodon"],
	"trial_07_orin":    ["amberglow", "cradily", "cycadwing"],
	"trial_08_draka":   ["aggron", "haxorus", "spinosurge"],
}

const EPOCH_COUNCIL_OPPONENTS: Array[Dictionary] = [
	{
		"opponent_id": "council_pyra",
		"display_name": "Councilor Pyra (Triassic)",
		"species": ["ashenmaw", "volcarona", "torkoal"],
		"items": ["heat_rock", "scope_lens", "weakness_policy"],
		"hazard_preset_id": "caldera_vents",
		"bp_reward": 8,
		"prize_money": 4800,
	},
	{
		"opponent_id": "council_pelagos",
		"display_name": "Councilor Pelagos (Jurassic)",
		"species": ["monsoodon", "nautilore", "lapras"],
		"items": ["damp_rock", "leftovers", "heavy_duty_boots"],
		"hazard_preset_id": "storm_conduits",
		"bp_reward": 8,
		"prize_money": 4800,
	},
	{
		"opponent_id": "council_sylvan",
		"display_name": "Councilor Sylvan (Canopy)",
		"species": ["amberglow", "cradily", "cycadwing"],
		"items": ["sitrus_berry", "leftovers", "assault_vest"],
		"hazard_preset_id": "canopy_spores",
		"bp_reward": 8,
		"prize_money": 4800,
	},
	{
		"opponent_id": "council_champion_valeria",
		"display_name": "Epoch Champion Valeria",
		"species": ["spinosurge", "cryodon", "tyranitar"],
		"items": ["focus_sash", "leftovers", "weakness_policy"],
		"hazard_preset_id": "tectonic_pulses",
		"bp_reward": 15,
		"prize_money": 7500,
	},
]

# Repeatable EV & EXP training drills (zero story-flag side effects)
const TRAINING_DRILLS: Dictionary = {
	"ev_hp": {
		"display_name": "HP Endurance Spar",
		"species": ["enhydrug", "lapras"],
		"bonus_ev_yield": { "hp": 8 },
		"bonus_exp_multiplier": 1.0,
		"description": "Boosts HP Effort Values (+8 HP EVs per sparring KO).",
	},
	"ev_atk": {
		"display_name": "Primal Power Spar",
		"species": ["spinosurge", "haxorus"],
		"bonus_ev_yield": { "atk": 8 },
		"bonus_exp_multiplier": 1.0,
		"description": "Boosts Attack Effort Values (+8 ATK EVs per sparring KO).",
	},
	"ev_def": {
		"display_name": "Basalt Guard Spar",
		"species": ["ankylith", "aggron"],
		"bonus_ev_yield": { "def": 8 },
		"bonus_exp_multiplier": 1.0,
		"description": "Boosts Defense Effort Values (+8 DEF EVs per sparring KO).",
	},
	"ev_sp_atk": {
		"display_name": "Amber Surge Spar",
		"species": ["amberglow", "volcarona"],
		"bonus_ev_yield": { "sp_atk": 8 },
		"bonus_exp_multiplier": 1.0,
		"description": "Boosts Sp.Atk Effort Values (+8 SP.ATK EVs per sparring KO).",
	},
	"ev_sp_def": {
		"display_name": "Storm-Glass Ward Spar",
		"species": ["nautilore", "cradily"],
		"bonus_ev_yield": { "sp_def": 8 },
		"bonus_exp_multiplier": 1.0,
		"description": "Boosts Sp.Def Effort Values (+8 SP.DEF EVs per sparring KO).",
	},
	"ev_spd": {
		"display_name": "Velocity Conduit Spar",
		"species": ["velorix", "aerodactyl"],
		"bonus_ev_yield": { "spd": 8 },
		"bonus_exp_multiplier": 1.0,
		"description": "Boosts Speed Effort Values (+8 SPD EVs per sparring KO).",
	},
	"exp_surge": {
		"display_name": "Holo-EXP Simulation",
		"species": ["gildodon", "enhydrug", "spinosurge"],
		"bonus_ev_yield": {},
		"bonus_exp_multiplier": 2.25,
		"description": "High-yield EXP simulation scaled near your current Level Cap.",
	},
}


func get_rematch_catalog() -> Array[Dictionary]:
	var catalog: Array[Dictionary] = []
	var cap: int = GameState.get_current_level_cap()

	# 1. All 8 Wardens from GameState.APEX_TRIALS
	for trial in GameState.APEX_TRIALS:
		var tr_id: String = str(trial["trial_id"])
		var opp_id: String = "dojo_" + tr_id
		catalog.append({
			"opponent_id": opp_id,
			"trial_id": tr_id,
			"display_name": str(trial["warden_name"]),
			"category": "warden",
			"emblem_name": str(trial["emblem_name"]),
			"unlocked": GameState.is_trial_cleared(tr_id),
			"defeated_in_dojo": GameState.dojo_defeated_ids.has(opp_id),
			"scaled_level": cap,
			"hazard_preset_id": str(trial.get("hazard_preset_id", "")),
			"bp_reward": 5 + int(trial.get("act", 1)) * 2,
			"prize_money": maxi(1200, int(trial.get("reward_currency", 1500))),
		})

	# 2. Rival Rory Rematch
	var vex_unlocked: bool = bool(GameState.get_flag("starter_chosen", false)) or GameState.get_cleared_trials_count() >= 1
	catalog.append({
		"opponent_id": "dojo_rival_vex",
		"trial_id": "",
		"display_name": "Rival Rory (Full Power)",
		"category": "rival",
		"emblem_name": "Rival Spar",
		"unlocked": vex_unlocked,
		"defeated_in_dojo": GameState.dojo_defeated_ids.has("dojo_rival_vex"),
		"scaled_level": cap,
		"hazard_preset_id": "tectonic_pulses",
		"bp_reward": 7,
		"prize_money": 3200,
	})

	# 3. Epoch Council Rematches
	var council_unlocked: bool = bool(GameState.get_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, false)) or bool(GameState.get_flag(GameState.StoryFlags.EPOCH_COUNCIL_CLEARED, false))
	for cm in EPOCH_COUNCIL_OPPONENTS:
		var cid: String = str(cm["opponent_id"])
		catalog.append({
			"opponent_id": cid,
			"trial_id": "",
			"display_name": str(cm["display_name"]),
			"category": "epoch_council",
			"emblem_name": "Epoch Council",
			"unlocked": council_unlocked,
			"defeated_in_dojo": GameState.dojo_defeated_ids.has(cid),
			"scaled_level": cap,
			"hazard_preset_id": str(cm.get("hazard_preset_id", "")),
			"bp_reward": int(cm.get("bp_reward", 8)),
			"prize_money": int(cm.get("prize_money", 4800)),
		})

	# 4. Post-Game Superboss: Grand Warden Ernest (unlocked by complete_champion_run)
	var aurelius_unlocked: bool = bool(GameState.get_flag("dojo_aurelius_unlocked", false)) or GameState.is_prime_sovereign
	catalog.append({
		"opponent_id": "dojo_superboss_aurelius",
		"trial_id": "",
		"display_name": "Grand Warden Ernest (Superboss)",
		"category": "superboss",
		"emblem_name": "Former Epoch Champion",
		"unlocked": aurelius_unlocked,
		"defeated_in_dojo": GameState.dojo_defeated_ids.has("dojo_superboss_aurelius"),
		"scaled_level": cap,
		"hazard_preset_id": "tri_era_conduit_shift",
		"bp_reward": 25,
		"prize_money": 15000,
	})

	return catalog


func get_rematch_entry(opponent_id: String) -> Dictionary:
	var key := opponent_id.strip_edges().to_lower()
	for entry in get_rematch_catalog():
		if str(entry["opponent_id"]) == key or str(entry.get("trial_id", "")) == key:
			return entry
	return {}


func build_rematch_context(opponent_id: String, battle_format: String = "singles_1v1") -> Dictionary:
	var entry := get_rematch_entry(opponent_id)
	if entry.is_empty():
		return {}

	var fmt := "doubles_2v2" if battle_format.strip_edges().to_lower() == "doubles_2v2" else "singles_1v1"
	var canon_id: String = str(entry["opponent_id"])
	var target_lv: int = clampi(GameState.get_current_level_cap(), 5, GameState.MAX_LEVEL)
	var roster: Array[Dictionary] = _build_scaled_roster(entry, target_lv)

	var ctx: Dictionary = {
		"mode": "trainer",
		"is_simulated_bout": true,
		"is_dojo_rematch": true,
		"is_doubles": fmt == "doubles_2v2",
		"battle_format": fmt,
		"no_story_side_effects": true,
		"dojo_opponent_id": canon_id,
		"trainer_id": canon_id,
		"trainer_name": str(entry["display_name"]),
		"party_roster": roster,
		"scaled_level": target_lv,
		"bp_reward": int(entry.get("bp_reward", 5)),
		"prize_money": int(entry.get("prize_money", 2000)),
		"hazard_preset_id": str(entry.get("hazard_preset_id", "")),
		"habitat_id": "obsidian_peak",
	}
	rematch_prepared.emit(canon_id, ctx)
	return ctx


func _build_scaled_roster(entry: Dictionary, target_lv: int) -> Array[Dictionary]:
	var cat: String = str(entry.get("category", "warden"))
	var species_list: Array = []
	var items_list: Array = ["sitrus_berry", "leftovers", "weakness_policy"]

	if cat == "warden":
		var tr_id: String = str(entry.get("trial_id", "trial_01_taro"))
		species_list = WARDEN_ROSTER_SPECIES.get(tr_id, ["velorix", "ankylith", "tricerock"]) as Array
		var t_meta: Dictionary = GameState.get_trial_data(tr_id)
		var sig_item: String = str(t_meta.get("reward_item_id", "sitrus_berry"))
		if not sig_item.begins_with("tm_") and not sig_item.is_empty():
			items_list[2] = sig_item
	elif cat == "rival":
		var rival_base: String = GameState.rival_starter_id if not GameState.rival_starter_id.is_empty() else str(GameState.get_flag("rival_vex_starter", "finnyx"))
		var evo_map: Dictionary = { "kindlony": "pyrodon", "finnyx": "tidalyx", "cycylo": "verdalo" }
		var ace: String = str(evo_map.get(rival_base, "tidalyx")) if target_lv >= 16 else rival_base
		species_list = ["aerodactyl", "fulgurops", ace]
		items_list = ["heat_rock", "leftovers", "weakness_policy"]
	elif cat == "superboss":
		species_list = ["aerodactyl", "cryodon", "fulgurops", "tyranitar", "spinosurge", "volcarona"]
		items_list = ["primal_fang", "chrono_capacitor", "resonance_amp", "focus_sash", "leftovers", "amber_heart"]
	else:
		for cm in EPOCH_COUNCIL_OPPONENTS:
			if str(cm["opponent_id"]) == str(entry["opponent_id"]):
				species_list = cm.get("species", ["pyrodon", "tidalyx", "verdalo"]) as Array
				items_list = cm.get("items", ["leftovers", "focus_sash", "weakness_policy"]) as Array
				break

	var roster: Array[Dictionary] = []
	for i in range(species_list.size()):
		var sp_id: String = str(species_list[i])
		var lv: int = target_lv if i == species_list.size() - 1 else maxi(5, target_lv - 2)
		var mon: Dictionary = GameState.create_creature(sp_id, lv)
		mon["moves"] = GameState.get_default_moves_for_level(sp_id, lv)
		mon["held_item"] = str(items_list[i % items_list.size()])
		roster.append(mon)
	return roster


func record_rematch_victory(opponent_id: String, auto_save: bool = true) -> Dictionary:
	var entry := get_rematch_entry(opponent_id)
	if entry.is_empty():
		return { "ok": false, "reason": "unknown_opponent" }

	var canon_id: String = str(entry["opponent_id"])
	var first_clear: bool = GameState.mark_dojo_opponent_defeated(canon_id, false)
	var bp_reward: int = int(entry.get("bp_reward", 5))
	var prize: int = int(entry.get("prize_money", 2000))

	GameState.add_battle_points(bp_reward, false)
	GameState.wallet += prize
	GameState.wallet_changed.emit(GameState.wallet)

	if auto_save:
		GameState.save_game()

	var rewards: Dictionary = {
		"ok": true,
		"opponent_id": canon_id,
		"first_dojo_clear": first_clear,
		"bp_awarded": bp_reward,
		"currency_awarded": prize,
	}
	rematch_completed.emit(canon_id, rewards)
	return rewards


func get_training_drills() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lv: int = clampi(GameState.get_current_level_cap() - 2, 5, GameState.MAX_LEVEL)
	for raw_id in TRAINING_DRILLS.keys():
		var did: String = str(raw_id)
		var d: Dictionary = TRAINING_DRILLS[did] as Dictionary
		out.append({
			"drill_id": did,
			"display_name": str(d["display_name"]),
			"scaled_level": lv,
			"bonus_ev_yield": (d.get("bonus_ev_yield", {}) as Dictionary).duplicate(true),
			"bonus_exp_multiplier": float(d.get("bonus_exp_multiplier", 1.0)),
			"description": str(d.get("description", "")),
		})
	return out


func build_training_bout_context(drill_id: String, battle_format: String = "singles_1v1") -> Dictionary:
	var key := drill_id.strip_edges().to_lower()
	if not TRAINING_DRILLS.has(key):
		return {}

	var fmt := "doubles_2v2" if battle_format.strip_edges().to_lower() == "doubles_2v2" else "singles_1v1"
	var d: Dictionary = TRAINING_DRILLS[key] as Dictionary
	var lv: int = clampi(GameState.get_current_level_cap() - 2, 5, GameState.MAX_LEVEL)
	var sp_arr: Array = d.get("species", ["cycylo"]) as Array
	var roster: Array[Dictionary] = []
	for raw_sp in sp_arr:
		var sp_id: String = str(raw_sp)
		var mon: Dictionary = GameState.create_creature(sp_id, lv)
		mon["moves"] = GameState.get_default_moves_for_level(sp_id, lv)
		roster.append(mon)

	var ctx: Dictionary = {
		"mode": "trainer",
		"is_simulated_bout": true,
		"is_dojo_training": true,
		"is_doubles": fmt == "doubles_2v2",
		"battle_format": fmt,
		"no_story_side_effects": true,
		"training_drill_id": key,
		"dialogue_encounter_id": "dojo_drill_" + key,
		"trainer_id": "dojo_drill_" + key,
		"trainer_name": str(d["display_name"]),
		"party_roster": roster,
		"scaled_level": lv,
		"bonus_ev_yield": (d.get("bonus_ev_yield", {}) as Dictionary).duplicate(true),
		"bonus_exp_multiplier": float(d.get("bonus_exp_multiplier", 1.0)),
		"prize_money": 0,
		"habitat_id": "fernhollow_camp",
	}
	training_bout_prepared.emit(key, ctx)
	return ctx
