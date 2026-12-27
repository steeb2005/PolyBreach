"""
Rebuilds field_0.png .. field_5.png from the user's master field tile so a
meadow of adjacent grass tiles blends SEAMLESSLY with zero copy-paste pebbles,
zero repeating flower patterns, and softened top-diamond seams:

  field_0.png : Calm clean grass (most common)
  field_1.png : Soft darker clover / mossy tufts
  field_2.png : Tall sunlit meadow blade clusters
  field_3.png : Sparse cream & yellow wildflower drift
  field_4.png : Sparse pink & sky-blue wildflower drift
  field_5.png : Original pebble accent (rare — ~1 in 14 tiles!)

Also generates tools/art_gen/seamless_fields_preview.png showing all 6 variants
plus a 6x6 seamless meadow bordered by forest & mountain.
"""
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

W, H, D, PAD = 72, 36, 20, 40

# Dominant greens extracted directly from the user's uploaded field_0.png
GRASS_BASE = (108, 151, 62, 255)
GRASS_LIGHT = (132, 174, 76, 255)
GRASS_BRIGHT = (154, 192, 90, 255)
GRASS_MID = (94, 134, 54, 255)
GRASS_DARK = (74, 110, 44, 255)


def in_diamond(x: int, y: int, margin: float = 0.0) -> bool:
    ly = y - PAD
    return abs(x + 0.5 - W / 2.0) / (W / 2.0 - margin) + abs(ly + 0.5 - H / 2.0) / (H / 2.0 - margin * 0.5) <= 1.0


def is_grass_pixel(r: int, g: int, b: int) -> bool:
    return g > r + 15 and g > b + 15 and g > 70


def is_pebble_or_flower(r: int, g: int, b: int) -> bool:
    # Any non-grass bright pixel or neutral gray pebble inside the top diamond
    if is_grass_pixel(r, g, b):
        return False
    # Exclude very dark outline pixels near edge
    if max(r, g, b) < 55:
        return False
    return True


