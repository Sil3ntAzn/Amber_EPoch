#!/usr/bin/env python3
"""
Amber Epoch — Pokémon Coverage & Orphan Audit (tools/audit_pokemon_coverage.py)

Verifies that every synced/official Pokémon species in data/pokemon/*.json and
data/imported_official_species.json (plus custom special species) has a valid
catch/encounter location in data/pokemon_locations.json and route/portal placement
in data/route_encounters.json, and checks that Act 1 Routes 1-3 preserve the 70/30
prehistoric original vs ported weight split.
"""

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA_DIR = ROOT / "data"
POKEMON_DIR = DATA_DIR / "pokemon"
IMPORTED_PATH = DATA_DIR / "imported_official_species.json"
ROUTES_PATH = DATA_DIR / "route_encounters.json"
LOCATIONS_PATH = DATA_DIR / "pokemon_locations.json"
CANON_DOMAINS_PATH = DATA_DIR / "legendary_canon_domains.json"


def load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def main() -> int:
    print("=== AMBER EPOCH: POKEMON COVERAGE & ORPHAN AUDIT ===")
    routes = load_json(ROUTES_PATH)
    locations = load_json(LOCATIONS_PATH)
    canon_domains = load_json(CANON_DOMAINS_PATH)

    if not isinstance(routes, dict) or not routes:
        print(f"[FAIL] Missing or empty {ROUTES_PATH}")
        return 1
    if not isinstance(locations, dict) or not locations:
        print(f"[FAIL] Missing or empty {LOCATIONS_PATH}")
        return 1

    # Gather every synced Pokémon species
    all_synced: set[str] = set()
    if IMPORTED_PATH.exists():
        imp = load_json(IMPORTED_PATH)
        entries = imp.get("species", imp) if isinstance(imp, dict) else {}
        if isinstance(entries, dict):
            for k, v in entries.items():
                if isinstance(v, dict):
                    all_synced.add(str(v.get("species_id") or k).strip().lower())
    if POKEMON_DIR.exists():
        for p in sorted(POKEMON_DIR.glob("*.json")):
            d = load_json(p)
            if isinstance(d, dict):
                all_synced.add(str(d.get("species_id") or p.stem).strip().lower())

    # Gather all species placed into any route, hollow, archipelago pool, or Chrono-Rift portal
    placed_in_routes: set[str] = set()
    for k, val in routes.items():
        if k.startswith("_"):
            continue
        if isinstance(val, list):
            for sid in val:
                placed_in_routes.add(str(sid).strip().lower())

    orphans_location: list[str] = []
    orphans_route: list[str] = []
    for sid in sorted(all_synced):
        if sid not in locations or not str(locations[sid]).strip():
            orphans_location.append(sid)
        if sid not in placed_in_routes and sid not in canon_domains:
            orphans_route.append(sid)

    # Verify Act 1 70/30 prehistoric weight metadata in route_encounters.json
    act1_meta = routes.get("_act1_spawn_weights", {})
    act1_ok = True
    for rkey in ("route_1_triassic_basin", "route_2_triassic_basin", "route_3_amber_canopy"):
        cfg = act1_meta.get(rkey, {})
        if abs(float(cfg.get("original_weight", 0.0)) - 0.70) > 0.001 or abs(float(cfg.get("ported_weight", 0.0)) - 0.30) > 0.001:
            act1_ok = False

    print(f"Synced Species Audited : {len(all_synced)}")
    print(f"Location Entries       : {len(locations)}")
    print(f"Canon Legendary Domains: {len(canon_domains)}")
    print(f"Orphaned (No Location) : {len(orphans_location)}")
    print(f"Orphaned (No Route)    : {len(orphans_route)}")
    print(f"Act 1 70/30 Weights OK : {act1_ok}")

    if orphans_location:
        print(f"[FAIL] Missing location entries: {orphans_location[:15]}")
    if orphans_route:
        print(f"[FAIL] Missing route/portal placement: {orphans_route[:15]}")
    if not act1_ok:
        print("[FAIL] Missing or invalid _act1_spawn_weights (expected 0.70 / 0.30 for Routes 1-3)")

    ok = (len(orphans_location) == 0) and (len(orphans_route) == 0) and act1_ok
    print("RESULT:", "PASSED (0 orphaned Pokemon)" if ok else "FAILED")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
