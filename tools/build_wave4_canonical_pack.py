#!/usr/bin/env python3
"""
Builds the Wave 4 Completionist Canonical 1-for-1 HD-2D Asset Pack
(40 iconic Trio, Regional Bird, Mythical, Gen 7 Ultra Beast & Gen 8-9 DLC environments)
in res://assets/tiles/legendary_domains/.

Converts all 25 source panoramic HD-2D backdrops (+ elemental/version/form color-graded
variants = 34 unique 480x270 nearest-neighbor lossless PNGs), builds 22 bespoke
256x256 circular floor altar discs, and builds 16 canonical 1-for-1 non-blocky pixel
landmark props with Godot 4 lossless zero-mipmap .import sidecars.
"""

from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

from build_legendary_hd2d_assets import (
    OUT_DIR,
    save_asset as save_png,
)
from build_canonical_legendary_pack import quantize_backdrop

ARTIFACTS_DIR = Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630")

WAVE4_SOURCES = {
    "burned_tower":            "bg_burned_tower_basement_1797770803714.jpg",
    "megalo_tower":            "bg_megalo_tower_1797772194435.jpg",
    "abundant_shrine_storm":   "bg_abundant_shrine_storm_1797776321164.jpg",
    "dyna_tree_hill":          "bg_dyna_tree_hill_1797776232198.jpg",
    "faraway_island":          "bg_faraway_island_1797776212605.jpg",
    "seaside_hollow":          "bg_seaside_hollow_1797776281214.jpg",
    "ballimere_lake":          "bg_ballimere_lake_1797776209460.jpg",
    "p2_laboratory":           "bg_p2_laboratory_1797776241948.jpg",
    "wishmaker_hill":          "bg_wishmaker_hill_1797776367904.jpg",
    "castelia_stage":          "bg_castelia_stage_1797776368037.jpg",
    "hoopa_desert_ruins":      "bg_hoopa_desert_ruins_1797776230583.jpg",
    "volcanion_caldera":       "bg_volcanion_caldera_1797776231412.jpg",
    "alolan_dojo_courtyard":   "bg_alolan_dojo_courtyard_1797776240844.jpg",
    "zeraora_canyon":          "bg_zeraora_canyon_1797776223058.jpg",
    "ultra_deep_sea":          "bg_ultra_deep_sea_1797776250548.jpg",
    "ultra_jungle":            "bg_ultra_jungle_1797776234590.jpg",
    "ultra_desert":            "bg_ultra_desert_1797776254335.jpg",
    "ultra_plant":             "bg_ultra_plant_1797776245793.jpg",
    "ultra_crater":            "bg_ultra_crater_1797776232620.jpg",
    "ultra_forest":            "bg_ultra_forest_1797776370156.jpg",
    "ultra_ruin":              "bg_ultra_ruin_1797776250009.jpg",
    "poni_grove":              "bg_poni_grove_1797776300892.jpg",
    "tower_darkness_waters":   "bg_tower_of_darkness_waters_1797776381252.jpg",
    "loyalty_plaza_kitakami":  "bg_loyalty_plaza_kitakami_1797776367203.jpg",
    "area_zero_crater_floor":  "bg_area_zero_crater_floor_1797776278852.jpg",
}

