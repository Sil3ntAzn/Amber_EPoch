import os
from collections import deque
from pathlib import Path
from PIL import Image

PROJECT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")
BW2_DIR = PROJECT / "assets" / "characters" / "bw2"
PORTRAIT_DIR = BW2_DIR / "portraits" / "archetypes"
PORTRAIT_DIR.mkdir(parents=True, exist_ok=True)
SCRATCH_DIR = Path(r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\scratch")
SCRATCH_DIR.mkdir(parents=True, exist_ok=True)

WALK_SOURCES = {
    "paleo_tech_guy": (
        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\paleo_tech_amberbox_walk_sheet_final_1797637338299.jpg",
        BW2_DIR / "archetype_paleo_tech_guy_walk.png",
    ),
    "trial_guide": (
        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\trial_guide_walk_sheet_v3_1797637303303.jpg",
        BW2_DIR / "archetype_trial_guide_walk.png",
    ),
    "youngster": (
        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\youngster_bw2_spritesheet_1797637232167.jpg",
        BW2_DIR / "archetype_youngster_walk.png",
    ),
    "splicer_geek": (
        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\splicer_geek_walk_sheet_final_1797637290122.jpg",
        BW2_DIR / "archetype_splicer_geek_walk.png",
    ),
    "ruin_maniac": (
        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\ruin_maniac_bw2_spritesheet_v2_1797637251683.jpg",
        BW2_DIR / "archetype_ruin_maniac_walk.png",
    ),
    "reef_diver": (
        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\reef_diver_sprite_sheet_v2_1797637276629.jpg",
        BW2_DIR / "archetype_reef_diver_walk.png",
    ),
    "campfire_lorekeeper": (
        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\campfire_lorekeeper_spritesheet_1797637228528.jpg",
        BW2_DIR / "archetype_campfire_lorekeeper_walk.png",
    ),
    "team_talon_grunt": (
        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\team_talon_grunt_overworld_sheet_1797637232235.jpg",
        BW2_DIR / "syndicate_grunt_walk.png",
    ),
}

PORTRAIT_SOURCES = {
    "paleo_tech_guy": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\amberbox_guy_portraits_2x2_1797637260939.jpg",
    "trial_guide": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\trial_guide_expressions_1797637326480.jpg",
    "youngster": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\youngster_expression_sheet_v2_1797637281951.jpg",
    "splicer_geek": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\splicer_geek_expressions_2x2_1797637252697.jpg",
    "ruin_maniac": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\ruin_maniac_expressions_2x2_1797637255710.jpg",
    "reef_diver": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\swimmer_reef_diver_expressions_1797637257498.jpg",
    "campfire_lorekeeper": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\campfire_lorekeeper_expressions_1797637253509.jpg",
    "team_talon_grunt": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\team_talon_grunt_expressions_2x2_1797637253932.jpg",
}


def is_near_white(r: int, g: int, b: int, thresh: int = 232, sat_max: int = 28) -> bool:
    return r >= thresh and g >= thresh and b >= thresh and (max(r, g, b) - min(r, g, b)) <= sat_max


def remove_border_white_bg(img: Image.Image, thresh: int = 230, sat_max: int = 28) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    visited = [[False] * w for _ in range(h)]
    q = deque()

    def try_push(x: int, y: int):
        if 0 <= x < w and 0 <= y < h and not visited[y][x]:
            r, g, b, a = px[x, y]
            if a == 0 or is_near_white(r, g, b, thresh, sat_max):
                visited[y][x] = True
                q.append((x, y))

    for x in range(w):
        try_push(x, 0)
        try_push(x, h - 1)
    for y in range(h):
        try_push(0, y)
        try_push(w - 1, y)

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, a = px[nx, ny]
                if a == 0 or is_near_white(r, g, b, thresh, sat_max):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Defringe 1px bright JPEG halo adjacent to transparent background
    to_clear = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if is_near_white(r, g, b, 206, 34):
                adj_trans = False
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] == 0:
                        adj_trans = True
                        break
                if adj_trans:
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

    # Also remove tiny isolated speck islands (< 8 px)
    return rgba


def trim_alpha(img: Image.Image) -> Image.Image:
    bbox = img.getbbox()
    if not bbox:
        return img
    return img.crop(bbox)


