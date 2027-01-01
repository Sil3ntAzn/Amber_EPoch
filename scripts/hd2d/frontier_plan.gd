extends RefCounted
## At the camp, the side desks flank an open parade route to the tournament desk.
static func lobby() -> Dictionary:
	if GameState and GameState.last_building_exit.get("building_id", "") == "rimwatch_battle_tower":
		return {"camp": true, "tower":Vector2(-111,-9), "dojo":Vector2(111,-9), "cup":Vector2(0,-63),
			"plaque":Vector2(-164,-12), "basin":Vector2(-130,81), "pc":Vector2(130,81),
			"lamps":[Vector2(-55,-42),Vector2(55,-42),Vector2(-91,52),Vector2(91,52)]}
	return {"camp": false, "tower":Vector2(-108,-46), "dojo":Vector2(108,-46), "cup":Vector2(0,-56),
		"plaque":Vector2(-162,-52), "basin":Vector2(-142,44), "pc":Vector2(142,44),
		"lamps":[Vector2(-84,-4),Vector2(84,-4),Vector2(-84,72),Vector2(84,72)]}

# Public halls with the old roadside shell have no residential wing.
# Each door uses its institution's colors, roof section and trade insignia.
const HALL_FRONTAGES := {
	"caldera_trial_02_mirei": ["df932c", "gym2_tesla_coil", "relay"],
	"canopy_amber_preserve": ["ab5a30", "lab_fossil_vitrine", "court"],
	"canopy_trial_04_soren": ["87438e", "gym4_bayou_lantern", "bell"],
	"canopy_trial_05_yara": ["2286ae", "gym5_tide_sluice", "wave"],
	"stormcrest_trial_06_cael": ["6baddc", "gym6_aurora_prism", "spire"],
	"stormcrest_trial_07_orin": ["43813c", "potted_monstera_celadon", "arbor"],
	"drakeperch_trial_08_draka": ["932738", "gym8_dragon_crest", "keep"],
	"route1_fossil_nursery": ["ba7546", "lab_cryo_ammonite", "nest"],
}
