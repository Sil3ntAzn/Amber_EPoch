#!/usr/bin/env python3
"""Process and segment the towering 3-headed Apex Fossil Triad Kaiju pixel-art sprite.

Produces crisp TEXTURE_FILTER_NEAREST zero-halo assets in res://assets/battle/
plus the studio verification sprite _visual_check/33a_apex_fossil_triad_sprite.png:
  - assets/battle/apex_fossil_triad.png        (160x160 full 3-headed kaiju)
  - assets/battle/apex_triad_colossal_body.png (160x160 torso + legs + tail + glowing core + lower neck collars)
  - assets/battle/apex_triad_head_left.png     (cropped around neck pivot, Left Volcanic Tyrant head)
  - assets/battle/apex_triad_head_center.png   (cropped around neck pivot, Center Crowned Apex Dragon head)
  - assets/battle/apex_triad_head_right.png    (cropped around neck pivot, Right Storm Raptor/Leviathan head)
  - assets/battle/apex_triad_rig_meta.json     (exact normalized neck pivots & head lock-on centers!)
  - _visual_check/33a_apex_fossil_triad_sprite.png (480x480 3x nearest-neighbor showcase of full 3-headed kaiju)
"""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path
from PIL import Image

SRC_PATH = Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\apex_fossil_triad_sprite_1797594483707.jpg")
PROJ_ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
OUT_BATTLE = PROJ_ROOT / "assets" / "battle"
OUT_CHECK = PROJ_ROOT / "_visual_check"
TARGET_SIZE = 160


