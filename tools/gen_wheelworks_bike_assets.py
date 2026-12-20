"""
Generate crisp Gen 5 (Pokemon BW2 x Octopath Traveler HD-2D) pixel art assets
for the Basalt Wheelworks Paleo-Bike Quest (MISSION_PALEO_BIKE):
  1. assets/characters/bw2/master_cog_walk.png     (320x320, 4x4 walk sheet matching ranger_walk.png)
  2. assets/characters/bw2/portraits/master_cog_portrait.png (96x96 crisp tinkerer dialogue portrait)
  3. assets/props/paleo_bike_display.png           (64x48 parked Amber-Drive Paleo-Bike on wooden stand)
  4. assets/props/syndicate_sprocket_crate.png     (48x48 stolen Syndicate crate with golden Sprocket)
"""
from pathlib import Path
from PIL import Image, ImageDraw
import math

ROOT = Path(r"D:\Amber Epoch\amber_epoch_bw2_godot")


def add_1px_dark_outline(img: Image.Image, outline_rgba=(28, 22, 24, 255)) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] >= 180:
                continue
            touch = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] >= 180:
                    touch = True
                    break
            if touch:
                dst[x, y] = outline_rgba
    return out


def gen_master_cog_walk(out_path: Path) -> None:
    """
    Build Master Cog's 320x320 4x4 walk sheet matching exact BW2 proportions of ranger_walk.png:
    - Leather aviator/workshop cap with bright brass & cyan-lensed tinkerer goggles perched on front
    - Warm weathered leather workshop apron + ochre/amber tunic + brass tool buckle
    - Salt-and-pepper warm beard & friendly energetic expression
    """
    base_path = ROOT / "assets/characters/bw2/ranger_walk.png"
    base = Image.open(base_path).convert("RGBA")
    w, h = base.size  # 320x320 -> 80x80 cells
    out = base.copy()
    px = out.load()

    # Palette remap: crimson ranger jacket -> warm workshop cognac-amber coat;
    # charcoal beanie -> rich workshop leather cap; preserve warm natural chestnut beard (ZERO olive tint!)
    for y in range(h):
        cy = y % 80
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 180:
                px[x, y] = (0, 0, 0, 0)
                continue
            # Dark beanie (top head y in 2..25): shift cool slate -> rich workshop leather brown
            if cy <= 25 and abs(r - g) < 18 and abs(g - b) < 22 and 42 <= r <= 125:
                px[x, y] = (min(255, int(r * 1.22 + 12)), min(255, int(g * 0.88 + 6)), max(0, int(b * 0.58)), 255)
            # Beard area (cy 26..42): keep rich natural chestnut beard (no diagonal striping)
            elif 26 <= cy <= 42 and r > 90 and (r - b) > 35 and g < r * 0.78:
                px[x, y] = (min(255, int(r * 0.96)), min(255, int(g * 0.96)), min(255, int(b * 1.02)), 255)
            # Jacket crimson tones (cy >= 43 strictly torso/sleeves) -> warm cognac-amber workshop coat
            elif cy >= 43 and r > 95 and r > g * 1.40 and r > b * 1.40:
                nr = min(255, int(r * 1.12))
                ng = min(255, int(r * 0.62 + g * 0.25))
                nb = min(255, int(b * 0.72 + 10))
                px[x, y] = (nr, ng, nb, 255)

    # Stamp crisp brass tinkerer goggles (40x40 logical -> 2px blocks inside 80x80 cell) on every cell!
    draw = ImageDraw.Draw(out)
    brass_dk = (92, 58, 22, 255)
    brass_md = (196, 146, 52, 255)
    brass_hi = (248, 218, 118, 255)
    lens_dk = (48, 138, 168, 255)
    lens_hi = (162, 238, 252, 255)
    strap_c = (64, 40, 24, 255)

    for row in range(4):
        for col in range(4):
            ox = col * 80
            oy = row * 80
            bob = 2 if (col in (1, 3)) else 0
            if row == 0:
                # Facing DOWN: twin brass goggles perched across forehead strap!
                gy = oy + 14 + bob
                draw.rectangle([ox + 22, gy + 2, ox + 57, gy + 7], fill=strap_c)
                for gx in (ox + 25, ox + 42):
                    draw.rectangle([gx, gy, gx + 12, gy + 10], fill=brass_dk)
                    draw.rectangle([gx + 2, gy + 2, gx + 10, gy + 8], fill=brass_md)
                    draw.rectangle([gx + 4, gy + 3, gx + 8, gy + 7], fill=lens_dk)
                    draw.rectangle([gx + 4, gy + 3, gx + 6, gy + 5], fill=lens_hi)
                    draw.rectangle([gx + 2, gy + 1, gx + 10, gy + 2], fill=brass_hi)
                # Center nose bridge
                draw.rectangle([ox + 37, gy + 3, ox + 42, gy + 6], fill=brass_hi)
                # Leather apron front bib + brass sprocket clasp on chest
                draw.rectangle([ox + 32, oy + 46 + bob, ox + 47, oy + 62 + bob], fill=(96, 62, 38, 255))
                draw.rectangle([ox + 34, oy + 48 + bob, ox + 45, oy + 60 + bob], fill=(128, 84, 52, 255))
                draw.rectangle([ox + 37, oy + 50 + bob, ox + 42, oy + 55 + bob], fill=brass_hi)
            elif row == 1:
                # Facing LEFT: goggle lens on left forehead + strap wrapping right
                gy = oy + 15 + bob
                draw.rectangle([ox + 22, gy + 2, ox + 55, gy + 7], fill=strap_c)
                gx = ox + 22
                draw.rectangle([gx, gy, gx + 11, gy + 10], fill=brass_dk)
                draw.rectangle([gx + 2, gy + 2, gx + 9, gy + 8], fill=brass_md)
                draw.rectangle([gx + 3, gy + 3, gx + 7, gy + 7], fill=lens_dk)
                draw.rectangle([gx + 3, gy + 3, gx + 5, gy + 5], fill=lens_hi)
            elif row == 2:
                # Facing RIGHT: goggle lens on right forehead + strap wrapping left
                gy = oy + 15 + bob
                draw.rectangle([ox + 24, gy + 2, ox + 57, gy + 7], fill=strap_c)
                gx = ox + 46
                draw.rectangle([gx, gy, gx + 11, gy + 10], fill=brass_dk)
                draw.rectangle([gx + 2, gy + 2, gx + 9, gy + 8], fill=brass_md)
                draw.rectangle([gx + 4, gy + 3, gx + 8, gy + 7], fill=lens_dk)
                draw.rectangle([gx + 5, gy + 3, gx + 7, gy + 5], fill=lens_hi)
            elif row == 3:
                # Facing UP: leather goggle strap across back of cap + brass buckle!
                gy = oy + 16 + bob
                draw.rectangle([ox + 23, gy + 1, ox + 56, gy + 6], fill=strap_c)
                draw.rectangle([ox + 36, gy, ox + 43, gy + 7], fill=brass_md)
                draw.rectangle([ox + 38, gy + 2, ox + 41, gy + 5], fill=brass_hi)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_path)
    print(f"[ART] Generated {out_path} ({out.size[0]}x{out.size[1]})")


