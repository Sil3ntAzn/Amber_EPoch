#!/usr/bin/env python3
"""
Generates authentic Nintendo DS Pokemon Black 2 & White 2 style crisp pixel-art
PNG textures (32x32 tiles & 64x64 props/characters, nearest-neighbor, dark #181820 outlines,
rich Unova-style multi-tone dithering) into assets/tiles/ and assets/world/.
"""

import math
from pathlib import Path
from PIL import Image, ImageDraw

OUT_TILES = Path("/home/antigravity/amber_epoch_godot/assets/tiles")
OUT_WORLD = Path("/home/antigravity/amber_epoch_godot/assets/world")
OUT_TILES.mkdir(parents=True, exist_ok=True)
OUT_WORLD.mkdir(parents=True, exist_ok=True)


def h2(x: int, y: int) -> float:
    n = (x * 374761393 + y * 668265263) ^ 1274126177
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFFFF) / 4294967295.0


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def make_tile(name: str, fn, size: int = 32) -> None:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    for y in range(size):
        for x in range(size):
            px[x, y] = fn(x, y)
    img.save(OUT_TILES / f"{name}.png")


# 1. Lush BW2 Jungle Grass (rich layered Unova greens + sunlit blades + tiny amber/coral wildflowers)
def grass_bw2(x, y):
    r = h2(x, y)
    # Subtle Gen 5 diagonal tufted grass pattern
    tuft = ((x + y * 2) % 9 == 0) and (y % 4 in (1, 2))
    if (x, y) in ((6, 7), (22, 19)):
        return hex_rgba("#fef08a")
    if (x, y) in ((7, 7), (23, 19)):
        return hex_rgba("#f97316")
    if tuft:
        return hex_rgba("#76c85b")
    if (x + y) % 7 == 0 and r > 0.55:
        return hex_rgba("#296632")
    return hex_rgba("#38803e" if r > 0.48 else "#469448")


# 2. Carved Mossy Stone Ruins Plaza (beveled BW2 flagstones + dark #181820 grout + moss)
def stone_ruin_bw2(x, y):
    bx, by = x % 16, y % 16
    if bx == 0 or by == 0:
        return hex_rgba("#2f5e34" if h2(x, y) > 0.58 else "#2a2c33")
    if bx == 1 or by == 1:
        return hex_rgba("#c7c2b8")  # crisp top-left bevel highlight
    if bx == 15 or by == 15:
        return hex_rgba("#6b665e")  # bottom-right bevel shadow
    r = h2(x, y)
    if (bx < 4 and by < 4) and r > 0.65:
        return hex_rgba("#4c8c42")  # creeping jungle moss
    return hex_rgba("#9c968c" if r > 0.5 else "#a8a298")


# 3. Primal Lagoon Water (layered BW2 aqua + sparkling highlights)
def water_bw2(x, y):
    wave = int(math.sin((x + y * 0.5) * 0.6) * 2)
    if (y + wave) % 10 == 2 and (x % 8 in (1, 2, 3)):
        return hex_rgba("#bae6fd")
    if (y + wave) % 10 == 3 and (x % 8 in (2, 3)):
        return hex_rgba("#38bdf8")
    return hex_rgba("#0e7490" if (x + y) % 3 == 0 else "#0891b2")


# 4. Fossil-Arch Suspension Bridge Planks (beveled timber + green vine side borders)
def bridge_planks_bw2(x, y):
    if y <= 2 or y >= 29:
        return hex_rgba("#14532d" if (x + y) % 2 == 0 else "#228b3b")
    if x % 8 == 0:
        return hex_rgba("#2e1808")
    if x % 8 == 1:
        return hex_rgba("#a86d34")
    r = h2(x, y)
    return hex_rgba("#7a4b21" if r > 0.55 else "#8c5828")


# 5. Layered Unova Cliff Rock Face (crisp stratified dark bands + mossy cap)
def cliff_rock_bw2(x, y):
    if y < 5:
        return hex_rgba("#2c6b32" if y == 4 else "#489946")
    if y == 5:
        return hex_rgba("#1f2329")
    band = (y + int(math.sin(x * 0.45) * 2)) % 8
    if band == 0:
        return hex_rgba("#382b24")
    if band == 1:
        return hex_rgba("#8a6f5a")
    return hex_rgba("#6b5342" if h2(x, y) > 0.45 else "#5c4637")


# 6. Bamboo & Timber Hut Wall (vertical bamboo ribs + dark outline window + warm amber interior)
def hut_wall_bw2(x, y):
    if 9 <= x <= 22 and 9 <= y <= 20:
        if x in (9, 22) or y in (9, 20) or x == 15 or y == 14:
            return hex_rgba("#2b1608")
        return hex_rgba("#fde047" if (x + y) % 3 != 0 else "#f59e0b")
    if y >= 27:
        return hex_rgba("#524d47" if x % 8 != 0 else "#292524")
    if x % 4 == 0:
        return hex_rgba("#5c3310")
    if x % 4 == 1:
        return hex_rgba("#c9873c")
    return hex_rgba("#a66a28")