def make_clean_base(orig: Image.Image) -> Image.Image:
    """Removes the repeating pebble, identical flowers, and softens the dark upper-diamond grid seam."""
    im = orig.copy().convert("RGBA")
    px = im.load()
    rng = random.Random(42)
    grass_palette = [GRASS_BASE, GRASS_BASE, GRASS_MID, GRASS_LIGHT, GRASS_DARK]

    # 1. Replace repeating pebble (x=21..29, y=63..69) and all identical flowers inside diamond
    for y in range(PAD, PAD + H):
        for x in range(W):
            if not in_diamond(x, y):
                continue
            r, g, b, a = px[x, y]
            if a < 200:
                continue
            # Always clean the exact pebble zone
            if 21 <= x <= 29 and 63 <= y <= 69:
                px[x, y] = rng.choice(grass_palette)
            # Clean any non-grass flower/speck strictly inside the grass diamond
            elif in_diamond(x, y, margin=3.0) and is_pebble_or_flower(r, g, b):
                px[x, y] = rng.choice(grass_palette)

    # 2. Soften the dark 1px top-diamond outline along the TWO upper edges (y <= PAD + 18)
    #    so adjacent grass tiles melt seamlessly into a continuous rolling meadow!
    for y in range(PAD, PAD + H // 2 + 1):
        for x in range(W):
            if not in_diamond(x, y):
                continue
            r, g, b, a = px[x, y]
            if a > 200 and not is_grass_pixel(r, g, b) and max(r, g, b) < 75:
                px[x, y] = GRASS_MID if (x + y) % 2 == 0 else GRASS_BASE

    return im


def organic_grass_retexture(base: Image.Image, seed: int) -> Image.Image:
    """Subtle deterministic micro-dither across grass pixels so no two tiles share identical blades."""
    im = base.copy()
    px = im.load()
    rng = random.Random(seed)
    for y in range(PAD, PAD + H):
        for x in range(W):
            if not in_diamond(x, y, margin=1.5):
                continue
            r, g, b, a = px[x, y]
            if a < 200 or not is_grass_pixel(r, g, b):
                continue
            k = rng.random()
            if k < 0.08:
                px[x, y] = (min(255, r + 10), min(255, g + 12), min(255, b + 6), 255)
            elif k < 0.16:
                px[x, y] = (max(0, r - 9), max(0, g - 11), max(0, b - 5), 255)
    return im


def safe_spots(rng: random.Random, n: int, min_dist: float):
    pts = []
    for _ in range(500):
        x = rng.randint(14, W - 15)
        y = rng.randint(PAD + 7, PAD + H - 8)
        if not in_diamond(x, y, margin=8.0):
            continue
        if all((x - px) ** 2 + ((y - py) * 1.8) ** 2 >= min_dist ** 2 for px, py in pts):
            pts.append((x, y))
            if len(pts) >= n:
                break
    return pts


def draw_tuft(d: ImageDraw.ImageDraw, x: int, y: int, dark: bool = False):
    col = GRASS_DARK if dark else GRASS_BRIGHT
    hi = GRASS_MID if dark else (172, 206, 102, 255)
    d.line([(x, y), (x - 1, y - 2)], fill=col)
    d.line([(x + 1, y), (x + 2, y - 2)], fill=hi)


def draw_flower(d: ImageDraw.ImageDraw, x: int, y: int, petal_col):
    d.point([(x, y), (x + 1, y - 1), (x - 1, y - 1), (x, y - 2)], fill=petal_col)
    d.point((x, y - 1), fill=(250, 232, 148, 255))


def main():
    orig_path = os.path.join(OUT_TILES, "field_0.png")
    orig = Image.open(orig_path).convert("RGBA")
    clean = make_clean_base(orig)

    # Save backup of original textured field (with pebble) before overwriting field_0
    v_rare_pebble = orig.copy()
    # Soften top seam on rare pebble variant too so even it blends seamlessly!
    vp = v_rare_pebble.load()
    for y in range(PAD, PAD + H // 2 + 1):
        for x in range(W):
            if in_diamond(x, y):
                r, g, b, a = vp[x, y]
                if a > 200 and not is_grass_pixel(r, g, b) and max(r, g, b) < 75:
                    vp[x, y] = GRASS_MID if (x + y) % 2 == 0 else GRASS_BASE

    variants = []

    # field_0: Calm clean seamless grass (most common — pure meadow breath)
    v0 = organic_grass_retexture(clean, 101)
    variants.append(v0)

    # field_1: Soft clover & darker mossy tufts
    v1 = organic_grass_retexture(clean, 202)
    d1 = ImageDraw.Draw(v1)
    r1 = random.Random(202)
    for x, y in safe_spots(r1, 5, 11.0):
        draw_tuft(d1, x, y, dark=True)
    # Soft clover dots
    for x, y in safe_spots(r1, 3, 14.0):
        d1.point([(x, y), (x + 1, y), (x, y - 1)], fill=(66, 102, 42, 255))
    variants.append(v1)

    # field_2: Tall sunlit meadow blade clusters
    v2 = organic_grass_retexture(clean, 303)
    d2 = ImageDraw.Draw(v2)
    r2 = random.Random(303)
    for x, y in safe_spots(r2, 6, 10.0):
        draw_tuft(d2, x, y, dark=False)
    variants.append(v2)

    # field_3: Sparse cream & yellow wildflower drift
    v3 = organic_grass_retexture(clean, 404)
    d3 = ImageDraw.Draw(v3)
    r3 = random.Random(404)
    for i, (x, y) in enumerate(safe_spots(r3, 3, 15.0)):
        col = (248, 232, 138, 255) if i % 2 == 0 else (246, 240, 212, 255)
        draw_flower(d3, x, y, col)
    variants.append(v3)

    # field_4: Sparse pink & sky-blue wildflower drift
    v4 = organic_grass_retexture(clean, 505)
    d4 = ImageDraw.Draw(v4)
    r4 = random.Random(505)
    for i, (x, y) in enumerate(safe_spots(r4, 3, 15.0)):
        col = (232, 152, 182, 255) if i % 2 == 0 else (210, 228, 246, 255)
        draw_flower(d4, x, y, col)
    variants.append(v4)

    # field_5: Original pebble tile (rare accent!)
    variants.append(v_rare_pebble)

    for i, im in enumerate(variants):
        p = os.path.join(OUT_TILES, f"field_{i}.png")
        im.save(p)
        print(f"Saved field_{i}.png")

    # Build QA preview: Top row = all 6 distinct field variants; Bottom = real 6x6 seamless meadow!
    bg = (43, 42, 56, 255)
    qa = Image.new("RGBA", (470, 340), bg)
    for i, im in enumerate(variants):
        qa.alpha_composite(im, (14 + i * 74, -2))

    # 6x6 meadow using exact same weighted spatial hash as BoardView.gd!
    forest = Image.open(os.path.join(OUT_TILES, "forest_0.png")).convert("RGBA")
    mtn = Image.open(os.path.join(OUT_TILES, "mountain_0.png")).convert("RGBA")
    ox_b, oy_b = 198, 92
    for s in range(11):
        for r in range(6):
            c = s - r
            if 0 <= c < 6:
                x = ox_b + (c - r) * (W // 2)
                y = oy_b + (c + r) * (H // 2)
                if c == 0 and r <= 1:
                    qa.alpha_composite(mtn, (x, y))
                elif (c == 0 and r == 2) or (r == 0 and c <= 2):
                    qa.alpha_composite(forest, (x, y))
                else:
                    h = (c * 37 + r * 17 + c * r * 7) % 100
                    if h < 34: idx = 0
                    elif h < 54: idx = 1
                    elif h < 72: idx = 2
                    elif h < 84: idx = 3
                    elif h < 93: idx = 4
                    else: idx = 5  # rare pebble (~7%)
                    qa.alpha_composite(variants[idx], (x, y))

    qa_path = os.path.join(ROOT, "tools", "art_gen", "seamless_fields_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_path)
    print(f"Saved seamless meadow QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
