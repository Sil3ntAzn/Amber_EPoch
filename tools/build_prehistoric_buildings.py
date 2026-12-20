"""
Modular Prehistoric Building Sprite Cutout & Prefab Scene Builder for Amber Epoch.
- Cuts out crisp transparent RGBA pixel-art PNGs from generated magenta-backed building renders
  into res://assets/buildings/modular/*.png (preserving exact crisp pixel outlines & zero fringe).
- Builds cohesive biome-styled pixel variants (MedBayMartCombo, Storm-Glass/Mire/Glacier/Apex Arenas).
- Emits all 30 reusable modular PrehistoricBuildingPrefab .tscn scenes under res://scenes/world/buildings/.
"""

import collections
import glob
import os
from pathlib import Path
from PIL import Image, ImageEnhance
import numpy as np

PROJECT_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
BRAIN_DIR = Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630")
MODULAR_ART_DIR = PROJECT_ROOT / "assets" / "buildings" / "modular"
PREFAB_DIR = PROJECT_ROOT / "scenes" / "world" / "buildings"

MODULAR_ART_DIR.mkdir(parents=True, exist_ok=True)
PREFAB_DIR.mkdir(parents=True, exist_ok=True)


def find_latest_brain_img(pattern: str) -> Path | None:
    matches = sorted(glob.glob(str(BRAIN_DIR / pattern)))
    return Path(matches[-1]) if matches else None