def remove_white_bg_zero_halo(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg_candidate(r: int, g: int, b: int) -> bool:
        return r >= 232 and g >= 232 and b >= 232 and (max(r, g, b) - min(r, g, b)) <= 20

    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()

    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = px[x, y]
            if is_bg_candidate(r, g, b) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b, _ = px[x, y]
            if is_bg_candidate(r, g, b) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, _ = px[nx, ny]
                if is_bg_candidate(r, g, b):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Also clear enclosed pure-white background gaps (e.g., armpit gap) bounded by dark outlines
    seen_inner = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0 or seen_inner[y][x] or not is_bg_candidate(r, g, b):
                continue
            comp: list[tuple[int, int]] = []
            border_lums: list[float] = []
            iq: deque[tuple[int, int]] = deque([(x, y)])
            seen_inner[y][x] = True
            while iq:
                cx, cy = iq.popleft()
                comp.append((cx, cy))
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        nr, ng, nb, na = px[nx, ny]
                        if na == 0:
                            continue
                        if is_bg_candidate(nr, ng, nb):
                            if not seen_inner[ny][nx]:
                                seen_inner[ny][nx] = True
                                iq.append((nx, ny))
                        else:
                            border_lums.append(0.299 * nr + 0.587 * ng + 0.114 * nb)
            # If enclosed white pocket is bordered mainly by dark basalt/outline (avg lum < 115), it's a BG hole!
            if border_lums and (sum(border_lums) / len(border_lums)) < 115.0:
                for cx, cy in comp:
                    px[cx, cy] = (0, 0, 0, 0)

    # 2-pass anti-halo edge erosion for light JPEG-compressed fringe pixels touching transparency
    for _pass in range(2):
        to_clear = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                sat = max(r, g, b) - min(r, g, b)
                if lum < 170 or sat > 36:
                    continue
                touches_empty = False
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                        touches_empty = True
                        break
                if touches_empty:
                    to_clear.append((x, y))
        for x, y in to_clear:
            px[x, y] = (0, 0, 0, 0)

    return rgba


def trim_and_fit_canvas(img: Image.Image, target_sz: int = TARGET_SIZE) -> Image.Image:
    bbox = img.getbbox()
    if not bbox:
        return Image.new("RGBA", (target_sz, target_sz), (0, 0, 0, 0))
    cropped = img.crop(bbox)
    cw, ch = cropped.size
    usable = target_sz - 6  # 3px breathing margin top/sides, feet aligned near bottom
    scale = min(usable / float(cw), usable / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))

    # Box-downsample cleanly first, then binarize alpha cleanly to preserve crisp pixel-art edges!
    resized = cropped.resize((nw, nh), Image.Resampling.NEAREST)
    rpx = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rpx[x, y]
            if a < 128:
                rpx[x, y] = (0, 0, 0, 0)
            else:
                rpx[x, y] = (r, g, b, 255)

    # Second quick light-fringe check at native 160x160 resolution
    to_darken = []
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rpx[x, y]
            if a == 0:
                continue
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            sat = max(r, g, b) - min(r, g, b)
            if lum > 185 and sat < 30:
                adj_bg = False
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if nx < 0 or nx >= nw or ny < 0 or ny >= nh or rpx[nx, ny][3] == 0:
                        adj_bg = True
                        break
                if adj_bg:
                    to_darken.append((x, y))
    for x, y in to_darken:
        rpx[x, y] = (0, 0, 0, 0)

    canvas = Image.new("RGBA", (target_sz, target_sz), (0, 0, 0, 0))
    ox = (target_sz - nw) // 2
    oy = target_sz - nh - 2  # bottom-center foot aligned!
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def segment_kaiju_parts(full_img: Image.Image) -> tuple[Image.Image, dict[str, Image.Image], dict]:
    """Segment the 160x160 3-headed kaiju into torso + 3 razor-clean head sub-sprites."""
    w, h = full_img.size
    src = full_img.load()

    torso = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    head_l = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    head_c = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    head_r = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    tp, lp, cp, rp = torso.load(), head_l.load(), head_c.load(), head_r.load()

    # Exact pixel-calibrated partition of the 160x160 3-headed Kaiju:
    #  - Left Head (Volcanic Tyrant): x=6..66, y=41..84; clearly separated from Center snout at x<=52 for y<52
    #  - Center Head (Crowned Dragon): x=52..100, y=4..76; thick beige-plated neck enters chest collar at y~75
    #  - Right Head (Storm Leviathan): x=100..146, y=22..84; cyan neck emerges behind spiked shoulder armor
    #    (shoulder diagonal runs from (104, 59) down to (112, 83); tail tip is separated at x>=130, y>=76)
    for y in range(h):
        for x in range(w):
            col = src[x, y]
            if col[3] == 0:
                continue
            r, g, b, _a = col
            is_cyan_neck = (b > r + 10) or (b > 95 and g > 85 and r < b - 4)

            # 1. Left Head (Volcanic Tyrant skull + magma-cracked neck)
            #    Upper-right clip avoids Center Dragon's snout at x>=53, y<=51;
            #    Lower-right diagonal cuts cleanly across the volcanic neck collar into chest.
            left_neck_x_limit = 66.0 - max(0.0, (y - 60.0) * 0.55)
            in_left = (
                y >= 40 and y <= 84
                and x <= (52 if y <= 51 else left_neck_x_limit)
                and not (y >= 78 and x >= 44)  # keep left bicep/shoulder spikes on torso
            )

            # 2. Center Head (Crowned Apex Fossil Dragon head + armored beige-plated neck)
            #    Right edge clears the rising right-shoulder spikes (which begin at x>=91, y>=58).
            center_right_limit = 102 if y < 57 else (95 - int((y - 57) * 0.35))
            in_center = (
                not in_left
                and x >= 50 and x <= center_right_limit
                and y >= 2 and y <= 75
            )

            # 3. Right Head (Storm Raptor / Leviathan + crackling electric-cyan neck)
            #    Strict separation from right-shoulder armor (left diagonal) and tail tip (x>=128, y>=75).
            shoulder_diag_x = 102.0 + max(0.0, (y - 57.0) * 0.72)
            in_right = (
                not in_left and not in_center
                and y >= 20 and y <= 85
                and x >= 99 and x <= 148
                and not (y >= 74 and x >= 126)  # exclude tail tip cleanly!
                and (y < 59 or x >= shoulder_diag_x or (is_cyan_neck and x >= 104))
            )

            # Keep minimal collar overlap ONLY tucked inside torso silhouette so drooping KO heads never leave glowing neck ghosts!
            in_left_collar = (in_left and x >= 57 and y >= 67 and y <= 76)
            in_center_collar = (in_center and y >= 71 and y <= 75 and x >= 66 and x <= 88)
            in_right_collar = False  # Right head mounts slightly behind the spiked shoulder armor on torso!

            if in_left:
                lp[x, y] = col
                if in_left_collar:
                    tp[x, y] = col
            elif in_center:
                cp[x, y] = col
                if in_center_collar:
                    tp[x, y] = col
            elif in_right:
                rp[x, y] = col
                if in_right_collar:
                    tp[x, y] = col
            else:
                tp[x, y] = col

    # Keep only the primary connected body of each head (moves stray 1-8px edge specks cleanly to torso or clears)
    def keep_main_component(im: Image.Image) -> None:
        px = im.load()
        seen = [[False] * w for _ in range(h)]
        comps: list[list[tuple[int, int]]] = []
        for yy in range(h):
            for xx in range(w):
                if px[xx, yy][3] == 0 or seen[yy][xx]:
                    continue
                comp: list[tuple[int, int]] = []
                qq: deque[tuple[int, int]] = deque([(xx, yy)])
                seen[yy][xx] = True
                while qq:
                    cx, cy = qq.popleft()
                    comp.append((cx, cy))
                    for dx in (-1, 0, 1):
                        for dy in (-1, 0, 1):
                            if dx == 0 and dy == 0:
                                continue
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] and px[nx, ny][3] > 0:
                                seen[ny][nx] = True
                                qq.append((nx, ny))
                comps.append(comp)
        if len(comps) > 1:
            comps.sort(key=len, reverse=True)
            for small in comps[1:]:
                if len(small) < 25:
                    for sx, sy in small:
                        px[sx, sy] = (0, 0, 0, 0)

    keep_main_component(head_l)
    keep_main_component(head_c)
    keep_main_component(head_r)

    # Compute exact bounding boxes & true visual skull centers (weighted toward upper skull/eyes for [Q] LOCK!)
    def head_stats(im: Image.Image, pivot_norm: tuple[float, float], lock_norm: tuple[float, float]) -> dict:
        bb = im.getbbox() or (0, 0, w, h)
        return {
            "bbox": list(bb),
            "center_norm": [round(lock_norm[0], 4), round(lock_norm[1], 4)],
            "pivot_norm": [round(pivot_norm[0], 4), round(pivot_norm[1], 4)],
        }

    meta = {
        "canvas_size": [w, h],
        "heads": {
            # Left skull center around (26, 61); neck collar pivot around (60, 68)
            "left": head_stats(head_l, (60.0 / w, 68.0 / h), (26.0 / w, 61.0 / h)),
            # Center crowned dragon skull center around (74, 34); neck base pivot around (77, 72)
            "center": head_stats(head_c, (77.0 / w, 72.0 / h), (74.0 / w, 34.0 / h)),
            # Right storm raptor skull center around (121, 41); neck base pivot around (114, 74)
            "right": head_stats(head_r, (114.0 / w, 74.0 / h), (121.0 / w, 41.0 / h)),
        },
    }
    return torso, {"left": head_l, "center": head_c, "right": head_r}, meta


