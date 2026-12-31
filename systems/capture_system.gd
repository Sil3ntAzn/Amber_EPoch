class_name CaptureSystem
extends RefCounted

## Responsive Real-Time Capture Engine for Amber Epoch (res://systems/capture_system.gd).
##
## - Strict Wild-Only Gating: disabled in Trainer, Warden, Boss-locked & Battle Tower matches.
## - Complete 23-Ball Canonical Roster (Core, Situational/Elemental & Apricorn balls) + legacy
##   Paleo-Tech orb aliases seamlessly supported via PokeBallDatabase.
## - Authentic Catch Rate Formula:
##     * Remaining HP% factor
##     * Status Condition: Sleep/Freeze = 2.0x | Paralyze/Burn/Poison = 1.5x
##     * Exact Ball Multiplier via PokeBallDatabase.compute_ball_multiplier()
##     * Sneak Back-Strike Bonus = 1.5x
##     * Critical Capture (rare 1-shake mid-air twitch scaled by Paleodex completion!)
## - Post-Catch Flow:
##     * Persists caught_ball_id & applies Heal Ball / Friend Ball immediate perks
##     * Registers in Paleodex (+ Anomaly tab if applicable)
##     * Respects TrainerSettings.nickname_prompt_enabled & TrainerSettings.send_to_amberbox_mode
##     * Automatically transfers overflow catches (party >= 6) into AmberBox (GameState.storage_box)

const ORB_ORDER: Array[String] = [
	# Core Balls (canonical + legacy aliases)
	"poke_ball", "amber_orb",
	"great_ball", "great_orb",
	"ultra_ball", "ultra_orb",
	"master_ball", "master_orb", "apex_orb",
	# Situational & Elemental Specialty Balls
	"premier_ball",
	"quick_ball", "quick_orb",
	"dusk_ball", "dusk_orb",
	"timer_ball", "chrono_orb",
	"net_ball",
	"dive_ball",
	"nest_ball", "nest_orb",
	"repeat_ball",
	"luxury_ball",
	"heal_ball",
	"dream_ball",
	"beast_ball", "beast_orb",
	# Apricorn / Classic Specialty Balls
	"heavy_ball", "heavy_orb",
	"fast_ball",
	"level_ball",
	"lure_ball", "lure_orb",
	"moon_ball",
	"friend_ball",
	"love_ball",
]


static func get_available_orbs() -> Array[Dictionary]:
	## Returns every owned Pokeball in the bag ordered canonically (combining legacy alias stacks cleanly!).
	var out: Array[Dictionary] = []
	if GameState == null:
		return out
	var seen_canonical: Dictionary = {}
	for oid in ORB_ORDER:
		var cnt: int = int(GameState.bag.get(oid, 0))
		if cnt <= 0:
			continue
		var cid := PokeBallDatabase.normalize_ball_id(oid)
		var def := PokeBallDatabase.get_ball_def(cid)
		if seen_canonical.has(cid):
			var idx: int = int(seen_canonical[cid])
			out[idx]["count"] = int(out[idx]["count"]) + cnt
		else:
			seen_canonical[cid] = out.size()
			out.append({
				"orb_id": oid,
				"canonical_id": cid,
				"name": str(def.get("name", "Pokeball")),
				"short_name": str(def.get("short", "Poké")),
				"count": cnt,
				"color": def.get("color", Color("#DC2E2A")) as Color,
			})
	return out


## Spend only the requested kind, even when a stack spans multiple save keys.
static func consume_selected_ball(choice: String) -> String:
	if not ORB_ORDER.has(choice):
		return ""
	var canonical := PokeBallDatabase.normalize_ball_id(choice)
	for key in ORB_ORDER:
		var count := int(GameState.bag.get(key, 0))
		if count <= 0 or PokeBallDatabase.normalize_ball_id(key) != canonical:
			continue
		if count == 1:
			GameState.bag.erase(key)
		else:
			GameState.bag[key] = count - 1
		return key
	return ""


