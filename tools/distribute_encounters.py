#!/usr/bin/env python3
"""
Amber Epoch — Automated Biome, Amber Hollow & Chrono-Rift Encounter Distributor
(tools/distribute_encounters.py).

Reads synced Pokémon species from:
  1. data/pokemon/*.json (if present)
  2. data/imported_official_species.json (PokéAPI-synced roster)
Cross-references legendary/mythical/Ultra Beast/Paradox registries so sub-600 BST
legendaries route cleanly into Chrono-Rift Portals, preserves the 13 WorldMapUI
archipelago pools in data/route_encounters.json, and writes:
  - data/route_encounters.json
  - data/pokemon_locations.json (with special locations for Rotom, Ambree, Chonk 2.0)
"""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
SYNCED_SPECIES_DIR = DATA_DIR / "pokemon"
IMPORTED_OFFICIAL_PATH = DATA_DIR / "imported_official_species.json"
ROUTE_OUT = DATA_DIR / "route_encounters.json"
LOC_OUT = DATA_DIR / "pokemon_locations.json"

TYPE_TO_ZONE = {
    "normal":   "route_1_triassic_basin",
    "flying":   "route_2_triassic_basin",
    "bug":      "route_3_amber_canopy",
    "grass":    "route_4_amber_canopy",
    "water":    "route_5_coastal_lagoon",
    "fire":     "route_6_volcanic_caldera",
    "electric": "route_7_storm_glass_caverns",
    "steel":    "route_7_storm_glass_caverns",
    "rock":     "route_8_obsidian_badlands",
    "ground":   "route_8_obsidian_badlands",
    "ice":      "route_9_glacial_ridge",
    "fighting": "route_10_rimwatch_trail",
    "poison":   "route_10_rimwatch_trail",
    "dark":     "route_11_high_badlands",
    "psychic":  "worldhearth_observatory",
    "ghost":    "worldhearth_observatory",
    "fairy":    "worldhearth_observatory",
    "dragon":   "drakeperch_spire",
}

ZONE_LABELS = {
    "route_1_triassic_basin":      "Route 1 (Triassic Basin)",
    "route_2_triassic_basin":      "Route 2 (Triassic Basin)",
    "route_3_amber_canopy":        "Route 3 (Amber Canopy)",
    "route_4_amber_canopy":        "Route 4 (Amber Canopy)",
    "route_5_coastal_lagoon":      "Route 5 (Coastal Lagoon)",
    "route_6_volcanic_caldera":    "Route 6 (Volcanic Caldera)",
    "route_7_storm_glass_caverns": "Route 7 (Storm-Glass Caverns)",
    "route_8_obsidian_badlands":   "Route 8 (Obsidian Badlands)",
    "route_9_glacial_ridge":       "Route 9 (Glacial Ridge)",
    "route_10_rimwatch_trail":     "Route 10 (Rimwatch Trail)",
    "route_11_high_badlands":      "Route 11 (High Badlands)",
    "worldhearth_observatory":     "Worldhearth Observatory",
    "drakeperch_spire":            "Drakeperch Spire",
    "amber_hollows":               "Daily Amber Hollows (Routes 2, 4, 6, 8, 10)",
    "chrono_rift_portals":         "Chrono-Rift Portals (World Map)",
}

ARCHIPELAGO_CROWN_KEYS = (
    "fernhollow",
    "basalt_haven",
    "ochrebasin",
    "sparkcrag",
    "ashcradle",
    "bogstilt",
    "frosthearth",
    "tideglass_cove",
    "cycad_spire",
    "drakeperch",
    "rimwatch_camp",
    "geyserwind_hall",
    "obsidian_ossuary",
)

SPECIAL_LOCATION_OVERRIDES = {
    "rotom":       "Team Talon Outpost Monitor",
    "rotom_heat":  "Rotom Catalog (Team Talon Outpost / Sparkcrag Guildhall)",
    "rotom_wash":  "Rotom Catalog (Team Talon Outpost / Sparkcrag Guildhall)",
    "rotom_frost": "Rotom Catalog (Team Talon Outpost / Sparkcrag Guildhall)",
    "rotom_fan":   "Rotom Catalog (Team Talon Outpost / Sparkcrag Guildhall)",
    "rotom_mow":   "Rotom Catalog (Team Talon Outpost / Sparkcrag Guildhall)",
    "chonk_2_0":   "Basalt Haven · Obsidian Badlands (Rock)",
}