def cutout_magenta_sprite(src_path: Path, dst_path: Path, target_w: int = 320) -> bool:
    """BFS floodfill chroma-key removal from perimeter magenta pixels + 2-pass halo cleanup + tight crop."""
    if not src_path or not src_path.exists():
        return False
    im = Image.open(src_path).convert("RGBA")
    arr = np.array(im, dtype=np.int16)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    # Detect background chroma-key color from image corners (handles pure #FF00FF or slight JPEG compression)
    corners = np.array([
        arr[0, 0, :3], arr[0, w - 1, :3], arr[h - 1, 0, :3], arr[h - 1, w - 1, :3],
        arr[4, 4, :3], arr[4, w - 5, :3], arr[h - 5, 4, :3], arr[h - 5, w - 5, :3],
    ])
    bg_rgb = np.median(corners, axis=0)
    dist_bg = np.sqrt(((arr[:, :, :3] - bg_rgb) ** 2).sum(axis=2))
    is_magenta = (
        (r > 135) & (b > 120) & (g < 130) & ((r - g) > 45) & ((b - g) > 38)
    ) | (dist_bg < 68.0)

    # Perimeter BFS floodfill so internal magenta/pink details (if any) stay intact
    bg_mask = np.zeros((h, w), dtype=bool)
    q = collections.deque()
    for x in range(w):
        if is_magenta[0, x]:
            bg_mask[0, x] = True
            q.append((0, x))
        if is_magenta[h - 1, x]:
            bg_mask[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_magenta[y, 0] and not bg_mask[y, 0]:
            bg_mask[y, 0] = True
            q.append((y, 0))
        if is_magenta[y, w - 1] and not bg_mask[y, w - 1]:
            bg_mask[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not bg_mask[ny, nx] and is_magenta[ny, nx]:
                bg_mask[ny, nx] = True
                q.append((ny, nx))

    # Also clear enclosed magenta holes (e.g., gaps between stilts or chimney brackets) that match pure corner magenta
    pure_mag = (r > 195) & (b > 180) & (g < 65) & ((r - g) > 135) & ((b - g) > 125)
    bg_mask |= pure_mag

    out = arr.copy()
    out[bg_mask, 3] = 0

    # 2-pass magenta fringe/bloom neutralization on boundary pixels adjacent to transparency
    for _ in range(2):
        alpha = out[:, :, 3]
        trans = alpha == 0
        adj = np.zeros((h, w), dtype=bool)
        adj[1:, :] |= trans[:-1, :]
        adj[:-1, :] |= trans[1:, :]
        adj[:, 1:] |= trans[:, :-1]
        adj[:, :-1] |= trans[:, 1:]
        ro, go, bo = out[:, :, 0], out[:, :, 1], out[:, :, 2]
        fringe = adj & (~trans) & (ro > 110) & (bo > 100) & ((np.minimum(ro, bo) - go) > 22)
        out[fringe, 3] = 0
        # Soft spill desaturation on remaining edge pixels with pink tint
        spill = adj & (out[:, :, 3] > 0) & ((np.minimum(ro, bo) - go) > 10)
        if np.any(spill):
            gray = ((ro[spill] + go[spill] + bo[spill]) // 3).astype(np.int16)
            out[spill, 0] = np.clip((ro[spill] + gray) // 2, 0, 255)
            out[spill, 2] = np.clip((bo[spill] + gray) // 2, 0, 255)

    # Tight bounding-box crop
    ys, xs = np.where(out[:, :, 3] > 0)
    if len(xs) == 0 or len(ys) == 0:
        return False
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    cropped = Image.fromarray(out[y0:y1, x0:x1].astype(np.uint8), mode="RGBA")

    # Downscale cleanly to consistent BW2 texel width (~target_w) keeping crisp silhouette edges
    cw, ch = cropped.size
    if cw > target_w:
        nh = max(16, int(round(ch * (target_w / float(cw)))))
        # Downscale RGB via BOX (clean pixel block averaging), threshold alpha for crisp pixel silhouette!
        resized = cropped.resize((target_w, nh), Image.Resampling.BOX)
        rarr = np.array(resized, dtype=np.uint8)
        rarr[:, :, 3] = np.where(rarr[:, :, 3] >= 128, 255, 0)
        # Re-crop tight after alpha threshold
        ays, axs = np.where(rarr[:, :, 3] > 0)
        if len(axs) > 0:
            cropped = Image.fromarray(rarr[int(ays.min()):int(ays.max()) + 1, int(axs.min()):int(axs.max()) + 1], mode="RGBA")
        else:
            cropped = resized

    cropped.save(dst_path)
    print(f"[CUTOUT] {dst_path.name}: {cropped.size} <- {src_path.name}")
    return True


def make_biome_variant(base_png: Path, dst_png: Path, rgb_mult: tuple[float, float, float], hue_shift: tuple[float, float, float] = (0.0, 0.0, 0.0), accent_glow: tuple[int, int, int] | None = None) -> None:
    """Create a distinct biome-themed pixel-art variant from an existing crisp RGBA sprite."""
    if not base_png.exists():
        return
    im = Image.open(base_png).convert("RGBA")
    arr = np.array(im, dtype=np.float32)
    mask = arr[:, :, 3] > 0
    r = arr[:, :, 0]
    g = arr[:, :, 1]
    b = arr[:, :, 2]

    # Identify warm emissive/fire pixels (high red & yellow) to remap for biome energy conduits!
    is_glow = mask & (r > 180) & (g > 75) & (b < 90)
    arr[mask, 0] = np.clip(r[mask] * rgb_mult[0] + hue_shift[0], 0, 255)
    arr[mask, 1] = np.clip(g[mask] * rgb_mult[1] + hue_shift[1], 0, 255)
    arr[mask, 2] = np.clip(b[mask] * rgb_mult[2] + hue_shift[2], 0, 255)

    if accent_glow is not None and np.any(is_glow):
        lum = (r[is_glow] * 0.5 + g[is_glow] * 0.5) / 255.0
        arr[is_glow, 0] = np.clip(accent_glow[0] * (0.45 + 0.65 * lum), 0, 255)
        arr[is_glow, 1] = np.clip(accent_glow[1] * (0.45 + 0.65 * lum), 0, 255)
        arr[is_glow, 2] = np.clip(accent_glow[2] * (0.45 + 0.65 * lum), 0, 255)

    out = Image.fromarray(arr.astype(np.uint8), mode="RGBA")
    out.save(dst_png)
    print(f"[VARIANT] {dst_png.name}: {out.size} <- {base_png.name}")


def make_medbay_mart_combo(med_png: Path, mart_png: Path, dst_png: Path) -> None:
    """Compose a sleek dual-wing Med-Bay + Mart Combo building sprite (bottom-aligned)."""
    if not med_png.exists() or not mart_png.exists():
        return
    med = Image.open(med_png).convert("RGBA")
    mart = Image.open(mart_png).convert("RGBA")
    # Match heights cleanly
    th = 220
    mw = int(round(med.width * (th / float(med.height))))
    tw = int(round(mart.width * ((th * 0.88) / float(mart.height))))
    med_s = med.resize((mw, th), Image.Resampling.NEAREST)
    mart_s = mart.resize((tw, int(round(th * 0.88))), Image.Resampling.NEAREST)
    overlap = int(min(mw, tw) * 0.16)
    cw = mw + tw - overlap
    canvas = Image.new("RGBA", (cw, th), (0, 0, 0, 0))
    canvas.alpha_composite(mart_s, (mw - overlap, th - mart_s.height))
    canvas.alpha_composite(med_s, (0, 0))
    canvas.save(dst_png)
    print(f"[COMBO] {dst_png.name}: {canvas.size}")


def build_all_sprites() -> None:
    # 1. Cutout all bespoke generated pixel-art building renders!
    generated_specs = [
        ("battle_dojo.png",           "battle_dojo_sprite_*.jpg",                330),
        ("maritime_museum.png",       "maritime_museum_sprite_*.jpg",            340),
        ("fuse_crucible_lab.png",     "fuse_crucible_lab_sprite_*.jpg",          350),
        ("canopy_treehouse.png",      "canopy_treehouse_sprite_*.jpg",           280),
        ("battle_tower.png",          "battle_tower_spire_sprite_*.jpg",         340),
        ("tournament_tent.png",       "tournament_tent_pavilion_*.jpg",          330),
        ("supply_tent.png",           "expedition_supply_tent_*.jpg",            260),
        ("excavation_guildhouse.png", "paleo_excavation_guildhouse_*.jpg",       330),
        ("route_campfire_cabin.png",  "route_campfire_cabin_sprite_*.jpg",       300),
        ("arena_reef.png",            "reef_trial_arena_sprite_*.jpg",           360),
        ("arena_canopy.png",          "canopy_trial_arena_sprite_*.jpg",         360),
        ("apricorn_smithy.png",       "apricorn_smithy_*.jpg",                   310),
        ("mart.png",                  "paleo_tech_mart_sprite_*.jpg",            300),
        ("geyserwind_hall.png",       "geyserwind_hall_accord_sanctum_*.jpg",    380),
        ("ferry_dock.png",            "ferry_dock_terminal_sprite_*.jpg",        300),
        ("stilt_house.png",           "bogstilt_stilt_house_sprite_*.jpg",       270),
        ("thermal_longhouse.png",     "thermal_longhouse_*.jpg",                 290),
        ("citadel_house.png",         "citadel_house_*.jpg",                     290),
    ]
    for out_name, pat, tw in generated_specs:
        src = find_latest_brain_img(pat)
        dst = MODULAR_ART_DIR / out_name
        if src:
            cutout_magenta_sprite(src, dst, tw)
        else:
            print(f"[PENDING/FALLBACK] No brain image matching {pat} yet")

    # 2. Fallbacks if any residential variant still missing
    bw2_house = PROJECT_ROOT / "assets" / "buildings" / "bw2_town_house.png"
    bw2_player = PROJECT_ROOT / "assets" / "buildings" / "bw2_player_house.png"
    bw2_med = PROJECT_ROOT / "assets" / "buildings" / "bw2_pokecenter.png"
    bw2_gym = PROJECT_ROOT / "assets" / "buildings" / "bw2_caldera_gym.png"

    if not (MODULAR_ART_DIR / "thermal_longhouse.png").exists():
        make_biome_variant(bw2_player, MODULAR_ART_DIR / "thermal_longhouse.png", (0.86, 0.96, 1.15), (0, 6, 18))
    if not (MODULAR_ART_DIR / "citadel_house.png").exists():
        make_biome_variant(bw2_house, MODULAR_ART_DIR / "citadel_house.png", (0.76, 0.72, 0.84), (4, -4, 8))
    if not (MODULAR_ART_DIR / "stilt_house.png").exists():
        make_biome_variant(bw2_house, MODULAR_ART_DIR / "stilt_house.png", (0.84, 1.02, 0.86), (-4, 8, -4))

    # 3. Med-Bay + Mart Combo & Biome Trial Arena Variants!
    make_medbay_mart_combo(bw2_med, MODULAR_ART_DIR / "mart.png", MODULAR_ART_DIR / "medbay_mart_combo.png")
    make_biome_variant(bw2_gym, MODULAR_ART_DIR / "arena_storm_glass.png", (0.78, 0.90, 1.18), (-6, 4, 24), accent_glow=(90, 230, 255))
    make_biome_variant(MODULAR_ART_DIR / "arena_canopy.png" if (MODULAR_ART_DIR / "arena_canopy.png").exists() else bw2_gym,
                       MODULAR_ART_DIR / "arena_mire.png", (0.84, 0.96, 0.88), (-8, 4, 8), accent_glow=(120, 235, 145))
    make_biome_variant(bw2_gym, MODULAR_ART_DIR / "arena_glacier.png", (0.86, 1.02, 1.24), (8, 18, 36), accent_glow=(135, 232, 255))
    make_biome_variant(bw2_gym, MODULAR_ART_DIR / "arena_apex.png", (1.06, 0.78, 0.78), (12, -8, -4), accent_glow=(255, 200, 70))


# All 30 Modular Prehistoric Building Prefab Definitions (res://scenes/world/buildings/*.tscn)
PREFAB_SPECS = [
    # Core Buildings (8)
    ("PlayerHouse",          "player_house",          "player_house",       "PLAYER'S HOUSE",         "PLAYER HOUSE",   "res://scenes/interiors/player_house_f1_interior.tscn",       (76, 52),  48, 34, 22, (1.00, 0.72, 0.22), "none"),
    ("RivalHouse",           "rival_house",           "rival_house",        "RIVAL VEX'S HOUSE",      "VEX'S HOUSE",    "res://overworld/interiors/residence_workshop_interior.tscn", (76, 52),  48, 34, 22, (0.36, 0.54, 0.92), "none"),
    ("GinkgoLab",            "ginkgo_lab",            "paleo_lab",          "PROF. GINKGO'S LAB",     "GINKGO LAB",     "res://overworld/valencius_lab_interior.tscn",                (100, 62), 54, 36, 28, (0.18, 0.92, 0.98), "dna"),
    ("MedBay",               "med_bay",               "med_bay",            "AMBER-CORE MED-BAY",     "MED-BAY",        "res://overworld/interiors/med_bay_interior.tscn",            (86, 56),  50, 34, 26, (0.98, 0.64, 0.20), "med"),
    ("Mart",                 "mart",                  "tech_mart",          "PALEO-TECH MART",        "MART",           "res://overworld/interiors/tech_mart_interior.tscn",          (78, 54),  48, 32, 24, (0.24, 0.74, 1.00), "mart"),
    ("MedBayMartCombo",      "medbay_mart_combo",     "med_bay",            "MED-BAY & MART",         "MED + MART",     "res://overworld/interiors/med_bay_interior.tscn",            (116, 56), 52, 34, 26, (0.96, 0.68, 0.24), "med"),
    ("CottageSmall",         "cottage_small",         "residence_workshop", "KINDLE COTTAGE",         "COTTAGE",        "res://overworld/interiors/residence_workshop_interior.tscn", (72, 50),  44, 30, 22, (0.86, 0.64, 0.34), "none"),
    ("RouteCampfireCabin",   "route_campfire_cabin",  "custom",             "ROUTE CAMPFIRE CABIN",   "REST CABIN",     "res://overworld/interiors/med_bay_interior.tscn",            (82, 52),  46, 32, 22, (0.48, 0.88, 0.56), "none"),
    # Biome Residential Variants (4)
    ("StiltHouse",           "stilt_house",           "custom",             "BOGSTILT STILT-HOUSE",   "STILT-HOUSE",    "res://overworld/interiors/residence_workshop_interior.tscn", (76, 52),  48, 34, 22, (0.46, 0.88, 0.56), "none"),
    ("ThermalLonghouse",     "thermal_longhouse",     "custom",             "THERMAL LONGHOUSE",      "LONGHOUSE",      "res://overworld/interiors/residence_workshop_interior.tscn", (84, 52),  48, 34, 22, (0.58, 0.86, 1.00), "none"),
    ("CanopyTreehouse",      "canopy_treehouse",      "custom",             "CANOPY TREEHOUSE",       "TREEHOUSE",      "res://overworld/interiors/residence_workshop_interior.tscn", (80, 52),  52, 36, 22, (0.36, 0.90, 0.50), "none"),
    ("CitadelHouse",         "citadel_house",         "custom",             "CITADEL RESIDENCE",      "CITADEL HOUSE",  "res://overworld/interiors/residence_workshop_interior.tscn", (82, 52),  50, 34, 22, (0.94, 0.68, 0.30), "none"),
    # Signature Facilities (9)
    ("ApricornSmithy",       "apricorn_smithy",       "custom",             "APRICORN SMITHY",        "APRICORN SMITHY","res://overworld/interiors/residence_workshop_interior.tscn", (86, 54),  50, 34, 24, (0.98, 0.56, 0.24), "wrench"),
    ("ExcavationGuildhouse", "excavation_guildhouse", "custom",             "EXCAVATION GUILDHOUSE",  "EXCAVATION",     "res://overworld/interiors/residence_workshop_interior.tscn", (90, 56),  50, 34, 24, (0.94, 0.66, 0.26), "wrench"),
    ("BattleDojo",           "battle_dojo",           "custom",             "BATTLE DOJO",            "BATTLE DOJO",    "res://overworld/interiors/battle_dojo_interior.tscn",        (96, 58),  54, 38, 26, (0.98, 0.44, 0.28), "arena"),
    ("MaritimeMuseum",       "maritime_museum",       "custom",             "MARITIME MUSEUM",        "MUSEUM",         "res://overworld/interiors/residence_workshop_interior.tscn", (98, 58),  54, 38, 26, (0.34, 0.86, 0.92), "none"),
    ("FuseCrucibleLab",      "fuse_crucible_lab",     "custom",             "FUSE CRUCIBLE LAB",      "FUSE CRUCIBLE",  "res://overworld/valencius_lab_interior.tscn",                (102, 60), 56, 40, 28, (0.82, 0.46, 1.00), "dna"),
    ("BattleTower",          "battle_tower",          "custom",             "BATTLE TOWER",           "BATTLE TOWER",   "res://overworld/epoch_citadel_hub.tscn",                     (106, 62), 68, 46, 30, (1.00, 0.72, 0.24), "arena"),
    ("TournamentTent",       "tournament_tent",       "custom",             "TOURNAMENT TENT",        "TOURNAMENT",     "res://overworld/interiors/battle_dojo_interior.tscn",        (96, 58),  52, 38, 26, (0.96, 0.36, 0.30), "arena"),
    ("SupplyTent",           "supply_tent",           "custom",             "SUPPLY TENT",            "SUPPLY TENT",    "res://overworld/interiors/tech_mart_interior.tscn",          (76, 50),  44, 30, 22, (0.92, 0.72, 0.34), "mart"),
    ("FerryDock",            "ferry_dock",            "custom",             "COASTAL FERRY DOCK",     "FERRY DOCK",     "res://overworld/interiors/residence_workshop_interior.tscn", (84, 52),  48, 32, 24, (0.32, 0.86, 0.98), "none"),
    # Trial Arenas & Worldhearth Summit (9)
    ("ArenaBasalt",          "arena_basalt",          "trial_arena",        "BASALT STADIUM",         "TRIAL I",        "res://overworld/interiors/apex_trial_1.tscn",                (112, 64), 60, 42, 30, (1.00, 0.48, 0.22), "arena"),
    ("ArenaStormGlass",      "arena_storm_glass",     "trial_arena",        "STORM-GLASS ARENA",      "TRIAL II",       "res://overworld/interiors/trial_arena_interior.tscn",        (112, 64), 60, 42, 30, (0.34, 0.88, 1.00), "arena"),
    ("ArenaCaldera",         "arena_caldera",         "trial_arena",        "CALDERA ARENA",          "TRIAL III",      "res://overworld/interiors/trial_arena_interior.tscn",        (112, 64), 60, 42, 30, (1.00, 0.42, 0.18), "arena"),
    ("ArenaMire",            "arena_mire",            "trial_arena",        "MIRE ARENA",             "TRIAL IV",       "res://overworld/interiors/trial_arena_interior.tscn",        (112, 64), 60, 42, 30, (0.42, 0.88, 0.56), "arena"),
    ("ArenaReef",            "arena_reef",            "trial_arena",        "REEF ARENA",             "TRIAL V",        "res://overworld/interiors/trial_arena_interior.tscn",        (112, 64), 60, 42, 30, (0.28, 0.84, 0.98), "arena"),
    ("ArenaGlacier",         "arena_glacier",         "trial_arena",        "GLACIER ARENA",          "TRIAL VI",       "res://overworld/interiors/trial_arena_interior.tscn",        (112, 64), 60, 42, 30, (0.62, 0.88, 1.00), "arena"),
    ("ArenaCanopy",          "arena_canopy",          "trial_arena",        "CANOPY ARENA",           "TRIAL VII",      "res://overworld/interiors/trial_arena_interior.tscn",        (112, 64), 60, 42, 30, (0.32, 0.92, 0.48), "arena"),
    ("ArenaApex",            "arena_apex",            "trial_arena",        "APEX ARENA",             "TRIAL VIII",     "res://overworld/interiors/trial_arena_interior.tscn",        (114, 64), 62, 44, 30, (1.00, 0.82, 0.28), "arena"),
    ("GeyserwindHall",       "geyserwind_hall",       "custom",             "GEYSERWIND HALL",        "APEX LEAGUE",    "res://overworld/epoch_citadel_hub.tscn",                     (124, 68), 68, 48, 32, (1.00, 0.78, 0.26), "arena"),
]


def build_all_prefab_scenes() -> None:
    for spec in PREFAB_SPECS:
        (node_name, pkind, preset, title, plaque, interior, fp, fh, rh, dw, col, holo) = spec
        tscn_path = PREFAB_DIR / f"{node_name}.tscn"
        tint_line = "building_sprite_tint = Color(0.86, 0.90, 1.06, 1.0)\n" if pkind == "rival_house" else ""
        content = f"""[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://scenes/world/buildings/prehistoric_building_prefab.gd" id="1_prefab"]

[node name="{node_name}" type="StaticBody2D"]
z_index = 0
y_sort_enabled = true
texture_filter = 1
script = ExtResource("1_prefab")
prefab_kind = "{pkind}"
building_preset = "{preset}"
building_id = "{pkind}"
building_title = "{title}"
plaque_short_label = "{plaque}"
interior_scene_path = "{interior}"
footprint_size = Vector2({fp[0]}, {fp[1]})
facade_height = {fh}.0
roof_height = {rh}.0
door_width = {dw}.0
accent_color = Color({col[0]}, {col[1]}, {col[2]}, 1.0)
hologram_icon = "{holo}"
exit_tile_offset = Vector2(0, 22)
{tint_line}"""
        tscn_path.write_text(content, encoding="utf-8")
    print(f"[PREFABS] Generated {len(PREFAB_SPECS)} modular building .tscn prefabs in {PREFAB_DIR}")


if __name__ == "__main__":
    build_all_sprites()
    build_all_prefab_scenes()
