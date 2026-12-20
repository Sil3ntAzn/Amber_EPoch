#!/usr/bin/env python3
"""
Amber Epoch — Gen 5 Pixel-Art Sprite Generator for Ambree + 18 Type-Plate / Friendship Evolutions.
Reads canonical palettes directly from data/ambree_evolutions.json, authors each species on a crisp
48x48 native DS pixel grid with distinct elemental silhouette anatomy, applies 1px Gen 5 sel-out
dark ink outlines, upscales 2x nearest-neighbor to 96x96 transparent PNGs in
assets/sprites/cutouts/<species_id>.png, and outputs a visual contact sheet at
_visual_check/ambree_19_sprites_sheet.png.
"""

import json
import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
DATA_JSON = ROOT / "data" / "ambree_evolutions.json"
OUT_DIR = ROOT / "assets" / "sprites" / "cutouts"
SHEET_PATH = ROOT / "_visual_check" / "ambree_19_sprites_sheet.png"

W, H = 48, 48


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.strip().lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def lerp_rgb(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return (
        max(0, min(255, int(round(a[0] + (b[0] - a[0]) * t)))),
        max(0, min(255, int(round(a[1] + (b[1] - a[1]) * t)))),
        max(0, min(255, int(round(a[2] + (b[2] - a[2]) * t)))),
    )


def darken(c: tuple[int, int, int], amt: float) -> tuple[int, int, int]:
    return lerp_rgb(c, (16, 12, 22), amt)


def lighten(c: tuple[int, int, int], amt: float) -> tuple[int, int, int]:
    return lerp_rgb(c, (255, 252, 244), amt)


class PixelCanvas:
    def __init__(self, w: int = W, h: int = H):
        self.w = w
        self.h = h
        self.px: list[list[tuple[int, int, int, int]]] = [
            [(0, 0, 0, 0) for _ in range(w)] for _ in range(h)
        ]

    def put(self, x: int, y: int, col: tuple[int, int, int], a: int = 255) -> None:
        if 1 <= x < self.w - 1 and 1 <= y < self.h - 1:
            self.px[y][x] = (col[0], col[1], col[2], a)

    def ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        mid: tuple[int, int, int],
        hi: tuple[int, int, int],
        dk: tuple[int, int, int],
        light_dir: tuple[float, float] = (-0.45, -0.55),
    ) -> None:
        x0 = max(1, int(math.floor(cx - rx)) - 1)
        x1 = min(self.w - 2, int(math.ceil(cx + rx)) + 1)
        y0 = max(1, int(math.floor(cy - ry)) - 1)
        y1 = min(self.h - 2, int(math.ceil(cy + ry)) + 1)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx = (x - cx) / max(0.5, rx)
                dy = (y - cy) / max(0.5, ry)
                if dx * dx + dy * dy <= 1.0:
                    nd = dx * light_dir[0] + dy * light_dir[1]
                    if nd > 0.28:
                        self.put(x, y, hi)
                    elif nd < -0.28:
                        self.put(x, y, dk)
                    else:
                        self.put(x, y, mid)

    def poly(
        self,
        pts: list[tuple[float, float]],
        mid: tuple[int, int, int],
        hi: tuple[int, int, int],
        dk: tuple[int, int, int],
    ) -> None:
        if len(pts) < 3:
            return
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        min_x = max(1, int(math.floor(min(xs))))
        max_x = min(self.w - 2, int(math.ceil(max(xs))))
        min_y = max(1, int(math.floor(min(ys))))
        max_y = min(self.h - 2, int(math.ceil(max(ys))))
        cx = sum(xs) / len(xs)
        cy = sum(ys) / len(ys)
        span_y = max(1.0, max(ys) - min(ys))
        n = len(pts)
        for y in range(min_y, max_y + 1):
            for x in range(min_x, max_x + 1):
                inside = False
                px_f, py_f = x + 0.5, y + 0.5
                j = n - 1
                for i in range(n):
                    xi, yi = pts[i]
                    xj, yj = pts[j]
                    if ((yi > py_f) != (yj > py_f)) and (
                        px_f < (xj - xi) * (py_f - yi) / (yj - yi + 1e-9) + xi
                    ):
                        inside = not inside
                    j = i
                if inside:
                    rel = (y - cy) / (span_y * 0.5)
                    if rel < -0.25 or (x < cx - 1 and rel < 0.1):
                        self.put(x, y, hi)
                    elif rel > 0.30:
                        self.put(x, y, dk)
                    else:
                        self.put(x, y, mid)

    def thick_line(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        r: float,
        mid: tuple[int, int, int],
        hi: tuple[int, int, int],
        dk: tuple[int, int, int],
    ) -> None:
        steps = max(4, int(math.hypot(x1 - x0, y1 - y0) * 2.2))
        for i in range(steps + 1):
            t = i / steps
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            self.ellipse(x, y, r, r, mid, hi, dk)

    def ring_outline(self, cx: int, cy: int, r: int, col: tuple[int, int, int]) -> None:
        for deg in range(0, 360, 12):
            rad = math.radians(deg)
            x = int(round(cx + math.cos(rad) * r))
            y = int(round(cy + math.sin(rad) * r))
            self.put(x, y, col)

    def apply_selout_outline(self, ink_base: tuple[int, int, int]) -> None:
        outline_cells: list[tuple[int, int, tuple[int, int, int]]] = []
        for y in range(1, self.h - 1):
            for x in range(1, self.w - 1):
                if self.px[y][x][3] > 0:
                    continue
                neighbors = []
                for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                    nc = self.px[y + dy][x + dx]
                    if nc[3] > 0:
                        neighbors.append(nc[:3])
                if neighbors:
                    avg = (
                        sum(c[0] for c in neighbors) // len(neighbors),
                        sum(c[1] for c in neighbors) // len(neighbors),
                        sum(c[2] for c in neighbors) // len(neighbors),
                    )
                    ink = lerp_rgb(ink_base, darken(avg, 0.72), 0.45)
                    outline_cells.append((x, y, ink))
        for x, y, ink in outline_cells:
            self.px[y][x] = (ink[0], ink[1], ink[2], 255)

    def to_image_96(self) -> Image.Image:
        img48 = Image.new("RGBA", (self.w, self.h))
        flat = [c for row in self.px for c in row]
        img48.putdata(flat)
        return img48.resize((96, 96), Image.Resampling.NEAREST)


