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
	return plan
