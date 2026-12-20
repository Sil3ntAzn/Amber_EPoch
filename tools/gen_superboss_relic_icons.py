"""Generate crisp 32x32 TEXTURE_FILTER_NEAREST pixel-art icons for the 8 Signature Held Relics
and Superboss Reward Modal badges (Master Ball, Rare Fossil, Trophy Plaque, Outpost Decor).
"""
from __future__ import annotations

import pathlib
from PIL import Image, ImageDraw

ROOT = pathlib.Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
OUT_DIR = ROOT / "assets" / "icons" / "relics"

OL = (18, 14, 16, 255)
GOLD = (244, 192, 68, 255)
GOLD_HI = (255, 238, 156, 255)
GOLD_DK = (158, 106, 38, 255)
BRONZE = (152, 104, 56, 255)
BRONZE_DK = (96, 62, 34, 255)
WHITE = (248, 246, 242, 255)


def _new_canvas() -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def _save_32(im16: Image.Image, name: str) -> None:
    im32 = im16.resize((32, 32), Image.Resampling.NEAREST)
    im32.save(OUT_DIR / f"{name}.png")


def gen_summit_crest() -> None:
    im, d = _new_canvas()
    # Red's crimson mountain peak crest with golden summit star
    d.polygon([(8, 1), (14, 5), (13, 12), (8, 15), (3, 12), (2, 5)], fill=(198, 42, 46, 255), outline=OL)
    d.polygon([(8, 3), (12, 6), (11, 11), (8, 13), (5, 11), (4, 6)], fill=(142, 26, 32, 255))
    d.polygon([(4, 11), (8, 4), (12, 11)], fill=(238, 236, 242, 255), outline=OL)
    d.polygon([(6, 11), (8, 7), (10, 11)], fill=(168, 182, 206, 255))
    d.point((8, 3), fill=GOLD_HI)
    d.point((8, 2), fill=GOLD)
    _save_32(im, "summit_crest")


def gen_sinnoh_mythic_slate() -> None:
    im, d = _new_canvas()
    # Cynthia's obsidian-and-gold ancient Sinnoh myth stone tablet with glowing teardrop jewel
    d.rounded_rectangle([2, 1, 13, 14], radius=2, fill=(44, 42, 54, 255), outline=OL)
    d.rectangle([3, 2, 12, 13], outline=GOLD_DK)
    d.rectangle([4, 3, 11, 12], fill=(28, 26, 36, 255))
    # Ancient geometric runes + golden teardrop center
    d.line([(5, 4), (10, 4)], fill=GOLD)
    d.line([(5, 11), (10, 11)], fill=GOLD)
    d.polygon([(8, 5), (10, 8), (8, 10), (6, 8)], fill=GOLD, outline=OL)
    d.point((8, 7), fill=GOLD_HI)
    d.point((5, 7), fill=(96, 212, 248, 255))
    d.point((10, 7), fill=(96, 212, 248, 255))
    _save_32(im, "sinnoh_mythic_slate")


def gen_monarchs_band() -> None:
    im, d = _new_canvas()
    # Ash's royal blue & crimson champion headband with golden lightning bolt crest
    d.rounded_rectangle([1, 4, 14, 11], radius=2, fill=(44, 112, 212, 255), outline=OL)
    d.rectangle([2, 5, 13, 6], fill=(82, 156, 246, 255))
    d.rectangle([2, 9, 13, 10], fill=(208, 42, 48, 255))
    d.rectangle([6, 4, 9, 11], fill=WHITE, outline=OL)
    # Golden Pikachu lightning bolt emblem
    d.line([(8, 5), (7, 7), (8, 8), (7, 10)], fill=GOLD)
    d.point((8, 5), fill=GOLD_HI)
    # Trailing ribbon tails
    d.line([(12, 12), (14, 14)], fill=(208, 42, 48, 255))
    d.line([(11, 12), (12, 14)], fill=(44, 112, 212, 255))
    _save_32(im, "monarchs_band")


def gen_meteorite_core() -> None:
    im, d = _new_canvas()
    # Steven's faceted silver-cyan star-iron meteorite core with steel X-cross
    d.polygon([(8, 1), (14, 5), (14, 11), (8, 15), (2, 11), (2, 5)], fill=(122, 168, 206, 255), outline=OL)
    d.polygon([(8, 3), (12, 6), (12, 10), (8, 13), (4, 10), (4, 6)], fill=(68, 104, 148, 255))
    d.line([(5, 5), (11, 11)], fill=(216, 238, 255, 255), width=1)
    d.line([(11, 5), (5, 11)], fill=(216, 238, 255, 255), width=1)
    d.rectangle([7, 7, 9, 9], fill=(120, 238, 255, 255))
    d.point((7, 7), fill=WHITE)
    _save_32(im, "meteorite_core")


def gen_accord_prism() -> None:
    im, d = _new_canvas()
    # N's emerald-and-pearl geometric prism balancing Truth (white) & Ideals (obsidian)
    d.polygon([(8, 1), (14, 8), (8, 15), (2, 8)], fill=(68, 214, 142, 255), outline=OL)
    d.polygon([(8, 2), (12, 8), (8, 8)], fill=(238, 246, 250, 255))
    d.polygon([(8, 8), (4, 8), (8, 14)], fill=(36, 44, 58, 255))
    d.rectangle([7, 7, 9, 9], fill=GOLD_HI, outline=OL)
    _save_32(im, "accord_prism")


