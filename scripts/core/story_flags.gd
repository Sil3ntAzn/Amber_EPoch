class_name StoryFlags
extends RefCounted

## Single Source of Truth for Amber Epoch 3-Act Story Flags, Apex Trials,
## Metroidvania-Lite Traversal Key Items, Team Talon & Rival Vex Progression.
## Referenced directly as StoryFlags.<FLAG> and aliased on GameState.StoryFlags.

# ==============================================================================
# Core Starter, Tools, Foraging & Pokérus Flags
# ==============================================================================
const HAS_STARTER := "starter_chosen"
const STARTER_CHOSEN := "starter_chosen"
const DEFEATED_VEX_R1 := "rival_vex_r1_defeated"
const REACHED_SYNDICATE_ZONE := "reached_syndicate_zone"
const HAS_OLD_ROD := "has_old_rod"
const HAS_GOOD_ROD := "has_good_rod"
const HAS_SUPER_ROD := "has_super_rod"
const HAS_AMBER_GOURD_PAIL := "has_amber_gourd_pail"
const HAS_WATERING_PAIL := "has_watering_pail"
const HAS_BICYCLE := "has_bicycle"
const MET_WHEELWRIGHT := "met_wheelwright"
const BIKE_HEIST_ACTIVE := "bike_heist_active"
const BIKE_RECOVERED := "bike_recovered"
const BIKE_HEIST_CLEARED := "bike_heist_cleared"
const SYNDICATE_SPROCKET_RECOVERED := "syndicate_sprocket_recovered"
const OWN_PALEO_BIKE := "own_paleo_bike"
const POKERUS_EXPLAINED := "pokerus_explained"

# ==============================================================================
# Metroidvania-Lite Traversal Key Item IDs & Ownership Flags
# ==============================================================================
const KEY_PALEO_BIKE := "paleo_bike"
const KEY_AMBER_CUTTER := "amber_cutter"
const KEY_TIDE_RAFT := "tide_raft"
const KEY_CLIFF_CLAW := "cliff_claw"
const KEY_PTERO_WHISTLE := "ptero_whistle"
const KEY_OLD_AMBER_ROD := "old_amber_rod"
const KEY_GOOD_AMBER_ROD := "good_amber_rod"
const KEY_SUPER_AMBER_ROD := "super_amber_rod"
const KEY_CHALLENGER_BEACON := "challenger_beacon"
const KEY_AMBER_DRILL := "amber_drill"
const KEY_MOUNT_WHISTLE := "mount_whistle"

const HAS_AMBER_CUTTER := "has_amber_cutter"
const HAS_TIDE_RAFT := "has_tide_raft"
const HAS_CLIFF_CLAW := "has_cliff_claw"
const FAST_TRAVEL_UNLOCKED := "fast_travel_unlocked"
const HAS_CHALLENGER_BEACON := "has_challenger_beacon"
const HAS_AMBER_DRILL := "has_amber_drill"
const HAS_MOUNT_WHISTLE := "has_mount_whistle"
const HAS_INFINITE_SPLICERS := "has_infinite_splicers"

# ==============================================================================
# 8 Kindle Isles Apex Trials
# ==============================================================================
const APEX_TRIAL_1_CLEARED := "apex_trial_1_cleared" # Ochre Basin — Warden Taro
const APEX_TRIAL_2_CLEARED := "apex_trial_2_cleared" # Sparkcrag — Warden Mirei
const APEX_TRIAL_3_CLEARED := "apex_trial_3_cleared" # Ashcradle — Warden Garrick
const APEX_TRIAL_4_CLEARED := "apex_trial_4_cleared" # Bogstilt — Warden Soren
const APEX_TRIAL_5_CLEARED := "apex_trial_5_cleared" # Tideglass Cove — Warden Yara
const APEX_TRIAL_6_CLEARED := "apex_trial_6_cleared" # Frosthearth — Warden Cael
const APEX_TRIAL_7_CLEARED := "apex_trial_7_cleared" # Cycad Spire — Warden Orin
const APEX_TRIAL_8_CLEARED := "apex_trial_8_cleared" # Drakeperch — Warden Draka
const GYM_PUZZLE_SWITCHES_KEY := "puzzle_switches_solved"
const GYM_GUIDE_GIFT_PREFIX := "gym_guide_gift_"


static func get_gym_puzzle_flag(trial_id_str: String) -> String:
	return "%s_%s" % [GYM_PUZZLE_SWITCHES_KEY, trial_id_str.strip_edges().to_lower()]


