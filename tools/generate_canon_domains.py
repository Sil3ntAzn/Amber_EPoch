#!/usr/bin/env python3
"""
Amber Epoch — Canon Legendary Domain Blueprint Generator
Generates res://data/legendary_canon_domains.json with the exact per-species blueprint schema
across all Gen 1-9 canon legendaries, Amber Epoch Originals, Fossil Legendaries,
Ultra Beasts, Ancient Paradoxes, and Exclusive Anomalies.
"""

import json
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = PROJECT_ROOT / "data"
POKEMON_DIR = DATA_DIR / "pokemon"
OUT_PATH = DATA_DIR / "legendary_canon_domains.json"


def entry(name, layout, props, sky_top, sky_bot, floor, glow, vfx, cry, habitat, bgm_key=""):
    return {
        "domain_name": name,
        "floor_layout": layout,
        "prop_kit": props,
        "palette": {
            "sky_top": sky_top,
            "sky_bottom": sky_bot,
            "floor_tint": floor,
            "accent_glow": glow,
        },
        "entrance_vfx": vfx,
        "cry_text": cry,
        "battle_habitat": habitat,
        "audio": {
            "cry_file": "",  # Auto-resolves to <species_id>.ogg/.wav/.mp3 if empty
            "domain_bgm": f"{bgm_key}_domain" if bgm_key else "legendary_domain_default",
            "battle_bgm": f"{bgm_key}_battle" if bgm_key else "legendary_battle_default",
            "encounter_sfx": f"vfx_{vfx}",
        },
    }


# Canonical National Dex Legendary, Mythical & Ultra Beast IDs (Gen 1-9)
CANON_LEGENDARY_DEX_IDS = {
    144, 145, 146, 150, 151,
    243, 244, 245, 249, 250, 251,
    377, 378, 379, 380, 381, 382, 383, 384, 385, 386,
    479, 480, 481, 482, 483, 484, 485, 486, 487, 488, 489, 490, 491, 492, 493,
    494, 638, 639, 640, 641, 642, 643, 644, 645, 646, 647, 648, 649,
    716, 717, 718, 719, 720, 721,
    772, 773, 785, 786, 787, 788, 789, 790, 791, 792, 793, 794, 795, 796,
    797, 798, 799, 800, 801, 802, 803, 804, 805, 806, 807, 808, 809,
    888, 889, 890, 891, 892, 893, 894, 895, 896, 897, 898, 905,
    1001, 1002, 1003, 1004, 1007, 1008, 1009, 1010, 1014, 1015, 1016, 1017,
    1020, 1021, 1022, 1023, 1024, 1025,
}