# (dst_filename, source_key, rgb_tint, brightness)
WAVE4_BACKDROP_OUTPUTS = [
    # Group A — Missing Trio & Regional Bird Members
    ("bg_burned_tower_raikou.png",       "burned_tower",           (1.06, 1.00, 1.12), 1.02),
    ("bg_burned_tower_entei.png",        "burned_tower",           (1.22, 0.88, 0.78), 1.00),
    ("bg_abundant_tornadus.png",         "abundant_shrine_storm",  (0.90, 1.12, 1.04), 1.02),
    ("bg_abundant_thundurus.png",        "abundant_shrine_storm",  (0.88, 0.96, 1.18), 0.98),
    ("bg_dyna_articuno_g.png",           "dyna_tree_hill",         (1.06, 0.92, 1.16), 1.02),
    ("bg_dyna_zapdos_g.png",             "dyna_tree_hill",         (1.14, 1.00, 0.88), 1.02),
    ("bg_dyna_moltres_g.png",            "dyna_tree_hill",         (1.18, 0.82, 0.96), 0.92),
    # Group B — Canonical & Themed Mythicals
    ("bg_faraway_island.png",            "faraway_island",         (1.00, 1.00, 1.00), 1.00),
    ("bg_seaside_hollow.png",            "seaside_hollow",         (1.00, 1.00, 1.00), 1.00),
    ("bg_ballimere_lake.png",            "ballimere_lake",         (1.00, 1.00, 1.00), 1.00),
    ("bg_p2_laboratory.png",             "p2_laboratory",          (1.00, 1.00, 1.00), 1.00),
    ("bg_wishmaker_hill.png",            "wishmaker_hill",         (1.00, 1.00, 1.00), 1.00),
    ("bg_castelia_stage.png",            "castelia_stage",         (1.00, 1.00, 1.00), 1.00),
    ("bg_hoopa_desert_ruins.png",        "hoopa_desert_ruins",     (1.00, 1.00, 1.00), 1.00),
    ("bg_volcanion_caldera.png",         "volcanion_caldera",      (1.00, 1.00, 1.00), 1.00),
    ("bg_alolan_dojo_courtyard.png",     "alolan_dojo_courtyard",  (1.00, 1.00, 1.00), 1.00),
    ("bg_zeraora_canyon.png",            "zeraora_canyon",         (1.00, 1.00, 1.00), 1.00),
    # Group C — Gen 7 Ultra Beasts — Ultra Space Wilds
    ("bg_ultra_deep_sea.png",            "ultra_deep_sea",         (1.00, 1.00, 1.00), 1.00),
    ("bg_ultra_jungle.png",              "ultra_jungle",           (1.00, 1.00, 1.00), 1.00),
    ("bg_ultra_desert.png",              "ultra_desert",           (1.00, 1.00, 1.00), 1.00),
    ("bg_ultra_plant.png",               "ultra_plant",            (1.00, 1.00, 1.00), 1.00),
    ("bg_ultra_crater.png",              "ultra_crater",           (1.00, 1.00, 1.00), 1.00),
    ("bg_ultra_forest.png",              "ultra_forest",           (1.00, 1.00, 1.00), 1.00),
    ("bg_ultra_ruin.png",                "ultra_ruin",             (1.00, 1.00, 1.00), 1.00),
    ("bg_poni_grove_stakataka.png",      "poni_grove",             (1.08, 1.00, 0.92), 1.00),
    ("bg_poni_grove_blacephalon.png",    "poni_grove",             (1.06, 0.92, 1.14), 1.02),
    ("bg_ultra_megalopolis_poipole.png", "megalo_tower",           (1.06, 0.88, 1.24), 1.04),
    ("bg_ultra_megalopolis_naganadel.png", "megalo_tower",         (1.12, 0.82, 1.28), 0.98),
    # Group D — Gen 8-9 DLC Static Encounters
    ("bg_tower_waters.png",              "tower_darkness_waters",  (0.88, 1.04, 1.16), 1.04),
    ("bg_tower_darkness.png",            "tower_darkness_waters",  (1.04, 0.84, 1.12), 0.88),
    ("bg_loyalty_plaza.png",             "loyalty_plaza_kitakami", (1.00, 1.00, 1.00), 1.00),
    ("bg_oni_mountain_pecharunt.png",    "loyalty_plaza_kitakami", (1.06, 0.82, 1.24), 0.90),
    ("bg_area_zero_crater_past.png",     "area_zero_crater_floor", (1.10, 1.04, 0.90), 1.04),
    ("bg_area_zero_crater_future.png",   "area_zero_crater_floor", (0.88, 1.02, 1.18), 1.04),
]


def _draw_hex_ring(draw: ImageDraw.ImageDraw, cx: float, cy: float, radius: float, col: tuple[int, int, int, int], width: int = 2) -> None:
    pts = []
    for k in range(6):
        a = k * (math.pi / 3.0) - math.pi / 6.0
        pts.append((cx + math.cos(a) * radius, cy + math.sin(a) * radius))
    pts.append(pts[0])
    draw.line(pts, fill=col, width=width)