def draw_ambree_pup(c: PixelCanvas) -> None:
    """Base species: adorable prehistoric amber fox-pup with fluffy cream ruff & glowing amber gem."""
    dk = hex_to_rgb("#8A4B08")
    mid = hex_to_rgb("#D68928")
    hi = hex_to_rgb("#F7B94B")
    cream_dk = hex_to_rgb("#C9B082")
    cream_mid = hex_to_rgb("#F4E3B8")
    cream_hi = hex_to_rgb("#FFF9E4")
    gem_mid = hex_to_rgb("#FFAE22")
    gem_hi = hex_to_rgb("#FFF8C8")
    ear_in = hex_to_rgb("#5A2C14")

    # Bushy curling amber-tipped fox tail (behind body)
    c.ellipse(34, 30, 6.2, 5.2, mid, hi, dk)
    c.ellipse(38, 25, 4.8, 4.4, cream_mid, cream_hi, cream_dk)
    c.poly([(36, 22), (42, 18), (41, 25)], cream_mid, cream_hi, cream_dk)

    # Back legs
    c.ellipse(30, 38, 2.5, 4.2, dk, mid, dk)
    c.ellipse(26, 39, 2.3, 4.0, mid, hi, dk)

    # Compact pup torso
    c.ellipse(25, 32, 7.2, 5.4, mid, hi, dk)

    # Front legs
    c.ellipse(20, 39, 2.2, 4.2, mid, hi, dk)
    c.ellipse(16, 38, 2.2, 4.0, dk, mid, dk)

    # Fluffy cream prehistoric neck ruff
    c.ellipse(19, 29, 6.6, 4.8, cream_mid, cream_hi, cream_dk)
    c.ellipse(15, 29, 3.6, 3.2, cream_mid, cream_hi, cream_dk)
    c.ellipse(23, 30, 3.6, 3.0, cream_mid, cream_hi, cream_dk)

    # Glowing amber teardrop gem tucked into chest ruff
    c.ellipse(18, 30, 1.8, 2.2, gem_mid, gem_hi, dk)
    c.put(18, 29, gem_hi)

    # Large pointed fox ears (back & front)
    c.poly([(13, 19), (7, 8), (18, 15)], mid, hi, dk)
    c.poly([(12, 17), (9, 10), (16, 15)], ear_in, dk, ear_in)
    c.poly([(22, 18), (29, 7), (26, 20)], mid, hi, dk)
    c.poly([(23, 17), (27, 10), (25, 18)], ear_in, dk, ear_in)

    # Round friendly fox head
    c.ellipse(19, 21, 6.6, 5.6, mid, hi, dk)
    c.ellipse(16, 23, 3.0, 2.2, hi, cream_hi, mid)  # cute cheek/muzzle highlight
    # Forehead amber tuft & tiny gem
    c.poly([(17, 16), (19, 12), (21, 16)], cream_mid, cream_hi, cream_dk)
    c.put(18, 17, gem_hi)
    c.put(19, 17, gem_mid)

    # Expressive Gen 5 eyes & nose
    ink = (22, 14, 18)
    for ex, ey in [(15, 21), (21, 21)]:
        c.put(ex, ey, ink)
        c.put(ex, ey + 1, ink)
        c.put(ex + 1, ey, ink)
        c.put(ex + 1, ey + 1, (90, 48, 20))
        c.put(ex, ey, (255, 252, 245))
    c.put(17, 23, ink)  # tiny nose


