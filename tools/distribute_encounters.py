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
    # Prehistoric Amber Otter Line (#052-#054)
    "ottebble":    "Amber Marsh · Tidepool Coast (Lilypools)",
    "lutrickle":   "Tidepool Coast (Sunlit Riverbanks) · Evolve Ottebble (Lv. 22)",
    "enhydrug":    "Amber Marsh (Rare Lilypools) · Evolve Lutrickle (Lv. 42)",
    # Original Amber Epoch Mesozoic Roster (SPECIES_BASE_DATA)
    "kindlony":          "Starter Gift (Prof. Von Valencius) · Daily Amber Hollows",
    "pyrodon":           "Evolve Kindlony (Lv. 16) · Ashcradle (Volcanic Caldera)",
    "finnyx":            "Starter Gift (Prof. Von Valencius) · Daily Amber Hollows",
    "tidalyx":           "Evolve Finnyx (Lv. 16) · Tideglass Cove (Coastal Lagoon)",
    "cycylo":            "Starter Gift (Prof. Von Valencius) · Daily Amber Hollows",
    "verdalo":           "Evolve Cycylo (Lv. 16) · Amber Canopy",
    "microrapt":         "Route 1 (Triassic Basin) · Fernhollow · Sunlit Canopy",
    "sapshell":          "Route 1 (Triassic Basin) · Amber Marsh · Sunlit Canopy",
    "trilobug":          "Route 1 (Triassic Basin) · Amber Marsh · Basalt Caldera",
    "archaoplume":       "Route 1 (Triassic Basin) · Sunlit Canopy · Shaking Grass",
    "amberglow":         "Route 1 (Night) · Amber Marsh (Night) · Tidepool Coast (Night)",
    "nectaraptor":       "Ochre Basin · Amber Canopy · Evolve Microrapt",
    "resinmaw":          "Ochre Basin · Basalt Caldera · Evolve Sapshell",
    "cycadwing":         "Cycad Spire · Amber Canopy · Evolve Archaoplume",
    "gildodon":          "Drakeperch · Shaking Grass Phenomenon",
    "velorix":           "Basalt Caldera · Obsidian Peak · Shaking Grass",
    "ankylith":          "Amber Marsh · Basalt Caldera · Ochre Basin",
    "pteravolt":         "Sunlit Canopy · Sparkcrag · Obsidian Peak",
    "tricerock":         "Ochre Basin · Basalt Caldera · Obsidian Peak",
    "spinosurge":        "Tidepool Coast · Super Paleo Rod (Night) · Obsidian Peak",
    "cryodon":           "Frosthearth · Obsidian Peak (Day & Night)",
    "nautilore":         "Amber Marsh · Tidepool Coast · Paleo Rod Fishing",
    "thalassor":         "Tidepool Coast · Geyserwind Hall · Paleo Rod Fishing",
    "calderex":          "Rimwatch Camp · Evolve Pyrodon / Apex Caldera",
    "ashenmaw":          "Dynamic Weather Exclusive — Volcanic Ashfall",
    "monsoodon":         "Dynamic Weather Exclusive — Tropical Rain",
    "fulgurops":         "Dynamic Weather Exclusive — Amber Storm",
    "ignition_fossil":   "Act I Story Fossil Sanctuary · Chrono-Rift Rematch",
    "conduit_fossil":    "Act II Story Fossil Sanctuary · Chrono-Rift Rematch",
    "extinction_fossil": "Act III Story Fossil Sanctuary · Chrono-Rift Rematch",
    "crystal_onix":      "Sparkcrag Storm-Glass Caverns (Static Crystal Anomaly)",
    "armored_mewtwo":    "Obsidian Ossuary · Chrono-Rift (Canon Domains Tier)",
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
    """Cross-reference Legendary / Chrono-Rift / UB / Paradox / Anomaly / Canon Domain registries."""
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
    domains_p = DATA_DIR / "legendary_canon_domains.json"
    if domains_p.exists():
        raw_d = json.loads(domains_p.read_text(encoding="utf-8"))
        if isinstance(raw_d, dict):
            for k in raw_d.keys():
                sid = str(k).strip().lower()
                if sid and sid not in ("rotom", "dragonite"):
                    special.add(sid)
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

        # Progression BST Guardrails: keep fully evolved / 400+ BST powerhouses out of Act 1 starter routes
        # so Lv. 5 starters on Routes 1-2 never face Kangaskhan/Tauros/Chansey/Pidgeot or Scizor/Heracross on Route 3.
        if zone in ("route_1_triassic_basin", "route_2_triassic_basin"):
            if bst >= 500:
                zone = "amber_hollows"
            elif bst > 450:
                zone = "route_11_high_badlands"
            elif bst > 360:
                zone = "route_4_amber_canopy" if zone == "route_2_triassic_basin" else "route_8_obsidian_badlands"
        elif zone == "route_3_amber_canopy":
            if bst > 455:
                zone = "route_10_rimwatch_trail"
            elif bst > 425:
                zone = "route_8_obsidian_badlands"
        elif zone == "route_4_amber_canopy":
            if bst > 460:
                zone = "route_10_rimwatch_trail"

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

    # Populate all 16 Original & Fossil Legendaries from data/original_legendaries.json
    orig_leg_path = DATA_DIR / "original_legendaries.json"
    if orig_leg_path.exists():
        orig_raw = json.loads(orig_leg_path.read_text(encoding="utf-8"))
        if isinstance(orig_raw, dict):
            for sid, ldata in (orig_raw.get("legendaries", {}) or {}).items():
                clean_sid = str(sid).strip().lower()
                if not clean_sid or not isinstance(ldata, dict):
                    continue
                if bool(ldata.get("is_roamer", False)) or clean_sid == "fulguiraptor":
                    locations[clean_sid] = "Roaming Kindle Isles (Track via World Map Radar)"
                else:
                    loc_lbl = str(ldata.get("location_label") or ldata.get("shrine_name") or ldata.get("map_zone_id") or "Kindle Isles Shrine").strip()
                    locations[clean_sid] = f"{loc_lbl} (Static Legendary Shrine)"

    # Populate all 37 Operation Synapse Bio-Forms (#081-#117)
    pdata_path = DATA_DIR / "pokemon_data.json"
    syn_path = DATA_DIR / "quests" / "operation_synapse.json"
    if pdata_path.exists() and syn_path.exists():
        pdata = json.loads(pdata_path.read_text(encoding="utf-8"))
        syn = json.loads(syn_path.read_text(encoding="utf-8"))
        syn_zone_map: dict[str, list[str]] = {}
        for z in syn.get("synapse_anomaly_zones", []) or []:
            z_name = str(z.get("display_name", z.get("zone_id", "Synapse Anomaly")))
            for sp in z.get("species_pool", []) or []:
                syn_zone_map.setdefault(str(sp).strip().lower(), []).append(z_name)
        syn_echo_map: dict[str, str] = {}
        for me in syn.get("mythic_rift_echoes", []) or []:
            syn_echo_map[str(me.get("species_id", "")).strip().lower()] = str(me.get("location_name", "Chrono-Rift Echo"))
        syn_evo_map: dict[str, str] = {}
        if isinstance(pdata, dict):
            for _, mon_v in pdata.items():
                if not isinstance(mon_v, dict):
                    continue
                if str(mon_v.get("expansion", "")).lower() != "operation_synapse" and not (81 <= int(mon_v.get("dex_id", 0)) <= 117):
                    continue
                pre_name = str(mon_v.get("name", mon_v.get("species_id", ""))).strip()
                for ev in mon_v.get("evolutions", []) or []:
                    if isinstance(ev, dict):
                        tgt = str(ev.get("into") or ev.get("to") or "").strip().lower().replace(" ", "_").replace("-", "_")
                        cond = str(ev.get("condition") or ev.get("item") or (f"Lv. {ev.get('level')}" if ev.get("level") else "")).strip()
                        if tgt:
                            syn_evo_map[tgt] = f"Evolve {pre_name} ({cond})" if cond else f"Evolve {pre_name}"
            for _, mon_v in pdata.items():
                if not isinstance(mon_v, dict):
                    continue
                if str(mon_v.get("expansion", "")).lower() != "operation_synapse" and not (81 <= int(mon_v.get("dex_id", 0)) <= 117):
                    continue
                sid = str(mon_v.get("species_id") or mon_v.get("name", "")).strip().lower().replace(" ", "_").replace("-", "_")
                if not sid:
                    continue
                if sid == "swarmlord":
                    locations[sid] = "Operation Synapse · Basalt Chasm Chrono-Rift (Rift Heart Boss)"
                elif sid in ("exocrine", "haruspex", "maleceptor"):
                    locations[sid] = "Operation Synapse · Basalt Chasm Chrono-Rift (Spire Guardian & Anomaly)"
                elif sid in syn_echo_map:
                    locations[sid] = f"Operation Synapse · Mythic Rift Echo ({syn_echo_map[sid]})"
                elif sid in syn_zone_map:
                    z_str = ", ".join(syn_zone_map[sid][:3])
                    evo_suf = f" · {syn_evo_map[sid]}" if sid in syn_evo_map else ""
                    locations[sid] = f"Operation Synapse · {z_str} (Anomaly){evo_suf}"
                elif sid in syn_evo_map:
                    locations[sid] = f"Operation Synapse · {syn_evo_map[sid]}"
                else:
                    locations[sid] = "Operation Synapse · Basalt Chasm Chrono-Rift"

    # Populate all 154 Canon Legendary Domains so every Wave 2-5 Legendary/Mythical has a clear Paleodex location
    domains_path = DATA_DIR / "legendary_canon_domains.json"
    if domains_path.exists():
        domains_raw = json.loads(domains_path.read_text(encoding="utf-8"))
        if isinstance(domains_raw, dict):
            for sid, bp in domains_raw.items():
                clean_sid = str(sid).strip().lower()
                if not clean_sid or not isinstance(bp, dict):
                    continue
                d_name = str(bp.get("domain_name", "Canon Legendary Domain")).strip()
                if clean_sid not in locations:
                    locations[clean_sid] = f"Chrono-Rift Portals (World Map) · {d_name}"
                elif locations[clean_sid] == ZONE_LABELS["chrono_rift_portals"] and d_name:
                    locations[clean_sid] = f"Chrono-Rift Portals (World Map) · {d_name}"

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
