#!/usr/bin/env python3
"""
Builds the Wave 5 Final Completionist Canonical 1-for-1 HD-2D Asset Pack
(Aether Paradise Conservation Lab, Clockwork Antique Workshop, Ancient Foundry /
Mystery Box Sanctum, Forest of Focus, Lake of the Sunne / Moone & Seaside Hollow Tide Pool)
in res://assets/tiles/legendary_domains/.

Produces 6 unique 480x270 lossless nearest-neighbor HD-2D panoramic backdrops +
6 bespoke 256x256 circular floor altar discs + Godot 4 lossless zero-mipmap .import sidecars.
"""

from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance

from build_legendary_hd2d_assets import (
    OUT_DIR,
    save_asset as save_png,
)
from build_canonical_legendary_pack import quantize_backdrop

ARTIFACTS_DIR = Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630")

WAVE5_GENERATED_BACKDROPS = [
    ("bg_aether_conservation_lab.png", "bg_aether_conservation_lab_1797777491370.jpg", (1.00, 1.00, 1.00), 1.00),
    ("bg_clockwork_workshop.png",      "bg_clockwork_workshop_1797777494296.jpg",      (1.00, 1.00, 1.00), 1.00),
    ("bg_ancient_foundry.png",         "bg_ancient_foundry_1797777505511.jpg",         (1.00, 1.00, 1.00), 1.00),
    ("bg_lake_sunne_moone.png",        "bg_lake_sunne_moone_1797777477018.jpg",        (1.00, 1.00, 1.00), 1.00),
]


def _load_existing_bg(name: str) -> Image.Image:
    p = OUT_DIR / name
    if not p.is_file():
        raise FileNotFoundError(f"Required base HD-2D backdrop missing: {p}")
    return Image.open(p).convert("RGBA").resize((480, 270), Image.Resampling.NEAREST)


def _quantize_hd2d(img: Image.Image, colors: int = 96) -> Image.Image:
    rgb = img.convert("RGB")
    q = rgb.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.FLOYDSTEINBERG)
    return q.convert("RGBA")


