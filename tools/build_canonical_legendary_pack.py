#!/usr/bin/env python3
"""
Builds the complete 1-for-1 Canonical HD-2D Asset Pack for ALL 19 remaining
static Legendary environments into res://assets/tiles/legendary_domains/
with lossless nearest-neighbor Godot 4 .import sidecars.
"""

from __future__ import annotations

import math
import random
from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image, ImageDraw, ImageEnhance

from build_legendary_hd2d_assets import (
    ARTIFACT_DIR,
    OUT_DIR,
    add_pixel_outline,
    bayer,
    build_circular_altar,
    clamp_u8,
    lerp_col,
    save_asset,
)

# ==============================================================================
# 1. PROCESS ALL 11 NEW PANORAMIC BACKDROPS (+ ELEMENTAL REGI & TAO VARIANTS)
# ==============================================================================

NEW_BACKDROPS: Dict[str, Path] = {
    "bg_cave_of_origin_magma.png": ARTIFACT_DIR / "bg_cave_of_origin_magma_1797769315679.jpg",
    "bg_cave_of_origin_marine.png": ARTIFACT_DIR / "bg_cave_of_origin_marine_1797769289160.jpg",
    "bg_spear_pillar.png": ARTIFACT_DIR / "bg_spear_pillar_1797769241864.jpg",
    "bg_whirl_islands.png": ARTIFACT_DIR / "bg_whirl_islands_1797769229723.jpg",
    "bg_bell_tower.png": ARTIFACT_DIR / "bg_bell_tower_1797769227617.jpg",
    "bg_giant_chasm.png": ARTIFACT_DIR / "bg_giant_chasm_1797769351271.jpg",
    "bg_kanto_power_plant.png": ARTIFACT_DIR / "bg_kanto_power_plant_1797769491885.jpg",
    "bg_mt_ember.png": ARTIFACT_DIR / "bg_mt_ember_1797769455919.jpg",
    "bg_dragonspiral_tower.png": ARTIFACT_DIR / "bg_dragonspiral_tower_1797769362874.jpg",
    "bg_birth_island.png": ARTIFACT_DIR / "bg_birth_island_1797769439741.jpg",
    "bg_newmoon_island.png": ARTIFACT_DIR / "bg_newmoon_island_1797769431191.jpg",
    "bg_old_chateau_tv_room.png": ARTIFACT_DIR / "bg_old_chateau_tv_room_1797769293348.jpg",
    "bg_regi_chamber.png": ARTIFACT_DIR / "bg_regi_chamber_1797769486217.jpg",
}


def quantize_backdrop(src: Image.Image, tint: Tuple[float, float, float] = (1.0, 1.0, 1.0), brightness: float = 1.0) -> Image.Image:
    small = src.convert("RGB").resize((480, 270), Image.Resampling.LANCZOS)
    if tint != (1.0, 1.0, 1.0) or brightness != 1.0:
        px = small.load()
        tr, tg, tb = tint
        for y in range(270):
            for x in range(480):
                r, g, b = px[x, y]
                px[x, y] = (
                    clamp_u8(r * tr * brightness),
                    clamp_u8(g * tg * brightness),
                    clamp_u8(b * tb * brightness),
                )
    small = ImageEnhance.Contrast(small).enhance(1.06)
    small = ImageEnhance.Color(small).enhance(1.08)
    return small.quantize(colors=112, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG).convert("RGBA")


def process_all_new_backdrops() -> None:
    for fname, src_path in NEW_BACKDROPS.items():
        if not src_path.is_file():
            print(f"[WARN] Missing backdrop: {src_path}")
            continue
        raw = Image.open(src_path)
        save_asset(quantize_backdrop(raw), fname)
        print(f"[OK] Backdrop: {fname}")

    # Dedicated elemental variants of Dragonspiral Tower (Reshiram blazing gold vs Zekrom dark thunderhead)
    ds_src = NEW_BACKDROPS["bg_dragonspiral_tower.png"]
    if ds_src.is_file():
        raw_ds = Image.open(ds_src)
        save_asset(quantize_backdrop(raw_ds, (1.12, 1.02, 0.86), 1.04), "bg_dragonspiral_reshiram.png")
        save_asset(quantize_backdrop(raw_ds, (0.62, 0.72, 1.05), 0.78), "bg_dragonspiral_zekrom.png")
        print("[OK] Variants: bg_dragonspiral_reshiram.png & bg_dragonspiral_zekrom.png")

    # Dedicated elemental variants of Regi Sealed Chambers (Desert Ruins, Island Cave, Ancient Tomb, Snowpoint)
    rg_src = NEW_BACKDROPS["bg_regi_chamber.png"]
    if rg_src.is_file():
        raw_rg = Image.open(rg_src)
        save_asset(quantize_backdrop(raw_rg, (1.14, 0.96, 0.74), 1.00), "bg_regi_desert_ruins.png")
        save_asset(quantize_backdrop(raw_rg, (0.64, 0.96, 1.24), 1.02), "bg_regi_island_cave.png")
        save_asset(quantize_backdrop(raw_rg, (0.76, 0.84, 0.98), 0.86), "bg_regi_ancient_tomb.png")
        save_asset(quantize_backdrop(raw_rg, (0.82, 0.96, 1.12), 0.94), "bg_regi_snowpoint_temple.png")
        print("[OK] Variants: 4 elemental Regi Sealed Chamber backdrops")