def build_wave4_altar(
    name: str,
    base_col: tuple[int, int, int],
    stone_hi: tuple[int, int, int],
    stone_lo: tuple[int, int, int],
    rim_col: tuple[int, int, int],
    rune_col: tuple[int, int, int],
    motif: str = "runes",
    seed: int = 400,
) -> None:
    size = 256
    cx = cy = size // 2
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    rng = random.Random(seed)

    for y in range(size):
        for x in range(size):
            dx = x - cx + 0.5
            dy = y - cy + 0.5
            r = math.hypot(dx, dy)
            if r > 122:
                continue
            ang = math.atan2(dy, dx)
            if r >= 120.2:
                px[x, y] = (14, 12, 18, 255)
                continue
            if 111.0 <= r < 120.2:
                t = (r - 111.0) / 9.2
                seg = int((ang + math.pi) / (math.pi / 12.0)) % 2
                shade = 1.09 if seg == 0 else 0.89
                col = tuple(min(255, max(0, int(c * shade * (1.0 - t * 0.16)))) for c in rim_col)
                px[x, y] = (*col, 255)
                continue

            ring_idx = int(r // 22)
            radial_step = math.pi / (6.0 if ring_idx < 2 else (10.0 if ring_idx < 4 else 14.0))
            joint_ang = abs(((ang + math.pi + ring_idx * 0.37) % radial_step) - radial_step * 0.5)
            is_seam = (abs(r - ring_idx * 22) < 1.35) or (joint_ang * r < 1.15 and r > 18)

            noise = rng.uniform(-0.07, 0.07)
            if is_seam:
                col = stone_lo
            else:
                mix = 0.5 + 0.35 * math.sin(ring_idx * 1.4 + int(ang / radial_step) * 0.9) + noise
                col = tuple(
                    min(255, max(0, int(base_col[i] * (0.72 + 0.28 * mix) + stone_hi[i] * (0.28 * max(0.0, mix)))))
                    for i in range(3)
                )

            if motif == "dyna_roots":
                if abs(r - 92.0) < 3.0 or abs(r - 54.0) < 2.4:
                    col = rune_col
                if 20.0 < r < 108.0 and abs(math.sin(ang * 5.0 + r * 0.07)) < 0.065:
                    col = (242, 86, 152)
            elif motif == "moss_jungle":
                if abs(r - 90.0) < 2.6 or abs(r - 52.0) < 2.2:
                    if math.sin(ang * 10.0) > -0.25:
                        col = rune_col
                if r > 56.0 and math.sin(ang * 7.0 + r * 0.14) > 0.50:
                    col = (62, 148, 76)
            elif motif == "tide_caustics":
                if abs(r - 92.0) < 2.8 or abs(r - 54.0) < 2.4:
                    col = rune_col
                if 16.0 < r < 104.0 and abs(math.sin(ang * 8.0 + r * 0.11)) < 0.07:
                    col = (118, 246, 255)
            elif motif == "plasma_hex":
                if abs(r - 96.0) < 2.8 or abs(r - 56.0) < 2.4:
                    col = rune_col
                if (int(abs(dx)) % 24 < 2) or (int(abs(dy)) % 24 < 2):
                    col = (34, 46, 62)
            elif motif == "star_wish":
                if abs(r - 92.0) < 2.8 or abs(r - 56.0) < 2.2:
                    col = rune_col
                if 20.0 < r < 86.0 and abs(((ang + math.pi) % (math.pi / 2.5)) - math.pi / 5.0) < 0.065:
                    col = (255, 240, 156)
            elif motif == "stage_wood":
                plank = (y // 12) % 2
                grain = 1.06 if plank == 0 else 0.92
                col = tuple(min(255, max(0, int(base_col[i] * grain))) for i in range(3))
                if y % 12 == 0:
                    col = stone_lo
                if abs(r - 96.0) < 3.4 or abs(r - 60.0) < 2.2:
                    col = rune_col
            elif motif == "hoopa_rings":
                if abs(r - 92.0) < 4.0 or abs(r - 56.0) < 3.4 or abs(r - 24.0) < 2.8:
                    col = rune_col
            elif motif == "steam_vent":
                if abs(r - 90.0) < 3.0 or abs(r - 50.0) < 2.6:
                    col = rune_col
                if 18.0 < r < 98.0 and abs(math.sin(ang * 6.0 - r * 0.05)) < 0.06:
                    col = (132, 224, 242)
            elif motif == "canyon_bolts":
                if abs(r - 92.0) < 2.8:
                    col = rune_col
                if 14.0 < r < 104.0 and abs(math.sin(ang * 7.0 + math.sin(r * 0.18) * 1.4)) < 0.065:
                    col = (112, 246, 255)
            elif motif == "jelly_crystal":
                if abs(r - 92.0) < 3.0 or abs(r - 58.0) < 2.4:
                    col = rune_col
                if r < 52.0 and math.sin(ang * 8.0 + r * 0.18) > 0.45:
                    col = (162, 248, 255)
            elif motif == "quartz_desert":
                if abs(r - 94.0) < 2.8 or abs(r - 56.0) < 2.2:
                    col = rune_col
                if (int(abs(dx + dy)) % 28 < 2):
                    col = (244, 250, 255)
            elif motif == "wire_grid":
                if abs(r - 96.0) < 3.2 or abs(r - 58.0) < 2.6:
                    col = rune_col
                if (int(abs(dx)) % 20 < 2) or (int(abs(dy)) % 20 < 2):
                    col = (56, 168, 255) if (x + y) % 4 == 0 else (28, 42, 68)
            elif motif == "zen_sand":
                ripple = math.sin(r * 0.55)
                col = stone_hi if ripple > 0.25 else (base_col if ripple > -0.35 else stone_lo)
                if abs(r - 94.0) < 3.0 or abs(r - 54.0) < 2.2:
                    col = rune_col
            elif motif == "ruin_hazard":
                if abs(r - 96.0) < 4.5:
                    stripe = int((ang + math.pi) / (math.pi / 10.0)) % 2
                    col = (242, 198, 44) if stripe == 0 else (26, 24, 28)
                elif 18.0 < r < 90.0 and abs(math.sin(ang * 5.0 + r * 0.08)) < 0.045:
                    col = (18, 16, 20)
            elif motif in ("dojo_waters", "dojo_darkness", "loyalty_chain", "runes"):
                if abs(r - 92.0) < 3.2 or abs(r - 54.0) < 2.6:
                    col = rune_col

            px[x, y] = (*col, 255)

    d = ImageDraw.Draw(img)
    if motif == "plasma_hex":
        _draw_hex_ring(d, cx, cy, 40, (255, 86, 122, 255), width=3)
        _draw_hex_ring(d, cx, cy, 74, (*rune_col, 255), width=2)
    elif motif == "dojo_waters":
        # Stylized concentric sapphire tidal crest in center
        d.arc([cx - 34, cy - 34, cx + 34, cy + 34], start=20, end=230, fill=(92, 212, 255, 255), width=4)
        d.arc([cx - 22, cy - 22, cx + 22, cy + 22], start=200, end=40, fill=(192, 244, 255, 255), width=3)
    elif motif == "dojo_darkness":
        # Bold crimson-violet martial emblem in center
        _draw_hex_ring(d, cx, cy, 34, (238, 68, 122, 255), width=3)
        d.line([(cx - 24, cy), (cx + 24, cy)], fill=(255, 118, 164, 255), width=3)
        d.line([(cx, cy - 24), (cx, cy + 24)], fill=(255, 118, 164, 255), width=3)
    elif motif == "loyalty_chain":
        # Interlocking Kitakami chain ring motif
        for k in range(12):
            a = k * (math.pi / 6.0)
            lx = cx + math.cos(a) * 72
            ly = cy + math.sin(a) * 72
            d.ellipse([lx - 9, ly - 9, lx + 9, ly + 9], outline=(*rune_col, 255), width=3)
    elif motif == "zen_sand":
        # Geometric origami diamond inlay
        pts = [(cx, cy - 38), (cx + 38, cy), (cx, cy + 38), (cx - 38, cy)]
        d.polygon(pts, outline=(72, 224, 134, 255))
        d.line([(cx, cy - 38), (cx, cy + 38)], fill=(72, 224, 134, 255), width=2)
        d.line([(cx - 38, cy), (cx + 38, cy)], fill=(72, 224, 134, 255), width=2)

    save_png(img, name)


def build_wave4_props() -> None:
    # 1. Dyna Tree Hill Giant Crimson Blossom Root Pillar
    img = Image.new("RGBA", (96, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Twisted gnarled dark bark trunk
    d.polygon([(26, 158), (34, 96), (22, 48), (44, 24), (66, 46), (58, 98), (70, 158)], fill=(62, 34, 42, 255), outline=(18, 10, 14, 255))
    d.polygon([(34, 156), (40, 96), (34, 48), (48, 32), (48, 156)], fill=(92, 52, 62, 255))
    # Glowing crimson-pink Dynamax cherry canopy clusters
    for bx, by, br, fc in [
        (48, 34, 30, (198, 44, 92, 255)),
        (26, 44, 22, (226, 68, 118, 255)),
        (70, 44, 22, (176, 34, 82, 255)),
        (48, 22, 20, (255, 118, 164, 255)),
        (36, 34, 12, (255, 188, 212, 255)),
    ]:
        d.ellipse([bx - br, by - br, bx + br, by + br], fill=fc, outline=(46, 12, 26, 255))
    # Glowing violet-crimson veins climbing bark
    d.line([(42, 150), (46, 110), (40, 68)], fill=(255, 92, 162, 255), width=2)
    save_png(img, "prop_dyna_giant_tree_bough.png")

    # 2. Faraway Island Mossy Jungle Stone Tablet (Mew's iconic weathered signpost!)
    img = Image.new("RGBA", (72, 112), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([10, 92, 62, 108], fill=(56, 86, 52, 255), outline=(18, 28, 18, 255))
    d.polygon([(18, 98), (22, 24), (36, 12), (50, 24), (54, 98)], fill=(124, 132, 120, 255), outline=(22, 26, 22, 255))
    d.polygon([(22, 96), (25, 26), (36, 16), (36, 96)], fill=(154, 162, 148, 255))
    # Faint ancient Mew inscription lines
    for ly in (38, 50, 62, 74):
        d.line([(26, ly), (46, ly)], fill=(74, 86, 74, 255), width=2)
    # Lush overhanging jungle moss & tiny pink flower buds
    for mx, my, mw, mh in [(16, 16, 22, 12), (38, 20, 20, 10), (14, 78, 20, 12), (42, 82, 18, 10)]:
        d.ellipse([mx, my, mx + mw, my + mh], fill=(54, 142, 66, 255), outline=(16, 44, 20, 255))
    for fx, fy in [(24, 20), (46, 24), (22, 84)]:
        d.ellipse([fx - 3, fy - 3, fx + 3, fy + 3], fill=(255, 168, 206, 255))
    save_png(img, "prop_faraway_moss_tablet.png")

    # 3. P2 Laboratory Plasma Containment Cylinder (Genesect!)
    img = Image.new("RGBA", (64, 144), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Heavy steel base & top cap
    d.rectangle([10, 118, 54, 140], fill=(74, 86, 104, 255), outline=(16, 22, 32, 255))
    d.rectangle([10, 10, 54, 30], fill=(74, 86, 104, 255), outline=(16, 22, 32, 255))
    d.rectangle([14, 14, 32, 26], fill=(116, 134, 158, 255))
    # Glowing cyan glass tube
    d.rectangle([14, 30, 50, 118], fill=(42, 142, 186, 195), outline=(18, 36, 54, 255))
    d.rectangle([18, 32, 28, 116], fill=(148, 242, 255, 220))
    # Plasma red/magenta drive indicator strip
    d.rectangle([18, 124, 46, 132], fill=(255, 62, 108, 255))
    for by in (48, 72, 96):
        d.ellipse([28, by - 4, 36, by + 4], fill=(214, 252, 255, 240))
    save_png(img, "prop_p2_cryo_tube.png")

    # 4. Wishmaker Hill Moonlit Standing Stone with Golden Wish Ribbons (Jirachi!)
    img = Image.new("RGBA", (72, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(18, 124), (24, 26), (36, 10), (48, 26), (54, 124)], fill=(78, 86, 116, 255), outline=(16, 18, 30, 255))
    d.polygon([(22, 122), (27, 28), (36, 14), (36, 122)], fill=(114, 126, 166, 255))
    # Glowing cyan/gold Jirachi tanzaku wish tags fluttering off the stone!
    d.polygon([(46, 34), (66, 42), (62, 54), (44, 44)], fill=(122, 238, 242, 255), outline=(28, 62, 74, 255))
    d.polygon([(10, 44), (26, 36), (28, 46), (12, 56)], fill=(255, 224, 102, 255), outline=(72, 54, 18, 255))
    d.polygon([(44, 62), (64, 72), (60, 82), (42, 72)], fill=(255, 234, 132, 255), outline=(72, 54, 18, 255))
    # Glowing star rune carved on stone center
    d.line([(36, 42), (36, 62)], fill=(255, 246, 178, 255), width=2)
    d.line([(28, 52), (44, 52)], fill=(255, 246, 178, 255), width=2)
    save_png(img, "prop_wish_ribbon_stone.png")

    # 5. Castelia Musical Stage Golden Spotlight Beam + Musical Notes (additive!)
    img = Image.new("RGBA", (96, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(48, 2), (90, 158), (6, 158)], fill=(255, 212, 112, 92))
    d.polygon([(48, 4), (72, 158), (24, 158)], fill=(255, 238, 172, 148))
    # Glowing eighth-note silhouettes drifting in beam
    for nx, ny, nc in [(32, 64, (132, 255, 198, 245)), (60, 94, (255, 232, 128, 245)), (44, 126, (255, 172, 218, 245))]:
        d.ellipse([nx - 5, ny, nx + 4, ny + 7], fill=nc)
        d.line([(nx + 3, ny + 3), (nx + 3, ny - 12)], fill=nc, width=2)
        d.line([(nx + 3, ny - 12), (nx + 10, ny - 9)], fill=nc, width=2)
    save_png(img, "prop_castelia_spotlight.png")

    # 6. Hoopa Golden Hyperspace Ring Portal (floating golden ring + swirling violet interior!)
    img = Image.new("RGBA", (112, 112), (0, 0, 0, 0))
    px = img.load()
    for y in range(112):
        for x in range(112):
            dx = x - 55.5
            dy = y - 55.5
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            if 40.0 <= r <= 50.0:
                sh = 0.85 + 0.25 * math.sin(ang * 4.0 + 0.6)
                px[x, y] = (min(255, int(248 * sh)), min(255, int(202 * sh)), min(255, int(68 * sh)), 255)
            elif 38.0 <= r < 40.0 or 50.0 < r <= 52.0:
                px[x, y] = (62, 38, 12, 255)
            elif r < 38.0:
                sw = 0.55 + 0.45 * math.sin(ang * 4.0 - r * 0.24)
                px[x, y] = (int(96 + 132 * sw), int(38 + 64 * sw), int(168 + 82 * sw), int(165 + 75 * (1.0 - r / 38.0)))
    save_png(img, "prop_hoopa_gold_ring.png")

    # 7. Volcanion Superheated Steam Geyser Plume (additive!)
    img = Image.new("RGBA", (88, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(44, 6), (78, 156), (10, 156)], fill=(142, 224, 248, 110))
    d.polygon([(44, 14), (64, 156), (24, 156)], fill=(228, 248, 255, 175))
    for cy, rad, al in [(126, 22, 160), (88, 26, 150), (50, 28, 135), (22, 20, 110)]:
        d.ellipse([44 - rad, cy - rad, 44 + rad, cy + rad], fill=(238, 250, 255, al))
    # Subtle volcanic orange glow at base vent
    d.ellipse([22, 134, 66, 158], fill=(255, 134, 52, 180))
    save_png(img, "prop_steam_geyser_plume.png")

    # 8. Alolan Shadow Dojo Brazier (Marshadow — eerie emerald-indigo spirit flame!)
    img = Image.new("RGBA", (64, 112), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(14, 108), (22, 56), (42, 56), (50, 108)], fill=(62, 68, 86, 255), outline=(14, 16, 24, 255))
    d.rectangle([12, 46, 52, 60], fill=(82, 88, 108, 255), outline=(16, 18, 28, 255))
    # Eerie teal-emerald shadow fire burning in bowl
    d.polygon([(32, 8), (48, 36), (44, 48), (20, 48), (16, 36)], fill=(48, 212, 158, 230))
    d.polygon([(32, 20), (40, 38), (32, 46), (24, 38)], fill=(182, 255, 224, 255))
    save_png(img, "prop_shadow_lantern_alola.png")

    # 9. Ultra Deep Sea Translucent Bioluminescent Jellyfish Crystal Spire (Nihilego!)
    img = Image.new("RGBA", (72, 152), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Glowing glass-cyan bell canopy
    d.chord([8, 10, 64, 72], start=180, end=360, fill=(92, 232, 255, 215), outline=(22, 66, 98, 255))
    d.chord([16, 16, 56, 62], start=180, end=360, fill=(208, 252, 255, 235))
    # Trailing glowing crystal tendrils
    for tx, th in [(18, 134), (30, 146), (42, 144), (54, 130)]:
        d.line([(tx, 42), (tx + (3 if tx < 36 else -3), th)], fill=(122, 244, 255, 220), width=4)
        d.line([(tx, 42), (tx + (3 if tx < 36 else -3), th - 8)], fill=(236, 254, 255, 240), width=2)
    save_png(img, "prop_ultra_jelly_crystal.png")

    # 10. Ultra Plant Glowing Copper-Wire Pylon Tree (Xurkitree!)
    img = Image.new("RGBA", (80, 152), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Dark bundled power cable trunk
    d.polygon([(28, 150), (34, 56), (46, 56), (52, 150)], fill=(26, 30, 40, 255), outline=(10, 12, 18, 255))
    # Glowing copper-orange rings + branching neon-blue lightning wires
    for ry in (78, 102, 126):
        d.rectangle([28, ry, 52, ry + 7], fill=(224, 128, 52, 255), outline=(42, 22, 12, 255))
    for bx, by in [(10, 22), (24, 10), (56, 12), (70, 26), (14, 48), (66, 48)]:
        d.line([(40, 56), (bx, by)], fill=(76, 198, 255, 255), width=3)
        d.ellipse([bx - 5, by - 5, bx + 5, by + 5], fill=(228, 252, 255, 255))
    save_png(img, "prop_ultra_coil_tree.png")

    # 11. Ultra Forest Folded Origami Bonsai Tree (Kartana!)
    img = Image.new("RGBA", (88, 144), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Crisp angular folded ivory-bark trunk
    d.polygon([(38, 142), (44, 88), (28, 66), (48, 42), (56, 48), (44, 68), (54, 92), (50, 142)], fill=(214, 212, 198, 255), outline=(34, 42, 36, 255))
    # Razor-sharp geometric folded emerald paper foliage triangles
    for tri, fc in [
        ([(8, 58), (44, 14), (80, 54)], (48, 162, 92, 255)),
        ([(14, 56), (44, 18), (44, 54)], (86, 212, 128, 255)),
        ([(4, 86), (32, 54), (54, 82)], (42, 146, 82, 255)),
        ([(40, 82), (66, 52), (84, 84)], (74, 196, 114, 255)),
    ]:
        d.polygon(tri, fill=fc, outline=(18, 46, 28, 255))
    save_png(img, "prop_origami_bonsai.png")

    # 12. Ultra Ruin Tilted Apocalyptic Streetlamp / Power Pole (Guzzlord!)
    img = Image.new("RGBA", (72, 152), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Tilted rusted steel pole
    d.polygon([(26, 150), (38, 14), (46, 16), (34, 150)], fill=(72, 66, 62, 255), outline=(20, 16, 16, 255))
    # Bent crossbar & dangling snapped cables
    d.line([(20, 32), (62, 42)], fill=(86, 78, 72, 255), width=5)
    d.line([(22, 34), (12, 74)], fill=(28, 24, 24, 255), width=2)
    d.line([(60, 42), (66, 82)], fill=(28, 24, 24, 255), width=2)
    # Flickering amber-orange warning lantern head
    d.ellipse([14, 22, 30, 36], fill=(255, 166, 48, 240), outline=(56, 32, 12, 255))
    d.ellipse([18, 25, 26, 33], fill=(255, 242, 182, 255))
    save_png(img, "prop_ruin_streetlamp.png")

    # 13 & 14. Isle of Armor Hanging Scrolls (Scroll of Waters & Scroll of Darkness!)
    for fname, cloth_col, border_col, ink_col in [
        ("prop_tower_scroll_waters.png",   (228, 236, 244), (48, 124, 212), (38, 168, 255)),
        ("prop_tower_scroll_darkness.png", (236, 224, 228), (168, 36, 82),  (228, 48, 102)),
    ]:
        img = Image.new("RGBA", (64, 144), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        # Wooden scroll rollers top & bottom
        d.rectangle([6, 12, 58, 22], fill=(92, 58, 34, 255), outline=(22, 14, 10, 255))
        d.rectangle([6, 122, 58, 132], fill=(92, 58, 34, 255), outline=(22, 14, 10, 255))
        # Scroll brocade border & parchment center
        d.rectangle([12, 22, 52, 122], fill=(*border_col, 255), outline=(18, 18, 24, 255))
        d.rectangle([17, 28, 47, 116], fill=(*cloth_col, 255))
        # Glowing brush calligraphy crest
        if "waters" in fname:
            d.arc([20, 46, 44, 74], start=10, end=240, fill=(*ink_col, 255), width=4)
            d.arc([22, 68, 42, 96], start=180, end=30, fill=(*ink_col, 255), width=4)
        else:
            d.line([(22, 46), (42, 62)], fill=(*ink_col, 255), width=4)
            d.line([(42, 46), (22, 66)], fill=(*ink_col, 255), width=4)
            d.line([(32, 64), (32, 98)], fill=(*ink_col, 255), width=5)
            d.line([(20, 82), (44, 82)], fill=(*ink_col, 255), width=4)
        save_png(img, fname)

    # 15. Kitakami Vermilion Torii Pillar with Toxic Chain Accent (Loyal Three & Pecharunt!)
    img = Image.new("RGBA", (64, 152), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Stone pillar pedestal
    d.rectangle([16, 124, 48, 150], fill=(74, 72, 74, 255), outline=(18, 16, 18, 255))
    # Vermilion torii wooden column
    d.rectangle([20, 24, 44, 126], fill=(196, 46, 38, 255), outline=(38, 12, 10, 255))
    d.rectangle([22, 26, 31, 124], fill=(228, 72, 56, 255))
    # Curved black-slate eave cap
    d.polygon([(4, 26), (12, 10), (52, 10), (60, 26)], fill=(38, 36, 44, 255), outline=(12, 10, 16, 255))
    # Glowing violet toxic-chain collar wrapped around column
    for cy in (52, 74, 96):
        d.ellipse([16, cy - 5, 48, cy + 5], outline=(196, 86, 255, 255), width=3)
    save_png(img, "prop_kitakami_torii_pillar.png")

    # 16. Area Zero Paradox Energy Rift Pillar (neutral white-cyan additive, tinted scarlet vs violet in Godot!)
    img = Image.new("RGBA", (80, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(40, 4), (72, 156), (8, 156)], fill=(210, 238, 255, 105))
    d.polygon([(40, 10), (58, 156), (22, 156)], fill=(238, 248, 255, 175))
    d.polygon([(40, 16), (48, 156), (32, 156)], fill=(255, 255, 255, 240))
    for ry in (36, 78, 120):
        _draw_hex_ring(d, 40, ry, 24, (255, 255, 255, 210), width=2)
    save_png(img, "prop_paradox_energy_rift.png")


def main() -> None:
    print("=== BUILDING WAVE 4 COMPLETIONIST CANONICAL 1-FOR-1 HD-2D PACK (40 BIOMES) ===")
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    loaded_sources: dict[str, Image.Image] = {}
    for key, fname in WAVE4_SOURCES.items():
        p = ARTIFACTS_DIR / fname
        if not p.is_file():
            raise FileNotFoundError(f"Missing generated Wave 4 backdrop: {p}")
        loaded_sources[key] = Image.open(p)

    for dst_name, src_key, tint, bright in WAVE4_BACKDROP_OUTPUTS:
        save_png(quantize_backdrop(loaded_sources[src_key], tint, bright), dst_name)
        print(f"[OK] Backdrop: {dst_name}")

    altars = [
        ("altar_dyna_tree.png",           (72, 54, 68),    (112, 82, 104),  (30, 20, 28),  (164, 72, 114),  (255, 92, 162),  "dyna_roots",    401),
        ("altar_faraway_island.png",      (84, 114, 82),   (126, 162, 116), (38, 56, 38),  (118, 154, 102), (255, 168, 206), "moss_jungle",   402),
        ("altar_seaside_hollow.png",      (48, 74, 96),    (82, 124, 154),  (20, 34, 48),  (88, 158, 184),  (118, 244, 255), "tide_caustics", 403),
        ("altar_ballimere_lake.png",      (74, 98, 116),   (118, 152, 174), (34, 48, 60),  (108, 168, 198), (112, 224, 255), "tide_caustics", 404),
        ("altar_p2_lab.png",              (56, 68, 84),    (96, 114, 138),  (24, 30, 40),  (118, 138, 164), (108, 232, 255), "plasma_hex",    405),
        ("altar_wishmaker_hill.png",      (56, 66, 104),   (94, 110, 164),  (24, 28, 52),  (148, 146, 192), (255, 234, 124), "star_wish",     406),
        ("altar_castelia_stage.png",      (116, 64, 48),   (164, 98, 72),   (56, 28, 22),  (222, 178, 82),  (255, 226, 122), "stage_wood",    407),
        ("altar_hoopa_desert.png",        (168, 132, 82),  (214, 176, 116), (86, 62, 34),  (234, 188, 74),  (255, 214, 72),  "hoopa_rings",   408),
        ("altar_volcanion_caldera.png",   (78, 64, 62),    (118, 96, 92),   (36, 28, 26),  (186, 112, 68),  (132, 232, 255), "steam_vent",    409),
        ("altar_alolan_dojo.png",         (68, 74, 94),    (106, 116, 144), (30, 32, 46),  (102, 114, 142), (82, 236, 182),  "runes",         410),
        ("altar_zeraora_canyon.png",      (132, 82, 58),   (182, 118, 84),  (64, 36, 24),  (212, 164, 74),  (112, 246, 255), "canyon_bolts",  411),
        ("altar_ultra_deep_sea.png",      (42, 92, 132),   (86, 164, 212),  (16, 42, 68),  (116, 224, 255), (178, 250, 255), "jelly_crystal", 412),
        ("altar_ultra_jungle.png",        (68, 108, 62),   (108, 162, 92),  (28, 48, 26),  (164, 198, 76),  (232, 255, 118), "moss_jungle",   413),
        ("altar_ultra_desert.png",        (202, 208, 222), (242, 246, 255), (124, 134, 156),(224, 234, 250),(162, 234, 255), "quartz_desert", 414),
        ("altar_ultra_plant.png",         (38, 44, 58),    (68, 78, 102),   (16, 18, 26),  (186, 118, 56),  (86, 212, 255),  "wire_grid",     415),
        ("altar_ultra_crater.png",        (72, 54, 48),    (112, 84, 72),   (32, 22, 18),  (168, 92, 52),   (255, 136, 56),  "steam_vent",    416),
        ("altar_ultra_forest.png",        (182, 186, 168), (222, 226, 208), (116, 122, 108),(126, 174, 122),(86, 232, 136),  "zen_sand",      417),
        ("altar_ultra_ruin.png",          (64, 62, 58),    (96, 92, 86),    (28, 26, 24),  (186, 152, 46),  (255, 196, 56),  "ruin_hazard",   418),
        ("altar_poni_grove.png",          (118, 102, 88),  (164, 144, 124), (56, 46, 40),  (168, 124, 146), (255, 134, 222), "moss_jungle",   419),
        ("altar_isle_tower_waters.png",   (86, 102, 122),  (132, 154, 182), (40, 48, 62),  (118, 178, 224), (102, 224, 255), "dojo_waters",   420),
        ("altar_isle_tower_darkness.png", (74, 58, 72),    (114, 88, 110),  (32, 24, 32),  (156, 62, 92),   (242, 72, 124),  "dojo_darkness", 421),
        ("altar_loyalty_plaza.png",       (108, 102, 96),  (152, 144, 136), (52, 48, 46),  (176, 84, 188),  (208, 102, 255), "loyalty_chain", 422),
    ]
    for a_args in altars:
        build_wave4_altar(*a_args)
        print(f"[OK] Circular Altar: {a_args[0]} (256x256)")

    build_wave4_props()
    print("[OK] Built 16 bespoke Wave 4 canonical landmark props")
    total = len(list(OUT_DIR.glob("*.png")))
    print(f"=== COMPLETE: {total} total PNG assets in {OUT_DIR} ===")


if __name__ == "__main__":
    main()