static func can_throw_orb(battle_context: Dictionary) -> Dictionary:
	var mode_str := str(battle_context.get("mode", "wild")).strip_edges().to_lower()
	if bool(battle_context.get("is_battle_tower", false)) or (GameState != null and GameState.is_tower_run_active):
		return { "allowed": false, "reason": "battle_tower", "notice": "Pokeballs are prohibited inside the Battle Tower!" }
	if mode_str == "trainer" or bool(battle_context.get("is_warden", false)) or bool(battle_context.get("is_superboss", false)):
		return { "allowed": false, "reason": "trainer_battle", "notice": "You can't capture another Trainer's creature!" }
	if bool(battle_context.get("already_caught_rematch", false)):
		return { "allowed": false, "reason": "already_caught_rematch", "notice": "This Legendary is already registered in your Paleodex — rematch only!" }
	if bool(battle_context.get("is_story_trio_boss", false)) or bool(battle_context.get("uncatchable", false)):
		return { "allowed": false, "reason": "uncatchable_boss", "notice": "The target's aura deflects the Pokeball!" }
	if GameState != null:
		var gs_check := GameState.can_use_catch_orb_in_battle(battle_context)
		if not bool(gs_check.get("allowed", true)):
			return gs_check
	return { "allowed": true, "reason": "ok", "notice": "" }


static func get_status_multiplier(status_code: int) -> float:
	var cfg: BalanceConfig = BalanceConfig.get_active()
	if status_code == ArenaBattler.StatusCondition.SLEEP or status_code == ArenaBattler.StatusCondition.FREEZE:
		return cfg.status_sleep_freeze_mult
	if status_code in [
		ArenaBattler.StatusCondition.PARALYSIS,
		ArenaBattler.StatusCondition.BURN,
		ArenaBattler.StatusCondition.POISON,
		ArenaBattler.StatusCondition.BADLY_POISONED,
	]:
		return cfg.status_para_burn_poison_mult
	return 1.0


static func get_caught_species_count() -> int:
	if GameState == null:
		return 0
	return GameState.caught_species.size()


static func get_critical_capture_dex_multiplier(caught_cnt: int = -1) -> float:
	## Smooth Gen 5 (Pokémon B2W2) Critical Capture Paleodex scaling curve:
	##  0..10  -> 0.5x  | 11..30 -> 1.0x | 31..60 -> 1.5x | 61..120 -> 2.0x | 121+ -> 2.5x
	var cnt: int = caught_cnt if caught_cnt >= 0 else get_caught_species_count()
	if cnt >= 121:
		return 2.5
	if cnt >= 61:
		return lerpf(2.0, 2.5, float(cnt - 61) / 60.0)
	if cnt >= 31:
		return lerpf(1.5, 2.0, float(cnt - 31) / 30.0)
	if cnt >= 11:
		return lerpf(1.0, 1.5, float(cnt - 11) / 20.0)
	return lerpf(0.5, 1.0, float(maxi(0, cnt)) / 11.0)


static func compute_critical_capture_chance(base_catch_chance: float = 0.50) -> float:
	## Gen 5 B2W2 Critical Capture odds: (modified_catch_rate * dex_multiplier) / 6.0
	var dex_mult: float = get_critical_capture_dex_multiplier()
	var mod_rate: float = clampf(base_catch_chance, 0.14, 1.0)
	return clampf((mod_rate * dex_mult) / 6.0, 0.015, 0.38)


