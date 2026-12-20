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
    480, 481, 482, 483, 484, 485, 486, 487, 488, 489, 490, 491, 492, 493,
    494, 638, 639, 640, 641, 642, 643, 644, 645, 646, 647, 648, 649,
    716, 717, 718, 719, 720, 721,
    772, 773, 785, 786, 787, 788, 789, 790, 791, 792, 793, 794, 795, 796,
    797, 798, 799, 800, 801, 802, 803, 804, 805, 806, 807, 808, 809,
    888, 889, 890, 891, 892, 893, 894, 895, 896, 897, 898, 905,
    1001, 1002, 1003, 1004, 1007, 1008, 1014, 1015, 1016, 1017, 1024, 1025,
}

# Explicit canon blueprints for Gen 1-9 + Amber Epoch Originals
CANON_OVERRIDES = {
    # --- GEN 1 ---
    "articuno": entry("Seafoam Islands", "cavern_pier", ["ice_stalagmites", "frozen_waterfall"], "#0B1D3A", "#2C5E8A", "#A8DADC", "#63E2FF", "glacier_shatter", "GYAAOO!! A blizzard crystallizes across the Seafoam cavern!", "glacial_ridge", "kanto_birds"),
    "zapdos": entry("Kanto Power Plant", "narrow_bridge", ["tesla_coils", "storm_glass_shards"], "#121420", "#2A2D43", "#4A4E69", "#FFD166", "thunder_strike", "GYAAOO!! High-voltage lightning arcs down the turbines!", "storm_glass_caverns", "kanto_birds"),
    "moltres": entry("Mt. Ember Summit", "narrow_bridge", ["magma_braziers", "obsidian_spires"], "#2B0B0B", "#7A1C12", "#3D1E1E", "#FF7B00", "magma_breach", "GYAAOO!! Blinding flames erupt from the caldera rim!", "volcanic_caldera", "kanto_birds"),
    "mewtwo": entry("Cerulean Cave", "cavern_pier", ["psychic_crystals", "floating_boulders"], "#140826", "#31124D", "#2E294E", "#E040FB", "psychic_levitate", "...You dare enter my domain? Show me your strength.", "worldhearth_observatory", "mewtwo"),
    "mew": entry("Faraway Island", "floating_islands", ["ancient_ferns", "glowing_moss"], "#0E2A24", "#2B6E57", "#3A5A40", "#FF8FA3", "starfall_phase", "Mew! A playful pink silhouette phases out of the canopy!", "amber_canopy", "mew"),

    # --- GEN 2 ---
    "raikou": entry("Burned Tower — Thunder Sanctum", "ruined_pillars", ["charred_beams", "lightning_rods"], "#171429", "#3B2F63", "#3D342E", "#FFD166", "thunder_strike", "RAAAI-KOU!! Thunderclouds crackle inside the charred sanctum!", "storm_glass_caverns", "johto_beasts"),
    "entei": entry("Burned Tower — Ember Sanctum", "ruined_pillars", ["charred_beams", "magma_braziers"], "#240C09", "#691E06", "#3D2B24", "#FF5400", "magma_breach", "GRROOOAR!! A volcano rumbles beneath the scorched floor!", "volcanic_caldera", "johto_beasts"),
    "suicune": entry("Burned Tower — Aurora Sanctum", "cavern_pier", ["charred_beams", "aurora_rings"], "#081C33", "#1D4E89", "#2A3D45", "#48CAE4", "tidal_breach", "SHIII-UUN!! A northern aurora ripples across the water!", "coastal_lagoon", "johto_beasts"),
    "lugia": entry("Whirl Islands Abyss", "cavern_pier", ["waterfall_pillars", "silver_foam"], "#030B1A", "#0D2B52", "#1B3B5A", "#90E0EF", "tidal_breach", "GYAAAS!! The roaring ocean parts as Lugia rises from the depths!", "coastal_lagoon", "lugia"),
    "ho_oh": entry("Bell Tower Summit", "pagoda_roof", ["pagoda_eaves", "autumn_maple_leaves"], "#2B1008", "#B5441C", "#5C2C16", "#FFD166", "plate_pillar", "SHAAAOOH!! Rainbow feathers rain down in blinding golden light!", "drakeperch_spire", "ho_oh"),
    "celebi": entry("Ilex Forest Shrine", "floating_islands", ["wooden_shrine", "ancient_ferns"], "#0A2416", "#2D6A4F", "#344E41", "#70E000", "time_freeze", "Biii-biii! Time ripples softly around the forest shrine!", "amber_canopy", "celebi"),

    # --- GEN 3 ---
    "regirock": entry("Desert Ruins", "ruined_pillars", ["braille_monoliths", "basalt_pillars"], "#2B1D0E", "#6C4A26", "#7F5539", "#C88A1E", "magma_breach", "UN UN UN... ZA-ZAAK! Ancient stone locks into place!", "obsidian_badlands", "regi_trio"),
    "regice": entry("Island Cave", "cavern_pier", ["braille_monoliths", "ice_stalagmites"], "#071E3D", "#1F4287", "#A8DADC", "#63E2FF", "glacier_shatter", "RE-GI-ICE... Sub-zero frost seals the chamber!", "glacial_ridge", "regi_trio"),
    "registeel": entry("Ancient Tomb", "ruined_pillars", ["braille_monoliths", "iron_pillars"], "#161925", "#2E3440", "#4C566A", "#C0C8D8", "thunder_strike", "RE-GI-STEEL... The metallic colossus awakens!", "storm_glass_caverns", "regi_trio"),
    "latias": entry("Southern Island — Crimson Lagoon", "narrow_bridge", ["aurora_rings", "glowing_moss"], "#2B1022", "#7A2E52", "#4E3A4A", "#FF8FA3", "starfall_phase", "KYAAA-TII!! Refracted crimson light shimmers as Latias swoops down!", "coastal_lagoon", "eon_duo"),
    "latios": entry("Southern Island — Azure Jetstream", "narrow_bridge", ["draconid_columns", "aurora_rings"], "#081C3A", "#1C4F8F", "#3B4F6B", "#63E2FF", "emerald_dive", "KOOO-SHAA!! Sonic rings echo across the azure horizon as Latios dives!", "coastal_lagoon", "eon_duo"),
    "kyogre": entry("Seafloor Cavern", "cavern_pier", ["submerged_pillars", "whirlpool_rings"], "#020A1C", "#003566", "#102A43", "#00B4D8", "tidal_breach", "GYAAAOOH!! Torrential rain and twin whirlpools erupt around the pier!", "coastal_lagoon", "weather_trio"),
    "groudon": entry("Cave of Origin — Magma Core", "narrow_bridge", ["obsidian_spires", "magma_geysers"], "#240505", "#80150A", "#331414", "#FFBE3B", "magma_breach", "GROOOOAAARRR!! The obsidian crust splits as Groudon rises from the magma!", "volcanic_caldera", "weather_trio"),
    "rayquaza": entry("Sky Pillar Summit", "ruined_pillars", ["draconid_columns", "storm_clouds"], "#041F1E", "#125E57", "#2F4858", "#72EFDD", "emerald_dive", "SKREEEE-AAAHH!! Emerald storm-winds tear the clouds apart as Rayquaza dives!", "drakeperch_spire", "rayquaza"),
    "jirachi": entry("Worldhearth Observatory", "floating_islands", ["bronze_astrolabe", "star_pillars"], "#05071F", "#1B1F5C", "#232946", "#FFE14D", "starfall_phase", "CHIII-RAAH!! Meteorite shards resonate as Jirachi descends from the stars!", "worldhearth_observatory", "jirachi"),
    "deoxys": entry("Birth Island", "floating_islands", ["black_triangle_monolith", "aurora_ribbons"], "#0B061A", "#2B1040", "#22223B", "#FF4D6D", "space_tear", "DEEE-OX-YS!! The strange triangle pulses and splits into DNA light!", "worldhearth_observatory", "deoxys"),

    # --- GEN 4 ---
    "uxie": entry("Acuity Cavern", "cavern_pier", ["psychic_crystals", "star_pillars"], "#101832", "#2C4272", "#4E5B7A", "#FFE14D", "psychic_levitate", "UUU-XEEE... Timeless knowledge ripples across Lake Acuity!", "glacial_ridge", "lake_trio"),
    "mesprit": entry("Verity Cavern", "cavern_pier", ["psychic_crystals", "glowing_moss"], "#22102C", "#542866", "#584664", "#FF8FA3", "starfall_phase", "MEE-SPRII! Warm ripples of emotion shimmer across Verity Cavern!", "coastal_lagoon", "lake_trio"),
    "azelf": entry("Valor Cavern", "cavern_pier", ["psychic_crystals", "aurora_rings"], "#0B1B36", "#1F4B88", "#3E5878", "#63E2FF", "psychic_levitate", "AAA-ZELLF!! Unyielding willpower charges the subterranean shrine!", "coastal_lagoon", "lake_trio"),
    "dialga": entry("Spear Pillar — Temporal Rift", "ruined_pillars", ["broken_marble_columns", "time_gears"], "#06112E", "#1C3F7A", "#3D405B", "#4CC9F0", "time_freeze", "GYGOGAGOH!! Floating dust freezes mid-air as time bends around Dialga!", "worldhearth_observatory", "dialga_palkia"),
    "palkia": entry("Spear Pillar — Spatial Rift", "ruined_pillars", ["broken_marble_columns", "space_fractures"], "#240621", "#6A1B5D", "#3D405B", "#FF8FA3", "space_tear", "GUGYAAAH!! Reality fractures into glowing pink rifts as Palkia steps through!", "worldhearth_observatory", "dialga_palkia"),
    "giratina": entry("Distortion World", "floating_islands", ["inverted_kelp_trees", "void_monoliths"], "#05081F", "#121C4D", "#4A2C2A", "#E63946", "void_swoop", "GIYGOGAGOHGWOOH!! A shadow tears open the void as Giratina swoops down!", "worldhearth_observatory", "giratina"),
    "heatran": entry("Stark Mountain Core", "narrow_bridge", ["magma_braziers", "iron_pillars"], "#240B08", "#6B1D14", "#3B2828", "#FF7B00", "magma_breach", "GWOOBOBO!! Molten steel drips from the ceiling as Heatran drops!", "volcanic_caldera", "sinnoh_legendary"),
    "regigigas": entry("Snowpoint Temple", "ruined_pillars", ["ice_stalagmites", "braille_monoliths"], "#0C1829", "#294366", "#5C677D", "#FFE14D", "plate_pillar", "ZU-ZAAK! The colossal guardian shakes the temple floor!", "glacial_ridge", "regi_trio"),
    "cresselia": entry("Fullmoon Island", "floating_islands", ["lunar_arch", "glowing_moss"], "#080D2B", "#22347A", "#2B3A67", "#FFE5EC", "starfall_phase", "Luuu-naaa... A crescent aurora bathes the glade in silver light!", "worldhearth_observatory", "lunar_duo"),
    "darkrai": entry("Newmoon Island", "floating_islands", ["dead_twisted_trees", "shadow_mist"], "#04020A", "#140A26", "#1A1423", "#D90429", "void_swoop", "...Darkness swallows the island as Darkrai rises from your shadow!", "obsidian_badlands", "lunar_duo"),
    "arceus": entry("Hall of Origin", "glass_staircase", ["orbiting_plates", "golden_light_pillars"], "#FFF8E7", "#E6C78A", "#F8F4EC", "#FFD166", "plate_pillar", "BWOOGYAAAH!! The 18 Plates converge into a blinding pillar of creation!", "worldhearth_observatory", "arceus"),

    # --- GEN 5 ---
    "reshiram": entry("N's Castle — White Spire", "throne_hall", ["stained_glass_arches", "light_stone_pedestal"], "#1A1A2E", "#4A4E69", "#E5E5E5", "#4CC9F0", "stone_awakening", "GOGYAAAOOH!! The Light Stone shatters in blazing blue-white flames!", "drakeperch_spire", "tao_trio"),
    "zekrom": entry("N's Castle — Black Spire", "throne_hall", ["stained_glass_arches", "dark_stone_pedestal"], "#0B090A", "#161A1D", "#2B2D42", "#4361EE", "stone_awakening", "BZZZ-GYAAAH!! The Dark Stone cracks with roaring crimson-blue lightning!", "storm_glass_caverns", "tao_trio"),
    "kyurem": entry("Giant Chasm", "cavern_pier", ["ice_stalagmites", "meteor_crater_rim"], "#061529", "#1B3B6F", "#4A5759", "#90E0EF", "glacier_shatter", "GYAAAOOH!! A freezing mist engulfs the crater as Kyurem stalks forward!", "glacial_ridge", "kyurem"),

    # --- GEN 6-9 FLAGSHIPS ---
    "xerneas": entry("Tree of Life Sanctum", "floating_islands", ["crystal_tree", "glowing_moss"], "#091E26", "#1B4965", "#2D6A4F", "#72EFDD", "plate_pillar", "The dormant tree blooms in rainbow radiance as Xerneas awakens!", "amber_canopy", "aura_trio"),
    "yveltal": entry("Cocoon of Destruction Chamber", "throne_hall", ["crimson_pillars", "shadow_mist"], "#1A050A", "#590D22", "#2B191E", "#FF4D6D", "void_swoop", "GYAAAH!! The dark cocoon splits wide with crimson shockwaves!", "obsidian_badlands", "aura_trio"),
    "zygarde": entry("Terminus Cave", "cavern_pier", ["hex_crystals", "obsidian_spires"], "#081C15", "#1B4332", "#2D3A3A", "#70E000", "plate_pillar", "Hundreds of emerald cells converge into the Order Guardian!", "obsidian_badlands", "aura_trio"),
    "necrozma": entry("Ultra Megalopolis Spire", "glass_staircase", ["prism_obelisks", "dark_void_rings"], "#05050A", "#141428", "#1F2041", "#FFFFFF", "prism_drain", "KRRSHH-AAAH!! All light drains from the spire before bursting into prisms!", "worldhearth_observatory", "necrozma"),
    "eternatus": entry("Hammerlocke Energy Core", "throne_hall", ["galar_reactors", "crimson_lightning"], "#14051A", "#4A0E4E", "#221E22", "#FF006E", "void_swoop", "SKREEE-OOOH!! Darkest Day energy tears the sky wide open!", "storm_glass_caverns", "eternatus"),
    "koraidon": entry("Area Zero — Primal Overlook", "narrow_bridge", ["tera_crystals", "ancient_ferns"], "#1C1427", "#40394A", "#5C4742", "#FF5400", "magma_breach", "AGIAS!! The Winged King leaps onto the crystal ledge with a primal roar!", "volcanic_caldera", "koraidon_miraidon"),
    "miraidon": entry("Area Zero — Future Overlook", "glass_staircase", ["tera_crystals", "tesla_coils"], "#0B132B", "#1C2541", "#3A506B", "#63E2FF", "thunder_strike", "AGIAS!! The Iron Serpent ignites its thrusters in a flash of neon lightning!", "storm_glass_caverns", "koraidon_miraidon"),
    "terapagos": entry("Area Zero Underdepths", "glass_staircase", ["tera_crystals", "prism_obelisks"], "#0A1931", "#185ADB", "#3A506B", "#72EFDD", "prism_drain", "TERAAA!! The crystalline underdepths shimmer with all 18 elemental hues!", "worldhearth_observatory", "terapagos"),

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
    "apex_shadow_ho_oh": entry("Ashen Bell Spire", "pagoda_roof", ["pagoda_eaves", "shadow_mist"], "#1A0812", "#4A0E2E", "#24161A", "#FF4D6D", "void_swoop", "SHAAAOOH!! Violet-gold embers rain over the ruined pagoda!", "volcanic_caldera", "shadow_anomaly"),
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