static func get_gym_puzzle_solved_flag(trial_id_str: String) -> String:
	return "gym_puzzle_solved_%s" % trial_id_str.strip_edges().to_lower()


static func get_gym_guide_gift_flag(trial_id_str: String) -> String:
	return "%s%s" % [GYM_GUIDE_GIFT_PREFIX, trial_id_str.strip_edges().to_lower()]

# ==============================================================================
# Act I — The Triassic Awakening (Trials 1–2: Basalt Haven, Ochrebasin, Fernhollow)
# ==============================================================================
const ACT1_BEDROOM_TV_SEEN := "act1_bedroom_tv_seen"
const ACT1_MOM_GEAR_GIVEN := "act1_mom_gear_given"
const ACT1_VEX_OUTSIDE_SEEN := "act1_vex_outside_seen"
const ACT1_VEX_TOWN_GREETING_DONE := "act1_vex_town_greeting_done"
const ACT1_VEX_TOWN_BATTLE_DONE := "act1_vex_town_battle_done"
const ACT1_LAB_SERA_TREMOR_SEEN := "act1_lab_sera_tremor_seen"
const ACT1_IGNISAUR_ROAR_SEEN := "act1_ignisaur_roar_seen"
const ACT1_PROF_ROUTE1_HELP_REQUESTED := "act1_prof_route1_help_requested"
const ACT1_PROF_BIRCH_RESCUE_DONE := "act1_prof_birch_rescue_done"
const ACT1_LAB_POST_RESCUE_DONE := "act1_lab_post_rescue_done"
const ACT1_ROUTE1_GRUNTS_SEEN := "act1_route1_grunts_seen"
const ACT1_VEX_ROUTE1_EXIT := "act1_vex_route1_exit"
const ACT1_SYNDICATE_INTRO_SEEN := "act1_syndicate_intro_seen"
const ACT1_VESPERA_INCOGNITO_1_SEEN := "act1_vespera_incognito_1_seen"
const ACT1_VEX_SPARKCRAG_REMATCH_DONE := "act1_vex_sparkcrag_rematch_done"
const ACT1_VEX_CANYON_CROSSING := "act1_vex_canyon_crossing"
const ACT1_OCHRE_DIG_RAID := "act1_ochre_dig_raid"
const AMBER_SPINE_CLEARED := "amber_spine_cleared"
const ACT1_BRIARWOOD_SPLICER_SCOUT := "act1_briarwood_splicer_scout"
const ACT1_AURELIUS_WARNING_SEEN := "act1_aurelius_warning_seen"
const ACT1_KORR_RELAY_CLEARED := "act1_korr_relay_cleared"
const ACT1_IGNITION_FOSSIL_RESOLVED := "act1_ignition_fossil_resolved"
const ACT1_TRIASSIC_COMPLETE := "act1_triassic_complete"

# ==============================================================================
# Act II — The Jurassic Escalation (Trials 3–5: Bogstilt, Sparkcrag, Ashcradle)
# ==============================================================================
const ACT2_ACCORD_LEARNED := "act2_accord_learned"
const ACT2_VEX_CAUSEWAY_AMBUSH := "act2_vex_causeway_ambush"
const ACT2_SILTWATER_CARGO_INTERCEPT := "act2_siltwater_cargo_intercept"
const ACT2_HIDDEN_BASE_FOUND := "act2_hidden_base_found"
const ACT2_ADMIN_KORR_BASE_DEFEATED := "act2_admin_korr_base_defeated"
const ACT2_BOILING_STRAIT_BARGE := "act2_boiling_strait_barge"
const WORLDHEARTH_LOWER_CROSSED := "worldhearth_lower_crossed"
const ACT2_FUSE_CRUCIBLE_SIEGE := "act2_fuse_crucible_siege"
const ACT2_VEX_CRUCIBLE_2V2_CLEARED := "act2_vex_crucible_2v2_cleared"
const ACT2_TALON_LEADER_CLASH_1V1 := "act2_talon_leader_clash_1v1"
const ACT2_FUSE_CRUCIBLE_CLEARED := "act2_fuse_crucible_cleared"
const ACT2_VESPERA_INCOGNITO_2_SEEN := "act2_vespera_incognito_2_seen"
const ACT2_HUB_LOCKDOWN_CLEARED := "act2_hub_lockdown_cleared"
const ACT2_CONDUIT_FOSSIL_FREED := "act2_conduit_fossil_freed"
const ACT2_VESPERA_REVEAL_SEEN := "act2_vespera_reveal_seen"
const ACT2_VEX_PARTNER_REVEAL_SEEN := "act2_vex_partner_reveal_seen"
const ACT2_TRICORE_LOG_FOUND := "act2_tricore_log_found"

