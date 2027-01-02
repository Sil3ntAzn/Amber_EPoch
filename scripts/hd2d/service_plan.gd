extends RefCounted

# Reception offset, tutor and seat positions, decor, wood stain and screen length.
# Keep the west lift, east jobs board and north PC in consistent locations for travellers.
const CLINICS := {
	"amberlink_med_bay": [8,12, -83,24, 64,5, "lab_revival_console","55c3de",64],
	"ashcradle_med_bay": [-6,5, -98,12, 89,30, "gym3_forge_valve","df7046",52],
	"bogstilt_med_bay": [2,13, -85,24, 83,4, "gym4_bayou_lantern","95b672",68],
	"drakeperch_med_bay": [-4,8, -88,2, 61,33, "gym_guardian_statue","cf8158",76],
	"drakeperch_summit_med_bay": [8,-3, -70,14, 91,14, "gym8_dragon_crest","c49d54",58],
	"citadel_approach_med_bay": [0,18, -92,23, 74,25, "gym7_solar_mirror","c8a456",72],
	"fernhollow_med_bay": [4,2, -90,7, 80,13, "potted_monstera_celadon","64ab78",57],
	"frosthearth_med_bay": [-5,14, -84,20, 68,18, "gym6_aurora_prism","77bedb",49],
	"fusion_abyssal_med_bay": [4,4, -97,19, 92,6, "lab_cryo_ammonite","6885d8",62],
	"fusion_apex_med_bay": [0,-4, -86,15, 67,32, "gym8_warp_pad","ce97de",74],
	"fusion_splice_med_bay": [7,16, -94,9, 93,29, "lab_cryo_cyan","b58edd",56],
	"fusion_verdant_med_bay": [-3,6, -81,17, 64,8, "potted_bonsai_amber","8eb94f",66],
	"worldhearth_healing_shrine": [0,9, -96,19, 74,34, "gym3_magma_crucible","e29653",70],
	"ochrebasin_med_bay": [6,6, -73,16, 85,28, "lab_fossil_vitrine","c79455",52],
	"rimwatch_med_bay": [-6,-2, -87,23, 90,10, "mart_field_gear_rack","ba604e",66],
	"rh_canopy_tent": [2,10, -91,22, 67,28, "potted_cycad_fern","76b375",50],
	"rh_mirewatch_cabin": [-4,4, -92,4, 91,20, "gym4_alchemy_cauldron","98a45a",73],
	"sparkcrag_med_bay": [8,0, -71,9, 76,5, "gym2_tesla_coil","e3b355",70],
	"stormcrest_med_bay": [5,18, -84,22, 91,16, "gym2_volt_switch","889cde",58],
	"tideglass_med_bay": [-6,10, -96,15, 60,20, "gym5_tide_sluice","4bbfc6",62]
}

# Checkout, pharmacy, Pokeballs, field gear, local display and signed divider.
const MARKETS := {
	"amberlink_tech_mart":[-65,-43, 49,-57, 75,6, -82,20, -21,5, 62, "lab_server_mainframe","57d4e5"],
	"cycad_rare_relic_trader":[61,-36, -54,-53, -72,12, 80,23, 5,-6, -48, "lab_fossil_vitrine","a1c674"],
	"drakeperch_elite_mart":[0,-45, -76,-15, 71,-18, 84,40, -80,40, 70, "gym_guardian_statue","eeb744"],
	"drakeperch_tech_mart":[-66,-34, 70,-50, -66,28, 84,12, 2,-6, -48, "gym8_dragon_crest","d67a57"],
	"citadel_approach_tech_mart":[51,-55, -66,-37, 76,15, -75,26, -9,-5, 53, "gym7_solar_mirror","dbad52"],
	"fusion_splice_tech_mart":[-50,-52, 68,-27, -74,9, 85,34, 9,-13, -70, "lab_cryo_cyan","b48ad4"],
	"ochrebasin_tech_mart":[68,-44, -63,-54, 65,25, -92,5, -30,0, 48, "gym_strength_boulder","d49948"],
	"rimwatch_supply_tent":[7,-51, 76,-2, -70,8, -85,-52, 88,49, -54, "dojo_weapon_rack","c6614f"],
	"sparkcrag_tech_mart":[-73,-29, 69,-57, 41,4, -82,27, -14,0, 64, "gym2_tesla_coil","f1c954"],
	"sparkcrag_commerce_tower_se":[59,-47, -76,-49, -50,10, 83,10, 10,-14, -61, "lab_revival_console","52b9ca"],
	"tideglass_harbor_mart":[-54,-54, 64,-42, -64,15, 91,26, 18,-1, 53, "gym5_tide_sluice","4ac1b1"]
}