static func get_species_catch_rate_factor(species_id: String, battle_context: Dictionary = {}) -> float:
	var cfg: BalanceConfig = BalanceConfig.get_active()
	var sp := species_id.strip_edges().to_lower()
	if bool(battle_context.get("is_legendary", false)) or bool(battle_context.get("is_legendary_encounter", false)) or bool(battle_context.get("is_anomaly_boss", false)):
		return cfg.legendary_catch_factor
	if sp.is_empty():
		return 1.0
	if sp in [
		"ignisaur_prime", "voltrax_prime", "kpg_apex", "ignition_fossil",
		"conduit_fossil", "extinction_fossil", "mewtwo", "rayquaza", "jirachi",
		"groudon", "kyogre", "dialga", "palkia", "giratina", "kyurem", "reshiram", "zekrom",
		"arceus", "eternatus", "shadow_lugia", "shadow_ho_oh", "primal_dialga", "armored_mewtwo",
		"apex_fossil_triad", "tyrant_king", "obsidian_rex", "worldhearth_apex",
	]:
		return cfg.legendary_catch_factor
	if GameState != null and GameState.has_method("get_species_data"):
		var sd: Dictionary = GameState.get_species_data(sp)
		if not sd.is_empty():
			var bs: Dictionary = sd.get("base_stats", sd) as Dictionary
			var bst := int(bs.get("hp", 50)) + int(bs.get("atk", 50)) + int(bs.get("def", 50)) + int(bs.get("sp_atk", 50)) + int(bs.get("sp_def", 50)) + int(bs.get("spd", 50))
			if bst >= 540:
				return cfg.high_bst_catch_factor
			if bst >= 420:
				return cfg.mid_bst_catch_factor
	return 1.0


static func get_catch_chance_color(chance_pct: int) -> Color:
	if chance_pct >= 70:
		return Color("#5CE880")
	if chance_pct >= 35:
		return Color("#F4A236")
	return Color("#F05858")


static func estimate_catch_chance(
	enemy_hp: int,
	enemy_max_hp: int,
	enemy_status: int,
	enemy_species_id: String,
	enemy_level: int,
	orb_id: String,
	battle_context: Dictionary = {},
	is_first_throw: bool = false,
	is_stun_catch: bool = false,
	guaranteed: bool = false
) -> Dictionary:
	var cfg: BalanceConfig = BalanceConfig.get_active()
	var cid := PokeBallDatabase.normalize_ball_id(orb_id)
	var status_mult: float = get_status_multiplier(enemy_status)
	if guaranteed or is_stun_catch or (cid == "master_ball" and cfg.master_ball_guaranteed):
		return {
			"chance": 1.0,
			"pct": 100,
			"color": get_catch_chance_color(100),
			"orb_mult": 255.0 if cid == "master_ball" else 1.0,
			"status_mult": status_mult,
			"back_strike_mult": 1.0,
			"species_mult": 1.0,
			"ball_id": cid,
		}

	var hp_ratio: float = clampf(float(maxi(1, enemy_hp)) / float(maxi(1, enemy_max_hp)), 0.01, 1.0)
	var orb_mult: float = PokeBallDatabase.compute_ball_multiplier(
		orb_id,
		enemy_species_id,
		enemy_level,
		enemy_status,
		battle_context,
		is_first_throw
	)
	var species_mult: float = get_species_catch_rate_factor(enemy_species_id, battle_context)
	var encounter_mult: float = maxf(0.1, float(battle_context.get("catch_rate_multiplier", 1.0)))
	var is_back_strike: bool = bool(battle_context.get("back_strike", false)) or bool(battle_context.get("is_back_strike", false))
	var back_strike_mult: float = cfg.back_strike_catch_mult if is_back_strike else 1.0

	var base_chance: float = lerpf(cfg.catch_low_hp_base, cfg.catch_full_hp_base, hp_ratio) * orb_mult * status_mult * back_strike_mult * species_mult * encounter_mult
	var min_floor: float = cfg.catch_beast_offtarget_floor if (cid == "beast_ball" and orb_mult < 1.0) else cfg.catch_min_floor
	var final_chance: float = clampf(base_chance, min_floor, cfg.catch_max_non_master)
	var pct: int = clampi(int(round(final_chance * 100.0)), 1, 99)
	return {
		"chance": final_chance,
		"pct": pct,
		"color": get_catch_chance_color(pct),
		"orb_mult": orb_mult,
		"status_mult": status_mult,
		"back_strike_mult": back_strike_mult,
		"species_mult": species_mult,
		"ball_id": cid,
	}