# ==============================================================================
# Act III — The Cretaceous Climax (Trials 6–8: Frosthearth, Drakeperch, The Worldhearth -> Rimwatch Camp)
# ==============================================================================
const ACT3_RIMEGLASS_CONVOY := "act3_rimeglass_convoy"
const ACT3_TALONSHEAR_LOOKOUT := "act3_talonshear_lookout"
const ACT3_WORLDHEARTH_BREACHED := "act3_worldhearth_breached"
const ACT3_WORLDHEARTH_TRIO_BOSS_CLEARED := "act3_worldhearth_trio_boss_cleared"
const WORLDHEARTH_SUMMIT_CLEARED := "worldhearth_summit_cleared"
const ACT3_WORLDHEARTH_STABILIZED := "act3_worldhearth_stabilized"
const CALDERA_ASCENT_CLEARED := "caldera_ascent_cleared"
const ACT3_VEX_RIMWATCH_FINAL_DUEL := "act3_vex_rimwatch_final_duel"
const ACT3_CIRCUIT_COUNCIL_CLEARED := "act3_circuit_council_cleared"
const ACT3_APEX_CUP_CHAMPION := "act3_apex_cup_champion"
const ACT3_BATTLE_TOWER_UNLOCKED := "act3_battle_tower_unlocked"
const ACT3_SPIRE_BREACHED := "act3_spire_breached"
const ACT3_KORR_SERA_DOUBLES_CLEARED := "act3_korr_sera_doubles_cleared"
const ACT3_GAUNTLET_CLEARED := "act3_gauntlet_cleared"
const ACT3_CHIMERA_DEFEATED := "act3_chimera_defeated"
const ACT3_EXTINCTION_FOSSIL_RESOLVED := "act3_extinction_fossil_resolved"
const PROJECT_KPG_STOPPED := "project_kpg_stopped"

# ==============================================================================
# Finale & Post-Game: Epoch Council Citadel, Champion Vex & Tri-Core Protocol
# ==============================================================================
const EPOCH_COUNCIL_CLEARED := "epoch_council_cleared"
const CHAMPION_VEX_DEFEATED := "champion_vex_defeated"
const TRICORE_QUEST_STARTED := "tricore_quest_started"
const TRICORE_VEX_DEFEATED := "tricore_vex_defeated"
const TRICORE_SPLICER_UNLOCKED := "tricore_splicer_unlocked"
const POSTGAME_SUPERBOSS_DEFEATED := "postgame_superboss_defeated"
const SYNDICATE_HQ_EXEC_CLEARED := "syndicate_hq_exec_cleared"
const RIFT_CAPACITOR_SHATTERED := "rift_capacitor_shattered"
const ULTRA_NECROZMA_DEFEATED := "ultra_necrozma_defeated"
const SYNAPSE_SWARMLORD_RESOLVED := "synapse_swarmlord_resolved"
const HIVE_MIND_MASTER_EMBLEM_OBTAINED := "hive_mind_master_emblem_obtained"
const RED_GYARADOS_RESOLVED := "red_gyarados_resolved"
const ALDER_COTTAGE_DEFEATED := "alder_cottage_defeated"
const VOLO_SANCTUM_DEFEATED := "volo_sanctum_defeated"
const SHINY_HAXORUS_RESOLVED := "shiny_haxorus_resolved"
const SPIRITOMB_CAIRN_RESOLVED := "spiritomb_cairn_resolved"
const SLEEPING_SNORLAX_RESOLVED := "sleeping_snorlax_resolved"

# ==============================================================================
# Rare & Exclusive Anomaly Variant Progression Flags
# ==============================================================================
const ANOMALY_HIDDEN_BASE_ARMORED_SEEN := "anomaly_hidden_base_armored_seen"
const ANOMALY_HIDDEN_BASE_ECLIPSE_SEEN := "anomaly_hidden_base_eclipse_seen"
const ANOMALY_PRIMAL_RIFT_VAULT_OPEN := "anomaly_primal_rift_vault_open"
const ANOMALY_ECLIPSE_APEX_VAULT_OPEN := "anomaly_eclipse_apex_vault_open"
const ANOMALY_CRYSTAL_SHRINE_UNLOCKED := "anomaly_crystal_shrine_unlocked"
const ANOMALY_UNIQUE_MORPH_CLAIMED := "anomaly_unique_morph_claimed"
const BOGSTILT_PURIFICATION_CHAMBER_UNLOCKED := "bogstilt_purification_chamber_unlocked"


