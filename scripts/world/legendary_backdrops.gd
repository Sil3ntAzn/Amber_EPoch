extends RefCounted


static func for_species(id: String, ultra_pending := false) -> Dictionary:
	match id:
		"rayquaza":
			return { "file": "bg_sky_pillar_summit.png", "tint": Color.WHITE }
		"giratina":
			return { "file": "bg_distortion_world.png", "tint": Color.WHITE }
		"arceus":
			return { "file": "bg_hall_of_origin.png", "tint": Color.WHITE }
		"mewtwo":
			return { "file": "bg_cerulean_cave.png", "tint": Color.WHITE }
		"groudon":
			return { "file": "bg_cave_of_origin_magma.png", "tint": Color.WHITE }
		"kyogre":
			return { "file": "bg_cave_of_origin_marine.png", "tint": Color.WHITE }
		"dialga":
			return { "file": "bg_spear_pillar.png", "tint": Color(0.94, 0.98, 1.04) }
		"palkia":
			return { "file": "bg_spear_pillar.png", "tint": Color(1.04, 0.92, 1.04) }
		"lugia":
			return { "file": "bg_whirl_islands.png", "tint": Color.WHITE }
		"ho_oh":
			return { "file": "bg_bell_tower.png", "tint": Color.WHITE }
		"articuno":
			return { "file": "bg_giant_chasm.png", "tint": Color(0.96, 1.00, 1.05) }
		"zapdos":
			return { "file": "bg_kanto_power_plant.png", "tint": Color.WHITE }
		"moltres":
			return { "file": "bg_mt_ember.png", "tint": Color.WHITE }
		"reshiram":
			return { "file": "bg_dragonspiral_reshiram.png", "tint": Color.WHITE }
		"zekrom":
			return { "file": "bg_dragonspiral_zekrom.png", "tint": Color.WHITE }
		"kyurem":
			return { "file": "bg_giant_chasm.png", "tint": Color.WHITE }
		"regirock":
			return { "file": "bg_regi_desert_ruins.png", "tint": Color.WHITE }
		"regice":
			return { "file": "bg_regi_island_cave.png", "tint": Color.WHITE }
		"registeel":
			return { "file": "bg_regi_ancient_tomb.png", "tint": Color.WHITE }
		"regigigas":
			return { "file": "bg_regi_snowpoint_temple.png", "tint": Color.WHITE }
		"regipyre":
			return { "file": "bg_regi_desert_ruins.png", "tint": Color("#FF9068") }
		"regitide":
			return { "file": "bg_regi_island_cave.png", "tint": Color("#70D8FF") }
		"regiflora":
			return { "file": "bg_ilex_forest_shrine.png", "tint": Color("#B8FFC0") }
		"regibrawl":
			return { "file": "bg_regi_desert_ruins.png", "tint": Color("#FFA084") }
		"regivenom":
			return { "file": "bg_regi_ancient_tomb.png", "tint": Color("#C894FF") }
		"regiterra":
			return { "file": "bg_regi_desert_ruins.png", "tint": Color("#FFE0A4") }
		"regigale":
			return { "file": "bg_regi_snowpoint_temple.png", "tint": Color("#B8F4FF") }
		"regipsyche":
			return { "file": "bg_spear_pillar.png", "tint": Color("#E4B0FF") }
		"regichitin":
			return { "file": "bg_ilex_forest_shrine.png", "tint": Color("#E6FF94") }
		"regiwraith":
			return { "file": "bg_newmoon_island.png", "tint": Color("#8CEEFF") }
		"regiumbra":
			return { "file": "bg_newmoon_island.png", "tint": Color("#FF84A8") }
		"regifae":
			return { "file": "bg_reflection_cave.png", "tint": Color("#FFC4EC") }
		"deoxys":
			return { "file": "bg_birth_island.png", "tint": Color.WHITE }
		"darkrai":
			return { "file": "bg_newmoon_island.png", "tint": Color.WHITE }
		"rotom":
			return { "file": "bg_old_chateau_tv_room.png", "tint": Color.WHITE }
		"suicune":
			return { "file": "bg_burned_tower_basement.png", "tint": Color.WHITE }
		"celebi":
			return { "file": "bg_ilex_forest_shrine.png", "tint": Color.WHITE }
		"latias":
			return { "file": "bg_southern_island.png", "tint": Color(1.03, 0.98, 1.00) }
		"latios":
			return { "file": "bg_southern_island.png", "tint": Color(0.96, 1.00, 1.04) }
		"heatran":
			return { "file": "bg_stark_mountain.png", "tint": Color.WHITE }
		"uxie":
			return { "file": "bg_lake_acuity.png", "tint": Color.WHITE }
		"mesprit":
			return { "file": "bg_lake_verity.png", "tint": Color.WHITE }
		"azelf":
			return { "file": "bg_lake_valor.png", "tint": Color.WHITE }
		"cresselia":
			return { "file": "bg_fullmoon_island.png", "tint": Color.WHITE }
		"shaymin":
			return { "file": "bg_flower_paradise.png", "tint": Color.WHITE }
		"cobalion":
			return { "file": "bg_mistralton_cave.png", "tint": Color.WHITE }
		"terrakion":
			return { "file": "bg_trial_chamber.png", "tint": Color.WHITE }
		"virizion":
			return { "file": "bg_rumination_field.png", "tint": Color.WHITE }
		"landorus":
			return { "file": "bg_abundant_shrine.png", "tint": Color.WHITE }
		"victini":
			return { "file": "bg_liberty_garden.png", "tint": Color.WHITE }
		"volcarona":
			return { "file": "bg_relic_castle.png", "tint": Color.WHITE }
		# Wave 3 — Gen 6 (Kalos)
		"xerneas":
			return { "file": "bg_team_flare_xerneas.png", "tint": Color.WHITE }
		"yveltal":
			return { "file": "bg_team_flare_yveltal.png", "tint": Color.WHITE }
		"zygarde":
			return { "file": "bg_terminus_cave.png", "tint": Color.WHITE }
		"diancie":
			return { "file": "bg_reflection_cave.png", "tint": Color.WHITE }
		# Wave 3 — Gen 7 (Alola)
		"solgaleo":
			return { "file": "bg_altar_sunne.png", "tint": Color.WHITE }
		"lunala":
			return { "file": "bg_altar_moone.png", "tint": Color.WHITE }
		"necrozma":
			# Before defeat: darkened light-drained spire; after defeat: stabilized serene Megalo Tower!
			return { "file": "bg_megalo_tower.png", "tint": Color(0.50, 0.54, 0.74) if ultra_pending else Color.WHITE }
		"tapu_koko":
			return { "file": "bg_ruins_conflict.png", "tint": Color.WHITE }
		"tapu_lele":
			return { "file": "bg_ruins_life.png", "tint": Color.WHITE }
		"tapu_bulu":
			return { "file": "bg_ruins_abundance.png", "tint": Color.WHITE }
		"tapu_fini":
			return { "file": "bg_ruins_hope.png", "tint": Color.WHITE }
		# Wave 3 — Gen 8 (Galar & Hisui)
		"zacian", "zamazenta":
			return { "file": "bg_slumbering_weald.png", "tint": Color(0.95, 1.00, 1.04) if id == "zacian" else Color(1.04, 0.96, 1.00) }
		"eternatus":
			return { "file": "bg_hammerlocke_summit.png", "tint": Color.WHITE }
		"calyrex":
			return { "file": "bg_crown_calyrex.png", "tint": Color.WHITE }
		"glastrier":
			return { "file": "bg_crown_glastrier.png", "tint": Color.WHITE }
		"spectrier":
			return { "file": "bg_crown_spectrier.png", "tint": Color.WHITE }
		"regieleki":
			return { "file": "bg_split_regieleki.png", "tint": Color.WHITE }
		"regidrago":
			return { "file": "bg_split_regidrago.png", "tint": Color.WHITE }
		"enamorus":
			return { "file": "bg_scarlet_bog.png", "tint": Color.WHITE }
		# Wave 3 — Gen 9 (Paldea & Kitakami)
		"koraidon":
			return { "file": "bg_area_zero_koraidon.png", "tint": Color.WHITE }
		"miraidon":
			return { "file": "bg_area_zero_miraidon.png", "tint": Color.WHITE }
		"wo_chien":
			return { "file": "bg_shrine_wo_chien.png", "tint": Color.WHITE }
		"chien_pao":
			return { "file": "bg_shrine_chien_pao.png", "tint": Color.WHITE }
		"ting_lu":
			return { "file": "bg_shrine_ting_lu.png", "tint": Color.WHITE }
		"chi_yu":
			return { "file": "bg_shrine_chi_yu.png", "tint": Color.WHITE }
		"ogerpon":
			return { "file": "bg_dreaded_den.png", "tint": Color.WHITE }
		"terapagos":
			return { "file": "bg_area_zero_underdepths.png", "tint": Color.WHITE }
		# Wave 4 — Group A: Missing Trio & Regional Bird Members
		"raikou":
			return { "file": "bg_burned_tower_raikou.png", "tint": Color.WHITE }
		"entei":
			return { "file": "bg_burned_tower_entei.png", "tint": Color.WHITE }
		"tornadus":
			return { "file": "bg_abundant_tornadus.png", "tint": Color.WHITE }
		"thundurus":
			return { "file": "bg_abundant_thundurus.png", "tint": Color.WHITE }
		"articuno_galar":
			return { "file": "bg_dyna_articuno_g.png", "tint": Color.WHITE }
		"zapdos_galar":
			return { "file": "bg_dyna_zapdos_g.png", "tint": Color.WHITE }
		"moltres_galar":
			return { "file": "bg_dyna_moltres_g.png", "tint": Color.WHITE }
		# Wave 4 — Group B: Canonical & Themed Mythicals
		"mew":
			return { "file": "bg_faraway_island.png", "tint": Color.WHITE }
		"manaphy":
			return { "file": "bg_seaside_hollow.png", "tint": Color.WHITE }
		"keldeo":
			return { "file": "bg_ballimere_lake.png", "tint": Color.WHITE }
		"genesect":
			return { "file": "bg_p2_laboratory.png", "tint": Color.WHITE }
		"jirachi":
			return { "file": "bg_wishmaker_hill.png", "tint": Color.WHITE }
		"meloetta":
			return { "file": "bg_castelia_stage.png", "tint": Color.WHITE }
		"hoopa":
			return { "file": "bg_hoopa_desert_ruins.png", "tint": Color.WHITE }
		"volcanion":
			return { "file": "bg_volcanion_caldera.png", "tint": Color.WHITE }
		"marshadow":
			return { "file": "bg_alolan_dojo_courtyard.png", "tint": Color.WHITE }
		"zeraora":
			return { "file": "bg_zeraora_canyon.png", "tint": Color.WHITE }
		# Wave 4 — Group C: Gen 7 Ultra Beasts — Ultra Space Wilds
		"nihilego":
			return { "file": "bg_ultra_deep_sea.png", "tint": Color.WHITE }
		"buzzwole":
			return { "file": "bg_ultra_jungle.png", "tint": Color.WHITE }
		"pheromosa":
			return { "file": "bg_ultra_desert.png", "tint": Color.WHITE }
		"xurkitree":
			return { "file": "bg_ultra_plant.png", "tint": Color.WHITE }
		"celesteela":
			return { "file": "bg_ultra_crater.png", "tint": Color.WHITE }
		"kartana":
			return { "file": "bg_ultra_forest.png", "tint": Color.WHITE }
		"guzzlord":
			return { "file": "bg_ultra_ruin.png", "tint": Color.WHITE }
		"stakataka":
			return { "file": "bg_poni_grove_stakataka.png", "tint": Color.WHITE }
		"blacephalon":
			return { "file": "bg_poni_grove_blacephalon.png", "tint": Color.WHITE }
		"poipole":
			return { "file": "bg_ultra_megalopolis_poipole.png", "tint": Color.WHITE }
		"naganadel":
			return { "file": "bg_ultra_megalopolis_naganadel.png", "tint": Color.WHITE }
		# Wave 4 — Group D: Gen 8-9 DLC Static Encounters
		"kubfu":
			return { "file": "bg_tower_waters.png", "tint": Color.WHITE }
		"urshifu":
			return { "file": "bg_tower_darkness.png", "tint": Color.WHITE }
		"okidogi", "munkidori", "fezandipiti":
			return { "file": "bg_loyalty_plaza.png", "tint": Color(1.00, 1.00, 1.00) if id == "okidogi" else (Color(0.95, 0.96, 1.06) if id == "munkidori" else Color(1.06, 0.94, 1.02)) }
		"pecharunt":
			return { "file": "bg_oni_mountain_pecharunt.png", "tint": Color.WHITE }
		"walking_wake", "gouging_fire", "raging_bolt":
			return { "file": "bg_area_zero_crater_past.png", "tint": Color(0.94, 1.02, 1.06) if id == "walking_wake" else (Color(1.06, 0.96, 0.90) if id == "gouging_fire" else Color(1.04, 1.02, 0.90)) }
		"iron_leaves", "iron_boulder", "iron_crown":
			return { "file": "bg_area_zero_crater_future.png", "tint": Color(0.94, 1.06, 0.98) if id == "iron_leaves" else (Color(1.05, 0.96, 0.96) if id == "iron_boulder" else Color(0.92, 1.00, 1.08)) }
		# Wave 5 — Final Completionist Wrap-Up
		"type_null", "silvally":
			return { "file": "bg_aether_conservation_lab.png", "tint": Color(0.96, 0.98, 1.02) if id == "type_null" else Color(1.02, 1.01, 0.98) }
		"magearna":
			return { "file": "bg_clockwork_workshop.png", "tint": Color.WHITE }
		"meltan", "melmetal":
			return { "file": "bg_ancient_foundry.png", "tint": Color(1.00, 1.00, 1.00) if id == "meltan" else Color(1.04, 1.00, 0.94) }
		"zarude":
			return { "file": "bg_forest_of_focus.png", "tint": Color.WHITE }
		"phione":
			return { "file": "bg_seaside_hollow_phione.png", "tint": Color.WHITE }
		"cosmog", "cosmoem":
			return { "file": "bg_lake_sunne_moone.png", "tint": Color(0.96, 1.00, 1.06) if id == "cosmog" else Color(1.04, 1.00, 0.96) }
		"lapras","dragonite","ambrix":
			return {"file":"bg_seaside_hollow.png","tint":Color.WHITE}
		"tyranitar","kretaclaw":
			return {"file":"bg_terminus_cave.png","tint":Color.WHITE}
		"bronzolith":
			return {"file":"bg_ancient_foundry.png","tint":Color.WHITE}
		"mireloth":
			return {"file":"bg_scarlet_bog.png","tint":Color.WHITE}
		"great_tusk","slither_wing","brute_bonnet","sandy_shocks","scream_tail","roaring_moon","flutter_mane":
			return {"file":"bg_area_zero_crater_past.png","tint":Color.WHITE}
	return {}