def gen_master_cog_portrait(out_path: Path) -> None:
    """
    Crisp 96x96 (drawn at 32x32 pixel grid and nearest-upscaled 3x) Gen 5 dialogue portrait
    of Master Cog: weathered leather cap, gleaming brass goggles, warm beard, energetic grin,
    amber-ochre workshop coat & brass sprocket badge against a warm Basalt Wheelworks backdrop.
    """
    lw, lh = 32, 32
    img = Image.new("RGBA", (lw, lh), (24, 22, 30, 255))
    d = ImageDraw.Draw(img)

    # Warm Wheelworks forge-amber background gradient + faint gear silhouette
    for y in range(lh):
        t = y / (lh - 1)
        r = int(42 + t * 24)
        g = int(32 + t * 14)
        b = int(30 + t * 8)
        d.line([(0, y), (lw - 1, y)], fill=(r, g, b, 255))

    # Subtle golden gear halo in upper corners
    gear_bg = (88, 62, 32, 255)
    d.ellipse([20, -4, 35, 11], outline=gear_bg, width=2)
    d.ellipse([-4, 1, 9, 14], outline=gear_bg, width=1)

    outline = (26, 18, 20, 255)
    skin_hi = (244, 204, 168, 255)
    skin_md = (224, 174, 134, 255)
    skin_sh = (182, 128, 92, 255)
    cap_dk = (74, 46, 30, 255)
    cap_md = (116, 74, 46, 255)
    cap_hi = (152, 102, 66, 255)
    brass_dk = (112, 72, 24, 255)
    brass_md = (212, 158, 56, 255)
    brass_hi = (255, 226, 124, 255)
    lens_dk = (44, 142, 178, 255)
    lens_hi = (168, 244, 255, 255)
    beard_dk = (112, 74, 46, 255)
    beard_md = (158, 108, 68, 255)
    beard_sv = (214, 198, 176, 255)
    coat_md = (196, 122, 42, 255)
    coat_hi = (232, 162, 68, 255)
    apron_md = (112, 74, 48, 255)
    apron_dk = (76, 48, 30, 255)

    # Shoulders & workshop coat + leather apron
    d.polygon([(4, 31), (6, 23), (25, 23), (27, 31)], fill=coat_md, outline=outline)
    d.rectangle([8, 24, 23, 31], fill=coat_hi)
    # Leather apron bib & straps
    d.rectangle([11, 24, 20, 31], fill=apron_md, outline=apron_dk)
    d.line([(11, 23), (11, 31)], fill=apron_dk)
    d.line([(20, 23), (20, 31)], fill=apron_dk)
    # Golden sprocket badge on apron
    d.rectangle([14, 26, 17, 29], fill=brass_hi, outline=brass_dk)

    # Neck
    d.rectangle([13, 20, 18, 24], fill=skin_sh)

    # Head & ears
    d.rectangle([8, 13, 10, 17], fill=skin_md, outline=outline)
    d.rectangle([21, 13, 23, 17], fill=skin_md, outline=outline)
    d.rounded_rectangle([9, 8, 22, 22], radius=3, fill=skin_md, outline=outline)
    d.rectangle([11, 10, 20, 17], fill=skin_hi)

    # Expressive bushy brows, eyes & cheerful grin
    d.line([(11, 12), (14, 12)], fill=beard_dk)
    d.line([(17, 12), (20, 12)], fill=beard_dk)
    d.rectangle([12, 13, 13, 15], fill=outline)
    d.rectangle([18, 13, 19, 15], fill=outline)
    img.putpixel((12, 13), (255, 255, 255, 255))
    img.putpixel((18, 13), (255, 255, 255, 255))
    # Nose highlight
    d.rectangle([15, 14, 16, 16], fill=skin_sh)

    # Warm salt-and-pepper tinkerer beard & mustache + friendly grin
    d.polygon([(9, 16), (22, 16), (21, 22), (16, 24), (10, 22)], fill=beard_md, outline=outline)
    d.line([(11, 17), (20, 17)], fill=beard_dk)
    d.line([(13, 18), (18, 18)], fill=(252, 246, 236, 255))  # bright confident grin!
    for gx, gy in [(11, 20), (14, 21), (18, 20), (20, 19), (15, 22)]:
        img.putpixel((gx, gy), beard_sv)

    # Leather aviator/workshop cap
    d.rounded_rectangle([8, 3, 23, 11], radius=3, fill=cap_md, outline=outline)
    d.line([(10, 4), (21, 4)], fill=cap_hi)
    d.line([(9, 10), (22, 10)], fill=cap_dk)

    # Gleaming brass goggles resting across cap forehead!
    d.line([(8, 8), (23, 8)], fill=(54, 34, 20, 255))
    for gx in (9, 17):
        d.rectangle([gx, 6, gx + 5, 10], fill=brass_md, outline=brass_dk)
        d.rectangle([gx + 1, 7, gx + 4, 9], fill=lens_dk)
        img.putpixel((gx + 1, 7), lens_hi)
        img.putpixel((gx + 2, 7), lens_hi)
        img.putpixel((gx + 1, 6), brass_hi)
        img.putpixel((gx + 4, 6), brass_hi)
    d.line([(15, 8), (16, 8)], fill=brass_hi)

    # Upscale 3x with NEAREST -> crisp 96x96 portrait!
    final = img.resize((96, 96), Image.NEAREST)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path)
    print(f"[ART] Generated {out_path} ({final.size[0]}x{final.size[1]})")


