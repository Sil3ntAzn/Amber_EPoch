"""
Generate crisp TEXTURE_FILTER_NEAREST pixel-art assets for the 4 landmark buildings:
  1. Professor Von Valencius's Amber-Fossil Lab
  2. Basalt Wheelworks (Kinetic Tinkerer's Garage)
  3. Battle Dojo & Training Hall
  4. Trading Post / Tech-Mart & 2F Guild Lounge

All sprites use unified warm Octopath Traveler x Pokemon BW2/SV palettes,
crisp 1px dark-tinted outlines, zero anti-aliasing halos, and soft floor contrast.
"""
import math
import os
from PIL import Image, ImageDraw

ROOT = r"D:\Amber Epoch\amber_epoch_bw2_godot\assets"
PROPS_DIR = os.path.join(ROOT, "props")
INTERIORS_DIR = os.path.join(ROOT, "interiors")
os.makedirs(PROPS_DIR, exist_ok=True)
os.makedirs(INTERIORS_DIR, exist_ok=True)


def add_outline(img: Image.Image, outline_rgba=(30, 22, 16, 255)) -> Image.Image:
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                hit = False
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 180:
                        hit = True
                        break
                if hit:
                    dst[x, y] = outline_rgba
    return out


def make_lab_sunset_window():
    """48x48 warm golden-hour timber-mullioned arched conservatory window (never flat white!)."""
    w, h = 48, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    frame_dk = (52, 34, 20, 255)
    frame_md = (84, 54, 32, 255)
    frame_hi = (118, 80, 46, 255)
    brass = (196, 152, 68, 255)
    for y in range(h):
        t = y / float(h - 1)
        # Warm golden-amber sunset sky gradient (never blown white!)
        r = int(232 + 18 * (1.0 - t))
        g = int(146 + 68 * (1.0 - t))
        b = int(76 + 52 * (1.0 - t))
        for x in range(w):
            if x < 3 or x >= w - 3 or y < 3 or y >= h - 3:
                px[x, y] = frame_dk if (x in (0, w - 1) or y in (0, h - 1)) else frame_md
            elif x == 3 or x == w - 4 or y == 3 or y == h - 4:
                px[x, y] = frame_hi
            elif abs(x - w // 2) <= 1 or abs(y - h // 2) <= 1 or y == 15:
                px[x, y] = frame_dk if (x == w // 2 or y == h // 2) else frame_md
            else:
                # Subtle distant volcanic ridge silhouette near bottom panes
                ridge_y = 35 + int(math.sin(x * 0.18) * 2.5 + math.cos(x * 0.34) * 1.5)
                if y >= ridge_y:
                    px[x, y] = (176, 114, 72, 255)
                else:
                    # Soft diagonal sunlight shimmer streak
                    shimmer = 10 if (abs((x - y) % 19) <= 1) else 0
                    px[x, y] = (min(252, r + shimmer), min(226, g + shimmer), min(158, b + shimmer), 255)
    # Brass corner rivets
    for cx, cy in ((2, 2), (w - 3, 2), (2, h - 3), (w - 3, h - 3)):
        px[cx, cy] = brass
    img.save(os.path.join(INTERIORS_DIR, "lab_sunset_window.png"))


def make_lab_amber_showcase_fossil():
    """48x64 towering glowing Amber-Encased Mesozoic Fossil inside a walnut-and-brass glass vitrine."""
    w, h = 48, 64
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Carved oak & brass pedestal base (y=48..62)
    d.rectangle([8, 49, 39, 61], fill=(82, 52, 30, 255))
    d.rectangle([6, 58, 41, 62], fill=(56, 35, 20, 255))
    d.rectangle([9, 47, 38, 50], fill=(198, 152, 66, 255))
    d.rectangle([16, 52, 31, 56], fill=(214, 170, 78, 255))  # brass nameplate
    # Glass vitrine dome & brass corner pillars (y=6..47)
    d.rectangle([10, 8, 37, 46], fill=(104, 154, 166, 110))
    d.rectangle([9, 6, 38, 9], fill=(196, 150, 64, 255))
    d.rectangle([13, 3, 34, 6], fill=(78, 48, 28, 255))
    for px_col in (10, 37):
        d.line([(px_col, 9), (px_col, 46)], fill=(184, 140, 62, 255))
    # Glowing hexagonal amber monolith floating inside vitrine!
    poly = [(24, 11), (33, 19), (32, 38), (24, 44), (16, 38), (15, 19)]
    d.polygon(poly, fill=(238, 146, 32, 245))
    poly_in = [(24, 14), (30, 21), (29, 36), (24, 41), (19, 36), (18, 21)]
    d.polygon(poly_in, fill=(252, 192, 68, 250))
    # Encased spiral ammonite / prehistoric raptor claw silhouette inside amber!
    d.ellipse([19, 21, 29, 32], fill=(116, 54, 16, 255))
    d.ellipse([21, 23, 27, 29], fill=(166, 86, 24, 255))
    d.ellipse([23, 25, 26, 28], fill=(252, 214, 108, 255))
    # Specular glass sheen streak
    d.line([(13, 12), (13, 42)], fill=(255, 248, 224, 150))
    d.line([(14, 12), (14, 26)], fill=(255, 248, 224, 90))
    img = add_outline(img, (34, 22, 14, 255))
    img.save(os.path.join(INTERIORS_DIR, "lab_amber_showcase_fossil.png"))


def make_lab_paleo_chart():
    """64x44 framed Evolutionary & Tri-Era Paleodex wall chart."""
    w, h = 64, 44
    img = Image.new("RGBA", (w, h), (46, 30, 18, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, w - 3, h - 3], fill=(92, 60, 34, 255))
    d.rectangle([4, 4, w - 5, h - 5], fill=(234, 222, 194, 255))
    # Three Era color bands (Triassic amber, Jurassic emerald, Cretaceous cobalt)
    d.rectangle([7, 7, 22, 13], fill=(214, 126, 46, 255))
    d.rectangle([24, 7, 39, 13], fill=(74, 146, 84, 255))
    d.rectangle([41, 7, 56, 13], fill=(64, 118, 168, 255))
    # Evolutionary branching tree diagram
    d.line([(14, 15), (14, 24), (31, 24), (31, 15)], fill=(78, 54, 34, 255))
    d.line([(31, 24), (48, 24), (48, 15)], fill=(78, 54, 34, 255))
    d.line([(31, 24), (31, 34)], fill=(78, 54, 34, 255))
    # Mini silhouette nodes (Kindlony, Finnyx, Cycylo, Apex Crown)
    d.ellipse([10, 26, 18, 34], fill=(208, 86, 46, 255))
    d.ellipse([27, 30, 35, 38], fill=(228, 170, 52, 255))
    d.ellipse([44, 26, 52, 34], fill=(68, 148, 174, 255))
    # Fine handwritten annotation lines
    for y in (17, 20):
        d.line([(16, y), (22, y)], fill=(120, 96, 72, 255))
        d.line([(34, y), (40, y)], fill=(120, 96, 72, 255))
    img.save(os.path.join(INTERIORS_DIR, "lab_paleo_chart.png"))


def make_wheelworks_bike_sign():
    """48x40 hanging wrought-iron & carved oak Bike-Wheel Shop Sign."""
    w, h = 48, 40
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    iron = (44, 46, 54, 255)
    # Iron bracket & hanging chains at top (anchor_top = true!)
    d.rectangle([4, 2, 43, 5], fill=iron)
    d.line([(13, 5), (13, 10)], fill=iron)
    d.line([(34, 5), (34, 10)], fill=iron)
    # Wooden sign plaque with brass trim
    d.rounded_rectangle([6, 9, 41, 36], radius=4, fill=(116, 72, 38, 255), outline=(56, 34, 18, 255))
    d.rectangle([8, 11, 39, 34], fill=(144, 92, 48, 255))
    d.rectangle([9, 12, 38, 33], outline=(204, 160, 68, 255))
    # Crisp Pixel-Art Bicycle Wheel & Amber Sprocket Emblem in center!
    cx, cy = 24, 23
    d.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], outline=(38, 40, 48, 255), width=2)
    d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], outline=(232, 184, 72, 255), width=1)
    for ang_deg in range(0, 180, 45):
        rad = math.radians(ang_deg)
        dx, dy = int(round(math.cos(rad) * 6)), int(round(math.sin(rad) * 6))
        d.line([(cx - dx, cy - dy), (cx + dx, cy + dy)], fill=(238, 226, 186, 255))
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=(246, 168, 42, 255))
    img = add_outline(img, (28, 20, 14, 255))
    img.save(os.path.join(PROPS_DIR, "wheelworks_bike_sign.png"))


