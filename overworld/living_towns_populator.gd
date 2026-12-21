class_name LivingTownsPopulator
extends RefCounted

## Data-Driven "Living Towns" Ambient World-Building Populator (res://overworld/living_towns_populator.gd).
## Layers roaming B2W2/HGSS-style NPCs (with reactive Apex Crest & Follower Dino dialogue),
## roaming/napping ambient dinosaurs, gliding sky silhouettes, animated biome environmental props,
## environmental storytelling clutter, warm amber window/lantern glow halos, and interactive
## bronze Town Notice Boards onto all 12 Kindle Isles settlements and both Route Rest Houses.

const TOWN_BIOME_AMBIENT_MAP: Dictionary = {
	"fernhollow":           "amb_coastal_waves",
	"basalt_haven":         "amb_coastal_waves",
	"tideglass_cove":       "amb_coastal_waves",
	"ochrebasin":           "amb_forge_quarry",
	"ashcradle":            "amb_forge_quarry",
	"rimwatch_camp":        "amb_forge_quarry",
	"sparkcrag":            "amb_mountain_wind",
	"sparkcrag_city":       "amb_mountain_wind",
	"amberlink_hub":        "amb_mountain_wind",
	"frosthearth":          "amb_mountain_wind",
	"drakeperch":           "amb_mountain_wind",
	"geyserwind_hall":      "amb_mountain_wind",
	"bogstilt":             "amb_marsh_crickets",
	"cycad_spire":          "amb_marsh_crickets",
	"route_rest_mirewatch": "amb_marsh_crickets",
	"route_rest_canopy":    "amb_marsh_crickets",
	"apex_distortion_spire": "amb_ancient_ruin",
}


static func get_ambient_cue_for_zone(zone_id: String) -> String:
	return str(TOWN_BIOME_AMBIENT_MAP.get(zone_id.strip_edges().to_lower(), ""))


static func populate_zone(zone: OverworldZone2D) -> void:
	if zone == null or not is_instance_valid(zone.ysort_entities):
		return
	var zid := zone.zone_id.strip_edges().to_lower()
	if not TOWN_BIOME_AMBIENT_MAP.has(zid):
		return
	if zone.has_meta("_living_towns_populated"):
		return
	zone.set_meta("_living_towns_populated", true)

	match zid:
		"fernhollow":
			_populate_fernhollow(zone)
		"basalt_haven":
			_populate_basalt_haven(zone)
		"ochrebasin":
			_populate_ochrebasin(zone)
		"sparkcrag", "sparkcrag_city":
			_populate_sparkcrag(zone)
		"amberlink_hub":
			_populate_amberlink_hub(zone)
		"ashcradle":
			_populate_ashcradle(zone)
		"bogstilt":
			_populate_bogstilt(zone)
		"tideglass_cove":
			_populate_tideglass_cove(zone)
		"frosthearth":
			_populate_frosthearth(zone)
		"cycad_spire":
			_populate_cycad_spire(zone)
		"drakeperch":
			_populate_drakeperch(zone)
		"rimwatch_camp":
			_populate_rimwatch_camp(zone)
		"geyserwind_hall":
			_populate_geyserwind_hall(zone)
		"route_rest_mirewatch":
			_populate_rest_house(zone, "Mirewatch Rest Cabin", "Midway Hearth Between Bogstilt & Frosthearth", "finnyx", "marsh_fireflies")
		"route_rest_canopy":
			_populate_rest_house(zone, "Canopy Rest Cabin", "Highland Shelter Between Frosthearth & Cycad Spire", "cycylo", "canopy_spores")
		"apex_distortion_spire":
			_add_legendary_shrine_portal(zone, "ShrinePortalDialga", "shrine_temporal_dialga", "EPOCH TEMPORAL COLONNADE",
				"res://overworld/sanctuaries/shrine_temporal_dialga.tscn", Vector2(224.0, 140.0), "apex_resonance_key", Color("#9E62FF"), Color("#F4A236"))

	# Add subtle warm amber window/doorway glow halos to every building in this settlement
	_mount_building_warm_halos(zone)
	# Validate every newly spawned walker & dino so zero actors ever overlap roofs/walls
	_validate_living_actors(zone)


static func _populate_fernhollow(zone: OverworldZone2D) -> void:
	# Signature moment 1: Kid playfully chasing a darting Kindlony hatchling in the sunny plaza near the campfire overlook!
	_add_dino(zone, "FernhollowPlayfulHatchling", "kindlony", "Playful Hatchling", Vector2(548.0, 342.0), "sniff",
		PackedVector2Array([Vector2(526.0, 342.0), Vector2(582.0, 342.0), Vector2(582.0, 372.0), Vector2(526.0, 372.0)]),
		28.0, true, PackedStringArray(["The little Kindlony hatchling yips happily and zig-zags ahead of its best friend!", "Tiny ember sparks trail behind its tail as it darts near the campfire overlook."]))
	var kid := _add_walker(zone, "FernhollowPlayfulKid", "Milo", "youngster", Vector2(514.0, 344.0),
		PackedVector2Array([Vector2(514.0, 344.0), Vector2(564.0, 356.0)]), "follower", "Fernhollow",
		"[mood=happy]Hey, wait up! My hatchling always gets hyper right before campfire stew time!", 30.0, true)
	kid.chase_target_name = "FernhollowPlayfulHatchling"

	# Signature moment 2: Villager tending raised garden planters + Trial Guide
	_add_prop(zone, "FernhollowGardenBedA", "garden_planter", Vector2(236.0, 336.0))
	_add_prop(zone, "FernhollowGardenBedB", "garden_planter", Vector2(272.0, 336.0))
	_add_walker(zone, "FernhollowGardener", "Villager Clara", "villager_botanist", Vector2(252.0, 354.0),
		PackedVector2Array([Vector2(234.0, 354.0), Vector2(276.0, 354.0)]), "crests", "Fernhollow",
		"[mood=happy]Fresh Triassic ferns and Oran Sap sprouts love Fernhollow's warm coastal breeze!", 20.0)
	_add_walker(zone, "FernhollowPlazaStroller", "Trial Guide Rowan", "trial_guide", Vector2(448.0, 332.0),
		PackedVector2Array([Vector2(436.0, 332.0), Vector2(492.0, 332.0), Vector2(492.0, 294.0)]), "both", "Fernhollow",
		"[mood=happy]Nothing beats strolling Fernhollow's sunny plaza—ready to tackle the Kindle Isles circuit?", 24.0)

	# Animated biome props: campfire overlook flames, swaying ferns & canopy spores
	_add_prop(zone, "FernhollowOverlookFire", "campfire_embers", Vector2(666.0, 206.0), 1.05)
	for i in range(4):
		var pts: Array[Vector2] = [Vector2(182.0, 266.0), Vector2(302.0, 212.0), Vector2(498.0, 212.0), Vector2(476.0, 376.0)]
		_add_prop(zone, "FernhollowSwayFern_%d" % i, "swaying_fern", pts[i])
	_add_prop(zone, "FernhollowCanopySporesA", "canopy_spores", Vector2(376.0, 264.0))
	_add_prop(zone, "FernhollowCanopySporesB", "canopy_spores", Vector2(560.0, 290.0))

	_add_notice_board(zone, Vector2(458.0, 296.0), "Fernhollow", "Coastal Starter Hub & Canopy Crossroads",
		"Press [Shift] to sprint or [Ctrl] to sneak quietly near wild tall grass!",
		"Warden Moss's Arena waits north of the plaza—Fire and Flying moves cut cleanly through canopy defenses.",
		"Fernhollow celebrates your Trial victory! Master Cog's Wheelworks salutes you!",
		"apex_trial_2_cleared",
		PackedStringArray(["Ginkgo's Lab", "Med-Bay", "Battle Dojo", "Basalt Wheelworks", "Campfire Overlook"]))
	_add_sky_gliders(zone, "seabird", 2)


