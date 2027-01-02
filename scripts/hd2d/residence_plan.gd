extends RefCounted

# Use the same local pixel coordinates for collision, interaction and the HD-2D set.
# Keep the central aisle, gift stand and the door clear, even after a rest.
static func for_room(theme: String, building_id: String) -> Dictionary:
	var plan := {
		"rest": Vector2(-76, 24), "seat": Vector2(68, 26), "wake": Vector2(30, 0),
		"stand": Vector2(0, -16), "office": false, "desk": Vector2(-56, -34),
		"rug": "crimson", "building": building_id
	}
	match theme:
		"metropolis_office_tower":
			plan.office = true
			plan.rest = Vector2(-74, 34)
			plan.seat = Vector2(54, 42)
			plan.desk = Vector2(-52, -23)
			plan.rug = "teal"
		"botanist_cottage", "fisherman_cottage", "canopy_treehouse":
			plan.rest = Vector2(-69, 38)
			plan.seat = Vector2(63, 14)
			plan.stand = Vector2(0, 19)
			plan.rug = "sage"
		"hearth_bakery", "nordic_longhouse", "obsidian_foundry_smithy":
			plan.rest = Vector2(-76, 33)
			plan.seat = Vector2(49, 31)
			plan.desk = Vector2(-47, -28)
		"fossil_researcher", "maritime_museum_hall", "cartographer_studio":
			plan.rug = "teal"
			plan.seat = Vector2(55, 39)
			plan.desk = Vector2(-53, -22)
	# Public buildings provide a place for the team to rest between errands.
	plan.public_room = plan.office or theme in ["maritime_museum_hall", "obsidian_foundry_smithy"] or building_id in [
		"basalt_cottage_green", "basalt_cottage_east", "ochrebasin_fossil_appraiser",
		"ashcradle_cottage_east", "ashcradle_cottage_west", "bogstilt_herbalist_hut",
		"bogstilt_stilt_east", "frosthearth_council_outpost", "frosthearth_alpine_teahouse",
		"tideglass_ferry_dock", "drakeperch_citadel_c", "worldhearth_accord_sanctum",
		"splice_ribbon_syndicate", "splice_battle_cafe"
	]
	if theme == "maritime_museum_hall" or building_id == "tideglass_ferry_dock":
		plan.rest = Vector2(-70, 42)
		plan.seat = Vector2(69, 34)
		plan.rug = "teal"
	elif building_id in ["ashcradle_herb_apothecary", "bogstilt_herbalist_hut", "frosthearth_alpine_teahouse"]:
		plan.rug = "sage"
	elif building_id in ["sparkcrag_wind_wheel_generator", "ashcradle_cottage_west", "ashcradle_cottage_east"]:
		plan.rug = "teal"
	if ROOMS.has(building_id):
		_furnish(plan, building_id)
	return plan


