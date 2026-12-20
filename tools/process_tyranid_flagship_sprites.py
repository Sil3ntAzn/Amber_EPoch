"""Post-process the 7 Nano Banana Gen 5 pixel-art flagship Tyranid boss renders into
crisp 128x128 transparent RGBA Leviathan PNGs + Hive Fleet Behemoth _shiny.png cutouts
inside res://assets/pokemon/tyranids/.

Behemoth palette mapping preserves exact pixel luminance & dark 1px outlines while swapping:
  - Royal-violet / magenta carapace -> Deep Blood Crimson (#5A0A14 / #B81D2C / #E83C4C)
  - Pale ivory / bone exoskeleton   -> Obsidian-Black (#14121B / #262234 / #403B54)
  - Crimson claws & sabres          -> Molten Gold (#B87C18 / #FFE066)
  - Cyan / orange / amber bio-vents -> Vivid Bio-Emerald & Gold (#3CE896 / #FFD166)
"""

import colorsys
from collections import deque
from pathlib import Path
from PIL import Image

OUT_DIR = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot\assets\pokemon\tyranids")
OUT_DIR.mkdir(parents=True, exist_ok=True)

SOURCES = {
    "swarmlord":        r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\swarmlord_gen5_sprite_1797766498041.jpg",
    "norn_emissary":    r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\norn_emissary_gen5_sprite_1797766468701.jpg",
    "screamer_killer":  r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\screamer_killer_gen5_sprite_1797766459417.jpg",
    "harridan":         r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\harridan_gen5_sprite_1797766466522.jpg",
    "norn_assimilator": r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\norn_assimilator_sprite_1797766562975.jpg",
    "hierotitan":       r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\hierotitan_sprite_v2_1797766592096.jpg",
    "old_one_eye":      r"C:\Users\hermb\.gemini\antigravity\brain\227908f9-bef2-4cf4-9652-f324d9d72630\old_one_eye_gen5_sprite_v2_1797766596863.jpg",
}


def remove_white_bg_floodfill(im: Image.Image, thresh: int = 232) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    pix = rgba.load()
    visited = [[False] * w for _ in range(h)]
    q = deque()

    def is_bg(r, g, b):
        # High brightness & low saturation (near-white JPEG background)
        mx = max(r, g, b)
        mn = min(r, g, b)
        return mn >= thresh or (mx >= 238 and (mx - mn) <= 22)

    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = pix[x, y]
            if is_bg(r, g, b) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b, _ = pix[x, y]
            if is_bg(r, g, b) and not visited[y][x]:
                visited[y][x] = True
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        pix[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, _ = pix[nx, ny]
                if is_bg(r, g, b):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Defringe 1px near-white halo adjacent to transparent background
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = pix[x, y]
            if a == 0:
                continue
            if min(r, g, b) >= 212 and (max(r, g, b) - min(r, g, b)) <= 24:
                has_trans = any(pix[x + dx, y + dy][3] == 0 for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
                if has_trans:
                    pix[x, y] = (0, 0, 0, 0)

    return rgba


def fit_to_canvas(rgba: Image.Image, size: int = 128, pad: int = 4) -> Image.Image:
    bbox = rgba.getbbox()
    if bbox is None:
        return rgba.resize((size, size), Image.NEAREST)
    cropped = rgba.crop(bbox)
    cw, ch = cropped.size
    max_dim = size - pad * 2
    scale = min(max_dim / cw, max_dim / ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    # Crisp nearest-neighbor downscale to preserve clean pixel-art clusters
    resized = cropped.resize((nw, nh), Image.NEAREST)
    # Crisp binary alpha threshold (no blurry anti-aliased alpha fringe)
    p = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = p[x, y]
            p[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    ox = (size - nw) // 2
    oy = size - pad - nh  # Bottom-anchored so feet touch arena floor!
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def remap_to_behemoth(leviathan: Image.Image) -> Image.Image:
    """Remap Hive Fleet Leviathan (ivory/purple/crimson) -> Hive Fleet Behemoth (obsidian/crimson/emerald-gold)."""
    out = leviathan.copy()
    w, h = out.size
    pix = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = pix[x, y]
            if a == 0:
                continue
            h_f, s_f, v_f = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            # Keep crisp dark 1px outlines pitch-obsidian
            if v_f < 0.22:
                pix[x, y] = (int(r * 0.72), int(g * 0.68), int(b * 0.80), 255)
                continue

            # 1. Purple / Violet / Magenta Carapace & Wings (hue 0.68..0.94, sat >= 0.20)
            #    -> Deep Hive Fleet Behemoth Crimson (#5A0A14 .. #E83C4C)
            if (0.66 <= h_f <= 0.95) and s_f >= 0.18:
                nr, ng, nb = colorsys.hsv_to_rgb(0.985, min(1.0, s_f * 1.18 + 0.16), min(0.95, v_f * 1.06))
                pix[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), 255)
            # 2. Cyan / Emerald / Bright Bio-Energy (hue 0.30..0.64)
            #    -> Luminous Bio-Emerald / Gold (#3CE896 / #FFD166)
            elif (0.28 <= h_f <= 0.64) and s_f >= 0.25:
                nr, ng, nb = colorsys.hsv_to_rgb(0.41, min(1.0, s_f * 1.08), min(1.0, v_f * 1.04))
                pix[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), 255)
            # 3. Red / Crimson / Orange Claws, Sabres & Glowing Bio-Plasma (hue <= 0.11 or >= 0.95, sat >= 0.38)
            #    -> Molten Behemoth Gold & Bio-Amber!
            elif (h_f <= 0.11 or h_f >= 0.95) and s_f >= 0.36:
                nr, ng, nb = colorsys.hsv_to_rgb(0.125, min(1.0, s_f * 0.95), min(1.0, v_f * 1.08))
                pix[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), 255)
            # 4. Pale Ivory / Bone Exoskeleton (low sat warm neutral)
            #    -> Obsidian-Black Skin with slate-indigo specular highlights!
            else:
                lum = v_f
                obs_r = int(16 + lum * 46)
                obs_g = int(14 + lum * 42)
                obs_b = int(24 + lum * 58)
                pix[x, y] = (min(255, obs_r), min(255, obs_g), min(255, obs_b), 255)
    return out


def main():
    for sid, src in SOURCES.items():
        p = Path(src)
        if not p.exists():
            print(f"WARN: Missing source for {sid}: {src}")
            continue
        im = Image.open(p)
        clean = remove_white_bg_floodfill(im)
        base_128 = fit_to_canvas(clean, 128, pad=4)
        shiny_128 = remap_to_behemoth(base_128)
        base_128.save(OUT_DIR / f"{sid}.png")
        shiny_128.save(OUT_DIR / f"{sid}_shiny.png")
        print(f"OK: {sid}.png + {sid}_shiny.png (128x128 lossless transparent cutouts)")


if __name__ == "__main__":
    main()