static func _populate_basalt_haven(zone: OverworldZone2D) -> void:
	# Classic Starter Village life: napping village Tricerock, friendly neighbors & kids strolling cozy house lanes!
	_add_dino(zone, "BasaltVillageTricerock", "tricerock", "Village Tricerock", Vector2(258.0, 366.0), "nap",
		PackedVector2Array([Vector2(258.0, 366.0)]), 14.0, false,
		PackedStringArray(["A sleepy Tricerock sunbathes on the cozy village green beside Baker Bramble's House!", "Its warm basalt frill hums peacefully in the Basalt Haven morning breeze."]))
	_add_walker(zone, "BasaltNeighborNora", "Neighbor Nora", "villager_elder_f", Vector2(246.0, 424.0),
		PackedVector2Array([Vector2(228.0, 424.0), Vector2(272.0, 424.0)]), "follower", "Basalt Haven",
		"[mood=happy]Morning! If your partner ever gets tired on Route 1, Mom always cooks up a meal and heals your whole team for free at home!", 20.0)
	_add_walker(zone, "BasaltCoveNeighbor", "Villager Corin", "reef_diver", Vector2(468.0, 152.0),
		PackedVector2Array([Vector2(458.0, 152.0), Vector2(536.0, 152.0)]), "crests", "Basalt Haven",
		"[mood=happy]Nothing beats the sea breeze from our quiet starter-village fishing pier—Old Angler Bram's been casting out there since sunrise!", 22.0)

	# Infinite Fusion-style Splicer researcher, curious kid & elder strolling near the cottages!
	_add_persona_walker(zone, "BasaltSplicerScout", "Lab Intern Kiki", "splicer_geek", Vector2(352.0, 264.0),
		PackedVector2Array([Vector2(338.0, 264.0), Vector2(366.0, 264.0)]), "splicer_researcher", "Basalt Haven", 18.0)
	_add_persona_walker(zone, "BasaltCuriousKid", "Sprout Kid Pip", "youngster", Vector2(268.0, 304.0),
		PackedVector2Array([Vector2(256.0, 304.0), Vector2(288.0, 304.0)]), "curious_kid", "Basalt Haven", 24.0)
	_add_persona_walker(zone, "BasaltSkepticalElder", "Elder Marlo", "campfire_lorekeeper", Vector2(516.0, 264.0),
		PackedVector2Array([Vector2(492.0, 264.0), Vector2(548.0, 264.0)]), "skeptical_elder", "Basalt Haven", 16.0)

	# Peaceful coastal starter-village touches: gentle shore foam, buoy & moored skiff!
	_add_prop(zone, "BasaltCoveFoam", "shore_foam", Vector2(512.0, 82.0))
	_add_prop(zone, "BasaltCoveBuoy", "harbor_buoy", Vector2(496.0, 56.0))
	_add_prop(zone, "BasaltCoveBoat", "harbor_boat", Vector2(616.0, 62.0))

	_add_notice_board(zone, Vector2(388.0, 248.0), "Basalt Haven", "Peaceful Starter Village • Von Valencius Lab",
		"Visit Prof. Von Valencius's Lab for your first partner! Mom heals your whole party at home—and Ochrebasin north of Route 1 has the first Med-Bay, Berry Stall & Apricorn Smithy.",
		"Keep an eye out for Rival Vex on the village lanes before heading north onto Route 1!",
		"Basalt Haven cheers proudly for its hometown hero of the Kindle Isles circuit!",
		"apex_trial_1_cleared",
		PackedStringArray(["Von Valencius Lab", "Player's House", "Rival Vex's House", "Village Cottages", "Fishing Pier"]))
	_add_sky_gliders(zone, "seabird", 2)


static func _populate_ochrebasin(zone: OverworldZone2D) -> void:
	# Signature moment: Guild diggers inspecting stacked fossil crates outside Paleo-Excavation Guildhouse!
	_add_prop(zone, "OchreFossilCratesA", "fossil_crates", Vector2(142.0, 344.0))
	_add_prop(zone, "OchreFossilCratesB", "fossil_crates", Vector2(236.0, 350.0))
	_add_prop(zone, "OchreAppraiserCrates", "fossil_crates", Vector2(552.0, 344.0))
	_add_walker(zone, "OchreGuildDiggerA", "Ruin Maniac Renn", "ruin_maniac", Vector2(174.0, 368.0),
		PackedVector2Array([Vector2(154.0, 368.0), Vector2(226.0, 368.0)]), "crests", "Ochre Basin",
		"[mood=happy]Just hauled fresh Triassic shale crates back from Amber Spine Pass—check these fossil ridges!", 22.0)
	_add_walker(zone, "OchreGuildDiggerB", "Appraiser Aide Mira", "paleo_tech_guy", Vector2(476.0, 366.0),
		PackedVector2Array([Vector2(464.0, 366.0), Vector2(526.0, 366.0)]), "follower", "Ochre Basin",
		"[mood=happy]We log unearthed Amber Shards on our Paleo-Tech slates right outside the Appraiser's House!", 22.0)
	_add_dino(zone, "OchreQuarryAnkylith", "ankylith", "Quarry Ankylith", Vector2(318.0, 366.0), "sniff",
		PackedVector2Array([Vector2(304.0, 366.0), Vector2(342.0, 366.0)]), 16.0, false,
		PackedStringArray(["A tough Ankylith thumps its armored tail against the warm sandstone plaza!", "Guild crews rely on Ankylith to test rock-wall stability."]))

	_add_prop(zone, "OchreSmithyBarrels", "apricorn_ore_barrels", Vector2(656.0, 238.0))
	_add_prop(zone, "OchreSmithySmoke", "chimney_smoke", Vector2(628.0, 168.0))

	_add_notice_board(zone, Vector2(388.0, 268.0), "Ochre Basin", "The Basin Crossroads • Trial I",
		"First Hub Tip: Rest at the Med-Bay, grab your Amber-Gourd Pail from Botanist Tala's Berry Stall, and forge Apricorn Pokeballs at the SW Smithy!",
		"Warden Taro's Basalt Stadium looms to the north—Water and Grass partners counter his Rock/Fire squad.",
		"Bulletin: Challenger conquered Warden Taro's Basalt Stadium and earned Apex Crest I!",
		"apex_trial_1_cleared",
		PackedStringArray(["Basalt Stadium", "Med-Bay", "Tech-Mart", "Berry & Sap Stall", "Apricorn Smithy", "Paleo-Excavation Guild"]))
	_add_sky_gliders(zone, "pterosaur", 2)