def gen_paleo_bike_display(out_path: Path) -> None:
    """
    96x64 (authored at 48x32, nearest-upscaled 2x) sleek parked Amber-Drive Paleo-Bike display prop
    on a rustic Basalt Wheelworks wooden stand:
    - True open-triangle bicycle silhouette matching player_female_bike.png (crimson-bronze diamond
      frame, golden curved fenders, dark knobby tires with crisp spokes, stitched saddle, brass
      handlebars, headlamp, and gleaming golden Amber-Drive Sprocket gear at the crank hub!).
    """
    lw, lh = 48, 32
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    tire_dk = (30, 32, 42, 255)
    tire_md = (64, 70, 86, 255)
    rim_hi = (178, 190, 206, 255)
    spoke_hi = (228, 236, 246, 255)
    frame_dk = (140, 32, 26, 255)
    frame_md = (214, 54, 40, 255)
    frame_hi = (246, 104, 70, 255)
    gold_dk = (146, 94, 24, 255)
    gold_md = (232, 170, 44, 255)
    gold_hi = (255, 228, 122, 255)
    seat_dk = (74, 42, 24, 255)
    seat_hi = (132, 80, 46, 255)
    wood_dk = (72, 44, 24, 255)
    wood_md = (126, 80, 44, 255)
    wood_hi = (168, 112, 66, 255)

    # 1. Rustic timber display base rail & rear wheel cradle stand (bottom y=27..30)
    d.rectangle([6, 28, 41, 30], fill=wood_md)
    d.line([(6, 28), (41, 28)], fill=wood_hi)
    d.line([(6, 30), (41, 30)], fill=wood_dk)
    # Rear upright cradle holding rear axle
    d.line([(35, 21), (38, 28)], fill=wood_dk, width=2)
    d.line([(35, 21), (37, 28)], fill=wood_md, width=1)
    # Front wheel chock
    d.rectangle([8, 26, 14, 28], fill=wood_dk)
    d.line([(9, 26), (13, 26)], fill=wood_md)

    # 2. Front Wheel (left: cx=11, cy=21, r=7) & Rear Wheel (right: cx=36, cy=21, r=7)
    # Open center air between spokes & wide 25px wheelbase so the diamond frame reads super cleanly!
    for cx in (11, 36):
        cy = 21
        d.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], outline=tire_dk, width=2)
        d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], outline=tire_md, width=1)
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], outline=rim_hi, width=1)
        # Clean radial spokes (open interior!)
        d.line([(cx - 4, cy), (cx + 4, cy)], fill=spoke_hi, width=1)
        d.line([(cx, cy - 4), (cx, cy + 4)], fill=spoke_hi, width=1)
        d.line([(cx - 3, cy - 3), (cx + 3, cy + 3)], fill=rim_hi, width=1)
        d.line([(cx - 3, cy + 3), (cx + 3, cy - 3)], fill=rim_hi, width=1)
        # Brass wheel hub
        d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=gold_md)
        img.putpixel((cx, cy), gold_hi)
        # Signature golden mudguard fender hugging upper tire arc!
        d.arc([cx - 8, cy - 8, cx + 8, cy + 8], start=205, end=335, fill=gold_dk, width=2)
        d.arc([cx - 8, cy - 9, cx + 8, cy + 7], start=210, end=330, fill=gold_hi, width=1)

    # 3. Chain line from crank sprocket (24, 21) to rear axle (36, 21)
    d.line([(24, 19), (36, 20)], fill=tire_md, width=1)
    d.line([(24, 23), (36, 22)], fill=tire_dk, width=1)

    # 4. Crimson-Bronze Diamond Tubular Frame (crisp open interior!)
    # Front fork: headset (16, 10) -> front hub (11, 21)
    d.line([(16, 10), (11, 21)], fill=gold_md, width=2)
    d.line([(16, 10), (11, 20)], fill=gold_hi, width=1)
    # Top tube: headset (16, 11) -> seat cluster (29, 12)
    d.line([(16, 11), (29, 12)], fill=frame_md, width=2)
    d.line([(16, 11), (29, 11)], fill=frame_hi, width=1)
    # Down tube: headset (16, 12) -> crank hub (24, 21)
    d.line([(16, 12), (24, 21)], fill=frame_dk, width=2)
    d.line([(17, 12), (24, 20)], fill=frame_md, width=1)
    # Seat tube: seat post (30, 9) -> crank hub (24, 21)
    d.line([(30, 9), (24, 21)], fill=frame_md, width=2)
    d.line([(30, 9), (25, 20)], fill=frame_hi, width=1)
    # Seat stays & chain stays to rear hub (36, 21)
    d.line([(29, 12), (36, 21)], fill=frame_md, width=1)
    d.line([(24, 21), (36, 21)], fill=frame_dk, width=2)

    # 5. Gleaming Golden AMBER-DRIVE SPROCKET crankset (24, 21) + pedal arm
    d.ellipse([21, 18, 27, 24], fill=gold_dk)
    d.ellipse([22, 19, 26, 23], fill=gold_md)
    d.rectangle([23, 20, 25, 22], fill=gold_hi)
    for sx, sy in [(24, 17), (24, 25), (20, 21), (28, 21)]:
        img.putpixel((sx, sy), gold_hi)
    # Crank arm + pedal
    d.line([(24, 21), (22, 25)], fill=rim_hi, width=1)
    d.rectangle([20, 25, 23, 26], fill=tire_dk)

    # 6. Swept Brass Handlebars, Glowing Amber Headlamp, & Stitched Leather Saddle
    d.line([(16, 10), (17, 6)], fill=rim_hi, width=2)
    d.line([(14, 6), (20, 6)], fill=tire_dk, width=2)
    d.line([(15, 5), (19, 5)], fill=spoke_hi, width=1)
    # Amber headlamp mounted on front stem
    d.rectangle([12, 8, 15, 10], fill=gold_md)
    d.rectangle([12, 8, 13, 9], fill=gold_hi)
    # Stitched leather racing saddle
    d.rectangle([27, 7, 34, 9], fill=seat_dk)
    d.line([(28, 7), (33, 7)], fill=seat_hi)

    outlined = add_1px_dark_outline(img, (24, 18, 22, 255))
    final = outlined.resize((96, 64), Image.NEAREST)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path)
    print(f"[ART] Generated {out_path} ({final.size[0]}x{final.size[1]})")


