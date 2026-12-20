"""Generate crisp TEXTURE_FILTER_NEAREST canon Shiny Legendary assets & pixel star-burst VFX:
  - res://assets/sprites/legendaries/groudon_rearing_roar_shiny.png  (128x128 Golden-Olive Shiny Groudon)
  - res://assets/sprites/legendaries/groudon_portrait_roar_shiny.png (64x64 Roaring Shiny Groudon portrait)
  - res://assets/sprites/shiny/groudon.png                           (Grounded Resting Battle Stance Shiny Groudon)
  - res://assets/sprites/legendaries/kyurem_portrait_roar_shiny.png  (64x64 Roaring Shiny Kyurem portrait)
  - res://assets/sprites/shiny/kyurem.png                            (Grounded Battle Stance Shiny Kyurem)
  - res://assets/vfx/shiny_star_4pt.png                              (16x16 crisp 4-point golden-white star)
  - res://assets/vfx/shiny_star_8pt.png                              (16x16 crisp 8-point golden-cyan starburst)
"""
from __future__ import annotations

import colorsys
from pathlib import Path
from PIL import Image

PROJ = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
LEG_DIR = PROJ / "assets" / "sprites" / "legendaries"
CUTOUT_DIR = PROJ / "assets" / "sprites" / "cutouts"
SHINY_DIR = PROJ / "assets" / "sprites" / "shiny"
VFX_DIR = PROJ / "assets" / "vfx"
PREVIEW = PROJ / "_visual_check" / "78d_shiny_assets_preview.png"