static func _populate_sparkcrag(zone: OverworldZone2D) -> void:
	# Signature animated props: Spinning bronze wind-wheels, storm-glass glints & street market crates
	_add_prop(zone, "SparkcragWindWheelNW", "wind_wheel", Vector2(182.0, 224.0), 1.15)
	_add_prop(zone, "SparkcragWindWheelNE", "wind_wheel", Vector2(598.0, 224.0), 1.15)
	_add_prop(zone, "SparkcragWindWheelGen", "wind_wheel", Vector2(162.0, 294.0), 1.10)
	_add_prop(zone, "SparkcragWindWheelSE", "wind_wheel", Vector2(566.0, 336.0), 1.05)

	_add_prop(zone, "SparkcragStormGlassW", "storm_glass_glint", Vector2(342.0, 316.0), 1.05)
	_add_prop(zone, "SparkcragStormGlassE", "storm_glass_glint", Vector2(462.0, 316.0), 1.05)
	_add_prop(zone, "SparkcragMarketCrates", "market_crates", Vector2(592.0, 240.0))

	# Bustling Pokémon-Metropolis Cast: Commuters, Shoppers, Engineers, Ace Trainers, Kids & Syndicate HQ Sentries!
	_add_walker(zone, "SparkcragEngineer", "Storm Engineer Bram", "apricorn_artisan", Vector2(344.0, 282.0),
		PackedVector2Array([Vector2(318.0, 282.0), Vector2(376.0, 282.0), Vector2(376.0, 332.0)]), "crests", "Sparkcrag City",
		"Our bronze wind-wheels and geothermal cores power every skyscraper from Amber Exchange Tower to the Trading Post!", 24.0)
	_add_walker(zone, "SparkcragTraderVisitor", "Ace Scout Tessa", "scout_female", Vector2(448.0, 282.0),
		PackedVector2Array([Vector2(448.0, 276.0), Vector2(544.0, 276.0), Vector2(544.0, 312.0)]), "follower", "Sparkcrag City",
		"Between the skyscrapers, Guildhall, and Trading Post, Sparkcrag City never sleeps—stock up on Held Relics while you're downtown!", 26.0)
	_add_walker(zone, "SparkcragCommuterA", "Executive Mara", "aurora", Vector2(268.0, 280.0),
		PackedVector2Array([Vector2(214.0, 280.0), Vector2(326.0, 280.0)]), "both", "Sparkcrag City",
		"I work on the fourth floor of Amber Exchange Tower! The view of the whole Triassic skyline is unreal up there.", 28.0)
	_add_walker(zone, "SparkcragCommuterB", "Analyst Corbin", "relic_appraiser", Vector2(414.0, 206.0),
		PackedVector2Array([Vector2(414.0, 174.0), Vector2(414.0, 256.0)]), "crests", "Sparkcrag City",
		"Notice that massive dark obsidian skyscraper on the northeast boulevard? That's the Obsidian Syndicate's downtown HQ—gives everyone the chills.", 26.0)
	_add_walker(zone, "SparkcragShopper", "City Shopper Lin", "villager_lass", Vector2(616.0, 278.0),
		PackedVector2Array([Vector2(572.0, 278.0), Vector2(676.0, 278.0)]), "follower", "Sparkcrag City",
		"I popped out of Kindle Commerce Plaza to grab fresh berries from Master Orlo's stall—Sparkcrag's avenues are packed today!", 24.0)
	_add_walker(zone, "SparkcragSouthWalker", "Courier Dax", "scout_male", Vector2(396.0, 368.0),
		PackedVector2Array([Vector2(396.0, 336.0), Vector2(396.0, 444.0)]), "both", "Sparkcrag City",
		"Express delivery straight up Grand Boulevard! Watch your step—trainers pour in from Route 1 all day long!", 30.0)
	_add_persona_walker(zone, "SparkcragSkylineKid", "Skyline Kid Leo", "youngster", Vector2(246.0, 356.0),
		PackedVector2Array([Vector2(228.0, 356.0), Vector2(266.0, 356.0)]), "curious_kid", "Sparkcrag City", 24.0)
	_add_persona_walker(zone, "SparkcragSplicerAnalyst", "Dr. Vesper", "splicer_geek", Vector2(564.0, 326.0),
		PackedVector2Array([Vector2(546.0, 326.0), Vector2(598.0, 326.0)]), "splicer_researcher", "Sparkcrag City", 20.0)

	# Obsidian Syndicate HQ Exterior Sentries flanking the towering Villain Headquarters Plaza!
	_add_walker(zone, "SyndicateHQGuardWest", "Syndicate Lookout", "syndicate_grunt", Vector2(486.0, 184.0),
		PackedVector2Array([Vector2(486.0, 184.0)]), "crests", "Sparkcrag City",
		"Halt, kid! You're staring at Obsidian Syndicate Headquarters. Think you're tough enough to step through those glass doors?", 0.0)
	_add_walker(zone, "SyndicateHQGuardEast", "Syndicate Enforcer", "syndicate_grunt", Vector2(546.0, 184.0),
		PackedVector2Array([Vector2(546.0, 184.0)]), "follower", "Sparkcrag City",
		"Director Kael's tower is the tallest spire in Sparkcrag City! Security's tight inside—don't touch our Holo-Map or the Vault!", 0.0)

	# Living City Partner Dinosaurs strolling along the plaza & avenues!
	_add_dino(zone, "SparkcragPlazaPteravolt", "pteravolt", "Cliff Pteravolt", Vector2(436.0, 334.0), "sniff",
		PackedVector2Array([Vector2(428.0, 334.0), Vector2(476.0, 334.0), Vector2(452.0, 356.0)]), 22.0, false,
		PackedStringArray(["A sleek Pteravolt spreads its crackling wings to catch Sparkcrag's skyscraper updrafts!", "Tiny static sparks dance across the storm-glass crystals nearby."]))
	_add_dino(zone, "SparkcragBoulevardKindlony", "kindlony", "City Kindlony", Vector2(318.0, 298.0), "sniff",
		PackedVector2Array([Vector2(292.0, 298.0), Vector2(354.0, 298.0)]), 20.0, false,
		PackedStringArray(["A friendly city-raised Kindlony trots happily beside the stone avenue!", "Commuters toss it roasted Oran Sap treats on their way to work."]))
	_add_dino(zone, "SparkcragTowerTrilobug", "trilobug", "Plaza Trilobug", Vector2(586.0, 356.0), "sniff",
		PackedVector2Array([Vector2(574.0, 356.0), Vector2(616.0, 356.0)]), 18.0, false,
		PackedStringArray(["A polished Trilobug skitters across the sunny flagstones outside Commerce Plaza!"]))

	_add_notice_board(zone, Vector2(364.0, 248.0), "Sparkcrag City", "Storm-Glass Metropolis • Skyscraper District",
		"Explore downtown skyscrapers, visit the Guildhall for Move/Relic tuning, or infiltrate the Obsidian Syndicate HQ to the northeast!",
		"Warden Mirei's & Taro's Trial Arena towers along North Avenue—bring sharp coverage before heading east to Caldera Flats.",
		"Sparkcrag City's skyscrapers blaze gold in honor of your Trial victory!",
		"apex_trial_2_cleared",
		PackedStringArray(["Obsidian Syndicate HQ", "Storm-Glass Arena", "Amber Exchange Tower", "Sparkcrag Guildhall", "Trading Post", "Med-Bay"]))
	_add_sky_gliders(zone, "pterosaur", 3)


