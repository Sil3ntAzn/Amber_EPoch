#!/usr/bin/env python3
"""
Builds the Wave 2 Canonical 1-for-1 HD-2D Legendary, Mythical & Relic Asset Pack
(16 iconic Gen 2-5 environments) in res://assets/tiles/legendary_domains/.

Converts all 13 Nano Banana panoramic backdrops (+ 3 Lake Trio elemental variants)
to crisp 480x270 nearest-neighbor lossless PNGs, and builds 15 bespoke circular floor
altar discs + 12 canonical 1-for-1 landmark props with Godot 4 lossless .import sidecars.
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

WAVE2_BACKDROPS = {
    "bg_burned_tower_basement.png": "bg_burned_tower_basement_1797770803714.jpg",
    "bg_ilex_forest_shrine.png":    "bg_ilex_forest_shrine_1797770802198.jpg",
    "bg_southern_island.png":       "bg_southern_island_jpg_1797770801260.jpg",
    "bg_stark_mountain.png":        "bg_stark_mountain_1797770870714.jpg",
    "bg_lake_grotto.png":           "bg_lake_grotto_1797770869907.jpg",
    "bg_fullmoon_island.png":       "bg_fullmoon_island_1797770869368.jpg",
    "bg_flower_paradise.png":       "bg_flower_paradise_1797770926771.jpg",
    "bg_mistralton_cave.png":       "bg_mistralton_cave_1797770924571.jpg",
    "bg_trial_chamber.png":         "bg_trial_chamber_1797770928098.jpg",
    "bg_rumination_field.png":      "bg_rumination_field_1797770983888.jpg",
    "bg_abundant_shrine.png":       "bg_abundant_shrine_1797770987914.jpg",
    "bg_liberty_garden.png":        "bg_liberty_garden_1797770991806.jpg",
    "bg_relic_castle.png":          "bg_relic_castle_1797771041530.jpg",
}


def tint_backdrop(src_png: Path, dst_name: str, rgb_mult: tuple[float, float, float], sat: float = 1.08, bright: float = 1.0) -> None:
    img = Image.open(src_png).convert("RGBA")
    r, g, b, a = img.split()
    r = r.point(lambda v: min(255, int(v * rgb_mult[0])))
    g = g.point(lambda v: min(255, int(v * rgb_mult[1])))
    b = b.point(lambda v: min(255, int(v * rgb_mult[2])))
    out = Image.merge("RGBA", (r, g, b, a))
    out = ImageEnhance.Color(out).enhance(sat)
    out = ImageEnhance.Brightness(out).enhance(bright)
    save_png(out, dst_name)


def build_circular_altar(
    name: str,
    base_col: tuple[int, int, int],
    stone_hi: tuple[int, int, int],
    stone_lo: tuple[int, int, int],
    rim_col: tuple[int, int, int],
    rune_col: tuple[int, int, int],
    accent_mode: str = "runes",
    seed: int = 100,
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
                shade = 1.08 if seg == 0 else 0.90
                col = tuple(min(255, max(0, int(c * shade * (1.0 - t * 0.16)))) for c in rim_col)
                px[x, y] = (*col, 255)
                continue

            # Concentric stone ring pattern + radial stone joints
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

            # Glowing concentric rune / floral / ember / water rings
            if abs(r - 92.0) < 3.0 or abs(r - 56.0) < 2.6 or abs(r - 24.0) < 2.2:
                dash = math.sin(ang * 16.0) if r > 40 else math.cos(ang * 8.0)
                if dash > -0.35 or accent_mode in ("water", "lunar", "brick"):
                    col = rune_col
            elif r < 16.0 and (abs(dx) < 2.2 or abs(dy) < 2.2 or abs(abs(dx) - abs(dy)) < 1.8):
                col = rune_col

            # Biome-specific surface detailing
            if accent_mode == "flowers" and 94.0 < r < 110.0:
                if math.sin(ang * 20.0) > 0.45 and abs(r - 102.0) < 5.5:
                    col = (255, 134, 194) if (int(ang * 10) % 2 == 0) else (255, 186, 224)
            elif accent_mode == "moss" and r > 62.0:
                if math.sin(ang * 7.0 + r * 0.14) > 0.62:
                    col = (64, 134, 72)
            elif accent_mode == "embers" and 32.0 < r < 105.0:
                if abs(math.sin(ang * 5.0 + r * 0.08)) < 0.055:
                    col = (255, 128, 42)
            elif accent_mode == "leaves" and 66.0 < r < 108.0:
                if math.sin(ang * 11.0 + r * 0.18) > 0.78:
                    col = (232, 168, 56)
            elif accent_mode == "brick":
                # Concentric warm brick bond
                brick_ring = int(r // 12)
                b_step = math.pi / max(4.0, brick_ring * 2.5)
                b_joint = abs(((ang + math.pi + (brick_ring % 2) * b_step * 0.5) % b_step))
                if abs(r - brick_ring * 12) < 1.2 or b_joint * r < 1.2:
                    col = stone_lo
                if abs(r - 92.0) < 2.4 or abs(r - 52.0) < 2.2:
                    col = rune_col
                # Golden 'V' emblem inside the center circle (right-side-up facing camera!)
                if r < 28.0:
                    vx = abs(dx)
                    vy = 12.0 - dy
                    if 0 <= vy <= 24 and abs(vx - vy * 0.55) < 3.4:
                        col = (255, 224, 108)

            px[x, y] = (*col, 255)

    save_png(img, name)


def build_wave2_props() -> None:
    # 1. Charred Burned Tower Timber Pillar with glowing ember cracks
    img = Image.new("RGBA", (64, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Jagged charred silhouette
    poly = [(14, 158), (12, 50), (16, 18), (22, 6), (29, 24), (36, 10), (44, 28), (50, 16), (52, 52), (50, 158)]
    d.polygon(poly, fill=(32, 26, 28, 255), outline=(10, 8, 12, 255))
    d.rectangle([18, 26, 30, 156], fill=(48, 38, 36, 255))
    d.rectangle([38, 32, 47, 156], fill=(22, 18, 20, 255))
    # Glowing orange ember cracks along charred grain
    for ey in range(36, 148, 14):
        d.line([(24, ey), (28, ey + 5), (25, ey + 10)], fill=(255, 118, 32, 255), width=2)
        d.point((27, ey + 5), fill=(255, 228, 128, 255))
    # Ash dust at base
    d.ellipse([8, 148, 56, 159], fill=(96, 98, 108, 210))
    save_png(img, "prop_burned_timber_pillar.png")

    # 2. Iconic Moss-Covered Wooden Ilex Forest Spirit Shrine (GS Ball Shrine!)
    img = Image.new("RGBA", (96, 112), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Stone plinth base
    d.rectangle([16, 96, 80, 108], fill=(106, 112, 102, 255), outline=(20, 24, 20, 255))
    d.rectangle([20, 92, 76, 98], fill=(134, 142, 128, 255), outline=(20, 24, 20, 255))
    # Wooden support post + small sacred spirit house
    d.rectangle([40, 62, 56, 94], fill=(116, 76, 46, 255), outline=(26, 18, 14, 255))
    d.rectangle([24, 30, 72, 66], fill=(148, 98, 56, 255), outline=(26, 18, 14, 255))
    d.rectangle([34, 38, 62, 64], fill=(78, 52, 34, 255), outline=(26, 18, 14, 255))
    # Glowing emerald-gold spirit offering recess
    d.rectangle([42, 46, 54, 58], fill=(24, 48, 32, 255), outline=(228, 198, 96, 255))
    d.ellipse([45, 49, 51, 55], fill=(154, 255, 142, 255))
    # Sweeping shingled gabled temple roof
    roof = [(6, 36), (48, 8), (90, 36), (82, 40), (48, 18), (14, 40)]
    d.polygon(roof, fill=(102, 74, 48, 255), outline=(22, 18, 14, 255))
    d.polygon([(12, 34), (48, 12), (84, 34)], fill=(124, 92, 58, 255), outline=(22, 18, 14, 255))
    # Lush bright emerald moss patches draped over roof and base
    for mx, my, mw, mh in [(18, 22, 18, 10), (54, 16, 22, 11), (66, 28, 14, 9), (20, 88, 20, 10), (58, 90, 18, 9)]:
        d.ellipse([mx, my, mx + mw, my + mh], fill=(76, 168, 72, 255), outline=(24, 54, 28, 255))
        d.ellipse([mx + 3, my + 2, mx + mw - 4, my + mh - 4], fill=(122, 212, 92, 255))
    save_png(img, "prop_ilex_wood_shrine.png")

    # 3. Southern Island Curved Ancient Inscribed Stone Tablet
    img = Image.new("RGBA", (80, 104), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Mossy plinth
    d.ellipse([10, 88, 70, 102], fill=(122, 134, 118, 255), outline=(24, 28, 28, 255))
    # Smooth arched granite tablet
    d.rounded_rectangle([18, 12, 62, 92], radius=20, fill=(178, 186, 182, 255), outline=(28, 34, 36, 255))
    d.rounded_rectangle([24, 18, 56, 86], radius=14, fill=(152, 162, 160, 255), outline=(92, 104, 106, 255))
    # Carved mystic Hoenn Eon soul-dew glyph lines
    d.ellipse([34, 26, 46, 42], fill=(224, 244, 252, 255), outline=(74, 96, 112, 255))
    for gy in (48, 56, 64, 72):
        d.line([(29, gy), (51, gy)], fill=(86, 98, 104, 255), width=2)
        d.point((33, gy), fill=(255, 232, 152, 255))
        d.point((46, gy), fill=(138, 234, 255, 255))
    # Hibiscus blossoms & moss at base
    d.ellipse([14, 78, 30, 92], fill=(64, 156, 72, 255), outline=(22, 48, 26, 255))
    d.ellipse([52, 80, 66, 94], fill=(246, 94, 128, 255), outline=(72, 18, 32, 255))
    d.ellipse([56, 84, 62, 90], fill=(255, 224, 116, 255))
    save_png(img, "prop_southern_tablet.png")

    # 4. Southern Island Tropical Palm Frond + Hibiscus Cluster
    img = Image.new("RGBA", (96, 128), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Curved trunk segment on left edge
    d.polygon([(4, 126), (18, 48), (30, 50), (22, 126)], fill=(128, 86, 54, 255), outline=(34, 22, 16, 255))
    # Sweeping arching palm fronds
    for angle_deg, length in [(-35, 68), (-12, 74), (14, 64), (38, 52)]:
        rad = math.radians(angle_deg)
        for step in range(4, length, 3):
            fx = int(22 + math.cos(rad) * step)
            fy = int(50 + math.sin(rad) * step + (step * step) * 0.004)
            w = max(2, int(10 * (1.0 - step / (length + 8))))
            d.ellipse([fx - w, fy - 3, fx + w, fy + 5], fill=(58, 154, 62, 255), outline=(20, 56, 24, 255))
            d.ellipse([fx - w // 2, fy - 2, fx + w // 2, fy + 2], fill=(116, 206, 84, 255))
    # Vibrant tropical hibiscus flowers at bottom
    for hx, hy, hc in [(26, 108, (246, 82, 118)), (48, 116, (255, 134, 174))]:
        d.ellipse([hx - 10, hy - 10, hx + 10, hy + 10], fill=(*hc, 255), outline=(68, 18, 34, 255))
        d.ellipse([hx - 3, hy - 3, hx + 3, hy + 3], fill=(255, 228, 102, 255))
    save_png(img, "prop_southern_palm_frond.png")

    # 5. Serene Lake Cavern Psychic Light Orb (tinted per guardian in Godot!)
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    px = img.load()
    for y in range(48):
        for x in range(48):
            r = math.hypot(x - 23.5, y - 23.5) / 22.0
            if r < 1.0:
                a = int(max(0.0, (1.0 - r) ** 1.8) * 255)
                core = 255 if r < 0.36 else 220
                px[x, y] = (core, core, 255, a)
    save_png(img, "prop_lake_psychic_orb.png")

    # 6. Fullmoon Island Glowing Silver-Pink Lunar Feather
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    feather = [(6, 36), (14, 18), (28, 8), (42, 8), (36, 20), (24, 32), (10, 40)]
    d.polygon(feather, fill=(255, 214, 236, 255), outline=(92, 72, 134, 255))
    d.line([(8, 38), (38, 11)], fill=(255, 252, 255, 255), width=2)
    d.ellipse([26, 12, 34, 20], fill=(168, 224, 255, 255))
    save_png(img, "prop_lunar_feather.png")

    # 7. Flower Paradise Blooming Pink Gracidea Flower Cluster
    img = Image.new("RGBA", (80, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Lush emerald leaf bed
    for lx, ly, rx, ry in [(24, 48, 20, 12), (56, 48, 20, 12), (40, 42, 24, 14)]:
        d.ellipse([lx - rx, ly - ry, lx + rx, ly + ry], fill=(64, 168, 72, 255), outline=(22, 62, 28, 255))
        d.ellipse([lx - rx + 4, ly - ry + 3, lx + rx - 4, ly + ry - 5], fill=(108, 208, 92, 255))
    # Five blooming pink/magenta Gracidea stars!
    for fx, fy, sc, col in [
        (22, 34, 10, (255, 118, 178)),
        (40, 24, 12, (255, 142, 198)),
        (58, 34, 10, (242, 92, 158)),
        (30, 44, 9, (255, 166, 212)),
        (50, 44, 9, (255, 126, 184)),
    ]:
        for k in range(5):
            a = k * (math.tau / 5.0) - math.pi / 2.0
            px1 = int(fx + math.cos(a) * sc)
            py1 = int(fy + math.sin(a) * sc)
            d.ellipse([px1 - 5, py1 - 5, px1 + 5, py1 + 5], fill=(*col, 255), outline=(96, 24, 58, 255))
        d.ellipse([fx - 4, fy - 4, fx + 4, fy + 4], fill=(255, 238, 128, 255))
    save_png(img, "prop_gracidea_cluster.png")

    # 8. Wind-Swept Pink Gracidea Petal
    img = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(4, 14), (10, 5), (20, 8), (16, 18), (8, 19)], fill=(255, 154, 204, 255), outline=(128, 38, 78, 255))
    d.polygon([(9, 10), (15, 10), (13, 15)], fill=(255, 214, 236, 255))
    save_png(img, "prop_gracidea_petal.png")

    # 9. Mistralton Cave Sapphire-Veined Limestone Cavern Spire
    img = Image.new("RGBA", (72, 152), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    poly = [(8, 150), (12, 62), (24, 18), (38, 6), (52, 26), (62, 72), (64, 150)]
    d.polygon(poly, fill=(44, 54, 68, 255), outline=(12, 16, 24, 255))
    d.polygon([(16, 148), (20, 68), (34, 18), (38, 148)], fill=(64, 78, 96, 255))
    # Glowing sapphire-cyan mineral crystal veins!
    d.line([(28, 24), (36, 52), (26, 86), (40, 122), (34, 146)], fill=(64, 212, 255, 255), width=3)
    d.line([(29, 24), (36, 52), (27, 86), (40, 122)], fill=(208, 250, 255, 255), width=1)
    # Small jutting sapphire crystal clusters on the side
    d.polygon([(46, 88), (58, 66), (66, 94)], fill=(78, 224, 255, 255), outline=(18, 48, 84, 255))
    d.polygon([(10, 114), (20, 92), (28, 118)], fill=(78, 224, 255, 255), outline=(18, 48, 84, 255))
    save_png(img, "prop_mistralton_vein_pillar.png")

    # 10. Abundant Shrine Moss-Draped Ancient Stone Monument
    img = Image.new("RGBA", (96, 120), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Stepped mossy pedestal
    d.rectangle([12, 102, 84, 116], fill=(122, 126, 116, 255), outline=(24, 28, 24, 255))
    d.rectangle([20, 92, 76, 104], fill=(144, 148, 138, 255), outline=(24, 28, 24, 255))
    # Central ancient stone shrine chamber
    d.rectangle([26, 44, 70, 94], fill=(158, 162, 152, 255), outline=(26, 30, 26, 255))
    d.rectangle([36, 56, 60, 92], fill=(64, 68, 64, 255), outline=(26, 30, 26, 255))
    # Glowing golden harvest seal inside shrine
    d.ellipse([42, 64, 54, 76], fill=(255, 222, 108, 255), outline=(136, 94, 28, 255))
    # Heavy curved stone torii/pagoda capstone roof
    d.polygon([(6, 48), (18, 26), (78, 26), (90, 48)], fill=(138, 142, 132, 255), outline=(24, 28, 24, 255))
    d.polygon([(14, 28), (48, 10), (82, 28)], fill=(162, 166, 156, 255), outline=(24, 28, 24, 255))
    # Thick lush moss + golden autumn leaves draped over stone
    for mx, my, mw, mh in [(14, 26, 24, 11), (56, 20, 26, 12), (22, 88, 20, 10), (58, 90, 20, 9)]:
        d.ellipse([mx, my, mx + mw, my + mh], fill=(78, 152, 68, 255), outline=(28, 52, 24, 255))
    for lx, ly in [(24, 30), (66, 26), (44, 18), (72, 94)]:
        d.ellipse([lx, ly, lx + 7, ly + 5], fill=(246, 182, 54, 255))
    save_png(img, "prop_abundant_stone_shrine.png")

    # 11. Liberty Garden Glowing Golden V-Shaped Flame Spark (Victini!)
    img = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Outer fiery orange V glow
    d.line([(8, 10), (24, 40), (40, 10)], fill=(255, 118, 28, 220), width=10, joint="curve")
    # Inner golden flame V
    d.line([(10, 12), (24, 38), (38, 12)], fill=(255, 212, 68, 255), width=6, joint="curve")
    # White-hot V core
    d.line([(12, 13), (24, 35), (36, 13)], fill=(255, 252, 216, 255), width=2, joint="curve")
    save_png(img, "prop_victini_v_spark.png")

    # 12. Relic Castle Carved Hieroglyphic Sandstone Pillar (Volcarona!)
    img = Image.new("RGBA", (72, 160), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Stepped sandstone capital & base
    d.rectangle([8, 142, 64, 158], fill=(176, 132, 82, 255), outline=(42, 28, 18, 255))
    d.rectangle([14, 18, 58, 144], fill=(196, 150, 94, 255), outline=(42, 28, 18, 255))
    d.rectangle([18, 22, 34, 140], fill=(222, 178, 116, 255))
    d.rectangle([44, 22, 54, 140], fill=(154, 112, 68, 255))
    d.rectangle([8, 6, 64, 22], fill=(182, 138, 86, 255), outline=(42, 28, 18, 255))
    # Glowing solar Volcarona hieroglyph bands
    for hy in range(34, 132, 20):
        d.rectangle([22, hy, 50, hy + 10], fill=(116, 78, 44, 255))
        d.ellipse([32, hy + 1, 40, hy + 9], fill=(255, 174, 58, 255))
        d.line([(24, hy + 5), (30, hy + 5)], fill=(255, 212, 112, 255), width=2)
        d.line([(42, hy + 5), (48, hy + 5)], fill=(255, 212, 112, 255), width=2)
    save_png(img, "prop_relic_hieroglyph_pillar.png")


def main() -> None:
    print("=== BUILDING WAVE 2 CANONICAL 1-FOR-1 HD-2D LEGENDARY PACK (16 BIOMES) ===")
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Process all 13 panoramic HD-2D backdrops (480x270 nearest-neighbor lossless PNGs)
    for dst_name, src_name in WAVE2_BACKDROPS.items():
        src_p = ARTIFACTS_DIR / src_name
        if not src_p.is_file():
            raise FileNotFoundError(f"Missing generated backdrop: {src_p}")
        save_png(quantize_backdrop(Image.open(src_p)), dst_name)
        print(f"[OK] Backdrop: {dst_name}")

    # 2. Generate 3 elemental Sinnoh Lake Cavern Grotto tints (Acuity gold, Verity rose, Valor azure)
    lake_raw = Image.open(ARTIFACTS_DIR / WAVE2_BACKDROPS["bg_lake_grotto.png"])
    save_png(quantize_backdrop(lake_raw, (1.08, 1.04, 0.90), 1.03), "bg_lake_acuity.png")
    save_png(quantize_backdrop(lake_raw, (1.12, 0.92, 1.08), 1.03), "bg_lake_verity.png")
    save_png(quantize_backdrop(lake_raw, (0.90, 1.02, 1.15), 1.03), "bg_lake_valor.png")
    print("[OK] Variants: bg_lake_acuity.png, bg_lake_verity.png, bg_lake_valor.png")

    # 3. Build 15 bespoke circular canonical floor altar discs
    altars = [
        ("altar_burned_tower.png",    (58, 56, 62),   (92, 90, 98),   (28, 26, 30),   (112, 108, 116), (138, 214, 255), "embers",  201),
        ("altar_ilex_forest.png",     (72, 102, 70),  (112, 154, 96), (34, 52, 34),   (96, 138, 82),   (164, 248, 124), "moss",    202),
        ("altar_southern_island.png", (176, 168, 140),(222, 214, 184),(104, 96, 78),  (204, 192, 152), (144, 232, 255), "moss",    203),
        ("altar_stark_mountain.png",  (56, 44, 44),   (88, 68, 64),   (24, 18, 18),   (114, 72, 54),   (255, 134, 44),  "embers",  204),
        ("altar_lake_acuity.png",     (88, 112, 138), (136, 168, 198),(40, 54, 74),   (144, 174, 202), (255, 228, 118), "water",   205),
        ("altar_lake_verity.png",     (96, 98, 136),  (148, 148, 192),(46, 44, 72),   (156, 144, 194), (255, 156, 202), "water",   206),
        ("altar_lake_valor.png",      (74, 106, 146), (122, 162, 208),(34, 50, 78),   (126, 168, 214), (112, 226, 255), "water",   207),
        ("altar_fullmoon_island.png", (62, 86, 128),  (108, 142, 196),(28, 42, 72),   (156, 188, 232), (242, 232, 255), "lunar",   208),
        ("altar_flower_paradise.png", (76, 154, 76),  (124, 202, 104),(40, 88, 44),   (108, 184, 92),  (255, 164, 214), "flowers", 209),
        ("altar_mistralton_cave.png", (52, 62, 78),   (84, 98, 120),  (24, 30, 40),   (86, 112, 142),  (92, 224, 255),  "runes",   210),
        ("altar_trial_chamber.png",   (152, 112, 74), (198, 154, 108),(84, 58, 36),   (178, 134, 88),  (255, 216, 136), "runes",   211),
        ("altar_rumination_field.png",(72, 124, 68),  (118, 178, 98), (36, 66, 36),   (104, 146, 88),  (166, 248, 144), "moss",    212),
        ("altar_abundant_shrine.png", (118, 122, 92), (164, 168, 128),(58, 62, 46),   (152, 146, 104), (255, 214, 102), "leaves",  213),
        ("altar_liberty_garden.png",  (154, 86, 62),  (196, 118, 86), (78, 42, 32),   (186, 148, 102), (255, 210, 96),  "brick",   214),
        ("altar_relic_castle.png",    (168, 126, 78), (214, 172, 112),(92, 64, 38),   (198, 152, 94),  (255, 166, 64),  "embers",  215),
    ]
    for a_args in altars:
        build_circular_altar(*a_args)
        print(f"[OK] Circular Altar: {a_args[0]} (256x256)")

    # 4. Build 12 bespoke Wave 2 canonical landmark props
    build_wave2_props()
    print("[OK] Built 12 bespoke Wave 2 canonical landmark props")
    total = len(list(OUT_DIR.glob("*.png")))
    print(f"=== COMPLETE: {total} total PNG assets in {OUT_DIR} ===")


if __name__ == "__main__":
    main()
