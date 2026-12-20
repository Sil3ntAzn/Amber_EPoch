#!/usr/bin/env python3
"""
Amber Epoch — Gen 5 Pixel-Art Sprite Generator for Chonk 2.0 (`chonk_2_0`).
"Scientists attempted to engineer a sleeker, faster prehistoric guardian.
 The prototype immediately ate the lab's entire supply of Amber Berries and achieved maximum orb."

Generates 96x96 transparent Gen 5 pixel art at assets/sprites/cutouts/chonk_2_0.png
and a Normal vs. Shiny preview sheet at _visual_check/chonk_2_0_preview.png.
"""

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT_PNG = ROOT / "assets" / "sprites" / "cutouts" / "chonk_2_0.png"
PREVIEW_PNG = ROOT / "_visual_check" / "chonk_2_0_preview.png"

W, H = 48, 48


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.strip().lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def lerp(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return (
        max(0, min(255, int(round(a[0] + (b[0] - a[0]) * t)))),
        max(0, min(255, int(round(a[1] + (b[1] - a[1]) * t)))),
        max(0, min(255, int(round(a[2] + (b[2] - a[2]) * t)))),
    )


class Canvas:
    def __init__(self) -> None:
        self.px = [[(0, 0, 0, 0) for _ in range(W)] for _ in range(H)]

    def put(self, x: int, y: int, c: tuple[int, int, int]) -> None:
        if 1 <= x < W - 1 and 1 <= y < H - 1:
            self.px[y][x] = (c[0], c[1], c[2], 255)

    def ellipse(self, cx: float, cy: float, rx: float, ry: float, mid, hi, dk, ldir=(-0.45, -0.55)) -> None:
        for y in range(max(1, int(cy - ry) - 1), min(H - 1, int(cy + ry) + 2)):
            for x in range(max(1, int(cx - rx) - 1), min(W - 1, int(cx + rx) + 2)):
                dx = (x - cx) / max(0.5, rx)
                dy = (y - cy) / max(0.5, ry)
                if dx * dx + dy * dy <= 1.0:
                    nd = dx * ldir[0] + dy * ldir[1]
                    if nd > 0.28:
                        self.put(x, y, hi)
                    elif nd < -0.28:
                        self.put(x, y, dk)
                    else:
                        self.put(x, y, mid)

    def poly(self, pts: list[tuple[float, float]], mid, hi, dk) -> None:
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        cy = sum(ys) / len(ys)
        sy = max(1.0, max(ys) - min(ys))
        n = len(pts)
        for y in range(max(1, int(min(ys))), min(H - 1, int(max(ys)) + 1)):
            for x in range(max(1, int(min(xs))), min(W - 1, int(max(xs)) + 1)):
                inside = False
                px_f, py_f = x + 0.5, y + 0.5
                j = n - 1
                for i in range(n):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if ((yi > py_f) != (yj > py_f)) and (px_f < (xj - xi) * (py_f - yi) / (yj - yi + 1e-9) + xi):
                        inside = not inside
                    j = i
                if inside:
                    rel = (y - cy) / (sy * 0.5)
                    self.put(x, y, hi if rel < -0.2 else (dk if rel > 0.28 else mid))

    def outline(self) -> None:
        ink_base = (18, 14, 22)
        adds = []
        for y in range(1, H - 1):
            for x in range(1, W - 1):
                if self.px[y][x][3] > 0:
                    continue
                nb = [self.px[y + dy][x + dx][:3] for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)] if self.px[y + dy][x + dx][3] > 0]
                if nb:
                    avg = (sum(c[0] for c in nb) // len(nb), sum(c[1] for c in nb) // len(nb), sum(c[2] for c in nb) // len(nb))
                    adds.append((x, y, lerp(ink_base, lerp(avg, (10, 8, 14), 0.72), 0.4)))
        for x, y, col in adds:
            self.px[y][x] = (col[0], col[1], col[2], 255)

    def to_img96(self) -> Image.Image:
        im = Image.new("RGBA", (W, H))
        im.putdata([c for row in self.px for c in row])
        return im.resize((96, 96), Image.Resampling.NEAREST)


def draw_chonk() -> Image.Image:
    c = Canvas()
    # Normal Chonk 2.0 palette: warm weathered basalt-slate carapace + creamy-tan boulder belly + lab-bronze & glowing amber berry accents!
    rock_dk = hex_rgb("#3C424E")
    rock_mid = hex_rgb("#626A7A")
    rock_hi = hex_rgb("#909AAE")

    belly_dk = hex_rgb("#B69C76")
    belly_mid = hex_rgb("#EAD6B2")
    belly_hi = hex_rgb("#FFF6DF")

    bronze_dk = hex_rgb("#7A4E1E")
    bronze_mid = hex_rgb("#C88E38")
    bronze_hi = hex_rgb("#FFE288")

    berry_dk = hex_rgb("#A83018")
    berry_mid = hex_rgb("#F47824")
    berry_hi = hex_rgb("#FFE068")

    cyan_hi = hex_rgb("#78F4FF")
    cyan_mid = hex_rgb("#26B4DC")

    # 1. Tiny stubby prehistoric rock-club tail poking out right side!
    c.ellipse(40, 34, 4.2, 3.0, rock_mid, rock_hi, rock_dk)
    c.poly([(41, 32), (45, 29), (44, 35)], bronze_mid, bronze_hi, bronze_dk)

    # 2. COLOSSAL MAXIMUM-ORB SPHERICAL BODY (fills nearly the whole frame!)
    c.ellipse(24, 27, 17.5, 15.8, rock_mid, rock_hi, rock_dk)

    # 3. Craggy angular boulder shoulder & back plates (Normal/Rock typing!)
    c.poly([(8, 22), (11, 14), (17, 15), (15, 23)], rock_mid, rock_hi, rock_dk)
    c.poly([(31, 14), (38, 15), (41, 23), (33, 24)], rock_mid, rock_hi, rock_dk)
    c.poly([(17, 12), (24, 9), (31, 12), (28, 17), (20, 17)], rock_mid, rock_hi, rock_dk)

    # 4. Giant round creamy-amber belly (achieved maximum orb!)
    c.ellipse(23, 30, 12.8, 11.2, belly_mid, belly_hi, belly_dk)
    # Subtle stone belly-seam bands
    for bx in range(15, 32):
        if abs(bx - 23) < 8:
            c.put(bx, 39, belly_dk)

    # 5. Tiny stubby round boulder feet poking out the bottom!
    c.ellipse(15, 41, 4.4, 2.8, rock_dk, rock_mid, rock_dk)
    c.ellipse(32, 41, 4.4, 2.8, rock_dk, rock_mid, rock_dk)
    for cx in [12, 14, 16, 30, 32, 34]:
        c.put(cx, 42, belly_hi)

    # 6. Tiny stubby arms resting on his colossal belly (holding a half-eaten Amber Berry!)
    c.ellipse(11, 29, 3.6, 2.6, rock_mid, rock_hi, rock_dk)
    c.ellipse(34, 29, 3.6, 2.6, rock_mid, rock_hi, rock_dk)
    # Half-eaten glowing Amber Berry clutched happily in right paw!
    c.ellipse(13, 30, 2.3, 2.3, berry_mid, berry_hi, berry_dk)
    c.put(13, 28, hex_rgb("#48A838"))  # tiny berry leaf

    # 7. Tiny round head nestled directly into the top of the orb + sleek Paleo-Tech Lab Visor Crest!
    c.ellipse(23, 17, 7.6, 5.4, rock_mid, rock_hi, rock_dk)
    c.ellipse(23, 19, 5.8, 3.6, belly_mid, belly_hi, belly_dk)  # chubby cheeks!
    # Tiny pointed dino-bear ears
    c.poly([(15, 14), (13, 9), (18, 12)], rock_mid, rock_hi, rock_dk)
    c.poly([(28, 12), (33, 9), (31, 14)], rock_mid, rock_hi, rock_dk)

    # Sleek bronze Paleo-Tech Prototype "2.0" forehead band & tiny glowing cyan sensor fin
    for vx in range(18, 29):
        c.put(vx, 12, bronze_mid if vx % 2 == 0 else bronze_hi)
        c.put(vx, 13, bronze_dk)
    c.poly([(22, 11), (24, 6), (25, 11)], bronze_mid, bronze_hi, bronze_dk)
    c.put(23, 12, cyan_hi)
    c.put(24, 12, cyan_mid)

    # Content squinting happy "^  ^" eyes + rosy Amber-Berry smudge cheek + happy ":3" smile!
    ink = (20, 14, 22)
    # Left happy squint eye
    c.put(18, 17, ink); c.put(19, 16, ink); c.put(20, 17, ink)
    # Right happy squint eye
    c.put(26, 17, ink); c.put(27, 16, ink); c.put(28, 17, ink)
    # Cute little grin + single protruding fang + amber berry crumb on cheek!
    c.put(21, 19, ink); c.put(22, 20, ink); c.put(23, 19, ink); c.put(24, 20, ink); c.put(25, 19, ink)
    c.put(22, 21, belly_hi)  # tiny fang
    c.put(29, 19, berry_mid)  # amber berry juice crumb!
    c.put(17, 19, berry_hi)

    c.outline()
    return c.to_img96()


def apply_curated_shiny(im: Image.Image, shadow_hex: str, mid_hex: str, hi_hex: str) -> Image.Image:
    s = hex_rgb(shadow_hex)
    m = hex_rgb(mid_hex)
    h = hex_rgb(hi_hex)
    out = im.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            r, g, b, a = px[x, y]
            if a < 10:
                continue
            luma = (0.299 * r + 0.587 * g + 0.114 * b) / 255.0
            if luma < 0.14:
                continue
            if luma < 0.45:
                t = (luma - 0.14) / 0.31
                nr, ng, nb = lerp(s, m, t)
            else:
                t = min(1.0, (luma - 0.45) / 0.45)
                nr, ng, nb = lerp(m, h, t)
            px[x, y] = (nr, ng, nb, a)
    return out


def main() -> None:
    OUT_PNG.parent.mkdir(parents=True, exist_ok=True)
    PREVIEW_PNG.parent.mkdir(parents=True, exist_ok=True)
    normal = draw_chonk()
    normal.save(OUT_PNG)
    print(f"Saved {OUT_PNG.relative_to(ROOT)} (96x96)")

    shiny = apply_curated_shiny(normal, "#3A2D32", "#E8B84B", "#FFF5D6")
    sheet = Image.new("RGBA", (240, 128), (24, 22, 32, 255))
    d = ImageDraw.Draw(sheet)
    d.rectangle([4, 4, 114, 122], outline=(160, 124, 68, 255), fill=(36, 34, 48, 255))
    d.rectangle([124, 4, 234, 122], outline=(255, 224, 110, 255), fill=(36, 34, 48, 255))
    sheet.alpha_composite(normal, (11, 8))
    sheet.alpha_composite(shiny, (131, 8))
    d.text((16, 106), "CHONK 2.0", fill=(238, 226, 200, 255))
    d.text((134, 106), "* SHINY CHONK *", fill=(255, 232, 128, 255))
    sheet.save(PREVIEW_PNG)
    print(f"Saved preview: {PREVIEW_PNG}")


if __name__ == "__main__":
    main()