static func _populate_amberlink_hub(zone: OverworldZone2D) -> void:
	# Bustling Central Jurassic Metropolis: Arcade Goers, Skyrail Commuters, Scouts & Partner Dinos!
	_add_walker(zone, "AmberlinkCommuterW", "Skyrail Clerk Nia", "guild_clerk", Vector2(316.0, 288.0),
		PackedVector2Array([Vector2(258.0, 288.0), Vector2(372.0, 288.0)]), "crests", "Amberlink Hub",
		"Welcome to Amberlink Hub! Our skyline towers connect the Conduit Skyrail straight across the Jurassic Archipelago!", 26.0)
	_add_walker(zone, "AmberlinkArcadeFan", "Arcade Ace Rico", "arcade_host", Vector2(552.0, 212.0),
		PackedVector2Array([Vector2(524.0, 212.0), Vector2(618.0, 212.0)]), "follower", "Amberlink Hub",
		"I just cleared Stage 4 inside The Amber Arcade Tower! Have you tried Amber Flip yet?", 28.0)
	_add_walker(zone, "AmberlinkScientist", "Grid Analyst Soren", "lab_assistant_m", Vector2(448.0, 296.0),
		PackedVector2Array([Vector2(420.0, 296.0), Vector2(522.0, 296.0)]), "both", "Amberlink Hub",
		"Every tower in Amberlink draws clean resonance power from the central skybridge conduits!", 22.0)
	_add_walker(zone, "AmberlinkRanger", "Metro Ranger Kora", "scout_female", Vector2(416.0, 384.0),
		PackedVector2Array([Vector2(416.0, 342.0), Vector2(416.0, 462.0)]), "crests", "Amberlink Hub",
		"Keep your team healed at the Med-Bay before challenging Warden Garrick or boarding an Expedition!", 25.0)
	_add_persona_walker(zone, "AmberlinkSplicer", "Tech Intern Mylo", "splicer_geek", Vector2(288.0, 356.0),
		PackedVector2Array([Vector2(262.0, 356.0), Vector2(328.0, 356.0)]), "splicer_researcher", "Amberlink Hub", 20.0)
	_add_persona_walker(zone, "AmberlinkElder", "Elder Torin", "campfire_lorekeeper", Vector2(582.0, 358.0),
		PackedVector2Array([Vector2(564.0, 358.0), Vector2(614.0, 358.0)]), "skeptical_elder", "Amberlink Hub", 16.0)
	_add_dino(zone, "AmberlinkPlazaCycylo", "cycylo", "Metro Cycylo", Vector2(356.0, 326.0), "sniff",
		PackedVector2Array([Vector2(332.0, 326.0), Vector2(394.0, 326.0)]), 22.0, false,
		PackedStringArray(["A cheerful Cycylo curls playfully beside Amberlink's gleaming stone plaza!"]))
	_add_dino(zone, "AmberlinkPlazaPteravolt", "pteravolt", "Skybridge Pteravolt", Vector2(512.0, 258.0), "sniff",
		PackedVector2Array([Vector2(492.0, 258.0), Vector2(548.0, 258.0)]), 24.0, false,
		PackedStringArray(["A perched Pteravolt chirps up at the high-rise towers lining Amberlink Concourse!"]))
	_add_notice_board(zone, Vector2(360.0, 248.0), "Amberlink Hub", "Central Jurassic Metropolis • Skybridge Concourse",
		"Step inside The Amber Arcade Tower for 6 classic mini-games, or board the East Conduit Skyrail!",
		"Warden Garrick's Trial 3 Arena rises northwest of the concourse—unlock the Thermal Skimmer!",
		"Amberlink Hub salutes your Trial 3 victory!",
		"apex_trial_3_cleared",
		PackedStringArray(["The Amber Arcade Tower", "Trial 3 Arena", "Conduit Skyrail Ferry", "Deep-Core Expeditions", "Med-Bay & Tech Mart"]))
	_add_sky_gliders(zone, "pterosaur", 3)


static func _populate_ashcradle(zone: OverworldZone2D) -> void:
	_add_walker(zone, "AshcradleSmithHelper", "Forge Hand Kael", "flint", Vector2(520.0, 294.0),
		PackedVector2Array([Vector2(496.0, 294.0), Vector2(564.0, 294.0), Vector2(564.0, 332.0)]), "crests", "Ashcradle",
		"The Ember Smith teaches fiery signature moves right across the eastern square!", 23.0)
	_add_walker(zone, "AshcradleSpringVisitor", "Hiker Nela", "scout_female", Vector2(268.0, 296.0),
		PackedVector2Array([Vector2(246.0, 296.0), Vector2(304.0, 296.0), Vector2(304.0, 344.0)]), "follower", "Ashcradle",
		"Soaking near Ashcradle's mineral springs warms cold feet right after climbing from Sparkcrag!", 21.0)
	_add_dino(zone, "AshcradleStrollKindlony", "kindlony", "Hearth Kindlony", Vector2(442.0, 358.0), "sniff",
		PackedVector2Array([Vector2(422.0, 358.0), Vector2(486.0, 358.0)]), 20.0)

	# Chimney smoke & hot-spring steam plumes
	_add_prop(zone, "AshcradleForgeSmoke", "chimney_smoke", Vector2(624.0, 174.0), 1.2)
	_add_prop(zone, "AshcradleCottageSmokeW", "chimney_smoke", Vector2(212.0, 362.0), 1.0)
	_add_prop(zone, "AshcradleCottageSmokeE", "chimney_smoke", Vector2(604.0, 362.0), 1.0)
	_add_prop(zone, "AshcradleSpringSteamA", "hot_spring_steam", Vector2(138.0, 268.0), 1.15)
	_add_prop(zone, "AshcradleSpringSteamB", "hot_spring_steam", Vector2(236.0, 266.0), 1.0)
	_add_prop(zone, "AshcradleForgeBarrels", "apricorn_ore_barrels", Vector2(556.0, 258.0))

	_add_notice_board(zone, Vector2(476.0, 264.0), "Ashcradle", "Inner West Volcanic Foothills • Trial III",
		"Visit the Ember Smith Move Tutor to upgrade your party's elemental coverage!",
		"Warden Garrick's Caldera Arena erupts with magma vents—watch telegraph rings and dodge!",
		"Ashcradle cheers your Caldera Arena triumph! The northern marsh trail to Bogstilt is open!",
		"apex_trial_3_cleared",
		PackedStringArray(["Caldera Arena", "Hot-Spring Med-Bay", "Ember Smith Tutor", "Foothill Cottages"]))
	_add_sky_gliders(zone, "pterosaur", 2)


static func _populate_bogstilt(zone: OverworldZone2D) -> void:
	_add_walker(zone, "BogstiltHerbalist", "Herbalist Fenn", "villager_botanist", Vector2(564.0, 268.0),
		PackedVector2Array([Vector2(536.0, 268.0), Vector2(598.0, 268.0), Vector2(598.0, 304.0)]), "crests", "Bogstilt",
		"Freshly dried marsh herbs keep poison at bay in the Jurassic bayou!", 22.0)
	_add_walker(zone, "BogstiltBoardwalkStroller", "Angler Joss", "reef_diver", Vector2(284.0, 314.0),
		PackedVector2Array([Vector2(268.0, 314.0), Vector2(342.0, 314.0), Vector2(342.0, 356.0)]), "follower", "Bogstilt",
		"Watch the fireflies dance over the cypress pilings as dusk rolls into Bogstilt.", 22.0)
	_add_dino(zone, "BogstiltMarshSapshell", "sapshell", "Bayou Sapshell", Vector2(376.0, 352.0), "sniff",
		PackedVector2Array([Vector2(356.0, 352.0), Vector2(416.0, 352.0)]), 16.0)

	# Drying herb racks, marsh fireflies, swaying ferns & campfire dock embers
	_add_prop(zone, "BogstiltHerbRackA", "drying_herb_rack", Vector2(582.0, 248.0))
	_add_prop(zone, "BogstiltHerbRackB", "drying_herb_rack", Vector2(706.0, 250.0))
	_add_prop(zone, "BogstiltFirefliesW", "marsh_fireflies", Vector2(128.0, 296.0))
	_add_prop(zone, "BogstiltFirefliesE", "marsh_fireflies", Vector2(552.0, 344.0))
	_add_prop(zone, "BogstiltDockFire", "campfire_embers", Vector2(536.0, 332.0))
	_add_prop(zone, "BogstiltFernA", "swaying_fern", Vector2(276.0, 248.0))
	_add_prop(zone, "BogstiltFernB", "swaying_fern", Vector2(520.0, 212.0))

	_add_notice_board(zone, Vector2(476.0, 262.0), "Bogstilt", "Jurassic Stilt-Marsh Village • Trial IV",
		"Stock Antidotes or herbal brews before stepping into Warden Soren's Mire Arena!",
		"Rumor: A cozy Campfire Rest Cabin waits east along Route 6 before Frosthearth's climb.",
		"Bogstilt salutes your Mire Arena victory! Tide-Strider currents await!",
		"apex_trial_4_cleared",
		PackedStringArray(["Mire Arena", "Stilt-House Village", "Herbalist Hut", "Kindle Campfire Dock", "Med-Bay"]))
	_add_sky_gliders(zone, "seabird", 2)