# Act 1 Prehistoric Protection: Amber Epoch Triassic/Canopy originals keep 70% weight
# on Routes 1-3, with ported Gen 1-9 Pokémon sharing the remaining 30% pool.
ACT1_PREHISTORIC_SPAWN_WEIGHTS = {
    "route_1_triassic_basin": {
        "original_weight": 0.70,
        "ported_weight": 0.30,
        "originals": [
            {"species_id": "microrapt",   "weight": 26, "min_lvl": 3, "max_lvl": 6},
            {"species_id": "sapshell",    "weight": 20, "min_lvl": 3, "max_lvl": 6},
            {"species_id": "trilobug",    "weight": 14, "min_lvl": 3, "max_lvl": 6},
            {"species_id": "archaoplume", "weight": 10, "min_lvl": 4, "max_lvl": 6},
        ],
    },
    "route_2_triassic_basin": {
        "original_weight": 0.70,
        "ported_weight": 0.30,
        "originals": [
            {"species_id": "microrapt",   "weight": 26, "min_lvl": 4, "max_lvl": 7},
            {"species_id": "sapshell",    "weight": 20, "min_lvl": 4, "max_lvl": 7},
            {"species_id": "trilobug",    "weight": 14, "min_lvl": 4, "max_lvl": 7},
            {"species_id": "archaoplume", "weight": 10, "min_lvl": 5, "max_lvl": 7},
        ],
    },
    "route_3_amber_canopy": {
        "original_weight": 0.70,
        "ported_weight": 0.30,
        "originals": [
            {"species_id": "microrapt",   "weight": 22, "min_lvl": 16, "max_lvl": 22},
            {"species_id": "archaoplume", "weight": 20, "min_lvl": 17, "max_lvl": 23},
            {"species_id": "pteravolt",   "weight": 14, "min_lvl": 18, "max_lvl": 24},
            {"species_id": "sapshell",    "weight": 14, "min_lvl": 16, "max_lvl": 22},
        ],
    },
}


def _collect_special_legendary_ids() -> set[str]:
    """Cross-reference Legendary / Chrono-Rift / UB / Paradox / Anomaly registries."""
    special: set[str] = set()
    for fname in (
        "chrono_rift_legendaries.json",
        "ultra_beasts.json",
        "ancient_paradox.json",
        "exclusive_anomalies.json",
        "original_legendaries.json",
    ):
        p = DATA_DIR / fname
        if p.exists():
            _extract_species_ids(json.loads(p.read_text(encoding="utf-8")), special)
    return special


def _extract_species_ids(obj, out: set[str]) -> None:
    if isinstance(obj, dict):
        for k in ("species_id", "id"):
            val = obj.get(k)
            if isinstance(val, str) and val.strip():
                out.add(val.strip().lower())
        for v in obj.values():
            _extract_species_ids(v, out)
    elif isinstance(obj, list):
        for item in obj:
            _extract_species_ids(item, out)


def _load_synced_species() -> dict[str, dict]:
    species_map: dict[str, dict] = {}
    if IMPORTED_OFFICIAL_PATH.exists():
        raw = json.loads(IMPORTED_OFFICIAL_PATH.read_text(encoding="utf-8"))
        entries = raw.get("species", raw) if isinstance(raw, dict) else {}
        if isinstance(entries, dict):
            for k, mon in entries.items():
                if isinstance(mon, dict):
                    sid = str(mon.get("species_id") or k).strip().lower()
                    species_map[sid] = mon
    if SYNCED_SPECIES_DIR.exists():
        for path in sorted(SYNCED_SPECIES_DIR.glob("*.json")):
            mon = json.loads(path.read_text(encoding="utf-8"))
            if isinstance(mon, dict):
                sid = str(mon.get("species_id") or path.stem).strip().lower()
                species_map[sid] = mon
    return species_map


