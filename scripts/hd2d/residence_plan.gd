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
	return plan