static func _populate_tideglass_cove(zone: OverworldZone2D) -> void:
	# Signature moment: Roaming trainers, market browsers & strolling plaza dinos!
	_add_walker(zone, "TideglassPlazaTrainer", "Ace Trainer Selene", "rowan", Vector2(382.0, 266.0),
		PackedVector2Array([Vector2(368.0, 266.0), Vector2(496.0, 266.0), Vector2(496.0, 294.0), Vector2(368.0, 294.0)]),
		"crests", "Tideglass Cove",
		"Just finished a 2v2 drill at the Battle Dojo—Tideglass Cove attracts the sharpest trainers in the ring!", 26.0)
	_add_walker(zone, "TideglassMarketBrowser", "Voyager Theo", "scout_male", Vector2(304.0, 336.0),
		PackedVector2Array([Vector2(276.0, 336.0), Vector2(368.0, 336.0), Vector2(368.0, 360.0), Vector2(276.0, 360.0)]),
		"follower", "Tideglass Cove",
		"Harbor Mart just unloaded fresh Dive Balls and Maritime Relics straight off the morning ferry!", 24.0)
	_add_walker(zone, "TideglassMuseumGuest", "Scholar Wren", "aurora", Vector2(572.0, 286.0),
		PackedVector2Array([Vector2(548.0, 286.0), Vector2(624.0, 286.0)]), "both", "Tideglass Cove",
		"Every revived marine fossil looks stunning inside Tideglass Cove's Maritime Museum!", 21.0)

	# Infinite Fusion-style Splicer banter trio in Tideglass Cove (including boardwalk strollers!)
	_add_persona_walker(zone, "TideglassSplicerScholar", "Dr. Coralie", "splicer_geek", Vector2(442.0, 296.0),
		PackedVector2Array([Vector2(426.0, 296.0), Vector2(478.0, 296.0)]), "splicer_researcher", "Tideglass Cove", 19.0)
	_add_persona_walker(zone, "TideglassDockKid", "Tide Kid Toby", "youngster", Vector2(676.0, 276.0),
		PackedVector2Array([Vector2(676.0, 256.0), Vector2(676.0, 316.0)]), "curious_kid", "Tideglass Cove", 25.0)
	_add_persona_walker(zone, "TideglassOldCaptain", "Captain Pike", "campfire_lorekeeper", Vector2(676.0, 364.0),
		PackedVector2Array([Vector2(676.0, 352.0), Vector2(676.0, 398.0)]), "skeptical_elder", "Tideglass Cove", 16.0)
	# Harbor Sailor stationed on the Northern Boarding Pier right beside the Ferry Gangplank (non-blocking to pier lane!)
	_add_walker(zone, "TideglassPierSailor", "Sailor Mateo", "reef_diver", Vector2(724.0, 222.0),
		PackedVector2Array([Vector2(724.0, 222.0)]), "crests", "Tideglass Cove",
		"[mood=happy]All aboard the Basalt Haven Express! Gangplank's secured and the bay's calm as tideglass today!", 0.0)

	_add_dino(zone, "TideglassStrollFinnyx", "finnyx", "Plaza Finnyx", Vector2(478.0, 344.0), "sniff",
		PackedVector2Array([Vector2(468.0, 344.0), Vector2(534.0, 344.0), Vector2(534.0, 324.0)]), 22.0, false,
		PackedStringArray(["A cheerful Finnyx hops across the warm coastal flagstones!", "It lets out a melodic chirp whenever the harbor ferry bell rings."]))
	_add_dino(zone, "TideglassStrollTidalyx", "tidalyx", "Harbor Tidalyx", Vector2(316.0, 212.0), "sniff",
		PackedVector2Array([Vector2(298.0, 212.0), Vector2(364.0, 212.0)]), 19.0, false,
		PackedStringArray(["A sleek Tidalyx patrols beside the Battle Dojo, flexing its ribbon fins in the sea breeze!"]))

	# Animated shoreline foam, bobbing harbor buoys & 3 moored wooden sailboats + harbor market crates
	_add_prop(zone, "TideglassFoamA", "shore_foam", Vector2(710.0, 128.0))
	_add_prop(zone, "TideglassFoamB", "shore_foam", Vector2(710.0, 224.0))
	_add_prop(zone, "TideglassFoamC", "shore_foam", Vector2(710.0, 336.0))
	_add_prop(zone, "TideglassFoamD", "shore_foam", Vector2(710.0, 488.0))
	_add_prop(zone, "TideglassBuoyN", "harbor_buoy", Vector2(752.0, 168.0))
	_add_prop(zone, "TideglassBuoyM", "harbor_buoy", Vector2(768.0, 242.0))
	_add_prop(zone, "TideglassBuoyS", "harbor_buoy", Vector2(762.0, 356.0))
	_add_prop(zone, "TideglassBoatN", "harbor_boat", Vector2(760.0, 174.0))
	_add_prop(zone, "TideglassBoatC", "harbor_boat", Vector2(752.0, 294.0))
	_add_prop(zone, "TideglassBoatS", "harbor_boat", Vector2(746.0, 386.0))
	_add_prop(zone, "TideglassMartCrates", "market_crates", Vector2(332.0, 424.0))
	_add_prop(zone, "TideglassDockCrates", "market_crates", Vector2(664.0, 418.0))

	_add_notice_board(zone, Vector2(506.0, 298.0), "Tideglass Cove", "Northeast Reef Harbor City • Trial V",
		"Ride the eastern Ferry Dock anytime for instant express sailing back to Basalt Haven!",
		"Warden Yara's Reef Arena rewards sharp timing—Electric and Grass partners shine against her marine aces.",
		"Harbor Bulletin: Tideglass Cove celebrates your Reef Arena victory!",
		"apex_trial_5_cleared",
		PackedStringArray(["Reef Arena", "Battle Dojo", "Maritime Museum", "Harbor Mart", "Med-Bay", "Ferry Dock"]))
	_add_sky_gliders(zone, "seabird", 2)
	_add_legendary_shrine_portal(zone, "ShrinePortalKyogre", "shrine_tideglass_kyogre", "TIDEGLASS ABYSSAL SEA-CAVE",
		"res://overworld/sanctuaries/shrine_tideglass_kyogre.tscn", Vector2(344.0, 152.0), "abyssal_tide_orb", Color("#26C8F0"), Color("#42F5C8"))