def make_wheelworks_pegboard_tools():
    """64x36 workshop timber pegboard hung with wrenches, sprockets, blueprints & colorful painted bike rims!"""
    w, h = 64, 36
    img = Image.new("RGBA", (w, h), (72, 46, 26, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, w - 3, h - 3], fill=(118, 82, 48, 255))
    # Peg holes grid
    for py in range(5, h - 4, 4):
        for px_i in range(5, w - 4, 4):
            d.point((px_i, py), fill=(86, 56, 32, 255))
    # Left: Steel Wrenches & Hammers hanging vertically
    for wx, col in ((7, (176, 186, 198, 255)), (13, (158, 170, 184, 255)), (19, (206, 152, 62, 255))):
        d.rectangle([wx, 9, wx + 2, 24], fill=col)
        d.rectangle([wx - 1, 7, wx + 3, 10], fill=col)
        d.point((wx + 1, 8), fill=(118, 82, 48, 255))
    # Center: Pinned Blue-Ink Acro-Hop Suspension Blueprint on Corkboard!
    d.rectangle([25, 6, 44, 22], fill=(42, 84, 134, 255), outline=(232, 224, 202, 255))
    # Blueprint bike wireframe sketch
    d.ellipse([28, 13, 33, 18], outline=(218, 240, 255, 255))
    d.ellipse([37, 13, 42, 18], outline=(218, 240, 255, 255))
    d.line([(30, 15), (35, 11), (39, 15), (34, 16), (30, 15)], fill=(255, 224, 118, 255))
    d.point((26, 7), fill=(214, 64, 52, 255))
    d.point((43, 7), fill=(214, 64, 52, 255))
    # Hanging golden sprockets below blueprint
    d.ellipse([28, 25, 34, 31], outline=(238, 178, 52, 255), width=2)
    d.ellipse([36, 25, 42, 31], outline=(204, 136, 44, 255), width=2)
    # Right: Two Colorful Painted Bike Wheel Rims (Crimson & Teal!)
    d.ellipse([48, 6, 59, 17], outline=(204, 62, 48, 255), width=2)
    d.line([(53, 7), (53, 16)], fill=(228, 222, 206, 255))
    d.line([(49, 11), (58, 11)], fill=(228, 222, 206, 255))
    d.ellipse([48, 20, 59, 31], outline=(48, 158, 164, 255), width=2)
    d.line([(53, 21), (53, 30)], fill=(228, 222, 206, 255))
    d.line([(49, 25), (58, 25)], fill=(228, 222, 206, 255))
    img.save(os.path.join(PROPS_DIR, "wheelworks_pegboard_tools.png"))