def remap_groudon_to_shiny(im: Image.Image, preserve_fire: bool = True) -> Image.Image:
    """Canon Shiny Groudon palette transformation (strictly pixel-exact, preserving crisp 1px dark outlines & white claws):
      - Crimson-red armor plates -> Iconic Shiny Golden-Yellow / Olive-Gold (#E6CA34 / #B9A01C / #7A6B12)
      - Warm grey belly -> Cool slate-olive bronze grey
      - Molten fire / glowing seams -> Electric bright white-gold & turquoise-amber plasma (or vivid yellow-gold fire)
      - Golden eye -> Vivid icy emerald-cyan eye glow!
    """
    out = im.convert("RGBA").copy()
    pix = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = pix[x, y]
            if a < 16:
                continue
            rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
            hv, sv, vv = colorsys.rgb_to_hsv(rf, gf, bf)
            luma = 0.299 * rf + 0.587 * gf + 0.114 * bf

            # Keep pure dark obsidian ink outlines & white claws crisp and untouched
            if luma < 0.14 or (sv < 0.16 and vv > 0.72):
                continue

            # 1. Crimson / scarlet red armor plates (hue near 0 or 1, saturated) -> Canon Shiny Olive-Gold!
            is_crimson_armor = (hv < 0.055 or hv > 0.90) and sv > 0.34
            # 2. Bright orange-yellow fire / magma seams / golden eye (hue 0.055..0.17, high value)
            is_magma_or_eye = (0.055 <= hv <= 0.18) and sv > 0.42 and vv > 0.52

            if is_crimson_armor:
                # Iconic Shiny Groudon chartreuse-gold / gleaming antique gold ramp!
                new_h = 0.142 + (0.015 if vv < 0.45 else -0.008)  # rich olive-gold shadows -> gleaming yellow-gold highlights
                new_s = min(1.0, sv * 0.96)
                new_v = min(1.0, vv * 1.06)
                nr, ng, nb = colorsys.hsv_to_rgb(new_h, new_s, new_v)
                pix[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
            elif is_magma_or_eye and not preserve_fire:
                # For portrait/battle sprite: shift bright yellow eyes -> radiant emerald-cyan shiny eye glint!
                nr, ng, nb = colorsys.hsv_to_rgb(0.49, min(1.0, sv * 0.92), min(1.0, vv * 1.04))
                pix[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
            elif is_magma_or_eye and preserve_fire:
                # For rearing cutscene: shift molten magma veins & roar flame to vivid solar cyan-gold / emerald plasma
                # so the magma seams pop ELECTRICALLY against the shiny golden-olive armor!
                if hv > 0.105:
                    # Brightest yellow core -> luminous icy white-cyan plasma core
                    nr, ng, nb = colorsys.hsv_to_rgb(0.50, max(0.18, sv * 0.55), min(1.0, vv * 1.08))
                else:
                    # Orange flame/vein rim -> blazing turquoise-cyan primal energy
                    nr, ng, nb = colorsys.hsv_to_rgb(0.53, min(1.0, sv * 0.95), min(1.0, vv * 1.05))
                pix[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
            elif sv < 0.28 and 0.16 <= luma <= 0.65:
                # Neutral warm-grey belly/underbelly -> sleek dark bronze-charcoal contrast
                pix[x, y] = (
                    int(min(255, r * 0.88)),
                    int(min(255, g * 0.92)),
                    int(min(255, b * 0.82)),
                    a,
                )
    return out


def remap_kyurem_to_shiny(im: Image.Image) -> Image.Image:
    """Canon Shiny Kyurem palette: deeper frosty cobalt-violet ice armor, glowing magenta-pink crest & gold eyes."""
    out = im.convert("RGBA").copy()
    pix = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = pix[x, y]
            if a < 16:
                continue
            rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
            hv, sv, vv = colorsys.rgb_to_hsv(rf, gf, bf)
            luma = 0.299 * rf + 0.587 * gf + 0.114 * bf
            if luma < 0.13:
                continue
            # Yellow head crest -> vivid canon Shiny Kyurem rose-magenta crystal crest!
            if 0.10 <= hv <= 0.20 and sv > 0.45:
                nr, ng, nb = colorsys.hsv_to_rgb(0.88, min(1.0, sv * 0.95), min(1.0, vv * 1.02))
                pix[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
            # Pale cyan ice armor -> deeper vibrant sapphire-indigo frost armor!
            elif 0.50 <= hv <= 0.66 and sv > 0.15:
                nr, ng, nb = colorsys.hsv_to_rgb(0.64, min(1.0, sv * 1.28), min(1.0, vv * 0.96))
                pix[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
            # Grey dragon hide -> deeper charcoal-violet sheen
            elif sv <= 0.20 and 0.16 <= luma <= 0.72:
                pix[x, y] = (
                    int(min(255, r * 0.88)),
                    int(min(255, g * 0.84)),
                    int(min(255, b * 1.02)),
                    a,
                )
    return out


def make_star_4pt() -> Image.Image:
    """Crisp 16x16 4-point golden-white pixel sparkle star (zero blur, pure pixel art)."""
    rows = [
        "0000000110000000",
        "0000000220000000",
        "0000001221000000",
        "0000001331000000",
        "0000012332100000",
        "0000123443210000",
        "0011234444321100",
        "1223344444433221",
        "1223344444433221",
        "0011234444321100",
        "0000123443210000",
        "0000012332100000",
        "0000001331000000",
        "0000001221000000",
        "0000000220000000",
        "0000000110000000",
    ]
    pal = {
        "1": (212, 128, 20, 210),
        "2": (248, 184, 44, 245),
        "3": (255, 232, 118, 255),
        "4": (255, 254, 236, 255),
    }
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                img.putpixel((x, y), pal[ch])
    return img


def make_star_8pt() -> Image.Image:
    """Crisp 16x16 8-point radiant golden-cyan starburst pixel sprite for shiny climax!"""
    rows = [
        "0000000110000000",
        "0000000220000000",
        "00C0001331000C00",
        "000C00133100C000",
        "0000C124421C0000",
        "00001C3443C10000",
        "0011234444321100",
        "1233444444443321",
        "1233444444443321",
        "0011234444321100",
        "00001C3443C10000",
        "0000C124421C0000",
        "000C00133100C000",
        "00C0001331000C00",
        "0000000220000000",
        "0000000110000000",
    ]
    pal = {
        "1": (218, 134, 22, 220),
        "2": (255, 198, 52, 250),
        "3": (255, 238, 138, 255),
        "4": (255, 255, 244, 255),
        "C": (118, 244, 255, 245),  # crisp cyan-gold diagonal flare rays!
    }
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal:
                img.putpixel((x, y), pal[ch])
    return img


def main() -> None:
    SHINY_DIR.mkdir(parents=True, exist_ok=True)
    VFX_DIR.mkdir(parents=True, exist_ok=True)
    LEG_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Shiny Groudon (All 3 stages!)
    g_rear = remap_groudon_to_shiny(Image.open(LEG_DIR / "groudon_rearing_roar.png"), preserve_fire=True)
    g_rear.save(LEG_DIR / "groudon_rearing_roar_shiny.png", "PNG")

    g_port = remap_groudon_to_shiny(Image.open(LEG_DIR / "groudon_portrait_roar.png"), preserve_fire=True)
    g_port.save(LEG_DIR / "groudon_portrait_roar_shiny.png", "PNG")

    g_bat = remap_groudon_to_shiny(Image.open(CUTOUT_DIR / "groudon.png"), preserve_fire=False)
    g_bat.save(SHINY_DIR / "groudon.png", "PNG")

    # 2. Shiny Kyurem (Portrait + Battle)
    k_port = remap_kyurem_to_shiny(Image.open(LEG_DIR / "kyurem_portrait_roar.png"))
    k_port.save(LEG_DIR / "kyurem_portrait_roar_shiny.png", "PNG")

    k_bat = remap_kyurem_to_shiny(Image.open(CUTOUT_DIR / "kyurem.png"))
    k_bat.save(SHINY_DIR / "kyurem.png", "PNG")

    # 3. Crisp Pixel 4-Point & 8-Point Golden Star-Burst VFX Sprites
    s4 = make_star_4pt()
    s8 = make_star_8pt()
    s4.save(VFX_DIR / "shiny_star_4pt.png", "PNG")
    s8.save(VFX_DIR / "shiny_star_8pt.png", "PNG")

    # Composite preview
    comp = Image.new("RGBA", (640, 320), (20, 16, 22, 255))
    comp.alpha_composite(g_rear.resize((256, 256), Image.Resampling.NEAREST), (16, 32))
    comp.alpha_composite(g_port.resize((128, 128), Image.Resampling.NEAREST), (288, 24))
    comp.alpha_composite(k_port.resize((128, 128), Image.Resampling.NEAREST), (432, 24))
    comp.alpha_composite(g_bat.resize((128, 128), Image.Resampling.NEAREST), (288, 168))
    comp.alpha_composite(s4.resize((64, 64), Image.Resampling.NEAREST), (432, 192))
    comp.alpha_composite(s8.resize((64, 64), Image.Resampling.NEAREST), (512, 192))
    comp.save(PREVIEW, "PNG")
    print(f"Generated all Shiny Legendary sprites & 4pt/8pt pixel stars! Preview: {PREVIEW}")


if __name__ == "__main__":
    main()