# ==============================================================================
# 2. BESPOKE 1-FOR-1 FLOOR ALTARS (CIRCULAR, TRIANGULAR BIRTH ISLAND, PARLOR)
# ==============================================================================

def build_triangular_birth_island_altar() -> None:
    """Canonical Birth Island triangular dark-slate meteorite plateau (256x256 RGBA)."""
    size = 256
    cx, cy = 128.0, 138.0
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    # Equilateral triangle pointing upward toward the camera horizon
    verts = [(128.0, 14.0), (242.0, 224.0), (14.0, 224.0)]

    def sign(p1, p2, p3):
        return (p1[0] - p3[0]) * (p2[1] - p3[1]) - (p2[0] - p3[0]) * (p1[1] - p3[1])

    def dist_seg(x, y, a, b):
        dx, dy = b[0] - a[0], b[1] - a[1]
        l2 = dx * dx + dy * dy
        t = max(0.0, min(1.0, ((x - a[0]) * dx + (y - a[1]) * dy) / max(1.0, l2)))
        return math.hypot(x - (a[0] + t * dx), y - (a[1] + t * dy))

    for y in range(size):
        for x in range(size):
            d1 = sign((x, y), verts[0], verts[1])
            d2 = sign((x, y), verts[1], verts[2])
            d3 = sign((x, y), verts[2], verts[0])
            has_neg = (d1 < 0) or (d2 < 0) or (d3 < 0)
            has_pos = (d1 > 0) or (d2 > 0) or (d3 > 0)
            if has_neg and has_pos:
                continue
            ed = min(dist_seg(x, y, verts[0], verts[1]), dist_seg(x, y, verts[1], verts[2]), dist_seg(x, y, verts[2], verts[0]))
            # Subtle organic rock erosion on edge
            ed_jit = ed + math.sin(x * 0.14 + y * 0.11) * 1.8
            if ed_jit < 1.2:
                continue
            bv = bayer(x, y)
            shade = 0.44 + (-((x - cx) * 0.4 + (y - cy) * 0.5) / 140.0) * 0.25 + (bv - 0.5) * 0.12
            if ed < 9.0:
                shade += 0.12
            col = lerp_col((20, 22, 38), (54, 58, 86), max(0.0, min(1.0, shade)))
            # Glowing crimson-and-cyan DNA orbital lines etched into the triangular plateau
            rad = math.hypot(x - cx, y - cy)
            if abs(ed - 16.0) < 1.8 or abs(rad - 48.0) < 2.0 or abs(rad - 24.0) < 1.8:
                col = (255, 86, 126) if (int(x + y) % 10 < 5) else (76, 232, 224)
            elif ed_jit < 3.4:
                col = (10, 10, 18)
            px[x, y] = (col[0], col[1], col[2], 255)
    save_asset(img, "altar_birth_island.png")
    print("[OK] Triangular Altar: altar_birth_island.png")