def _draw_shaded_gear(
    img: Image.Image,
    cx: int,
    cy: int,
    outer_r: int,
    inner_r: int,
    teeth: int,
    base_col: tuple[int, int, int],
    hi_col: tuple[int, int, int],
    lo_col: tuple[int, int, int],
    alpha: int = 210,
    phase: float = 0.0,
) -> None:
    overlay = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    # Draw gear teeth
    for k in range(teeth):
        a0 = phase + k * (math.tau / teeth)
        a1 = a0 + (math.tau / teeth) * 0.45
        r_in = outer_r - 5
        r_out = outer_r + 5
        pts = [
            (cx + math.cos(a0) * r_in, cy + math.sin(a0) * r_in),
            (cx + math.cos(a0 + 0.03) * r_out, cy + math.sin(a0 + 0.03) * r_out),
            (cx + math.cos(a1 - 0.03) * r_out, cy + math.sin(a1 - 0.03) * r_out),
            (cx + math.cos(a1) * r_in, cy + math.sin(a1) * r_in),
        ]
        d.polygon(pts, fill=(*base_col, alpha), outline=(*lo_col, alpha))
    # Outer ring & inner hub
    d.ellipse([cx - outer_r, cy - outer_r, cx + outer_r, cy + outer_r], fill=(*base_col, alpha), outline=(*lo_col, alpha))
    d.ellipse([cx - outer_r + 3, cy - outer_r + 3, cx + outer_r - 3, cy + outer_r - 3], outline=(*hi_col, alpha), width=2)
    # Cutout spokes (4 curved sectors)
    d.ellipse([cx - inner_r, cy - inner_r, cx + inner_r, cy + inner_r], fill=(0, 0, 0, 0))
    # 4 sturdy spokes back across hub
    for k in range(4):
        ang = phase + k * (math.pi / 2.0)
        x2 = cx + math.cos(ang) * (inner_r + 3)
        y2 = cy + math.sin(ang) * (inner_r + 3)
        d.line([(cx, cy), (x2, y2)], fill=(*base_col, alpha), width=5)
        d.line([(cx, cy), (x2, y2)], fill=(*hi_col, alpha), width=2)
    hub_r = max(6, inner_r // 3)
    d.ellipse([cx - hub_r, cy - hub_r, cx + hub_r, cy + hub_r], fill=(*hi_col, alpha), outline=(*lo_col, alpha))
    d.ellipse([cx - hub_r // 2, cy - hub_r // 2, cx + hub_r // 2, cy + hub_r // 2], fill=(*lo_col, alpha))
    img.alpha_composite(overlay)


def build_wave5_backdrops() -> None:
    # 1-4. Quantize the 4 custom AI-generated HD-2D panoramic backdrops to crisp 480x270 nearest-neighbor PNGs
    for dst_name, src_fname, tint, bright in WAVE5_GENERATED_BACKDROPS:
        p = ARTIFACTS_DIR / src_fname
        if not p.is_file():
            raise FileNotFoundError(f"Missing generated Wave 5 backdrop: {p}")
        save_png(quantize_backdrop(Image.open(p), tint, bright), dst_name)
        print(f"[OK] Backdrop (generated): {dst_name}")

    # 5. Forest of Focus — Isle of Armor (Zarude)
    # Dense, sun-dappled emerald woodland sanctuary with hanging jungle vines, golden-green canopy beams & shimmering stream!
    base_ff = _load_existing_bg("bg_rumination_field.png")
    w, h = base_ff.size
    ffpx = base_ff.load()
    for y in range(h):
        for x in range(w):
            r, g, b, _ = ffpx[x, y]
            nr = min(255, int(r * 0.96))
            ng = min(255, int(min(255, g * 1.08 + 4)))
            nb = min(255, int(b * 0.94 + 4))
            ffpx[x, y] = (nr, ng, nb, 255)
    ov4 = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d4 = ImageDraw.Draw(ov4)
    d4.polygon([(110, 0), (188, 0), (288, 270), (182, 270)], fill=(214, 255, 168, 32))
    d4.polygon([(264, 0), (326, 0), (412, 270), (318, 270)], fill=(198, 255, 152, 26))
    for x0, x1, sag in [(0, 128, 38), (352, 480, 42), (24, 168, 22), (312, 456, 26)]:
        pts = []
        for s in range(13):
            t = s / 12.0
            vx = x0 + (x1 - x0) * t
            vy = math.sin(t * math.pi) * sag
            pts.append((vx, vy))
        d4.line(pts, fill=(28, 72, 34, 215), width=4)
        d4.line([(pt[0], pt[1] - 1) for pt in pts], fill=(74, 154, 68, 200), width=2)
    base_ff.alpha_composite(ov4)
    save_png(_quantize_hd2d(base_ff, 96), "bg_forest_of_focus.png")
    print("[OK] Backdrop: bg_forest_of_focus.png")

    # 6. Seaside Hollow Tide Pool (Phione)
    sea = _load_existing_bg("bg_seaside_hollow.png")
    spx = sea.load()
    for y in range(h):
        for x in range(w):
            r, g, b, _ = spx[x, y]
            spx[x, y] = (min(255, int(r * 0.94)), min(255, int(g * 1.10 + 8)), min(255, int(b * 1.14 + 12)), 255)
    save_png(_quantize_hd2d(sea, 96), "bg_seaside_hollow_phione.png")
    print("[OK] Backdrop: bg_seaside_hollow_phione.png")


def build_wave5_altar(
    name: str,
    base_col: tuple[int, int, int],
    stone_hi: tuple[int, int, int],
    stone_lo: tuple[int, int, int],
    rim_col: tuple[int, int, int],
    rune_col: tuple[int, int, int],
    motif: str,
    seed: int,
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
                px[x, y] = (14, 14, 20, 255)
                continue
            if 111.0 <= r < 120.2:
                t = (r - 111.0) / 9.2
                seg = int((ang + math.pi) / (math.pi / 12.0)) % 2
                shade = 1.08 if seg == 0 else 0.90
                col = tuple(min(255, max(0, int(c * shade * (1.0 - t * 0.14)))) for c in rim_col)
                px[x, y] = (*col, 255)
                continue

            ring_idx = int(r // 22)
            radial_step = math.pi / (6.0 if ring_idx < 2 else (10.0 if ring_idx < 4 else 14.0))
            joint_ang = abs(((ang + math.pi + ring_idx * 0.37) % radial_step) - radial_step * 0.5)
            is_seam = (abs(r - ring_idx * 22) < 1.35) or (joint_ang * r < 1.15 and r > 18)

            noise = rng.uniform(-0.06, 0.06)
            if is_seam:
                col = stone_lo
            else:
                mix = 0.5 + 0.35 * math.sin(ring_idx * 1.4 + int(ang / radial_step) * 0.9) + noise
                col = tuple(
                    min(255, max(0, int(base_col[i] * (0.72 + 0.28 * mix) + stone_hi[i] * (0.28 * max(0.0, mix)))))
                    for i in range(3)
                )

            if motif == "aether_lab":
                if abs(r - 96.0) < 3.4 or abs(r - 58.0) < 2.6:
                    col = rune_col
                elif abs(r - 82.0) < 2.2:
                    col = (232, 192, 88)
            elif motif == "clockwork":
                if abs(r - 92.0) < 3.4 or abs(r - 56.0) < 2.8:
                    col = rune_col
                if 56.0 < r < 92.0 and int((ang + math.pi) / (math.pi / 16.0)) % 2 == 0 and abs(r - 74.0) < 5.0:
                    col = (224, 178, 86)
            elif motif == "foundry_gear":
                if abs(r - 94.0) < 3.4 or abs(r - 54.0) < 2.8:
                    col = rune_col
                if 20.0 < r < 104.0 and abs(math.sin(ang * 6.0)) < 0.075:
                    col = (255, 204, 82)
            elif motif == "forest_focus":
                if abs(r - 92.0) < 2.8 or abs(r - 54.0) < 2.2:
                    if math.sin(ang * 10.0) > -0.25:
                        col = rune_col
                if r > 58.0 and math.sin(ang * 7.0 + r * 0.13) > 0.48:
                    col = (56, 148, 72)
            elif motif == "sunne_moone":
                if abs(r - 94.0) < 3.0 or abs(r - 54.0) < 2.6:
                    col = rune_col
                # Crescent moon + solar ray inlay in center
                d_m = math.hypot(dx + 4.0, dy)
                d_c = math.hypot(dx - 8.0, dy)
                if d_m < 24.0 and d_c > 19.0:
                    col = (255, 224, 118)
            elif motif == "tidepool":
                if abs(r - 92.0) < 2.8 or abs(r - 54.0) < 2.4:
                    col = rune_col
                if 16.0 < r < 104.0 and abs(math.sin(ang * 8.0 + r * 0.12)) < 0.07:
                    col = (144, 250, 255)

            px[x, y] = (*col, 255)

    d = ImageDraw.Draw(img)
    if motif == "aether_lab":
        pts = [(cx + math.cos(k * math.pi / 3.0) * 42, cy + math.sin(k * math.pi / 3.0) * 42) for k in range(6)]
        pts.append(pts[0])
        d.line(pts, fill=(92, 238, 255, 255), width=3)
    elif motif == "clockwork":
        # Glowing pink-gold Soul-Heart core in the center
        d.ellipse([cx - 22, cy - 22, cx + 22, cy + 22], fill=(238, 128, 178, 255), outline=(248, 206, 98, 255), width=3)
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=(255, 228, 242, 255))
    elif motif == "foundry_gear":
        # Hexagonal Meltan nut emblem right in the center!
        pts = [(cx + math.cos(k * math.pi / 3.0) * 32, cy + math.sin(k * math.pi / 3.0) * 32) for k in range(6)]
        d.polygon(pts, fill=(232, 186, 68, 255), outline=(56, 38, 14, 255))
        d.ellipse([cx - 13, cy - 13, cx + 13, cy + 13], fill=(44, 48, 56, 255), outline=(255, 224, 118, 255))

    save_png(img, name)


def main() -> None:
    print("=== BUILDING WAVE 5 FINAL COMPLETIONIST HD-2D PACK ===")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_wave5_backdrops()

    altars = [
        ("altar_aether_lab.png",         (208, 218, 232), (242, 248, 255), (126, 138, 158), (232, 194, 92),  (92, 236, 255),  "aether_lab",   501),
        ("altar_clockwork_workshop.png", (112, 76, 52),   (164, 118, 78),  (48, 30, 20),    (226, 178, 82),  (255, 178, 212), "clockwork",    502),
        ("altar_ancient_foundry.png",    (76, 78, 86),    (118, 124, 134), (32, 34, 40),    (194, 152, 68),  (255, 206, 86),  "foundry_gear", 503),
        ("altar_forest_of_focus.png",    (78, 112, 76),   (118, 158, 108), (34, 54, 34),    (112, 152, 92),  (138, 246, 142), "forest_focus", 504),
        ("altar_lake_sunne_moone.png",   (66, 76, 128),   (116, 130, 192), (28, 34, 68),    (222, 186, 102), (182, 222, 255), "sunne_moone",  505),
        ("altar_seaside_tidepool.png",   (46, 86, 112),   (86, 142, 176),  (18, 38, 56),    (92, 184, 212),  (144, 250, 255), "tidepool",     506),
    ]
    for a_args in altars:
        build_wave5_altar(*a_args)
        print(f"[OK] Circular Altar: {a_args[0]} (256x256)")

    total = len(list(OUT_DIR.glob("*.png")))
    print(f"=== COMPLETE: {total} total PNG assets in {OUT_DIR} ===")


if __name__ == "__main__":
    main()