# Three furniture rows. The fourth north bay is the regional hearth.
# b bookcase, d desk, a host, g gift, r rest, s seat, p pet, f trade display.
# The two numbers give the signed length and depth of the wing divider in pixels.
const ROOMS := {
	"bellwick_shop": "bdf r..a s.pg -56 15 gym3_magma_crucible e37f44",
	"bellwick_archive": "fab .dg. pr.s 58 16 lab_server_mainframe 46cace",
	"bellwick_loft": "bpf .g.d r.as -45 -29 gym5_tide_sluice 64ba95",
	"amberlink_skyrail_tower_nw": "bda g..f rs.p -66 -30 lab_server_mainframe 57d4e5",
	"amberlink_amber_tower_ne": "fbd .a.g sp.r 60 16 tv_console_retro f5ac48",
	"amberlink_radio_tower": "bfd s.ar gp.. -51 16 lab_revival_console e47b89",
	"ashcradle_ember_smith": "fba .dg. rs.p 62 15 gym3_magma_crucible f58a45",
	"ashcradle_cottage_west": "bfa r..g .pds -72 17 gym5_tide_sluice 5acbcc",
	"ashcradle_cottage_east": "dbf g.a. rs.p -44 -30 gym2_volt_switch f5c155",
	"ashcradle_herb_apothecary": "bda f.sg r..p -52 16 gym4_alchemy_cauldron 9ebc53",
	"basalt_cottage_nw": "rbd .a.g fs.p 58 16 potted_monstera_celadon 94bc4e",
	"basalt_cottage_ne": "bfa .pdg r.s. -64 16 gym_guardian_statue e4964b",
	"basalt_cottage_cove": "bdp g.ar f.s. -54 -30 gym5_tide_sluice 6fc7d2",
	"basalt_cottage_east": "fba s.d. r.pg 60 -29 gym7_solar_mirror 55a4cc",
	"basalt_cottage_green": "bda r.fg p.s. -58 16 dining_table_oak e89e42",
	"basalt_rival_house": "rbf .apg d.s. 46 -29 dojo_weapon_rack c65954",
	"bogstilt_herbalist_hut": "bfa p..d rg.s 52 17 gym4_alchemy_cauldron 67ad90",
	"bogstilt_stilt_west": "bda r..f .gsp 66 -29 mart_field_gear_rack 56999c",
	"bogstilt_stilt_center": "fba d.pg s..r -50 16 gym4_bayou_lantern eeb444",
	"bogstilt_stilt_east": "dbp g.af rs.. -66 16 mart_field_gear_rack 9cab59",
	"cycad_treehouse_west": "bdf r..a pg.s 49 -30 mart_field_gear_rack 8bc3ab",
	"cycad_treehouse_center": "fbd s.ag rp.. -56 16 lab_cryo_ammonite a4a4e2",
	"cycad_treehouse_east": "rba .f.g d.ps 57 16 herb_wall_shelf cea373",
	"drakeperch_citadel_c": "fba g.ds r..p -58 -29 gym_guardian_statue dfb75f",
	"drakeperch_citadel_e": "bdf g.as p..r 68 16 dojo_sandbag_stand c75148",
	"fernhollow_player_house": "rbd .paf g.s. 53 -30 cafe_table_round e7b761",
	"fernhollow_rival_house": "bfa s..d rg.p -66 15 dojo_training_dummy 88aa62",
	"fernhollow_campfire_overlook": "bdp f.as r.g. -58 15 dining_table_oak f47e4c",
	"frosthearth_council_outpost": "fbd .asr gp.. -46 -30 gym8_dragon_crest 74afd5",
	"frosthearth_longhouse_w": "rba .pdg fs.. 65 -30 mart_field_gear_rack 76bcd1",
	"frosthearth_longhouse_c": "bfa d..r sp.g 51 -29 potted_bonsai_amber 9ce4ec",
	"frosthearth_longhouse_e": "bda s.fp r..g -68 16 armchair_emerald c87c57",
	"frosthearth_alpine_teahouse": "bda g..r fps. 60 -29 potted_bonsai_amber 83bdad",
	"splice_ribbon_syndicate": "fba r..d pg.s -57 16 game_corner_marquee c08bd4",
	"splice_battle_cafe": "bda p.fs r..g 56 -30 arcade_cabinet_retro e47173",
	"worldhearth_accord_sanctum": "bfd r.ag s..p -68 17 gym7_solar_mirror f2c663",
	"ochrebasin_excavation_guildhouse": "fbd .par gs.. 49 -29 mart_field_gear_rack d79c56",
	"ochrebasin_fossil_appraiser": "bfa g..s rp.d -62 17 lab_cryo_ammonite 9accb5",
	"ochrebasin_apricorn_smithy": "dbp f.ag s..r 56 16 gym3_forge_valve d37948",
	"rimwatch_camp_cabin": "bdf r.ag ps.. -53 -29 dojo_weapon_rack d25a51",
	"sparkcrag_amber_exchange_tower": "fba s.dg rp.. -48 17 lab_revival_console 58c6b6",
	"sparkcrag_stormglass_tower_ne": "bfd p.ag r..s 54 -30 gym2_tesla_coil 74adf3",
	"sparkcrag_condo_tower_sw": "rbf .aps g..d -60 -30 bedroom_plushies_shelf e2979c",
	"sparkcrag_wind_wheel_generator": "fba d.sg r..p 49 16 gym2_volt_switch ecc15a",
	"tideglass_maritime_museum": "fbd r..a gs.p 61 -30 lab_cryo_ammonite 41b2c5",
	"tideglass_ferry_dock": "dbf s.ag rp.. -56 -29 mart_field_gear_rack 5ca3cd",
	"tideglass_paleo_fan_club": "bfa p..g ds.r 54 17 bedroom_plushies_shelf f2b566",
}

const ANCHORS := [
	Vector2(-78,-56), Vector2(-32,-56), Vector2(12,-56),
	Vector2(-81,-7), Vector2(-36,-7), Vector2(14,-7), Vector2(65,-7),
	Vector2(-79,43), Vector2(-35,43), Vector2(37,43), Vector2(78,43)
]


static func _furnish(plan: Dictionary, building_id: String) -> void:
	var spec := str(ROOMS[building_id]).split(" ")
	var grid := spec[0] + spec[1] + spec[2]
	var keys := {"b":"shelf", "d":"desk", "a":"host", "g":"gift", "r":"rest", "s":"seat", "p":"pet", "f":"display"}
	for code: String in keys:
		plan[keys[code]] = ANCHORS[grid.find(code)]
	var length_px := float(spec[3])
	var left := -112.0 if length_px < 0 else 112.0 - length_px
	plan.divider = Rect2(left, float(spec[4]) - 3, absf(length_px), 6)
	plan.focus = spec[5] + ".png"
	plan.dye = Color(spec[6])
	# Stand on the aisle side. Long furniture in the next bay can block a sideways exit.
	plan.wake = _landing(plan, plan.rest, 24, 32)
	plan.stand = _landing(plan, plan.seat, 18, 26)


static func _landing(plan: Dictionary, center: Vector2, depth: int, breadth: int) -> Vector2:
	var best := Vector2.ZERO
	var clearance := -INF
	var bounds := Rect2(-101, -74, 202, 144)
	var obstacles: Array[Rect2] = [plan.divider, Rect2(39,-79,54,22)]
	for key: String in ["shelf","desk","host","gift","rest","seat","pet","display"]:
		if plan[key] == center:
			continue
		var half := Vector2(19,13) if key in ["desk","rest"] else Vector2(15,10)
		obstacles.append(Rect2(plan[key] - half, 2.0 * half))
	for offset: Vector2 in [Vector2(0,depth),Vector2(0,-depth),Vector2(breadth,0),Vector2(-breadth,0),
			Vector2(breadth,depth),Vector2(-breadth,depth),Vector2(breadth,-depth),Vector2(-breadth,-depth)]:
		var at := center + offset
		if not bounds.has_point(at) or (absf(at.x) < 28 and at.y > 54):
			continue
		var gap := 60.0
		for box: Rect2 in obstacles:
			gap = minf(gap, at.distance_to(at.clamp(box.position, box.end)))
		var score := minf(gap, 13) - 0.04 * offset.length()
		if score > clearance:
			best = offset
			clearance = score
	return best