static func get_traversal_key_item_flags() -> Dictionary:
	return {
		"KEY_PALEO_BIKE": OWN_PALEO_BIKE,
		"KEY_AMBER_CUTTER": HAS_AMBER_CUTTER,
		"KEY_TIDE_RAFT": HAS_TIDE_RAFT,
		"KEY_CLIFF_CLAW": HAS_CLIFF_CLAW,
		"KEY_PTERO_WHISTLE": FAST_TRAVEL_UNLOCKED,
		"KEY_CHALLENGER_BEACON": HAS_CHALLENGER_BEACON,
		"KEY_AMBER_DRILL": HAS_AMBER_DRILL,
		"KEY_MOUNT_WHISTLE": HAS_MOUNT_WHISTLE,
	}


static func get_trial_flags() -> PackedStringArray:
	return PackedStringArray([
		APEX_TRIAL_1_CLEARED,
		APEX_TRIAL_2_CLEARED,
		APEX_TRIAL_3_CLEARED,
		APEX_TRIAL_4_CLEARED,
		APEX_TRIAL_5_CLEARED,
		APEX_TRIAL_6_CLEARED,
		APEX_TRIAL_7_CLEARED,
		APEX_TRIAL_8_CLEARED,
	])


static func get_mountain_path_flags() -> PackedStringArray:
	return PackedStringArray([
		AMBER_SPINE_CLEARED,
		WORLDHEARTH_LOWER_CROSSED,
		WORLDHEARTH_SUMMIT_CLEARED,
		CALDERA_ASCENT_CLEARED,
	])