# Two apprentices drill across a single mat, on paired mats or in a diagonal line.
const DOJOS := {
	"fernhollow_battle_dojo":[-74,24, 70,-20, -52,50, 50,3, -79,67, "potted_cycad_fern","70ad62"],
	"tideglass_battle_dojo":[-86,-24, 83,-24, -63,0, 65,0, 76,55, "gym5_tide_sluice","4dc2c6"],
	"drakeperch_veteran_lodge":[-76,-16, 74,24, -51,8, 50,48, 78,70, "gym_guardian_statue","d19858"],
	"rimwatch_tournament_tent":[-88,16, 88,16, -59,36, 59,36, -84,64, "dojo_weapon_rack","bc684c"]
}


# Desk offset, desk curve, and the two challenger booths upstairs.
# Each booth centre drives the seats, the table and the trainer together.
const WARDS := {
	"amberlink_med_bay":[8,12,.58,-39,53,86,36],
	"ashcradle_med_bay":[12,4,.92,-34,38,79,68],
	"bogstilt_med_bay":[-14,7,.46,-47,68,74,42],
	"drakeperch_med_bay":[11,25,.84,-33,59,83,62],
	"drakeperch_summit_med_bay":[-8,1,.44,-42,40,77,47],
	"citadel_approach_med_bay":[0,24,1.,-45,56,67,56],
	"fernhollow_med_bay":[16,12,.71,-33,75,76,38],
	"frosthearth_med_bay":[-14,21,.95,-51,52,74,70],
	"fusion_abyssal_med_bay":[-12,3,.67,-37,70,87,50],
	"fusion_apex_med_bay":[0,-4,.46,-31,49,74,73],
	"fusion_splice_med_bay":[13,23,.59,-41,46,89,57],
	"fusion_verdant_med_bay":[-3,6,.89,-42,61,72,34],
	"worldhearth_healing_shrine":[0,18,.42,-46,45,75,58],
	"ochrebasin_med_bay":[6,6,.82,-32,52,80,73],
	"rimwatch_med_bay":[14,3,.57,-47,71,65,66],
	"rh_canopy_tent":[9,15,.76,-34,51,92,40],
	"rh_mirewatch_cabin":[-4,4,.92,-45,63,84,69],
	"sparkcrag_med_bay":[13,5,.38,-33,65,76,45],
	"stormcrest_med_bay":[-14,23,.55,-37,58,88,68],
	"tideglass_med_bay":[-10,15,.74,-46,38,82,44]
}

static func tables(id: String) -> Array[Vector2]:
	var row: Array = WARDS.get(id,[0,0,1,-33,47,76,45])
	return [Vector2(row[3],row[4]),Vector2(row[5],row[6])]


static func clinic(id: String) -> Dictionary:
	var row: Array = CLINICS.get(id, [0,0,-88,12,76,22,"potted_cycad_fern","c78146",58])
	var flip := id in ["bogstilt_med_bay","fusion_abyssal_med_bay","fusion_apex_med_bay",
		"drakeperch_med_bay","frosthearth_med_bay","rimwatch_med_bay","rh_canopy_tent",
		"stormcrest_med_bay","tideglass_med_bay"]
	var side := -1 if flip else 1
	var span := float(row[8])
	var bottom := float(row[3]) + 40.0
	var ward: Array = WARDS.get(id,[row[0],row[1],1.])
	return {"shift":Vector2(ward[0],ward[1]), "curve":float(ward[2]), "tutor":Vector2(side*row[2],row[3]), "bench":Vector2(side*row[4],row[5]),"side":side,
		"divider":Rect2(134-span if flip else -134,bottom,span,6), "display":Vector2(side*(span-119), minf(bottom+11,69.0)),
		"focus":str(row[6])+".png", "dye":Color(row[7])}


static func market(id: String) -> Dictionary:
	var row: Array = MARKETS.get(id, MARKETS.amberlink_tech_mart)
	var width := float(row[10])
	return {"clerk":Vector2(row[0],row[1]), "med":Vector2(row[2],row[3]), "orb":Vector2(row[4],row[5]),
		"gear":Vector2(row[6],row[7]),"display":Vector2(row[8],row[9]),
		"divider":Rect2(-121 if width < 0 else 121-width, 58, absf(width), 6),
		"focus":str(row[11])+".png", "dye":Color(row[12])}


static func school(id: String) -> Dictionary:
	var row: Array = DOJOS.get(id, DOJOS.fernhollow_battle_dojo)
	var side := signf(float(row[8]))
	return {"ren":Vector2(row[0],row[1]),"kira":Vector2(row[2],row[3]), "first":Vector2(row[4],row[5]), "second":Vector2(row[6],row[7]),
		"display":Vector2(row[8],row[9]), "divider":Rect2(30 if side>0 else -66, row[9],36,6),
		"focus":str(row[10])+".png","dye":Color(row[11])}