def main() -> None:
    preserved_archipelago: dict[str, list[str]] = {}
    if ROUTE_OUT.exists():
        existing = json.loads(ROUTE_OUT.read_text(encoding="utf-8"))
        if isinstance(existing, dict):
            for k in ARCHIPELAGO_CROWN_KEYS:
                if k in existing and isinstance(existing[k], list):
                    preserved_archipelago[k] = list(existing[k])

    routes: dict[str, list[str]] = {}
    for k, v in preserved_archipelago.items():
        routes[k] = v
    for zone in ZONE_LABELS:
        routes[zone] = []

    locations: dict[str, str] = {}
    special_legendaries = _collect_special_legendary_ids()
    species_map = _load_synced_species()

    if not species_map:
        print(f"No synced species found in {IMPORTED_OFFICIAL_PATH} or {SYNCED_SPECIES_DIR}")
        return

    for sid in sorted(species_map.keys()):
        mon = species_map[sid]
        types = [str(t).strip().lower() for t in mon.get("types", ["normal"]) if str(t).strip()]
        if not types:
            types = ["normal"]
        base_stats = mon.get("base_stats", {})
        bst = sum(int(v) for v in base_stats.values() if isinstance(v, (int, float)))
        is_legend = (
            bool(mon.get("is_legendary", False))
            or bool(mon.get("is_mythical", False))
            or sid in special_legendaries
            or sid.split("_")[0] in special_legendaries
        )

        if is_legend or bst >= 600:
            zone = "chrono_rift_portals"
        elif bst >= 530:
            zone = "amber_hollows"
        elif types[0] == "normal" and "flying" in types:
            zone = "route_2_triassic_basin"
        else:
            zone = TYPE_TO_ZONE.get(types[0], "route_1_triassic_basin")

        routes[zone].append(sid)
        locations[sid] = SPECIAL_LOCATION_OVERRIDES.get(sid, ZONE_LABELS[zone])

    # Signature custom species & static encounters (Ambree line, Rotom & forms, Chonk 2.0)
    for k, loc_str in SPECIAL_LOCATION_OVERRIDES.items():
        locations[k] = loc_str

    ambree_path = DATA_DIR / "ambree_evolutions.json"
    if ambree_path.exists():
        amb_data = json.loads(ambree_path.read_text(encoding="utf-8"))
        locations["ambree"] = "Route 1 (Triassic Basin) · Fernhollow"
        if "ambree" not in routes["route_1_triassic_basin"]:
            routes["route_1_triassic_basin"].append("ambree")
        for trig, spec in (amb_data.get("evolutions", {}) or {}).items():
            esid = str(spec.get("species_id", "")).strip().lower()
            if esid:
                if trig == "friendship":
                    locations[esid] = "Evolve Ambree (High Friendship ≥ 220)"
                else:
                    plate_label = trig.replace("_", " ").title()
                    locations[esid] = f"Evolve Ambree with {plate_label}"

    if (DATA_DIR / "chonk_2_0.json").exists():
        if "chonk_2_0" not in routes["route_8_obsidian_badlands"]:
            routes["route_8_obsidian_badlands"].append("chonk_2_0")

    # Populate original Kindle Isles archipelago pools into locations if not already mapped
    arch_labels = {
        "fernhollow": "Fernhollow (Triassic Basin)",
        "basalt_haven": "Basalt Haven (Triassic Frontier)",
        "ochrebasin": "Ochre Basin (Excavation Quarry)",
        "sparkcrag": "Sparkcrag City & Storm-Glass Caverns",
        "ashcradle": "Ashcradle (Volcanic Caldera)",
        "bogstilt": "Bogstilt (Mire Marsh)",
        "frosthearth": "Frosthearth (Glacial Ridge)",
        "tideglass_cove": "Tideglass Cove (Coastal Lagoon)",
        "cycad_spire": "Cycad Spire (Amber Canopy)",
        "drakeperch": "Drakeperch & Drakeperch Spire",
        "rimwatch_camp": "Rimwatch Camp (Rimwatch Trail)",
        "geyserwind_hall": "Geyserwind Hall (High Badlands)",
        "obsidian_ossuary": "Obsidian Ossuary (Chrono-Rift Reach)",
    }
    for arch_z, sp_list in preserved_archipelago.items():
        lbl = arch_labels.get(arch_z, arch_z.replace("_", " ").title())
        for sp in sp_list:
            sid = str(sp).strip().lower()
            if sid and sid not in locations:
                locations[sid] = lbl

    # Embed Act 1 70/30 prehistoric weight metadata alongside route pools
    routes_output = dict(routes)
    routes_output["_act1_spawn_weights"] = ACT1_PREHISTORIC_SPAWN_WEIGHTS

    ROUTE_OUT.write_text(json.dumps(routes_output, indent=2) + "\n", encoding="utf-8")
    LOC_OUT.write_text(json.dumps(locations, indent=2) + "\n", encoding="utf-8")
    print(f"Distributed {len(locations)} Pokémon across {len(ZONE_LABELS)} biome zones (+{len(preserved_archipelago)} WorldMap archipelago pools preserved; Act 1 Routes 1-3 locked 70% Original / 30% Ported).")


if __name__ == "__main__":
    main()