def gen_syndicate_sprocket_crate(out_path: Path) -> None:
    """
    48x48 (authored at 24x24, nearest-upscaled 2x) dark obsidian-and-amber Syndicate loot crate
    pried slightly open with the gleaming golden Amber-Drive Sprocket sticking out the top!
    """
    lw, lh = 24, 24
    img = Image.new("RGBA", (lw, lh), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    obs_dk = (28, 30, 42, 255)
    obs_md = (48, 52, 68, 255)
    obs_hi = (74, 80, 102, 255)
    trim_dk = (118, 76, 24, 255)
    trim_md = (204, 142, 42, 255)
    trim_hi = (255, 218, 104, 255)
    amber_glow = (255, 162, 42, 255)

    # Crate body (3/4 perspective box)
    d.rectangle([3, 9, 20, 21], fill=obs_md)
    d.rectangle([4, 10, 19, 20], fill=obs_dk)
    # Top lid ajar
    d.polygon([(3, 9), (6, 5), (21, 5), (20, 9)], fill=obs_hi)
    d.polygon([(5, 8), (7, 6), (19, 6), (18, 8)], fill=(18, 18, 26, 255))

    # Diagonal metallic reinforcement bands & corner rivets
    d.rectangle([3, 9, 20, 10], fill=trim_md)
    d.rectangle([3, 20, 20, 21], fill=trim_dk)
    d.rectangle([3, 9, 4, 21], fill=trim_dk)
    d.rectangle([19, 9, 20, 21], fill=trim_dk)
    # Amber Syndicate diamond insignia on front face
    d.polygon([(11, 12), (14, 15), (11, 18), (8, 15)], fill=amber_glow)
    d.rectangle([11, 14, 12, 16], fill=trim_hi)

    # Gleaming golden AMBER-DRIVE SPROCKET peeking out of the pried-open crate!
    cx, cy = 12, 6
    d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=trim_dk)
    d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=trim_md)
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=trim_hi)
    d.ellipse([cx - 1, cy - 1, cx + 1, cy + 1], fill=(22, 20, 28, 255))
    for tx, ty in [(cx, cy - 5), (cx - 4, cy - 3), (cx + 4, cy - 3), (cx - 5, cy), (cx + 5, cy)]:
        if 0 <= tx < lw and 0 <= ty < lh:
            img.putpixel((tx, ty), trim_hi)

    outlined = add_1px_dark_outline(img, (20, 18, 24, 255))
    final = outlined.resize((48, 48), Image.NEAREST)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    final.save(out_path)
    print(f"[ART] Generated {out_path} ({final.size[0]}x{final.size[1]})")


if __name__ == "__main__":
    gen_master_cog_walk(ROOT / "assets/characters/bw2/master_cog_walk.png")
    gen_master_cog_portrait(ROOT / "assets/characters/bw2/portraits/master_cog_portrait.png")
    gen_paleo_bike_display(ROOT / "assets/props/paleo_bike_display.png")
    gen_syndicate_sprocket_crate(ROOT / "assets/props/syndicate_sprocket_crate.png")
    print("[ART] All Basalt Wheelworks Paleo-Bike Quest assets generated cleanly!")