def process_walk_sheet(arch_id: str, src_path: str, dst_path: Path):
    src = Image.open(src_path).convert("RGBA")
    w, h = src.size
    cell_w = w / 4.0
    cell_h = h / 4.0

    out = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
    # First clean every cell and compute median sprite height for uniform scaling across all 16 frames
    cells = []
    heights = []
    for row in range(4):
        for col in range(4):
            x0 = int(round(col * cell_w))
            y0 = int(round(row * cell_h))
            x1 = int(round((col + 1) * cell_w))
            y1 = int(round((row + 1) * cell_h))
            sub = src.crop((x0, y0, x1, y1))
            clean = remove_border_white_bg(sub, thresh=228, sat_max=30)
            trimmed = trim_alpha(clean)
            cells.append((row, col, trimmed))
            if trimmed.size[1] > 16:
                heights.append(trimmed.size[1])

    heights.sort()
    ref_h = heights[len(heights) // 2] if heights else 100
    target_h = 66.0 if arch_id != "youngster" else 62.0
    base_scale = target_h / max(1.0, float(ref_h))

    for row, col, trimmed in cells:
        tw, th = trimmed.size
        # Keep frame-to-frame scale uniform, clamped safely inside 74x74
        sc = min(base_scale, 72.0 / max(1.0, float(tw)), 74.0 / max(1.0, float(th)))
        nw = max(1, int(round(tw * sc)))
        nh = max(1, int(round(th * sc)))
        # Crisp pixel-art downscale: Box/Bilinear to 2x? No, NEAREST or LANCZOS + alpha snap!
        # Since AI source is 1024x1024 (~256px/cell) representing ~32-48px pixel art, LANCZOS->36px then NEAREST->72px gives razor-sharp 2px pixel blocks matching rival_vex_walk.png!
        px_w = max(1, int(round(nw / 2.0)))
        px_h = max(1, int(round(nh / 2.0)))
        small = trimmed.resize((px_w, px_h), Image.Resampling.BILINEAR)
        # Harden alpha to crisp 0/255 silhouette with zero fuzzy border
        spx = small.load()
        for sy in range(px_h):
            for sx in range(px_w):
                r, g, b, a = spx[sx, sy]
                if a < 138:
                    spx[sx, sy] = (0, 0, 0, 0)
                else:
                    spx[sx, sy] = (r, g, b, 255)
        crisp = small.resize((px_w * 2, px_h * 2), Image.Resampling.NEAREST)
        cw, ch = crisp.size
        ox = col * 80 + (80 - cw) // 2
        oy = row * 80 + (76 - ch)  # Exact bottom-aligned foot baseline at y=76!
        out.alpha_composite(crisp, (ox, max(row * 80, oy)))

    out.save(dst_path)
    print(f"[WALK] {arch_id} -> {dst_path} ({out.size})")
    return out


def process_portrait_sheet(arch_id: str, src_path: str):
    src = Image.open(src_path).convert("RGBA")
    w, h = src.size
    hw = w // 2
    hh = h // 2
    moods = [
        ("neutral", (0, 0, hw, hh)),
        ("happy", (hw, 0, w, hh)),
        ("surprised", (0, hh, hw, h)),
        ("angry", (hw, hh, w, h)),
    ]
    outs = {}
    for mood, box in moods:
        sub = src.crop(box)
        clean = remove_border_white_bg(sub, thresh=228, sat_max=30)
        trimmed = trim_alpha(clean)
        tw, th = trimmed.size
        # Downsample cleanly to crisp 48x48 pixel-art grid then 2x NEAREST -> 96x96 (matches vex_portrait.png 96x96 crisp 1px/2px pixel art!)
        # Wait: vex_portrait.png is native 96x96 pixel grid (~1px outlines), let's sample cleanly at 90x90 max inside 96x96 bottom-aligned!
        max_dim = 92.0
        sc = min(max_dim / max(1.0, float(tw)), max_dim / max(1.0, float(th)))
        nw = max(1, int(round(tw * sc)))
        nh = max(1, int(round(th * sc)))
        # Snap at 64px pixel grid? Actually let's check: 64->96 blurs grid, whereas 96 native (1:1) with crisp alpha threshold looks super sharp at 40-46px dialogue frame and 96px showcase!
        resized = trimmed.resize((nw, nh), Image.Resampling.LANCZOS)
        rpx = resized.load()
        for ry in range(nh):
            for rx in range(nw):
                r, g, b, a = rpx[rx, ry]
                if a < 145:
                    rpx[rx, ry] = (0, 0, 0, 0)
                else:
                    rpx[rx, ry] = (r, g, b, 255)
        canvas = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        ox = (96 - nw) // 2
        oy = 96 - nh  # Bottom-aligned bust sitting cleanly on frame bottom!
        canvas.alpha_composite(resized, (ox, max(0, oy)))
        dst = PORTRAIT_DIR / f"{arch_id}_{mood}.png"
        canvas.save(dst)
        outs[mood] = canvas
        print(f"[PORTRAIT] {arch_id}_{mood} -> {dst} ({canvas.size})")
    return outs


def main():
    # Process all 8 walk sheets & 32 portraits
    walks = {}
    portraits = {}
    for arch_id, (src, dst) in WALK_SOURCES.items():
        walks[arch_id] = process_walk_sheet(arch_id, src, dst)
    for arch_id, src in PORTRAIT_SOURCES.items():
        portraits[arch_id] = process_portrait_sheet(arch_id, src)

    # Build quick QA contact sheet (8 rows: Walk Down/Left/Right/Up idle + Neutral/Happy/Surprised/Angry)
    sheet = Image.new("RGBA", (8 * 96 + 24, 8 * 100 + 24), (26, 27, 32, 255))
    for i, arch_id in enumerate(WALK_SOURCES.keys()):
        y = 12 + i * 100
        wk = walks[arch_id]
        for r in range(4):
            frame = wk.crop((0, r * 80, 80, (r + 1) * 80))
            sheet.alpha_composite(frame, (12 + r * 96 + 8, y + 10))
        for j, m in enumerate(["neutral", "happy", "surprised", "angry"]):
            sheet.alpha_composite(portraits[arch_id][m], (12 + (4 + j) * 96, y + 2))
    contact_path = SCRATCH_DIR / "archetypes_contact_sheet.png"
    sheet.save(contact_path)
    print(f"[CONTACT] Saved QA contact sheet -> {contact_path}")


if __name__ == "__main__":
    main()