# Explicit canon blueprints for Gen 1-9 + Amber Epoch Originals
CANON_OVERRIDES = {
    # --- GEN 1 ---
    "articuno": entry("Seafoam Islands", "cavern_pier", ["ice_stalagmites", "frozen_waterfall"], "#0B1D3A", "#2C5E8A", "#A8DADC", "#63E2FF", "glacier_shatter", "GYAAOO!! A blizzard crystallizes across the Seafoam cavern!", "glacial_ridge", "kanto_birds"),
    "zapdos": entry("Kanto Power Plant", "narrow_bridge", ["tesla_coils", "storm_glass_shards"], "#121420", "#2A2D43", "#4A4E69", "#FFD166", "thunder_strike", "GYAAOO!! High-voltage lightning arcs down the turbines!", "storm_glass_caverns", "kanto_birds"),
    "moltres": entry("Mt. Ember Summit", "narrow_bridge", ["magma_braziers", "obsidian_spires"], "#2B0B0B", "#7A1C12", "#3D1E1E", "#FF7B00", "magma_breach", "GYAAOO!! Blinding flames erupt from the caldera rim!", "volcanic_caldera", "kanto_birds"),
    "mewtwo": entry("Cerulean Cave", "cavern_pier", ["psychic_crystals", "floating_boulders"], "#140826", "#31124D", "#2E294E", "#E040FB", "psychic_levitate", "...You dare enter my domain? Show me your strength.", "worldhearth_observatory", "mewtwo"),
    "mew": entry("Faraway Island — Deep Jungle Clearing", "floating_islands", ["ancient_ferns", "glowing_moss"], "#0E2A24", "#2B6E57", "#3A5A40", "#FF8FA3", "starfall_phase", "Mew! A playful pink silhouette peers out from the emerald fronds of Faraway Island!", "amber_canopy", "mew"),
    "articuno_galar": entry("Dyna Tree Hill — Psychic Canopy", "ruined_pillars", ["crystal_tree", "psychic_crystals"], "#1A0A2A", "#4E1C6A", "#4A3A58", "#E068FF", "psychic_levitate", "SHRR-EEEYK!! Violet psychic feathers drift beneath the giant crimson Dyna Tree!", "worldhearth_observatory", "crown_tundra"),
    "zapdos_galar": entry("Dyna Tree Hill — Gale Slope", "ruined_pillars", ["crystal_tree", "storm_clouds"], "#2A120A", "#7A3418", "#5E4638", "#FF9438", "thunder_strike", "KRR-AAWK!! Blazing orange lightning-kicks shatter the rocky meadow beneath the Dyna Tree!", "obsidian_badlands", "crown_tundra"),
    "moltres_galar": entry("Dyna Tree Hill — Umbral Boughs", "ruined_pillars", ["crystal_tree", "shadow_mist"], "#1C0612", "#58102A", "#382430", "#FF366C", "void_swoop", "GYAA-OOOH!! Sinister crimson-black flames billow around the Dyna Tree's towering roots!", "obsidian_badlands", "crown_tundra"),

    # --- GEN 2 ---
    "raikou": entry("Burned Tower — Thunder Sanctum", "ruined_pillars", ["charred_beams", "lightning_rods"], "#171429", "#3B2F63", "#3D342E", "#FFD166", "thunder_strike", "RAAAI-KOU!! Thunderclouds crackle inside the charred sanctum!", "storm_glass_caverns", "johto_beasts"),
    "entei": entry("Burned Tower — Ember Sanctum", "ruined_pillars", ["charred_beams", "magma_braziers"], "#240C09", "#691E06", "#3D2B24", "#FF5400", "magma_breach", "GRROOOAR!! A volcano rumbles beneath the scorched floor!", "volcanic_caldera", "johto_beasts"),
    "suicune": entry("Burned Tower — Basement", "cavern_pier", ["charred_beams", "aurora_rings"], "#081C33", "#1D4E89", "#2A3D45", "#48CAE4", "tidal_breach", "SHIII-UUN!! Cool moonlight streams through the charred rafters as Suicune steps forward!", "coastal_lagoon", "johto_beasts"),
    "lugia": entry("Whirl Islands — Deepest Chamber", "cavern_pier", ["waterfall_pillars", "silver_foam"], "#030B1A", "#0D2B52", "#1B3B5A", "#90E0EF", "tidal_breach", "GYAAAS!! The roaring ocean parts as Lugia rises from the depths!", "coastal_lagoon", "lugia"),
    "ho_oh": entry("Bell Tower — Sunset Rooftop", "pagoda_roof", ["pagoda_eaves", "autumn_maple_leaves"], "#2B1008", "#B5441C", "#5C2C16", "#FFD166", "plate_pillar", "SHAAAOOH!! Rainbow feathers rain down in blinding golden light!", "drakeperch_spire", "ho_oh"),
    "celebi": entry("Ilex Forest Shrine", "floating_islands", ["wooden_shrine", "ancient_ferns"], "#0A2416", "#2D6A4F", "#344E41", "#70E000", "time_freeze", "Biii-biii! Time ripples in golden pollen around the mossy forest shrine!", "amber_canopy", "celebi"),

    # --- GEN 3 ---
    "regirock": entry("Desert Ruins", "ruined_pillars", ["braille_monoliths", "basalt_pillars"], "#2B1D0E", "#6C4A26", "#7F5539", "#C88A1E", "magma_breach", "UN UN UN... ZA-ZAAK! Ancient stone locks into place!", "obsidian_badlands", "regi_trio"),
    "regice": entry("Island Cave", "cavern_pier", ["braille_monoliths", "ice_stalagmites"], "#071E3D", "#1F4287", "#A8DADC", "#63E2FF", "glacier_shatter", "RE-GI-ICE... Sub-zero frost seals the chamber!", "glacial_ridge", "regi_trio"),
    "registeel": entry("Ancient Tomb", "ruined_pillars", ["braille_monoliths", "iron_pillars"], "#161925", "#2E3440", "#4C566A", "#C0C8D8", "thunder_strike", "RE-GI-STEEL... The metallic colossus awakens!", "storm_glass_caverns", "regi_trio"),
    "latias": entry("Southern Island — Crimson Grove", "narrow_bridge", ["aurora_rings", "glowing_moss"], "#1E3A5C", "#7A4E6E", "#4A624A", "#FF8FA3", "starfall_phase", "KYAAA-TII!! Warm ocean sunlight shimmers around the stone tablet as Latias glides down!", "coastal_lagoon", "eon_duo"),
    "latios": entry("Southern Island — Azure Grove", "narrow_bridge", ["draconid_columns", "aurora_rings"], "#0C2D54", "#3878A8", "#4A624A", "#63E2FF", "emerald_dive", "KOOO-SHAA!! Coastal breezes stir the palms as Latios descends beside the stone tablet!", "coastal_lagoon", "eon_duo"),
    "kyogre": entry("Cave of Origin — Marine Cave", "cavern_pier", ["submerged_pillars", "whirlpool_rings"], "#020A1C", "#003566", "#102A43", "#00B4D8", "tidal_breach", "GYAAAOOH!! Torrential rain and twin whirlpools erupt around the pier!", "coastal_lagoon", "weather_trio"),
    "groudon": entry("Cave of Origin — Magma Core", "narrow_bridge", ["obsidian_spires", "magma_geysers"], "#240505", "#80150A", "#331414", "#FFBE3B", "magma_breach", "GROOOOAAARRR!! The obsidian crust splits as Groudon rises from the magma!", "volcanic_caldera", "weather_trio"),
    "rayquaza": entry("Sky Pillar Summit", "ruined_pillars", ["draconid_columns", "storm_clouds"], "#041F1E", "#125E57", "#2F4858", "#72EFDD", "emerald_dive", "SKREEEE-AAAHH!! Emerald storm-winds tear the clouds apart as Rayquaza dives!", "drakeperch_spire", "rayquaza"),
    "jirachi": entry("Starlit Wishmaker Hill", "floating_islands", ["star_pillars", "aurora_rings"], "#05071F", "#1B245C", "#2A3256", "#FFE14D", "starfall_phase", "CHIII-RAAH!! Golden wish ribbons flutter beneath the Millennium Comet as Jirachi awakens!", "worldhearth_observatory", "jirachi"),
    "deoxys": entry("Birth Island", "floating_islands", ["black_triangle_monolith", "aurora_ribbons"], "#0B061A", "#2B1040", "#22223B", "#FF4D6D", "space_tear", "DEEE-OX-YS!! The strange triangle pulses and splits into DNA light!", "worldhearth_observatory", "deoxys"),

    # --- GEN 4 ---
    "uxie": entry("Lake Acuity — Acuity Cavern", "cavern_pier", ["psychic_crystals", "star_pillars"], "#101832", "#2C4272", "#4E5B7A", "#FFE14D", "psychic_levitate", "UUU-XEEE... Pale gold knowledge motes shimmer across Lake Acuity's grotto!", "glacial_ridge", "lake_trio"),
    "mesprit": entry("Lake Verity — Verity Cavern", "cavern_pier", ["psychic_crystals", "glowing_moss"], "#22102C", "#542866", "#584664", "#FF8FA3", "starfall_phase", "MEE-SPRII! Rose-pink emotion ripples across Lake Verity's serene waters!", "coastal_lagoon", "lake_trio"),
    "azelf": entry("Lake Valor — Valor Cavern", "cavern_pier", ["psychic_crystals", "aurora_rings"], "#0B1B36", "#1F4B88", "#3E5878", "#63E2FF", "psychic_levitate", "AAA-ZELLF!! Azure willpower radiates from Lake Valor's subterranean islet!", "coastal_lagoon", "lake_trio"),
    "dialga": entry("Spear Pillar — Temporal Rift", "ruined_pillars", ["broken_marble_columns", "time_gears"], "#06112E", "#1C3F7A", "#3D405B", "#4CC9F0", "time_freeze", "GYGOGAGOH!! Floating dust freezes mid-air as time bends around Dialga!", "worldhearth_observatory", "dialga_palkia"),
    "palkia": entry("Spear Pillar — Spatial Rift", "ruined_pillars", ["broken_marble_columns", "space_fractures"], "#240621", "#6A1B5D", "#3D405B", "#FF8FA3", "space_tear", "GUGYAAAH!! Reality fractures into glowing pink rifts as Palkia steps through!", "worldhearth_observatory", "dialga_palkia"),
    "giratina": entry("Distortion World", "floating_islands", ["inverted_kelp_trees", "void_monoliths"], "#05081F", "#121C4D", "#4A2C2A", "#E63946", "void_swoop", "GIYGOGAGOHGWOOH!! A shadow tears open the void as Giratina swoops down!", "worldhearth_observatory", "giratina"),
    "heatran": entry("Stark Mountain — Inner Cavern", "narrow_bridge", ["magma_braziers", "iron_pillars"], "#240B08", "#6B1D14", "#3B2828", "#FF7B00", "magma_breach", "GWOOBOBO!! Molten embers erupt from the crevices as Heatran drops onto the basalt ledge!", "volcanic_caldera", "sinnoh_legendary"),
    "regigigas": entry("Snowpoint Temple", "ruined_pillars", ["ice_stalagmites", "braille_monoliths"], "#0C1829", "#294366", "#5C677D", "#FFE14D", "plate_pillar", "ZU-ZAAK! The colossal guardian shakes the temple floor!", "glacial_ridge", "regi_trio"),
    "cresselia": entry("Fullmoon Island", "floating_islands", ["lunar_arch", "glowing_moss"], "#0C1844", "#2D4A9A", "#38527D", "#FFE5EC", "starfall_phase", "Luuu-naaa... Silver lunar feathers shimmer above the moonlit pond!", "worldhearth_observatory", "lunar_duo"),
    "manaphy": entry("Seaside Hollow — Hisui", "cavern_pier", ["waterfall_pillars", "aurora_rings"], "#061E34", "#1A567C", "#2B4A62", "#72F4FF", "tidal_breach", "Maaa-naaa! Glowing cyan sea caustics dance inside Seaside Hollow as Manaphy surfaces!", "coastal_lagoon", "sinnoh_legendary"),
    "phione": entry("Seaside Hollow — Tide Pool", "cavern_pier", ["waterfall_pillars", "aurora_rings"], "#08243C", "#22688C", "#2E5872", "#8EF8FF", "tidal_breach", "Phiii-one! Shimmering ocean ripples resonate from Manaphy's tide pool as Phione surfaces!", "coastal_lagoon", "sinnoh_legendary"),
    "darkrai": entry("Newmoon Island", "floating_islands", ["dead_twisted_trees", "shadow_mist"], "#04020A", "#140A26", "#1A1423", "#D90429", "void_swoop", "...Darkness swallows the island as Darkrai rises from your shadow!", "obsidian_badlands", "lunar_duo"),
    "shaymin": entry("Flower Paradise", "floating_islands", ["gracidea_blossoms", "ancient_ferns"], "#3C88C8", "#98DCFF", "#4C8C48", "#FF8CC6", "starfall_phase", "Shay-miiin! Gracidea petals dance across the coastal meadow!", "amber_canopy", "shaymin"),
    "arceus": entry("Hall of Origin", "glass_staircase", ["orbiting_plates", "golden_light_pillars"], "#FFF8E7", "#E6C78A", "#F8F4EC", "#FFD166", "plate_pillar", "BWOOGYAAAH!! The 18 Plates converge into a blinding pillar of creation!", "worldhearth_observatory", "arceus"),
    "rotom": entry("Old Chateau — 2F TV Room", "throne_hall", ["haunted_crt_tv", "victorian_wainscot"], "#120B1E", "#2A1B3D", "#3B2822", "#63E2FF", "thunder_strike", "BZZZT-KRRK!! Static crackles violently as Rotom leaps out of the retro television!", "worldhearth_observatory", "rotom"),

    # --- GEN 5 ---
    "victini": entry("Liberty Garden — Lighthouse Basement", "throne_hall", ["golden_lanterns", "victory_braziers"], "#241812", "#6A4426", "#6E4A36", "#FFAE38", "plate_pillar", "Tii-nii!! Golden V-shaped sparks burst across the warm brick lighthouse chamber!", "worldhearth_observatory", "victini"),
    "volcarona": entry("Relic Castle — Inner Chamber", "throne_hall", ["sandstone_columns", "magma_braziers"], "#241408", "#784218", "#8C6842", "#FF8828", "magma_breach", "GYYYAAARGH!! Blazing sun-scales ignite the sunken sandstone pyramid chamber!", "obsidian_badlands", "volcarona"),
    "cobalion": entry("Mistralton Cave — Guidance Chamber", "cavern_pier", ["oceanic_crystals", "iron_pillars"], "#0B1628", "#1E3A5C", "#38485A", "#4CC9F0", "stone_awakening", "COOO-BAAL!! Blue mineral veins gleam as Cobalion stands guard beneath the fissure!", "storm_glass_caverns", "swords_of_justice"),
    "terrakion": entry("Victory Road — Trial Chamber", "ruined_pillars", ["sandstone_columns", "basalt_pillars"], "#261810", "#6B4228", "#6C523E", "#E8A858", "stone_awakening", "TERRR-AAAK!! Canyon dust trembles beneath the weathered stone arches!", "obsidian_badlands", "swords_of_justice"),
    "virizion": entry("Pinwheel Forest — Rumination Field", "floating_islands", ["ancient_ferns", "glowing_moss"], "#0E2A1A", "#387C48", "#3E623C", "#78FF88", "emerald_dive", "VIII-RIIZ!! Sunlit emerald leaves swirl around the mossy woodland clearing!", "amber_canopy", "swords_of_justice"),
    "tornadus": entry("Abundant Shrine — Cyclone Peak", "ruined_pillars", ["wooden_shrine", "storm_clouds"], "#0A221C", "#246652", "#425C52", "#72FFAA", "emerald_dive", "TOOOR-NAAH!! Howling emerald-white gales spiral around the mountain shrine!", "drakeperch_spire", "forces_of_nature"),
    "thundurus": entry("Abundant Shrine — Thunder Peak", "ruined_pillars", ["wooden_shrine", "lightning_rods"], "#0A142C", "#1E3A74", "#384664", "#63E2FF", "thunder_strike", "THUUN-DOOOR!! Forked azure lightning splits the storm clouds above the shrine!", "storm_glass_caverns", "forces_of_nature"),
    "landorus": entry("Abundant Shrine", "ruined_pillars", ["wooden_shrine", "golden_lanterns"], "#1C2816", "#627A3E", "#526842", "#FFD166", "plate_pillar", "LAAAN-DOOOR!! Golden harvest winds whirl around the moss-draped stone shrine!", "amber_canopy", "forces_of_nature"),
    "keldeo": entry("Ballimere Lake — Moor of Icirrus", "cavern_pier", ["aurora_rings", "glowing_moss"], "#0D243C", "#2E6A94", "#4A6678", "#72E8FF", "tidal_breach", "KEEL-DEOO!! Silver mist parts across Ballimere Lake as Keldeo strides onto the stone islet!", "coastal_lagoon", "swords_of_justice"),
    "meloetta": entry("Castelia Musical Stage", "throne_hall", ["golden_lanterns", "aurora_rings"], "#220A14", "#6C2438", "#6C3E32", "#FFE066", "starfall_phase", "Laa-laa-laaa! Golden footlights flare as Meloetta takes center stage in a ribbon of melody!", "worldhearth_observatory", "meloetta"),
    "genesect": entry("P2 Laboratory — Unova", "throne_hall", ["iron_pillars", "tesla_coils"], "#0A1220", "#1C324C", "#384658", "#66E6FF", "thunder_strike", "KRR-ZAAK!! Containment lasers power down inside P2 Laboratory as Genesect charges its cannon!", "storm_glass_caverns", "genesect"),
    "reshiram": entry("Dragonspiral Tower — Blazing Summit", "throne_hall", ["stained_glass_arches", "light_stone_pedestal"], "#1A1A2E", "#4A4E69", "#E5E5E5", "#FFD166", "stone_awakening", "GOGYAAAOOH!! Blazing white-gold flames erupt across Dragonspiral Summit as Reshiram awakens!", "drakeperch_spire", "tao_trio"),
    "zekrom": entry("Dragonspiral Tower — Thunder Summit", "throne_hall", ["stained_glass_arches", "dark_stone_pedestal"], "#0B090A", "#161A1D", "#2B2D42", "#4CC9F0", "stone_awakening", "BZZZ-GYAAAH!! Dark thunderheads crackle with blue lightning across Dragonspiral Summit as Zekrom awakens!", "storm_glass_caverns", "tao_trio"),
    "kyurem": entry("Giant Chasm", "cavern_pier", ["ice_stalagmites", "meteor_crater_rim"], "#061529", "#1B3B6F", "#4A5759", "#90E0EF", "glacier_shatter", "GYAAAOOH!! A freezing mist engulfs the crater as Kyurem stalks forward!", "glacial_ridge", "kyurem"),

    # --- GEN 6 — KALOS ---
    "xerneas": entry("Team Flare Secret HQ — Life Vault", "throne_hall", ["crystal_tree", "glowing_moss"], "#081C2E", "#1C5C78", "#2B4658", "#62F2FF", "plate_pillar", "Radiant rainbow-cyan life light surges across the underground vault as Xerneas awakens!", "amber_canopy", "aura_trio"),
    "yveltal": entry("Team Flare Secret HQ — Destruction Vault", "throne_hall", ["crimson_pillars", "shadow_mist"], "#1A050A", "#5C0E22", "#28181E", "#FF385C", "void_swoop", "GYAAAH!! The crimson cocoon splits wide across the subterranean reactor chamber!", "obsidian_badlands", "aura_trio"),
    "zygarde": entry("Terminus Cave — Deepest Chamber", "cavern_pier", ["hex_crystals", "obsidian_spires"], "#081C15", "#1B4332", "#2D3A3A", "#70E000", "plate_pillar", "Glowing emerald hexagonal veins pulse as Zygarde assembles in Terminus Cave!", "obsidian_badlands", "aura_trio"),
    "diancie": entry("Reflection Cave — Crystal Sanctum", "cavern_pier", ["pink_diamond_spires", "prism_obelisks"], "#22122A", "#68367A", "#6E5678", "#FF9AD6", "prism_drain", "KRRING-SHHH! Prismatic pink diamond light refracts across Reflection Cave!", "worldhearth_observatory", "aura_trio"),
    "hoopa": entry("Desert Ring Ruins", "ruined_pillars", ["sandstone_columns", "golden_light_pillars"], "#2A1808", "#88521A", "#98744A", "#FFD648", "space_tear", "AHAHAHA! Hoopa! Spinning golden rings tear open violet portals above the sandstone ruins!", "obsidian_badlands", "hoopa"),
    "volcanion": entry("Steaming Geyser Caldera", "cavern_pier", ["magma_braziers", "waterfall_pillars"], "#1E1418", "#5E322C", "#4E4242", "#7AE8FF", "magma_breach", "VOOOL-KAAAN!! Billowing clouds of superheated steam erupt from the volcanic geyser basin!", "volcanic_caldera", "volcanion"),

    # --- GEN 7 — ALOLA ---
    "tapu_koko": entry("Ruins of Conflict — Melemele", "ruined_pillars", ["golden_lanterns", "storm_braziers"], "#1E1A0E", "#6E541A", "#5E5242", "#FFD166", "thunder_strike", "KO-KOOO!! Crackling yellow-gold totem braziers ignite across the Ruins of Conflict!", "storm_glass_caverns", "tapu_guardians"),
    "tapu_lele": entry("Ruins of Life — Akala", "ruined_pillars", ["gracidea_blossoms", "psychic_crystals"], "#261224", "#7C366C", "#665260", "#FF8CD2", "starfall_phase", "LE-LEEE!! Pink blossoms and glowing psychic pollen drift across the coastal shrine!", "amber_canopy", "tapu_guardians"),
    "tapu_bulu": entry("Ruins of Abundance — Ula'ula", "ruined_pillars", ["sandstone_columns", "ancient_ferns"], "#2A180C", "#884E22", "#7C5E3E", "#FFAE42", "stone_awakening", "BU-LUUU!! Sun-baked oasis pillars rumble beneath swirling desert sands!", "obsidian_badlands", "tapu_guardians"),
    "tapu_fini": entry("Ruins of Hope — Poni", "cavern_pier", ["aurora_rings", "mist_braziers"], "#0B162C", "#244C7E", "#425B76", "#88E2FF", "tidal_breach", "FI-NIII... Pale blue mist curls over the shimmering coastal tide pools!", "coastal_lagoon", "tapu_guardians"),
    "solgaleo": entry("Altar of the Sunne — Poni Island", "ruined_pillars", ["sun_disk_obelisk", "golden_light_pillars"], "#3C2008", "#C8781C", "#B89868", "#FFE066", "plate_pillar", "RAWR-SOOOL!! Blazing daylight pours through the Ultra Wormhole above the Altar of the Sunne!", "drakeperch_spire", "solgaleo_lunala"),
    "lunala": entry("Altar of the Moone — Poni Island", "ruined_pillars", ["lunar_arch", "star_pillars"], "#060920", "#1E2662", "#4C4E72", "#B888FF", "void_swoop", "MOOO-NAAA!! Deep indigo starlight streams down from the crescent rift over Poni Island!", "worldhearth_observatory", "solgaleo_lunala"),
    "necrozma": entry("Megalo Tower Summit — Ultra Megalopolis", "glass_staircase", ["prism_obelisks", "dark_void_rings"], "#05050A", "#141428", "#1F2041", "#FFF4B8", "prism_drain", "KRRSHH-AAAH!! Blinding golden-white prism beams fracture the light-drained sky!", "worldhearth_observatory", "necrozma"),
    "type_null": entry("Aether Paradise — Conservation Lab", "throne_hall", ["prism_obelisks", "tesla_coils"], "#1E2E44", "#6888A8", "#CFD8E6", "#66ECFF", "thunder_strike", "Grrk-KRRK!! The heavy control mask rattles inside Aether Conservation Lab as Type: Null awakens!", "storm_glass_caverns", "aether_lab"),
    "silvally": entry("Aether Paradise — RKS Observation Bay", "throne_hall", ["prism_obelisks", "golden_light_pillars"], "#203048", "#7498BC", "#DCE4F0", "#FFE268", "plate_pillar", "SIIIL-VAAAL!! Shattering its limiter mask, Silvally's RKS System blazes across the white-gold lab!", "worldhearth_observatory", "aether_lab"),
    "cosmog": entry("Lake of the Sunne — Starlight Pool", "cavern_pier", ["lunar_arch", "star_pillars"], "#080E2A", "#22346E", "#444E82", "#A8E6FF", "starfall_phase", "Pew! A tiny nebula cloud giggles over the starlit mirror-pool of the Lake of the Sunne & Moone!", "worldhearth_observatory", "solgaleo_lunala"),
    "cosmoem": entry("Lake of the Moone — Crescent Altar", "cavern_pier", ["lunar_arch", "star_pillars"], "#0A1030", "#2A3678", "#4A5288", "#FFE278", "plate_pillar", "Vmmm... Ancient cosmic gravity hums over the crescent lake as Cosmoem hovers in golden starlight!", "worldhearth_observatory", "solgaleo_lunala"),
    "magearna": entry("Clockwork Antique Workshop", "throne_hall", ["time_gears", "golden_lanterns"], "#26160C", "#784C28", "#745036", "#FF9AD0", "starfall_phase", "Kling-klang! Interlocking brass gears chime warmly as Magearna's Soul-Heart glows pink-gold!", "worldhearth_observatory", "magearna"),
    "meltan": entry("Ancient Foundry — Mystery Box Sanctum", "ruined_pillars", ["iron_pillars", "magma_braziers"], "#22180E", "#6E4A24", "#54565E", "#FFD24C", "stone_awakening", "Meeel-tan! Liquid silver ripples around molten gold crucibles as Meltan peeks from the Mystery Box!", "volcanic_caldera", "ancient_foundry"),
    "melmetal": entry("Ancient Foundry — Molten Crucible Hall", "ruined_pillars", ["iron_pillars", "magma_braziers"], "#261A0E", "#7C5226", "#585C66", "#FFE066", "stone_awakening", "MEEL-METAAAL!! Thousands of hex-nuts fuse in a thunderous flash as Melmetal shakes the ancient forge!", "volcanic_caldera", "ancient_foundry"),
    "marshadow": entry("Shadowed Alolan Dojo Courtyard", "ruined_pillars", ["shadow_mist", "golden_lanterns"], "#080A1C", "#1E284C", "#3E465E", "#5CF2BA", "void_swoop", "SHAAA-DOOW... A pair of glowing emerald eyes steps cleanly out of your own moonlit shadow!", "obsidian_badlands", "marshadow"),
    "zeraora": entry("Lightning-Scarred Canyon Peak", "narrow_bridge", ["lightning_rods", "basalt_pillars"], "#24140A", "#6C3C1E", "#6E4836", "#66F2FF", "thunder_strike", "ZERR-AAOR!! Twin arcs of cyan-gold plasma thunder down the storm-carved canyon!", "storm_glass_caverns", "zeraora"),
    # --- GEN 7 — ULTRA BEASTS (ULTRA SPACE WILDS) ---
    "nihilego": entry("Ultra Deep Sea — Crystal Reef", "cavern_pier", ["psychic_crystals", "aurora_rings"], "#051428", "#164A72", "#285878", "#8CF6FF", "ultra_wormhole", "BZZ-SHRRII... Bioluminescent jellyfish spires chime as UB-01 Symbiont drifts down!", "coastal_lagoon", "ultra_beast"),
    "buzzwole": entry("Ultra Jungle — Primeval Canopy", "floating_islands", ["ancient_ferns", "glowing_moss"], "#0E2414", "#2E6A30", "#46683C", "#FF6B5A", "ultra_wormhole", "BZZZ-WHOOAA!! Alien emerald vines tremble as UB-02 Absorption flexes beneath the amber sky!", "amber_canopy", "ultra_beast"),
    "pheromosa": entry("Ultra Desert — Quartz Spires", "narrow_bridge", ["prism_obelisks", "aurora_rings"], "#1E283A", "#7892B2", "#C8D0DE", "#A6F0FF", "ultra_wormhole", "SHIII-RAAH! Blinding white crystal dunes shimmer as UB-02 Beauty glides across the mirage!", "obsidian_badlands", "ultra_beast"),
    "xurkitree": entry("Ultra Plant — Voltage Forest", "throne_hall", ["tesla_coils", "storm_glass_shards"], "#060C1E", "#142A54", "#242C3E", "#62D8FF", "thunder_strike", "ZRRRT-KRRR!! Colossal live-wire pylons arc with high voltage as UB-03 Lighting emerges!", "storm_glass_caverns", "ultra_beast"),
    "celesteela": entry("Ultra Crater — Basalt Launch Basin", "narrow_bridge", ["obsidian_spires", "magma_geysers"], "#24100A", "#742E16", "#4A362E", "#FF8C42", "magma_breach", "WHOOOOSH-KRR!! Twin bamboo-rocket thrusters ignite the charred launch crater for UB-04 Blaster!", "volcanic_caldera", "ultra_beast"),
    "kartana": entry("Ultra Forest — Origami Zen Grove", "floating_islands", ["ancient_ferns", "wooden_shrine"], "#122618", "#487452", "#AEB4A2", "#78FF9E", "emerald_dive", "SHING-KRR!! Razor-sharp origami leaves slice the mist as UB-04 Blade lands on the raked sand!", "amber_canopy", "ultra_beast"),
    "guzzlord": entry("Ultra Ruin — Shattered Metropolis", "ruined_pillars", ["iron_pillars", "shadow_mist"], "#1A120A", "#56381C", "#3E3C38", "#FFAE38", "void_swoop", "GGGRRR-AAAOOH!! Cracked concrete towers groan under amber dusk as UB-05 Glutton awakens!", "obsidian_badlands", "ultra_beast"),
    "stakataka": entry("Poni Grove — Volcanic Clearing", "ruined_pillars", ["basalt_pillars", "ancient_ferns"], "#1C1824", "#5C4456", "#6A5C50", "#FFAE62", "stone_awakening", "KRR-KLANG!! Hundreds of glowing eyes open across the living stone monolith in Poni Grove!", "obsidian_badlands", "ultra_beast"),
    "blacephalon": entry("Poni Grove — Starburst Clearing", "ruined_pillars", ["aurora_rings", "ancient_ferns"], "#1E0E2A", "#68286E", "#62525E", "#FF6CE2", "starfall_phase", "POP-KRAAACK!! Neon fireworks burst beneath the Ultra Wormhole as UB Burst pirouettes in!", "worldhearth_observatory", "ultra_beast"),
    "poipole": entry("Ultra Megalopolis Spire — Neon Terrace", "glass_staircase", ["prism_obelisks", "dark_void_rings"], "#120828", "#3E186C", "#2A2444", "#E268FF", "ultra_wormhole", "Piii-pooo!! Playful neon-violet plasma sparks dance along Ultra Megalopolis Spire!", "worldhearth_observatory", "ultra_beast"),
    "naganadel": entry("Ultra Megalopolis Spire — Apex Nexus", "glass_staircase", ["prism_obelisks", "dark_void_rings"], "#16062A", "#4A1272", "#281E44", "#FF5CE6", "ultra_wormhole", "NAA-GAAAN!! High-voltage venom light surges around the skyscraper spire as UB Stinger swoops down!", "worldhearth_observatory", "ultra_beast"),

    # --- GEN 8 — GALAR & HISUI ---
    "zacian": entry("Slumbering Weald Shrine — Sword", "floating_islands", ["ancient_ferns", "glowing_moss"], "#0E1C2E", "#2C4E6C", "#486056", "#66E6FF", "emerald_dive", "AWWOOOH!! Silver-blue woodland mist parts around the mossy shrine as Zacian raises its blade!", "amber_canopy", "hero_duo"),
    "zamazenta": entry("Slumbering Weald Shrine — Shield", "floating_islands", ["ancient_ferns", "glowing_moss"], "#1E1022", "#522C4A", "#4A5658", "#FF6688", "stone_awakening", "GRROOOH!! Ancient oaks tremble in the mist as Zamazenta plants its golden shield!", "amber_canopy", "hero_duo"),
    "eternatus": entry("Hammerlocke Energy Plant — Tower Summit", "throne_hall", ["galar_reactors", "crimson_lightning"], "#14051A", "#4A0E4E", "#221E22", "#FF006E", "void_swoop", "SKREEE-OOOH!! A swirling crimson-magenta Dynamax storm cracks open the tower summit!", "storm_glass_caverns", "eternatus"),
    "kubfu": entry("Tower of Waters — Isle of Armor", "ruined_pillars", ["pagoda_eaves", "aurora_rings"], "#0B1E34", "#245A84", "#566A7E", "#72D8FF", "tidal_breach", "KUUUB-FUU!! Coastal sea breeze ripples the Scroll of Waters as Kubfu bows for battle!", "coastal_lagoon", "isle_of_armor"),
    "urshifu": entry("Tower of Darkness — Isle of Armor", "ruined_pillars", ["pagoda_eaves", "shadow_mist"], "#16081C", "#48183A", "#4A3A48", "#FF4E82", "void_swoop", "UURR-SHIIF!! The Scroll of Darkness unfurls in twilight wind as Urshifu assumes its fighting stance!", "obsidian_badlands", "isle_of_armor"),
    "zarude": entry("Forest of Focus — Isle of Armor", "floating_islands", ["ancient_ferns", "glowing_moss"], "#0C2214", "#2E6A3A", "#486846", "#78FF88", "emerald_dive", "ZAAA-RUUDE!! Emerald vines whip down from the sun-dappled canopy of the Forest of Focus!", "amber_canopy", "isle_of_armor"),
    "regieleki": entry("Split-Decision Ruins — Volt Chamber", "throne_hall", ["tesla_coils", "braille_monoliths"], "#161408", "#4A4212", "#3A3C48", "#FFE638", "thunder_strike", "ZRR-ELEKIII!! Neon-yellow floor dots ignite in blinding high-voltage arcs!", "storm_glass_caverns", "regi_trio"),
    "regidrago": entry("Split-Decision Ruins — Draco Chamber", "throne_hall", ["crimson_pillars", "braille_monoliths"], "#1A060C", "#541224", "#362830", "#FF3860", "void_swoop", "DRAA-GOOO!! Crimson-black dragon energy pulses across the ancient floor pattern!", "drakeperch_spire", "regi_trio"),
    "glastrier": entry("Crown Shrine — Glacial Summit", "ruined_pillars", ["ice_stalagmites", "frozen_throne_pillars"], "#0B1E36", "#2B5B8C", "#8CC4E2", "#9EEEFF", "glacier_shatter", "NEEEIGH-BRRR!! Sub-zero blizzard mist sweeps across the royal banners of Crown Shrine!", "glacial_ridge", "crown_tundra"),
    "spectrier": entry("Crown Shrine — Spectral Summit", "ruined_pillars", ["shadow_mist", "obsidian_columns"], "#0A061A", "#2C1454", "#3E3454", "#C878FF", "void_swoop", "WOOO-NEEIGH!! Eerie violet spectral fog envelops the snow-swept mountaintop temple!", "obsidian_badlands", "crown_tundra"),
    "calyrex": entry("Crown Shrine — Royal Summit", "ruined_pillars", ["golden_light_pillars", "ice_stalagmites"], "#0D2034", "#366884", "#82A8BC", "#88FFAA", "plate_pillar", "HARK!! Ancient emerald-gold sovereign light crowns the mountaintop temple!", "glacial_ridge", "crown_tundra"),
    "enamorus": entry("Scarlet Bog — Crimson Mirelands", "cavern_pier", ["dead_twisted_trees", "cherry_petals"], "#2A0E18", "#7A2E44", "#5C363C", "#FF9AD2", "starfall_phase", "ENAA-MOOOR!! Swirling spring-pink wind petals dance over the scarlet mireland pools!", "amber_canopy", "forces_of_nature"),

    # --- GEN 9 — PALDEA & KITAKAMI ---
    "wo_chien": entry("Grasswither Shrine — Paldea", "ruined_pillars", ["ancient_ferns", "dead_twisted_trees"], "#0B1E14", "#284E32", "#3A4A38", "#92E858", "void_swoop", "KRR-SHHAA!! Glowing emerald-purple stakes shatter as Wo-Chien rises from the mossy cliff!", "amber_canopy", "ruinous_quartet"),
    "chien_pao": entry("Icerend Shrine — Paldea", "ruined_pillars", ["ice_stalagmites", "frost_crystals"], "#081C34", "#245484", "#88B8D8", "#88F0FF", "glacier_shatter", "SHRR-KAAAW!! Crystalline ice stakes fracture in a howling mountain blizzard!", "glacial_ridge", "ruinous_quartet"),
    "ting_lu": entry("Groundblight Shrine — Paldea", "ruined_pillars", ["sandstone_columns", "basalt_pillars"], "#22160C", "#664020", "#5C4634", "#E6A856", "stone_awakening", "THOOM-GRRR!! The canyon cliff shrine fissures beneath Ting-Lu's ancient vessel!", "obsidian_badlands", "ruinous_quartet"),
    "chi_yu": entry("Firescourge Shrine — Paldea", "ruined_pillars", ["magma_braziers", "obsidian_spires"], "#240A06", "#782410", "#3E2620", "#FF7424", "magma_breach", "FSHHH-KRRR!! Blue-orange spirit flames erupt across the waterfall-cliff basalt shrine!", "volcanic_caldera", "ruinous_quartet"),
    "koraidon": entry("Area Zero Lab — Primal Cavern", "narrow_bridge", ["tera_crystals", "ancient_ferns"], "#1C1427", "#483C54", "#645658", "#FF5E36", "magma_breach", "AGIAS!! Shafts of crater sunlight strike the crystal-lined cavern as Koraidon roars!", "volcanic_caldera", "koraidon_miraidon"),
    "miraidon": entry("Area Zero Lab — Future Cavern", "glass_staircase", ["tera_crystals", "tesla_coils"], "#0B132B", "#1E2C52", "#445A76", "#63E2FF", "thunder_strike", "AGIAS!! Neon lightning arcs across the Tera-crystal observation deck as Miraidon descends!", "storm_glass_caverns", "koraidon_miraidon"),
    "ogerpon": entry("Dreaded Den — Oni Mountain", "cavern_pier", ["oni_mask_lanterns", "glowing_moss"], "#24120C", "#7C3E22", "#5C4838", "#FF9A44", "emerald_dive", "POOO-NYOOO!! Warm Kitakami sunset light filters into the mossy mountain cavern!", "amber_canopy", "ogerpon"),
    "okidogi": entry("Loyalty Plaza — Oni Shrine Courtyard", "ruined_pillars", ["wooden_shrine", "oni_mask_lanterns"], "#1C1422", "#5C3644", "#665E58", "#C868FF", "stone_awakening", "DOOOG-GIII!! Glowing violet Toxic Chains rattle across Loyalty Plaza as Okidogi steps forward!", "obsidian_badlands", "loyal_three"),
    "munkidori": entry("Loyalty Plaza — Wisteria Torii Terrace", "ruined_pillars", ["wooden_shrine", "oni_mask_lanterns"], "#141028", "#4A2E66", "#5E5A68", "#D472FF", "psychic_levitate", "KIII-DORII!! Psychic violet ripples distort the autumn air around Loyalty Plaza's torii gate!", "worldhearth_observatory", "loyal_three"),
    "fezandipiti": entry("Loyalty Plaza — Crimson Maple Overlook", "ruined_pillars", ["wooden_shrine", "oni_mask_lanterns"], "#220E24", "#6A2A58", "#645662", "#FF7CE2", "starfall_phase", "FEZZ-AAAN!! Iridescent toxic-violet feathers flutter down between Kitakami's crimson maples!", "amber_canopy", "loyal_three"),
    "pecharunt": entry("Oni Mountain — Mochi Sanctum", "ruined_pillars", ["oni_mask_lanterns", "shadow_mist"], "#160624", "#4E1468", "#44364C", "#EA68FF", "void_swoop", "Kiii-hiii-hiii! Eerie purple mochi mist coils over Oni Mountain as Pecharunt splits its shell!", "obsidian_badlands", "loyal_three"),
    "walking_wake": entry("Area Zero Crater — Primeval Basin", "cavern_pier", ["tera_crystals", "ancient_ferns"], "#0E2434", "#2E6A7C", "#5E7278", "#66F0FF", "tidal_breach", "WAAA-KIIING!! Ancient hydro-steam erupts across Area Zero's sunlit crater floor!", "coastal_lagoon", "koraidon_miraidon"),
    "iron_leaves": entry("Area Zero Crater — Cybernetic Glade", "glass_staircase", ["tera_crystals", "prism_obelisks"], "#0A2226", "#226468", "#506E72", "#72FFAE", "emerald_dive", "BZZ-SHING!! Holographic emerald psyblades ignite beneath Area Zero's Tera-crystal cliffs!", "amber_canopy", "koraidon_miraidon"),
    "gouging_fire": entry("Area Zero Crater — Sunlit Caldera Floor", "narrow_bridge", ["tera_crystals", "magma_braziers"], "#28140C", "#7C3E1E", "#6E584E", "#FF8638", "magma_breach", "GRROO-FLAAARE!! Primeval volcanic crests blaze with molten light in the Area Zero valley!", "volcanic_caldera", "koraidon_miraidon"),
    "raging_bolt": entry("Area Zero Crater — Thunder Rim", "ruined_pillars", ["tera_crystals", "lightning_rods"], "#1C180E", "#66521E", "#665E4A", "#FFE452", "thunder_strike", "KRR-BOOOM!! A towering storm-cloud mane unleashes prehistoric thunder over Area Zero!", "storm_glass_caverns", "koraidon_miraidon"),
    "iron_boulder": entry("Area Zero Crater — Tachyon Ridge", "narrow_bridge", ["tera_crystals", "prism_obelisks"], "#1A1628", "#4C3E6E", "#62586A", "#FF9A52", "stone_awakening", "VRRR-THOOM!! Radiant energy horns deploy as Iron Boulder locks onto target in Area Zero!", "obsidian_badlands", "koraidon_miraidon"),
    "iron_crown": entry("Area Zero Crater — Prism Overlook", "glass_staircase", ["tera_crystals", "prism_obelisks"], "#0A1830", "#1E4C7A", "#4E667C", "#78ECFF", "prism_drain", "ZRR-TACHYON!! Twin cobalt-cyan laser blades gleam beneath Area Zero's towering crystal spires!", "storm_glass_caverns", "koraidon_miraidon"),
    "terapagos": entry("Area Zero Underdepths — Crystal Abyss", "glass_staircase", ["tera_crystals", "prism_obelisks"], "#06182C", "#165486", "#427092", "#72F4FF", "prism_drain", "TERAAA!! Colossal hexagonal Tera-crystal spires refract rainbow light over the crystal abyss!", "worldhearth_observatory", "terapagos"),

    # --- AMBER EPOCH ORIGINALS & EXCLUSIVE ANOMALIES ---
    "fulguiraptor": entry("Sparkcrag Storm-Glass Spire", "narrow_bridge", ["storm_glass_shards", "lightning_rods"], "#0E1428", "#2B3A67", "#3D405B", "#FFD166", "thunder_strike", "SKRAAK-ZAP!! Fulguiraptor streaks down the storm-glass spire!", "storm_glass_caverns", "amber_epoch_apex"),
    "pyrotitan": entry("Worldhearth Mantle Crucible", "throne_hall", ["obsidian_spires", "magma_braziers"], "#240505", "#7A1C12", "#3D1E1E", "#FF6424", "magma_breach", "PYROOO-TAAAN!! Basalt plates heave apart as Pyrotitan ignites the caldera floor!", "volcanic_caldera", "amber_epoch_apex"),
    "zephyrodon": entry("Geyserwind Sky-Spine Perch", "ruined_pillars", ["draconid_columns", "storm_clouds"], "#06221C", "#166254", "#324E56", "#38E698", "emerald_dive", "ZEPP-ROOOAH!! Thermal jetstreams part as Zephyrodon dives onto the Sky-Spine!", "drakeperch_spire", "amber_epoch_apex"),
    "kretaclaw": entry("Ochrebasin Tectonic Fault", "ruined_pillars", ["basalt_pillars", "obsidian_spires"], "#24160B", "#664020", "#5C4838", "#FFA838", "magma_breach", "KREEE-TAAAK!! Razor fossil claws gouge glowing fault lines across the stone!", "obsidian_badlands", "amber_epoch_apex"),
    "glaciopleur": entry("Frosthearth Permafrost Trench", "cavern_pier", ["ice_stalagmites", "frozen_waterfall"], "#061932", "#1A4D78", "#8FCBE2", "#66EAFF", "glacier_shatter", "GLAA-CIOOOH!! Ancient sea-ice fractures as Glaciopleur breaches the trench!", "glacial_ridge", "amber_epoch_apex"),
    "mireloth": entry("Bogstilt Tar-Amber Hollow", "cavern_pier", ["dead_twisted_trees", "glowing_moss"], "#0E1A12", "#2C4832", "#3A4434", "#88E25A", "void_swoop", "MIIIR-LOOOTH... Ancient peat bubbles upward in glowing resin!", "amber_canopy", "amber_epoch_apex"),
    "sylvasaur": entry("Fernhollow Elder Canopy Heart", "floating_islands", ["ancient_ferns", "crystal_tree"], "#0B2418", "#286442", "#405E3E", "#68FF88", "plate_pillar", "SYLL-VAAAH!! Ancient cycad fronds bloom in golden pollen as Sylvasaur awakens!", "amber_canopy", "amber_epoch_apex"),
    "bronzolith": entry("Ashcradle First-Accord Foundry", "throne_hall", ["iron_pillars", "time_gears"], "#1C1410", "#543822", "#56483C", "#F4B44C", "stone_awakening", "KLANG-BROOON!! Carved bronze colossus plates grind awake inside the Foundry!", "volcanic_caldera", "amber_epoch_apex"),
    "aetherwing": entry("Drakeperch Stratosphere Altar", "floating_islands", ["star_pillars", "aurora_rings"], "#0B1B36", "#26548A", "#56708E", "#74EAFF", "emerald_dive", "AEE-THERRR!! Shimmering aurora pinions slice the stratosphere!", "drakeperch_spire", "amber_epoch_apex"),
    "ochregeist": entry("Obsidian Ossuary Spirit Gallery", "floating_islands", ["void_monoliths", "shadow_mist"], "#10081B", "#341C44", "#3E3248", "#C878FF", "void_swoop", "OOCHRE-GEEEIST... Spectral amber wisps coalesce beneath ancient ribcages!", "worldhearth_observatory", "amber_epoch_apex"),
    "ambrix": entry("Primeval Resin Prism Vault", "glass_staircase", ["prism_obelisks", "golden_light_pillars"], "#221608", "#6C4616", "#8C6E3E", "#FFD850", "prism_drain", "AAM-BRIIIX!! Million-year-old sunlight refracts through golden resin!", "volcanic_caldera", "amber_epoch_apex"),
    "chicxulux": entry("K-Pg Astral Crater Rim", "floating_islands", ["black_triangle_monolith", "dark_void_rings"], "#0C0618", "#301446", "#382A46", "#FF5490", "space_tear", "CHIIIC-XUUU!! Starlight bends into a blazing impact ring overhead!", "worldhearth_observatory", "amber_epoch_apex"),
    "accordia": entry("Grand Accord Axis Sanctum", "glass_staircase", ["orbiting_plates", "golden_light_pillars"], "#161830", "#4A4878", "#B8B2A8", "#FFE678", "plate_pillar", "ACCORD-IAAA!! All three Mesozoic eras harmonize in golden light!", "worldhearth_observatory", "accordia"),
    "ignition_fossil": entry("Triassic Worldhearth Ignition Vein", "throne_hall", ["obsidian_spires", "magma_geysers"], "#280B06", "#78240E", "#482822", "#FF6E24", "magma_breach", "KRA-VOOOM!! Triassic amber cracks open in molten primordial fire!", "volcanic_caldera", "fossil_trio"),
    "conduit_fossil": entry("Jurassic Storm-Glass Conduit Spire", "narrow_bridge", ["storm_glass_shards", "tesla_coils"], "#0C1830", "#224876", "#46586C", "#5CE8FF", "thunder_strike", "ZRR-KAAAK!! Jurassic storm-glass pylons overload with blinding voltage!", "storm_glass_caverns", "fossil_trio"),
    "extinction_fossil": entry("Cretaceous K-Pg Impact Caldera", "floating_islands", ["black_triangle_monolith", "obsidian_spires"], "#14081E", "#44163A", "#3E2A3C", "#FF4C68", "void_swoop", "GRRAAA-KPG!! Meteoric shockwaves shatter the basalt rim!", "obsidian_badlands", "fossil_trio"),
    "shadow_lugia": entry("Citadark Abyss", "cavern_pier", ["shadow_mist", "obsidian_spires"], "#080412", "#240046", "#161224", "#9D4EDD", "void_swoop", "GYAAAS!! Dark aura surges across the abyss as XD001 descends!", "coastal_lagoon", "shadow_anomaly"),
    "shadow_ho_oh": entry("Eclipse Bell Tower", "pagoda_roof", ["pagoda_eaves", "shadow_mist"], "#1A0812", "#4A0E2E", "#24161A", "#FF4D6D", "void_swoop", "SHAAAOOH!! Violet-gold embers rain over the ruined pagoda!", "volcanic_caldera", "shadow_anomaly"),
    "primal_dialga": entry("Temporal Tower Pinnacle", "ruined_pillars", ["broken_marble_columns", "time_gears"], "#140A05", "#4A1C0A", "#2B2118", "#FF7B00", "time_freeze", "ROAR OF TIME!! The fractured tower groans as Primal Dialga awakens!", "worldhearth_observatory", "primal_dialga"),
    "armored_mewtwo": entry("New Island Suppressor Chamber", "throne_hall", ["iron_pillars", "tesla_coils"], "#0C101E", "#263250", "#465066", "#63E2FF", "psychic_levitate", "Suppressor relays online... Armored Mewtwo steps out of the beam!", "worldhearth_observatory", "mewtwo"),
    "crystal_onix": entry("Sunburst Island Glass Cavern", "cavern_pier", ["ice_stalagmites", "prism_obelisks"], "#0E2034", "#2A6288", "#8CC4DA", "#8CF4FF", "glacier_shatter", "KRING-KRAAASH!! Translucent quartz scales chime across the cavern!", "coastal_lagoon", "crystal_anomaly"),
}