def build_old_chateau_parlor_floor() -> None:
    """Worn Victorian wooden floorboards + ornate dark-crimson parlor rug medallion (256x256 RGBA)."""
    size = 256
    cx = cy = 128.0
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        for x in range(size):
            dist = math.hypot(x - cx, y - cy)
            if dist > 122.0:
                continue
            bv = bayer(x, y)
            # Outer worn dark mahogany floorboards
            plank_seam = (y % 18 == 0) or ((x + (y // 18) * 43) % 52 == 0)
            grain = math.sin(x * 0.25 + (y // 18) * 2.1) * 0.08
            wood_t = 0.45 + grain + (bv - 0.5) * 0.10
            col = lerp_col((38, 24, 18), (82, 54, 38), max(0.0, min(1.0, wood_t)))
            if plank_seam:
                col = (20, 12, 10)
            # Central ornate antique oval/circular crimson-and-gold parlor rug
            if dist < 96.0:
                if dist > 91.0 or (78.0 < dist < 83.0):
                    col = (208, 162, 74) if bv > 0.4 else (142, 102, 42)
                else:
                    pat = math.sin(x * 0.28) * math.cos(y * 0.28)
                    col = lerp_col((68, 22, 42), (124, 34, 62), 0.5 + pat * 0.45)
                    if abs(dist - 44.0) < 2.2:
                        col = (196, 152, 72)
            if dist > 119.5:
                col = (16, 10, 14)
            px[x, y] = (col[0], col[1], col[2], 255)
    save_asset(img, "altar_old_chateau.png")
    print("[OK] Parlor Floor: altar_old_chateau.png")


def build_all_canonical_altars() -> None:
    build_circular_altar(
        "altar_terra_cave.png",
        stone_dark=(24, 14, 14), stone_mid=(56, 30, 26), stone_light=(98, 54, 42),
        rune_glow=(255, 112, 28), rune_core=(255, 228, 124), accent_moss=(210, 62, 18),
        seed=383, eroded_rim=True, cracked_void=True,
    )
    build_circular_altar(
        "altar_marine_cave.png",
        stone_dark=(16, 34, 54), stone_mid=(36, 70, 98), stone_light=(78, 124, 152),
        rune_glow=(26, 206, 248), rune_core=(198, 250, 255), accent_moss=(34, 142, 156),
        seed=382, eroded_rim=True,
    )
    build_circular_altar(
        "altar_spear_pillar.png",
        stone_dark=(122, 118, 126), stone_mid=(186, 182, 188), stone_light=(238, 234, 232),
        rune_glow=(122, 198, 255), rune_core=(240, 248, 255), accent_moss=(0, 0, 0),
        seed=483, eroded_rim=True, marble_gold=True,
    )
    build_circular_altar(
        "altar_whirl_islands.png",
        stone_dark=(18, 36, 52), stone_mid=(42, 72, 92), stone_light=(88, 124, 142),
        rune_glow=(128, 222, 252), rune_core=(230, 252, 255), accent_moss=(42, 118, 86),
        seed=249, eroded_rim=True,
    )
    build_circular_altar(
        "altar_bell_tower.png",
        stone_dark=(92, 42, 22), stone_mid=(166, 94, 34), stone_light=(232, 174, 62),
        rune_glow=(255, 214, 72), rune_core=(255, 250, 204), accent_moss=(0, 0, 0),
        seed=250, eroded_rim=False, marble_gold=True,
    )
    build_circular_altar(
        "altar_glacial_grotto.png",
        stone_dark=(38, 72, 108), stone_mid=(88, 146, 188), stone_light=(178, 226, 248),
        rune_glow=(118, 238, 255), rune_core=(242, 254, 255), accent_moss=(148, 222, 246),
        seed=144, eroded_rim=True,
    )
    build_circular_altar(
        "altar_power_plant.png",
        stone_dark=(36, 40, 52), stone_mid=(76, 74, 82), stone_light=(126, 112, 98),
        rune_glow=(255, 212, 58), rune_core=(144, 242, 255), accent_moss=(58, 102, 54),
        seed=145, eroded_rim=False,
    )
    build_circular_altar(
        "altar_mt_ember.png",
        stone_dark=(32, 16, 16), stone_mid=(74, 34, 26), stone_light=(124, 58, 38),
        rune_glow=(255, 128, 26), rune_core=(255, 234, 134), accent_moss=(220, 74, 20),
        seed=146, eroded_rim=True, cracked_void=True,
    )
    build_circular_altar(
        "altar_dragonspiral.png",
        stone_dark=(48, 48, 58), stone_mid=(96, 96, 108), stone_light=(154, 152, 162),
        rune_glow=(238, 204, 116), rune_core=(255, 250, 228), accent_moss=(62, 102, 68),
        seed=643, eroded_rim=True,
    )
    build_circular_altar(
        "altar_regi_desert.png",
        stone_dark=(96, 68, 38), stone_mid=(156, 116, 68), stone_light=(214, 174, 114),
        rune_glow=(255, 198, 72), rune_core=(255, 246, 198), accent_moss=(126, 92, 52),
        seed=377, eroded_rim=True,
    )
    build_circular_altar(
        "altar_regi_steel.png",
        stone_dark=(42, 48, 60), stone_mid=(88, 98, 116), stone_light=(152, 164, 184),
        rune_glow=(168, 216, 255), rune_core=(240, 250, 255), accent_moss=(0, 0, 0),
        seed=379, eroded_rim=False, marble_gold=True,
    )
    build_circular_altar(
        "altar_newmoon.png",
        stone_dark=(18, 20, 36), stone_mid=(38, 42, 68), stone_light=(78, 86, 124),
        rune_glow=(172, 184, 242), rune_core=(236, 240, 255), accent_moss=(36, 68, 64),
        seed=491, eroded_rim=True,
    )
    build_triangular_birth_island_altar()
    build_old_chateau_parlor_floor()


# ==============================================================================
# 3. BESPOKE 1-FOR-1 CANONICAL LANDMARK PROPS (ZERO BLOCKY CUBES!)
# ==============================================================================

def build_spear_broken_column() -> None:
    """Broken weathered Greco-Roman fluted marble column with shattered diagonal top (76x216 RGBA)."""
    w, h = 76, 216
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx = w / 2.0
    m_dk, m_md, m_hi = (126, 122, 132), (192, 188, 194), (244, 240, 236)
    for y in range(28, h - 6):
        v = (y - 28) / float(h - 34)
        is_base = v > 0.88
        half_w = 27.0 if v > 0.94 else (23.0 if is_base else 19.0)
        for x in range(w):
            dx = x - cx
            if abs(dx) > half_w:
                continue
            # Shattered jagged diagonal top break!
            break_y = 42.0 + (dx / half_w) * 18.0 + math.sin(dx * 0.45) * 4.0
            if y < break_y:
                continue
            nx = dx / max(1.0, half_w)
            cyl = math.sqrt(max(0.0, 1.0 - min(0.99, nx * nx)))
            flute = math.cos(nx * math.pi * 6.0) * 0.14 if not is_base else 0.0
            shade = 0.26 + cyl * 0.56 - nx * 0.22 + flute + (bayer(x, y) - 0.5) * 0.10
            if y < break_y + 5.0:
                shade += 0.18  # Bright freshly fractured stone edge
            col = lerp_col(m_dk, m_md, max(0.0, min(1.0, shade * 1.4))) if shade < 0.58 else lerp_col(m_md, m_hi, (shade - 0.58) / 0.42)
            px[x, y] = (col[0], col[1], col[2], 255)
    save_asset(add_pixel_outline(img, (38, 36, 48, 255)), "prop_spear_broken_col.png")


def build_cosmic_rifts() -> None:
    """Dialga sapphire-cyan temporal rings + Palkia magenta-violet spatial fractures (180x116 RGBA)."""
    # 1. Dialga Temporal Clockwork Rings
    w, h = 180, 116
    timg = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    tdrw = ImageDraw.Draw(timg)
    cx, cy = w // 2, h // 2
    for rx, ry, col, wd in [
        (78, 44, (54, 152, 255, 195), 4),
        (74, 41, (148, 232, 255, 245), 2),
        (54, 30, (76, 188, 255, 210), 3),
        (34, 18, (216, 248, 255, 250), 2),
    ]:
        tdrw.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), outline=col, width=wd)
    # 12 clockwork radial tick runes around outer ring
    for i in range(12):
        ang = (i / 12.0) * math.tau
        x0, y0 = cx + math.cos(ang) * 56, cy + math.sin(ang) * 31
        x1, y1 = cx + math.cos(ang) * 76, cy + math.sin(ang) * 43
        tdrw.line([(x0, y0), (x1, y1)], fill=(198, 246, 255, 235), width=2)
    save_asset(timg, "prop_temporal_rift_ring.png")

    # 2. Palkia Magenta-Violet Spatial Fractures
    simg = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    sdrw = ImageDraw.Draw(simg)
    cracks = [
        [(cx, cy), (cx - 42, cy - 28), (cx - 76, cy - 18)],
        [(cx, cy), (cx + 38, cy - 32), (cx + 78, cy - 22)],
        [(cx, cy), (cx - 52, cy + 16), (cx - 82, cy + 36)],
        [(cx, cy), (cx + 48, cy + 20), (cx + 80, cy + 38)],
        [(cx, cy), (cx - 12, cy - 48)],
        [(cx, cy), (cx + 16, cy + 44)],
    ]
    sdrw.polygon([(cx, cy - 24), (cx + 36, cy), (cx, cy + 24), (cx - 36, cy)], fill=(214, 58, 198, 120), outline=(255, 192, 246, 240))
    for pts in cracks:
        sdrw.line(pts, fill=(198, 42, 182, 185), width=5)
        sdrw.line(pts, fill=(255, 134, 224, 240), width=3)
        sdrw.line(pts, fill=(255, 242, 255, 255), width=1)
    save_asset(simg, "prop_spatial_fracture.png")


def build_pagoda_eaves_and_maple() -> None:
    """Curved upturned golden-tiled Ecruteak pagoda eave + crimson autumn maple leaf."""
    w, h = 120, 108
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    drw = ImageDraw.Draw(img)
    # Crimson lacquered support pillar on outer side
    drw.rectangle((12, 46, 28, 104), fill=(138, 34, 28, 255))
    drw.rectangle((14, 46, 20, 104), fill=(184, 52, 38, 255))
    drw.rectangle((10, 44, 30, 50), fill=(224, 174, 62, 255))
    # Sweeping upturned curved golden-and-crimson pagoda eave
    roof_pts = [(4, 52), (24, 38), (58, 32), (96, 22), (114, 8), (104, 36), (62, 50), (14, 58)]
    drw.polygon(roof_pts, fill=(178, 114, 32, 255))
    drw.polygon([(8, 48), (28, 36), (62, 30), (98, 20), (112, 10), (96, 26), (58, 38), (20, 48)], fill=(246, 202, 78, 255))
    # Ornate bronze wind-bell dangling from the upturned eave tip
    drw.line([(106, 24), (106, 38)], fill=(232, 186, 74, 255), width=2)
    drw.polygon([(101, 38), (111, 38), (114, 50), (98, 50)], fill=(224, 176, 64, 255))
    drw.rectangle((103, 50, 109, 64), fill=(214, 54, 44, 255))
    save_asset(add_pixel_outline(img, (44, 18, 12, 255)), "prop_pagoda_eave.png")

    # Autumn Maple Leaf (16x16 RGBA)
    leaf = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    ldrw = ImageDraw.Draw(leaf)
    ldrw.polygon([(8, 1), (10, 6), (14, 5), (11, 9), (13, 12), (8, 10), (3, 12), (5, 9), (2, 5), (6, 6)], fill=(238, 86, 28, 255))
    ldrw.polygon([(8, 3), (9, 7), (12, 7), (8, 9), (4, 7), (7, 7)], fill=(255, 168, 52, 255))
    ldrw.line([(8, 10), (8, 15)], fill=(142, 42, 18, 255), width=1)
    save_asset(add_pixel_outline(leaf, (56, 16, 10, 255)), "prop_autumn_maple_leaf.png")


def build_glacial_and_water_props() -> None:
    """Organic jagged translucent cyan ice spire, hanging icicles, and waterfall foam spray."""
    # 1. Jagged Glacial Iceberg / Spire (96x152)
    w, h = 96, 152
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    drw = ImageDraw.Draw(img)
    spires = [
        (48, 138, 46, 12, 18, (46, 126, 182), (114, 212, 246), (234, 252, 255)),
        (28, 140, 12, 46, 13, (34, 104, 162), (92, 192, 236), (214, 248, 255)),
        (68, 140, 84, 52, 13, (38, 112, 168), (102, 202, 240), (222, 250, 255)),
        (38, 142, 26, 86, 10, (56, 142, 196), (136, 226, 252), (242, 254, 255)),
    ]
    for bx, by, tx, ty, hw, c_dk, c_md, c_hi in spires:
        ang = math.atan2(ty - by, tx - bx)
        pvx, pvy = -math.sin(ang) * hw, math.cos(ang) * hw
        sx, sy = bx + (tx - bx) * 0.78, by + (ty - by) * 0.78
        drw.polygon([(bx, by), (bx + pvx, by + pvy), (sx + pvx * 0.7, sy + pvy * 0.7), (tx, ty)], fill=(c_md[0], c_md[1], c_md[2], 255))
        drw.polygon([(bx, by), (bx - pvx, by - pvy), (sx - pvx * 0.7, sy - pvy * 0.7), (tx, ty)], fill=(c_dk[0], c_dk[1], c_dk[2], 255))
        drw.line([(bx + pvx * 0.2, by + pvy * 0.2), (tx, ty)], fill=(c_hi[0], c_hi[1], c_hi[2], 255), width=2)
    drw.polygon([(12, 146), (24, 126), (48, 130), (74, 126), (86, 146)], fill=(68, 116, 152, 255))
    save_asset(add_pixel_outline(img, (14, 36, 64, 255)), "prop_glacial_iceberg.png")

    # 2. Hanging Ceiling Icicles Curtain (160x56)
    iw, ih = 160, 56
    iimg = Image.new("RGBA", (iw, ih), (0, 0, 0, 0))
    idrw = ImageDraw.Draw(iimg)
    for x0, hw, ln in [(14, 8, 42), (32, 6, 28), (50, 10, 48), (74, 6, 26), (92, 9, 44), (114, 7, 32), (132, 9, 46), (148, 6, 28)]:
        idrw.polygon([(x0 - hw, 2), (x0, 2), (x0, ln)], fill=(154, 232, 255, 255))
        idrw.polygon([(x0, 2), (x0 + hw, 2), (x0, ln)], fill=(68, 156, 208, 255))
        idrw.line([(x0 - hw // 3, 2), (x0, ln - 2)], fill=(238, 254, 255, 255), width=1)
    save_asset(add_pixel_outline(iimg, (18, 48, 82, 255)), "prop_hanging_icicles.png")

    # 3. Billowing Subterranean Waterfall Spray Mist (128x64)
    mw, mh = 128, 64
    mimg = Image.new("RGBA", (mw, mh), (0, 0, 0, 0))
    mdrw = ImageDraw.Draw(mimg)
    for cx, cy, rad, a in [(32, 42, 22, 125), (56, 36, 26, 155), (82, 38, 24, 145), (102, 44, 18, 115), (64, 46, 28, 165)]:
        mdrw.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=(198, 238, 255, a))
    for cx, cy, rad in [(48, 42, 14), (66, 38, 16), (84, 42, 13)]:
        mdrw.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=(242, 252, 255, 190))
    save_asset(mimg, "prop_waterfall_spray.png")


def build_power_plant_and_volcanic_props() -> None:
    """Vintage sparking Kanto turbine generator, golden electric arc, and smoking magma vent."""
    # 1. Vintage Industrial Power Generator & Insulator Coils (96x136)
    w, h = 96, 136
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    drw = ImageDraw.Draw(img)
    # Rusted steel housing cylinder
    drw.rounded_rectangle((16, 48, 80, 128), radius=10, fill=(84, 72, 68, 255))
    drw.rounded_rectangle((20, 52, 46, 124), radius=6, fill=(134, 108, 88, 255))
    # Brass turbine flywheel & bolts
    drw.ellipse((28, 66, 68, 106), fill=(52, 48, 56, 255), outline=(196, 148, 68, 255), width=3)
    drw.ellipse((40, 78, 56, 94), fill=(238, 194, 76, 255))
    # Twin ceramic high-voltage insulator coils on top
    for ix in (30, 64):
        drw.rectangle((ix - 5, 18, ix + 5, 48), fill=(102, 92, 98, 255))
        for ry in (22, 30, 38):
            drw.ellipse((ix - 10, ry - 3, ix + 10, ry + 3), fill=(176, 146, 118, 255))
        drw.ellipse((ix - 5, 10, ix + 5, 20), fill=(255, 224, 92, 255))
    # Creeping ivy patch on rusted metal
    drw.polygon([(18, 106), (34, 112), (28, 128), (16, 126)], fill=(54, 114, 58, 255))
    save_asset(add_pixel_outline(img, (22, 18, 20, 255)), "prop_power_generator.png")

    # 2. High-Voltage Yellow-Blue Electric Arc (96x56)
    aw, ah = 96, 56
    aimg = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
    adrw = ImageDraw.Draw(aimg)
    pts1 = [(4, 30), (20, 14), (36, 34), (52, 10), (68, 32), (82, 16), (92, 26)]
    pts2 = [(10, 40), (28, 24), (48, 44), (66, 22), (86, 38)]
    adrw.line(pts1, fill=(72, 206, 255, 180), width=5)
    adrw.line(pts1, fill=(255, 224, 76, 245), width=3)
    adrw.line(pts1, fill=(255, 255, 236, 255), width=1)
    adrw.line(pts2, fill=(84, 214, 255, 190), width=2)
    save_asset(aimg, "prop_electric_arc_gold.png")

    # 3. Smoking Basalt Magma Vent Spire (88x124)
    vw, vh = 88, 124
    vimg = Image.new("RGBA", (vw, vh), (0, 0, 0, 0))
    vdrw = ImageDraw.Draw(vimg)
    vdrw.polygon([(10, 118), (24, 42), (36, 32), (52, 32), (64, 42), (78, 118)], fill=(48, 24, 22, 255))
    vdrw.polygon([(14, 118), (26, 44), (38, 34), (42, 118)], fill=(86, 42, 34, 255))
    # Glowing molten crater vent & magma rivulets
    vdrw.ellipse((32, 26, 56, 38), fill=(255, 134, 26, 255))
    vdrw.ellipse((36, 28, 52, 36), fill=(255, 236, 134, 255))
    vdrw.line([(40, 36), (34, 66), (42, 92), (36, 114)], fill=(255, 118, 24, 255), width=3)
    vdrw.line([(48, 36), (54, 70), (48, 102)], fill=(255, 168, 48, 255), width=2)
    # Volcanic flame & smoke plume rising above crater
    vdrw.polygon([(34, 30), (44, 6), (54, 30)], fill=(255, 162, 38, 230))
    vdrw.polygon([(38, 30), (44, 14), (50, 30)], fill=(255, 246, 178, 255))
    save_asset(add_pixel_outline(vimg, (18, 8, 8, 255)), "prop_magma_vent.png")


def build_dragonspiral_regi_deoxys_darkrai_rotom_props() -> None:
    """Dragonspiral gothic arch, white-gold flame, Braille tablet, Birth meteorite, dead tree, haunted CRT TV."""
    # 1. Dragonspiral Weathered Gothic Stone Arch Pillar (104x216)
    gw, gh = 104, 216
    gimg = Image.new("RGBA", (gw, gh), (0, 0, 0, 0))
    gdrw = ImageDraw.Draw(gimg)
    # Main weathered gothic pillar + curving pointed arch springer toward center
    gdrw.rectangle((14, 16, 48, 210), fill=(96, 98, 110, 255))
    gdrw.rectangle((16, 16, 30, 210), fill=(142, 144, 156, 255))
    gdrw.rectangle((38, 16, 48, 210), fill=(62, 64, 76, 255))
    # Pointed gothic arch rib sweeping right
    arch_pts = [(42, 16), (98, 10), (96, 30), (74, 42), (56, 66), (48, 98), (42, 98)]
    gdrw.polygon(arch_pts, fill=(108, 110, 122, 255))
    gdrw.line([(48, 96), (56, 66), (74, 42), (96, 28)], fill=(172, 174, 186, 255), width=3)
    # Carved stone drum seams + moss tufts
    for sy in range(36, 204, 24):
        gdrw.line([(14, sy), (48, sy)], fill=(42, 44, 54, 255), width=2)
    gdrw.rectangle((10, 14, 54, 24), fill=(154, 152, 162, 255))
    gdrw.rectangle((10, 198, 54, 210), fill=(134, 134, 146, 255))
    save_asset(add_pixel_outline(gimg, (24, 24, 34, 255)), "prop_dragonspiral_arch.png")

    # 2. Blazing White-Gold Celestial Flame Plume for Reshiram (64x128)
    fw, fh = 64, 128
    fimg = Image.new("RGBA", (fw, fh), (0, 0, 0, 0))
    fdrw = ImageDraw.Draw(fimg)
    fdrw.polygon([(10, 122), (8, 76), (22, 34), (32, 6), (44, 36), (56, 74), (54, 122)], fill=(255, 164, 48, 185))
    fdrw.polygon([(18, 122), (16, 82), (28, 40), (32, 18), (40, 44), (48, 82), (46, 122)], fill=(255, 224, 118, 225))
    fdrw.polygon([(24, 122), (24, 88), (32, 38), (40, 88), (40, 122)], fill=(255, 252, 236, 250))
    save_asset(fimg, "prop_white_flame_plume.png")

    # 3. Ancient Braille-Inscribed Megalithic Tablet (88x128) for Regirock/Regice/Registeel/Regigigas!
    bw, bh = 88, 128
    bimg = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    bdrw = ImageDraw.Draw(bimg)
    bdrw.polygon([(12, 122), (16, 18), (28, 8), (60, 8), (72, 18), (76, 122)], fill=(122, 116, 108, 255))
    bdrw.polygon([(18, 116), (22, 22), (30, 14), (58, 14), (66, 22), (70, 116)], fill=(86, 82, 78, 255))
    # Authentic glowing 6-dot Braille cells in 3 rows x 3 columns!
    braille_patterns = [
        [(0, 0), (1, 0), (0, 1), (1, 2)],
        [(0, 0), (0, 1), (1, 1)],
        [(0, 0), (1, 0), (0, 1), (1, 1), (0, 2)],
        [(1, 0), (0, 1), (1, 1)],
        [(0, 0), (1, 0), (1, 1), (0, 2), (1, 2)],
        [(0, 0), (0, 1), (0, 2), (1, 1)],
    ]
    for ci in range(6):
        col_i = ci % 3
        row_i = ci // 3
        ox = 26 + col_i * 15
        oy = 32 + row_i * 34
        for dx, dy in braille_patterns[ci]:
            px0, py0 = ox + dx * 6, oy + dy * 7
            bdrw.ellipse((px0 - 2, py0 - 2, px0 + 2, py0 + 2), fill=(255, 242, 178, 255))
    save_asset(add_pixel_outline(bimg, (28, 24, 22, 255)), "prop_braille_tablet.png")

    # 4. Pulsing Crimson-and-Obsidian Birth Island Triangular Meteorite Prism (116x132) for Deoxys!
    dw, dh = 116, 132
    dimg = Image.new("RGBA", (dw, dh), (0, 0, 0, 0))
    ddrw = ImageDraw.Draw(dimg)
    # Soft crimson cosmic energy aura behind triangle
    ddrw.polygon([(58, 6), (110, 116), (6, 116)], fill=(255, 48, 92, 85))
    # Main sculpted obsidian triangular prism with lit crimson-veined facets
    ddrw.polygon([(58, 14), (102, 112), (58, 122), (14, 112)], fill=(26, 20, 38, 255))
    ddrw.polygon([(58, 14), (58, 122), (14, 112)], fill=(54, 40, 74, 255))
    # Pulsing crimson DNA core cracks radiating from center
    ddrw.polygon([(58, 56), (72, 86), (58, 96), (44, 86)], fill=(255, 58, 102, 255))
    ddrw.polygon([(58, 64), (66, 84), (58, 90), (50, 84)], fill=(255, 214, 228, 255))
    ddrw.line([(58, 16), (58, 64)], fill=(255, 84, 126, 255), width=2)
    ddrw.line([(50, 84), (18, 110)], fill=(255, 84, 126, 255), width=2)
    ddrw.line([(66, 84), (98, 110)], fill=(255, 84, 126, 255), width=2)
    save_asset(add_pixel_outline(dimg, (12, 8, 20, 255)), "prop_birth_meteorite.png")

    # 5. Twisted Leafless Gnarled Newmoon Tree (112x200) for Darkrai!
    tw, th = 112, 200
    timg = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    tdrw = ImageDraw.Draw(timg)
    c_tr = (20, 18, 34, 255)
    c_hi = (52, 54, 86, 255)
    # Gnarled trunk & spreading roots
    tdrw.polygon([(38, 194), (48, 134), (42, 74), (62, 74), (68, 136), (82, 194), (60, 188)], fill=c_tr)
    tdrw.polygon([(46, 188), (52, 134), (46, 76), (52, 76), (56, 136), (54, 188)], fill=c_hi)
    # Twisted dead skeletal branches reaching inward
    branches = [
        [(50, 82), (24, 52), (8, 26)],
        [(24, 52), (34, 24)],
        [(56, 86), (86, 54), (104, 22)],
        [(86, 54), (76, 18)],
        [(52, 74), (58, 36), (46, 10)],
        [(58, 36), (72, 14)],
    ]
    for br in branches:
        tdrw.line(br, fill=c_tr, width=6)
        tdrw.line([(p[0] - 1, p[1]) for p in br], fill=c_hi, width=2)
    save_asset(add_pixel_outline(timg, (8, 8, 16, 255)), "prop_dead_gnarled_tree.png")

    # 6. Old Chateau Haunted Wooden Stand + Static-Filled Retro CRT Television (104x116) for Rotom!
    rw, rh = 104, 116
    rimg = Image.new("RGBA", (rw, rh), (0, 0, 0, 0))
    rdrw = ImageDraw.Draw(rimg)
    # Antique dark-mahogany wooden TV cabinet stand
    rdrw.rectangle((16, 72, 88, 110), fill=(68, 42, 30, 255))
    rdrw.rectangle((14, 70, 90, 76), fill=(104, 68, 46, 255))
    rdrw.rectangle((22, 80, 48, 102), fill=(52, 32, 24, 255), outline=(124, 86, 56, 255))
    rdrw.rectangle((56, 80, 82, 102), fill=(52, 32, 24, 255), outline=(124, 86, 56, 255))
    # Rabbit-ear V antennas crackling with violet-cyan static!
    rdrw.line([(52, 26), (26, 6)], fill=(154, 162, 182, 255), width=2)
    rdrw.line([(52, 26), (78, 6)], fill=(154, 162, 182, 255), width=2)
    rdrw.ellipse((22, 3, 30, 11), fill=(116, 242, 255, 255))
    rdrw.ellipse((74, 3, 82, 11), fill=(196, 118, 255, 255))
    # Chunky retro woodgrain & charcoal CRT television box
    rdrw.rounded_rectangle((18, 24, 86, 72), radius=5, fill=(72, 54, 48, 255))
    rdrw.rounded_rectangle((22, 28, 70, 66), radius=5, fill=(28, 34, 46, 255))
    # Glowing ghostly cyan-violet static snow CRT screen!
    rng = random.Random(479)
    rpx = rimg.load()
    for sy in range(31, 63):
        scan_band = 1.15 if (sy % 3 == 0) else 0.85
        for sx in range(25, 67):
            v = rng.random()
            if v > 0.72:
                sc = (clamp_u8(168 * scan_band), clamp_u8(244 * scan_band), 255, 255)
            elif v > 0.42:
                sc = (clamp_u8(116 * scan_band), clamp_u8(178 * scan_band), 232, 255)
            else:
                sc = (clamp_u8(74 * scan_band), clamp_u8(62 * scan_band), 148, 255)
            rpx[sx, sy] = sc
    # Glowing cyan Rotom eyes peeking subtly inside CRT static + retro channel dials on right!
    rdrw.ellipse((35, 42, 43, 49), fill=(255, 255, 255, 255))
    rdrw.ellipse((49, 42, 57, 49), fill=(255, 255, 255, 255))
    rdrw.ellipse((74, 34, 82, 42), fill=(182, 174, 162, 255))
    rdrw.ellipse((74, 46, 82, 54), fill=(154, 146, 136, 255))
    for ly in (58, 61, 64):
        rdrw.line([(74, ly), (82, ly)], fill=(38, 30, 28, 255), width=1)
    save_asset(add_pixel_outline(rimg, (18, 12, 22, 255)), "prop_old_chateau_crt_tv.png")


def main() -> int:
    print("=== BUILDING 1-FOR-1 CANONICAL LEGENDARY ASSET PACK (19 BIOMES) ===")
    process_all_new_backdrops()
    build_all_canonical_altars()
    build_spear_broken_column()
    build_cosmic_rifts()
    build_pagoda_eaves_and_maple()
    build_glacial_and_water_props()
    build_power_plant_and_volcanic_props()
    build_dragonspiral_regi_deoxys_darkrai_rotom_props()
    print(f"=== COMPLETE: {len(list(OUT_DIR.glob('*.png')))} total PNG assets in {OUT_DIR} ===")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