def gen_kanto_badge_case() -> None:
    im, d = _new_canvas()
    # Blue's mahogany & bronze velvet badge case displaying gleaming mini-badges
    d.rounded_rectangle([1, 3, 14, 13], radius=2, fill=BRONZE, outline=OL)
    d.rectangle([2, 4, 13, 12], fill=(42, 34, 48, 255), outline=BRONZE_DK)
    d.rectangle([6, 2, 9, 4], fill=GOLD, outline=OL)
    # 8 tiny gleaming Kanto badge gems in 2 rows of 4
    cols = [
        (182, 182, 192, 255), (72, 184, 248, 255), (248, 212, 62, 255), (96, 214, 92, 255),
        (224, 92, 184, 255), (248, 206, 86, 255), (238, 72, 56, 255), (84, 196, 124, 255),
    ]
    for i, col in enumerate(cols):
        bx = 3 + (i % 4) * 3
        by = 6 + (i // 4) * 4
        d.rectangle([bx, by, bx + 1, by + 1], fill=col)
    _save_32(im, "kanto_badge_case")


def gen_dragons_cape() -> None:
    im, d = _new_canvas()
    # Lance's dramatic crimson wyrm mantle with golden clasp
    d.polygon([(5, 2), (11, 2), (14, 14), (9, 12), (8, 14), (7, 12), (2, 14)], fill=(196, 34, 42, 255), outline=OL)
    d.polygon([(6, 4), (10, 4), (11, 12), (5, 12)], fill=(142, 22, 30, 255))
    d.rectangle([5, 2, 10, 4], fill=GOLD, outline=OL)
    d.point((7, 3), fill=GOLD_HI)
    d.point((8, 3), fill=GOLD_HI)
    _save_32(im, "dragons_cape")


def gen_grand_champions_seal() -> None:
    im, d = _new_canvas()
    # Ultimate 8-point radiant golden-amber crown seal
    d.polygon([(8, 0), (10, 4), (15, 4), (12, 8), (15, 12), (10, 12), (8, 15), (6, 12), (1, 12), (4, 8), (1, 4), (6, 4)], fill=GOLD, outline=OL)
    d.ellipse([4, 4, 11, 11], fill=(182, 42, 46, 255), outline=OL)
    d.polygon([(8, 5), (10, 8), (8, 10), (6, 8)], fill=GOLD_HI)
    d.point((8, 7), fill=WHITE)
    _save_32(im, "grand_champions_seal")


def gen_bonus_icons() -> None:
    # Master Ball (classic purple top + pink pads + M emblem)
    im, d = _new_canvas()
    d.ellipse([2, 2, 13, 13], fill=WHITE, outline=OL)
    d.pieslice([2, 2, 13, 13], 180, 360, fill=(116, 56, 168, 255), outline=OL)
    d.rectangle([3, 4, 5, 6], fill=(224, 86, 152, 255))
    d.rectangle([10, 4, 12, 6], fill=(224, 86, 152, 255))
    d.line([(2, 8), (13, 8)], fill=OL, width=2)
    d.rectangle([7, 7, 9, 9], fill=WHITE, outline=OL)
    _save_32(im, "master_orb")

    # Rare Fossil (golden-amber ammonite spiral in basalt rock)
    im, d = _new_canvas()
    d.ellipse([2, 2, 13, 13], fill=(176, 136, 86, 255), outline=OL)
    d.arc([4, 4, 11, 11], 0, 300, fill=GOLD_HI)
    d.rectangle([7, 7, 8, 8], fill=GOLD)
    _save_32(im, "rare_fossil")

    # Trophy Plaque mini-icon
    im, d = _new_canvas()
    d.rounded_rectangle([2, 3, 13, 12], radius=1, fill=BRONZE, outline=OL)
    d.rectangle([3, 4, 12, 11], fill=(38, 34, 44, 255), outline=GOLD_DK)
    d.polygon([(8, 5), (10, 8), (8, 10), (6, 8)], fill=GOLD)
    d.point((8, 7), fill=GOLD_HI)
    _save_32(im, "trophy_plaque")

    # Outpost Jukebox / Decor Unlock mini-icon
    im, d = _new_canvas()
    d.polygon([(8, 2), (14, 7), (12, 7), (12, 13), (4, 13), (4, 7), (2, 7)], fill=BRONZE, outline=OL)
    d.rectangle([6, 9, 9, 13], fill=GOLD_DK, outline=OL)
    d.rectangle([7, 5, 8, 6], fill=GOLD_HI)
    _save_32(im, "outpost_unlock")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    gen_summit_crest()
    gen_sinnoh_mythic_slate()
    gen_monarchs_band()
    gen_meteorite_core()
    gen_accord_prism()
    gen_kanto_badge_case()
    gen_dragons_cape()
    gen_grand_champions_seal()
    gen_bonus_icons()
    print(f"Generated {len(list(OUT_DIR.glob('*.png')))} crisp 32x32 relic & reward icons in {OUT_DIR}")


if __name__ == "__main__":
    main()