TYPE_FALLBACK = {
    "fire":     ("Caldera Rift Sanctum", "narrow_bridge", ["obsidian_spires", "magma_braziers"], "#240505", "#7A1C12", "#3D1E1E", "#FF7B00", "magma_breach", "volcanic_caldera"),
    "water":    ("Abyssal Tide Sanctum", "cavern_pier", ["waterfall_pillars", "whirlpool_rings"], "#020A1C", "#0D2B52", "#1B3B5A", "#48CAE4", "tidal_breach", "coastal_lagoon"),
    "electric": ("Storm-Glass Chasm", "narrow_bridge", ["storm_glass_shards", "tesla_coils"], "#121420", "#2A2D43", "#4A4E69", "#FFD166", "thunder_strike", "storm_glass_caverns"),
    "ice":      ("Glacial Spire Sanctum", "cavern_pier", ["ice_stalagmites", "frozen_waterfall"], "#071E3D", "#1F4287", "#A8DADC", "#63E2FF", "glacier_shatter", "glacial_ridge"),
    "dragon":   ("Sky Altar Pinnacle", "ruined_pillars", ["draconid_columns", "storm_clouds"], "#041F1E", "#125E57", "#2F4858", "#72EFDD", "emerald_dive", "drakeperch_spire"),
    "flying":   ("Stratosphere Bridge", "ruined_pillars", ["draconid_columns", "storm_clouds"], "#0B2545", "#134074", "#4A5759", "#90E0EF", "emerald_dive", "drakeperch_spire"),
    "ghost":    ("Distorted Void Rift", "floating_islands", ["void_monoliths", "shadow_mist"], "#05081F", "#1B1040", "#24162B", "#E040FB", "void_swoop", "worldhearth_observatory"),
    "dark":     ("Umbral Abyss", "floating_islands", ["dead_twisted_trees", "shadow_mist"], "#04020A", "#140A26", "#1A1423", "#D90429", "void_swoop", "obsidian_badlands"),
    "psychic":  ("Astral Starfall Void", "floating_islands", ["psychic_crystals", "star_pillars"], "#0A0724", "#261447", "#2E294E", "#FF4D6D", "starfall_phase", "worldhearth_observatory"),
    "fairy":    ("Starlit Glade Sanctum", "floating_islands", ["crystal_tree", "glowing_moss"], "#140B29", "#3B1E54", "#344E41", "#FF8FA3", "starfall_phase", "amber_canopy"),
}