def main() -> None:
    OUT_BATTLE.mkdir(parents=True, exist_ok=True)
    OUT_CHECK.mkdir(parents=True, exist_ok=True)

    raw = Image.open(SRC_PATH)
    clean = remove_white_bg_zero_halo(raw)
    full_160 = trim_and_fit_canvas(clean, TARGET_SIZE)

    # Save full isolated 3-headed kaiju sprite
    full_160.save(OUT_BATTLE / "apex_fossil_triad.png")

    # Save crisp 3x nearest-neighbor (480x480) showcase for _visual_check/33a_apex_fossil_triad_sprite.png
    showcase = full_160.resize((TARGET_SIZE * 3, TARGET_SIZE * 3), Image.Resampling.NEAREST)
    showcase.save(OUT_CHECK / "33a_apex_fossil_triad_sprite.png")

    # Segment into torso + 3 aligned head sub-sprites
    torso, heads, meta = segment_kaiju_parts(full_160)
    torso.save(OUT_BATTLE / "apex_triad_colossal_body.png")
    heads["left"].save(OUT_BATTLE / "apex_triad_head_left.png")
    heads["center"].save(OUT_BATTLE / "apex_triad_head_center.png")
    heads["right"].save(OUT_BATTLE / "apex_triad_head_right.png")

    (OUT_BATTLE / "apex_triad_rig_meta.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")

    # Save quick debug contact sheet (torso | left | center | right) so we can visually inspect every cut!
    dbg = Image.new("RGBA", (TARGET_SIZE * 4, TARGET_SIZE), (26, 26, 34, 255))
    for i, im in enumerate([torso, heads["left"], heads["center"], heads["right"]]):
        dbg.paste(im, (i * TARGET_SIZE, 0), im)
    dbg.save(OUT_CHECK / "_debug_triad_parts_sheet.png")
    print("[APEX TRIAD] Processed & segmented 3-headed kaiju successfully:", json.dumps(meta))


if __name__ == "__main__":
    main()