def make_wheelworks_amber_gear():
    """32x32 ornate spinning Bronze & Glowing Amber Gear Cogwheel."""
    w, h = 32, 32
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = img.load()
    cx, cy = 15.5, 15.5
    for y in range(h):
        for x in range(w):
            dx, dy = x - cx, y - cy
            r = math.hypot(dx, dy)
            ang = math.atan2(dy, dx)
            tooth = 2.4 if (math.sin(ang * 8.0) > 0.25) else 0.0
            outer = 11.2 + tooth
            if r <= outer:
                if r < 3.0:
                    px[x, y] = (255, 222, 118, 255)
                elif r < 5.2:
                    px[x, y] = (234, 156, 38, 255)
                elif r < 8.4 and abs(math.sin(ang * 4.0)) > 0.45:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    hi = 18 if dy < -2 else (-16 if dy > 4 else 0)
                    px[x, y] = (
                        max(0, min(255, 198 + hi)),
                        max(0, min(255, 146 + hi)),
                        max(0, min(255, 58 + hi)),
                        255,
                    )
    img = add_outline(img, (44, 28, 14, 255))
    img.save(os.path.join(PROPS_DIR, "wheelworks_amber_gear.png"))


def make_dojo_tatami_mat():
    """96x64 woven sage-cream tatami sparring arena mat with softened lines & Poké-Ball center circle."""
    w, h = 96, 64
    img = Image.new("RGBA", (w, h), (168, 166, 126, 255))
    px = img.load()
    for y in range(h):
        for x in range(w):
            # Subtle softened woven reed texture (~20% lower contrast!)
            weave = 5 if ((x + (y % 2)) % 2 == 0) else -4
            # Soft tatami panel seam grid
            is_seam = (x in (32, 64) or y == 32)
            r, g, b = 178 + weave, 174 + weave, 132 + weave
            if is_seam:
                r, g, b = 128, 124, 92
            # Dark forest-slate brocade border around perimeter
            if x < 4 or x >= w - 4 or y < 4 or y >= h - 4:
                r, g, b = 48, 66, 56
                if x in (1, w - 2) or y in (1, h - 2):
                    r, g, b = 184, 142, 66
            px[x, y] = (r, g, b, 255)
    d = ImageDraw.Draw(img)
    # Crisp painted arena boundary rectangle & center Poké-Ball sparring line!
    d.rectangle([10, 9, w - 11, h - 10], outline=(238, 228, 198, 255), width=2)
    d.line([(12, h // 2), (w - 13, h // 2)], fill=(238, 228, 198, 255), width=2)
    cx, cy = w // 2, h // 2
    d.ellipse([cx - 11, cy - 11, cx + 11, cy + 11], fill=(176, 172, 130, 255), outline=(196, 66, 48, 255), width=2)
    d.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=(238, 228, 198, 255), outline=(56, 44, 34, 255))
    img.save(os.path.join(INTERIORS_DIR, "dojo_tatami_mat.png"))


def make_dojo_tactical_chalkboard():
    """64x44 wooden-framed slate Tactical Chalkboard diagramming Fire/Water/Grass Type Triangle & EV Spreads."""
    w, h = 64, 44
    img = Image.new("RGBA", (w, h), (78, 48, 26, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, w - 3, h - 3], fill=(116, 74, 40, 255))
    d.rectangle([4, 4, w - 5, h - 6], fill=(38, 56, 48, 255))
    # Chalk ledge at bottom with white & yellow chalk sticks
    d.rectangle([4, h - 5, w - 5, h - 3], fill=(92, 58, 32, 255))
    d.rectangle([10, h - 6, 16, h - 5], fill=(240, 240, 232, 255))
    d.rectangle([20, h - 6, 25, h - 5], fill=(246, 206, 92, 255))
    # Left half: Fire / Water / Grass Type Triangle diagram!
    d.polygon([(19, 10), (10, 28), (28, 28)], outline=(232, 236, 224, 255))
    d.ellipse([16, 8, 22, 14], fill=(234, 96, 56, 255))   # Fire
    d.ellipse([7, 25, 13, 31], fill=(78, 182, 92, 255))   # Grass
    d.ellipse([25, 25, 31, 31], fill=(74, 168, 226, 255)) # Water
    # Right half: EV / Pokerus bar chart & tactical X-O formations
    d.line([(36, 10), (36, 32), (56, 32)], fill=(224, 230, 218, 255))
    d.rectangle([39, 18, 42, 31], fill=(242, 194, 74, 255))
    d.rectangle([44, 13, 47, 31], fill=(234, 104, 72, 255))
    d.rectangle([49, 21, 52, 31], fill=(88, 196, 178, 255))
    # Tiny chalk X and O tactical diagram
    d.line([(40, 9), (44, 13)], fill=(240, 240, 232, 255))
    d.line([(44, 9), (40, 13)], fill=(240, 240, 232, 255))
    d.ellipse([50, 8, 55, 13], outline=(246, 212, 96, 255))
    img.save(os.path.join(INTERIORS_DIR, "dojo_tactical_chalkboard.png"))


def make_dojo_honor_banner():
    """28x56 swaying crimson-and-gold woven Dojo Apex Honor Banner (anchor_top = true)."""
    w, h = 28, 56
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Dark oak horizontal top hanger rod + gold caps
    d.rectangle([2, 2, w - 3, 5], fill=(64, 40, 22, 255))
    d.rectangle([1, 2, 3, 5], fill=(216, 170, 68, 255))
    d.rectangle([w - 4, 2, w - 2, 5], fill=(216, 170, 68, 255))
    # Tapered swallowtail crimson banner cloth
    cloth = [(5, 6), (22, 6), (22, 46), (14, 53), (5, 46)]
    d.polygon(cloth, fill=(166, 44, 36, 255))
    d.line([(6, 8), (6, 45), (14, 51), (21, 45), (21, 8)], fill=(224, 176, 68, 255))
    # Woven Gold Amber Crest diamond in center
    d.polygon([(14, 15), (19, 24), (14, 33), (9, 24)], fill=(238, 186, 66, 255))
    d.polygon([(14, 19), (16, 24), (14, 29), (12, 24)], fill=(122, 32, 26, 255))
    # Subtle woven stripes at bottom
    d.line([(8, 39), (19, 39)], fill=(224, 176, 68, 255))
    d.line([(10, 42), (17, 42)], fill=(224, 176, 68, 255))
    img = add_outline(img, (32, 18, 14, 255))
    img.save(os.path.join(INTERIORS_DIR, "dojo_honor_banner.png"))


def make_dojo_training_dummy():
    """36x48 carved oak martial training dummy wrapped in straw rope + bo-staff rack."""
    w, h = 36, 48
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    wood_dk = (78, 48, 26, 255)
    wood_md = (128, 84, 46, 255)
    wood_hi = (164, 114, 66, 255)
    rope = (212, 182, 116, 255)
    # Crossed timber floor base
    d.rectangle([8, 41, 27, 45], fill=wood_dk)
    d.rectangle([14, 38, 21, 43], fill=wood_md)
    # Center wooden trunk post + target head
    d.rectangle([14, 10, 21, 40], fill=wood_md)
    d.rectangle([15, 10, 17, 39], fill=wood_hi)
    d.ellipse([13, 4, 22, 13], fill=wood_hi)
    # Horizontal striking arms
    d.rectangle([5, 17, 30, 21], fill=wood_md)
    d.rectangle([6, 17, 29, 18], fill=wood_hi)
    # Straw-rope impact padding wrapped around torso
    for ry in (15, 18, 21, 24, 27):
        d.rectangle([13, ry, 22, ry + 2], fill=rope)
    # Painted crimson bullseye target on chest
    d.ellipse([15, 19, 20, 24], fill=(196, 54, 42, 255))
    d.point((17, 21), fill=(248, 232, 188, 255))
    d.point((18, 21), fill=(248, 232, 188, 255))
    img = add_outline(img, (32, 22, 14, 255))
    img.save(os.path.join(INTERIORS_DIR, "dojo_training_dummy.png"))


def make_plaque_emblem(filename: str, bg_col, rim_col, motif: str):
    """44x28 baked pixel-art wall plaque emblem (replaces ALL floating Label3Ds cleanly!)."""
    w, h = 44, 28
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([2, 2, w - 3, h - 3], radius=4, fill=(58, 38, 22, 255))
    d.rounded_rectangle([4, 4, w - 5, h - 5], radius=3, fill=bg_col, outline=rim_col)
    cx, cy = w // 2, h // 2
    if motif == "dojo":
        # Crossed wooden staves + golden fist/shield emblem
        d.line([(12, 8), (31, 19)], fill=(236, 196, 98, 255), width=2)
        d.line([(31, 8), (12, 19)], fill=(236, 196, 98, 255), width=2)
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=(196, 54, 42, 255), outline=rim_col)
        d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=(248, 236, 204, 255))
    elif motif == "mart":
        # Classic Capture Orb + Amber Coin icon
        d.ellipse([11, 7, 23, 19], fill=(214, 52, 46, 255), outline=(36, 36, 44, 255))
        d.pieslice([11, 7, 23, 19], 0, 180, fill=(242, 238, 226, 255), outline=(36, 36, 44, 255))
        d.line([(11, 13), (23, 13)], fill=(36, 36, 44, 255))
        d.ellipse([15, 11, 19, 15], fill=(252, 248, 236, 255))
        # Amber bag/coin
        d.ellipse([25, 9, 34, 18], fill=(238, 182, 54, 255), outline=(142, 92, 24, 255))
        d.rectangle([29, 11, 30, 16], fill=(142, 92, 24, 255))
    elif motif == "guild":
        # Kindle Guild Amber Compass Shield
        d.polygon([(cx, 6), (cx + 8, 12), (cx + 6, 21), (cx, 23), (cx - 6, 21), (cx - 8, 12)], fill=(198, 146, 48, 255), outline=(56, 36, 18, 255))
        d.polygon([(cx, 9), (cx + 4, 14), (cx, 19), (cx - 4, 14)], fill=(252, 226, 128, 255))
    elif motif == "tea":
        # Steaming Amber Teacup emblem
        d.rectangle([15, 12, 27, 20], fill=(236, 224, 196, 255), outline=(72, 46, 26, 255))
        d.arc([25, 13, 31, 19], -90, 90, fill=(236, 224, 196, 255), width=2)
        d.line([(13, 21), (29, 21)], fill=(208, 158, 64, 255))
        d.line([(18, 7), (18, 10)], fill=(252, 232, 164, 255))
        d.line([(23, 6), (23, 10)], fill=(252, 232, 164, 255))
    elif motif == "arena":
        # Crossed Cyan-Gold Holo Arena Rings
        d.ellipse([11, 8, 25, 20], outline=(84, 218, 238, 255), width=2)
        d.ellipse([19, 8, 33, 20], outline=(244, 184, 62, 255), width=2)
        d.ellipse([20, 12, 24, 16], fill=(252, 248, 232, 255))
    elif motif == "lift_down":
        # Down-Elevator Arrow + Med Cross
        d.polygon([(cx, 21), (cx - 7, 13), (cx + 7, 13)], fill=(246, 192, 68, 255))
        d.rectangle([cx - 3, 7, cx + 3, 13], fill=(246, 192, 68, 255))
    img = add_outline(img, (28, 20, 14, 255))
    img.save(os.path.join(INTERIORS_DIR, filename))


