"""Build all Operation Synapse data registries and handcrafted 96x96 Gen 5 pixel-art sprites:
  1. 74 lossless RGBA PNGs (37 Leviathan Base + 37 Hive Fleet Behemoth Shiny) in res://assets/pokemon/tyranids/
  2. 7 crisp 24x24 pixel-art item icons in res://assets/ui/icons/
  3. Merges all 37 Tyranid entries (#081-#117) into res://data/pokemon_data.json (preserving #480 Chonk 2.0)
  4. Adds Hive Fleet Behemoth 3-zone shiny palettes for all 37 species into res://data/shiny_palettes.json
  5. Registers all 5 flagship 3-stage VFX moves into res://data/signature_vfx_registry.json
  6. Adds Operation Synapse evolution & key items into res://data/items.json
  7. Generates res://data/quests/operation_synapse.json (complete 4-Act narrative & Rift Echo blueprint)
"""

import json
import math
from pathlib import Path
from PIL import Image

ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
TYRANID_DIR = ROOT / "assets" / "pokemon" / "tyranids"
ICONS_DIR = ROOT / "assets" / "ui" / "icons"
QUESTS_DIR = ROOT / "data" / "quests"

for d in (TYRANID_DIR, ICONS_DIR, QUESTS_DIR):
    d.mkdir(parents=True, exist_ok=True)