# 7. Ancient Carved Limestone Temple Wall (with glowing cyan/gold amber runes!)
def temple_wall_bw2(x, y):
    if y in (0, 7, 15, 23, 31) or (x % 16 == 0):
        return hex_rgba("#2b2927")
    if x in (7, 8, 23, 24) and 9 <= y <= 22:
        return hex_rgba("#fbbf24" if y % 2 == 0 else "#fef08a")
    if 11 <= x <= 20 and y in (13, 14, 18, 19):
        return hex_rgba("#22d3ee")
    if h2(x, y) > 0.82:
        return hex_rgba("#4d8c3e")
    return hex_rgba("#78716c" if h2(x, y) > 0.5 else "#8c857d")


# 8. Layered Palm-Thatch Roof (BW2 scalloped shingles)
def thatch_roof_bw2(x, y):
    row = y % 6
    if row == 5:
        return hex_rgba("#1c3818")
    if row == 0:
        return hex_rgba("#84b83b")
    return hex_rgba("#4d7c1e" if (x + y) % 3 == 0 else "#3b6618")


# 9. Giant Fossil Bone Texture (for Ribcage Bridge Arches)
def fossil_bone_bw2(x, y):
    if x in (0, 31) or y % 10 == 0:
        return hex_rgba("#57534e")
    if x <= 4:
        return hex_rgba("#ffffff")
    if x >= 26:
        return hex_rgba("#a8a29e")
    return hex_rgba("#ebe6dc" if h2(x, y) > 0.45 else "#ded7ca")


# 10. Hidden Grotto Mossy Tree Hollow (64x64 transparent PNG with glowing spores!)
def build_hidden_grotto():
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Outer mossy cliff/tree wall arch
    d.rounded_rectangle([4, 6, 60, 62], radius=18, fill=hex_rgba("#1e4a27"), outline=hex_rgba("#181820"), width=2)
    d.rounded_rectangle([8, 10, 56, 62], radius=15, fill=hex_rgba("#2f6e38"))
    # Deep mysterious hollow interior
    d.ellipse([16, 18, 48, 62], fill=hex_rgba("#0d1216"), outline=hex_rgba("#181820"), width=2)
    d.ellipse([20, 24, 44, 60], fill=hex_rgba("#06080b"))
    # Hanging vines & glowing amber/teal spores (SHINIES_HIDDEN_GRASS_EXPORT!)
    for vx in (18, 28, 38, 46):
        d.line([(vx, 12), (vx, 26)], fill=hex_rgba("#65b856"), width=2)
    for sx, sy, col in [(24, 38, "#5eead4"), (38, 32, "#fde047"), (32, 48, "#5eead4"), (28, 28, "#fbbf24"), (40, 44, "#a78bfa")]:
        d.rectangle([sx, sy, sx + 2, sy + 2], fill=hex_rgba(col))
    img.save(OUT_WORLD / "hidden_grotto.png")


# 11. Crisp Gen 5 Taller-Proportion Primal Scout Player Sprite (64x64 transparent PNG!)
def build_player_scout():
    img = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Contact shadow
    d.ellipse([18, 56, 46, 62], fill=(0, 0, 0, 90))
    # Boots & legs
    d.rectangle([22, 44, 30, 58], fill=hex_rgba("#292524"), outline=hex_rgba("#181820"), width=2)
    d.rectangle([34, 44, 42, 58], fill=hex_rgba("#292524"), outline=hex_rgba("#181820"), width=2)
    d.rectangle([20, 53, 30, 59], fill=hex_rgba("#78350f"), outline=hex_rgba("#181820"), width=2)
    d.rectangle([34, 53, 44, 59], fill=hex_rgba("#78350f"), outline=hex_rgba("#181820"), width=2)
    # Emerald Scout Tunic + Amber Sash
    d.rectangle([20, 28, 44, 46], fill=hex_rgba("#047857"), outline=hex_rgba("#181820"), width=2)
    d.polygon([(22, 30), (28, 30), (42, 44), (36, 44)], fill=hex_rgba("#f59e0b"))
    # Head & expressive Gen 5 eyes
    d.rectangle([21, 11, 43, 29], fill=hex_rgba("#f2c29b"), outline=hex_rgba("#181820"), width=2)
    d.rectangle([25, 19, 29, 25], fill=hex_rgba("#181820"))
    d.rectangle([35, 19, 39, 25], fill=hex_rgba("#181820"))
    d.rectangle([26, 20, 27, 22], fill=hex_rgba("#ffffff"))
    d.rectangle([36, 20, 37, 22], fill=hex_rgba("#ffffff"))
    # Explorer Cap with Fossil-Amber Crest
    d.rectangle([18, 6, 46, 15], fill=hex_rgba("#b45309"), outline=hex_rgba("#181820"), width=2)
    d.rectangle([26, 8, 38, 12], fill=hex_rgba("#fef3c7"))
    img.save(OUT_WORLD / "player_scout_bw2.png")


for name, fn in [
    ("grass_bw2", grass_bw2),
    ("stone_ruin_bw2", stone_ruin_bw2),
    ("water_bw2", water_bw2),
    ("bridge_planks_bw2", bridge_planks_bw2),
    ("cliff_rock_bw2", cliff_rock_bw2),
    ("hut_wall_bw2", hut_wall_bw2),
    ("temple_wall_bw2", temple_wall_bw2),
    ("thatch_roof_bw2", thatch_roof_bw2),
    ("fossil_bone_bw2", fossil_bone_bw2),
]:
    make_tile(name, fn)

build_hidden_grotto()
build_player_scout()
print("Generated BW2 pixel textures:", sorted(p.name for p in OUT_TILES.glob("*.png")), sorted(p.name for p in OUT_WORLD.glob("*.png")))