static func compute_capture_outcome(
	enemy_hp: int,
	enemy_max_hp: int,
	enemy_status: int,
	enemy_species_id: String,
	enemy_level: int,
	orb_id: String,
	battle_context: Dictionary = {},
	is_first_throw: bool = false,
	guaranteed: bool = false,
	force_critical: bool = false
) -> Dictionary:
	var est := estimate_catch_chance(
		enemy_hp,
		enemy_max_hp,
		enemy_status,
		enemy_species_id,
		enemy_level,
		orb_id,
		battle_context,
		is_first_throw,
		false,
		guaranteed
	)
	var cid: String = str(est["ball_id"])
	if guaranteed or cid == "master_ball":
		return {
			"caught": true,
			"wobbles": 1 if force_critical else 3,
			"is_critical_capture": force_critical,
			"catch_chance": 1.0,
			"orb_mult": 255.0,
			"status_mult": float(est["status_mult"]),
			"back_strike_mult": 1.0,
			"ball_id": cid,
		}

	var final_chance: float = float(est["chance"])
	var crit_odds: float = compute_critical_capture_chance(final_chance)
	var crit_cap: bool = force_critical or (randf() < crit_odds)
	# Gen 5 Critical Capture performs only 1 shake check instead of 3 (substantially boosting capture odds!)
	var effective_chance: float = clampf(pow(final_chance, 0.34), 0.45, 0.99) if crit_cap else final_chance
	var caught: bool = randf() <= effective_chance
	var wobbles: int = 1 if crit_cap else (3 if caught else clampi(int(round(final_chance * 2.4)), 1, 2))

	return {
		"caught": caught,
		"wobbles": wobbles,
		"is_critical_capture": crit_cap,
		"critical_capture_odds": crit_odds,
		"catch_chance": effective_chance,
		"orb_mult": float(est["orb_mult"]),
		"status_mult": float(est["status_mult"]),
		"back_strike_mult": float(est["back_strike_mult"]),
		"ball_id": cid,
	}


static func finalize_capture(caught_mon: Dictionary, auto_save: bool = false, ball_id: String = "") -> Dictionary:
	var sp_id := str(caught_mon.get("species_id", "")).strip_edges().to_lower()
	var is_shiny := bool(caught_mon.get("is_shiny", false))
	var anom := str(caught_mon.get("anomaly_variant", ""))
	var send_auto_box: bool = (TrainerSettings != null and TrainerSettings.send_to_amberbox_mode == "automatic")
	var prompt_nick: bool = (TrainerSettings != null and TrainerSettings.nickname_prompt_enabled)

	var used_ball := ball_id if not ball_id.is_empty() else str(caught_mon.get("caught_ball_id", "poke_ball"))
	PokeBallDatabase.apply_post_catch_ball_effects(caught_mon, used_ball)

	# Register Paleodex & Anomaly Dex
	var was_new: bool = false
	if GameState != null:
		var prev_entry: Dictionary = GameState.paleodex.get(sp_id, {}) as Dictionary
		was_new = not bool(prev_entry.get("caught", false))
		GameState.mark_species_seen(sp_id, is_shiny, false)
		GameState.mark_species_caught(sp_id, is_shiny, false)
		if not anom.is_empty():
			GameState.record_anomaly_encounter(sp_id, anom, true, false, is_shiny)

	var dest: String = "party"
	var add_res: Dictionary = {}
	if send_auto_box and GameState != null and not GameState.party.is_empty():
		GameState.add_creature_to_storage_box(caught_mon, true)
		dest = "amberbox"
		if auto_save:
			GameState.save_game()
	elif GameState != null:
		add_res = GameState.add_caught_creature(caught_mon, auto_save)
		dest = "amberbox" if str(add_res.get("destination", "party")) != "party" else "party"

	return {
		"ok": true,
		"species_id": sp_id,
		"caught_ball_id": str(caught_mon.get("caught_ball_id", "poke_ball")),
		"was_new_species": was_new,
		"destination": dest,
		"prompt_nickname": prompt_nick,
		"anomaly_variant": anom,
		"party_size": GameState.party.size() if GameState != null else 0,
		"amberbox_size": GameState.storage_box.size() if GameState != null else 0,
	}