def draw_breon_evolution(c: PixelCanvas, sid: str, palette_hex: list[str]) -> None:
    """Sleek adult Eeveelution silhouette with unique elemental crest, collar, wings/plates & tail."""
    p0 = hex_to_rgb(palette_hex[0])  # deep / shadow
    p1 = hex_to_rgb(palette_hex[1])  # main / midtone
    p2 = hex_to_rgb(palette_hex[2])  # bright accent / highlight

    # Balanced coat colors so every species reads with crisp 3-band cel contrast
    coat_dk = darken(p0, 0.25) if sid != "umbrabreon" else hex_to_rgb("#110E1C")
    coat_mid = p1 if sid not in ("umbrabreon", "spectbreon") else p0
    coat_hi = lighten(p1, 0.28) if sid not in ("umbrabreon", "spectbreon") else p1
    acc_dk = p0
    acc_mid = p2 if sid in ("umbrabreon", "spectbreon") else lerp_rgb(p1, p2, 0.55)
    acc_hi = lighten(p2, 0.25)

    # Specific coat readability tuning for ultra-bright or very dark palettes
    if sid == "pyrobreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#9E1C28"), hex_to_rgb("#D92638"), hex_to_rgb("#FF6A24")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#E86008"), hex_to_rgb("#FFBE3B"), hex_to_rgb("#FFF6C4")
    elif sid == "maribreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#00568A"), hex_to_rgb("#1E9ED0"), hex_to_rgb("#6AE4F6")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#146296"), hex_to_rgb("#B6F0FA"), hex_to_rgb("#FFFFFF")
    elif sid == "voltabreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#B87E14"), hex_to_rgb("#F8C83C"), hex_to_rgb("#FFF094")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#2496C8"), hex_to_rgb("#63E2FF"), hex_to_rgb("#FFFFFF")
    elif sid == "florabreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#7C8E56"), hex_to_rgb("#C4D496"), hex_to_rgb("#EEF6C8")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#1B8A5A"), hex_to_rgb("#58CE20"), hex_to_rgb("#D6FF7C")
    elif sid == "cryobreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#2660B8"), hex_to_rgb("#66C2E8"), hex_to_rgb("#C4F2FF")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#224EA6"), hex_to_rgb("#A6EEFF"), hex_to_rgb("#FFFFFF")
    elif sid == "brawbreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#6A1812"), hex_to_rgb("#B84418"), hex_to_rgb("#E87628")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#9D0208"), hex_to_rgb("#E83828"), hex_to_rgb("#FFE699")
    elif sid == "venobreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#481A76"), hex_to_rgb("#7B2CBF"), hex_to_rgb("#B45CE6")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#881078"), hex_to_rgb("#E238B6"), hex_to_rgb("#FFD6FF")
    elif sid == "terrabreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#5B3618"), hex_to_rgb("#9C6826"), hex_to_rgb("#D8A644")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#462814"), hex_to_rgb("#E2B858"), hex_to_rgb("#FFF1A8")
    elif sid == "aerobreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#2886B6"), hex_to_rgb("#64C6EC"), hex_to_rgb("#B8ECFF")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#84B2CE"), hex_to_rgb("#E8F8FF"), hex_to_rgb("#FFFFFF")
    elif sid == "psibreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#8E28A8"), hex_to_rgb("#D462F2"), hex_to_rgb("#F8AEFF")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#B81E4C"), hex_to_rgb("#FF4D6D"), hex_to_rgb("#FFF0F4")
    elif sid == "chitinbreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#326E1E"), hex_to_rgb("#62B026"), hex_to_rgb("#AACC18")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#4C8824"), hex_to_rgb("#D6F278"), hex_to_rgb("#F4FFF8")
    elif sid == "lithobreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#4A3B32"), hex_to_rgb("#806654"), hex_to_rgb("#B29478")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#6C584C"), hex_to_rgb("#D6BE9E"), hex_to_rgb("#FFF8EE")
    elif sid == "spectbreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#1A0636"), hex_to_rgb("#3D166E"), hex_to_rgb("#6A32A6")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#7B2CBF"), hex_to_rgb("#C87CFF"), hex_to_rgb("#F2D8FF")
    elif sid == "dracobreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#261076"), hex_to_rgb("#3E58D8"), hex_to_rgb("#6E94FF")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#1E7A8C"), hex_to_rgb("#56DFCE"), hex_to_rgb("#D6FFF8")
    elif sid == "umbrabreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#12101E"), hex_to_rgb("#26283D"), hex_to_rgb("#4A4E69")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#8E9CB8"), hex_to_rgb("#D6E0F0"), hex_to_rgb("#FFFFFF")
    elif sid == "ferrobreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#424C60"), hex_to_rgb("#8A96AC"), hex_to_rgb("#C8D2E2")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#64728A"), hex_to_rgb("#E2EAF6"), hex_to_rgb("#FFFFFF")
    elif sid == "sylphbreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#C68E9C"), hex_to_rgb("#F6DCE2"), hex_to_rgb("#FFF7FA")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#CC3052"), hex_to_rgb("#FF6E8A"), hex_to_rgb("#FFD6E0")
    elif sid == "primebreon":
        coat_dk, coat_mid, coat_hi = hex_to_rgb("#7E460A"), hex_to_rgb("#DE9622"), hex_to_rgb("#FFCE54")
        acc_dk, acc_mid, acc_hi = hex_to_rgb("#B26812"), hex_to_rgb("#FFE278"), hex_to_rgb("#FFFBE0")

    # ------------------------------------------------------------------
    # LAYER 1: BACK WINGS / HALOS / ELEMENTAL TAILS (behind torso)
    # ------------------------------------------------------------------
    if sid == "aerobreon":
        # Sweeping feathered sky-wings behind shoulders
        c.poly([(22, 24), (34, 8), (44, 14), (38, 22), (29, 26)], acc_mid, acc_hi, acc_dk)
        c.poly([(14, 22), (5, 9), (12, 13), (18, 21)], acc_mid, acc_hi, acc_dk)
        # Ribbon tail feathers
        c.thick_line(32, 28, 41, 19, 2.2, coat_mid, coat_hi, coat_dk)
        c.poly([(39, 19), (45, 13), (44, 21), (40, 23)], acc_mid, acc_hi, acc_dk)
    elif sid == "dracobreon":
        # Scalloped bat-wyrm dragon wings!
        c.poly([(23, 24), (34, 7), (45, 13), (40, 20), (35, 18), (32, 24), (27, 25)], acc_mid, acc_hi, acc_dk)
        c.poly([(14, 22), (6, 10), (14, 15), (18, 22)], coat_mid, coat_hi, coat_dk)
        # Long sinuous crested dragon tail
        c.thick_line(32, 30, 42, 24, 2.2, coat_mid, coat_hi, coat_dk)
        c.poly([(40, 24), (46, 19), (44, 27)], acc_mid, acc_hi, acc_dk)
    elif sid == "chitinbreon":
        # Translucent veined insect wings + emerald elytra
        c.poly([(24, 23), (39, 10), (44, 16), (34, 24)], acc_hi, (255, 255, 255), acc_mid)
        c.poly([(23, 25), (36, 17), (38, 23), (28, 28)], coat_mid, coat_hi, coat_dk)
        c.ellipse(36, 30, 5.2, 3.6, coat_mid, coat_hi, coat_dk)
    elif sid == "pyrobreon":
        # Towering blazing flame plume tail!
        c.poly([(31, 30), (38, 20), (44, 14), (42, 24), (45, 21), (39, 31)], acc_mid, acc_hi, acc_dk)
        c.ellipse(37, 26, 4.4, 5.4, acc_mid, acc_hi, acc_dk)
    elif sid == "maribreon":
        # Sweeping aquatic mermaid tail + forked fin!
        c.thick_line(31, 30, 39, 25, 2.6, coat_mid, coat_hi, coat_dk)
        c.poly([(38, 25), (45, 17), (43, 25), (46, 31), (37, 29)], acc_mid, acc_hi, acc_dk)
        # Dorsal fin ridge
        c.poly([(23, 23), (27, 17), (31, 22), (34, 19), (33, 26)], acc_mid, acc_hi, acc_dk)
    elif sid == "voltabreon":
        # Jagged lightning-bolt tail & back spikes!
        c.poly([(30, 28), (37, 22), (35, 25), (44, 17), (40, 25), (44, 26), (34, 32)], acc_mid, acc_hi, acc_dk)
        c.poly([(24, 24), (29, 17), (30, 24)], coat_hi, acc_hi, coat_mid)
    elif sid == "florabreon":
        # Prehistoric serrated fern-frond tail!
        c.poly([(31, 29), (38, 17), (44, 13), (43, 22), (38, 28), (33, 32)], acc_mid, acc_hi, acc_dk)
        c.thick_line(32, 29, 42, 16, 1.0, acc_dk, acc_mid, acc_dk)
    elif sid == "cryobreon":
        # Faceted prism crystal tail!
        c.poly([(31, 29), (38, 22), (45, 16), (42, 25), (37, 30)], acc_mid, acc_hi, acc_dk)
        c.poly([(37, 23), (43, 18), (40, 24)], acc_hi, (255, 255, 255), acc_mid)
    elif sid == "brawbreon":
        # Flowing martial headband ribbons + stout braced tail
        c.poly([(23, 14), (35, 9), (37, 13), (25, 17)], acc_mid, acc_hi, acc_dk)
        c.poly([(24, 16), (38, 15), (36, 19), (24, 19)], acc_mid, acc_hi, acc_dk)
        c.thick_line(32, 30, 41, 27, 2.5, coat_mid, coat_hi, coat_dk)
    elif sid == "venobreon":
        # Curved scorpion-barbed toxic tail + glowing venom bulbs
        c.thick_line(32, 29, 41, 21, 2.2, coat_mid, coat_hi, coat_dk)
        c.poly([(40, 21), (45, 15), (43, 23)], acc_mid, acc_hi, acc_dk)
        c.ellipse(26, 24, 2.2, 2.2, acc_mid, acc_hi, acc_dk)
        c.ellipse(30, 25, 2.0, 2.0, acc_mid, acc_hi, acc_dk)
    elif sid == "terrabreon":
        # Ridged armored sand-drake tail & dorsal basalt plates
        c.thick_line(31, 30, 42, 26, 2.6, coat_mid, coat_hi, coat_dk)
        c.poly([(36, 26), (41, 20), (43, 26)], acc_mid, acc_hi, acc_dk)
        c.poly([(23, 24), (27, 18), (31, 24)], acc_mid, acc_hi, acc_dk)
    elif sid == "psibreon":
        # Forked twin psychic cat-tail + floating magenta telekinetic orb
        c.thick_line(31, 29, 39, 20, 1.8, coat_mid, coat_hi, coat_dk)
        c.thick_line(39, 20, 44, 14, 1.4, coat_mid, coat_hi, coat_dk)
        c.thick_line(39, 20, 44, 22, 1.4, coat_mid, coat_hi, coat_dk)
        c.ellipse(41, 10, 2.4, 2.4, acc_mid, acc_hi, acc_dk)
    elif sid == "lithobreon":
        # Protruding quartz/amber crag shards + heavy clubbed tail
        c.poly([(23, 24), (28, 15), (32, 24)], acc_mid, acc_hi, acc_dk)
        c.thick_line(31, 30, 40, 24, 2.2, coat_mid, coat_hi, coat_dk)
        c.poly([(38, 22), (45, 18), (45, 27), (38, 27)], acc_mid, acc_hi, acc_dk)
    elif sid == "spectbreon":
        # Tattered ghostly shadow tail + orbiting floating spirit wisps!
        c.poly([(31, 29), (39, 22), (45, 16), (42, 24), (46, 25), (38, 30), (41, 33), (32, 32)], coat_mid, acc_mid, coat_dk)
        c.ellipse(41, 12, 2.2, 3.0, acc_mid, acc_hi, acc_dk)
        c.ellipse(8, 24, 2.0, 2.6, acc_mid, acc_hi, acc_dk)
    elif sid == "umbrabreon":
        # Sleek arching night tail with glowing moon ring!
        c.thick_line(31, 29, 40, 18, 2.6, coat_mid, coat_hi, coat_dk)
        c.thick_line(37, 21, 41, 23, 0.9, acc_mid, acc_hi, acc_dk)
    elif sid == "ferrobreon":
        # Forged metallic tail with toothed steel gear crest!
        c.thick_line(31, 30, 40, 22, 2.0, coat_mid, coat_hi, coat_dk)
        c.ellipse(41, 21, 3.8, 3.8, acc_mid, acc_hi, acc_dk)
        for deg in range(0, 360, 60):
            rad = math.radians(deg)
            c.put(int(round(41 + math.cos(rad) * 4.5)), int(round(21 + math.sin(rad) * 4.5)), acc_hi)
    elif sid == "sylphbreon":
        # Flowing pastel ribbon feelers & soft curled tail!
        c.thick_line(31, 29, 41, 21, 2.4, acc_mid, acc_hi, acc_dk)
        c.thick_line(22, 24, 34, 15, 1.3, coat_mid, coat_hi, acc_mid)
        c.thick_line(34, 15, 42, 11, 1.3, acc_mid, acc_hi, acc_dk)
    elif sid == "primebreon":
        # Regal sun-gold halo ring + majestic golden plume tail!
        c.ring_outline(24, 21, 12, acc_mid)
        c.ring_outline(24, 21, 11, acc_hi)
        c.ellipse(37, 26, 5.4, 6.2, acc_mid, acc_hi, acc_dk)
        c.poly([(36, 21), (44, 14), (43, 25)], acc_mid, acc_hi, acc_dk)

    # ------------------------------------------------------------------
    # LAYER 2: HINDQUARTERS, LEGS & SLEEK TORSO
    # ------------------------------------------------------------------
    # Far hind & front legs
    c.thick_line(30, 32, 33, 41, 2.1, coat_dk, coat_mid, coat_dk)
    c.thick_line(19, 32, 16, 41, 2.0, coat_dk, coat_mid, coat_dk)
    # Sleek poised body (arched back + strong chest)
    c.ellipse(26, 30, 7.6, 4.8, coat_mid, coat_hi, coat_dk)
    c.ellipse(20, 28, 5.4, 5.2, coat_mid, coat_hi, coat_dk)
    # Near hind & front legs
    c.thick_line(28, 32, 29, 42, 2.2, coat_mid, coat_hi, coat_dk)
    c.thick_line(21, 31, 21, 42, 2.1, coat_mid, coat_hi, coat_dk)
    # Paw highlights / martial gauntlets / moon rings
    if sid == "brawbreon":
        for lx, ly in [(16, 39), (21, 40), (29, 40)]:
            c.ellipse(lx, ly, 2.4, 2.0, acc_mid, acc_hi, acc_dk)
    elif sid == "umbrabreon":
        for lx, ly in [(21, 37), (29, 37)]:
            c.put(lx, ly, acc_hi)
            c.put(lx + 1, ly, acc_mid)
    elif sid == "terrabreon":
        for lx, ly in [(15, 42), (20, 43), (28, 43)]:
            c.put(lx, ly, acc_hi)
            c.put(lx - 1, ly, acc_mid)
    elif sid == "ferrobreon":
        for lx, ly in [(21, 38), (29, 38)]:
            c.ellipse(lx, ly, 2.4, 1.8, acc_mid, acc_hi, acc_dk)

    # ------------------------------------------------------------------
    # LAYER 3: ELEMENTAL COLLAR / MANE / ARMOR RUFF
    # ------------------------------------------------------------------
    if sid in ("pyrobreon", "primebreon"):
        # Radiant blazing / sovereign sun mane!
        c.ellipse(19, 25, 6.8, 5.4, acc_mid, acc_hi, acc_dk)
        for deg in range(0, 360, 45):
            rad = math.radians(deg)
            tx = 19 + math.cos(rad) * 8.6
            ty = 25 + math.sin(rad) * 7.0
            c.poly([(19, 25), (tx, ty), (19 + math.cos(rad + 0.35) * 5.2, 25 + math.sin(rad + 0.35) * 4.2)], acc_mid, acc_hi, acc_dk)
    elif sid == "maribreon":
        # Scalloped royal water frill collar
        c.ellipse(19, 25, 7.6, 3.8, acc_mid, acc_hi, acc_dk)
        for ox in [-6, -2, 2, 6]:
            c.ellipse(19 + ox, 26, 2.2, 2.2, acc_mid, acc_hi, acc_dk)
    elif sid == "voltabreon":
        # Spiky electric lightning ruff!
        for sx, sy in [(11, 24), (13, 29), (18, 32), (24, 30), (27, 25)]:
            c.poly([(19, 25), (sx, sy), (19 + (sx - 19) * 0.4, 27)], acc_mid, acc_hi, acc_dk)
    elif sid in ("terrabreon", "lithobreon", "ferrobreon"):
        # Heavy plated stone / steel shoulder pauldrons & collar
        c.poly([(12, 24), (19, 22), (26, 25), (23, 30), (15, 29)], acc_mid, acc_hi, acc_dk)
        c.ellipse(22, 26, 3.6, 2.6, acc_mid, acc_hi, acc_dk)
    elif sid == "venobreon":
        # Flared venomous cobra hood collar
        c.poly([(11, 22), (19, 20), (27, 23), (24, 30), (14, 29)], acc_mid, acc_hi, acc_dk)
    elif sid == "sylphbreon":
        # Cute bow & ribbons at chest
        c.ellipse(18, 27, 3.6, 2.2, acc_mid, acc_hi, acc_dk)
        c.thick_line(17, 27, 9, 23, 1.2, coat_mid, coat_hi, acc_mid)
        c.thick_line(9, 23, 6, 17, 1.2, acc_mid, acc_hi, acc_dk)
    elif sid == "spectbreon":
        # Floating spectral collar wisps
        c.ellipse(19, 26, 5.8, 3.0, acc_dk, acc_mid, coat_dk)
        for wx, wy in [(13, 25), (18, 28), (24, 25)]:
            c.ellipse(wx, wy, 1.8, 2.4, acc_mid, acc_hi, acc_dk)
    else:
        # Sleek elemental neck tuft + glowing chest gem
        c.ellipse(19, 26, 5.4, 3.4, acc_mid, acc_hi, acc_dk)

    # Iconic glowing Amber/Element Resonance Gem on chest
    c.ellipse(17, 27, 1.6, 2.0, acc_hi, (255, 255, 255), acc_dk)

    # ------------------------------------------------------------------
    # LAYER 4: ELEMENTAL EARS / HORNS / ANTENNAE & SCULPTED HEAD
    # ------------------------------------------------------------------
    if sid == "dracobreon":
        # Swept draconic horns!
        c.poly([(14, 15), (7, 5), (17, 12)], acc_mid, acc_hi, acc_dk)
        c.poly([(21, 14), (29, 4), (24, 16)], acc_mid, acc_hi, acc_dk)
    elif sid == "chitinbreon":
        # Curled emerald-gold insect antennae + head crest!
        c.thick_line(14, 14, 9, 6, 1.0, acc_mid, acc_hi, acc_dk)
        c.thick_line(21, 14, 26, 5, 1.0, acc_mid, acc_hi, acc_dk)
        c.ellipse(8, 6, 1.6, 1.6, acc_hi, (255, 255, 255), acc_mid)
        c.ellipse(27, 5, 1.6, 1.6, acc_hi, (255, 255, 255), acc_mid)
    elif sid == "florabreon":
        # Broad leafy fern ears!
        c.poly([(14, 16), (6, 6), (12, 5), (18, 13)], acc_mid, acc_hi, acc_dk)
        c.poly([(21, 15), (29, 5), (32, 9), (24, 17)], acc_mid, acc_hi, acc_dk)
    elif sid == "maribreon":
        # Webbed side-fin ears + central fin crest!
        c.poly([(13, 17), (5, 11), (8, 17), (14, 19)], acc_mid, acc_hi, acc_dk)
        c.poly([(22, 16), (31, 10), (29, 17), (23, 19)], acc_mid, acc_hi, acc_dk)
        c.poly([(16, 14), (18, 6), (21, 14)], acc_mid, acc_hi, acc_dk)
    elif sid == "cryobreon":
        # Crystalline diamond ears + glacial forehead bangs!
        c.poly([(14, 16), (8, 5), (17, 13)], coat_mid, coat_hi, coat_dk)
        c.poly([(21, 15), (28, 5), (24, 17)], coat_mid, coat_hi, coat_dk)
        c.poly([(13, 14), (18, 9), (23, 14), (18, 17)], acc_mid, acc_hi, acc_dk)
    elif sid == "ferrobreon":
        # Sharp forged blade-ears!
        c.poly([(14, 16), (7, 4), (17, 12)], acc_mid, acc_hi, acc_dk)
        c.poly([(21, 15), (30, 4), (25, 17)], acc_mid, acc_hi, acc_dk)
    else:
        # Classic heroic tall Eeveelution fox/lynx ears!
        c.poly([(14, 17), (7, 5), (18, 13)], coat_mid, coat_hi, coat_dk)
        c.poly([(13, 15), (9, 8), (16, 13)], acc_dk, acc_mid, acc_dk)
        c.poly([(21, 16), (29, 4), (25, 18)], coat_mid, coat_hi, coat_dk)
        c.poly([(22, 15), (27, 8), (24, 16)], acc_dk, acc_mid, acc_dk)
        if sid == "umbrabreon":
            c.put(10, 9, acc_hi); c.put(11, 9, acc_mid)
            c.put(26, 8, acc_hi); c.put(27, 8, acc_mid)
        elif sid == "sylphbreon":
            c.ellipse(12, 12, 2.5, 1.8, acc_mid, acc_hi, acc_dk)

    # Sculpted poised head + tapered snout
    c.ellipse(18, 18, 5.8, 5.0, coat_mid, coat_hi, coat_dk)
    c.ellipse(14, 20, 2.8, 2.2, coat_mid, coat_hi, coat_dk)

    # Forehead jewel / crest!
    if sid == "psibreon":
        c.ellipse(17, 15, 1.6, 1.6, acc_mid, acc_hi, acc_dk)
    elif sid == "umbrabreon":
        c.ring_outline(17, 15, 2, acc_hi)
    elif sid == "primebreon":
        c.poly([(15, 14), (18, 9), (21, 14)], acc_mid, acc_hi, acc_dk)
        c.put(18, 13, (255, 255, 255))
    elif sid == "brawbreon":
        for hx in range(13, 24):
            c.put(hx, 15, acc_mid)
            c.put(hx, 16, acc_dk)
    elif sid == "pyrobreon":
        c.poly([(15, 14), (18, 8), (21, 14)], acc_mid, acc_hi, acc_dk)
    else:
        c.put(17, 15, acc_hi)
        c.put(18, 15, acc_mid)

    # Crisp expressive Gen 5 eyes (colored iris matching each type!)
    ink = (18, 12, 20)
    iris = acc_hi if sid in ("umbrabreon", "spectbreon", "dracobreon", "venobreon") else acc_mid
    for ex, ey in [(14, 18), (19, 18)]:
        c.put(ex, ey, ink)
        c.put(ex, ey + 1, iris)
        c.put(ex + 1, ey, ink)
        c.put(ex + 1, ey + 1, ink)
        c.put(ex, ey, (255, 255, 255))
    c.put(13, 20, ink)  # tiny snout tip