static func get_act_flags(act: int) -> PackedStringArray:
	match act:
		1:
			return PackedStringArray([
				HAS_STARTER,
				DEFEATED_VEX_R1,
				ACT1_BEDROOM_TV_SEEN,
				ACT1_MOM_GEAR_GIVEN,
				ACT1_VEX_OUTSIDE_SEEN,
				ACT1_VEX_TOWN_GREETING_DONE,
				ACT1_VEX_TOWN_BATTLE_DONE,
				ACT1_LAB_SERA_TREMOR_SEEN,
				ACT1_IGNISAUR_ROAR_SEEN,
				ACT1_PROF_BIRCH_RESCUE_DONE,
				ACT1_ROUTE1_GRUNTS_SEEN,
				ACT1_VEX_ROUTE1_EXIT,
				MET_WHEELWRIGHT,
				BIKE_HEIST_ACTIVE,
				BIKE_RECOVERED,
				BIKE_HEIST_CLEARED,
				OWN_PALEO_BIKE,
				APEX_TRIAL_1_CLEARED,
				ACT1_VEX_CANYON_CROSSING,
				ACT1_OCHRE_DIG_RAID,
				AMBER_SPINE_CLEARED,
				APEX_TRIAL_2_CLEARED,
				HAS_AMBER_CUTTER,
				ACT1_BRIARWOOD_SPLICER_SCOUT,
				ACT1_SYNDICATE_INTRO_SEEN,
				ACT1_VESPERA_INCOGNITO_1_SEEN,
				ACT1_VEX_SPARKCRAG_REMATCH_DONE,
				ACT1_AURELIUS_WARNING_SEEN,
				ACT1_KORR_RELAY_CLEARED,
				ACT1_IGNITION_FOSSIL_RESOLVED,
				ACT1_TRIASSIC_COMPLETE,
			])
		2:
			return PackedStringArray([
				ACT2_ACCORD_LEARNED,
				APEX_TRIAL_3_CLEARED,
				ACT2_VEX_CAUSEWAY_AMBUSH,
				ACT2_SILTWATER_CARGO_INTERCEPT,
				ACT2_HIDDEN_BASE_FOUND,
				ACT2_ADMIN_KORR_BASE_DEFEATED,
				APEX_TRIAL_4_CLEARED,
				HAS_TIDE_RAFT,
				ACT2_BOILING_STRAIT_BARGE,
				WORLDHEARTH_LOWER_CROSSED,
				APEX_TRIAL_5_CLEARED,
				ACT2_FUSE_CRUCIBLE_SIEGE,
				ACT2_VEX_CRUCIBLE_2V2_CLEARED,
				ACT2_TALON_LEADER_CLASH_1V1,
				ACT2_FUSE_CRUCIBLE_CLEARED,
				ACT2_VESPERA_INCOGNITO_2_SEEN,
				ACT2_HUB_LOCKDOWN_CLEARED,
				ACT2_CONDUIT_FOSSIL_FREED,
				ACT2_VESPERA_REVEAL_SEEN,
				ACT2_VEX_PARTNER_REVEAL_SEEN,
				ACT2_TRICORE_LOG_FOUND,
				ANOMALY_HIDDEN_BASE_ARMORED_SEEN,
				ANOMALY_HIDDEN_BASE_ECLIPSE_SEEN,
				ANOMALY_CRYSTAL_SHRINE_UNLOCKED,
				ANOMALY_UNIQUE_MORPH_CLAIMED,
				BOGSTILT_PURIFICATION_CHAMBER_UNLOCKED,
				FAST_TRAVEL_UNLOCKED,
				HAS_CHALLENGER_BEACON,
			])
		3:
			return PackedStringArray([
				ACT3_RIMEGLASS_CONVOY,
				APEX_TRIAL_6_CLEARED,
				HAS_CLIFF_CLAW,
				ACT3_TALONSHEAR_LOOKOUT,
				APEX_TRIAL_7_CLEARED,
				ACT3_WORLDHEARTH_BREACHED,
				ACT3_WORLDHEARTH_TRIO_BOSS_CLEARED,
				WORLDHEARTH_SUMMIT_CLEARED,
				ACT3_WORLDHEARTH_STABILIZED,
				APEX_TRIAL_8_CLEARED,
				CALDERA_ASCENT_CLEARED,
				ACT3_VEX_RIMWATCH_FINAL_DUEL,
				ACT3_CIRCUIT_COUNCIL_CLEARED,
				ACT3_APEX_CUP_CHAMPION,
				ACT3_BATTLE_TOWER_UNLOCKED,
				ACT3_SPIRE_BREACHED,
				ACT3_KORR_SERA_DOUBLES_CLEARED,
				ACT3_GAUNTLET_CLEARED,
				ACT3_CHIMERA_DEFEATED,
				ACT3_EXTINCTION_FOSSIL_RESOLVED,
				PROJECT_KPG_STOPPED,
				EPOCH_COUNCIL_CLEARED,
				CHAMPION_VEX_DEFEATED,
				TRICORE_QUEST_STARTED,
				TRICORE_VEX_DEFEATED,
				TRICORE_SPLICER_UNLOCKED,
				ANOMALY_PRIMAL_RIFT_VAULT_OPEN,
				ANOMALY_ECLIPSE_APEX_VAULT_OPEN,
			])
		_:
			return get_all_registered_flags()


static func get_all_registered_flags() -> PackedStringArray:
	var all_f := PackedStringArray([
		REACHED_SYNDICATE_ZONE,
		HAS_OLD_ROD,
		HAS_GOOD_ROD,
		HAS_SUPER_ROD,
		HAS_AMBER_GOURD_PAIL,
		HAS_WATERING_PAIL,
		HAS_BICYCLE,
		SYNDICATE_SPROCKET_RECOVERED,
		POKERUS_EXPLAINED,
		SYNDICATE_HQ_EXEC_CLEARED,
		RIFT_CAPACITOR_SHATTERED,
		ULTRA_NECROZMA_DEFEATED,
		SYNAPSE_SWARMLORD_RESOLVED,
		HIVE_MIND_MASTER_EMBLEM_OBTAINED,
		RED_GYARADOS_RESOLVED,
		ALDER_COTTAGE_DEFEATED,
		VOLO_SANCTUM_DEFEATED,
		SHINY_HAXORUS_RESOLVED,
		SPIRITOMB_CAIRN_RESOLVED,
		SLEEPING_SNORLAX_RESOLVED,
	])
	for act_i in [1, 2, 3]:
		for fl in get_act_flags(act_i):
			if not all_f.has(fl):
				all_f.append(fl)
	return all_f


static func is_registered(flag_id: String) -> bool:
	return get_all_registered_flags().has(flag_id)