DEFAULT_FALLBACK = ("Primordial Amber Hall", "glass_staircase", ["orbiting_plates", "golden_light_pillars"], "#1F170A", "#5C4018", "#4A3B2C", "#FFD166", "plate_pillar", "worldhearth_observatory")


def load_json(p: Path):
    return json.loads(p.read_text(encoding="utf-8")) if p.exists() else {}


def main():
    domains = dict(CANON_OVERRIDES)
    discovered = []

    if POKEMON_DIR.exists():
        for p in sorted(POKEMON_DIR.glob("*.json")):
            d = load_json(p)
            sid = str(d.get("species_id") or p.stem).lower()
            bst = sum(d.get("base_stats", {}).values())
            if d.get("is_legendary") or d.get("is_mythical") or bst >= 600:
                discovered.append((sid, d))

    # Support both list and Amber Epoch dict schemas in original_legendaries.json
    orig = load_json(DATA_DIR / "original_legendaries.json")
    if isinstance(orig, list):
        for d in orig:
            if isinstance(d, dict) and "species_id" in d:
                discovered.append((d["species_id"].lower(), d))
    elif isinstance(orig, dict):
        for d in orig.get("preserved_story_fossil_legendaries", {}).get("entries", []):
            if isinstance(d, dict) and "species_id" in d:
                discovered.append((d["species_id"].lower(), d))
        for k, d in orig.get("legendaries", {}).items():
            if isinstance(d, dict):
                discovered.append((str(d.get("species_id", k)).lower(), d))
        for d in orig.get("canonical_static_encounters", []):
            if isinstance(d, dict) and d.get("species_id"):
                discovered.append((str(d["species_id"]).lower(), d))

    # Imported official species (all ported National Dex legendaries)
    imp = load_json(DATA_DIR / "imported_official_species.json")
    for k, d in (imp.get("species", {}) if isinstance(imp, dict) else {}).items():
        if not isinstance(d, dict):
            continue
        dx = int(d.get("dex_id", d.get("national_dex_id", 0)) or 0)
        if dx in CANON_LEGENDARY_DEX_IDS:
            discovered.append((k.lower(), d))

    # Chrono-Rift, Roaming, Ultra Beasts, Paradoxes, Anomalies & route portals
    cr = load_json(DATA_DIR / "chrono_rift_legendaries.json")
    tiers = cr.get("tiers", []) if isinstance(cr, dict) else []
    if isinstance(tiers, list):
        for t in tiers:
            for e in t.get("species", t.get("entries", t.get("legendaries", []))):
                if isinstance(e, dict):
                    discovered.append((str(e.get("species_id", e.get("id", ""))).lower(), e))
    elif isinstance(tiers, dict):
        for arr in tiers.values():
            for e in arr:
                if isinstance(e, dict):
                    discovered.append((str(e.get("species_id", e.get("id", ""))).lower(), e))

    for fname, list_key in [
        ("roaming_legendaries.json", "roamers"),
        ("ultra_beasts.json", "ultra_beasts"),
        ("ancient_paradox.json", "ancient_paradox"),
        ("exclusive_anomalies.json", "anomalies"),
    ]:
        obj = load_json(DATA_DIR / fname)
        if isinstance(obj, dict):
            for e in obj.get(list_key, []):
                if isinstance(e, dict) and e.get("species_id"):
                    discovered.append((str(e["species_id"]).lower(), e))

    routes = load_json(DATA_DIR / "route_encounters.json")
    if isinstance(routes, dict):
        for sid in routes.get("chrono_rift_portals", []):
            discovered.append((str(sid).lower(), {}))

    used_names = {v["domain_name"] for v in domains.values()}
    for sid, d in discovered:
        if not sid or sid in domains:
            continue
        types = [str(t).lower() for t in d.get("types", ["normal"])]
        fb = TYPE_FALLBACK.get(types[0] if types else "normal", DEFAULT_FALLBACK)
        display = str(d.get("display_name") or sid.replace("_", " ").title())
        dname = fb[0]
        if dname in used_names:
            dname = f"{fb[0]} — {display}"
        used_names.add(dname)
        domains[sid] = entry(
            dname, fb[1], list(fb[2]), fb[3], fb[4], fb[5], fb[6], fb[7],
            f"{display.upper()}!! The pocket domain trembles as {display} unveils its power!",
            fb[8],
        )

    OUT_PATH.write_text(json.dumps(domains, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Generated {len(domains)} canon legendary domains -> {OUT_PATH}")


if __name__ == "__main__":
    main()