def make_mart_shelves():
    """Generate 3 distinct 48x36 stocked Trading Post / Tech-Mart display shelf fronts."""
    # 1. Capture Orb Display (color-coded orb tiers behind illuminated glass!)
    img = Image.new("RGBA", (48, 36), (52, 36, 24, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, 45, 33], fill=(38, 52, 66, 255))
    for sy, orb_top in ((11, (218, 56, 48, 255)), (21, (54, 128, 216, 255)), (31, (238, 174, 44, 255))):
        d.rectangle([3, sy, 44, sy + 2], fill=(116, 82, 48, 255))
        for ox in (7, 16, 25, 34):
            d.ellipse([ox, sy - 7, ox + 6, sy - 1], fill=orb_top)
            d.pieslice([ox, sy - 7, ox + 6, sy - 1], 0, 180, fill=(244, 240, 232, 255))
            d.line([(ox, sy - 4), (ox + 6, sy - 4)], fill=(28, 30, 36, 255))
            d.point((ox + 3, sy - 4), fill=(255, 252, 240, 255))
    # Subtle glass glint
    d.line([(6, 4), (14, 30)], fill=(196, 236, 248, 65), width=2)
    img.save(os.path.join(INTERIORS_DIR, "mart_orbs_shelf.png"))

    # 2. Medicine & Berry Counter (Potions, Revives, Fresh Fruit Crates!)
    img2 = Image.new("RGBA", (48, 36), (62, 40, 24, 255))
    d2 = ImageDraw.Draw(img2)
    d2.rectangle([2, 2, 45, 33], fill=(92, 62, 38, 255))
    # Top shelf: Purple/Orange/Teal Potion spray bottles + Gold Revive crystals
    d2.rectangle([3, 12, 44, 14], fill=(138, 94, 54, 255))
    for bx, col in ((6, (152, 86, 198, 255)), (13, (226, 118, 52, 255)), (20, (56, 176, 188, 255)), (29, (246, 206, 72, 255)), (37, (246, 206, 72, 255))):
        d2.rectangle([bx, 5, bx + 4, 11], fill=col)
        d2.rectangle([bx + 1, 3, bx + 3, 5], fill=(238, 232, 218, 255))
    # Bottom wooden fruit crates overflowing with Oran-Sap & Amber-Sitrus berries!
    d2.rectangle([3, 29, 44, 32], fill=(138, 94, 54, 255))
    for cx, berry_c in ((6, (64, 134, 212, 255)), (20, (238, 166, 44, 255)), (34, (214, 72, 86, 255))):
        d2.rectangle([cx, 20, cx + 10, 29], fill=(154, 108, 62, 255), outline=(74, 48, 26, 255))
        for bx_o, by_o in ((1, 17), (5, 17), (3, 15), (7, 18)):
            d2.ellipse([cx + bx_o, by_o, cx + bx_o + 3, by_o + 3], fill=berry_c)
    img2.save(os.path.join(INTERIORS_DIR, "mart_medicine_berries.png"))

    # 3. Field Gear Corner (Expedition Backpacks, Amber Lures, Repel Canisters!)
    img3 = Image.new("RGBA", (48, 36), (54, 38, 24, 255))
    d3 = ImageDraw.Draw(img3)
    d3.rectangle([2, 2, 45, 33], fill=(82, 58, 36, 255))
    # Hanging expedition packs on left
    for px_b, pcol in ((6, (72, 126, 76, 255)), (17, (176, 74, 52, 255))):
        d3.rounded_rectangle([px_b, 6, px_b + 8, 17], radius=2, fill=pcol, outline=(42, 28, 18, 255))
        d3.rectangle([px_b + 2, 11, px_b + 6, 15], fill=(214, 176, 98, 255))
    # Shelves with glowing Amber Lures & Silver/Gold Repel canisters
    d3.rectangle([28, 14, 44, 16], fill=(128, 88, 50, 255))
    for rx, rcol in ((30, (96, 178, 168, 255)), (36, (216, 218, 226, 255)), (41, (244, 184, 54, 255))):
        d3.rectangle([rx, 7, rx + 3, 13], fill=rcol)
    d3.rectangle([3, 28, 44, 31], fill=(128, 88, 50, 255))
    # Rolled camp bedrolls & amber lanterns on bottom shelf
    d3.rounded_rectangle([6, 22, 18, 27], radius=2, fill=(196, 144, 72, 255), outline=(74, 48, 24, 255))
    d3.rectangle([24, 21, 30, 27], fill=(248, 196, 74, 255), outline=(64, 42, 22, 255))
    d3.rectangle([35, 21, 41, 27], fill=(248, 196, 74, 255), outline=(64, 42, 22, 255))
    img3.save(os.path.join(INTERIORS_DIR, "mart_field_gear.png"))