static func _populate_frosthearth(zone: OverworldZone2D) -> void:
	_add_walker(zone, "FrosthearthMountaineerA", "Climber Astrid", "scout_female", Vector2(362.0, 272.0),
		PackedVector2Array([Vector2(342.0, 272.0), Vector2(486.0, 272.0)]), "crests", "Frosthearth",
		"Thermal vents beneath our Longhouses keep Frosthearth cozy even in biting ridge winds!", 23.0)
	_add_walker(zone, "FrosthearthCouncilAide", "Envoy Soren", "lab_assistant_m", Vector2(548.0, 296.0),
		PackedVector2Array([Vector2(526.0, 296.0), Vector2(586.0, 296.0), Vector2(586.0, 338.0)]), "follower", "Frosthearth",
		"Earn the Glacier Crest and our Circuit Council Outpost issues Obsidian Cliff Claws for the High Caldera!", 22.0)
	# Reflective Lore Keeper — Myth of the Triassic & Jurassic Eras
	_add_lore_keeper(zone, "FrosthearthEraChronicler", "Chronicler Halka", "villager_elder_f", Vector2(436.0, 298.0),
		"myth_triassic_jurassic", "Frosthearth")
	_add_dino(zone, "FrosthearthStrollCryodon", "cryodon", "Ridge Cryodon", Vector2(316.0, 344.0), "sniff",
		PackedVector2Array([Vector2(298.0, 344.0), Vector2(362.0, 344.0)]), 18.0)

	# Chimney smoke on all 3 Thermal Longhouses + hot-spring steam over both NW/NE mineral pools
	_add_prop(zone, "FrosthearthSmokeW", "chimney_smoke", Vector2(194.0, 366.0), 1.1)
	_add_prop(zone, "FrosthearthSmokeC", "chimney_smoke", Vector2(426.0, 370.0), 1.1)
	_add_prop(zone, "FrosthearthSmokeE", "chimney_smoke", Vector2(658.0, 366.0), 1.1)
	_add_prop(zone, "FrosthearthSteamNW", "hot_spring_steam", Vector2(112.0, 96.0), 1.2)
	_add_prop(zone, "FrosthearthSteamNE", "hot_spring_steam", Vector2(720.0, 96.0), 1.2)

	_add_notice_board(zone, Vector2(492.0, 260.0), "Frosthearth", "Far North Glacial Ridge • Trial VI",
		"Stop at the Canopy Rest Cabin south of town to heal before trekking to Cycad Spire!",
		"Warden Cael's Glacier Arena chills the floor—Fire and Fighting moves shatter his frost armor.",
		"Frosthearth heralds your Glacier Arena victory and grants full Cliff Claw clearance!",
		"apex_trial_6_cleared",
		PackedStringArray(["Glacier Arena", "Thermal Longhouses", "Circuit Council Outpost", "Med-Bay"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_legendary_shrine_portal(zone, "ShrinePortalKyurem", "shrine_frosthearth_kyurem", "FROSTHEARTH PERMAFROST CHASM",
		"res://overworld/sanctuaries/shrine_frosthearth_kyurem.tscn", Vector2(256.0, 206.0), "cryo_shard", Color("#5CE6FF"), Color("#C8F8FF"))


static func _populate_cycad_spire(zone: OverworldZone2D) -> void:
	_add_walker(zone, "CycadSplicerTech", "Biologist Liora", "lab_assistant_f", Vector2(342.0, 272.0),
		PackedVector2Array([Vector2(314.0, 272.0), Vector2(404.0, 272.0), Vector2(404.0, 304.0)]), "crests", "Cycad Spire",
		"Compare both A/B and B/A fusion silhouettes inside the Fuse Crucible Lab before splicing!", 23.0)
	_add_walker(zone, "CycadTreehouseLocal", "Canopy Guide Nori", "villager_botanist", Vector2(486.0, 344.0),
		PackedVector2Array([Vector2(464.0, 344.0), Vector2(564.0, 344.0)]), "follower", "Cycad Spire",
		"Golden pollen drifts down from the giant cycads all afternoon—our partners love chasing it!", 22.0)

	# Infinite Fusion-style Fuse Crucible banter trio in Cycad Spire
	_add_persona_walker(zone, "CycadSplicerLead", "Chief Splicer Vane", "splicer_geek", Vector2(396.0, 288.0),
		PackedVector2Array([Vector2(382.0, 288.0), Vector2(424.0, 288.0)]), "splicer_researcher", "Cycad Spire", 19.0)
	_add_persona_walker(zone, "CycadCanopyKid", "Spore Kid Jun", "youngster", Vector2(432.0, 344.0),
		PackedVector2Array([Vector2(416.0, 344.0), Vector2(452.0, 344.0)]), "curious_kid", "Cycad Spire", 25.0)
	_add_persona_walker(zone, "CycadSkepticalElder", "Elder Oakhart", "campfire_lorekeeper", Vector2(316.0, 344.0),
		PackedVector2Array([Vector2(298.0, 344.0), Vector2(338.0, 344.0)]), "skeptical_elder", "Cycad Spire", 16.0)
	_add_dino(zone, "CycadPlazaMicrorapt", "microrapt", "Canopy Microrapt", Vector2(544.0, 286.0), "sniff",
		PackedVector2Array([Vector2(520.0, 286.0), Vector2(592.0, 286.0)]), 24.0)

	# Swaying prehistoric ferns, drifting golden-emerald canopy spores & herb drying rack
	_add_prop(zone, "CycadSporesA", "canopy_spores", Vector2(336.0, 232.0))
	_add_prop(zone, "CycadSporesB", "canopy_spores", Vector2(532.0, 338.0))
	_add_prop(zone, "CycadSporesC", "canopy_spores", Vector2(268.0, 368.0))
	_add_prop(zone, "CycadSwayFernA", "swaying_fern", Vector2(288.0, 212.0))
	_add_prop(zone, "CycadSwayFernB", "swaying_fern", Vector2(572.0, 212.0))
	_add_prop(zone, "CycadSwayFernC", "swaying_fern", Vector2(316.0, 412.0))
	_add_prop(zone, "CycadHerbRack", "drying_herb_rack", Vector2(616.0, 434.0))

	_add_notice_board(zone, Vector2(376.0, 314.0), "Cycad Spire", "East Canopy Jungle Sanctuary • Trial VII",
		"Pick up DNA Reversers at the Rare Relic Trader to flip any fused creature's Head & Body!",
		"Warden Orin's Canopy Arena heals whoever holds center ring—bring Fire, Ice, or Flying pressure.",
		"Cycad Spire's elders celebrate your Canopy Arena triumph! Drakeperch awaits to the south!",
		"apex_trial_7_cleared",
		PackedStringArray(["Canopy Arena", "Fuse Crucible Lab", "Rare Relic Trader", "Treehouse Residences"]))
	_add_sky_gliders(zone, "pterosaur", 2)


static func _populate_drakeperch(zone: OverworldZone2D) -> void:
	# Signature moment: Roaming Ace Trainers & strolling plaza dinos!
	_add_walker(zone, "DrakeperchAceA", "Veteran Duelist Vance", "rowan", Vector2(376.0, 272.0),
		PackedVector2Array([Vector2(364.0, 272.0), Vector2(492.0, 272.0), Vector2(492.0, 304.0)]), "crests", "Drakeperch",
		"Only challengers with nerves of steel cross the southeast cliffs to face Warden Draka!", 26.0)
	_add_walker(zone, "DrakeperchMarketAce", "Elite Scout Rhea", "odessa", Vector2(484.0, 344.0),
		PackedVector2Array([Vector2(456.0, 344.0), Vector2(572.0, 344.0)]), "follower", "Drakeperch",
		"Stock Full Restores and Ultra Balls at the Elite Mart before tackling Trial VIII!", 25.0)
	# Reflective Lore Keeper — Myth of the Cretaceous Apex & K-Pg Comet
	_add_lore_keeper(zone, "DrakeperchCretaceousSage", "Cliff Sage Toren", "campfire_lorekeeper", Vector2(422.0, 312.0),
		"myth_cretaceous_comet", "Drakeperch")
	_add_dino(zone, "DrakeperchPlazaVelorix", "velorix", "Citadel Velorix", Vector2(304.0, 344.0), "sniff",
		PackedVector2Array([Vector2(284.0, 344.0), Vector2(354.0, 344.0)]), 24.0)
	_add_dino(zone, "DrakeperchPlazaSpinosurge", "spinosurge", "Cliff Spinosurge", Vector2(564.0, 294.0), "sniff",
		PackedVector2Array([Vector2(546.0, 294.0), Vector2(604.0, 294.0)]), 19.0)

	_add_prop(zone, "DrakeperchMarketCrates", "market_crates", Vector2(616.0, 250.0))
	_add_prop(zone, "DrakeperchStormCrystalW", "storm_glass_glint", Vector2(318.0, 214.0))
	_add_prop(zone, "DrakeperchStormCrystalE", "storm_glass_glint", Vector2(546.0, 214.0))
	_add_prop(zone, "DrakeperchLodgeSmoke", "chimney_smoke", Vector2(198.0, 368.0))

	_add_notice_board(zone, Vector2(368.0, 260.0), "Drakeperch", "Southeast Citadel Cliffs • Trial VIII",
		"Spar inside the Veteran Trainer Lodge to sharpen your team to Lv. 65+!",
		"Warden Draka commands Apex Dragon/Steel titans—Ice, Fighting, and Ground hits break her formation.",
		"All Eight Apex Crests earned! The western skybridge to Rimwatch Camp stands wide open!",
		"apex_trial_8_cleared",
		PackedStringArray(["Apex Arena", "Veteran Trainer Lodge", "Elite Mart", "Citadel Med-Bay"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_legendary_shrine_portal(zone, "ShrinePortalRayquaza", "shrine_drakeperch_rayquaza", "DRAKEPERCH SKY-SPINE PILLAR",
		"res://overworld/sanctuaries/shrine_drakeperch_rayquaza.tscn", Vector2(262.0, 212.0), "storm_glass_prism", Color("#4CE89A"), Color("#F4B840"))


static func _populate_rimwatch_camp(zone: OverworldZone2D) -> void:
	_add_walker(zone, "RimwatchChallengerA", "Tower Challenger Cole", "flint", Vector2(352.0, 266.0),
		PackedVector2Array([Vector2(332.0, 266.0), Vector2(486.0, 266.0)]), "crests", "Rimwatch Camp",
		"My streak in Battle Tower Sudden Death hit 14 floors—time to tweak my Held Relics!", 25.0)
	_add_walker(zone, "RimwatchTournamentFan", "Tactician Maya", "marla", Vector2(276.0, 336.0),
		PackedVector2Array([Vector2(262.0, 336.0), Vector2(354.0, 336.0), Vector2(354.0, 364.0)]), "follower", "Rimwatch Camp",
		"Have you entered the Catch & Evolve Tournament Tent yet? Three quick rounds and awesome ribbons!", 24.0)
	# Reflective Lore Keepers — Legends of The Worldhearth & The Accord gathered near the campfire
	_add_lore_keeper(zone, "RimwatchWorldhearthOracle", "Keeper Selva", "lys", Vector2(378.0, 354.0),
		"myth_worldhearth", "Rimwatch Camp")
	_add_lore_keeper(zone, "RimwatchAccordHistorian", "Archivist Dren", "campfire_lorekeeper", Vector2(458.0, 344.0),
		"myth_the_accord", "Rimwatch Camp")
	_add_dino(zone, "RimwatchStrollVelorix", "velorix", "Camp Velorix", Vector2(496.0, 344.0), "sniff",
		PackedVector2Array([Vector2(476.0, 344.0), Vector2(548.0, 344.0)]), 23.0)

	# Flickering embers at Camp Cabin + expedition supply crates (central hearth is built by RimwatchPlazaCampfire!)
	_add_prop(zone, "RimwatchCabinEmbers", "campfire_embers", Vector2(564.0, 438.0), 0.9)
	_add_prop(zone, "RimwatchSupplyCrates", "market_crates", Vector2(268.0, 432.0))
	_add_prop(zone, "RimwatchCabinSmoke", "chimney_smoke", Vector2(644.0, 372.0))

	_add_notice_board(zone, Vector2(342.0, 342.0), "Rimwatch Camp", "Caldera Rim Endgame Hub",
		"Cook Apex Stew at the campfire before challenging the Battle Tower or Geyserwind Hall!",
		"The northern gate ascends directly to Geyserwind Hall & The Worldhearth Championship!",
		"Prime Sovereign honored! Battle Tower Master tiers and Fusion Archipelago ferries are open!",
		"is_prime_sovereign",
		PackedStringArray(["Battle Tower", "Tournament Tent", "Expedition Med-Bay", "Supply Tent", "Campfire"]))
	_add_sky_gliders(zone, "pterosaur", 2)


static func _populate_geyserwind_hall(zone: OverworldZone2D) -> void:
	_add_walker(zone, "WorldhearthAttendantA", "Sanctum Keeper Orla", "lys", Vector2(288.0, 332.0),
		PackedVector2Array([Vector2(264.0, 332.0), Vector2(332.0, 332.0)]), "crests", "Geyserwind Hall",
		"Rest at the eastern Summit Healing Shrine before entering the Apex League Chamber.", 20.0)
	_add_walker(zone, "WorldhearthAttendantB", "Accord Chronicler Bram", "relic_appraiser", Vector2(468.0, 332.0),
		PackedVector2Array([Vector2(452.0, 332.0), Vector2(524.0, 332.0)]), "follower", "Geyserwind Hall",
		"The Accord Sanctum preserves the balance of Ignition, Conduit, and Extinction.", 20.0)
	_add_dino(zone, "WorldhearthGildodon", "gildodon", "Shrine Gildodon", Vector2(524.0, 294.0), "nap",
		PackedVector2Array([Vector2(524.0, 294.0)]), 14.0)

	_add_prop(zone, "WorldhearthSteamW", "hot_spring_steam", Vector2(246.0, 248.0), 1.15)
	_add_prop(zone, "WorldhearthSteamE", "hot_spring_steam", Vector2(524.0, 248.0), 1.15)
	_add_prop(zone, "WorldhearthCrystalW", "storm_glass_glint", Vector2(316.0, 212.0), 1.1)
	_add_prop(zone, "WorldhearthCrystalE", "storm_glass_glint", Vector2(452.0, 212.0), 1.1)

	_add_notice_board(zone, Vector2(384.0, 268.0), "Geyserwind Hall", "The Worldhearth Summit • Apex League",
		"Ensure every party partner carries a Held Relic and full PP before crossing the Hall doors!",
		"The Circuit Council Champions await inside Geyserwind Hall for the ultimate Kindle Isles test.",
		"Hall of Epochs plaque engraved with the Prime Sovereign's legendary victory!",
		"is_prime_sovereign",
		PackedStringArray(["Apex League Chamber", "The Accord Sanctum", "Summit Healing Shrine"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_legendary_shrine_portal(zone, "ShrinePortalGroudon", "shrine_worldhearth_groudon", "WORLDHEARTH MAGMA VAULT",
		"res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn", Vector2(276.0, 218.0), "molten_core", Color("#FF6A28"), Color("#FFD25A"))


static func _populate_rest_house(zone: OverworldZone2D, title: String, motto: String, dino_sp: String, ambient_prop: String) -> void:
	_add_walker(zone, "RestHouseTraveler", "Trail Hiker Ivo", "ranger", Vector2(246.0, 254.0),
		PackedVector2Array([Vector2(226.0, 254.0), Vector2(286.0, 254.0)]), "follower", title,
		"Nothing feels better mid-route than warm amber broth and a crackling campfire!", 20.0)
	_add_dino(zone, "RestHouseBuddyDino", dino_sp, dino_sp.capitalize(), Vector2(376.0, 256.0), "sniff",
		PackedVector2Array([Vector2(364.0, 256.0), Vector2(408.0, 256.0)]), 18.0)
	_add_prop(zone, "RestHouseEmbers", "campfire_embers", Vector2(248.0, 218.0))
	_add_prop(zone, "RestHouseSmoke", "chimney_smoke", Vector2(342.0, 114.0))
	_add_prop(zone, "RestHouseMotes", ambient_prop, Vector2(320.0, 216.0))
	_add_prop(zone, "RestHouseFernA", "swaying_fern", Vector2(188.0, 266.0))
	_add_prop(zone, "RestHouseFernB", "swaying_fern", Vector2(452.0, 266.0))
	_add_notice_board(zone, Vector2(396.0, 218.0), title, motto,
		"Rest inside the Route Campfire Cabin to fully restore your party's HP & PP for free!",
		"Trail Bulletin: Watch for rare regional species in the high-elevation grass ahead.",
		"Trail Bulletin: Seasoned challengers pass through here on their way around the Volcanic Ring!",
		"",
		PackedStringArray(["Route Campfire Cabin", "Free Rest & Stew Hearth"]))


static func _mount_building_warm_halos(zone: OverworldZone2D) -> void:
	var idx: int = 0
	for ch in zone.ysort_entities.get_children():
		if ch is OverworldBuilding:
			var b := ch as OverworldBuilding
			var halo := AnimatedBiomeProp.new()
			halo.name = "WarmWindowHalo_%d" % idx
			halo.prop_kind = "warm_window_halo"
			halo.position = b.position + Vector2(0.0, -minf(26.0, b.facade_height * 0.45))
			halo.glow_radius_px = clampf(b.footprint_size.x * 0.34, 22.0, 38.0)
			halo.glow_strength = 0.22
			halo.glow_color = Color("#FFAE3A")
			halo.phase_offset = float(idx) * 1.15
			zone.ysort_entities.add_child(halo)
			idx += 1


static func _validate_living_actors(zone: OverworldZone2D) -> void:
	for ch in zone.ysort_entities.get_children():
		if ch is TownWalkerNPC:
			(ch as TownWalkerNPC).validate_patrol_waypoints(zone)
		elif ch is TownAmbientDino:
			(ch as TownAmbientDino).validate_patrol_waypoints(zone)


static func _add_walker(
	zone: OverworldZone2D,
	node_name: String,
	disp_name: String,
	role_hint: String,
	start_pos: Vector2,
	waypoints: PackedVector2Array,
	reactive_mode: String,
	town_label: String,
	intro_line: String,
	speed: float = 24.0,
	playful_run: bool = false
) -> TownWalkerNPC:
	var existing := zone.ysort_entities.get_node_or_null(node_name)
	if existing is TownWalkerNPC:
		return existing as TownWalkerNPC
	var w := TownWalkerNPC.new()
	w.name = node_name
	w.npc_id = node_name.to_snake_case()
	w.dialogue_id = ""
	w.npc_name = disp_name
	w.character_role_hint = role_hint
	w.archetype_id = CharacterArchetypeRegistry.resolve_archetype_id(role_hint, "", disp_name)
	w.prop_style = "npc"
	w.enable_ambient_bark = false
	w.position = start_pos
	w.patrol_waypoints = waypoints
	w.walk_speed_px = speed
	w.is_running_playfully = playful_run
	w.reactive_mode = reactive_mode
	w.reactive_town_label = town_label
	w.custom_intro_line = intro_line
	w.dialogue_by_act = { 1: [intro_line] }
	w.flag_override_dialogue = {}
	zone.ysort_entities.add_child(w)
	return w


static func _add_persona_walker(
	zone: OverworldZone2D,
	node_name: String,
	disp_name: String,
	role_hint: String,
	start_pos: Vector2,
	waypoints: PackedVector2Array,
	persona: String,
	town_label: String,
	speed: float = 20.0
) -> TownWalkerNPC:
	var w := _add_walker(zone, node_name, disp_name, role_hint, start_pos, waypoints, "follower", town_label, "", speed, false)
	w.reaction_persona = persona
	w.archetype_id = CharacterArchetypeRegistry.resolve_archetype_id(role_hint, persona, disp_name)
	return w


static func _add_lore_keeper(
	zone: OverworldZone2D,
	node_name: String,
	disp_name: String,
	role_hint: String,
	start_pos: Vector2,
	myth_id: String,
	town_label: String
) -> TownWalkerNPC:
	var w := _add_walker(zone, node_name, disp_name, role_hint, start_pos, PackedVector2Array([start_pos]), "crests", town_label, "", 16.0, false)
	w.reaction_persona = "lore_keeper"
	w.lore_myth_id = myth_id
	w.archetype_id = role_hint if not role_hint.strip_edges().is_empty() else "campfire_lorekeeper"
	return w


static func _add_dino(
	zone: OverworldZone2D,
	node_name: String,
	species_id: String,
	disp_name: String,
	start_pos: Vector2,
	behavior: String,
	waypoints: PackedVector2Array,
	speed: float = 20.0,
	dart_mode: bool = false,
	lines: PackedStringArray = PackedStringArray()
) -> TownAmbientDino:
	var existing := zone.ysort_entities.get_node_or_null(node_name)
	if existing is TownAmbientDino:
		return existing as TownAmbientDino
	var d := TownAmbientDino.new()
	d.name = node_name
	var safe_sp := AmbientTownCreature.resolve_non_duplicate_species(species_id, zone)
	d.species_id = safe_sp
	d.display_name = safe_sp.capitalize() if safe_sp != species_id.strip_edges().to_lower() else disp_name
	d.behavior = behavior
	d.position = start_pos
	d.patrol_waypoints = waypoints
	d.stroll_speed_px = speed
	d.play_dart_mode = dart_mode
	d.sprite_height_m = 0.84
	if not lines.is_empty():
		d.flavor_lines = lines
	zone.ysort_entities.add_child(d)
	return d


static func _add_prop(zone: OverworldZone2D, node_name: String, kind: String, pos: Vector2, scale_val: float = 1.0) -> AnimatedBiomeProp:
	var existing := zone.ysort_entities.get_node_or_null(node_name)
	if existing is AnimatedBiomeProp:
		return existing as AnimatedBiomeProp
	var p := AnimatedBiomeProp.new()
	p.name = node_name
	p.prop_kind = kind
	p.position = pos
	p.prop_scale = scale_val
	zone.ysort_entities.add_child(p)
	return p


static func _add_notice_board(
	zone: OverworldZone2D,
	pos: Vector2,
	town_name: String,
	motto: String,
	tip: String,
	rumor: String,
	cleared_note: String,
	trial_flag: String,
	facilities: PackedStringArray
) -> TownNoticeBoard:
	var existing := zone.ysort_entities.get_node_or_null("TownNoticeBoard")
	if existing is TownNoticeBoard:
		return existing as TownNoticeBoard
	var nb := TownNoticeBoard.new()
	nb.name = "TownNoticeBoard"
	nb.zone_id = zone.zone_id.strip_edges().to_lower()
	nb.board_id = "%s_notice_board" % nb.zone_id
	nb.position = pos
	nb.town_name = town_name
	nb.town_motto = motto
	nb.local_tip = tip
	nb.warden_rumor = rumor
	nb.warden_cleared_note = cleared_note
	nb.trial_cleared_flag = trial_flag
	nb.facility_entries = facilities
	zone.ysort_entities.add_child(nb)
	return nb


static func _add_legendary_shrine_portal(
	zone: OverworldZone2D,
	node_name: String,
	sanctuary_id: String,
	shrine_title: String,
	scene_path: String,
	pos: Vector2,
	req_key: String,
	accent: Color,
	secondary: Color
) -> LegendarySanctuaryShrine:
	var existing := zone.ysort_entities.get_node_or_null(node_name)
	if existing is LegendarySanctuaryShrine:
		return existing as LegendarySanctuaryShrine
	var sh := LegendarySanctuaryShrine.new()
	sh.name = node_name
	sh.position = pos
	sh.sanctuary_id = sanctuary_id
	sh.shrine_title = shrine_title
	sh.chamber_scene_path = scene_path
	sh.required_key_item = req_key
	sh.accent_color = accent
	sh.secondary_color = secondary
	zone.ysort_entities.add_child(sh)
	return sh


static func _add_sky_gliders(zone: OverworldZone2D, kind: String, count: int) -> SkyGliderAmbient:
	var existing := zone.get_node_or_null("SkyGliderAmbient")
	if existing is SkyGliderAmbient:
		return existing as SkyGliderAmbient
	var sg := SkyGliderAmbient.new()
	sg.name = "SkyGliderAmbient"
	sg.glider_kind = kind
	sg.glider_count = count
	var sz := zone.get_map_pixel_size()
	sg.flight_bounds = Rect2(Vector2.ZERO, sz)
	zone.add_child(sg)
	return sg
