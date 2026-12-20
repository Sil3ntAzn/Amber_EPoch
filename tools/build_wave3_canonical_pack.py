#!/usr/bin/env python3
"""
Builds the Wave 3 Canonical 1-for-1 HD-2D Legendary & Mythical Asset Pack
(28 iconic Gen 6-9 Kalos, Alola, Galar, Hisui & Paldea environments)
in res://assets/tiles/legendary_domains/.

Converts all 17 panoramic HD-2D backdrops (+ elemental/version-exclusive color-graded
variants = 27 unique 480x270 nearest-neighbor lossless PNGs), builds 18 bespoke
256x256 circular floor altar discs (including glowing Regieleki/Regidrago floor-dot
patterns, Sunne/Moone reliefs, Zygarde/Terapagos hex patterns), and builds 12
canonical 1-for-1 pixel landmark props with Godot 4 lossless .import sidecars.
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

WAVE3_SOURCES = {
    "team_flare_hq":         "bg_team_flare_hq_1797772134940.jpg",
    "terminus_cave":         "bg_terminus_cave_1797772124973.jpg",
    "reflection_cave":       "bg_reflection_cave_1797772131002.jpg",
    "altar_sunne":           "bg_altar_sunne_1797772197256.jpg",
    "altar_moone":           "bg_altar_moone_1797772236000.jpg",
    "megalo_tower":          "bg_megalo_tower_1797772194435.jpg",
    "alolan_ruins_stone":    "bg_alolan_ruins_stone_1797772300305.jpg",
    "alolan_ruins_coastal":  "bg_alolan_ruins_coastal_1797772303020.jpg",
    "slumbering_weald":      "bg_slumbering_weald_1797772297052.jpg",
    "hammerlocke_summit":    "bg_hammerlocke_summit_1797772374123.jpg",
    "crown_shrine":          "bg_crown_shrine_1797772422216.jpg",
    "split_decision_ruins":  "bg_split_decision_ruins_1797772676915.jpg",
    "scarlet_bog":           "bg_scarlet_bog_1797772737961.jpg",
    "area_zero_cavern":      "bg_area_zero_cavern_1797772738392.jpg",
    "paldea_sealed_shrine":  "bg_paldea_sealed_shrine_1797772758668.jpg",
    "dreaded_den":           "bg_dreaded_den_1797772813592.jpg",
    "area_zero_underdepths": "bg_area_zero_underdepths_1797772811091.jpg",
}

# (dst_filename, source_key, rgb_tint, brightness)
WAVE3_BACKDROP_OUTPUTS = [
    # Gen 6 — Kalos
    ("bg_team_flare_xerneas.png",  "team_flare_hq",         (0.92, 1.06, 1.12), 1.04),
    ("bg_team_flare_yveltal.png",  "team_flare_hq",         (1.22, 0.72, 0.78), 0.90),
    ("bg_terminus_cave.png",       "terminus_cave",         (1.00, 1.00, 1.00), 1.00),
    ("bg_reflection_cave.png",     "reflection_cave",       (1.00, 1.00, 1.00), 1.00),
    # Gen 7 — Alola
    ("bg_altar_sunne.png",         "altar_sunne",           (1.00, 1.00, 1.00), 1.00),
    ("bg_altar_moone.png",         "altar_moone",           (1.00, 1.00, 1.00), 1.00),
    ("bg_megalo_tower.png",        "megalo_tower",          (1.00, 1.00, 1.00), 1.00),
    ("bg_ruins_conflict.png",      "alolan_ruins_stone",    (1.08, 1.04, 0.90), 1.02),
    ("bg_ruins_abundance.png",     "alolan_ruins_stone",    (1.14, 0.96, 0.78), 1.00),
    ("bg_ruins_life.png",          "alolan_ruins_coastal",  (1.08, 0.96, 1.04), 1.02),
    ("bg_ruins_hope.png",          "alolan_ruins_coastal",  (0.88, 1.02, 1.16), 1.00),
    # Gen 8 — Galar & Hisui
    ("bg_slumbering_weald.png",    "slumbering_weald",      (1.00, 1.00, 1.00), 1.00),
    ("bg_hammerlocke_summit.png",  "hammerlocke_summit",    (1.00, 1.00, 1.00), 1.00),
    ("bg_crown_calyrex.png",       "crown_shrine",          (0.96, 1.06, 0.98), 1.02),
    ("bg_crown_glastrier.png",     "crown_shrine",          (0.88, 1.04, 1.18), 1.04),
    ("bg_crown_spectrier.png",     "crown_shrine",          (0.96, 0.80, 1.18), 0.90),
    ("bg_split_regieleki.png",     "split_decision_ruins",  (1.12, 1.06, 0.82), 1.02),
    ("bg_split_regidrago.png",     "split_decision_ruins",  (1.18, 0.76, 0.82), 0.92),
    ("bg_scarlet_bog.png",         "scarlet_bog",           (1.00, 1.00, 1.00), 1.00),
    # Gen 9 — Paldea & Kitakami
    ("bg_area_zero_koraidon.png",  "area_zero_cavern",      (1.12, 1.02, 0.88), 1.02),
    ("bg_area_zero_miraidon.png",  "area_zero_cavern",      (0.88, 1.02, 1.16), 1.02),
    ("bg_shrine_wo_chien.png",     "paldea_sealed_shrine",  (0.88, 1.10, 0.96), 1.00),
    ("bg_shrine_chien_pao.png",    "paldea_sealed_shrine",  (0.84, 1.04, 1.22), 1.05),
    ("bg_shrine_ting_lu.png",      "paldea_sealed_shrine",  (1.16, 0.98, 0.80), 1.00),
    ("bg_shrine_chi_yu.png",       "paldea_sealed_shrine",  (1.12, 0.84, 0.94), 0.94),
    ("bg_dreaded_den.png",         "dreaded_den",           (1.00, 1.00, 1.00), 1.00),
    ("bg_area_zero_underdepths.png", "area_zero_underdepths", (1.00, 1.00, 1.00), 1.00),
]


def _draw_hex_ring(draw: ImageDraw.ImageDraw, cx: float, cy: float, radius: float, col: tuple[int, int, int, int], width: int = 2) -> None:
    pts = []
    for k in range(6):
        a = k * (math.pi / 3.0) - math.pi / 6.0
        pts.append((cx + math.cos(a) * radius, cy + math.sin(a) * radius))
    pts.append(pts[0])
    draw.line(pts, fill=col, width=width)


def build_wave3_altar(
    name: str,
    base_col: tuple[int, int, int],
    stone_hi: tuple[int, int, int],
    stone_lo: tuple[int, int, int],
    rim_col: tuple[int, int, int],
    rune_col: tuple[int, int, int],
    motif: str = "runes",
    seed: int = 300,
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
            # Crisp 1px dark outer outline
            if r >= 120.2:
                px[x, y] = (14, 12, 18, 255)
                continue
            # Rim bezel
            if 111.0 <= r < 120.2:
                t = (r - 111.0) / 9.2
                seg = int((ang + math.pi) / (math.pi / 12.0)) % 2
                shade = 1.09 if seg == 0 else 0.89
                col = tuple(min(255, max(0, int(c * shade * (1.0 - t * 0.16)))) for c in rim_col)
                px[x, y] = (*col, 255)
                continue

            # Concentric stone / alloy / crystal base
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

            # Motif-specific glowing inlays
            if motif in ("runes", "reactor", "prism", "seal"):
                if abs(r - 92.0) < 3.0 or abs(r - 56.0) < 2.6 or abs(r - 24.0) < 2.2:
                    dash = math.sin(ang * 16.0) if r > 40 else math.cos(ang * 8.0)
                    if dash > -0.30 or motif in ("reactor", "prism"):
                        col = rune_col
            elif motif == "sunne":
                if abs(r - 92.0) < 3.2 or abs(r - 44.0) < 3.0:
                    col = rune_col
                # 8 radiating solar flare rays
                ray_a = abs(((ang + math.pi) % (math.pi / 4.0)) - math.pi / 8.0)
                if 44.0 <= r <= 92.0 and ray_a < 0.075:
                    col = rune_col
            elif motif == "moone":
                if abs(r - 92.0) < 3.0 or abs(r - 56.0) < 2.4:
                    col = rune_col
                # Glowing lunar crescent emblem in the center!
                d_main = math.hypot(dx, dy)
                d_cut = math.hypot(dx - 11.0, dy + 4.0)
                if d_main < 26.0 and d_cut > 21.0:
                    col = rune_col
            elif motif == "prism_cracks":
                if abs(r - 94.0) < 2.6 or abs(r - 52.0) < 2.2:
                    col = rune_col
                if 16.0 < r < 104.0 and abs(math.sin(ang * 6.0 + r * 0.04)) < 0.055:
                    col = (255, 250, 224)
            elif motif == "moss":
                if abs(r - 90.0) < 2.6 or abs(r - 54.0) < 2.2:
                    if math.sin(ang * 12.0) > -0.2:
                        col = rune_col
                if r > 58.0 and math.sin(ang * 7.0 + r * 0.14) > 0.56:
                    col = (68, 140, 74)
            elif motif == "bog":
                if abs(r - 90.0) < 2.4 or abs(r - 54.0) < 2.0:
                    col = rune_col
                if r > 62.0 and math.sin(ang * 8.0 + r * 0.12) > 0.52:
                    col = (138, 58, 54)
            elif motif == "dynamax":
                if abs(r - 94.0) < 3.4 or abs(r - 54.0) < 2.8:
                    col = rune_col
                if 20.0 < r < 108.0 and abs(math.sin(ang * 5.0 + r * 0.09)) < 0.07:
                    col = (255, 76, 138)
            elif motif == "snow_royal":
                if abs(r - 92.0) < 3.0 or abs(r - 52.0) < 2.4:
                    col = rune_col
                if r > 66.0 and math.sin(ang * 9.0 + r * 0.15) > 0.65:
                    col = (218, 236, 248)
            elif motif in ("regi_eleki", "regi_drago"):
                if abs(r - 98.0) < 2.8:
                    col = rune_col
            elif motif == "underdepths":
                if abs(r - 96.0) < 3.2:
                    # Rainbow iridescent rim shimmer!
                    hue = (ang + math.pi) / math.tau
                    rc = (
                        int(170 + 85 * math.sin(hue * math.tau)),
                        int(180 + 75 * math.sin(hue * math.tau + 2.1)),
                        int(190 + 65 * math.sin(hue * math.tau + 4.2)),
                    )
                    col = rc

            px[x, y] = (*col, 255)

    # Vector pixel-art overlays (hexagons, glowing floor-dot patterns, rainbow prisms)
    d = ImageDraw.Draw(img)
    if motif == "hex_zygarde":
        for hr in (28, 54, 84):
            _draw_hex_ring(d, cx, cy, hr, (*rune_col, 255), width=3)
        for k in range(6):
            a = k * (math.pi / 3.0)
            hx = cx + math.cos(a) * 54
            hy = cy + math.sin(a) * 54
            _draw_hex_ring(d, hx, hy, 14, (148, 255, 168, 255), width=2)
    elif motif == "underdepths":
        for hr, col in [(26, (255, 246, 178, 255)), (52, (98, 248, 255, 255)), (80, (238, 144, 255, 255))]:
            _draw_hex_ring(d, cx, cy, hr, col, width=3)
        for k in range(6):
            a = k * (math.pi / 3.0) - math.pi / 6.0
            d.line([(cx + math.cos(a) * 26, cy + math.sin(a) * 26), (cx + math.cos(a) * 80, cy + math.sin(a) * 80)], fill=(172, 252, 255, 255), width=2)
    elif motif == "regi_eleki":
        # Canonical 7-dot Regieleki Split-Decision Ruins floor pattern (glowing neon-yellow X!)
        eleki_dots = [
            (cx, cy),
            (cx - 28, cy), (cx + 28, cy),
            (cx - 56, cy - 30), (cx - 56, cy + 30),
            (cx + 56, cy - 30), (cx + 56, cy + 30),
        ]
        # Connect circuit traces softly
        d.line([(cx - 56, cy - 30), (cx - 28, cy), (cx - 56, cy + 30)], fill=(120, 108, 34, 255), width=3)
        d.line([(cx + 56, cy - 30), (cx + 28, cy), (cx + 56, cy + 30)], fill=(120, 108, 34, 255), width=3)
        d.line([(cx - 28, cy), (cx + 28, cy)], fill=(120, 108, 34, 255), width=3)
        for dxp, dyp in eleki_dots:
            d.ellipse([dxp - 12, dyp - 12, dxp + 12, dyp + 12], fill=(255, 214, 42, 255), outline=(42, 36, 18, 255))
            d.ellipse([dxp - 6, dyp - 6, dxp + 6, dyp + 6], fill=(255, 252, 198, 255))
    elif motif == "regi_drago":
        # Canonical 7-dot Regidrago Split-Decision Ruins floor pattern (glowing crimson Y-jaw!)
        drago_dots = [
            (cx, cy - 42),
            (cx - 32, cy - 18), (cx + 32, cy - 18),
            (cx, cy + 2),
            (cx - 32, cy + 26), (cx + 32, cy + 26),
            (cx, cy + 52),
        ]
        d.line([(cx, cy - 42), (cx - 32, cy - 18), (cx, cy + 2), (cx + 32, cy - 18), (cx, cy - 42)], fill=(124, 28, 44, 255), width=3)
        d.line([(cx - 32, cy + 26), (cx, cy + 52), (cx + 32, cy + 26)], fill=(124, 28, 44, 255), width=3)
        for dxp, dyp in drago_dots:
            d.ellipse([dxp - 12, dyp - 12, dxp + 12, dyp + 12], fill=(238, 46, 78, 255), outline=(40, 12, 18, 255))
            d.ellipse([dxp - 6, dyp - 6, dxp + 6, dyp + 6], fill=(255, 184, 198, 255))
    elif motif == "area_zero":
        _draw_hex_ring(d, cx, cy, 42, (112, 240, 255, 255), width=2)
        _draw_hex_ring(d, cx, cy, 76, (186, 224, 242, 255), width=2)
    elif motif == "reflection":
        for k in range(8):
            a = k * (math.pi / 4.0)
            p1 = (cx + math.cos(a) * 24, cy + math.sin(a) * 24)
            p2 = (cx + math.cos(a) * 90, cy + math.sin(a) * 90)
            d.line([p1, p2], fill=(255, 198, 232, 255), width=2)

    save_png(img, name)


def build_wave3_props() -> None:
    # 1. Zygarde Terminus Cave Limestone Spire with Glowing Emerald Hexagonal Crystal Veins
    img = Image.new("RGBA", (72, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(8, 158), (12, 66), (22, 18), (38, 6), (54, 26), (62, 74), (64, 158)], fill=(44, 50, 52, 255), outline=(12, 16, 16, 255))
    d.polygon([(16, 156), (20, 68), (36, 16), (40, 156)], fill=(62, 72, 70, 255))
    # Glowing hexagonal emerald Zygarde cell clusters embedded in stone
    for hx, hy, hr in [(34, 44, 11), (26, 76, 10), (44, 96, 12), (30, 128, 11)]:
        pts = [(hx + math.cos(k * math.pi / 3.0) * hr, hy + math.sin(k * math.pi / 3.0) * hr) for k in range(6)]
        d.polygon(pts, fill=(44, 232, 116, 255), outline=(12, 46, 24, 255))
        pts_in = [(hx + math.cos(k * math.pi / 3.0) * (hr * 0.55), hy + math.sin(k * math.pi / 3.0) * (hr * 0.55)) for k in range(6)]
        d.polygon(pts_in, fill=(182, 255, 196, 255))
    save_png(img, "prop_zygarde_hex_cluster.png")

    # 2. Diancie Reflection Cave Pink & White Faceted Diamond Crystal Cluster
    img = Image.new("RGBA", (88, 136), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Main tall center diamond crystal
    d.polygon([(44, 8), (64, 42), (56, 130), (32, 130), (24, 42)], fill=(255, 154, 206, 255), outline=(56, 22, 46, 255))
    d.polygon([(44, 8), (44, 128), (32, 128), (25, 42)], fill=(255, 208, 234, 255))
    d.polygon([(44, 12), (56, 42), (44, 62)], fill=(255, 244, 252, 255))
    # Flanking smaller diamond shards
    d.polygon([(18, 46), (32, 74), (26, 130), (10, 130), (6, 76)], fill=(224, 124, 196, 255), outline=(52, 20, 44, 255))
    d.polygon([(18, 48), (18, 128), (10, 128), (8, 76)], fill=(255, 206, 240, 255))
    d.polygon([(70, 52), (82, 78), (76, 130), (60, 130), (56, 78)], fill=(242, 136, 196, 255), outline=(52, 20, 44, 255))
    d.polygon([(70, 54), (70, 128), (60, 128), (58, 78)], fill=(255, 224, 244, 255))
    # Crisp 4-point white diamond sparkle glints
    for sx, sy in [(44, 24), (20, 62), (70, 68)]:
        d.line([(sx - 6, sy), (sx + 6, sy)], fill=(255, 255, 255, 255), width=2)
        d.line([(sx, sy - 6), (sx, sy + 6)], fill=(255, 255, 255, 255), width=2)
    save_png(img, "prop_diancie_diamond.png")

    # 3 & 4. Ultra Wormhole Vortex (Golden Sunne & Violet Moone — additive!)
    for fname, c_outer, c_mid, c_core in [
        ("prop_ultra_wormhole_gold.png",   (96, 212, 255), (255, 206, 86), (255, 254, 232)),
        ("prop_ultra_wormhole_violet.png", (112, 72, 255), (236, 102, 255), (242, 236, 255)),
    ]:
        img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        px = img.load()
        for y in range(128):
            for x in range(128):
                dx = (x - 63.5) / 60.0
                dy = (y - 63.5) / 60.0
                r = math.hypot(dx, dy)
                if r >= 1.0:
                    continue
                ang = math.atan2(dy, dx)
                spiral = 0.55 + 0.45 * math.sin(ang * 5.0 - r * 14.0)
                if r < 0.24:
                    col = c_core
                    a = int(255 * (1.0 - r * 0.6))
                elif r < 0.62:
                    t = (r - 0.24) / 0.38
                    col = tuple(int(c_core[i] * (1.0 - t) + c_mid[i] * t) for i in range(3))
                    a = int(235 * (0.45 + 0.55 * spiral) * (1.0 - t * 0.35))
                else:
                    t = (r - 0.62) / 0.38
                    col = tuple(int(c_mid[i] * (1.0 - t) + c_outer[i] * t) for i in range(3))
                    a = int(190 * spiral * ((1.0 - t) ** 1.4))
                px[x, y] = (*col, max(0, min(255, a)))
        save_png(img, fname)

    # 5. Necrozma Megalo Tower Blinding Golden-White Prism Fracture Beam (additive!)
    img = Image.new("RGBA", (96, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(48, 2), (82, 158), (14, 158)], fill=(255, 224, 122, 110))
    d.polygon([(48, 6), (68, 158), (28, 158)], fill=(255, 246, 198, 180))
    d.polygon([(48, 10), (56, 158), (40, 158)], fill=(255, 255, 255, 245))
    # Sharp diagonal prism fracture shards cutting across
    d.polygon([(12, 44), (48, 56), (86, 38), (48, 68)], fill=(198, 244, 255, 190))
    d.polygon([(16, 102), (48, 92), (82, 110), (48, 106)], fill=(255, 196, 246, 180))
    save_png(img, "prop_prism_shard_beam.png")

    # 6. Slumbering Weald Shrine Pedestal holding the Rusted Sword & Rusted Shield!
    img = Image.new("RGBA", (96, 112), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Mossy circular ancient Galarian stone altar plinth
    d.ellipse([8, 86, 88, 108], fill=(92, 104, 98, 255), outline=(20, 24, 22, 255))
    d.rectangle([18, 56, 78, 94], fill=(116, 128, 122, 255), outline=(22, 26, 24, 255))
    d.rectangle([22, 60, 74, 68], fill=(144, 156, 150, 255))
    # Moss draped over stone pedestal
    for mx, my, mw, mh in [(14, 54, 22, 11), (62, 56, 20, 10), (22, 84, 24, 11), (56, 86, 22, 10)]:
        d.ellipse([mx, my, mx + mw, my + mh], fill=(64, 132, 76, 255), outline=(20, 44, 26, 255))
    # Rusted Sword planted vertically on the left side of the altar (iconic Zacian relic!)
    d.polygon([(34, 12), (39, 18), (39, 54), (29, 54), (29, 18)], fill=(138, 128, 124, 255), outline=(28, 24, 24, 255))
    d.rectangle([32, 18, 35, 52], fill=(176, 194, 208, 255))  # glint along ancient blade
    d.rectangle([22, 48, 46, 54], fill=(142, 104, 72, 255), outline=(28, 20, 16, 255))  # rusted crossguard
    d.rectangle([31, 54, 37, 62], fill=(104, 72, 52, 255), outline=(24, 18, 14, 255))
    # Rusted Shield resting upright on the right side of the altar (iconic Zamazenta relic!)
    shield = [(52, 22), (76, 22), (78, 42), (64, 62), (50, 42)]
    d.polygon(shield, fill=(136, 114, 106, 255), outline=(28, 22, 20, 255))
    d.polygon([(56, 26), (72, 26), (73, 41), (64, 55), (55, 41)], fill=(166, 142, 134, 255), outline=(88, 66, 56, 255))
    d.ellipse([60, 34, 68, 42], fill=(176, 220, 255, 255), outline=(56, 68, 84, 255))  # faint ancient hero crest glow
    save_png(img, "prop_slumbering_sword_shield.png")

    # 7. Hammerlocke Tower Crimson-Magenta Dynamax Storm Beam (additive!)
    img = Image.new("RGBA", (96, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([18, 0, 78, 160], fill=(212, 28, 92, 120))
    d.rectangle([30, 0, 66, 160], fill=(255, 58, 118, 190))
    d.rectangle([41, 0, 55, 160], fill=(255, 214, 232, 240))
    # Swirling Dynamax storm cloud rings wrapping the beam
    for ry in (28, 72, 118):
        d.arc([8, ry - 12, 88, ry + 12], start=0, end=360, fill=(255, 92, 146, 220), width=4)
        d.arc([14, ry - 8, 82, ry + 8], start=20, end=210, fill=(255, 228, 238, 220), width=2)
    save_png(img, "prop_dynamax_beam_red.png")

    # 8. Crown Shrine Tattered Snow-Dusted Royal Emerald-Gold Banner (richly shaded cloth folds!)
    img = Image.new("RGBA", (64, 144), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Weathered iron banner pole & snow-capped crossbar
    d.rectangle([28, 8, 36, 142], fill=(74, 82, 92, 255), outline=(18, 22, 28, 255))
    d.rectangle([29, 10, 32, 140], fill=(112, 122, 134, 255))
    d.rectangle([8, 14, 56, 22], fill=(138, 114, 68, 255), outline=(24, 20, 14, 255))
    # Deeply shaded tattered emerald cloth standard with vertical drapery folds & gold hem
    cloth = [(12, 22), (52, 22), (50, 96), (40, 114), (32, 98), (22, 118), (14, 94)]
    d.polygon(cloth, fill=(28, 72, 58, 255), outline=(14, 26, 24, 255))
    d.polygon([(15, 25), (49, 25), (47, 92), (32, 95), (17, 91)], fill=(38, 96, 74, 255))
    # Drapery highlights & shadow folds
    d.rectangle([18, 26, 24, 92], fill=(54, 126, 94, 255))
    d.rectangle([38, 26, 44, 90], fill=(24, 64, 52, 255))
    d.line([(16, 28), (48, 28)], fill=(214, 174, 72, 255), width=2)
    d.line([(16, 88), (46, 88)], fill=(214, 174, 72, 255), width=2)
    # Golden royal Crown Tundra 3-point crown crest with shading
    crown = [(22, 64), (24, 44), (30, 52), (32, 40), (34, 52), (40, 44), (42, 64)]
    d.polygon(crown, fill=(238, 192, 74, 255), outline=(72, 48, 16, 255))
    d.rectangle([24, 58, 40, 62], fill=(192, 142, 44, 255))
    # Soft snow cap on crossbar
    d.ellipse([10, 10, 54, 18], fill=(212, 232, 246, 255), outline=(68, 92, 114, 255))
    save_png(img, "prop_crown_royal_banner.png")

    # 9. Paldea Treasures of Ruin Glowing Carved Seal Stake (white-neutral core tinted per shrine in Godot!)
    img = Image.new("RGBA", (48, 112), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Tapered ancient stake driven into rock
    stake = [(24, 6), (36, 24), (32, 106), (16, 106), (12, 24)]
    d.polygon(stake, fill=(214, 220, 228, 255), outline=(24, 22, 32, 255))
    d.polygon([(24, 10), (32, 24), (29, 102), (24, 102)], fill=(172, 180, 192, 255))
    # Glowing carved Paldean seal bands along stake
    for sy in (30, 48, 66, 84):
        d.rectangle([16, sy, 32, sy + 7], fill=(255, 255, 255, 255))
        d.rectangle([19, sy + 2, 29, sy + 5], fill=(236, 248, 255, 255))
    # Top diamond seal pommel
    d.polygon([(24, 8), (31, 20), (24, 30), (17, 20)], fill=(255, 255, 255, 255), outline=(42, 46, 58, 255))
    save_png(img, "prop_ruin_seal_stake.png")

    # 10. Kitakami Dreaded Den Mossy Stone Lantern (`toro`) with Warm Weathered Shading
    img = Image.new("RGBA", (64, 112), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Weathered dark-warm stone plinth + post (matches sunset mountain rock!)
    d.rectangle([14, 96, 50, 108], fill=(78, 76, 68, 255), outline=(22, 20, 18, 255))
    d.rectangle([16, 98, 36, 106], fill=(104, 98, 86, 255))
    d.rectangle([24, 62, 40, 98], fill=(88, 86, 76, 255), outline=(22, 20, 18, 255))
    d.rectangle([26, 64, 33, 96], fill=(116, 110, 96, 255))
    # Lantern fire chamber with warm glowing firelight
    d.rectangle([18, 36, 46, 64], fill=(96, 92, 82, 255), outline=(22, 20, 18, 255))
    d.rectangle([23, 42, 41, 58], fill=(255, 174, 62, 255), outline=(74, 42, 18, 255))
    d.ellipse([27, 45, 37, 55], fill=(255, 242, 182, 255))
    # Curved stone pagoda cap + finial
    d.polygon([(6, 38), (18, 20), (46, 20), (58, 38)], fill=(86, 84, 74, 255), outline=(22, 20, 18, 255))
    d.polygon([(12, 36), (20, 22), (34, 22), (30, 36)], fill=(114, 108, 94, 255))
    d.ellipse([26, 10, 38, 22], fill=(96, 94, 82, 255), outline=(22, 20, 18, 255))
    # Lush deep Kitakami moss patches
    for mx, my, mw, mh in [(12, 24, 18, 9), (38, 26, 16, 8), (16, 92, 16, 8)]:
        d.ellipse([mx, my, mx + mw, my + mh], fill=(56, 114, 52, 255), outline=(20, 42, 20, 255))
    save_png(img, "prop_oni_stone_lantern.png")

    # 11. Towering Deeply Shaded Faceted Iridescent Hexagonal Tera-Crystal Spire (Area Zero & Underdepths!)
    img = Image.new("RGBA", (88, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Dark cavern stone base anchor
    d.polygon([(6, 158), (16, 126), (72, 126), (82, 158)], fill=(34, 44, 62, 255), outline=(12, 18, 28, 255))
    # Main towering faceted crystalline spire (deep sapphire shadows + luminous aqua/iridescent ridge facets)
    d.polygon([(44, 4), (66, 36), (62, 152), (26, 152), (22, 36)], fill=(48, 128, 182, 255), outline=(16, 28, 52, 255))
    d.polygon([(44, 4), (44, 150), (26, 150), (23, 36)], fill=(96, 202, 236, 255))
    d.polygon([(44, 6), (55, 36), (44, 56), (34, 36)], fill=(208, 248, 255, 255))
    # Rich jewel-toned prismatic reflections (orchid pink & warm pale gold)
    d.polygon([(44, 48), (61, 68), (44, 94), (29, 70)], fill=(198, 138, 224, 215))
    d.polygon([(44, 94), (59, 118), (44, 140), (31, 118)], fill=(154, 226, 216, 225))
    d.line([(44, 6), (44, 150)], fill=(214, 252, 255, 255), width=2)
    # Flanking smaller faceted crystal points
    d.polygon([(16, 62), (28, 86), (24, 152), (8, 152), (6, 90)], fill=(42, 108, 162, 255), outline=(16, 26, 48, 255))
    d.polygon([(16, 64), (16, 150), (9, 150), (8, 90)], fill=(86, 188, 226, 255))
    d.polygon([(72, 66), (82, 90), (78, 152), (62, 152), (58, 92)], fill=(54, 122, 178, 255), outline=(16, 26, 48, 255))
    d.polygon([(72, 68), (72, 150), (63, 150), (60, 92)], fill=(104, 198, 234, 255))
    # Specular glints
    for sx, sy in [(44, 20), (22, 86), (66, 96)]:
        d.line([(sx - 4, sy), (sx + 4, sy)], fill=(255, 255, 255, 255), width=2)
        d.line([(sx, sy - 4), (sx, sy + 4)], fill=(255, 255, 255, 255), width=2)
    save_png(img, "prop_tera_hex_spire.png")

    # 12. Chi-Yu Firescourge Ethereal Blue-and-Orange Spirit Flame (additive!)
    img = Image.new("RGBA", (64, 96), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Outer eerie cobalt-cyan flame silhouette
    d.polygon([(32, 4), (54, 46), (52, 76), (32, 92), (12, 76), (10, 46)], fill=(46, 156, 255, 195))
    # Inner fierce orange-gold bead flame core
    d.polygon([(32, 22), (46, 54), (42, 78), (32, 86), (22, 78), (18, 54)], fill=(255, 128, 38, 235))
    d.polygon([(32, 38), (39, 60), (32, 78), (25, 60)], fill=(255, 244, 192, 255))
    save_png(img, "prop_spirit_flame_blue_orange.png")


def main() -> None:
    print("=== BUILDING WAVE 3 CANONICAL 1-FOR-1 HD-2D LEGENDARY PACK (28 GEN 6-9 BIOMES) ===")
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Verify & process all 27 unique 480x270 nearest-neighbor lossless backdrops
    loaded_sources: dict[str, Image.Image] = {}
    for key, fname in WAVE3_SOURCES.items():
        p = ARTIFACTS_DIR / fname
        if not p.is_file():
            raise FileNotFoundError(f"Missing generated Wave 3 backdrop: {p}")
        loaded_sources[key] = Image.open(p)

    for dst_name, src_key, tint, bright in WAVE3_BACKDROP_OUTPUTS:
        save_png(quantize_backdrop(loaded_sources[src_key], tint, bright), dst_name)
        print(f"[OK] Backdrop: {dst_name}")

    # 2. Build 18 bespoke 256x256 circular canonical floor altar discs
    altars = [
        ("altar_team_flare_life.png",  (56, 68, 86),   (92, 114, 138),  (24, 30, 42),   (112, 148, 178), (92, 248, 255),  "reactor",      301),
        ("altar_team_flare_dest.png",  (62, 42, 48),   (96, 62, 72),    (28, 18, 22),   (126, 64, 74),   (255, 68, 92),   "reactor",      302),
        ("altar_terminus_cave.png",    (52, 58, 56),   (82, 92, 86),    (24, 28, 28),   (86, 112, 94),   (78, 246, 138),  "hex_zygarde",  303),
        ("altar_reflection_cave.png",  (96, 86, 118),  (154, 138, 184), (48, 40, 64),   (194, 152, 212), (255, 192, 232), "reflection",   304),
        ("altar_sunne.png",            (184, 148, 92), (232, 194, 128), (102, 76, 42),  (222, 178, 98),  (255, 224, 96),  "sunne",        305),
        ("altar_moone.png",            (66, 74, 124),  (112, 124, 186), (30, 34, 68),   (136, 142, 206), (206, 172, 255), "moone",        306),
        ("altar_megalo_tower.png",     (34, 34, 48),   (64, 64, 88),    (14, 14, 22),   (92, 94, 126),   (255, 238, 146), "prism_cracks", 307),
        ("altar_alolan_ruins.png",     (136, 124, 98), (182, 168, 134), (68, 60, 46),   (174, 154, 108), (255, 214, 102), "moss",         308),
        ("altar_slumbering_weald.png", (76, 98, 92),   (118, 146, 136), (34, 48, 44),   (108, 138, 128), (156, 224, 255), "moss",         309),
        ("altar_hammerlocke.png",      (56, 52, 66),   (88, 82, 102),   (24, 20, 30),   (112, 74, 96),   (255, 58, 118),  "dynamax",      310),
        ("altar_crown_shrine.png",     (108, 122, 136),(162, 180, 198), (52, 62, 76),   (166, 154, 104), (144, 242, 186), "snow_royal",   311),
        ("altar_split_eleki.png",      (48, 52, 58),   (76, 82, 90),    (22, 24, 28),   (132, 124, 64),  (255, 226, 62),  "regi_eleki",   312),
        ("altar_split_drago.png",      (54, 44, 52),   (84, 68, 78),    (24, 18, 22),   (126, 56, 72),   (242, 62, 92),   "regi_drago",   313),
        ("altar_scarlet_bog.png",      (98, 78, 72),   (138, 108, 98),  (48, 36, 34),   (142, 84, 82),   (255, 162, 204), "bog",          314),
        ("altar_area_zero.png",        (106, 122, 134),(156, 178, 192), (48, 58, 68),   (146, 168, 182), (118, 240, 255), "area_zero",    315),
        ("altar_ruin_shrine.png",      (114, 110, 98), (158, 154, 138), (54, 52, 46),   (142, 136, 116), (224, 214, 162), "seal",         316),
        ("altar_dreaded_den.png",      (108, 110, 92), (154, 156, 128), (52, 54, 44),   (138, 144, 104), (255, 194, 96),  "moss",         317),
        ("altar_underdepths.png",      (54, 104, 132), (108, 188, 218), (24, 48, 68),   (144, 236, 255), (176, 252, 255), "underdepths",  318),
    ]
    for a_args in altars:
        build_wave3_altar(*a_args)
        print(f"[OK] Circular Altar: {a_args[0]} (256x256)")

    # 3. Build 12 bespoke Wave 3 canonical landmark props
    build_wave3_props()
    print("[OK] Built 12 bespoke Wave 3 canonical landmark props")
    total = len(list(OUT_DIR.glob("*.png")))
    print(f"=== COMPLETE: {total} total PNG assets in {OUT_DIR} ===")


if __name__ == "__main__":
    main()