def hex_rgba(h: str, a: int = 255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# Palette themes:
#   Leviathan Base: bone-ivory exoskeleton, royal-violet carapace, crimson talons/vents, vivid amber/emerald bio-glow
#   Behemoth Shiny: obsidian-black flesh, deep crimson carapace, volcanic-gold claws, emerald/gold bio-vents
LEVIATHAN_PAL = {
    "out": hex_rgba("#1A0D24"),
    "skin_d": hex_rgba("#A89894"),
    "skin_m": hex_rgba("#DDD0C4"),
    "skin_l": hex_rgba("#F7EEE4"),
    "cara_d": hex_rgba("#381854"),
    "cara_m": hex_rgba("#642A92"),
    "cara_l": hex_rgba("#9C58D4"),
    "cara_h": hex_rgba("#D6A8FF"),
    "claw_d": hex_rgba("#82182C"),
    "claw_m": hex_rgba("#C82842"),
    "claw_l": hex_rgba("#FF6478"),
    "glow_d": hex_rgba("#24A86C"),
    "glow_m": hex_rgba("#52F29C"),
    "glow_l": hex_rgba("#FFF49C"),
    "wing_d": hex_rgba("#4E205E"),
    "wing_m": hex_rgba("#823474"),
    "wing_l": hex_rgba("#B85A98"),
}

BEHEMOTH_PAL = {
    "out": hex_rgba("#0A080E"),
    "skin_d": hex_rgba("#121018"),
    "skin_m": hex_rgba("#242030"),
    "skin_l": hex_rgba("#3C384E"),
    "cara_d": hex_rgba("#5A0A14"),
    "cara_m": hex_rgba("#B81D2C"),
    "cara_l": hex_rgba("#E83C4C"),
    "cara_h": hex_rgba("#FF8C8C"),
    "claw_d": hex_rgba("#8A5A12"),
    "claw_m": hex_rgba("#D89E28"),
    "claw_l": hex_rgba("#FFE26A"),
    "glow_d": hex_rgba("#1C9A64"),
    "glow_m": hex_rgba("#3CE896"),
    "glow_l": hex_rgba("#FFD166"),
    "wing_d": hex_rgba("#420C14"),
    "wing_m": hex_rgba("#881826"),
    "wing_l": hex_rgba("#CC3444"),
}


# Complete canonical registry of all 37 Operation Synapse bio-forms (#081-#117)
BIOFORMS = [
    # --- WAVE 1: Core Swarm & Vanguard (#081-#094) ---
    {
        "dex": 81, "id": "hormite", "name": "Hormite", "wave": 1, "tier": "vanguard",
        "types": ["Bug", "Dark"], "species": "Scythe Vanguard Bio-Form",
        "ability": "Swarm / Tough Claws", "hidden_ability": "synapse_link",
        "stats": {"hp": 52, "atk": 82, "def": 48, "sp_atk": 40, "sp_def": 45, "spd": 88},
        "moves": ["x_scissor", "night_slash", "quick_attack", "bug_bite"],
        "sig_move": "", "arch": "gaunt", "accent": "#FF5872",
        "evolutions": [
            {"into": "warriarch", "method": "level", "level": 22},
            {"into": "gargoyl", "method": "item", "item": "sky_stone"},
        ],
        "zones": ["cycad_trail", "basalt_chasm", "shadow_woods"],
        "desc": "A razor-limbed vanguard organism that sprints in relentless packs across Cycad Trail, scything through prehistoric ferns in perfect telepathic lockstep.",
    },
    {
        "dex": 82, "id": "termite", "name": "Termite", "wave": 1, "tier": "vanguard",
        "types": ["Bug", "Poison"], "species": "Fleshborer Vanguard Bio-Form",
        "ability": "Swarm / Corrosion", "hidden_ability": "synapse_link",
        "stats": {"hp": 55, "atk": 68, "def": 56, "sp_atk": 76, "sp_def": 55, "spd": 70},
        "moves": ["sludge_bomb", "bug_buzz", "venoshock", "acid_spray"],
        "sig_move": "", "arch": "shooter", "accent": "#76F258",
        "evolutions": [
            {"into": "biovore", "method": "level", "level": 30},
            {"into": "pyrovore", "method": "item", "item": "fire_stone"},
        ],
        "zones": ["cycad_trail", "mossy_gorge", "sunken_ruins"],
        "desc": "Fires burrowing bio-barbs from a symbiotic forearm cannon. Drawn to the dense amber veins of the Kindle Isles.",
    },
    {
        "dex": 83, "id": "genestealth", "name": "Genestealth", "wave": 1, "tier": "vanguard",
        "types": ["Bug", "Dark"], "species": "Infiltrator Stalker Bio-Form",
        "ability": "Infiltrator / Tough Claws", "hidden_ability": "synapse_link",
        "stats": {"hp": 62, "atk": 96, "def": 58, "sp_atk": 55, "sp_def": 60, "spd": 104},
        "moves": ["night_slash", "x_scissor", "shadow_claw", "crunch"],
        "sig_move": "", "arch": "stalker", "accent": "#B866FF",
        "evolutions": [
            {"into": "lictoris", "method": "level_night", "level": 36},
            {"into": "broodlord", "method": "item", "item": "dusk_stone"},
            {"into": "neurolictor", "method": "item", "item": "synapse_shard"},
        ],
        "zones": ["shadow_woods", "sunken_ruins", "basalt_chasm"],
        "desc": "Four-armed apex infiltrator whose rending talons slice clean through basalt armor. Hunts ahead of the main Hive Mind signal.",
    },
    {
        "dex": 84, "id": "ravenite", "name": "Ravenite", "wave": 1, "tier": "vanguard",
        "types": ["Bug", "Ground"], "species": "Burrower Serpentine Bio-Form",
        "ability": "Sand Rush / Arena Trap", "hidden_ability": "synapse_link",
        "stats": {"hp": 66, "atk": 94, "def": 64, "sp_atk": 45, "sp_def": 56, "spd": 100},
        "moves": ["earthquake", "x_scissor", "dig", "stone_edge"],
        "sig_move": "", "arch": "wyrm", "accent": "#E8B058",
        "evolutions": [
            {"into": "trygore", "method": "level", "level": 40},
            {"into": "mawloc", "method": "level_item", "level": 40, "item": "deep_core_stone"},
        ],
        "zones": ["sandy_hollow", "basalt_chasm"],
        "desc": "A sinuous subterranean predator that erupts from Sandy Hollow dunes in a blur of whipping scythe-limbs.",
    },
    {
        "dex": 85, "id": "gargoyl", "name": "Gargoyl", "wave": 1, "tier": "specialist",
        "types": ["Bug", "Flying"], "species": "Sky-Skirmisher Bio-Form",
        "ability": "Swarm / Gale Wings", "hidden_ability": "synapse_link",
        "stats": {"hp": 68, "atk": 86, "def": 64, "sp_atk": 84, "sp_def": 68, "spd": 115},
        "moves": ["air_slash", "bug_buzz", "aerial_ace", "tailwind"],
        "sig_move": "", "arch": "flyer", "accent": "#68D8FF",
        "evolutions": [],
        "zones": ["windy_ridges", "cycad_trail"],
        "desc": "Evolved with a Sky Stone, its leathery membranes blot out the sun over Windy Ridges while blinding prey with acidic venom.",
    },
    {
        "dex": 86, "id": "warriarch", "name": "Warriarch", "wave": 1, "tier": "specialist",
        "types": ["Bug", "Dark"], "species": "Synapse Relay Bio-Form",
        "ability": "Synapse Link / Tough Claws", "hidden_ability": "adaptability",
        "stats": {"hp": 80, "atk": 104, "def": 82, "sp_atk": 76, "sp_def": 78, "spd": 80},
        "moves": ["x_scissor", "crunch", "slash", "brick_break"],
        "sig_move": "", "arch": "warrior", "accent": "#B458FF",
        "evolutions": [
            {"into": "tyrantifex", "method": "level", "level": 45},
            {"into": "winged_hive_tyrant", "method": "level_item", "level": 45, "item": "sky_stone"},
        ],
        "zones": ["basalt_chasm", "sunken_ruins", "mossy_gorge"],
        "desc": "A towering four-limbed synaptic conduit that broadcasts the Hive Mind's tactical directives to every lesser Swarm bio-form nearby.",
    },
    {
        "dex": 87, "id": "lictoris", "name": "Lictoris", "wave": 1, "tier": "specialist",
        "types": ["Bug", "Ghost"], "species": "Chameleonic Assassin Bio-Form",
        "ability": "Infiltrator / Shadow Tag", "hidden_ability": "synapse_link",
        "stats": {"hp": 76, "atk": 114, "def": 68, "sp_atk": 74, "sp_def": 76, "spd": 112},
        "moves": ["shadow_claw", "x_scissor", "phantom_force", "night_slash"],
        "sig_move": "", "arch": "mantis", "accent": "#8C68FF",
        "evolutions": [
            {"into": "deathleaper", "method": "level_item", "level": 50, "item": "shadow_mantle"},
        ],
        "zones": ["shadow_woods", "sunken_ruins"],
        "desc": "Bends light across its chameleonic scales in Shadow Woods, stalking prey unseen until its feeder tendrils strike.",
    },
    {
        "dex": 88, "id": "zoanthrope", "name": "Zoanthrope", "wave": 1, "tier": "specialist",
        "types": ["Bug", "Psychic"], "species": "Warp-Crest Bio-Form",
        "ability": "Synapse Link / Levitate", "hidden_ability": "magic_guard",
        "stats": {"hp": 72, "atk": 45, "def": 74, "sp_atk": 118, "sp_def": 106, "spd": 75},
        "moves": ["psychic", "bug_buzz", "psycho_cut", "energy_ball"],
        "sig_move": "", "arch": "brain", "accent": "#4AE8FF",
        "evolutions": [
            {"into": "neurotyrant", "method": "level", "level": 42},
        ],
        "zones": ["sunken_ruins", "basalt_chasm"],
        "desc": "Floats effortlessly on raw telekinetic force. Its oversized cranium crackles with warp-emerald lightning that shields nearby Swarm allies.",
    },
    {
        "dex": 89, "id": "biovore", "name": "Biovore", "wave": 1, "tier": "specialist",
        "types": ["Bug", "Poison"], "species": "Spore Artillery Bio-Form",
        "ability": "Corrosion / Sturdy", "hidden_ability": "synapse_link",
        "stats": {"hp": 96, "atk": 78, "def": 108, "sp_atk": 106, "sp_def": 88, "spd": 42},
        "moves": ["sludge_bomb", "bug_buzz", "toxic", "earth_power"],
        "sig_move": "", "arch": "artillery", "accent": "#68F058",
        "evolutions": [],
        "zones": ["mossy_gorge", "basalt_chasm"],
        "desc": "Anchors itself into volcanic rock to lob living spore-mines high over canyon walls.",
    },
    {
        "dex": 90, "id": "carnifex", "name": "Carnifex", "wave": 1, "tier": "heavy_crusher",
        "types": ["Bug", "Rock"], "species": "Living Battering-Ram Bio-Form",
        "ability": "Rock Head / Sheer Force", "hidden_ability": "sturdy",
        "stats": {"hp": 102, "atk": 122, "def": 114, "sp_atk": 68, "sp_def": 72, "spd": 58},
        "moves": ["stone_edge", "x_scissor", "earthquake", "heavy_slam"],
        "sig_move": "", "arch": "crusher", "accent": "#E8A44C",
        "evolutions": [
            {"into": "screamer_killer", "method": "level", "level": 46},
        ],
        "zones": ["basalt_chasm", "sandy_hollow"],
        "desc": "An armored juggernaut bred solely to shatter fortified basalt gates and flatten apex Mesozoic rivals.",
    },
    {
        "dex": 91, "id": "trygore", "name": "Trygore", "wave": 1, "tier": "heavy_crusher",
        "types": ["Bug", "Ground"], "species": "Bio-Static Tunneling Wyrm",
        "ability": "Sheer Force / Sand Rush", "hidden_ability": "synapse_link",
        "stats": {"hp": 104, "atk": 128, "def": 92, "sp_atk": 84, "sp_def": 76, "spd": 96},
        "moves": ["earthquake", "x_scissor", "thunderbolt", "stone_edge"],
        "sig_move": "", "arch": "wyrm_large", "accent": "#52E8FF",
        "evolutions": [],
        "zones": ["sandy_hollow", "basalt_chasm"],
        "desc": "Generates crackling bio-electric discharges as its colossal serpentine plates grind through subterranean bedrock.",
    },
    {
        "dex": 92, "id": "tyrantifex", "name": "Tyrantifex", "wave": 1, "tier": "apex_boss",
        "types": ["Bug", "Dragon"], "species": "Hive Commander Bio-Form",
        "ability": "Synapse Link / Intimidate", "hidden_ability": "multiscale",
        "stats": {"hp": 105, "atk": 124, "def": 105, "sp_atk": 108, "sp_def": 96, "spd": 82},
        "moves": ["dragon_claw", "x_scissor", "psychic", "hyper_beam"],
        "sig_move": "", "arch": "tyrant", "accent": "#D848FF",
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "Crowned with a towering chitin horn-crest, this apex commander directs entire invasion waves with absolute synaptic authority.",
    },
    {
        "dex": 93, "id": "swarmlord", "name": "Swarmlord", "wave": 1, "tier": "mythic_boss",
        "types": ["Bug", "Psychic"], "species": "Apex Hive Overlord",
        "ability": "Synapse Link / Adaptability", "hidden_ability": "synapse_link",
        "stats": {"hp": 112, "atk": 136, "def": 112, "sp_atk": 124, "sp_def": 106, "spd": 100},
        "moves": ["bone_sabre_cleave", "psychic", "x_scissor", "dragon_claw"],
        "sig_move": "bone_sabre_cleave", "arch": "swarmlord", "accent": "#FFE066",
        "is_legendary": True, "is_mythical": True,
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "The immortal pinnacle of the Hive Mind's strategic intellect, wielding four psychically resonant Bone Sabres inside the heart of the Basalt Chasm Chrono-Rift.",
    },
    {
        "dex": 94, "id": "hierotitan", "name": "Hierotitan", "wave": 1, "tier": "bio_titan",
        "types": ["Bug", "Dragon"], "species": "Colossal Bio-Titan",
        "ability": "Synapse Link / Multiscale", "hidden_ability": "sheer_force",
        "stats": {"hp": 138, "atk": 134, "def": 128, "sp_atk": 130, "sp_def": 110, "spd": 60},
        "moves": ["bio_titan_barrage", "draco_meteor", "earthquake", "x_scissor"],
        "sig_move": "bio_titan_barrage", "arch": "titan", "accent": "#FF5C38",
        "is_legendary": True, "is_mythical": False,
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "A mountain-sized walking cathedral of bone, sinew, and bio-cannons. Each footstep fractures the deep volcanic crust of the Kindle Isles.",
    },

    # --- WAVE 2: Heavy Crushers & Apexes (#095-#105) ---
    {
        "dex": 95, "id": "neurotyrant", "name": "Neurotyrant", "wave": 2, "tier": "heavy_crusher",
        "types": ["Bug", "Psychic"], "species": "Shadow-in-Amber Sovereign",
        "ability": "Synapse Link / Psychic Surge", "hidden_ability": "magic_bounce",
        "stats": {"hp": 104, "atk": 68, "def": 94, "sp_atk": 136, "sp_def": 124, "spd": 74},
        "moves": ["psychic_overload", "bug_buzz", "shadow_ball", "recover"],
        "sig_move": "psychic_overload", "arch": "neurotyrant", "accent": "#58F2FF",
        "evolutions": [],
        "zones": ["sunken_ruins", "basalt_chasm"],
        "desc": "A crowning synaptic relay whose telepathic roar floods the entire region with blinding psychic static.",
    },
    {
        "dex": 96, "id": "screamer_killer", "name": "Screamer-Killer", "wave": 2, "tier": "heavy_crusher",
        "types": ["Bug", "Fire"], "species": "Bio-Plasma Juggernaut",
        "ability": "Sheer Force / Intimidate", "hidden_ability": "synapse_link",
        "stats": {"hp": 106, "atk": 132, "def": 104, "sp_atk": 122, "sp_def": 78, "spd": 78},
        "moves": ["bio_plasma_scream", "x_scissor", "flamethrower", "stone_edge"],
        "sig_move": "bio_plasma_scream", "arch": "screamer", "accent": "#FF6A24",
        "evolutions": [],
        "zones": ["basalt_chasm", "sandy_hollow"],
        "desc": "Evolved from Carnifex, it charges forward shrieking an ear-splitting bio-plasma beam capable of melting obsidian bedrock.",
    },
    {
        "dex": 97, "id": "pyrovore", "name": "Pyrovore", "wave": 2, "tier": "specialist",
        "types": ["Bug", "Fire"], "species": "Pyro-Acid Furnace Bio-Form",
        "ability": "Flash Fire / Sheer Force", "hidden_ability": "synapse_link",
        "stats": {"hp": 100, "atk": 84, "def": 104, "sp_atk": 112, "sp_def": 86, "spd": 44},
        "moves": ["flamethrower", "bug_buzz", "lava_plume", "sludge_bomb"],
        "sig_move": "", "arch": "artillery", "accent": "#FF7A28",
        "evolutions": [],
        "zones": ["basalt_chasm", "mossy_gorge"],
        "desc": "Mutated by a Fire Stone, its dorsal magma-gland spews incandescent corrosive flames that pre-digest mineral-rich rock.",
    },
    {
        "dex": 98, "id": "broodlord", "name": "Broodlord", "wave": 2, "tier": "apex_boss",
        "types": ["Bug", "Dark"], "species": "Alpha Patriarch Bio-Form",
        "ability": "Synapse Link / Tough Claws", "hidden_ability": "infiltrator",
        "stats": {"hp": 90, "atk": 132, "def": 86, "sp_atk": 96, "sp_def": 84, "spd": 112},
        "moves": ["night_slash", "x_scissor", "psychic", "shadow_claw"],
        "sig_move": "", "arch": "stalker_large", "accent": "#D448FF",
        "evolutions": [],
        "zones": ["shadow_woods", "basalt_chasm"],
        "desc": "The hyper-intelligent alpha of Genestealth packs. Its hypnotic gaze freezes trainers in place before its monstrous claws strike.",
    },
    {
        "dex": 99, "id": "exocrine", "name": "Exocrine", "wave": 2, "tier": "heavy_crusher",
        "types": ["Bug", "Fire"], "species": "Plasma Cannon Bio-Form",
        "ability": "Sheer Force / Sniper", "hidden_ability": "synapse_link",
        "stats": {"hp": 114, "atk": 82, "def": 116, "sp_atk": 134, "sp_def": 92, "spd": 42},
        "moves": ["bio_plasma_scream", "flamethrower", "bug_buzz", "earth_power"],
        "sig_move": "bio_plasma_scream", "arch": "exocrine", "accent": "#FF8C24",
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "A living artillery platform whose colossal dorsal bio-plasmic cannon superheats the cavern air before unleashing volley after volley.",
    },
    {
        "dex": 100, "id": "haruspex", "name": "Haruspex", "wave": 2, "tier": "heavy_crusher",
        "types": ["Bug", "Dark"], "species": "Ravenous Maw Bio-Form",
        "ability": "Tough Claws / Regenerator", "hidden_ability": "gluttony",
        "stats": {"hp": 124, "atk": 134, "def": 104, "sp_atk": 62, "sp_def": 86, "spd": 60},
        "moves": ["crunch", "x_scissor", "heavy_slam", "drain_punch"],
        "sig_move": "", "arch": "crusher", "accent": "#E83858",
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "Splits its jaw wide into a chasm of serrated bone-plates, regenerating rapidly by consuming raw Rift biomass mid-battle.",
    },
    {
        "dex": 101, "id": "maleceptor", "name": "Maleceptor", "wave": 2, "tier": "heavy_crusher",
        "types": ["Bug", "Psychic"], "species": "Encephalon Conduit Bio-Form",
        "ability": "Synapse Link / Magic Guard", "hidden_ability": "psychic_surge",
        "stats": {"hp": 112, "atk": 76, "def": 104, "sp_atk": 138, "sp_def": 116, "spd": 54},
        "moves": ["psychic_overload", "psychic", "bug_buzz", "shadow_ball"],
        "sig_move": "psychic_overload", "arch": "maleceptor", "accent": "#48F0FF",
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "Eyeless and crowned with exposed pulsing cerebral lobes, it unleashes focused psychic shockwaves that crush armor and will alike.",
    },
    {
        "dex": 102, "id": "psychophage", "name": "Psychophage", "wave": 2, "tier": "heavy_crusher",
        "types": ["Bug", "Ghost"], "species": "Psyker-Devourer Bio-Form",
        "ability": "Infiltrator / Clear Body", "hidden_ability": "synapse_link",
        "stats": {"hp": 108, "atk": 106, "def": 94, "sp_atk": 116, "sp_def": 108, "spd": 68},
        "moves": ["shadow_ball", "bug_buzz", "crunch", "phantom_force"],
        "sig_move": "", "arch": "psychophage", "accent": "#B478FF",
        "evolutions": [],
        "zones": ["basalt_chasm", "shadow_woods"],
        "desc": "A billowing chimney-backed arachnid horror that hunts psychic anomalies and exhales torrential psychoclastic ash.",
    },
    {
        "dex": 103, "id": "old_one_eye", "name": "Old One Eye", "wave": 2, "tier": "mythic_boss",
        "types": ["Bug", "Steel"], "species": "Scarred Alpha Carnifex",
        "ability": "Regenerator / Rock Head", "hidden_ability": "sheer_force",
        "stats": {"hp": 124, "atk": 146, "def": 132, "sp_atk": 68, "sp_def": 88, "spd": 72},
        "moves": ["heavy_slam", "x_scissor", "earthquake", "stone_edge"],
        "sig_move": "harpoon_impale", "arch": "old_one_eye", "accent": "#FF4838",
        "is_legendary": True, "is_mythical": False,
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "An ancient, battle-scarred alpha Carnifex missing one eye socket—legend says it thawed out of a glacial Rift and heals faster than steel can cut it.",
    },
    {
        "dex": 104, "id": "norn_emissary", "name": "Norn Emissary", "wave": 2, "tier": "mythic_boss",
        "types": ["Bug", "Psychic"], "species": "Singular Psychic Sovereign",
        "ability": "Synapse Link / Magic Bounce", "hidden_ability": "multiscale",
        "stats": {"hp": 122, "atk": 102, "def": 114, "sp_atk": 148, "sp_def": 134, "spd": 90},
        "moves": ["psychic_overload", "psychic", "bug_buzz", "recover"],
        "sig_move": "psychic_overload", "arch": "norn_emissary", "accent": "#68F4FF",
        "is_legendary": True, "is_mythical": True,
        "evolutions": [],
        "zones": ["sunken_ruins"],
        "desc": "Bred by the Hive Mind for singular strategic assassinations. Its towering cerebral crown bends reality around the Psychic Rift Altar.",
    },
    {
        "dex": 105, "id": "norn_assimilator", "name": "Norn Assimilator", "wave": 2, "tier": "mythic_boss",
        "types": ["Bug", "Steel"], "species": "Singular Harpoon Sovereign",
        "ability": "Synapse Link / Tough Claws", "hidden_ability": "sheer_force",
        "stats": {"hp": 124, "atk": 150, "def": 130, "sp_atk": 92, "sp_def": 104, "spd": 90},
        "moves": ["harpoon_impale", "x_scissor", "heavy_slam", "earthquake"],
        "sig_move": "harpoon_impale", "arch": "norn_assimilator", "accent": "#E84858",
        "is_legendary": True, "is_mythical": True,
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "Sacrifices psychic shielding for sheer lethal velocity, firing twin toxinjector harpoons to reel armored targets straight into its crushing claws.",
    },

    # --- WAVE 3: Swarm, Stealth, Flyers & Sky Titan (#106-#117) ---
    {
        "dex": 106, "id": "ripper_swarm", "name": "Ripper Swarm", "wave": 3, "tier": "vanguard",
        "types": ["Bug", "Normal"], "species": "Biomass Harvester Pack",
        "ability": "Swarm Schooling / Gluttony", "hidden_ability": "swarm_schooling",
        "stats": {"hp": 84, "atk": 88, "def": 74, "sp_atk": 42, "sp_def": 64, "spd": 86},
        "moves": ["bug_bite", "crunch", "quick_attack", "x_scissor"],
        "sig_move": "", "arch": "swarm", "accent": "#FFE066",
        "evolutions": [],
        "zones": ["cycad_trail", "mossy_gorge", "sandy_hollow"],
        "desc": "Dozens of fanged grub-like bio-forms moving as one surging tide. When united under Swarm Schooling, their frenzy overwhelms giants.",
    },
    {
        "dex": 107, "id": "tyrant_guard", "name": "Tyrant Guard", "wave": 3, "tier": "heavy_crusher",
        "types": ["Bug", "Steel"], "species": "Living Bulwark Bio-Form",
        "ability": "Sturdy / Clear Body", "hidden_ability": "iron_barbs",
        "stats": {"hp": 110, "atk": 112, "def": 138, "sp_atk": 48, "sp_def": 96, "spd": 46},
        "moves": ["heavy_slam", "x_scissor", "brick_break", "stone_edge"],
        "sig_move": "", "arch": "guard", "accent": "#B8CCE0",
        "evolutions": [],
        "zones": ["basalt_chasm"],
        "desc": "Blind, slab-armored sentinels engineered to intercept lethal blows meant for Hive Commanders and the Swarmlord.",
    },
    {
        "dex": 108, "id": "parasite_of_mortrex", "name": "Parasite of Mortrex", "wave": 3, "tier": "specialist",
        "types": ["Bug", "Flying"], "species": "Aerial Implanter Bio-Form",
        "ability": "Infiltrator / Speed Boost", "hidden_ability": "synapse_link",
        "stats": {"hp": 76, "atk": 108, "def": 68, "sp_atk": 86, "sp_def": 78, "spd": 124},
        "moves": ["air_slash", "x_scissor", "poison_jab", "night_slash"],
        "sig_move": "", "arch": "flyer", "accent": "#E858A8",
        "evolutions": [],
        "zones": ["windy_ridges", "shadow_woods"],
        "desc": "Swoops silently from high cloudbanks on tattered purple wings, striking with its barbed ovipositor tail before vanishing back into the gale.",
    },
    {
        "dex": 109, "id": "venomthrope", "name": "Venomthrope", "wave": 3, "tier": "specialist",
        "types": ["Bug", "Poison"], "species": "Miasma Shroud Bio-Form",
        "ability": "Levitate / Natural Cure", "hidden_ability": "synapse_link",
        "stats": {"hp": 86, "atk": 68, "def": 82, "sp_atk": 106, "sp_def": 114, "spd": 64},
        "moves": ["sludge_bomb", "toxic", "bug_buzz", "giga_drain"],
        "sig_move": "", "arch": "venom", "accent": "#76F258",
        "evolutions": [],
        "zones": ["mossy_gorge", "shadow_woods"],
        "desc": "Drifts through Mossy Gorge trailing luminous emerald spore-clouds that shroud allied Swarm bio-forms in corrosive mist.",
    },
    {
        "dex": 110, "id": "tervigon", "name": "Tervigon", "wave": 3, "tier": "heavy_crusher",
        "types": ["Bug", "Poison"], "species": "Broodmother Bio-Form",
        "ability": "Synapse Link / Regenerator", "hidden_ability": "thick_fat",
        "stats": {"hp": 134, "atk": 104, "def": 116, "sp_atk": 98, "sp_def": 106, "spd": 42},
        "moves": ["sludge_bomb", "x_scissor", "earthquake", "recover"],
        "sig_move": "", "arch": "crusher", "accent": "#98F268",
        "evolutions": [],
        "zones": ["basalt_chasm", "mossy_gorge"],
        "desc": "A towering brood-behemoth that births fresh Termite reinforcements straight onto the cavern floor while anchoring the local Synapse network.",
    },
    {
        "dex": 111, "id": "mawloc", "name": "Mawloc", "wave": 3, "tier": "heavy_crusher",
        "types": ["Bug", "Ground"], "species": "Abyssal Ambush Wyrm",
        "ability": "Arena Trap / Sheer Force", "hidden_ability": "sand_rush",
        "stats": {"hp": 116, "atk": 130, "def": 96, "sp_atk": 64, "sp_def": 78, "spd": 96},
        "moves": ["earthquake", "crunch", "x_scissor", "stone_edge"],
        "sig_move": "", "arch": "wyrm_large", "accent": "#FF7842",
        "evolutions": [],
        "zones": ["sandy_hollow", "basalt_chasm"],
        "desc": "Evolved from Ravenite using a Deep Core Stone, its cavernous multi-hinged maw swallows entire rocky outcrops from directly below.",
    },
    {
        "dex": 112, "id": "toxicrene", "name": "Toxicrene", "wave": 3, "tier": "heavy_crusher",
        "types": ["Bug", "Poison"], "species": "Choking Tendril Bio-Form",
        "ability": "Corrosion / Regenerator", "hidden_ability": "synapse_link",
        "stats": {"hp": 118, "atk": 108, "def": 104, "sp_atk": 122, "sp_def": 108, "spd": 40},
        "moves": ["sludge_bomb", "giga_drain", "bug_buzz", "toxic"],
        "sig_move": "", "arch": "toxicrene", "accent": "#4AE868",
        "evolutions": [],
        "zones": ["basalt_chasm", "mossy_gorge"],
        "desc": "Whips twelve barbed chokespore tendrils across wide caverns, saturating the air with dense emerald bio-toxin.",
    },
    {
        "dex": 113, "id": "harpy", "name": "Harpy", "wave": 3, "tier": "heavy_crusher",
        "types": ["Bug", "Flying"], "species": "Stratospheric Bomber Bio-Form",
        "ability": "Sheer Force / Gale Wings", "hidden_ability": "synapse_link",
        "stats": {"hp": 96, "atk": 106, "def": 82, "sp_atk": 118, "sp_def": 88, "spd": 110},
        "moves": ["air_slash", "bug_buzz", "flamethrower", "hurricane"],
        "sig_move": "", "arch": "flyer_large", "accent": "#76D8FF",
        "evolutions": [],
        "zones": ["windy_ridges", "basalt_chasm"],
        "desc": "Soars effortlessly on thermal updrafts above Windy Ridges, dropping volatile spore-mine clusters across rival nests.",
    },
    {
        "dex": 114, "id": "deathleaper", "name": "Deathleaper", "wave": 3, "tier": "apex_boss",
        "types": ["Bug", "Ghost"], "species": "Apex Terror Assassin",
        "ability": "Infiltrator / Shadow Tag", "hidden_ability": "adaptability",
        "stats": {"hp": 88, "atk": 134, "def": 78, "sp_atk": 88, "sp_def": 92, "spd": 130},
        "moves": ["phantom_force", "shadow_claw", "x_scissor", "night_slash"],
        "sig_move": "", "arch": "mantis_large", "accent": "#B458FF",
        "evolutions": [],
        "zones": ["shadow_woods"],
        "desc": "Evolved from Lictoris draped in a Shadow Mantle, it stalks commanders psychologically—striking from invisible angles without leaving a sound.",
    },
    {
        "dex": 115, "id": "neurolictor", "name": "Neurolictor", "wave": 3, "tier": "apex_boss",
        "types": ["Bug", "Psychic"], "species": "Mind-Shatter Stalker Bio-Form",
        "ability": "Synapse Link / Infiltrator", "hidden_ability": "magic_bounce",
        "stats": {"hp": 84, "atk": 104, "def": 76, "sp_atk": 124, "sp_def": 102, "spd": 116},
        "moves": ["psychic", "shadow_claw", "bug_buzz", "psycho_cut"],
        "sig_move": "", "arch": "mantis", "accent": "#4AE8FF",
        "evolutions": [],
        "zones": ["shadow_woods", "sunken_ruins"],
        "desc": "Mutated by a Synapse Shard, it radiates disorienting dread waves from the undergrowth before slicing distracted prey.",
    },
    {
        "dex": 116, "id": "winged_hive_tyrant", "name": "Winged Hive Tyrant", "wave": 3, "tier": "apex_boss",
        "types": ["Bug", "Dragon"], "species": "Sky-Sovereign Commander",
        "ability": "Synapse Link / Intimidate", "hidden_ability": "multiscale",
        "stats": {"hp": 102, "atk": 126, "def": 96, "sp_atk": 114, "sp_def": 92, "spd": 110},
        "moves": ["dragon_claw", "air_slash", "x_scissor", "psychic"],
        "sig_move": "", "arch": "winged_tyrant", "accent": "#FF78B4",
        "evolutions": [],
        "zones": ["windy_ridges", "basalt_chasm"],
        "desc": "A Warriarch ascended via Sky Stone into an airborne Hive Commander whose colossal pinions whip up hurricane-force psychic squalls.",
    },
    {
        "dex": 117, "id": "harridan", "name": "Harridan", "wave": 3, "tier": "bio_titan",
        "types": ["Bug", "Dragon"], "species": "Sky-Apex Bio-Titan",
        "ability": "Synapse Link / Multiscale", "hidden_ability": "sheer_force",
        "stats": {"hp": 132, "atk": 136, "def": 114, "sp_atk": 138, "sp_def": 108, "spd": 112},
        "moves": ["bio_titan_barrage", "draco_meteor", "hurricane", "x_scissor"],
        "sig_move": "bio_titan_barrage", "arch": "harridan", "accent": "#FF4868",
        "is_legendary": True, "is_mythical": False,
        "evolutions": [],
        "zones": ["windy_ridges"],
        "desc": "A mythic flying Bio-Titan that rides high-altitude jetstreams over Windy Ridges, carrying whole broods of Gargoyls beneath its vast serrated wings.",
    },
]


# ==============================================================================
# 1. CRISP 96x96 GEN 5 PIXEL-ART SPRITE GENERATOR (Leviathan + Behemoth Shiny)
# ==============================================================================
def put_px(grid: dict, x: int, y: int, col):
    if 2 <= x < 94 and 2 <= y < 94:
        grid[(x, y)] = col


def fill_ellipse(grid: dict, cx: float, cy: float, rx: float, ry: float, col):
    for y in range(int(cy - ry - 1), int(cy + ry + 2)):
        for x in range(int(cx - rx - 1), int(cx + rx + 2)):
            if rx > 0 and ry > 0:
                d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
                if d <= 1.0:
                    put_px(grid, x, y, col)


def draw_poly_line(grid: dict, pts, width: int, col):
    for i in range(len(pts) - 1):
        x0, y0 = pts[i]
        x1, y1 = pts[i + 1]
        steps = max(1, int(max(abs(x1 - x0), abs(y1 - y0)) * 1.5))
        for s in range(steps + 1):
            t = s / steps
            px_i = int(round(x0 + (x1 - x0) * t))
            py_i = int(round(y0 + (y1 - y0) * t))
            for dy in range(-width, width + 1):
                for dx in range(-width, width + 1):
                    if dx * dx + dy * dy <= width * width + 1:
                        put_px(grid, px_i + dx, py_i + dy, col)


def render_tyranid_sprite(spec: dict, is_shiny: bool) -> Image.Image:
    pal = BEHEMOTH_PAL if is_shiny else LEVIATHAN_PAL
    arch = spec["arch"]
    seed = spec["dex"] * 37
    # Slight bespoke glow tint per species on base form, locked to Behemoth emerald/gold on shiny!
    glow_m = pal["glow_m"] if is_shiny else hex_rgba(spec["accent"])
    glow_l = pal["glow_l"]

    grid = {}

    def add_segmented_carapace(cx, cy, rx, ry, plates=4):
        fill_ellipse(grid, cx, cy, rx, ry, pal["cara_d"])
        fill_ellipse(grid, cx - 1, cy - 2, rx * 0.9, ry * 0.85, pal["cara_m"])
        for i in range(plates):
            py = cy - ry * 0.65 + (i / max(1, plates - 1)) * (ry * 1.15)
            pw = rx * (0.88 - abs(i - plates * 0.4) * 0.1)
            fill_ellipse(grid, cx - 1, py, pw, max(2.2, ry * 0.24), pal["cara_l"] if i % 2 == 0 else pal["cara_m"])
            fill_ellipse(grid, cx - 2, py - 1, pw * 0.65, max(1.4, ry * 0.12), pal["cara_h"])

    def add_scythe_arm(x0, y0, xm, ym, x1, y1, w=2):
        draw_poly_line(grid, [(x0, y0), (xm, ym)], w, pal["skin_m"])
        draw_poly_line(grid, [(xm, ym), (x1, y1)], max(1, w - 1), pal["claw_m"])
        draw_poly_line(grid, [(xm - 1, ym - 1), (x1 - 1, y1 - 1)], 1, pal["claw_l"])

    def add_wings(cx, cy, span_x, span_y, up=18):
        for side in (-1, 1):
            # Membrane triangle/fan
            pts_top = [(cx + side * 6, cy - 2), (cx + side * (span_x * 0.55), cy - up), (cx + side * span_x, cy - up * 0.45)]
            pts_bot = [(cx + side * 6, cy + 8), (cx + side * (span_x * 0.55), cy + span_y * 0.35), (cx + side * (span_x * 0.88), cy + span_y * 0.1)]
            for s in range(18):
                t = s / 17.0
                tx = pts_top[0][0] + (pts_top[2][0] - pts_top[0][0]) * t
                ty = pts_top[0][1] - math.sin(t * math.pi) * up
                bx = pts_bot[0][0] + (pts_bot[2][0] - pts_bot[0][0]) * t
                by = pts_bot[0][1] + math.sin(t * math.pi) * (span_y * 0.22)
                draw_poly_line(grid, [(tx, ty), (bx, by)], 2, pal["wing_m"] if s % 3 != 0 else pal["wing_d"])
            # Bone wing-spar
            draw_poly_line(grid, pts_top, 2, pal["skin_l"])
            draw_poly_line(grid, [(pts_top[1][0], pts_top[1][1]), (cx + side * (span_x * 0.72), cy + 6)], 1, pal["skin_m"])
            # Wingtip talons
            put_px(grid, int(pts_top[1][0]), int(pts_top[1][1] - 2), pal["claw_l"])

    def add_head(hx, hy, rx=9, ry=6, crest=True, horn=False, eye_col=None):
        ec = eye_col or glow_l
        fill_ellipse(grid, hx, hy + 2, rx * 0.9, ry * 0.85, pal["skin_m"])
        fill_ellipse(grid, hx - 1, hy + 1, rx * 0.65, ry * 0.55, pal["skin_l"])
        if crest:
            fill_ellipse(grid, hx + 2, hy - 2, rx * 1.05, ry * 0.72, pal["cara_m"])
            fill_ellipse(grid, hx + 3, hy - 3, rx * 0.75, ry * 0.45, pal["cara_l"])
            fill_ellipse(grid, hx + 4, hy - 4, rx * 0.45, ry * 0.25, pal["cara_h"])
        if horn:
            draw_poly_line(grid, [(hx - 3, hy - 3), (hx - 10, hy - 14)], 2, pal["cara_l"])
            draw_poly_line(grid, [(hx - 4, hy - 5), (hx - 11, hy - 15)], 1, pal["cara_h"])
        # Menacing glowing eye + fang teeth
        put_px(grid, int(hx - rx * 0.35), int(hy + 1), ec)
        put_px(grid, int(hx - rx * 0.35 + 1), int(hy + 1), pal["glow_l"])
        for fx in range(int(hx - rx * 0.6), int(hx + rx * 0.1), 2):
            put_px(grid, fx, int(hy + ry * 0.85), pal["skin_l"])

    # Archetype-specific bespoke poses & silhouettes
    if arch in ("gaunt", "shooter"):
        # Low-slung predatory crouch + long whipping tail
        draw_poly_line(grid, [(52, 62), (68, 60), (80, 50), (84, 38)], 3, pal["skin_m"])
        draw_poly_line(grid, [(54, 60), (70, 58), (80, 48)], 2, pal["cara_m"])
        fill_ellipse(grid, 48, 60, 15, 10, pal["skin_m"])
        add_segmented_carapace(50, 54, 15, 8, 4)
        # Hind legs
        draw_poly_line(grid, [(52, 66), (60, 76), (56, 86)], 3, pal["skin_d"])
        draw_poly_line(grid, [(42, 68), (46, 78), (40, 86)], 3, pal["skin_m"])
        if arch == "gaunt":
            add_scythe_arm(38, 58, 22, 52, 12, 68, 2)
            add_scythe_arm(42, 62, 26, 66, 16, 78, 2)
        else:
            # Bio-cannon symbiote arm
            draw_poly_line(grid, [(38, 62), (24, 64), (14, 62)], 4, pal["cara_m"])
            fill_ellipse(grid, 14, 62, 4, 3, glow_m)
            put_px(grid, 12, 62, glow_l)
        add_head(32, 46, 9, 6, crest=True, horn=(seed % 2 == 0))

    elif arch in ("stalker", "stalker_large"):
        sc = 1.22 if arch == "stalker_large" else 1.0
        # Hunched 4-armed predator with exposed rib-vents & huge rending claws
        draw_poly_line(grid, [(54, 66), (70, 72), (82, 62)], 3, pal["skin_d"])
        fill_ellipse(grid, 48, 56, 14 * sc, 13 * sc, pal["skin_m"])
        add_segmented_carapace(52, 47, 15 * sc, 10 * sc, 4)
        # Bio-vent slits
        for vy in range(52, 64, 4):
            put_px(grid, 44, vy, glow_m)
            put_px(grid, 46, vy, glow_l)
        draw_poly_line(grid, [(52, 66), (62, 76), (58, 87)], 3, pal["skin_d"])
        draw_poly_line(grid, [(42, 66), (36, 78), (38, 87)], 3, pal["skin_m"])
        add_scythe_arm(40, 52, 22, 42, 14, 58, 3 if sc > 1 else 2)
        add_scythe_arm(42, 58, 24, 62, 14, 74, 2)
        add_scythe_arm(58, 52, 74, 42, 82, 56, 2)
        add_head(34, 38 if sc > 1 else 42, 10 * sc, 7 * sc, crest=True, horn=True)

    elif arch in ("mantis", "mantis_large"):
        sc = 1.2 if arch == "mantis_large" else 1.0
        # Tall slender stealth assassin with huge upward mantis scythes & cloak tendrils
        fill_ellipse(grid, 48, 54, 10 * sc, 16 * sc, pal["skin_m"])
        add_segmented_carapace(51, 46, 11 * sc, 13 * sc, 5)
        if arch == "mantis_large":
            # Shadow Mantle chitinous cloak flaring behind Deathleaper!
            draw_poly_line(grid, [(52, 34), (72, 48), (78, 74)], 4, pal["cara_d"])
            draw_poly_line(grid, [(44, 36), (26, 52), (22, 76)], 4, pal["cara_d"])
        draw_poly_line(grid, [(44, 68), (38, 80), (34, 88)], 2, pal["skin_m"])
        draw_poly_line(grid, [(52, 68), (60, 80), (64, 88)], 2, pal["skin_d"])
        # Giant towering mantis talons!
        add_scythe_arm(42, 44, 24, 24, 14, 46, 3)
        add_scythe_arm(54, 44, 72, 22, 82, 44, 3)
        add_head(46, 30, 8 * sc, 7 * sc, crest=True, horn=False)
        # Feeder tendrils under jaw
        for tx in (42, 45, 48):
            draw_poly_line(grid, [(tx, 36), (tx - 3, 44)], 1, pal["claw_m"])
        if spec["id"] == "neurolictor":
            fill_ellipse(grid, 48, 24, 8, 5, glow_m)

    elif arch in ("wyrm", "wyrm_large"):
        sc = 1.22 if arch == "wyrm_large" else 1.0
        # Coiled towering serpentine burrower emerging from sand/basalt!
        coil = [(74, 82), (56, 84), (36, 80), (28, 68), (44, 58), (54, 46), (44, 30)]
        draw_poly_line(grid, coil, int(6 * sc), pal["skin_m"])
        draw_poly_line(grid, [(x + 2, y - 3) for (x, y) in coil], int(5 * sc), pal["cara_m"])
        for i, (cx, cy) in enumerate(coil):
            if i % 2 == 0:
                fill_ellipse(grid, cx + 2, cy - 3, 5 * sc, 3 * sc, pal["cara_l"])
                put_px(grid, int(cx - 2), int(cy), glow_m)
        # 3 pairs of whipping scythe-limbs
        add_scythe_arm(44, 44, 24, 36, 14, 50, 2)
        add_scythe_arm(52, 44, 72, 36, 80, 50, 2)
        add_scythe_arm(46, 54, 26, 56, 18, 68, 2)
        add_head(40, 24, 11 * sc, 8 * sc, crest=True, horn=(spec["id"] != "mawloc"))
        if spec["id"] == "mawloc":
            # Huge gaping distended lower jaw!
            fill_ellipse(grid, 34, 31, 9, 6, pal["claw_d"])
            for fx in range(27, 42, 3):
                put_px(grid, fx, 28, pal["skin_l"])
                put_px(grid, fx, 34, pal["skin_l"])

    elif arch in ("flyer", "flyer_large", "winged_tyrant", "harridan"):
        span = 40 if arch in ("harridan", "flyer_large") else 34
        up = 26 if arch == "harridan" else 20
        add_wings(48, 44, span, 28, up=up)
        sc = 1.25 if arch in ("harridan", "winged_tyrant") else 1.0
        draw_poly_line(grid, [(52, 56), (62, 72), (56, 86)], 3, pal["skin_m"])
        fill_ellipse(grid, 48, 48, 11 * sc, 14 * sc, pal["skin_m"])
        add_segmented_carapace(48, 42, 12 * sc, 10 * sc, 4)
        add_scythe_arm(40, 50, 26, 62, 20, 76, 2)
        add_scythe_arm(56, 50, 70, 62, 76, 76, 2)
        add_head(46, 28, 10 * sc, 7 * sc, crest=True, horn=True)
        # Glowing bio-vents along torso
        for vy in (42, 48, 54):
            put_px(grid, 44, vy, glow_m)
            put_px(grid, 52, vy, glow_m)
        if arch == "harridan":
            # Twin colossal bio-cannons slung beneath wings!
            draw_poly_line(grid, [(36, 54), (20, 64), (12, 68)], 3, pal["cara_l"])
            draw_poly_line(grid, [(60, 54), (76, 64), (84, 68)], 3, pal["cara_l"])
            fill_ellipse(grid, 12, 68, 4, 3, glow_m)
            fill_ellipse(grid, 84, 68, 4, 3, glow_m)

    elif arch in ("brain", "neurotyrant", "venom"):
        # Floating psychic crest / billowing venom shroud!
        sc = 1.22 if arch == "neurotyrant" else 1.0
        # Floating curling psychic tail
        draw_poly_line(grid, [(48, 54), (56, 68), (48, 80), (40, 86)], int(4 * sc), pal["skin_m"])
        if arch == "venom":
            # Whipping toxic lash-tendrils
            for dx in (-22, -12, 12, 22):
                draw_poly_line(grid, [(48 + dx // 2, 50), (48 + dx, 66), (48 + dx * 1.2, 82)], 2, glow_m)
        # Huge pulsing luminous brain-dome & towering segmented dorsal crest!
        fill_ellipse(grid, 48, 30, 14 * sc, 16 * sc, pal["cara_m"])
        add_segmented_carapace(48, 26, 15 * sc, 13 * sc, 5)
        fill_ellipse(grid, 48, 36, 10 * sc, 9 * sc, glow_m)
        fill_ellipse(grid, 48, 35, 6 * sc, 5 * sc, glow_l)
        # Crown horn-finials on Neurotyrant
        if arch == "neurotyrant":
            for sx in (-16, -8, 8, 16):
                draw_poly_line(grid, [(48 + sx, 24), (48 + sx * 1.35, 10)], 2, pal["cara_h"])
                fill_ellipse(grid, 48 + sx * 1.35, 10, 3, 3, glow_l)
        add_head(44, 48, 8 * sc, 6 * sc, crest=False)

    elif arch in ("warrior", "tyrant", "swarmlord", "norn_emissary", "norn_assimilator"):
        is_lord = arch in ("swarmlord", "norn_emissary", "norn_assimilator", "tyrant")
        sc = 1.24 if arch in ("norn_emissary", "norn_assimilator") else (1.16 if is_lord else 1.0)
        # Upright towering armored Hive Sovereign!
        draw_poly_line(grid, [(54, 68), (74, 76), (86, 66)], 4, pal["skin_d"])
        fill_ellipse(grid, 48, 52, 14 * sc, 16 * sc, pal["skin_m"])
        add_segmented_carapace(48, 44, 16 * sc, 13 * sc, 5)
        # Armored legs
        draw_poly_line(grid, [(40, 66), (34, 78), (30, 88)], 4, pal["skin_m"])
        draw_poly_line(grid, [(56, 66), (64, 78), (68, 88)], 4, pal["skin_d"])
        draw_poly_line(grid, [(34, 78), (30, 88)], 3, pal["cara_m"])
        draw_poly_line(grid, [(64, 78), (68, 88)], 3, pal["cara_m"])
        # Dorsal chimney vents!
        for sx in (-10, 10):
            draw_poly_line(grid, [(48 + sx, 36), (48 + sx * 1.5, 22)], 3, pal["cara_l"])
            put_px(grid, int(48 + sx * 1.5), 21, glow_m)
        if arch == "swarmlord":
            # 4 PSYCHIC BONE SABRES radiating with glowing golden-violet plasma edges!
            sabres = [
                [(36, 44), (18, 28), (8, 16)],
                [(36, 54), (16, 56), (6, 66)],
                [(60, 44), (78, 28), (88, 16)],
                [(60, 54), (80, 56), (90, 66)],
            ]
            for s_pts in sabres:
                draw_poly_line(grid, s_pts[:2], 3, pal["skin_m"])
                draw_poly_line(grid, s_pts[1:], 3, pal["claw_m"])
                draw_poly_line(grid, [(s_pts[1][0], s_pts[1][1] - 1), (s_pts[2][0], s_pts[2][1] - 1)], 1, glow_l)
        elif arch == "norn_assimilator":
            # Twin steel-barbed Toxinjector Harpoons!
            add_scythe_arm(36, 46, 18, 36, 8, 52, 4)
            add_scythe_arm(60, 46, 78, 36, 88, 52, 4)
            draw_poly_line(grid, [(38, 56), (16, 64), (6, 64)], 2, hex_rgba("#D0DCE8"))
            draw_poly_line(grid, [(58, 56), (80, 64), (90, 64)], 2, hex_rgba("#D0DCE8"))
            fill_ellipse(grid, 8, 64, 3, 2, glow_l)
            fill_ellipse(grid, 88, 64, 3, 2, glow_l)
        elif arch == "norn_emissary":
            # Glowing Psychic Halo Crown + telekinetic claws!
            add_scythe_arm(36, 46, 18, 42, 10, 60, 3)
            add_scythe_arm(60, 46, 78, 42, 86, 60, 3)
            fill_ellipse(grid, 48, 20, 14, 8, glow_m)
            fill_ellipse(grid, 48, 20, 8, 4, glow_l)
        else:
            add_scythe_arm(36, 46, 20, 38, 12, 58, 3)
            add_scythe_arm(60, 46, 76, 38, 84, 58, 3)
        add_head(46, 26 if is_lord else 30, 10 * sc, 7 * sc, crest=True, horn=True)

    elif arch in ("artillery", "exocrine", "maleceptor", "psychophage", "toxicrene"):
        # Hulking quadrupedal living cannon / psychic beast / chimney horror
        fill_ellipse(grid, 50, 60, 22, 15, pal["skin_m"])
        add_segmented_carapace(52, 50, 23, 13, 5)
        # 4 heavy legs planted firmly
        for lx in (32, 44, 58, 70):
            draw_poly_line(grid, [(lx, 68), (lx - 2, 86)], 4, pal["skin_d"] if lx > 50 else pal["skin_m"])
            draw_poly_line(grid, [(lx - 1, 74), (lx - 2, 86)], 2, pal["cara_m"])
        if arch in ("artillery", "exocrine"):
            # Colossal dorsal bio-plasma / spore cannon aimed forward-left!
            w_c = 6 if arch == "exocrine" else 4
            draw_poly_line(grid, [(64, 42), (40, 32), (16, 26)], w_c, pal["cara_l"])
            draw_poly_line(grid, [(62, 40), (38, 30), (16, 25)], max(2, w_c - 2), pal["cara_h"])
            fill_ellipse(grid, 14, 26, 6, 5, glow_m)
            fill_ellipse(grid, 14, 26, 3, 3, glow_l)
        elif arch == "maleceptor":
            # Glowing cerebral lobes along dorsal carapace!
            for bx in (40, 50, 60):
                fill_ellipse(grid, bx, 38, 6, 5, glow_m)
                fill_ellipse(grid, bx, 37, 3, 2, glow_l)
        elif arch == "psychophage":
            # Dorsal ash-chimneys puffing violet-emerald psychic smoke!
            for cx_p, cy_p in [(44, 34), (56, 32), (66, 38)]:
                draw_poly_line(grid, [(cx_p, 46), (cx_p + 2, cy_p)], 3, pal["cara_l"])
                fill_ellipse(grid, cx_p + 3, cy_p - 5, 5, 4, glow_m)
        elif arch == "toxicrene":
            # 6 long lashing toxic tentacles radiating out!
            for tx, ty in [(12, 34), (10, 54), (16, 72), (82, 34), (86, 54), (80, 72)]:
                draw_poly_line(grid, [(48, 52), ((48 + tx) // 2, (52 + ty) // 2 - 6), (tx, ty)], 2, glow_m)
                fill_ellipse(grid, tx, ty, 3, 3, glow_l)
        add_head(26, 56, 10, 8, crest=True, horn=(arch == "exocrine"))

    elif arch == "swarm":
        # Ripper Swarm: 5 distinct fanged serpentine bio-grubs surging as a pack!
        for rx, ry in [(28, 72), (48, 76), (68, 70), (38, 58), (58, 56)]:
            draw_poly_line(grid, [(rx + 12, ry + 4), (rx + 5, ry + 1), (rx - 4, ry)], 3, pal["skin_m"])
            fill_ellipse(grid, rx + 2, ry - 2, 7, 4, pal["cara_m"])
            fill_ellipse(grid, rx + 2, ry - 3, 4, 2, pal["cara_l"])
            put_px(grid, rx - 4, ry - 1, glow_l)
            put_px(grid, rx - 5, ry + 2, pal["claw_l"])

    else:
        # Heavy Crushers, Screamer-Killer, Old One Eye, Tyrant Guard, & Colossal Hierotitan!
        sc = 1.24 if arch == "titan" else (1.14 if arch in ("old_one_eye", "screamer") else 1.06)
        # Massive armored hunchback silhouette
        draw_poly_line(grid, [(60, 68), (78, 74), (88, 60)], 4, pal["skin_d"])
        fill_ellipse(grid, 50, 56, 20 * sc, 17 * sc, pal["skin_m"])
        add_segmented_carapace(52, 44, 22 * sc, 15 * sc, 5)
        draw_poly_line(grid, [(38, 68), (34, 80), (30, 88)], 5, pal["skin_m"])
        draw_poly_line(grid, [(60, 68), (66, 80), (70, 88)], 5, pal["skin_d"])
        add_scythe_arm(34, 52, 16, 40, 10, 64, 4)
        add_scythe_arm(64, 52, 82, 40, 86, 64, 4)
        if arch == "screamer":
            # Raised 4-scythe roar + blazing bio-plasma mouth!
            add_scythe_arm(36, 42, 16, 22, 10, 38, 3)
            add_scythe_arm(62, 42, 82, 22, 86, 38, 3)
            fill_ellipse(grid, 34, 44, 8, 6, glow_m)
            fill_ellipse(grid, 34, 44, 4, 3, glow_l)
        elif arch == "old_one_eye":
            # Scarred skull plate + single blazing crimson eye + giant steel crushing claw!
            fill_ellipse(grid, 20, 64, 9, 7, hex_rgba("#A8B8C8"))
            fill_ellipse(grid, 18, 62, 5, 4, hex_rgba("#E4EEF8"))
        elif arch == "guard":
            # Massive interlocking shield-plate forearms!
            fill_ellipse(grid, 22, 58, 9, 14, pal["cara_l"])
            fill_ellipse(grid, 76, 58, 9, 14, pal["cara_l"])
        elif arch == "titan":
            # Twin colossal cathedral bio-cannons towering over carapace!
            draw_poly_line(grid, [(40, 34), (24, 18), (12, 16)], 5, pal["cara_l"])
            draw_poly_line(grid, [(60, 34), (76, 18), (88, 16)], 5, pal["cara_l"])
            fill_ellipse(grid, 12, 16, 5, 5, glow_m)
            fill_ellipse(grid, 88, 16, 5, 5, glow_m)
        add_head(36 if arch != "titan" else 48, 36 if arch != "titan" else 28, 11 * sc, 8 * sc, crest=True, horn=True, eye_col=(hex_rgba("#FF2424") if arch == "old_one_eye" else glow_l))

    # Crisp 1px Gen 5 dark outline around entire filled silhouette
    img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
    for (x, y) in list(grid.keys()):
        for ox, oy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            nx, ny = x + ox, y + oy
            if (nx, ny) not in grid and 0 <= nx < 96 and 0 <= ny < 96:
                img.putpixel((nx, ny), pal["out"])
    for (x, y), col in grid.items():
        img.putpixel((x, y), col)
    return img


def build_all_sprites():
    for spec in BIOFORMS:
        sid = spec["id"]
        base_img = render_tyranid_sprite(spec, is_shiny=False)
        shiny_img = render_tyranid_sprite(spec, is_shiny=True)
        base_img.save(TYRANID_DIR / f"{sid}.png")
        shiny_img.save(TYRANID_DIR / f"{sid}_shiny.png")
    print(f"OK: Generated {len(BIOFORMS) * 2} lossless 96x96 Tyranid sprites in {TYRANID_DIR}")


def build_item_icons():
    icon_specs = {
        "sky_stone":               ("#2A78B8", "#6CE4FF", "#FFFFFF"),
        "synapse_shard":           ("#5A2298", "#C868FF", "#FFE8FF"),
        "deep_core_stone":         ("#8A3418", "#FF7A28", "#FFE272"),
        "shadow_mantle":           ("#1E1232", "#6C34A8", "#D4A8FF"),
        "rift_biomass":            ("#321848", "#3CE896", "#FFE87A"),
        "synapse_dampener":        ("#1C3458", "#D8A44A", "#68F4FF"),
        "hive_mind_master_emblem": ("#4A1858", "#FFD166", "#FFF8D6"),
    }
    out_c = hex_rgba("#140C1C")
    for fname, (c_d, c_m, c_h) in icon_specs.items():
        img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
        cd, cm, ch = hex_rgba(c_d), hex_rgba(c_m), hex_rgba(c_h)
        pts = {}
        for y in range(4, 20):
            for x in range(4, 20):
                dx, dy = abs(x - 11.5), abs(y - 11.5)
                if dx + dy <= 8.5:
                    col = ch if (dx + dy <= 3.0) else (cm if (dx + dy <= 6.0) else cd)
                    pts[(x, y)] = col
        for (x, y) in list(pts.keys()):
            for ox, oy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                if (x + ox, y + oy) not in pts:
                    img.putpixel((x + ox, y + oy), out_c)
        for (x, y), col in pts.items():
            img.putpixel((x, y), col)
        img.save(ICONS_DIR / f"{fname}.png")
    print(f"OK: Generated {len(icon_specs)} Operation Synapse item icons in {ICONS_DIR}")


def update_pokemon_data_json():
    path = ROOT / "data" / "pokemon_data.json"
    data = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    for spec in BIOFORMS:
        key = f"{spec['dex']:03d}"
        sid = spec["id"]
        data[key] = {
            "dex_id": spec["dex"],
            "species_id": sid,
            "name": spec["name"],
            "wave": spec["wave"],
            "tier": spec["tier"],
            "expansion": "operation_synapse",
            "type": spec["types"],
            "species": spec["species"],
            "ability": spec["ability"],
            "hidden_ability": spec["hidden_ability"],
            "base_stats": spec["stats"],
            "signature_move": spec["sig_move"],
            "moves": spec["moves"],
            "evolutions": spec["evolutions"],
            "anomaly_zones": spec["zones"],
            "is_legendary": bool(spec.get("is_legendary", False)),
            "is_mythical": bool(spec.get("is_mythical", False)),
            "description": spec["desc"],
            "sprites": {
                "front_default": f"res://assets/pokemon/tyranids/{sid}.png",
                "front_shiny": f"res://assets/pokemon/tyranids/{sid}_shiny.png",
                "overworld": f"res://assets/pokemon/tyranids/{sid}.png",
            },
        }
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"OK: Updated {path} ({len(data)} total entries including 37 Operation Synapse bio-forms)")


def update_shiny_palettes_json():
    path = ROOT / "data" / "shiny_palettes.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    palettes = data.setdefault("palettes", {})
    for spec in BIOFORMS:
        palettes[spec["id"]] = {
            "theme": "Hive Fleet Behemoth",
            "shadow": "#121018",
            "midtone": "#B81D2C",
            "highlight": "#3CE896",
            "accent": "#FFD166",
        }
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"OK: Updated {path} with Hive Fleet Behemoth palettes for all 37 bio-forms")


def update_signature_vfx_registry_json():
    path = ROOT / "data" / "signature_vfx_registry.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    moves = data.setdefault("moves", {})
    synapse_moves = {
        "bone_sabre_cleave": {
            "archetype": "blade_cleave",
            "used_by": ["swarmlord"],
            "palette": ["#7C38F0", "#E83858", "#FFF2B0"],
            "stages": {
                "charge": {"vfx": "quad_sabre_synapse_flare", "duration": 0.24, "flash": True},
                "travel": {"vfx": "psychic_cross_slash", "duration": 0.22, "afterimages": 3},
                "impact": {"vfx": "bone_sabre_rift_rend", "duration": 0.32, "shake_px": 7},
            },
            "sfx_id": "hit_crit",
        },
        "bio_plasma_scream": {
            "archetype": "cosmic_beam",
            "used_by": ["screamer_killer", "exocrine"],
            "palette": ["#FF5A1F", "#3CE896", "#FFF7CC"],
            "stages": {
                "charge": {"vfx": "maw_plasma_condense", "duration": 0.26, "flash": True},
                "travel": {"vfx": "shrieking_bio_plasma_beam", "duration": 0.28, "afterimages": 2},
                "impact": {"vfx": "molten_bio_crater_burst", "duration": 0.34, "shake_px": 6},
            },
            "sfx_id": "beam_clash",
        },
        "psychic_overload": {
            "archetype": "prism_starburst",
            "used_by": ["neurotyrant", "maleceptor", "norn_emissary"],
            "palette": ["#9D4EDD", "#38E8FF", "#FFF0FF"],
            "stages": {
                "charge": {"vfx": "shadow_in_amber_pulse", "duration": 0.28, "flash": True},
                "travel": {"vfx": "synapse_warp_rings", "duration": 0.24, "afterimages": 2},
                "impact": {"vfx": "cerebral_nova_shatter", "duration": 0.36, "shake_px": 7},
            },
            "sfx_id": "primal_awaken",
        },
        "harpoon_impale": {
            "archetype": "meteor_dash",
            "used_by": ["norn_assimilator", "old_one_eye"],
            "palette": ["#A8B8CC", "#E63946", "#FFE87A"],
            "stages": {
                "charge": {"vfx": "toxinjector_lock_on", "duration": 0.20, "flash": True},
                "travel": {"vfx": "twin_harpoon_tether_lance", "duration": 0.20, "afterimages": 3},
                "impact": {"vfx": "armor_pierce_shockwave", "duration": 0.30, "shake_px": 6},
            },
            "sfx_id": "hit_super_effective",
        },
        "bio_titan_barrage": {
            "archetype": "aura_pillar",
            "used_by": ["hierotitan", "harridan"],
            "palette": ["#6C2BD9", "#FF4838", "#68FF9E"],
            "stages": {
                "charge": {"vfx": "bio_cannon_salvo_charge", "duration": 0.30, "flash": True},
                "travel": {"vfx": "cataclysm_spore_barrage", "duration": 0.30, "afterimages": 3},
                "impact": {"vfx": "orbital_extinction_blast", "duration": 0.38, "shake_px": 8},
            },
            "sfx_id": "primal_awaken",
        },
    }
    moves.update(synapse_moves)
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"OK: Updated {path} with 5 Operation Synapse 3-stage VFX moves")


def update_items_json():
    path = ROOT / "data" / "items.json"
    data = json.loads(path.read_text(encoding="utf-8"))
    data["evolution_items"] = {
        "sky_stone": {
            "name": "Sky Stone",
            "category": "evolution",
            "biomass_cost": 4,
            "icon": "res://assets/ui/icons/sky_stone.png",
            "desc": "A wind-carved aerial crystal. Evolves Hormite into Gargoyl and Lv.45+ Warriarch into Winged Hive Tyrant.",
        },
        "fire_stone": {
            "name": "Fire Stone",
            "category": "evolution",
            "biomass_cost": 4,
            "desc": "A radiant volcanic stone. Evolves Termite into Pyrovore and triggers Fire-type evolutions.",
        },
        "dusk_stone": {
            "name": "Dusk Stone",
            "category": "evolution",
            "biomass_cost": 5,
            "desc": "A gloomy umbra-charged stone. Evolves Genestealth into an alpha Broodlord.",
        },
        "synapse_shard": {
            "name": "Synapse Shard",
            "category": "evolution",
            "biomass_cost": 5,
            "icon": "res://assets/ui/icons/synapse_shard.png",
            "desc": "Crystallized alien psychic resin harvested from Chrono-Rift anomalies. Evolves Genestealth into Neurolictor.",
        },
        "deep_core_stone": {
            "name": "Deep Core Stone",
            "category": "evolution",
            "biomass_cost": 6,
            "icon": "res://assets/ui/icons/deep_core_stone.png",
            "desc": "A dense tectonic mineral from below Basalt Chasm. Evolves Lv.40+ Ravenite into Mawloc.",
        },
        "shadow_mantle": {
            "name": "Shadow Mantle",
            "category": "evolution",
            "biomass_cost": 8,
            "icon": "res://assets/ui/icons/shadow_mantle.png",
            "desc": "Chameleonic stealth-chitin shed inside the Rift. Evolves Lv.50+ Lictoris into Deathleaper.",
        },
        "rift_biomass": {
            "name": "Rift Biomass",
            "category": "material",
            "icon": "res://assets/ui/icons/rift_biomass.png",
            "desc": "Stabilized alien bio-matter dropped by Swarm encounters. Exchange with Prof. Von Valencius for evolution stones and Rift relics.",
        },
    }
    data["key_items"] = {
        "synapse_dampener": {
            "name": "Synapse Dampener",
            "category": "key",
            "icon": "res://assets/ui/icons/synapse_dampener.png",
            "desc": "Synthesized by Prof. Von Valencius from 10 Swarm Paleodex entries. Nullifies the psychic static blocking the inner Basalt Chasm Chrono-Rift.",
        },
        "hive_mind_master_emblem": {
            "name": "Hive Mind Master Emblem",
            "category": "key",
            "icon": "res://assets/ui/icons/hive_mind_master_emblem.png",
            "desc": "Awarded for severing the Swarmlord's signal in Operation Synapse. Unlocks tracking for the 5 Mythic Rift Echo apex hunts.",
        },
    }
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"OK: Updated {path} with Operation Synapse evolution & key items")


def build_operation_synapse_quest_json():
    quest = {
        "schema_version": 1,
        "quest_id": "operation_synapse",
        "title": "Operation Synapse",
        "subtitle": "The Shadow in the Amber",
        "unlock_condition": {
            "flag": "champion_defeated",
            "value": True,
            "also_accept_flag": "epoch_council_cleared",
            "auto_trigger_on_load": True,
        },
        "lore_bridge": "The residual temporal surge from the Obsidian Syndicate's experiments fractures the Basalt Chasm Chrono-Rift, pulling in an extra-galactic Apex Extinction Swarm drawn to the Kindle Isles' dense prehistoric biomass and amber energy — 'The Shadow in the Amber'.",
        "acts": [
            {
                "act": 1,
                "id": "act_1_basalt_tremor",
                "title": "Act I — The Basalt Tremor",
                "objective": "Report to Prof. Von Valencius's Lab in Basalt Haven after the amber seismograph alert.",
                "comms_alert": "INCOMING LAB COMMS — PROF. VON VALENCIUS: 'Champion! Our amber seismographs just spiked off the charts! Return to my lab in Basalt Haven immediately!'",
                "briefing_dialogue": [
                    {
                        "speaker": "PROF. VON VALENCIUS",
                        "portrait_id": "valencius",
                        "lines": [
                            "Thank goodness you made it back from the Hall of Fame, Champion. The Obsidian Syndicate's temporal surge left a deeper fracture than we feared.",
                            "The Basalt Chasm Chrono-Rift has cracked wide open—and my amber seismographs are picking up a synchronized, alien telepathic pulse. I'm calling it 'The Shadow in the Amber.'",
                        ],
                    },
                    {
                        "speaker": "RIVAL VEX",
                        "portrait_id": "vex",
                        "lines": [
                            "It's not just readings, Professor! I just scouted Cycad Trail—armored purple-carapace swarms are pouring out and driving wild Mesozoic dinosaurs out of their nests!",
                            "I've flagged every hot zone on your World Map. Let's push them back before they strip the Kindle Isles dry!",
                        ],
                    },
                    {
                        "speaker": "PROF. VON VALENCIUS",
                        "portrait_id": "valencius",
                        "lines": [
                            "The psychic static at the Rift entrance is too dense to enter safely right now. Investigate the Synapse Anomaly Zones across the Kindle Isles and register at least 10 distinct Swarm bio-forms in your Paleodex.",
                            "Bring me that telemetry—and any Rift Biomass you collect—and I will synthesize a Synapse Dampener to breach the inner Chrono-Rift!",
                        ],
                    },
                ],
                "unlocks": ["synapse_anomaly_zones", "world_map_synapse_markers"],
            },
            {
                "act": 2,
                "id": "act_2_containing_vanguard",
                "title": "Act II — Containing the Vanguard",
                "objective": "Capture or register at least 10 distinct Swarm bio-forms in the Paleodex, then return to Prof. Von Valencius for the Synapse Dampener.",
                "required_swarm_registrations": 10,
                "reward_key_item": "synapse_dampener",
                "synthesis_dialogue": [
                    {
                        "speaker": "PROF. VON VALENCIUS",
                        "portrait_id": "valencius",
                        "lines": [
                            "Extraordinary fieldwork! With 10 distinct Swarm bio-forms logged in your Paleodex, my amber harmonic array has isolated their synaptic carrier wave!",
                            "Take the SYNAPSE DAMPENER! It shields your mind and party from the Hive static blocking the inner Basalt Chasm Chrono-Rift.",
                            "Head into the Basalt Chasm Chrono-Rift and sever all 3 Synapse Spires anchoring the invasion—and remember, you can trade Rift Biomass with me anytime for rare evolution stones.",
                        ],
                    },
                ],
            },
            {
                "act": 3,
                "id": "act_3_crusher_gauntlet",
                "title": "Act III — The Crusher Gauntlet",
                "objective": "Enter the Basalt Chasm Chrono-Rift with the Synapse Dampener and sever all 3 Synapse Spires (Lv. 70–82).",
                "dungeon_scene": "res://scenes/landmarks/BasaltChasmChronoRift.tscn",
                "required_key_item": "synapse_dampener",
                "level_range": [70, 82],
                "chambers": [
                    {
                        "chamber_id": "chamber_1_spire",
                        "spire_id": "synapse_spire_alpha",
                        "title": "Chamber I — Outer Bio-Trench",
                        "fixed_guardians": [
                            {"species_id": "exocrine", "level": 72},
                            {"species_id": "haruspex", "level": 74},
                        ],
                        "roaming_encounters": [
                            {"species_id": "tyrant_guard", "level": 71},
                            {"species_id": "warriarch", "level": 70},
                        ],
                    },
                    {
                        "chamber_id": "chamber_2_spire",
                        "spire_id": "synapse_spire_beta",
                        "title": "Chamber II — Synaptic Choir Vault",
                        "fixed_guardians": [
                            {"species_id": "maleceptor", "level": 76},
                            {"species_id": "psychophage", "level": 77},
                        ],
                        "roaming_encounters": [
                            {"species_id": "tervigon", "level": 75},
                            {"species_id": "neurotyrant", "level": 76},
                        ],
                    },
                    {
                        "chamber_id": "chamber_3_spire",
                        "spire_id": "synapse_spire_gamma",
                        "title": "Chamber III — Apex Chitin Causeway",
                        "fixed_guardians": [
                            {"species_id": "toxicrene", "level": 80},
                        ],
                        "roaming_encounters": [
                            {"species_id": "tyrant_guard", "level": 78},
                            {"species_id": "screamer_killer", "level": 81},
                            {"species_id": "tervigon", "level": 79},
                        ],
                    },
                ],
            },
            {
                "act": 4,
                "id": "act_4_severing_hive_mind",
                "title": "Act IV — Severing the Hive Mind & Mythic Rift Echoes",
                "objective": "Confront #093 Swarmlord (Lv. 85) in the Rift Heart, stabilize the Chrono-Rift, and track the 5 optional Mythic Rift Echoes.",
                "climax_boss": {
                    "species_id": "swarmlord",
                    "dex_id": 93,
                    "level": 85,
                    "location": "Basalt Chasm Chrono-Rift — Rift Heart",
                    "signature_move": "bone_sabre_cleave",
                    "bonus_shiny_rolls": 2,
                },
                "reward_key_item": "hive_mind_master_emblem",
                "epilogue_dialogue": [
                    {
                        "speaker": "RIVAL VEX",
                        "portrait_id": "vex",
                        "lines": [
                            "You actually broke the Swarmlord's synaptic link! The purple haze over Cycad Trail vanished the instant the Rift Heart stabilized!",
                        ],
                    },
                    {
                        "speaker": "PROF. VON VALENCIUS",
                        "portrait_id": "valencius",
                        "lines": [
                            "The Kindle Isles owe you an immeasurable debt, Champion. Please accept the HIVE MIND MASTER EMBLEM in honor of Operation Synapse.",
                            "One final warning: stabilizing the Rift left 5 isolated Mythic Rift Echoes pulsing on your World Map—ancient apex bio-titans between Lv. 88 and Lv. 95. Seek them only when your team is ready!",
                        ],
                    },
                ],
            },
        ],
        "synapse_anomaly_zones": [
            {
                "zone_id": "basalt_chasm",
                "display_name": "Basalt Chasm",
                "map_zone_key": "basalt_haven",
                "map_coords": [132, 206],
                "danger_level": "Lv. 70+",
                "species_pool": ["hormite", "genestealth", "ravenite", "warriarch", "zoanthrope", "biovore", "carnifex", "tyrant_guard"],
            },
            {
                "zone_id": "cycad_trail",
                "display_name": "Cycad Trail",
                "map_zone_key": "route_1_triassic_basin",
                "map_coords": [198, 212],
                "danger_level": "Lv. 70+",
                "species_pool": ["hormite", "termite", "gargoyl", "ripper_swarm"],
            },
            {
                "zone_id": "sunken_ruins",
                "display_name": "Sunken Ruins",
                "map_zone_key": "route_5_coastal_lagoon",
                "map_coords": [290, 118],
                "danger_level": "Lv. 72+",
                "species_pool": ["termite", "genestealth", "lictoris", "zoanthrope", "neurotyrant", "neurolictor"],
            },
            {
                "zone_id": "sandy_hollow",
                "display_name": "Sandy Hollow",
                "map_zone_key": "route_8_obsidian_badlands",
                "map_coords": [150, 174],
                "danger_level": "Lv. 72+",
                "species_pool": ["ravenite", "carnifex", "trygore", "mawloc", "ripper_swarm"],
            },
            {
                "zone_id": "windy_ridges",
                "display_name": "Windy Ridges",
                "map_zone_key": "route_10_rimwatch_trail",
                "map_coords": [248, 190],
                "danger_level": "Lv. 74+",
                "species_pool": ["gargoyl", "parasite_of_mortrex", "harpy", "winged_hive_tyrant"],
            },
            {
                "zone_id": "shadow_woods",
                "display_name": "Shadow Woods",
                "map_zone_key": "route_4_amber_canopy",
                "map_coords": [304, 148],
                "danger_level": "Lv. 74+",
                "species_pool": ["hormite", "genestealth", "lictoris", "broodlord", "psychophage", "venomthrope", "deathleaper", "neurolictor"],
            },
            {
                "zone_id": "mossy_gorge",
                "display_name": "Mossy Gorge",
                "map_zone_key": "bogstilt",
                "map_coords": [162, 120],
                "danger_level": "Lv. 73+",
                "species_pool": ["termite", "warriarch", "biovore", "pyrovore", "venomthrope", "tervigon", "toxicrene", "ripper_swarm"],
            },
        ],
        "mythic_rift_echoes": [
            {
                "echo_id": "echo_old_one_eye",
                "species_id": "old_one_eye",
                "dex_id": 103,
                "display_name": "Old One Eye",
                "location_name": "Basalt Quarry Scarred Alpha",
                "zone_id": "route_8_obsidian_badlands",
                "map_coords": [140, 184],
                "level": 88,
                "signature_move": "harpoon_impale",
                "bonus_shiny_rolls": 2,
            },
            {
                "echo_id": "echo_norn_emissary",
                "species_id": "norn_emissary",
                "dex_id": 104,
                "display_name": "Norn Emissary",
                "location_name": "Psychic Rift Altar",
                "zone_id": "worldhearth_observatory",
                "map_coords": [286, 142],
                "level": 90,
                "signature_move": "psychic_overload",
                "bonus_shiny_rolls": 2,
            },
            {
                "echo_id": "echo_norn_assimilator",
                "species_id": "norn_assimilator",
                "dex_id": 105,
                "display_name": "Norn Assimilator",
                "location_name": "Steel Rift Altar",
                "zone_id": "route_7_storm_glass_caverns",
                "map_coords": [154, 142],
                "level": 90,
                "signature_move": "harpoon_impale",
                "bonus_shiny_rolls": 2,
            },
            {
                "echo_id": "echo_hierotitan",
                "species_id": "hierotitan",
                "dex_id": 94,
                "display_name": "Hierotitan",
                "location_name": "Deep Core Ground Apex",
                "zone_id": "route_6_volcanic_caldera",
                "map_coords": [212, 164],
                "level": 92,
                "signature_move": "bio_titan_barrage",
                "bonus_shiny_rolls": 2,
            },
            {
                "echo_id": "echo_harridan",
                "species_id": "harridan",
                "dex_id": 117,
                "display_name": "Harridan",
                "location_name": "Windy Ridges Sky Apex",
                "zone_id": "drakeperch_spire",
                "map_coords": [336, 224],
                "level": 95,
                "signature_move": "bio_titan_barrage",
                "bonus_shiny_rolls": 2,
            },
        ],
        "biomass_exchange": [
            {"item_id": "sky_stone", "name": "Sky Stone", "cost": 4},
            {"item_id": "fire_stone", "name": "Fire Stone", "cost": 4},
            {"item_id": "dusk_stone", "name": "Dusk Stone", "cost": 5},
            {"item_id": "synapse_shard", "name": "Synapse Shard", "cost": 5},
            {"item_id": "deep_core_stone", "name": "Deep Core Stone", "cost": 6},
            {"item_id": "shadow_mantle", "name": "Shadow Mantle", "cost": 8},
        ],
    }
    out = QUESTS_DIR / "operation_synapse.json"
    out.write_text(json.dumps(quest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"OK: Wrote {out}")


def main():
    assert len(BIOFORMS) == 37, f"Expected 37 bio-forms, got {len(BIOFORMS)}"
    build_all_sprites()
    build_item_icons()
    update_pokemon_data_json()
    update_shiny_palettes_json()
    update_signature_vfx_registry_json()
    update_items_json()
    build_operation_synapse_quest_json()


if __name__ == "__main__":
    main()
