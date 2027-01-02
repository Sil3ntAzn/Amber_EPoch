class_name LivingTownsPopulator
extends RefCounted

## Data-Driven "Living Towns" Ambient World-Building Populator (res://overworld/living_towns_populator.gd).
## Layers roaming B2W2/HGSS-style NPCs (with reactive Apex Crest & Follower Dino dialogue),
## roaming/napping ambient dinosaurs, gliding sky silhouettes, animated biome environmental props,
## environmental storytelling clutter, warm amber window/lantern glow halos, and interactive
## bronze Town Notice Boards onto all 14 Kindle Isles & Fusion Archipelago settlements and both Route Rest Houses.

const TOWN_BIOME_AMBIENT_MAP: Dictionary = {
	"fernhollow":           "amb_coastal_waves",
	"basalt_haven":         "amb_coastal_waves",
	"tideglass_cove":       "amb_coastal_waves",
	"splice_port":          "amb_coastal_waves",
	"ochrebasin":           "amb_forge_quarry",
	"ashcradle":            "amb_forge_quarry",
	"rimwatch_camp":        "amb_forge_quarry",
	"sparkcrag":            "amb_mountain_wind",
	"sparkcrag_city":       "amb_mountain_wind",
	"amberlink_hub":        "amb_mountain_wind",
	"frosthearth":          "amb_mountain_wind",
	"drakeperch":           "amb_mountain_wind",
	"drakeperch_summit":    "amb_summit_wind",
	"kpg_central_spire":    "amb_summit_wind",
	"epoch_citadel":        "amb_summit_wind",
	"geyserwind_hall":      "amb_mountain_wind",
	"stormcrest_highlands": "amb_mountain_wind",
	"storm_glass_lattice":  "amb_mountain_wind",
	"caldera_flats":        "amb_magma_cavern",
	"bogstilt":             "amb_marsh_crickets",
	"cycad_spire":          "amb_marsh_crickets",
	"route_1":              "amb_marsh_crickets",
	"route_rest_mirewatch": "amb_marsh_crickets",
	"route_rest_canopy":    "amb_marsh_crickets",
	"prism_shoreline":      "amb_coastal_waves",
	"helix_atoll":          "amb_marsh_crickets",
	"caldera_arch":         "amb_forge_quarry",
	"glacier_vault":        "amb_mountain_wind",
	"umbra_crypt":          "amb_ancient_ruin",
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
		"drakeperch_summit", "kpg_central_spire":
			_add_superboss_npc(zone, "SuperbossLanceNPC", "lance", Vector2(416.0, 196.0))
		"epoch_citadel":
			_add_legendary_shrine_portal(zone, "ShrineOrigAccordia", "shrine_orig_accordia", "CALDERA ACCORD SANCTUM (ACCORDIA)",
				"res://overworld/sanctuaries/shrine_orig_accordia.tscn", Vector2(548.0, 196.0), "", Color("#FFE066"), Color("#FF84D8"), "act3_caldera_cleared")
		"stormcrest_highlands", "storm_glass_lattice":
			_add_legendary_shrine_portal(zone, "PortalSparkcragSanctum", "sparkcrag_sanctum", "GALVONA SANCTUM (VOLCARONA)",
				"res://scenes/landmarks/SparkcragSanctum.tscn", Vector2(528.0, 368.0), "", Color("#FF8E3C"), Color("#FFE082"))
			_add_regi_braille_vault(zone, "RegiVaultRegigale", "regigale", Vector2(56.0, 56.0))
		"caldera_flats":
			_add_legendary_shrine_portal(zone, "PortalObsidianOssuary", "obsidian_ossuary", "BONE CATHEDRAL (SPIRITOMB)",
				"res://scenes/pois/ObsidianOssuary.tscn", Vector2(528.0, 412.0), "", Color("#A866FF"), Color("#5CE8C8"))
			_add_legendary_shrine_portal(zone, "ShrineOrigPyrotitan", "shrine_orig_pyrotitan", "CALDERA MANTLE CRUCIBLE (PYROTITAN)",
				"res://overworld/sanctuaries/shrine_orig_pyrotitan.tscn", Vector2(648.0, 224.0), "", Color("#FF6424"), Color("#FFD24D"))
			_add_regi_braille_vault(zone, "RegiVaultRegiwraith", "regiwraith", Vector2(520.0, 56.0))
		"rimwatch_camp":
			_populate_rimwatch_camp(zone)
		"geyserwind_hall":
			_populate_geyserwind_hall(zone)
		"splice_port":
			_populate_splice_port(zone)
		"route_1":
			_populate_route_1(zone)
		"route_rest_mirewatch":
			_populate_rest_house(zone, "Mirewatch Rest Cabin", "Midway Hearth Between Bogstilt & Whitecap Village", "finnyx", "marsh_fireflies")
		"route_rest_canopy":
			_populate_rest_house(zone, "Canopy Rest Cabin", "Highland Shelter Between Whitecap Village & Cycadia", "cycylo", "canopy_spores")
		"prism_shoreline":
			_populate_fusion_zone(zone, "Prism Coral Atoll", "scout_male", "Coral Splicer Kai", "villager_lass", "Tide Explorer Lin", "nautilore", "finnyx", "seabird", "marsh_fireflies")
		"helix_atoll":
			_populate_fusion_zone(zone, "Verdant Hollow", "villager_botanist", "Canopy Botanist Talia", "scout_male", "Hollow Scout Dax", "cycylo", "microrapt", "pterosaur", "canopy_spores")
		"caldera_arch":
			_populate_fusion_zone(zone, "Basalt Isles", "ruin_maniac", "Caldera Geologist Bram", "flint", "Forge Veteran Tor", "velorix", "ankylith", "pterosaur", "campfire_embers")
		"glacier_vault":
			_populate_fusion_zone(zone, "Abyssal Trench", "lab_assistant_m", "Trench Analyst Mylo", "scout_female", "Glacier Scout Freya", "cryodon", "nautilore", "seabird", "marsh_fireflies")
		"umbra_crypt":
			_populate_fusion_zone(zone, "Conduit Spire", "splicer_geek", "Spire Engineer Vane", "relic_appraiser", "Crypt Archivist Orla", "pteravolt", "trilobug", "pterosaur", "canopy_spores")
		"apex_distortion_spire":
			_add_legendary_shrine_portal(zone, "ShrinePortalDialga", "shrine_temporal_dialga", "EPOCH TEMPORAL COLONNADE",
				"res://overworld/sanctuaries/shrine_temporal_dialga.tscn", Vector2(328.0, 124.0), "apex_resonance_key", Color("#9E62FF"), Color("#F4A236"))
			_populate_fusion_zone(zone, "Fusion Apex Sanctum", "odessa", "Sanctum Champion Rhea", "campfire_lorekeeper", "Epoch Sage Toren", "gildodon", "spinosurge", "pterosaur", "canopy_spores")

	# Add subtle warm amber window/doorway glow halos to every building in this settlement
	_mount_building_warm_halos(zone)
	# Validate every newly spawned walker & dino so zero actors ever overlap roofs/walls
	_validate_living_actors(zone)


static func _populate_fernhollow(zone: OverworldZone2D) -> void:
	# Signature moment 1: Kid playfully chasing a darting Kindlony hatchling along the sunny South-Bank riverfront!
	_add_dino(zone, "FernhollowPlayfulHatchling", "kindlony", "Playful Hatchling", Vector2(376.0, 324.0), "sniff",
		PackedVector2Array([Vector2(348.0, 324.0), Vector2(408.0, 324.0), Vector2(408.0, 354.0), Vector2(348.0, 354.0)]),
		28.0, true, PackedStringArray(["The little Kindlony hatchling yips happily along the emerald riverfront!", "Tiny ember sparks trail behind its tail as it darts near the twin timber bridges."]))
	var kid := _add_walker(zone, "FernhollowPlayfulKid", "Milo", "youngster", Vector2(332.0, 326.0),
		PackedVector2Array([Vector2(332.0, 326.0), Vector2(388.0, 338.0)]), "follower", "Fernhollow",
		"[mood=happy]Hey, wait up! My hatchling loves racing across Fernhollow's timber river bridges!", 30.0, true)
	kid.chase_target_name = "FernhollowPlayfulHatchling"

	# Signature moment 2: Villager tending raised garden planters on South Bank + Trial Guide on North Bank promenade
	_add_prop(zone, "FernhollowGardenBedA", "garden_planter", Vector2(236.0, 376.0))
	_add_prop(zone, "FernhollowGardenBedB", "garden_planter", Vector2(272.0, 376.0))
	_add_walker(zone, "FernhollowGardener", "Villager Clara", "villager_botanist", Vector2(252.0, 396.0),
		PackedVector2Array([Vector2(234.0, 396.0), Vector2(278.0, 396.0)]), "crests", "Fernhollow",
		"[mood=happy]Fresh Triassic ferns and Oran Sap sprouts drink straight from Fernhollow's clear emerald river!", 20.0)
	_add_walker(zone, "FernhollowPlazaStroller", "Trial Guide Rowan", "trial_guide", Vector2(342.0, 176.0),
		PackedVector2Array([Vector2(280.0, 176.0), Vector2(452.0, 176.0)]), "both", "Fernhollow",
		"[mood=happy]Cross either timber footbridge to reach Prof. von Valencius's Field Station and Warden Winnie's North-Bank Hydro-Volt Arena!", 24.0)
	_add_walker(zone, "FernhollowBikeFan", "Cyclist Kori", "scout_male", Vector2(424.0, 412.0),
		PackedVector2Array([Vector2(392.0, 412.0), Vector2(464.0, 412.0)]), "follower", "Fernhollow",
		"[mood=happy]Master Cog's Basalt Wheelworks builds the fastest Paleo-Bikes in the Triassic Basin—just like Cerulean's legendary cycle shop!", 26.0)
	_add_walker(zone, "FernhollowDojoChallenger", "Karateka Taroji", "flint", Vector2(574.0, 326.0),
		PackedVector2Array([Vector2(552.0, 326.0), Vector2(616.0, 326.0)]), "crests", "Fernhollow",
		"I sparred three rounds at Fernhollow Battle Dojo before crossing the river—perfect warmup for Warden Winnie's Electric/Steel squad!", 22.0)

	# Animated biome props: campfire overlook flames, swaying ferns & canopy spores
	_add_prop(zone, "FernhollowOverlookFire", "campfire_embers", Vector2(616.0, 176.0), 1.05)
	for i in range(4):
		var pts: Array[Vector2] = [Vector2(182.0, 272.0), Vector2(268.0, 176.0), Vector2(544.0, 176.0), Vector2(476.0, 444.0)]
		_add_prop(zone, "FernhollowSwayFern_%d" % i, "swaying_fern", pts[i])
	_add_prop(zone, "FernhollowCanopySporesA", "canopy_spores", Vector2(376.0, 278.0))
	_add_prop(zone, "FernhollowCanopySporesB", "canopy_spores", Vector2(540.0, 294.0))

	_add_notice_board(zone, Vector2(448.0, 294.0), "Fernhollow", "Twin-Bank River Village & Hydro-Volt Hub",
		"Press [Shift] to sprint or [Ctrl] to sneak quietly near wild tall grass!",
		"Warden Winnie's Hydro-Volt Arena sits across the emerald river on the North Bank—Ground and Fire moves cut cleanly through her Electric/Steel circuit.",
		"Fernhollow celebrates your Trial II victory! Master Cog's Wheelworks salutes you!",
		"apex_trial_2_cleared",
		PackedStringArray(["von Valencius Field Station", "Med-Bay", "Battle Dojo", "Basalt Wheelworks", "Fernhollow Scout Lodge", "Twin River Bridges"]))
	_add_sky_gliders(zone, "seabird", 2)
	_add_legendary_shrine_portal(zone, "PortalAmberPreserve", "amber_preserve_sanctuary", "AMBER PRESERVE SANCTUARY",
		"res://scenes/pois/AmberPreserveSanctuary.tscn", Vector2(520.0, 240.0), "", Color("#48D87C"), Color("#FFD868"))
	_add_legendary_shrine_portal(zone, "PortalFernhollowClearing", "fernhollow_clearing", "FERNHOLLOW CLEARING",
		"res://scenes/pois/FernhollowClearing.tscn", Vector2(256.0, 156.0), "", Color("#52DC88"), Color("#D8F89C"))
	_add_regi_braille_vault(zone, "RegiVaultRegiflora", "regiflora", Vector2(248.0, 56.0))


static func _populate_basalt_haven(zone: OverworldZone2D) -> void:
	# Classic Starter Village life: napping village Tricerock, friendly neighbors & kids strolling cozy house lanes!
	_add_dino(zone, "BasaltVillageTricerock", "tricerock", "Village Basaltrike", Vector2(258.0, 366.0), "nap",
		PackedVector2Array([Vector2(258.0, 366.0)]), 14.0, false,
		PackedStringArray(["A sleepy Basaltrike sunbathes on the cozy village green beside Baker Bramble's House!", "Its warm basalt frill hums peacefully in the Basalt Haven morning breeze."]))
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

	# Peaceful coastal starter-village touches: gentle shore foam, channel marker buoys & cleanly moored skiff!
	_add_prop(zone, "BasaltCoveFoam", "shore_foam", Vector2(512.0, 82.0))
	_add_prop(zone, "BasaltCoveBuoy", "harbor_buoy", Vector2(520.0, 14.0))
	_add_prop(zone, "BasaltCoveBuoyEast", "harbor_buoy", Vector2(648.0, 14.0))
	_add_prop(zone, "BasaltCoveBoat", "harbor_boat", Vector2(616.0, 50.0))

	_add_notice_board(zone, Vector2(388.0, 248.0), "Basalt Haven", "Peaceful Starter Village • von Valencius Lab",
		"Visit Prof. von Valencius's Lab for your first partner! Mom heals your whole party at home—and Ochre Town north of Route 1 has the first Med-Bay, Berry Stall & Apricorn Smithy.",
		"Keep an eye out for Rival Rory on the village lanes before heading north onto Route 1!",
		"Basalt Haven cheers proudly for its hometown hero of the Kindle Isles circuit!",
		"apex_trial_1_cleared",
		PackedStringArray(["von Valencius Lab", "Player's House", "Rival Rory's House", "Village Cottages", "Fishing Pier"]))
	_add_sky_gliders(zone, "seabird", 2)
	_add_legendary_shrine_portal(zone, "PortalGildedAnomaly", "gilded_anomaly_outskirts", "GILDED TRAIL (GOLDEN GLIMMER)",
		"res://scenes/pois/GildedAnomalyOutskirts.tscn", Vector2(108.0, 296.0), "", Color("#FFD254"), Color("#FFF2B8"))
	_add_legendary_shrine_portal(zone, "PortalFuseCrucible", "basalt_haven_fuse_crucible", "THE FUSE CRUCIBLE (ACT I LAB)",
		"res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn", Vector2(468.0, 324.0), "", Color("#36E4FF"), Color("#FFD054"))
	_add_legendary_shrine_portal(zone, "PortalBasaltOutpost", "basalt_haven_outpost", "BASALT HAVEN OUTPOST",
		"res://scenes/pois/BasaltHavenOutpost.tscn", Vector2(108.0, 384.0), "", Color("#E6A844"), Color("#FFF0B8"))
	_add_legendary_shrine_portal(zone, "ShrineOrigBronzolith", "shrine_orig_bronzolith", "BASALT HAVEN CRUCIBLE (BRONZOLITH)",
		"res://overworld/sanctuaries/shrine_orig_bronzolith.tscn", Vector2(256.0, 224.0), "", Color("#C89048"), Color("#F4B438"))
	_add_regi_braille_vault(zone, "SealedChamberBrailleStele", "", Vector2(276.0, 56.0), "sealed_chamber_stele")
	if OperationSynapseManager.is_unlocked() and OperationSynapseManager.get_current_act() >= 1:
		_add_legendary_shrine_portal(zone, "PortalBasaltChasmChronoRift", "basalt_chasm_chrono_rift", "BASALT CHASM CHRONO-RIFT",
			"res://scenes/landmarks/BasaltChasmChronoRift.tscn", Vector2(108.0, 212.0), "synapse_dampener", Color("#B858FF"), Color("#5EE6FF"))


static func _populate_ochrebasin(zone: OverworldZone2D) -> void:
	# Signature moment: Guild diggers along the West Quarry Bazaar & SE Oasis Market (clear of central Oasis Pond tx=19..24, ty=22..25!)
	_add_prop(zone, "OchreFossilCratesA", "fossil_crates", Vector2(124.0, 412.0))
	_add_prop(zone, "OchreFossilCratesB", "fossil_crates", Vector2(228.0, 416.0))
	_add_prop(zone, "OchreAppraiserCrates", "fossil_crates", Vector2(520.0, 464.0))
	_add_walker(zone, "OchreGuildDiggerA", "Ruin Maniac Renn", "ruin_maniac", Vector2(204.0, 428.0),
		PackedVector2Array([Vector2(178.0, 428.0), Vector2(266.0, 428.0)]), "crests", "Ochre Town",
		"[mood=happy]Just hauled fresh Triassic shale crates back from the NW canyon ridge—check these fossil strata!", 22.0)
	_add_walker(zone, "OchreGuildDiggerB", "Appraiser Aide Mira", "paleo_tech_guy", Vector2(468.0, 326.0),
		PackedVector2Array([Vector2(448.0, 326.0), Vector2(528.0, 326.0)]), "follower", "Ochre Town",
		"[mood=happy]Nothing cools a hot canyon shift like the turquoise oasis right beside Botanist Tala's Berry Stall!", 22.0)
	_add_walker(zone, "OchreMuseumVisitor", "Fossil Fan Pip", "youngster", Vector2(252.0, 380.0),
		PackedVector2Array([Vector2(236.0, 380.0), Vector2(276.0, 380.0)]), "follower", "Ochre Town",
		"[mood=happy]Did you see the amber pedestals outside the Excavation Guildhouse? Inside they have real Triassic skull casts!", 24.0)
	_add_walker(zone, "OchreSmithyPatron", "Collector Bram", "relic_appraiser", Vector2(508.0, 286.0),
		PackedVector2Array([Vector2(492.0, 286.0), Vector2(544.0, 286.0)]), "crests", "Ochre Town",
		"I brought fresh Apricorns from Route 1 straight to Master Kurt's Smithy on the east ridge—Heavy Orbs work wonders on quarry dinos!", 20.0)
	_add_dino(zone, "OchreQuarryAnkylith", "ankylith", "Quarry Ankylith", Vector2(318.0, 308.0), "sniff",
		PackedVector2Array([Vector2(296.0, 308.0), Vector2(364.0, 308.0)]), 16.0, false,
		PackedStringArray(["A tough Ankylith thumps its armored tail on the warm sandstone plaza above the oasis!", "Guild crews rely on Ankylith to test rock-wall stability."]))
	_add_dino(zone, "OchreQuarryTricerock", "tricerock", "Quarry Basaltrike", Vector2(384.0, 184.0), "sniff",
		PackedVector2Array([Vector2(376.0, 184.0), Vector2(424.0, 184.0)]), 15.0, false,
		PackedStringArray(["A sturdy Basaltrike patrols the warm sandstone mesa between Basalt Stadium and Tech-Mart!"]))

	_add_prop(zone, "OchreSmithyBarrels", "apricorn_ore_barrels", Vector2(656.0, 238.0))
	_add_prop(zone, "OchreSmithySmoke", "chimney_smoke", Vector2(628.0, 168.0))

	_add_notice_board(zone, Vector2(388.0, 256.0), "Ochre Town", "Canyon Oasis Crossroads • Trial I",
		"First Hub Tip: Rest at the West Med-Bay, grab your Amber-Gourd Pail by the Oasis Berry Stall, and forge Apricorn Pokeballs at the NE Smithy!",
		"See the dents in my pick? I tried to chip a scale off Monty's Basaltrike. Take a Water partner to the quarry instead.",
		"Bulletin: Challenger conquered Warden Monty's Basalt Stadium and earned Apex Crest I!",
		"apex_trial_1_cleared",
		PackedStringArray(["NW Basalt Stadium", "West Quarry Bazaar", "Oasis Berry Stall", "Apricorn Smithy", "Med-Bay & Mart"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_superboss_npc(zone, "SuperbossStevenNPC", "steven", Vector2(352.0, 252.0))
	_add_legendary_shrine_portal(zone, "PortalHearthstoneMessHall", "hearthstone_mess_hall", "HEARTHSTONE MESS HALL",
		"res://scenes/pois/HearthstoneMessHall.tscn", Vector2(544.0, 292.0), "", Color("#F48A36"), Color("#FFE494"))
	_add_legendary_shrine_portal(zone, "ShrineOrigOchregeist", "shrine_orig_ochregeist", "OCHRE TOWN FOSSIL CRYPT (OCHREGEIST)",
		"res://overworld/sanctuaries/shrine_orig_ochregeist.tscn", Vector2(244.0, 272.0), "", Color("#C86EFF"), Color("#E68E3C"))
	_add_regi_braille_vault(zone, "RegiVaultRegiterra", "regiterra", Vector2(56.0, 408.0))


static func _populate_sparkcrag(zone: OverworldZone2D) -> void:
	# Signature animated props: Spinning bronze wind-wheels, storm-glass glints & street market crates
	_add_prop(zone, "SparkcragWindWheelNW", "wind_wheel", Vector2(182.0, 224.0), 1.15)
	_add_prop(zone, "SparkcragWindWheelNE", "wind_wheel", Vector2(598.0, 224.0), 1.15)
	_add_prop(zone, "SparkcragWindWheelGen", "wind_wheel", Vector2(162.0, 294.0), 1.10)
	_add_prop(zone, "SparkcragWindWheelSE", "wind_wheel", Vector2(566.0, 336.0), 1.05)

	_add_prop(zone, "SparkcragStormGlassW", "storm_glass_glint", Vector2(342.0, 316.0), 1.05)
	_add_prop(zone, "SparkcragStormGlassE", "storm_glass_glint", Vector2(462.0, 316.0), 1.05)
	_add_prop(zone, "SparkcragMarketCrates", "market_crates", Vector2(592.0, 240.0))

	# Bustling Pokémon-Metropolis Cast: Commuters, Shoppers, Engineers, Ace Trainers, Kids & Society HQ Sentries!
	_add_walker(zone, "SparkcragEngineer", "Storm Engineer Bram", "apricorn_artisan", Vector2(344.0, 282.0),
		PackedVector2Array([Vector2(318.0, 282.0), Vector2(376.0, 282.0), Vector2(376.0, 332.0)]), "crests", "Galvona City",
		"Our bronze wind-wheels and geothermal cores power every skyscraper from Amber Exchange Tower to the Trading Post!", 24.0)
	_add_walker(zone, "SparkcragTraderVisitor", "Ace Scout Tessa", "scout_female", Vector2(448.0, 282.0),
		PackedVector2Array([Vector2(448.0, 276.0), Vector2(544.0, 276.0), Vector2(544.0, 312.0)]), "follower", "Galvona City",
		"Between the skyscrapers, Guildhall, and Trading Post, Galvona City never sleeps—stock up on Held Relics while you're downtown!", 26.0)
	_add_walker(zone, "SparkcragCommuterA", "Executive Mara", "aurora", Vector2(268.0, 280.0),
		PackedVector2Array([Vector2(214.0, 280.0), Vector2(326.0, 280.0)]), "both", "Galvona City",
		"I work on the fourth floor of Amber Exchange Tower! The view of the whole Triassic skyline is unreal up there.", 28.0)
	_add_walker(zone, "SparkcragCommuterB", "Analyst Corbin", "relic_appraiser", Vector2(414.0, 206.0),
		PackedVector2Array([Vector2(414.0, 174.0), Vector2(414.0, 256.0)]), "crests", "Galvona City",
		"Notice that massive dark obsidian skyscraper on the northeast boulevard? That's the Preservation Society's downtown HQ—gives everyone the chills.", 26.0)
	_add_walker(zone, "SparkcragShopper", "City Shopper Lin", "villager_lass", Vector2(616.0, 278.0),
		PackedVector2Array([Vector2(572.0, 278.0), Vector2(676.0, 278.0)]), "follower", "Galvona City",
		"I popped out of Kindle Commerce Plaza to grab fresh berries from Master Orlo's stall—Galvona's avenues are packed today!", 24.0)
	_add_walker(zone, "SparkcragSouthWalker", "Courier Dax", "scout_male", Vector2(396.0, 368.0),
		PackedVector2Array([Vector2(396.0, 336.0), Vector2(396.0, 444.0)]), "both", "Galvona City",
		"Express delivery straight up Grand Boulevard! Watch your step—trainers pour in from Route 1 all day long!", 30.0)
	_add_persona_walker(zone, "SparkcragSkylineKid", "Skyline Kid Leo", "youngster", Vector2(246.0, 356.0),
		PackedVector2Array([Vector2(228.0, 356.0), Vector2(266.0, 356.0)]), "curious_kid", "Galvona City", 24.0)
	_add_persona_walker(zone, "SparkcragSplicerAnalyst", "Dr. Kellan", "splicer_geek", Vector2(564.0, 326.0),
		PackedVector2Array([Vector2(546.0, 326.0), Vector2(598.0, 326.0)]), "splicer_researcher", "Galvona City", 20.0)

	# Preservation Society HQ Exterior Sentries flanking the towering Villain Headquarters Plaza!
	_add_walker(zone, "SyndicateHQGuardWest", "Society Lookout", "syndicate_grunt", Vector2(486.0, 184.0),
		PackedVector2Array([Vector2(486.0, 184.0)]), "crests", "Galvona City",
		"Halt, kid! You're staring at Preservation Society Headquarters. Think you're tough enough to step through those glass doors?", 0.0)
	_add_walker(zone, "SyndicateHQGuardEast", "Society Enforcer", "syndicate_grunt", Vector2(546.0, 184.0),
		PackedVector2Array([Vector2(546.0, 184.0)]), "follower", "Galvona City",
		"Regional Chief Engineer Briggs commands this Galvona Spire for Dr. Florence March's Project K-Pg! Don't touch our Holo-Map or the Vault!", 0.0)

	# Living City Partner Dinosaurs strolling along the plaza & avenues!
	_add_dino(zone, "SparkcragPlazaPteravolt", "pteravolt", "Cliff Pteravolt", Vector2(436.0, 334.0), "sniff",
		PackedVector2Array([Vector2(428.0, 334.0), Vector2(476.0, 334.0), Vector2(452.0, 356.0)]), 22.0, false,
		PackedStringArray(["A sleek Pteravolt spreads its crackling wings to catch Galvona's skyscraper updrafts!", "Tiny static sparks dance across the storm-glass crystals nearby."]))
	_add_dino(zone, "SparkcragBoulevardKindlony", "kindlony", "City Kindlony", Vector2(318.0, 298.0), "sniff",
		PackedVector2Array([Vector2(292.0, 298.0), Vector2(354.0, 298.0)]), 20.0, false,
		PackedStringArray(["A friendly city-raised Kindlony trots happily beside the stone avenue!", "Commuters toss it roasted Oran Sap treats on their way to work."]))
	_add_dino(zone, "SparkcragTowerTrilobug", "trilobug", "Plaza Trilobug", Vector2(586.0, 356.0), "sniff",
		PackedVector2Array([Vector2(574.0, 356.0), Vector2(616.0, 356.0)]), 18.0, false,
		PackedStringArray(["A polished Trilobug skitters across the sunny flagstones outside Commerce Plaza!"]))

	_add_notice_board(zone, Vector2(364.0, 248.0), "Galvona City", "Storm-Glass Metropolis • Skyscraper District",
		"Explore downtown skyscrapers, visit the Guildhall for Move/Relic tuning, or infiltrate the Preservation Society HQ to the northeast!",
		"Warden Monty's Triassic Circuit Challenger Annex towers along North Avenue—earn your Basalt Emblem here or in Ochre Town before heading east to Caldera Flats.",
		"Galvona City's skyscrapers blaze gold in honor of your Trial victory!",
		"apex_trial_2_cleared",
		PackedStringArray(["Preservation Society HQ", "Triassic Circuit Arena", "Amber Exchange Tower", "Galvona Guildhall", "Kindle Commerce Plaza", "Med-Bay"]))
	_add_sky_gliders(zone, "pterosaur", 3)
	_add_legendary_shrine_portal(zone, "PortalSparkcragSanctum", "sparkcrag_sanctum", "GALVONA SANCTUM (ACT I)",
		"res://scenes/landmarks/SparkcragSanctum.tscn", Vector2(336.0, 444.0), "", Color("#FF8E3C"), Color("#FFE082"))
	_add_legendary_shrine_portal(zone, "PortalSparkcragCaverns", "sparkcrag_caverns", "GALVONA CAVERNS",
		"res://scenes/landmarks/SparkcragCaverns.tscn", Vector2(696.0, 272.0), "", Color("#5CE6FF"), Color("#C6F8FF"))
	_add_legendary_shrine_portal(zone, "ShrineOrigFulguiraptor", "shrine_orig_fulguiraptor", "GALVONA STORM-ROOST (FULGUIRAPTOR)",
		"res://overworld/sanctuaries/shrine_orig_fulguiraptor.tscn", Vector2(296.0, 288.0), "", Color("#FFE038"), Color("#7452D8"))


static func _populate_amberlink_hub(zone: OverworldZone2D) -> void:
	# Twin-Canal Futuristic Skyrail Metropolis: West Canal Island (x<=240), Central Island (308..560), East Skyrail Pier (x>=630)!
	_add_walker(zone, "AmberlinkCommuterW", "Skyrail Clerk Nia", "guild_clerk", Vector2(346.0, 276.0),
		PackedVector2Array([Vector2(328.0, 276.0), Vector2(382.0, 276.0)]), "crests", "Central Station",
		"Welcome to Central Station! Cross our glowing bronze canal skybridges to reach the Arcade, Med-Bay, and East Skyrail Pier!", 26.0)
	_add_walker(zone, "AmberlinkArcadeFan", "Arcade Ace Rico", "arcade_host", Vector2(182.0, 206.0),
		PackedVector2Array([Vector2(142.0, 206.0), Vector2(218.0, 206.0)]), "follower", "Central Station",
		"I just cleared Stage 4 inside The Amber Arcade on West Canal Island! Have you tried Amber Flip yet?", 28.0)
	_add_walker(zone, "AmberlinkScientist", "Grid Analyst Darian", "lab_assistant_m", Vector2(486.0, 276.0),
		PackedVector2Array([Vector2(456.0, 276.0), Vector2(536.0, 276.0)]), "both", "Central Station",
		"Our Twin Canals cool the Central Conduit Fountain Core—it powers the entire Jurassic Skyrail network!", 22.0)
	_add_walker(zone, "AmberlinkRanger", "Metro Ranger Kora", "scout_female", Vector2(416.0, 412.0),
		PackedVector2Array([Vector2(416.0, 384.0), Vector2(416.0, 468.0)]), "crests", "Central Station",
		"Cross the West Canal bridge for the Med-Bay & Tech Mart, or the East Skybridge for Warden Hector's Trial Arena!", 25.0)
	_add_persona_walker(zone, "AmberlinkSplicer", "Tech Intern Mylo", "splicer_geek", Vector2(198.0, 368.0),
		PackedVector2Array([Vector2(174.0, 368.0), Vector2(226.0, 368.0)]), "splicer_researcher", "Central Station", 20.0)
	_add_persona_walker(zone, "AmberlinkElder", "Elder Torin", "campfire_lorekeeper", Vector2(676.0, 232.0),
		PackedVector2Array([Vector2(656.0, 232.0), Vector2(724.0, 232.0)]), "skeptical_elder", "Central Station", 16.0)
	_add_dino(zone, "AmberlinkPlazaCycylo", "cycylo", "Metro Cycylo", Vector2(356.0, 344.0), "sniff",
		PackedVector2Array([Vector2(332.0, 344.0), Vector2(388.0, 344.0)]), 22.0, false,
		PackedStringArray(["A cheerful Cycylo curls playfully beside Amberlink's glowing cyan Conduit Fountain!"]))
	_add_dino(zone, "AmberlinkPlazaPteravolt", "pteravolt", "Skybridge Pteravolt", Vector2(484.0, 336.0), "sniff",
		PackedVector2Array([Vector2(464.0, 336.0), Vector2(524.0, 336.0)]), 24.0, false,
		PackedStringArray(["A perched Pteravolt chirps above the bronze canal skybridges of Central Station!"]))
	_add_notice_board(zone, Vector2(354.0, 260.0), "Central Station", "Twin-Canal Skyrail Metropolis",
		"Cross the West Canal bridges for The Amber Arcade, Med-Bay & Mart, or cross East for Trial 3, the Conduit Ferry & Amber-Wave Radio Tower!",
		"Warden Hector's Trial 3 Arena rises on East Skyrail Pier—unlock the Thermal Skimmer!",
		"Central Station salutes your Trial 3 victory!",
		"apex_trial_3_cleared",
		PackedStringArray(["West Canal Arcade", "Amber-Wave Radio Tower", "Central Conduit Fountain", "East Skyrail Ferry", "Trial 3 Arena", "Med-Bay & Tech Mart"]))
	_add_sky_gliders(zone, "pterosaur", 3)
	_add_legendary_shrine_portal(zone, "PortalKindleMuseum", "kindle_museum", "KINDLE MUSEUM & VOLO SANCTUM",
		"res://scenes/pois/KindleMuseum.tscn", Vector2(480.0, 224.0), "", Color("#E6B84C"), Color("#63E2FF"))


static func _populate_ashcradle(zone: OverworldZone2D) -> void:
	# Crescent Magma-Moat Volcanic Forge Town: West Terrace (x<=224), Central Forge Island (304..496, y=208..368), East Foundry (x>=576)!
	_add_walker(zone, "AshcradleSmithHelper", "Forge Hand Gorin", "flint", Vector2(652.0, 244.0),
		PackedVector2Array([Vector2(616.0, 244.0), Vector2(688.0, 244.0)]), "crests", "Kilnwick",
		"Cross the East Magma Bridge to visit the Ember Smith—he forges fiery signature moves right beside the lava channels!", 23.0)
	_add_walker(zone, "AshcradleSpringVisitor", "Hiker Nela", "scout_female", Vector2(168.0, 304.0),
		PackedVector2Array([Vector2(142.0, 304.0), Vector2(204.0, 304.0)]), "follower", "Kilnwick",
		"Our West Hot-Spring Terrace stays steamy and soothing right across the magma moat from the Forge Anvil!", 21.0)
	_add_walker(zone, "AshcradleHotSpringElder", "Hot-Spring Elder Halen", "campfire_lorekeeper", Vector2(114.0, 324.0),
		PackedVector2Array([Vector2(104.0, 324.0), Vector2(142.0, 324.0)]), "crests", "Kilnwick",
		"[mood=happy]Nothing eases volcanic-trail aches like Kilnwick's mineral hot-spring bath behind the Med-Bay—just like old Lavaridge!", 17.0)
	_add_walker(zone, "AshcradleCalderaScout", "Volcano Scout Dara", "scout_male", Vector2(400.0, 232.0),
		PackedVector2Array([Vector2(360.0, 232.0), Vector2(440.0, 232.0)]), "both", "Kilnwick",
		"Careful crossing the basalt forge bridges—heat drafts from the crescent magma moat carry sparks all day!", 24.0)
	_add_dino(zone, "AshcradleStrollKindlony", "kindlony", "Hearth Kindlony", Vector2(448.0, 326.0), "sniff",
		PackedVector2Array([Vector2(424.0, 326.0), Vector2(476.0, 326.0)]), 20.0)
	_add_dino(zone, "AshcradleForgePyrodon", "pyrodon", "Forge Pyrodon", Vector2(624.0, 304.0), "sniff",
		PackedVector2Array([Vector2(608.0, 304.0), Vector2(664.0, 304.0)]), 19.0, false,
		PackedStringArray(["A glowing Pyrodon warms itself beside Kilnwick's East Foundry road!"]))

	# Chimney smoke & hot-spring steam plumes aligned to relocated buildings
	_add_prop(zone, "AshcradleForgeSmoke", "chimney_smoke", Vector2(672.0, 128.0), 1.2)
	_add_prop(zone, "AshcradleCottageSmokeW", "chimney_smoke", Vector2(156.0, 384.0), 1.0)
	_add_prop(zone, "AshcradleCottageSmokeE", "chimney_smoke", Vector2(672.0, 376.0), 1.0)
	_add_prop(zone, "AshcradleSpringSteamA", "hot_spring_steam", Vector2(114.0, 268.0), 1.15)
	_add_prop(zone, "AshcradleSpringSteamB", "hot_spring_steam", Vector2(196.0, 268.0), 1.0)
	_add_prop(zone, "AshcradleForgeBarrels", "apricorn_ore_barrels", Vector2(616.0, 224.0))

	_add_notice_board(zone, Vector2(500.0, 266.0), "Kilnwick", "Magma-Moat Volcanic Forge • Trial III",
		"Soak in the NW Hot-Spring Bath, visit Granny Toba's Lavaridge Herb Apothecary, and cross the basalt forge bridges to the Ember Smith!",
		"Warden Hector's Caldera Arena crowns the NW volcanic ridge—watch telegraph rings and dodge!",
		"Kilnwick cheers your Caldera Arena triumph! The northern marsh trail to Bogstilt is open!",
		"apex_trial_3_cleared",
		PackedStringArray(["NW Caldera Arena", "Lavaridge Herb Apothecary", "Hot-Spring Med-Bay & Bath", "Central Forge Anvil", "East Ember Smith"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_superboss_npc(zone, "SuperbossAshNPC", "ash", Vector2(400.0, 380.0))
	_add_legendary_shrine_portal(zone, "PortalAshcradleFoundry", "ashcradle_foundry", "KILNWICK FOUNDRY",
		"res://scenes/landmarks/AshcradleFoundry.tscn", Vector2(672.0, 316.0), "", Color("#FF6A28"), Color("#FFD25A"))
	_add_legendary_shrine_portal(zone, "ShrineOrigKretaclaw", "shrine_orig_kretaclaw", "KILNWICK FORGE PIT (KRETACLAW)",
		"res://overworld/sanctuaries/shrine_orig_kretaclaw.tscn", Vector2(288.0, 448.0), "", Color("#D4A04C"), Color("#64D4FF"))
	_add_regi_braille_vault(zone, "RegiVaultRegipyre", "regipyre", Vector2(88.0, 456.0))


static func _populate_bogstilt(zone: OverworldZone2D) -> void:
	# Flooded Cypress Bayou Stilt-Water Village: all walkers/dinos stand strictly on raised timber stilt islands!
	_add_walker(zone, "BogstiltHerbalist", "Herbalist Fenn", "villager_botanist", Vector2(676.0, 308.0),
		PackedVector2Array([Vector2(632.0, 308.0), Vector2(720.0, 308.0)]), "crests", "Bogstilt",
		"Freshly dried marsh herbs keep poison at bay across Bogstilt's flooded cypress bayou!", 22.0)
	_add_walker(zone, "BogstiltBoardwalkStroller", "Angler Joss", "reef_diver", Vector2(396.0, 336.0),
		PackedVector2Array([Vector2(382.0, 336.0), Vector2(432.0, 336.0)]), "follower", "Bogstilt",
		"Listen to the bayou water lapping under our raised timber boardwalks—every house here sits on cypress stilts!", 22.0)
	_add_walker(zone, "BogstiltBayouFisher", "Bayou Fisher Mako", "reef_diver", Vector2(168.0, 352.0),
		PackedVector2Array([Vector2(148.0, 352.0), Vector2(204.0, 352.0)]), "crests", "Bogstilt",
		"[mood=happy]I cast straight off our SW cypress deck every morning—reminds me of floating villages built over sunlit shoals!", 20.0)
	_add_walker(zone, "BogstiltApricornFan", "Artisan Fan Tovi", "apricorn_artisan", Vector2(620.0, 212.0),
		PackedVector2Array([Vector2(616.0, 212.0), Vector2(634.0, 212.0)]), "both", "Bogstilt",
		"The NE Apricorn Workshop pier smells like cured amber cedar—best Lure and Friend Orbs in the Jurassic Basin!", 21.0)
	_add_dino(zone, "BogstiltMarshSapshell", "sapshell", "Bayou Sapshell", Vector2(448.0, 344.0), "sniff",
		PackedVector2Array([Vector2(424.0, 344.0), Vector2(476.0, 344.0)]), 16.0)

	# Drying herb racks, marsh fireflies, swaying ferns & campfire dock embers on stilt islands
	_add_prop(zone, "BogstiltHerbRackA", "drying_herb_rack", Vector2(636.0, 376.0))
	_add_prop(zone, "BogstiltHerbRackB", "drying_herb_rack", Vector2(732.0, 376.0))
	_add_prop(zone, "BogstiltFirefliesW", "marsh_fireflies", Vector2(156.0, 296.0))
	_add_prop(zone, "BogstiltFirefliesE", "marsh_fireflies", Vector2(564.0, 336.0))
	_add_prop(zone, "BogstiltDockFire", "campfire_embers", Vector2(474.0, 314.0))
	_add_prop(zone, "BogstiltFernA", "swaying_fern", Vector2(268.0, 212.0))
	_add_prop(zone, "BogstiltFernB", "swaying_fern", Vector2(536.0, 204.0))

	_add_notice_board(zone, Vector2(498.0, 266.0), "Bogstilt", "Flooded Cypress Stilt-Water Village • Trial IV",
		"Follow the raised timber boardwalks between our 6 stilt islands—NE pier leads to the Apricorn Workshop!",
		"Stock Antidotes or herbal brews before stepping onto Warden Agatha's North Mire Arena pier!",
		"Bogstilt salutes your Mire Arena victory! Tide-Strider currents await!",
		"apex_trial_4_cleared",
		PackedStringArray(["Mire Arena Pier", "NE Apricorn Island", "East Herbalist Pier", "Central Lantern Deck", "NW Med-Bay Deck"]))
	_add_sky_gliders(zone, "seabird", 2)
	_add_legendary_shrine_portal(zone, "ShrineOrigMireloth", "shrine_orig_mireloth", "BOGSTILT AMBER MIRE (MIRELOTH)",
		"res://overworld/sanctuaries/shrine_orig_mireloth.tscn", Vector2(544.0, 424.0), "", Color("#A852E0"), Color("#C89A48"))
	_add_regi_braille_vault(zone, "RegiVaultRegivenom", "regivenom", Vector2(728.0, 200.0))


static func _populate_tideglass_cove(zone: OverworldZone2D) -> void:
	# Terraced Coastal Harbor City with Central Sea-Glass Fountain Plaza & Northern Stone Lighthouse!
	_add_walker(zone, "TideglassPlazaTrainer", "Ace Trainer Selene", "rowan", Vector2(400.0, 212.0),
		PackedVector2Array([Vector2(392.0, 212.0), Vector2(476.0, 212.0)]),
		"crests", "Port Nautilus",
		"Nothing beats jogging around the Sea-Glass Fountain Plaza after a 2v2 drill at the West Terrace Dojo!", 26.0)
	_add_walker(zone, "TideglassMarketBrowser", "Voyager Theo", "scout_male", Vector2(548.0, 260.0),
		PackedVector2Array([Vector2(512.0, 260.0), Vector2(616.0, 260.0)]),
		"follower", "Port Nautilus",
		"Harbor Mart right on the NE quay unloads fresh Dive Balls straight beneath the Coastal Lighthouse!", 24.0)
	_add_walker(zone, "TideglassMuseumGuest", "Scholar Wren", "aurora", Vector2(384.0, 476.0),
		PackedVector2Array([Vector2(356.0, 476.0), Vector2(456.0, 476.0)]), "both", "Port Nautilus",
		"Every revived marine fossil gleams inside Port Nautilus's Maritime Museum on South Promenade!", 21.0)

	# Infinite Fusion-style Splicer banter trio in Port Nautilus (clear of Sea-Glass Fountain at 424, 304!)
	_add_persona_walker(zone, "TideglassSplicerScholar", "Dr. Coralie", "splicer_geek", Vector2(508.0, 326.0),
		PackedVector2Array([Vector2(492.0, 326.0), Vector2(556.0, 326.0)]), "splicer_researcher", "Port Nautilus", 19.0)
	_add_persona_walker(zone, "TideglassDockKid", "Tide Kid Toby", "youngster", Vector2(676.0, 276.0),
		PackedVector2Array([Vector2(676.0, 256.0), Vector2(676.0, 316.0)]), "curious_kid", "Port Nautilus", 25.0)
	_add_persona_walker(zone, "TideglassOldCaptain", "Captain Pike", "campfire_lorekeeper", Vector2(676.0, 364.0),
		PackedVector2Array([Vector2(676.0, 352.0), Vector2(676.0, 398.0)]), "skeptical_elder", "Port Nautilus", 16.0)
	_add_walker(zone, "TideglassPierSailor", "Sailor Mateo", "reef_diver", Vector2(724.0, 222.0),
		PackedVector2Array([Vector2(724.0, 222.0)]), "crests", "Port Nautilus",
		"[mood=happy]All aboard the Basalt Haven Express! Gangplank's secured and the lighthouse beacon's gleaming today!", 0.0)

	_add_dino(zone, "TideglassStrollFinnyx", "finnyx", "Plaza Finnyx", Vector2(358.0, 344.0), "sniff",
		PackedVector2Array([Vector2(342.0, 344.0), Vector2(396.0, 344.0)]), 22.0, false,
		PackedStringArray(["A cheerful Finnyx splashes playfully near Port Nautilus's Sea-Glass Fountain!", "It lets out a melodic chirp whenever the harbor ferry bell rings."]))
	_add_dino(zone, "TideglassStrollTidalyx", "tidalyx", "Harbor Mosurge", Vector2(246.0, 286.0), "sniff",
		PackedVector2Array([Vector2(220.0, 286.0), Vector2(288.0, 286.0)]), 19.0, false,
		PackedStringArray(["A sleek Mosurge patrols the seaside crescent terrace below the Battle Dojo!"]))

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
	_add_prop(zone, "TideglassMartCrates", "market_crates", Vector2(624.0, 234.0))
	_add_prop(zone, "TideglassDockCrates", "market_crates", Vector2(648.0, 424.0))

	_add_notice_board(zone, Vector2(544.0, 294.0), "Port Nautilus", "Terraced Harbor & Lighthouse City • Trial V",
		"Visit Chairman Orson at the Kindle Paleo-Fan Club, tour the Maritime Museum, or sail the eastern Ferry back to Basalt Haven!",
		"Warden Marina's Reef Arena crowns the northern sea cliff—Electric and Grass partners shine against her marine aces.",
		"Harbor Bulletin: Port Nautilus celebrates your Reef Arena victory!",
		"apex_trial_5_cleared",
		PackedStringArray(["Reef Arena", "Kindle Paleo-Fan Club", "Sea-Glass Fountain", "Coastal Lighthouse", "Maritime Museum", "Harbor Mart", "Ferry Dock"]))
	_add_sky_gliders(zone, "seabird", 2)
	_add_legendary_shrine_portal(zone, "ShrinePortalKyogre", "shrine_tideglass_kyogre", "NAUTILUS ABYSSAL SEA-CAVE",
		"res://overworld/sanctuaries/shrine_tideglass_kyogre.tscn", Vector2(336.0, 152.0), "abyssal_tide_orb", Color("#26C8F0"), Color("#42F5C8"))
	_add_legendary_shrine_portal(zone, "PortalCynthiaVilla", "cynthia_villa", "CYNTHIA'S SEASIDE VILLA",
		"res://scenes/pois/CynthiaVilla.tscn", Vector2(276.0, 176.0), "", Color("#F4B840"), Color("#78DCFF"))
	_add_legendary_shrine_portal(zone, "ShrineOrigAmbrix", "shrine_orig_ambrix", "NAUTILUS AMBER HOLLOW (AMBRIX)",
		"res://overworld/sanctuaries/shrine_orig_ambrix.tscn", Vector2(664.0, 168.0), "", Color("#FFB838"), Color("#58F2D8"))
	_add_regi_braille_vault(zone, "RegiVaultRegitide", "regitide", Vector2(56.0, 264.0))


static func _populate_frosthearth(zone: OverworldZone2D) -> void:
	# Nordic Frozen-Lake & Circular Bonfire-Ring Village (Ice Lake tx=4..20, ty=4..13; Bonfire at 432, 312!)
	_add_walker(zone, "FrosthearthMountaineerA", "Climber Astrid", "scout_female", Vector2(352.0, 256.0),
		PackedVector2Array([Vector2(342.0, 256.0), Vector2(492.0, 256.0)]), "crests", "Whitecap Village",
		"Our curved snowy ring-road wraps right around the Alpine Bonfire—every Thermal Longhouse faces the warmth!", 23.0)
	_add_walker(zone, "FrosthearthCouncilAide", "Envoy Callum", "lab_assistant_m", Vector2(548.0, 296.0),
		PackedVector2Array([Vector2(534.0, 296.0), Vector2(598.0, 296.0), Vector2(598.0, 344.0)]), "follower", "Whitecap Village",
		"Earn the Glacier Crest up on the NE Ice Ridge and our lakeshore Council Outpost issues Obsidian Cliff Claws!", 22.0)
	_add_lore_keeper(zone, "FrosthearthEraChronicler", "Chronicler Halka", "villager_elder_f", Vector2(514.0, 348.0),
		"myth_triassic_jurassic", "Whitecap Village")
	_add_walker(zone, "FrosthearthAlpineSkier", "Alpine Skier Freya", "scout_male", Vector2(416.0, 412.0),
		PackedVector2Array([Vector2(376.0, 412.0), Vector2(468.0, 412.0)]), "follower", "Whitecap Village",
		"[mood=happy]Every Nordic longhouse rings our central bonfire so nobody freezes coming down from the glacier pass!", 25.0)
	_add_walker(zone, "FrosthearthPilgrim", "Glacier Pilgrim Tor", "ranger", Vector2(576.0, 208.0),
		PackedVector2Array([Vector2(544.0, 208.0), Vector2(624.0, 208.0)]), "crests", "Whitecap Village",
		"Warden Ingrid's Glacier Arena crowns the NE snow ridge—bring warm coats and sharp Fire or Fighting counters!", 21.0)
	_add_dino(zone, "FrosthearthStrollCryodon", "cryodon", "Ridge Cryodon", Vector2(316.0, 396.0), "sniff",
		PackedVector2Array([Vector2(298.0, 396.0), Vector2(364.0, 396.0)]), 18.0)

	# Chimney smoke on all 3 semicircle Longhouses + steam vents by the frozen lake rim
	_add_prop(zone, "FrosthearthSmokeW", "chimney_smoke", Vector2(236.0, 396.0), 1.1)
	_add_prop(zone, "FrosthearthSmokeC", "chimney_smoke", Vector2(694.0, 212.0), 1.1)
	_add_prop(zone, "FrosthearthSmokeE", "chimney_smoke", Vector2(642.0, 390.0), 1.1)
	_add_prop(zone, "FrosthearthSteamNW", "hot_spring_steam", Vector2(296.0, 178.0), 1.15)
	_add_prop(zone, "FrosthearthSteamNE", "hot_spring_steam", Vector2(772.0, 132.0), 1.15)

	_add_notice_board(zone, Vector2(548.0, 268.0), "Whitecap Village", "Frozen-Lake & Bonfire-Ring Village • Trial VI",
		"Admire the Crystalline Amber Sundial by the frozen lake, warm up in the Alpine Tea House, or gather by the central Bonfire!",
		"Warden Ingrid's Glacier Arena perches on the NE Ice Ridge—Fire and Fighting moves shatter his frost armor.",
		"Whitecap Village heralds your Glacier Arena victory and grants full Cliff Claw clearance!",
		"apex_trial_6_cleared",
		PackedStringArray(["NE Glacier Arena", "Alpine Tea & Relic House", "Crystalline Amber Sundial", "Alpine Bonfire Ring", "Council Outpost", "SW Med-Bay"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_legendary_shrine_portal(zone, "ShrinePortalKyurem", "shrine_frosthearth_kyurem", "WHITECAP VILLAGE PERMAFROST CHASM",
		"res://overworld/sanctuaries/shrine_frosthearth_kyurem.tscn", Vector2(292.0, 214.0), "cryo_shard", Color("#5CE6FF"), Color("#C8F8FF"))
	_add_legendary_shrine_portal(zone, "ShrineOrigGlaciopleur", "shrine_orig_glaciopleur", "WHITECAP VILLAGE SEA-VAULT (PLESICE)",
		"res://overworld/sanctuaries/shrine_orig_glaciopleur.tscn", Vector2(544.0, 376.0), "", Color("#5CE4FF"), Color("#D2F8FF"))


static func _populate_cycad_spire(zone: OverworldZone2D) -> void:
	# Fortree-Style Elevated Figure-8 Canopy Skybridge Village orbiting Mother-Cycad Trunk (432, 328)!
	_add_walker(zone, "CycadSplicerTech", "Biologist Liora", "lab_assistant_f", Vector2(236.0, 224.0),
		PackedVector2Array([Vector2(198.0, 224.0), Vector2(288.0, 224.0)]), "crests", "Cycadia",
		"Walk up our NW canopy skybridge to the Fuse Crucible Observatory to preview both A/B and B/A fusions!", 23.0)
	_add_walker(zone, "CycadTreehouseLocal", "Canopy Guide Nori", "villager_botanist", Vector2(548.0, 324.0),
		PackedVector2Array([Vector2(524.0, 324.0), Vector2(618.0, 324.0)]), "follower", "Cycadia",
		"Every walkway in Cycadia spirals around the ancient Mother-Cycad Trunk right in the heart of our village!", 22.0)

	_add_persona_walker(zone, "CycadSplicerLead", "Chief Splicer Vane", "splicer_geek", Vector2(396.0, 268.0),
		PackedVector2Array([Vector2(378.0, 268.0), Vector2(458.0, 268.0)]), "splicer_researcher", "Cycadia", 19.0)
	_add_persona_walker(zone, "CycadCanopyKid", "Spore Kid Jun", "youngster", Vector2(476.0, 384.0),
		PackedVector2Array([Vector2(456.0, 384.0), Vector2(506.0, 384.0)]), "curious_kid", "Cycadia", 25.0)
	_add_persona_walker(zone, "CycadSkepticalElder", "Elder Oakhart", "campfire_lorekeeper", Vector2(384.0, 388.0),
		PackedVector2Array([Vector2(372.0, 388.0), Vector2(412.0, 388.0)]), "skeptical_elder", "Cycadia", 16.0)
	_add_dino(zone, "CycadPlazaMicrorapt", "microrapt", "Canopy Microrapt", Vector2(504.0, 278.0), "sniff",
		PackedVector2Array([Vector2(484.0, 278.0), Vector2(548.0, 278.0)]), 24.0)

	_add_prop(zone, "CycadSporesA", "canopy_spores", Vector2(336.0, 268.0))
	_add_prop(zone, "CycadSporesB", "canopy_spores", Vector2(532.0, 356.0))
	_add_prop(zone, "CycadSporesC", "canopy_spores", Vector2(276.0, 396.0))
	_add_prop(zone, "CycadSwayFernA", "swaying_fern", Vector2(272.0, 186.0))
	_add_prop(zone, "CycadSwayFernB", "swaying_fern", Vector2(532.0, 212.0))
	_add_prop(zone, "CycadSwayFernC", "swaying_fern", Vector2(356.0, 434.0))
	_add_prop(zone, "CycadHerbRack", "drying_herb_rack", Vector2(648.0, 344.0))

	_add_notice_board(zone, Vector2(326.0, 284.0), "Cycadia", "Spiral Canopy Skybridge Village • Trial VII",
		"Speak with Sun-Chronicler Itzel on the sunlit northern terrace to uncover Quetzalquaza's Solar-Amber Ziggurat!",
		"Climb the NE Canopy Skybridge to challenge Warden Basil—Fire, Ice, and Flying pressure break his regen.",
		"Cycadia's elders celebrate your Canopy Arena triumph! Pteros Peak awaits to the south!",
		"apex_trial_7_cleared",
		PackedStringArray(["Solar-Amber Ziggurat Gate", "NE Canopy Arena", "NW Fuse Crucible", "Mother-Cycad Hub", "East Relic Deck"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_superboss_npc(zone, "SuperbossNNPC", "n", Vector2(560.0, 280.0))
	# Dedicated Quetzalquaza Precinct (100% separate from Pteros Peak's Rayquaza Sky-Spine Pillar!):
	# Golden Sun-Plume Gate (NW sunlit clearing) + Sun-Chronicler Itzel (Center-West) + Ancient Sun-Dial Obelisk (NE clearing)
	_add_legendary_shrine_portal(zone, "ShrinePortalQuetzalquaza", "shrine_quetzalquaza", "SOLAR-AMBER ZIGGURAT",
		"res://overworld/sanctuaries/shrine_quetzalquaza.tscn", Vector2(332.0, 140.0), "", Color("#F8B838"), Color("#3CE8C0"))
	_add_sun_plume_actor(zone, "SunChroniclerItzelNPC", "itzel", "Sun-Chronicler Itzel", Vector2(384.0, 148.0))
	_add_sun_plume_actor(zone, "CycadSunDialObelisk", "sun_dial_obelisk", "Ancient Sun-Dial Obelisk", Vector2(474.0, 140.0))
	_add_legendary_shrine_portal(zone, "ShrineOrigSylvasaur", "shrine_orig_sylvasaur", "CYCADIA SACRED GROVE (SYLVASAUR)",
		"res://overworld/sanctuaries/shrine_orig_sylvasaur.tscn", Vector2(248.0, 288.0), "", Color("#52E87A"), Color("#FF98DC"))
	_add_regi_braille_vault(zone, "RegiVaultRegichitin", "regichitin", Vector2(400.0, 56.0))


static func _populate_drakeperch(zone: OverworldZone2D) -> void:
	# Fortified Cliff-Citadel & Twin-Arena Sovereign Ridge!
	_add_walker(zone, "DrakeperchAceA", "Veteran Duelist Garrett", "rowan", Vector2(382.0, 286.0),
		PackedVector2Array([Vector2(356.0, 286.0), Vector2(492.0, 286.0)]), "crests", "Pteros Peak",
		"Twin Sovereign Arenas crown Pteros Peak's north battlement—walk beneath the Dragon Ribcage Arch to face them!", 26.0)
	_add_walker(zone, "DrakeperchMarketAce", "Elite Scout Rhea", "odessa", Vector2(564.0, 336.0),
		PackedVector2Array([Vector2(544.0, 336.0), Vector2(632.0, 336.0)]), "follower", "Pteros Peak",
		"Stock Full Restores and Ultra Balls on the East Merchant Terrace before tackling Trial VIII or the Colosseum!", 25.0)
	_add_lore_keeper(zone, "DrakeperchCretaceousSage", "Cliff Sage Toren", "campfire_lorekeeper", Vector2(432.0, 304.0),
		"myth_cretaceous_comet", "Pteros Peak")
	_add_walker(zone, "DrakeperchDragonTamer", "Dragon Tamer Dorian", "rowan", Vector2(432.0, 208.0),
		PackedVector2Array([Vector2(384.0, 208.0), Vector2(480.0, 208.0)]), "crests", "Pteros Peak",
		"Only dragon-blood aces pass beneath Pteros Peak's Ribcage Arch with confidence—Warden Ramona's Keep accepts no weak links!", 24.0)
	_add_walker(zone, "DrakeperchColosseumFan", "Colosseum Fan Cleo", "scout_female", Vector2(624.0, 204.0),
		PackedVector2Array([Vector2(584.0, 204.0), Vector2(664.0, 204.0)]), "follower", "Pteros Peak",
		"[mood=happy]The Apex Battle Colosseum on the east battlement hosts championship exhibitions all night long!", 25.0)
	_add_dino(zone, "DrakeperchPlazaVelorix", "velorix", "Citadel Velorix", Vector2(284.0, 344.0), "sniff",
		PackedVector2Array([Vector2(256.0, 344.0), Vector2(326.0, 344.0)]), 24.0)
	_add_dino(zone, "DrakeperchPlazaSpinosurge", "spinosurge", "Cliff Spinosurge", Vector2(552.0, 368.0), "sniff",
		PackedVector2Array([Vector2(534.0, 368.0), Vector2(604.0, 368.0)]), 19.0)

	_add_prop(zone, "DrakeperchMarketCrates", "market_crates", Vector2(648.0, 344.0))
	_add_prop(zone, "DrakeperchStormCrystalW", "storm_glass_glint", Vector2(336.0, 198.0))
	_add_prop(zone, "DrakeperchStormCrystalE", "storm_glass_glint", Vector2(528.0, 198.0))
	_add_prop(zone, "DrakeperchLodgeSmoke", "chimney_smoke", Vector2(246.0, 404.0))

	_add_notice_board(zone, Vector2(364.0, 268.0), "Pteros Peak", "Fortified Twin-Arena Citadel • Trial VIII",
		"Spar in the SW Garrison Lodge or step east beneath the Ribcage Arch into the Apex Battle Colosseum!",
		"Warden Ramona commands Apex Dragon/Steel titans in the NW Keep—Ice, Fighting, and Ground break her formation.",
		"All Eight Apex Crests earned! The western skybridge to Camp Cretacea stands wide open!",
		"apex_trial_8_cleared",
		PackedStringArray(["NW Apex Arena", "NE Apex Colosseum", "Dragon Ribcage Arch", "West Garrison", "East Elite Mart"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_legendary_shrine_portal(zone, "ShrinePortalRayquaza", "shrine_drakeperch_rayquaza", "PTEROS PEAK SKY-SPINE PILLAR",
		"res://overworld/sanctuaries/shrine_drakeperch_rayquaza.tscn", Vector2(316.0, 224.0), "storm_glass_prism", Color("#4CE89A"), Color("#F4B840"))
	_add_legendary_shrine_portal(zone, "PortalDrakeperchSpire", "drakeperch_spire", "PTEROS PEAK SPIRE",
		"res://scenes/landmarks/DrakeperchSpire.tscn", Vector2(576.0, 232.0), "", Color("#9E78FF"), Color("#63E2FF"))
	_add_legendary_shrine_portal(zone, "PortalProvingPitRental", "proving_pit_rental", "PROVING PIT RENTAL ARENA",
		"res://scenes/pois/ProvingPitRental.tscn", Vector2(588.0, 412.0), "", Color("#E67A40"), Color("#FFE084"))
	_add_legendary_shrine_portal(zone, "ShrineOrigAetherwing", "shrine_orig_aetherwing", "PTEROS PEAK ASTROLABE SPIRE (ORRERYX)",
		"res://overworld/sanctuaries/shrine_orig_aetherwing.tscn", Vector2(316.0, 356.0), "", Color("#7CE0FF"), Color("#F4A236"))
	_add_superboss_npc(zone, "SuperbossBlueNPC", "blue", Vector2(506.0, 226.0))
	_add_regi_braille_vault(zone, "RegiVaultRegiumbra", "regiumbra", Vector2(488.0, 56.0))


static func _populate_rimwatch_camp(zone: OverworldZone2D) -> void:
	# Horseshoe Crater-Rim Expedition Basecamp encircling RimwatchPlazaCampfire (416, 344)!
	_add_walker(zone, "RimwatchChallengerA", "Tower Challenger Cole", "flint", Vector2(382.0, 264.0),
		PackedVector2Array([Vector2(354.0, 264.0), Vector2(492.0, 264.0)]), "crests", "Camp Cretacea",
		"My streak in Battle Tower Sudden Death hit 14 floors—time to tweak my Held Relics along the horseshoe ring!", 25.0)
	_add_walker(zone, "RimwatchTournamentFan", "Tactician Maya", "marla", Vector2(252.0, 316.0),
		PackedVector2Array([Vector2(216.0, 316.0), Vector2(298.0, 316.0), Vector2(298.0, 368.0)]), "follower", "Camp Cretacea",
		"Have you entered the Tournament Tent on the West Rim yet? Three quick rounds and awesome ribbons!", 24.0)
	_add_lore_keeper(zone, "RimwatchWorldhearthOracle", "Keeper Selva", "lys", Vector2(364.0, 380.0),
		"myth_worldhearth", "Camp Cretacea")
	_add_lore_keeper(zone, "RimwatchAccordHistorian", "Archivist Dren", "campfire_lorekeeper", Vector2(476.0, 368.0),
		"myth_the_accord", "Camp Cretacea")
	_add_walker(zone, "RimwatchFrontierVet", "Frontier Ace Joren", "odessa", Vector2(584.0, 288.0),
		PackedVector2Array([Vector2(556.0, 288.0), Vector2(624.0, 288.0)]), "crests", "Camp Cretacea",
		"Camp Cretacea feels like a true Battle Frontier summit—heal at East Med-Bay, tweak your EVs, and climb the Battle Tower!", 24.0)
	_add_dino(zone, "RimwatchStrollVelorix", "velorix", "Camp Velorix", Vector2(536.0, 344.0), "sniff",
		PackedVector2Array([Vector2(512.0, 344.0), Vector2(584.0, 344.0)]), 23.0)

	_add_prop(zone, "RimwatchCabinEmbers", "campfire_embers", Vector2(578.0, 464.0), 0.9)
	_add_prop(zone, "RimwatchSupplyCrates", "market_crates", Vector2(262.0, 462.0))
	_add_prop(zone, "RimwatchCabinSmoke", "chimney_smoke", Vector2(656.0, 392.0))

	_add_notice_board(zone, Vector2(312.0, 308.0), "Camp Cretacea", "Horseshoe Crater-Rim Basecamp",
		"Cook Apex Stew at the central Kindle Campfire before ascending the Battle Tower or Steamworks!",
		"The northern ridge gate ascends to the Steamworks. Rumor has it Sun-Chronicler Itzel in Cycadia guards the ancient Solar-Amber Ziggurat!",
		"Epoch Champion honored! Battle Tower Master tiers and Fusion Archipelago ferries are open!",
		"is_prime_sovereign",
		PackedStringArray(["Battle Tower Summit", "West Tournament Tent", "East Med-Bay", "Kindle Campfire Hub"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_legendary_shrine_portal(zone, "PortalRimwatchAscent", "rimwatch_ascent", "RIMWATCH ASCENT & AMPHITHEATER",
		"res://scenes/landmarks/RimwatchAscent.tscn", Vector2(608.0, 140.0), "", Color("#FF7A38"), Color("#FFE080"))
	_add_legendary_shrine_portal(zone, "PortalRimwatchSummit", "rimwatch_summit", "RIMWATCH SUMMIT OVERLOOK",
		"res://scenes/landmarks/RimwatchSummit.tscn", Vector2(272.0, 364.0), "", Color("#7AE8FF"), Color("#FFD466"))
	_add_legendary_shrine_portal(zone, "ShrineOrigChicxulux", "shrine_orig_chicxulux", "RIMWATCH CRATER CHASM (CHICXULUX)",
		"res://overworld/sanctuaries/shrine_orig_chicxulux.tscn", Vector2(564.0, 364.0), "", Color("#FF4830"), Color("#9B48FF"))
	_add_regi_braille_vault(zone, "RegiVaultRegibrawl", "regibrawl", Vector2(776.0, 264.0))


static func _populate_geyserwind_hall(zone: OverworldZone2D) -> void:
	# Grand Imperial Colonnade & Twin Steaming Geyser Lagoons (Avenue tx=21..26 -> x=336..432; Causeways y=288..320!)
	_add_walker(zone, "WorldhearthAttendantA", "Sanctum Keeper Orla", "lys", Vector2(246.0, 304.0),
		PackedVector2Array([Vector2(220.0, 304.0), Vector2(316.0, 304.0)]), "crests", "Steamworks",
		"Cross the West Geyser Causeway to study the Accord Sanctum's balance of Ignition, Conduit, and Extinction.", 20.0)
	_add_walker(zone, "WorldhearthAttendantB", "Accord Chronicler Bram", "relic_appraiser", Vector2(506.0, 304.0),
		PackedVector2Array([Vector2(452.0, 304.0), Vector2(548.0, 304.0)]), "follower", "Steamworks",
		"Cross the East Geyser Causeway to restore your party at the Summit Healing Shrine before challenging the Hall!", 20.0)
	_add_walker(zone, "WorldhearthHonorGuardW", "Accord Honor Guard", "rowan", Vector2(356.0, 256.0),
		PackedVector2Array([Vector2(356.0, 256.0)]), "crests", "Steamworks",
		"Stand tall, Challenger. Eight Apex Crests earned you the right to walk this Imperial Colonnade toward the League Chamber.", 0.0)
	_add_walker(zone, "WorldhearthHonorGuardE", "Accord Honor Guard", "odessa", Vector2(412.0, 256.0),
		PackedVector2Array([Vector2(412.0, 256.0)]), "both", "Steamworks",
		"Beyond the twin steaming lagoons awaits Grand Warden Ernest and the Circuit Council. Make every epoch proud!", 0.0)
	_add_dino(zone, "WorldhearthGildodon", "gildodon", "Shrine Gildodon", Vector2(416.0, 396.0), "nap",
		PackedVector2Array([Vector2(416.0, 396.0)]), 14.0)

	# Steaming geyser plumes rising cleanly from all 4 Turquoise Geyser Lagoon basins!
	_add_prop(zone, "WorldhearthSteamW", "hot_spring_steam", Vector2(264.0, 224.0), 1.25)
	_add_prop(zone, "WorldhearthSteamE", "hot_spring_steam", Vector2(504.0, 224.0), 1.25)
	_add_prop(zone, "WorldhearthCrystalW", "storm_glass_glint", Vector2(342.0, 196.0), 1.1)
	_add_prop(zone, "WorldhearthCrystalE", "storm_glass_glint", Vector2(426.0, 196.0), 1.1)

	_add_notice_board(zone, Vector2(292.0, 290.0), "Steamworks", "Imperial Colonnade & Twin Geyser Lagoons",
		"Ensure every party partner carries a Held Relic and full PP before ascending the 8-Column Processional Avenue!",
		"The Circuit Council Champions await inside Apex League Chamber for the ultimate Kindle Isles test.",
		"Hall of Epochs plaque engraved with the Epoch Champion's legendary victory!",
		"is_prime_sovereign",
		PackedStringArray(["Apex League Chamber", "West Accord Island", "East Healing Island", "Twin Geyser Lagoons"]))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_legendary_shrine_portal(zone, "ShrinePortalGroudon", "shrine_worldhearth_groudon", "CALDERA MAGMA VAULT",
		"res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn", Vector2(354.0, 210.0), "molten_core", Color("#FF6A28"), Color("#FFD25A"))
	_add_legendary_shrine_portal(zone, "PortalGeyserwindGallery", "geyserwind_hall", "GEYSERWIND TURBINE HALL",
		"res://scenes/landmarks/GeyserwindHall.tscn", Vector2(232.0, 396.0), "", Color("#62DCFF"), Color("#FFF2B8"))
	_add_legendary_shrine_portal(zone, "PortalWorldhearthDescent", "worldhearth_descent", "GREAT CALDERA DESCENT",
		"res://scenes/landmarks/WorldhearthDescent.tscn", Vector2(484.0, 436.0), "", Color("#FF5828"), Color("#FFD254"))
	_add_legendary_shrine_portal(zone, "PortalWorldhearthObservatory", "worldhearth_observatory", "CALDERA OBSERVATORY",
		"res://scenes/pois/WorldhearthObservatory.tscn", Vector2(560.0, 368.0), "", Color("#B868FF"), Color("#63E2FF"))
	_add_legendary_shrine_portal(zone, "ShrineOrigZephyrodon", "shrine_orig_zephyrodon", "GEYSERWIND SKY-SPINE (JETALON)",
		"res://overworld/sanctuaries/shrine_orig_zephyrodon.tscn", Vector2(284.0, 436.0), "", Color("#38E698"), Color("#FFE064"))
	_add_superboss_npc(zone, "SuperbossRedNPC", "red", Vector2(384.0, 260.0))
	if SecretSuperbossManager.is_summit_unlocked():
		_add_superboss_npc(zone, "SuperbossFirstAccordNPC", "first_accord_champion", Vector2(408.0, 224.0))
	_add_regi_braille_vault(zone, "RegiVaultRegipsyche", "regipsyche", Vector2(664.0, 56.0))


static func _populate_splice_port(zone: OverworldZone2D) -> void:
	# Sevii Islands / Battle Resort Post-Game Fusion Harbor: Harbor Quay, Grand Amber Splicer Plaza & East Coral Atoll Boulevard!
	_add_walker(zone, "SpliceFusionEngineer", "Chief Splicer Ruth", "splicer_geek", Vector2(344.0, 260.0),
		PackedVector2Array([Vector2(332.0, 260.0), Vector2(380.0, 260.0)]), "both", "Splice Port",
		"[mood=happy]Welcome to Splice Port! The Grand Amber Splicer Crucible at center plaza lets you preview and harmonize any fusion cleanly!", 20.0)
	_add_walker(zone, "SpliceHarborSailor", "Captain Corvo", "reef_diver", Vector2(144.0, 268.0),
		PackedVector2Array([Vector2(132.0, 268.0), Vector2(180.0, 268.0)]), "crests", "Splice Port",
		"[mood=happy]Smooth turquoise tides all the way back to Central Station! Step onto our western timber pier anytime you want the ferry!", 21.0)
	_add_walker(zone, "SpliceBattleTourist", "Ace Voyager Toby", "rowan", Vector2(576.0, 304.0),
		PackedVector2Array([Vector2(544.0, 304.0), Vector2(640.0, 304.0)]), "follower", "Splice Port",
		"East leads out to Prism Coral Atoll and North climbs into Verdant Hollow—rare fused specimens roam every cove out here!", 25.0)
	_add_persona_walker(zone, "SpliceCuriousKid", "Archipelago Kid Mira", "youngster", Vector2(352.0, 344.0),
		PackedVector2Array([Vector2(332.0, 344.0), Vector2(388.0, 344.0)]), "curious_kid", "Splice Port", 24.0)

	_add_dino(zone, "SpliceHarborNautilore", "nautilore", "Harbor Nautilore", Vector2(448.0, 256.0), "sniff",
		PackedVector2Array([Vector2(436.0, 256.0), Vector2(476.0, 256.0)]), 18.0, false,
		PackedStringArray(["A luminescent Nautilore glides gently across the sunlit stones near the Grand Splicer Crucible!"]))
	_add_dino(zone, "SplicePlazaSpinosurge", "spinosurge", "Pier Spinosurge", Vector2(292.0, 326.0), "sniff",
		PackedVector2Array([Vector2(268.0, 326.0), Vector2(316.0, 326.0)]), 20.0, false,
		PackedStringArray(["A sleek Spinosurge sunbathes beside Splice Port's harbor boulevard, watching ferries glide in from Central Station!"]))

	# Harbor shore foam, buoy, moored ferry skiff & trade crates
	_add_prop(zone, "SpliceShoreFoamA", "shore_foam", Vector2(88.0, 256.0))
	_add_prop(zone, "SpliceShoreFoamB", "shore_foam", Vector2(88.0, 368.0))
	_add_prop(zone, "SpliceHarborBuoy", "harbor_buoy", Vector2(56.0, 384.0))
	_add_prop(zone, "SpliceHarborBoat", "harbor_boat", Vector2(68.0, 444.0))
	_add_prop(zone, "SpliceDockCratesA", "market_crates", Vector2(154.0, 240.0))
	_add_prop(zone, "SpliceDockCratesB", "market_crates", Vector2(256.0, 428.0))

	_add_notice_board(zone, Vector2(342.0, 218.0), "Splice Port", "Fusion Archipelago Harbor • Grand Splicer Crucible",
		"Craft fusions at the Grand Splicer Crucible, relax at the Sovereign Ribbon Society, or grab espresso at Archipelago Battle Cafe!",
		"East leads to Prism Coral Atoll; North climbs to Verdant Hollow; the West Pier Ferry returns to Central Station anytime.",
		"Splice Port honors the Epoch Champion of the Kindle Isles and Fusion Archipelago!",
		"is_prime_sovereign",
		PackedStringArray(["Grand Fusion Lab", "Amber Splicer Crucible", "Sovereign Ribbon Society", "Archipelago Battle Cafe", "Splice Med-Bay", "Splice Tech Mart", "Conduit Ferry Pier"]))
	_add_sky_gliders(zone, "seabird", 2)


static func _populate_route_1(zone: OverworldZone2D) -> void:
	## Lively first-route trail visitors, napping Triassic wildlife & gliding sky silhouettes!
	_add_walker(zone, "Route1TrailBotanist", "Berry Guide Clara", "villager_botanist", Vector2(436.0, 468.0),
		PackedVector2Array([Vector2(420.0, 468.0), Vector2(456.0, 468.0)]), "follower", "Route 1",
		"Step inside the Fossil Nursery right behind me anytime to hatch eggs, and shake Berry Trees along the trail for free healing snacks!", 18.0)
	_add_walker(zone, "Route1BenchHiker", "Trail Hiker Milo", "youngster", Vector2(382.0, 276.0),
		PackedVector2Array([Vector2(366.0, 276.0), Vector2(412.0, 276.0)]), "crests", "Route 1",
		"Need a breather? Sit on that wooden trailside bench with your partner — and hold [SHIFT] to sprint once you get your Running Shoes!", 20.0)
	_add_dino(zone, "Route1SunnySapshell", "sapshell", "Trail Sapshell", Vector2(442.0, 356.0), "nap",
		PackedVector2Array([Vector2(432.0, 356.0), Vector2(468.0, 356.0)]), 14.0)
	_add_dino(zone, "Route1CuriousMicrorapt", "microrapt", "Canopy Microrapt", Vector2(342.0, 188.0), "sniff",
		PackedVector2Array([Vector2(326.0, 188.0), Vector2(368.0, 188.0)]), 22.0)
	_add_prop(zone, "Route1FirefliesA", "marsh_fireflies", Vector2(368.0, 312.0))
	_add_prop(zone, "Route1FirefliesB", "marsh_fireflies", Vector2(512.0, 224.0))
	_add_sky_gliders(zone, "pterosaur", 2)
	_add_regi_braille_vault(zone, "RegiVaultRegifae", "regifae", Vector2(648.0, 56.0))


static func _populate_fusion_zone(
	zone: OverworldZone2D,
	title: String,
	role_a: String,
	name_a: String,
	role_b: String,
	name_b: String,
	dino_a: String,
	dino_b: String,
	glider_kind: String,
	ambient_prop: String
) -> void:
	var cx := float(zone.map_tiles_w) * 8.0
	var cy := float(zone.map_tiles_h) * 8.0
	_add_walker(zone, "FusionExplorerA_" + zone.zone_id, name_a, role_a, Vector2(cx - 72.0, cy - 68.0),
		PackedVector2Array([Vector2(cx - 96.0, cy - 68.0), Vector2(cx - 48.0, cy - 68.0)]), "both", title,
		"The spliced wildlife across %s carries rare dual-era synergy — bring plenty of Ultra Orbs and Fusion Splicers!" % title, 22.0)
	_add_walker(zone, "FusionExplorerB_" + zone.zone_id, name_b, role_b, Vector2(cx + 54.0, cy + 78.0),
		PackedVector2Array([Vector2(cx + 34.0, cy + 78.0), Vector2(cx + 80.0, cy + 78.0)]), "crests", title,
		"Every island in the Fusion Archipelago pushes even Prime Sovereigns to their peak. Keep your Held Relics sharp!", 22.0)
	_add_dino(zone, "FusionDinoA_" + zone.zone_id, dino_a, "%s %s" % [title.split(" ")[0], dino_a.capitalize()], Vector2(cx - 56.0, cy + 76.0), "sniff",
		PackedVector2Array([Vector2(cx - 76.0, cy + 76.0), Vector2(cx - 32.0, cy + 76.0)]), 18.0)
	_add_dino(zone, "FusionDinoB_" + zone.zone_id, dino_b, "Wild %s" % dino_b.capitalize(), Vector2(cx + 76.0, cy - 68.0), "nap",
		PackedVector2Array([Vector2(cx + 58.0, cy - 68.0), Vector2(cx + 96.0, cy - 68.0)]), 16.0)
	_add_prop(zone, "FusionMotes_" + zone.zone_id, ambient_prop, Vector2(cx, cy - 12.0))
	_add_sky_gliders(zone, glider_kind, 2)


static func _populate_rest_house(zone: OverworldZone2D, title: String, motto: String, dino_sp: String, ambient_prop: String) -> void:
	var marsh := zone.zone_id == "route_rest_mirewatch"
	_add_walker(zone, "RestHouseTraveler", "Fen Guide Emmett" if marsh else "Trail Hiker Terry", "reef_diver" if marsh else "ranger", Vector2(246.0, 254.0),
		PackedVector2Array([Vector2(226.0, 254.0), Vector2(286.0, 254.0)]), "follower", title,
		"Step where the reeds bend. I planted them along the buried causeway after my third pair of boots." if marsh else "I climb for the view. My partner climbs because Nela saves the crispiest bit of the pie for her.", 20.0)
	_add_walker(zone, "RestHouseCampCook", "Soup Cook Winnie" if marsh else "Camp Cook Nela", "villager_elder_f" if marsh else "villager_lass", Vector2(292.0, 224.0),
		PackedVector2Array([Vector2(284.0, 224.0), Vector2(312.0, 224.0)]), "both", title,
		"Mud on the mat, boots in the bucket. The cabin restores HP and PP. The broth is for you." if marsh else "Here for the berry pie? Take a nap inside. Your team gets full HP and PP and I get time to bake another.", 16.0)
	_add_dino(zone, "RestHouseBuddyDino", dino_sp, dino_sp.capitalize(), Vector2(376.0, 256.0), "sniff",
		PackedVector2Array([Vector2(364.0, 256.0), Vector2(408.0, 256.0)]), 18.0)
	_add_dino(zone, "RestHouseTrilobug", "trilobug", "Cozy Trilobug", Vector2(214.0, 226.0), "nap",
		PackedVector2Array([Vector2(204.0, 226.0), Vector2(226.0, 226.0)]), 12.0)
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
	secondary: Color,
	req_flag: String = ""
) -> LegendarySanctuaryShrine:
	var existing := zone.ysort_entities.get_node_or_null(node_name)
	if existing is LegendarySanctuaryShrine:
		return existing as LegendarySanctuaryShrine
	var sh := LegendarySanctuaryShrine.new()
	sh.name = node_name
	var safe_pos := pos
	if zone.is_point_blocked_for_creature_spawn(pos, null, 18.0):
		safe_pos = zone.find_nearest_walkable_ground_pos(pos, null, 144.0)
	sh.position = safe_pos
	sh.sanctuary_id = sanctuary_id
	sh.shrine_title = shrine_title
	sh.chamber_scene_path = scene_path
	sh.required_key_item = req_key
	sh.required_flag = req_flag
	sh.accent_color = accent
	sh.secondary_color = secondary
	zone.ysort_entities.add_child(sh)
	return sh


static func _add_regi_braille_vault(
	zone: OverworldZone2D,
	node_name: String,
	species_id: String,
	pos: Vector2,
	kind: String = "regi_vault"
) -> RegiBrailleVault2D:
	var existing := zone.ysort_entities.get_node_or_null(node_name)
	if existing is RegiBrailleVault2D:
		return existing as RegiBrailleVault2D
	var v := RegiBrailleVault2D.new()
	v.name = node_name
	v.vault_kind = kind
	v.regi_species_id = species_id
	v.position = pos
	zone.ysort_entities.add_child(v)
	return v


static func _add_superboss_npc(
	zone: OverworldZone2D,
	node_name: String,
	trainer_key: String,
	pos: Vector2
) -> OverworldSuperbossNPC:
	var existing := zone.ysort_entities.get_node_or_null(node_name)
	if existing is OverworldSuperbossNPC:
		return existing as OverworldSuperbossNPC
	var sb := OverworldSuperbossNPC.new()
	sb.name = node_name
	sb.trainer_key = trainer_key
	sb.position = pos
	zone.ysort_entities.add_child(sb)
	return sb


static func _add_sun_plume_actor(
	zone: OverworldZone2D,
	node_name: String,
	role_kind: String,
	disp_name: String,
	pos: Vector2
) -> SunPlumeCovenantInteractable:
	var existing := zone.ysort_entities.get_node_or_null(node_name)
	if existing is SunPlumeCovenantInteractable:
		return existing as SunPlumeCovenantInteractable
	var actor := SunPlumeCovenantInteractable.new()
	actor.name = node_name
	actor.role_kind = role_kind
	actor.display_name = disp_name
	actor.position = pos
	zone.ysort_entities.add_child(actor)
	return actor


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