def make_guild_notice_board_flyers():
    """64x44 cork Mission & Mass Outbreak Notice Board covered in pinned pixel-art flyers."""
    w, h = 64, 44
    img = Image.new("RGBA", (w, h), (68, 42, 22, 255))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 2, w - 3, h - 3], fill=(112, 74, 40, 255))
    d.rectangle([4, 4, w - 5, h - 5], fill=(154, 112, 72, 255))
    flyers = [
        (7, 7, 19, 20, (246, 236, 204, 255), (212, 58, 46, 255)),
        (22, 6, 37, 22, (250, 232, 178, 255), (234, 166, 44, 255)),
        (40, 8, 56, 21, (226, 242, 244, 255), (52, 142, 184, 255)),
        (9, 23, 24, 37, (236, 244, 218, 255), (72, 152, 82, 255)),
        (28, 25, 42, 38, (248, 228, 212, 255), (198, 76, 56, 255)),
        (45, 24, 57, 37, (244, 238, 208, 255), (222, 170, 52, 255)),
    ]
    for x0, y0, x1, y1, paper, pin in flyers:
        d.rectangle([x0 + 1, y0 + 1, x1 + 1, y1 + 1], fill=(116, 82, 50, 255))
        d.rectangle([x0, y0, x1, y1], fill=paper, outline=(138, 118, 92, 255))
        d.rectangle([(x0 + x1) // 2 - 1, y0 + 1, (x0 + x1) // 2 + 1, y0 + 2], fill=pin)
        for ly in range(y0 + 5, y1 - 2, 3):
            d.line([(x0 + 2, ly), (x1 - 2, ly)], fill=(124, 102, 82, 255))
    img.save(os.path.join(INTERIORS_DIR, "guild_notice_board_flyers.png"))


if __name__ == "__main__":
    make_lab_sunset_window()
    make_lab_amber_showcase_fossil()
    make_lab_paleo_chart()
    make_wheelworks_bike_sign()
    make_wheelworks_pegboard_tools()
    make_wheelworks_amber_gear()
    make_dojo_tatami_mat()
    make_dojo_tactical_chalkboard()
    make_dojo_honor_banner()
    make_dojo_training_dummy()
    make_plaque_emblem("dojo_wall_emblem.png", (126, 38, 32, 255), (224, 176, 68, 255), "dojo")
    make_plaque_emblem("mart_crest_plaque.png", (38, 74, 104, 255), (224, 176, 68, 255), "mart")
    make_plaque_emblem("guild_crest_plaque.png", (52, 42, 34, 255), (224, 176, 68, 255), "guild")
    make_plaque_emblem("guild_tea_plaque.png", (56, 76, 56, 255), (224, 176, 68, 255), "tea")
    make_plaque_emblem("guild_arena_plaque.png", (32, 52, 72, 255), (104, 212, 232, 255), "arena")
    make_plaque_emblem("guild_lift_down_plaque.png", (62, 44, 28, 255), (232, 180, 68, 255), "lift_down")
    make_mart_shelves()
    make_guild_notice_board_flyers()
    print("[GEN LANDMARK ASSETS] Generated 19 crisp pixel-art textures successfully!")
