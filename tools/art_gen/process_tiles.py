"""
Extracts pixel-perfect 72x96 (W=72, H=36, D=20, PAD=40) isometric tiles from the
5 user-uploaded master tiles (864x1152 = exact 12x) and derives all remaining 7
terrain/hazard tiles (burning_forest, ash, cracked_ice, water, beach, void, fog)
in the exact same dark-outlined masonry pixel-art style.

Writes directly into assets/sprites/tiles/ and generates tools/art_gen/tiles_showcase.png.
"""
import colorsys
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEMP_DIR = os.path.join(ROOT, "temp", "tile_refs")
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

W, H, D, PAD = 72, 36, 20, 40
INK = (32, 22, 28, 255)

UPLOADED = {
    "field":    r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798299176248_a20095e9.png",
    "mountain": r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798299187579_c220e684.png",
    "ice":      r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798299195492_16648d50.png",
    "forest":   r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798299200855_ad92444b.png",
    "desert":   r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798299299883_b66c6107.png",
}


def C(h, a=255):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def in_diamond(x, y):
    ly = y - PAD
    return abs(x + 0.5 - W / 2.0) / (W / 2.0) + abs(ly + 0.5 - H / 2.0) / (H / 2.0) <= 1.0


def extract_72x96(src_path: str) -> Image.Image:
    """Downsample 864x1152 (exact 12x) cleanly to crisp 72x96 pixel art."""
    im = Image.open(src_path).convert("RGBA")
    # Sample center 4x4 of each 12x12 pixel cell to eliminate JPEG/upscale edge blur
    out = Image.new("RGBA", (W, PAD + H + D), (0, 0, 0, 0))
    sp = im.load()
    dp = out.load()
    sx_step = im.width / float(W)
    sy_step = im.height / float(PAD + H + D)
    for y in range(PAD + H + D):
        for x in range(W):
            cx = int((x + 0.5) * sx_step)
            cy = int((y + 0.5) * sy_step)
            # Average center 4x4 box inside the 12x12 block for pure color, crisp alpha
            r_sum = g_sum = b_sum = a_sum = n = 0
            for dy in (-1, 0, 1, 2):
                for dx in (-1, 0, 1, 2):
                    px_x = max(0, min(im.width - 1, cx + dx))
                    px_y = max(0, min(im.height - 1, cy + dy))
                    r, g, b, a = sp[px_x, px_y]
                    a_sum += a
                    if a > 128:
                        r_sum += r
                        g_sum += g
                        b_sum += b
                        n += 1
            if a_sum >= 16 * 120 and n > 0:
                dp[x, y] = (r_sum // n, g_sum // n, b_sum // n, 255)
            else:
                dp[x, y] = (0, 0, 0, 0)
    return out


def strip_top_border_outline(im: Image.Image) -> Image.Image:
    """Keep the crisp top diamond edges clean for seamless tiling."""
    return im.copy()


def make_field_variants(base: Image.Image):
    v0 = base.copy()
    v1 = base.transpose(Image.FLIP_LEFT_RIGHT)
    # v2: subtly vary grass warmth & remove pebble for variety
    v2 = base.copy()
    px = v2.load()
    for y in range(PAD, PAD + H):
        for x in range(W):
            if not in_diamond(x, y):
                continue
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            # Slightly brighten warm sunlit blades
            if g > r and g > b and (x + y) % 5 == 0:
                px[x, y] = (min(255, r + 8), min(255, g + 10), b, 255)
    return [v0, v1, v2]


def make_forest_variants(base: Image.Image):
    v0 = base.copy()
    v1 = base.transpose(Image.FLIP_LEFT_RIGHT)
    v2 = base.copy()
    px = v2.load()
    for y in range(0, PAD + H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            if g > r + 10 and g > b + 5:
                # Subtle autumn-olive pine tint shift
                px[x, y] = (min(255, int(r * 1.12)), int(g * 0.98), int(b * 0.90), 255)
    return [v0, v1, v2]


def make_burning_forest(forest_base: Image.Image, frame: int) -> Image.Image:
    im = forest_base.copy()
    px = im.load()
    rng = random.Random(700 + frame * 37)
    for y in range(im.height):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            lum = (r * 299 + g * 587 + b * 114) / 1000.0
            if lum < 40:
                continue  # keep crisp dark outlines
            if g > r + 6 and g > b:
                # Green foliage -> charred smoky ember pine + warm glow
                if lum > 110:
                    px[x, y] = (min(255, int(lum * 1.15)), int(lum * 0.45), int(lum * 0.18), 255)
                else:
                    px[x, y] = (int(lum * 0.72), int(lum * 0.36), int(lum * 0.28), 255)
            else:
                # Dirt masonry sides -> scorched dark umber-ash
                px[x, y] = (int(r * 0.58), int(g * 0.48), int(b * 0.44), 255)

    d = ImageDraw.Draw(im)
    # Layered pixel flames licking up from the charred pines
    flames = [
        (22, PAD + 6, 6), (36, PAD - 4, 8), (48, PAD + 4, 6),
        (29, PAD + 14, 7), (43, PAD + 16, 6), (35, PAD + 22, 5),
        (16, PAD + 16, 5), (54, PAD + 14, 5),
    ]
    for fx, fy, fh in flames:
        shift = (1 if (fx + frame) % 2 == 0 else -1)
        fh_a = fh + (1 if (fy + frame) % 2 == 0 else -1)
        d.polygon([(fx + shift, fy - fh_a), (fx + 3, fy), (fx - 3, fy)], fill=C("ff621f"), outline=INK)
        d.polygon([(fx + shift, fy - fh_a + 2), (fx + 2, fy - 1), (fx - 2, fy - 1)], fill=C("ffb833"))
        d.point([(fx + shift, fy - fh_a + 3), (fx, fy - 2)], fill=C("fff599"))
    # Floating sparks
    for _ in range(9):
        sx = rng.randint(14, 58)
        sy = rng.randint(PAD - 12, PAD + 20)
        d.point((sx, sy), fill=C("fff07c" if rng.random() < 0.5 else "ff7a1a"))
    return im


def make_ash(field_base: Image.Image) -> Image.Image:
    im = field_base.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            lum = (r * 299 + g * 587 + b * 114) / 1000.0
            if lum < 38:
                continue
            # Convert grass & dirt masonry into scorched slate-charcoal ash
            v = int(lum * 0.58 + 14)
            px[x, y] = (v, int(v * 0.96), int(v * 1.02), 255)

    d = ImageDraw.Draw(im)
    # Charred stumps & glowing dying ember flecks
    for sx, sy in [(26, PAD + 15), (44, PAD + 14), (35, PAD + 23), (20, PAD + 20), (50, PAD + 20)]:
        d.rectangle([sx - 1, sy - 3, sx + 1, sy], fill=C("262024"), outline=INK)
        d.point((sx, sy - 3), fill=C("544e54"))
    for ex, ey in [(31, PAD + 18), (41, PAD + 21), (28, PAD + 24), (46, PAD + 17)]:
        d.point((ex, ey), fill=C("ff5e1f"))
    return im


def make_cracked_ice(ice_base: Image.Image) -> Image.Image:
    im = ice_base.copy()
    d = ImageDraw.Draw(im)
    # Crisp 1px jagged fractures with frosted highlight edges matching the ice slab
    cracks = [
        [(20, PAD + 17), (28, PAD + 15), (34, PAD + 18), (41, PAD + 16), (51, PAD + 19)],
        [(28, PAD + 15), (33, PAD + 9), (37, PAD + 7)],
        [(34, PAD + 18), (32, PAD + 25), (36, PAD + 29)],
        [(41, PAD + 16), (46, PAD + 22)],
        [(28, PAD + 15), (24, PAD + 22)],
    ]
    for path in cracks:
        # Subtle frosted highlight shifted 1px up-left
        hi = [(x - 1, y - 1) for (x, y) in path]
        d.line(hi, fill=C("e8fcff"), width=1)
        d.line(path, fill=C("1e466b"), width=1)
    # Central dark break node
    d.point([(34, PAD + 18), (35, PAD + 18), (34, PAD + 19)], fill=INK)
    return im


def make_water(ice_base: Image.Image, frame: int) -> Image.Image:
    """Derive lush ocean/water directly from the uploaded Ice tile's masonry & lighting."""
    im = ice_base.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            lum = (r * 299 + g * 587 + b * 114) / 1000.0
            if lum < 40:
                px[x, y] = (18, 28, 46, 255)
                continue
            if in_diamond(x, y):
                # Rich deep cerulean water surface
                px[x, y] = (
                    int(28 + lum * 0.18),
                    int(78 + lum * 0.34),
                    int(128 + lum * 0.38),
                    255,
                )
            else:
                # Deep ocean masonry block side walls
                px[x, y] = (
                    int(20 + lum * 0.16),
                    int(54 + lum * 0.28),
                    int(96 + lum * 0.34),
                    255,
                )

    d = ImageDraw.Draw(im)
    # Crisp animated water wave crests
    waves = [
        (24, PAD + 14), (40, PAD + 11), (48, PAD + 17),
        (32, PAD + 21), (18, PAD + 19), (44, PAD + 24), (35, PAD + 28),
    ]
    for wx, wy in waves:
        ox = 2 if (wy + frame) % 2 == 0 else -1
        d.line([(wx - 4 + ox, wy), (wx - 1 + ox, wy - 1), (wx + 2 + ox, wy)], fill=C("9ce0f0"))
        d.point((wx + 3 + ox, wy + 1), fill=C("e6fbff"))
    return im


def make_beach(desert_base: Image.Image, water_base: Image.Image) -> Image.Image:
    """Clean sandy shoreline tile built strictly from the uploaded Desert & Water pixel-art style."""
    im = make_desert_clean(desert_base).transpose(Image.FLIP_LEFT_RIGHT)
    px = im.load()
    wp = water_base.load()

    # Soft organic sandy shoreline: dry sand -> damp ochre sand -> foamy surf -> shallow turquoise -> water
    for y in range(PAD, PAD + H):
        for x in range(W):
            if not in_diamond(x, y):
                continue
            ly = y - PAD
            # Gentle sinusoidal wave along SE shoreline edge
            wave = 1.6 if ((x + ly) // 4) % 2 == 0 else -1.2
            s = (0.68 - (x / float(W) + ly / float(H) - 0.5)) * W + wave
            if s < 0.0:
                if s > -2.5:
                    # Crisp sea-foam surf edge
                    px[x, y] = C("eef2e4") if (x + y) % 3 != 0 else C("cfe6eb")
                elif s > -6.5:
                    # Shallow luminous turquoise shallows
                    wr, wg, wb, _ = wp[x, y]
                    px[x, y] = (min(255, wr + 28), min(255, wg + 42), min(255, wb + 26), 255)
                else:
                    px[x, y] = wp[x, y]
            elif s < 3.5:
                # Damp wet-sand band right beside the surf
                sr, sg, sb, _ = px[x, y]
                px[x, y] = (int(sr * 0.86), int(sg * 0.83), int(sb * 0.78), 255)

    # Subtle shoreline shells / smooth pebbles matching field_0's pebble style
    d = ImageDraw.Draw(im)
    d.point([(22, PAD + 16), (23, PAD + 16)], fill=C("f5efe0"))
    d.point((22, PAD + 17), fill=C("b59062"))
    d.point([(30, PAD + 12), (31, PAD + 12)], fill=C("e8d2bc"))
    d.point((31, PAD + 13), fill=C("a88054"))
    return im


def make_desert_clean(desert_base: Image.Image) -> Image.Image:
    """Second desert variant without the cactus so desert regions feel organic."""
    im = desert_base.copy()
    px = im.load()
    for y in range(0, PAD + 8):
        for x in range(W):
            if not in_diamond(x, y):
                px[x, y] = (0, 0, 0, 0)
    for y in range(PAD + 2, PAD + 12):
        for x in range(30, 44):
            r, g, b, a = px[x, y]
            if a > 200 and (g > r or (r < 110 and g < 110)):
                px[x, y] = C("e8be74")
    return im.transpose(Image.FLIP_LEFT_RIGHT)


def make_void(mountain_base: Image.Image, field_base: Image.Image) -> Image.Image:
    """Obsidian dark-stone masonry block with recessed glowing abyssal void chasm."""
    im = field_base.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            lum = (r * 299 + g * 587 + b * 114) / 1000.0
            if in_diamond(x, y):
                ly = y - PAD
                dist = abs(x + 0.5 - W / 2.0) / (W / 2.0) + abs(ly + 0.5 - H / 2.0) / (H / 2.0)
                if dist < 0.56:
                    px[x, y] = (14, 9, 24, 255)
                elif dist < 0.78:
                    px[x, y] = (40, 22, 66, 255)
                else:
                    # Dark obsidian rim
                    px[x, y] = (int(34 + lum * 0.14), int(26 + lum * 0.12), int(48 + lum * 0.20), 255)
            else:
                # Obsidian brick side walls
                px[x, y] = (int(24 + lum * 0.14), int(18 + lum * 0.12), int(38 + lum * 0.20), 255)

    d = ImageDraw.Draw(im)
    # Glowing violet-magenta chasm crack & arcane motes
    d.line([(26, PAD + 18), (34, PAD + 15), (42, PAD + 20), (47, PAD + 17)], fill=C("c84bff"), width=1)
    for mx, my in [(30, PAD + 14), (40, PAD + 13), (35, PAD + 22), (24, PAD + 20), (45, PAD + 21)]:
        d.point((mx, my), fill=C("ff6ec7"))
    return im


def make_fog(field_base: Image.Image) -> Image.Image:
    """Muted slate-cloud fog tile matching the exact 72x96 block footprint."""
    im = field_base.copy()
    px = im.load()
    for y in range(im.height):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            lum = (r * 299 + g * 587 + b * 114) / 1000.0
            if lum < 36:
                px[x, y] = (32, 30, 44, 255)
            else:
                v = int(48 + lum * 0.18)
                px[x, y] = (v, v, int(v * 1.18), 255)
    d = ImageDraw.Draw(im)
    for cx, cy, rad in [(24, PAD + 17, 11), (38, PAD + 13, 12), (48, PAD + 19, 10), (34, PAD + 23, 11)]:
        d.ellipse([cx - rad, cy - rad // 2 - 2, cx + rad, cy + rad // 2 + 2], fill=C("55526b"), outline=C("282538"))
        d.ellipse([cx - rad + 2, cy - rad // 2, cx + rad - 3, cy + rad // 2 - 1], fill=C("6c6885"))
    return im


def build_showcase(tiles_dict: dict):
    bg = (43, 42, 56, 255)
    order = [
        "field_0", "forest_0", "burning_forest_0", "ash_0", "mountain_0", "desert_0",
        "beach_0", "water_0", "ice_0", "cracked_ice_0", "void_0", "fog_0",
    ]
    # Top half: 6x2 tile grid; Bottom half: live 4x4 tiled isometric diorama!
    sheet = Image.new("RGBA", (460, 420), bg)
    for idx, name in enumerate(order):
        col = idx % 6
        row = idx // 6
        sheet.alpha_composite(tiles_dict[name], (14 + col * 74, 8 + row * 98))

    # Mini 4x4 seamless isometric board test below!
    grid = [
        ["mountain_0", "forest_0", "burning_forest_0", "ice_0"],
        ["forest_0",   "field_0",  "field_1",          "cracked_ice_0"],
        ["desert_0",   "field_0",  "beach_0",          "water_0"],
        ["desert_1",   "ash_0",    "void_0",           "water_1"],
    ]
    ox, oy = 195, 200
    for s in range(7):
        for r in range(4):
            c = s - r
            if 0 <= c < 4:
                x = ox + (c - r) * (W // 2)
                y = oy + (c + r) * (H // 2)
                sheet.alpha_composite(tiles_dict[grid[r][c]], (x, y))

    qa = os.path.join(ROOT, "tools", "art_gen", "tiles_showcase.png")
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(qa)
    print(f"Saved tiles showcase: {qa}")


def main():
    os.makedirs(OUT_TILES, exist_ok=True)
    os.makedirs(TEMP_DIR, exist_ok=True)

    # Extract 5 user-uploaded master tiles at exact 72x96
    field = extract_72x96(UPLOADED["field"])
    mountain = extract_72x96(UPLOADED["mountain"])
    ice = extract_72x96(UPLOADED["ice"])
    forest = extract_72x96(UPLOADED["forest"])
    desert = extract_72x96(UPLOADED["desert"])

    # Derive all variants & remaining 7 terrains
    fields = make_field_variants(field)
    forests = make_forest_variants(forest)
    water0 = make_water(ice, 0)
    water1 = make_water(ice, 1)

    tiles = {
        "field_0": fields[0],
        "field_1": fields[1],
        "field_2": fields[2],
        "forest_0": forests[0],
        "forest_1": forests[1],
        "forest_2": forests[2],
        "burning_forest_0": make_burning_forest(forest, 0),
        "burning_forest_1": make_burning_forest(forest, 1),
        "ash_0": make_ash(field),
        "mountain_0": mountain,
        "mountain_1": mountain.transpose(Image.FLIP_LEFT_RIGHT),
        "desert_0": desert,
        "desert_1": make_desert_clean(desert),
        "beach_0": make_beach(desert, water0),
        "water_0": water0,
        "water_1": water1,
        "ice_0": ice,
        "cracked_ice_0": make_cracked_ice(ice),
        "void_0": make_void(mountain, field),
        "fog_0": make_fog(field),
    }

    for name, im in tiles.items():
        im.save(os.path.join(OUT_TILES, f"{name}.png"))
    print(f"Exported {len(tiles)} pixel-perfect 72x96 tiles into {OUT_TILES}")
    build_showcase(tiles)


if __name__ == "__main__":
    main()
