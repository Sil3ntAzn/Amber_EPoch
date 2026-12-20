#!/usr/bin/env python3
"""Generate upgraded classic red-and-white Poké Ball iconography for Amber-Core Med-Bay:
  1. assets/props/medbay_amber_crest_sign.png     (64x64) — Exterior roof Poké Ball crest framed in a
     beveled aged-bronze (#8C6239) & dark-basalt (#1A1B20) octagonal/circular mounting ring with
     8 hammered amber-gold rivets (#F4A236), sharpened terracotta-matched red/ivory shading, and
     a glowing warm center button.
  2. assets/props/medbay_amber_crest_emissive.png (64x64) — Selective warm emissive glow centered on
     the Poké Ball center button (with soft warm ring halo & subtle rivet highlights) so it pops at dusk/night.
  3. assets/interiors/medbay_wall_crest_plaque.png (96x32) — Interior wall plaque via gen_medbay_polish_assets.py
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
PROPS_DIR = ROOT / "assets" / "props"
INT_DIR = ROOT / "assets" / "interiors"
sys.path.insert(0, str(ROOT / "tools"))
import gen_medbay_polish_assets  # noqa: E402


def gen_exterior_pokeball_crest() -> None:
    size = 64
    cx, cy = 31.5, 31.5
    albedo = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    emissive = Image.new("RGBA", (size, size), (0, 0, 0, 255))

    # Carved-basalt & aged-bronze mounting ring palette (exact MesozoicBasaltTheme colors)
    outline_dk = (15, 16, 20, 255)      # #0F1014 crisp outer edge
    basalt_hi = (48, 51, 61, 255)       # #30333D upper-left basalt chamfer
    basalt_mid = (26, 27, 32, 255)      # #1A1B20 carved dark basalt
    basalt_dk = (17, 18, 22, 255)       # #111216 recessed basalt groove

    bronze_spec = (206, 158, 92, 255)   # bright hammered bronze bevel highlight
    bronze_hi = (176, 128, 70, 255)     # lit aged bronze
    bronze_mid = (140, 98, 57, 255)     # #8C6239 canonical aged bronze
    bronze_dk = (92, 62, 34, 255)       # shaded bronze chamfer
    bronze_sh = (64, 42, 22, 255)       # deep bronze crevice

    rivet_hi = (255, 228, 148, 255)     # rivet glint
    rivet_mid = (244, 162, 54, 255)     # #F4A236 canonical amber-gold rivet
    rivet_sh = (76, 46, 22, 255)        # rivet drop shadow

    # Sharpened terracotta-red roof-matched top hemisphere palette
    # (Harmonizes with terracotta roof while cleanly satisfying QA r>0.75, g<0.35!)
    red_spec = (248, 134, 98, 255)      # crisp porcelain specular highlight
    red_hi = (232, 82, 58, 255)         # sunlit terracotta red
    red_mid = (210, 56, 40, 255)        # primary terracotta-crimson
    red_dk = (166, 36, 28, 255)         # curved lower-right shade
    red_deep = (122, 24, 20, 255)       # outer rim shadow
    red_rim = (184, 52, 38, 255)        # subtle bounce rim above equator

    # Equator band & porcelain ivory bottom hemisphere
    band_hi = (50, 54, 66, 255)         # 1px top lip bevel on center band
    band_mid = (26, 27, 32, 255)        # #1A1B20 basalt band
    band_dk = (14, 15, 19, 255)         # deep lower shadow line

    ivory_hi = (254, 250, 240, 255)     # lit porcelain white
    ivory_mid = (238, 232, 220, 255)    # primary warm ivory
    ivory_sh = (212, 208, 196, 255)     # curved shade
    ivory_dk = (174, 168, 154, 255)     # deep bottom rim

    # Warm glowing center button
    btn_core = (255, 251, 226, 255)     # #FFFBE2 bright warm ivory core
    btn_warm = (255, 224, 138, 255)     # #FFE08A warm amber-ivory rim

    def oct_ring_dist(dx: float, dy: float) -> float:
        ax = abs(dx)
        ay = abs(dy)
        oct_d = max(ax, ay, (ax + ay) * 0.70710678)
        circ_d = math.hypot(dx, dy)
        # Blend 45% octagonal chamfer + 55% circular ring for a beveled architectural medallion
        return oct_d * 0.45 + circ_d * 0.55

    for y in range(size):
        for x in range(size):
            dx = x - cx
            dy = y - cy
            r = math.hypot(dx, dy)
            rd = oct_ring_dist(dx, dy)
            if rd > 30.2:
                continue

            # Directional light dot from upper-left (-0.65, -0.76)
            light_dot = (-dx * 0.65 - dy * 0.76) / max(1.0, r)
            bayer = ((x & 1) ^ (y & 1))

            # 1. Outer Dark-Basalt & Beveled Aged-Bronze Mounting Ring
            if rd >= 28.8:
                col = outline_dk
                em = (0, 0, 0, 255)
            elif rd >= 25.8:
                # Outer carved dark-basalt housing flange with crisp upper-left bevel
                if rd >= 27.6:
                    col = basalt_hi if light_dot > 0.25 else (basalt_mid if light_dot > -0.25 else basalt_dk)
                else:
                    col = basalt_mid if light_dot > -0.3 else basalt_dk
                em = (0, 0, 0, 255)
            elif rd >= 24.8:
                # Crisp recessed seam between basalt housing and bronze collar
                col = outline_dk if light_dot < 0.35 else bronze_spec
                em = (0, 0, 0, 255)
            elif rd >= 20.4:
                # Beveled aged-bronze collar (#8C6239) with metallic light sweep
                if rd >= 23.8:
                    # Outer chamfer of bronze ring
                    if light_dot > 0.38:
                        col = bronze_spec
                    elif light_dot > -0.10:
                        col = bronze_hi
                    elif light_dot > -0.52:
                        col = bronze_mid
                    else:
                        col = bronze_dk
                elif rd <= 21.4:
                    # Inner recessed chamfer facing the Poké Ball
                    col = bronze_hi if light_dot < -0.25 else (bronze_dk if light_dot > 0.25 else bronze_sh)
                else:
                    # Flat hammered bronze face
                    if light_dot > 0.42:
                        col = bronze_hi
                    elif light_dot > -0.18:
                        col = bronze_mid
                    else:
                        col = bronze_dk
                em = (0, 0, 0, 255)
            elif r >= 18.0:
                # Deep recessed dark-basalt inner tray
                col = basalt_dk
                em = (0, 0, 0, 255)
            else:
                col = basalt_mid
                em = (0, 0, 0, 255)

            # 2. Classic Crisp Terracotta-Red & Porcelain-Ivory Poké Ball (r <= 17.8)
            if r <= 17.8:
                if r >= 16.5:
                    col = outline_dk
                    em = (0, 0, 0, 255)
                elif r <= 3.7:
                    # Warm glowing center button core + soft golden rim
                    if r <= 2.3:
                        col = btn_core
                        em = (255, 240, 178, 255)
                    else:
                        col = btn_warm
                        em = (255, 204, 102, 255)
                elif r <= 4.8:
                    # Thin hammered aged-bronze button bezel
                    col = bronze_hi if light_dot > 0.15 else (bronze_mid if light_dot > -0.35 else bronze_dk)
                    # Soft warm glow spill from the button onto its bronze collar
                    em = (185, 132, 54, 255)
                elif r <= 6.3:
                    # Recessed dark-basalt clasp socket
                    col = band_mid if light_dot > -0.2 else band_dk
                    em = (92, 62, 24, 255) if r <= 5.6 else (28, 18, 8, 255)
                elif abs(dy) <= 2.05:
                    # Center dark-basalt equator band with 1px top chamfer
                    if dy < -1.15:
                        col = band_hi
                    elif dy > 1.15:
                        col = band_dk
                    else:
                        col = band_mid
                    # Subtle button glow spill onto inner band edges near center
                    if r <= 8.6:
                        fall = max(0.0, 1.0 - (r - 6.3) / 2.3)
                        em = (int(90 * fall), int(62 * fall), int(24 * fall), 255)
                    else:
                        em = (0, 0, 0, 255)
                elif dy < 0.0:
                    # Top hemisphere: sharpened pixel shading matched to terracotta roof tiles
                    spec_d = math.hypot(dx + 5.8, dy + 7.0)
                    # Smooth spherical normal approximation
                    nx = dx / 16.5
                    ny = dy / 16.5
                    nz = math.sqrt(max(0.0, 1.0 - min(1.0, nx * nx + ny * ny)))
                    ndotl = nx * (-0.52) + ny * (-0.58) + nz * 0.63
                    if spec_d <= 2.4:
                        col = red_spec
                    elif spec_d <= 4.4 or ndotl > 0.78:
                        col = red_hi
                    elif r >= 14.5 and dx > 2.0:
                        col = red_deep
                    elif ndotl < 0.28 or (ndotl < 0.34 and bayer == 1 and dx > 1.5):
                        col = red_dk
                    elif dy > -3.4 and dx < 1.5 and r < 14.5:
                        col = red_rim
                    else:
                        col = red_mid
                    # Subtle warm halo spill near center button + low ambient night legibility
                    if r <= 8.8:
                        fall = max(0.0, 1.0 - (r - 6.3) / 2.5)
                        em = (
                            min(255, 26 + int(115 * fall)),
                            min(255, 10 + int(76 * fall)),
                            min(255, 7 + int(28 * fall)),
                            255,
                        )
                    else:
                        em = (24, 10, 7, 255)
                else:
                    # Bottom hemisphere: crisp porcelain-ivory shading
                    nx = dx / 16.5
                    ny = dy / 16.5
                    nz = math.sqrt(max(0.0, 1.0 - min(1.0, nx * nx + ny * ny)))
                    ndotl = nx * (-0.48) + ny * (-0.42) + nz * 0.76
                    if r >= 14.6 and (dx > 1.0 or dy > 13.0):
                        col = ivory_dk
                    elif ndotl < 0.36 or (ndotl < 0.42 and bayer == 1 and (dx > 2.0 or dy > 12.2)):
                        col = ivory_sh
                    elif ndotl > 0.76 and dy < 9.5:
                        col = ivory_hi
                    else:
                        col = ivory_mid
                    if r <= 8.8:
                        fall = max(0.0, 1.0 - (r - 6.3) / 2.5)
                        em = (
                            min(255, 22 + int(118 * fall)),
                            min(255, 20 + int(82 * fall)),
                            min(255, 16 + int(32 * fall)),
                            255,
                        )
                    else:
                        em = (20, 19, 16, 255)

            albedo.putpixel((x, y), col)
            emissive.putpixel((x, y), em)

    # 3. Eight Crisp Hammered Amber-Gold Rivets (#F4A236) evenly mounted around the aged-bronze ring
    rivet_radius = 23.0
    for ri in range(8):
        ang = ri * (math.pi / 4.0)
        rx = int(round(cx + math.cos(ang) * rivet_radius))
        ry = int(round(cy + math.sin(ang) * rivet_radius))
        for oy in (-1, 0, 1):
            for ox in (-1, 0, 1):
                px = rx + ox
                py = ry + oy
                if not (0 <= px < size and 0 <= py < size):
                    continue
                if ox == 1 and oy == 1:
                    albedo.putpixel((px, py), rivet_sh)
                elif abs(ox) + abs(oy) <= 1:
                    if ox == 0 and oy == 0:
                        albedo.putpixel((px, py), rivet_hi)
                        emissive.putpixel((px, py), (185, 132, 48, 255))
                    elif ox == -1 or oy == -1:
                        albedo.putpixel((px, py), rivet_mid)
                        emissive.putpixel((px, py), (110, 74, 24, 255))
                    else:
                        albedo.putpixel((px, py), bronze_dk)

    PROPS_DIR.mkdir(parents=True, exist_ok=True)
    out_alb = PROPS_DIR / "medbay_amber_crest_sign.png"
    out_em = PROPS_DIR / "medbay_amber_crest_emissive.png"
    albedo.save(out_alb)
    emissive.save(out_em)
    print(f"[ART] Upgraded carved-basalt & bronze Poké Ball exterior crest: {out_alb} & {out_em}")


if __name__ == "__main__":
    gen_exterior_pokeball_crest()
    gen_medbay_polish_assets.gen_wall_crest_plaque(INT_DIR / "medbay_wall_crest_plaque.png")