def main() -> None:
    data = json.loads(DATA_JSON.read_text(encoding="utf-8"))
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    SHEET_PATH.parent.mkdir(parents=True, exist_ok=True)

    ordered_specs: list[tuple[str, str, list[str]]] = [
        (data["base"]["species_id"], data["base"]["display_name"], ["#8A4B08", "#F4A236", "#FFF6C4"])
    ]
    for _trig, ev in data["evolutions"].items():
        ordered_specs.append((ev["species_id"], ev["name"], ev["palette"]))

    rendered: list[tuple[str, str, Image.Image]] = []
    for sid, label, pal in ordered_specs:
        canvas = PixelCanvas(W, H)
        if sid == "ambree":
            draw_ambree_pup(canvas)
        else:
            draw_breon_evolution(canvas, sid, pal)
        canvas.apply_selout_outline((18, 14, 24))
        img96 = canvas.to_image_96()
        out_path = OUT_DIR / f"{sid}.png"
        img96.save(out_path)
        rendered.append((sid, label, img96))
        print(f"Generated {out_path.relative_to(ROOT)} (96x96)")

    # Build 5x4 visual verification contact sheet
    cols, rows = 5, 4
    cell_w, cell_h = 112, 118
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (24, 22, 32, 255))
    draw = ImageDraw.Draw(sheet)
    for idx, (sid, label, im) in enumerate(rendered):
        r, col = divmod(idx, cols)
        x0 = col * cell_w
        y0 = r * cell_h
        draw.rectangle([x0 + 2, y0 + 2, x0 + cell_w - 3, y0 + cell_h - 3], outline=(150, 116, 62, 255), fill=(34, 32, 46, 255))
        sheet.alpha_composite(im, (x0 + 8, y0 + 4))
        draw.text((x0 + 10, y0 + 101), label.upper(), fill=(255, 232, 136, 255))
    sheet.save(SHEET_PATH)
    print(f"Saved visual contact sheet: {SHEET_PATH}")


if __name__ == "__main__":
    main()
