"""
PolyBreach Deterministic Isometric Pixel-Art Generator
Strictly extends references/generate_art.py (W=72, H=36, D=20, PAD=40, INK=#241c22).
Generates all 1x sprites directly into assets/sprites/ plus a QA contact sheet.
"""
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_SPRITES = os.path.join(ROOT, "assets", "sprites")

def C(h, a=255):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)

INK = C("241c22")
BG = C("2b2a38")
W, H, D, PAD = 72, 36, 20, 40

# Exact reference palettes
GRASS = ["6f9446", "8cab55", "567a3b"]
DIRT = ["8d7455", "6e5943", "4e3f35"]
SAND = ["d9bd7e", "e8d29a", "bd9c63"]
SANDS = ["b08f62", "8f724f", "6b533d"]
ROCK = ["8b877c", "a5a092", "6c6960"]
ROCKS = ["7d7468", "625a52", "443f3d"]
SEA = ["356f95", "4a8cac", "2a5a80"]
SEAS = ["2b587c", "214666", "193450"]

# Extended hazard palettes
ASH = ["575255", "736d70", "3e3a3d"]
ASHS = ["484347", "383338", "28242a"]
BURN = ["5a392c", "7a4a35", "3a2420"]
ICE = ["b8e3ec", "e5f7fa", "85bfd0"]
ICES = ["7eb5c7", "5f93a8", "3e6a80"]
VOID = ["1f172b", "312242", "120d1a"]
VOIDS = ["191224", "130d1c", "0c0812"]
FOG = ["3d3b4d", "4d4a60", "302e3e"]
FOGS = ["312f40", "272535", "1f1d2b"]


def ensure_dir(path):
    os.makedirs(path, exist_ok=True)


def save_img(img, *parts):
    path = os.path.join(OUT_SPRITES, *parts)
    ensure_dir(os.path.dirname(path))
    img.save(path)


def diamond(x, y):
    return abs(x + 0.5 - W / 2) / (W / 2) + abs(y + 0.5 - H / 2) / (H / 2) <= 1.0


def block(cols, side, seed, depth=D, speck=0.22):
    r = random.Random(seed)
    im = Image.new("RGBA", (W, H + depth))
    p = im.load()
    for x in range(W):
        edge = H // 2 + int((W / 2 - abs(x + 0.5 - W / 2)) * H / W)
        for y in range(edge - 1, min(edge + depth, H + depth)):
            d = y - edge
            base = side[0] if x < W // 2 else side[1]
            if (d % 9 == 8) or ((x + (d // 9) * 7) % 15 == 0):
                base = side[2]
            elif r.random() < 0.12:
                base = side[1] if x < W // 2 else side[2]
            if d < 3 + (x * 7 % 5 == 0) * 2:
                base = cols[2]
            if d >= depth - 1:
                base = "241c22"
            p[x, y] = C(base)
    for y in range(H):
        for x in range(W):
            if diamond(x, y):
                k = r.random()
                p[x, y] = C(cols[1] if k < speck / 2 else cols[2] if k < speck else cols[0])
    return im


def spots_in_diamond(r, n, gap, m=0.82):
    out = []
    for _ in range(3000):
        x, y = r.randint(0, W - 1), r.randint(0, H - 1)
        if abs(x - W / 2) / (W / 2) + abs(y - H / 2) / (H / 2) < m and all(
            (x - a) ** 2 + (2 * (y - c)) ** 2 > gap * gap for a, c in out
        ):
            out.append((x, y))
            if len(out) == n:
                break
    return sorted([(x, y + PAD) for x, y in out], key=lambda q: q[1])


def draw_tree(d, x, y, r, burning=False):
    if burning:
        pal = ("3a2420", "59362b", "ff7a1a")
    else:
        pal = r.choice([
            ("2f5433", "47713b", "7c9c4a"),
            ("27493a", "3b6447", "668a52"),
            ("4a5f2c", "6c8234", "a0ac50"),
        ])
    h = r.randint(13, 17)
    d.ellipse([x - 4, y - 1, x + 4, y + 1], fill=(30, 45, 25, 110))
    d.rectangle([x - 1, y - 5, x + 1, y], fill=C("382620" if burning else "5a3f2e"), outline=INK)
    for i in range(3):
        top = y - h + i * 4
        w = 3 + i
        bot = top + 7
        d.polygon([(x, top), (x + w, bot), (x - w, bot)], fill=C(pal[1]), outline=INK)
        d.line([(x, top + 2), (x - w + 2, bot - 1)], fill=C(pal[2]))
        d.line([(x + 1, top + 3), (x + w - 2, bot - 1)], fill=C(pal[0]))
    if burning and r.random() < 0.72:
        fy = y - h + r.randint(0, 5)
        d.polygon([(x, fy - 5), (x + 3, fy), (x - 3, fy)], fill=C("ff6b2b"), outline=INK)
        d.point([(x, fy - 2), (x, fy - 1)], fill=C("fff07c"))


def make_tile(kind, seed=0):
    r = random.Random(seed + 99)
    im = Image.new("RGBA", (W, PAD + H + D))
    palette_map = {
        "forest": (GRASS, DIRT),
        "burning_forest": (BURN, ASHS),
        "ash": (ASH, ASHS),
        "field": (GRASS, DIRT),
        "mountain": (ROCK, ROCKS),
        "desert": (SAND, SANDS),
        "beach": (SAND, SANDS),
        "water": (SEA, SEAS),
        "ice": (ICE, ICES),
        "cracked_ice": (ICE, ICES),
        "void": (VOID, VOIDS),
        "fog": (FOG, FOGS),
    }
    cols, side = palette_map[kind]
    speck = 0.08 if kind in ("water", "ice", "cracked_ice", "void") else 0.24
    b = block(cols, side, seed, speck=speck)
    p = b.load()

    if kind == "beach":
        for y in range(H):
            for x in range(W):
                s = (0.72 - (x / W + y / H - 0.5)) * W + (2 if (x // 5) % 2 else 0)
                if diamond(x, y) and s < 0:
                    p[x, y] = C("f1ead0" if s > -5 else r.choice(["4a8cac", "4a8cac", "6aa9bd"]))

    if kind == "void":
        # Carve recessed dark pit interior
        for y in range(H):
            for x in range(W):
                dist = abs(x + 0.5 - W / 2) / (W / 2) + abs(y + 0.5 - H / 2) / (H / 2)
                if dist < 0.78:
                    p[x, y] = C("0e0917" if dist < 0.55 else "2a193d")

    im.alpha_composite(b, (0, PAD))
    d = ImageDraw.Draw(im)

    if kind == "forest":
        for x, y in spots_in_diamond(r, 17, 9, 0.88):
            draw_tree(d, x, y, r, burning=False)
    elif kind == "burning_forest":
        for x, y in spots_in_diamond(r, 14, 10, 0.86):
            draw_tree(d, x, y, r, burning=True)
        for x, y in spots_in_diamond(r, 10, 8, 0.82):
            d.point([(x, y), (x + 1, y - 1)], fill=C("ff8c2e"))
            d.point([(x, y - 2)], fill=C("fff07c"))
    elif kind == "ash":
        for x, y in spots_in_diamond(r, 7, 12, 0.78):
            d.rectangle([x - 1, y - 3, x + 1, y], fill=C("2d292d"), outline=INK)
        for x, y in spots_in_diamond(r, 12, 9, 0.80):
            d.line([(x - 2, y), (x + 2, y + 1)], fill=C("3a353a"))
    elif kind == "field":
        for x, y in spots_in_diamond(r, 55, 4):
            d.line([(x, y), (x - 1, y - 3)], fill=C("a9bf62"))
            d.line([(x + 1, y), (x + 2, y - 2)], fill=C("4d6e34"))
        for x, y in spots_in_diamond(r, 8, 11):
            d.point([(x, y - 2), (x + 1, y - 3), (x + 2, y - 2)], fill=C(r.choice(["f4e7a1", "e99bb0", "dfe8f5"])))
    elif kind == "mountain":
        def peak(cx, base, w, h):
            top = (cx, base - h)
            mid = (cx + 3, base + 5)
            d.polygon([top, (cx - w, base), mid], fill=C("99917f"), outline=INK)
            d.polygon([top, mid, (cx + w, base)], fill=C("645e59"), outline=INK)
            d.polygon(
                [top, (cx - w * 0.35, base - h * 0.62), (cx - 3, base - h * 0.68), (cx + 1, base - h * 0.55), (cx + w * 0.35, base - h * 0.63)],
                fill=C("e8e6dc"),
                outline=INK,
            )
            for _ in range(14):
                t = r.random()
                xx = cx + int(r.uniform(-0.8, 0.8) * w * t)
                yy = base - h + int(h * (0.45 + 0.55 * t))
                d.line([(xx, yy), (xx + 2, yy + 1)], fill=C("4f4a49"))
        peak(47, PAD + 17, 17, 30)
        peak(27, PAD + 23, 20, 38)
        for x, y in spots_in_diamond(r, 5, 14):
            if y > PAD + 23:
                d.ellipse([x - 3, y - 2, x + 3, y + 2], fill=C("8b877c"), outline=INK)
    elif kind == "desert":
        for x, y in spots_in_diamond(r, 10, 13):
            d.arc([x - 6, y - 2, x + 6, y + 4], 200, 340, fill=C("b4925c"))
        for x, y in spots_in_diamond(r, 3, 19, 0.65):
            for box in ([x - 2, y - 16, x + 2, y], [x - 7, y - 11, x - 4, y - 7], [x + 4, y - 14, x + 7, y - 9]):
                d.rectangle(box, fill=C("5f8a4e"), outline=INK)
            d.rectangle([x - 4, y - 9, x - 2, y - 7], fill=C("5f8a4e"))
            d.rectangle([x + 2, y - 11, x + 4, y - 9], fill=C("5f8a4e"))
    elif kind == "beach":
        for x, y in spots_in_diamond(r, 12, 8):
            if x / W + (y - PAD) / H - 0.5 < 0.6:
                d.point([(x, y), (x + 1, y)], fill=C("a98a5a"))
        x, y = 26, PAD + 20
        for i in range(18):
            d.rectangle([x - i // 6, y - i, x - i // 6 + 2, y - i], fill=C("8a6a45" if i % 4 else "5a3f2e"))
        for dx, dy in [(-13, 4), (12, 5), (-9, -6), (9, -6), (1, -10)]:
            d.polygon([(x - 3, y - 18), (x - 3 + dx // 2, y - 20 + dy // 2 - 2), (x - 3 + dx, y - 18 + dy), (x - 3 + dx // 2, y - 16 + dy // 2)], fill=C("4f8a45"), outline=INK)
    elif kind == "water":
        for x, y in spots_in_diamond(r, 14, 11):
            d.line([(x - 4, y), (x - 1, y - 1), (x + 2, y)], fill=C("8cc3cf"))
            d.point((x + 3, y + 1), fill=C("cfe8e6"))
    elif kind in ("ice", "cracked_ice"):
        for sx, sy in [(22, PAD + 14), (36, PAD + 10), (46, PAD + 19), (28, PAD + 24)]:
            d.line([(sx, sy), (sx + 8, sy - 3)], fill=C("f0fcff"))
        if kind == "cracked_ice":
            d.line([(20, PAD + 17), (33, PAD + 15), (41, PAD + 22), (52, PAD + 18)], fill=INK)
            d.line([(33, PAD + 15), (37, PAD + 8)], fill=C("2a5a80"))
            d.line([(41, PAD + 22), (35, PAD + 29)], fill=C("2a5a80"))
    elif kind == "void":
        for x, y in spots_in_diamond(r, 8, 10, 0.7):
            d.point([(x, y), (x, y - 1)], fill=C("c84bff"))
            d.point([(x + 1, y - 2)], fill=C("ff6ec7"))
    elif kind == "fog":
        for cx, cy, rad in [(24, PAD + 17, 11), (38, PAD + 13, 12), (48, PAD + 19, 10), (34, PAD + 23, 11)]:
            d.ellipse([cx - rad, cy - rad // 2 - 2, cx + rad, cy + rad // 2 + 2], fill=C("555269"), outline=INK)
            d.ellipse([cx - rad + 2, cy - rad // 2, cx + rad - 3, cy + rad // 2 - 1], fill=C("6a6680"))

    return im


def make_resource_overlay(kind):
    im = Image.new("RGBA", (W, PAD + H + D))
    d = ImageDraw.Draw(im)
    cx, cy = W // 2, PAD + H // 2 + 2
    if kind == "fruit":
        for ox, oy in [(-10, -2), (8, 1), (-1, 5)]:
            d.ellipse([cx + ox - 5, cy + oy - 5, cx + ox + 5, cy + oy + 2], fill=C("47713b"), outline=INK)
            d.point([(cx + ox - 2, cy + oy - 2), (cx + ox + 2, cy + oy - 1), (cx + ox, cy + oy - 4)], fill=C("e8504a"))
    elif kind == "animal":
        # Stylized deer/boar silhouette
        d.ellipse([cx - 6, cy - 5, cx + 5, cy + 1], fill=C("8f6246"), outline=INK)
        d.rectangle([cx + 3, cy - 9, cx + 8, cy - 4], fill=C("a87856"), outline=INK)
        d.line([(cx + 6, cy - 9), (cx + 8, cy - 13)], fill=C("e8d29a"))
        d.line([(cx - 4, cy + 1), (cx - 4, cy + 5)], fill=INK)
        d.line([(cx + 3, cy + 1), (cx + 3, cy + 5)], fill=INK)
    elif kind == "fish":
        for ox, oy in [(-6, -2), (6, 3)]:
            d.polygon([(cx + ox - 5, cy + oy), (cx + ox, cy + oy - 3), (cx + ox + 5, cy + oy), (cx + ox, cy + oy + 3)], fill=C("a9dce8"), outline=INK)
            d.polygon([(cx + ox - 5, cy + oy), (cx + ox - 8, cy + oy - 2), (cx + ox - 8, cy + oy + 2)], fill=C("6fb4c7"), outline=INK)
    elif kind == "crop":
        for ox in range(-14, 15, 5):
            for oy in (-4, 2):
                d.line([(cx + ox, cy + oy + 3), (cx + ox, cy + oy - 5)], fill=C("c99838"))
                d.point([(cx + ox, cy + oy - 6), (cx + ox + 1, cy + oy - 5)], fill=C("f4d578"))
    elif kind == "ore":
        for ox, oy in [(-9, -4), (6, -2), (-1, 4)]:
            d.polygon([(cx + ox, cy + oy - 5), (cx + ox + 4, cy + oy), (cx + ox, cy + oy + 3), (cx + ox - 4, cy + oy)], fill=C("d9a840"), outline=INK)
            d.point([(cx + ox - 1, cy + oy - 2), (cx + ox, cy + oy - 3)], fill=C("fff0a0"))
    return im


# ---------- Characters (exact FRONT / BACK templates from references/generate_art.py) ----------
FRONT = [
    "........kkkkk.........",
    "......kkhhhhhkk.......",
    ".....khhHHhhhhhk......",
    "....khHHhhhhhhhhk.....",
    "....khHhhhhhhhhhdk....",
    "...khhhhhhhhhhhhdk....",
    "...khhhkhhhkhhhhdk....",
    "...khhksshksshhddk....",
    "...khksssssssshddk....",
    "....kssessssessdk.....",
    "....kssessssessdk.....",
    ".....kssssssssSk......",
    "......kSsssssSk.......",
    ".....kkkkSSkkkk.......",
    "....kaAcccccccaak.....",
    "...kaAAkccccckaaak....",
    "...kaakcCccccCkaak....",
    "...kCCkcCccccCkCCk....",
    "...ksskbbbbbbbkssk....",
    "...ksskcCcccCCkssk....",
    "....kkkcCcCcCCkkk.....",
    "......kppkkkppk.......",
    "......kppk.kppk.......",
    "......kppk.kppk.......",
    ".....kooOk.kooOk......",
    ".....kooOk.kooOk......",
    "....kkkkkk.kkkkkk.....",
]
BACK = FRONT[:6] + [
    "...khhhhhhhhhhhhdk....",
    "...khhhhhhhhhhhddk....",
    "...khhhhhhhhhhdddk....",
    "....khhhhhhhhhddk.....",
    "....khhhdhhhdhddk.....",
    ".....kddhhdhhddk......",
    "......kkdddddkk.......",
] + FRONT[13:]
for _i in (14, 15, 16, 17):
    BACK[_i] = BACK[_i].replace("A", "c")

BASEPAL = dict(
    k="241c22", s="efc29a", S="c98d6c", e="3a2830",
    h="a8a29a", H="d2ccc0", d="77716e",
    c="9a9a9a", C="70707a", a="b8b8b8", A="d8d8d8",
    b="55505a", p="6a6660", o="5b514a", O="3f3834",
    m="cfd6dd", n="8a94a6", g="d9a840", w="7a5235", r="b5403a",
)

FACTION_COLORS = {
    "blue": dict(c="3f5f96", C="2c4068", a="7996c2", A="b8cde8", r="c74640", accent="4aa8ff"),
    "red": dict(c="a83f3a", C="702525", a="c96e62", A="eb9f94", r="d9a840", accent="ff5252"),
    "amber": dict(c="b8842c", C="7d541c", a="d9ad52", A="f5d584", r="3f5f96", accent="ffca47"),
    "teal": dict(c="2f8278", C="1e5754", a="5ab0a4", A="96dbd0", r="b5403a", accent="47e6c9"),
}


def make_unit_sprite(unit_id, faction="blue", back=False):
    fc = FACTION_COLORS[faction]
    P = {**BASEPAL, **fc}
    if unit_id == "warrior":
        P.update(h="9e8b76", H="c9b79c", d="6b5c4d")
    elif unit_id == "scout":
        P.update(h="3d3a52", H="62607e", d="27243a")
    elif unit_id == "rider":
        P.update(h="c47a38", H="e8a764", d="80481e")
    elif unit_id == "archer":
        P.update(h="9a4f32", H="c8764a", d="663024")
    elif unit_id == "defender":
        P.update(h="9aa6b8", H="dde4ee", d="616c7d")
    elif unit_id == "swordsman":
        P.update(h="d8a848", H="f4d578", d="9c6b32")
    elif unit_id == "mystic":
        P.update(h="e4e0ee", H="ffffff", d="a49cbc")
    elif unit_id == "mortar":
        P.update(h="6b5a4e", H="948070", d="453932")

    if unit_id == "titan":
        return make_titan_sprite(P, back)
    if unit_id == "mortar":
        return make_mortar_sprite(P, back)
    if unit_id == "rider":
        return make_rider_sprite(P, back)

    im = Image.new("RGBA", (34, 44))
    d = ImageDraw.Draw(im)
    ox, oy = 6, 14

    def body():
        for y, row in enumerate(BACK if back else FRONT):
            for x, ch in enumerate(row):
                if ch != ".":
                    im.putpixel((x + ox, y + oy), C(P[ch]))

    def rect(b, col):
        d.rectangle(b, fill=C(P[col]), outline=INK)

    def weapon():
        if unit_id == "warrior":
            # Club/shortsword right + small round buckler left
            d.polygon([(3, 20), (6, 20), (6, 33), (3, 33)], fill=C(P["m"]), outline=INK)
            rect([2, 33, 7, 35], "g")
            d.ellipse([23, 25, 32, 35], fill=C(P["w"]), outline=INK)
            d.ellipse([25, 27, 30, 33], fill=C(P["c"]))
            d.point((27, 30), fill=C(P["g"]))
        elif unit_id == "swordsman":
            d.polygon([(3, 10), (5, 13), (5, 31), (2, 31), (2, 13)], fill=C(P["m"]), outline=INK)
            d.line([(4, 14), (4, 30)], fill=C(P["n"]))
            rect([0, 31, 7, 33], "g")
            rect([2, 33, 5, 37], "w")
        elif unit_id == "archer":
            d.arc([22, 13, 32, 41], 270, 90, fill=INK, width=3)
            d.arc([22, 14, 31, 40], 270, 90, fill=C(P["w"]))
            d.line([(27, 13), (27, 41)], fill=C("d8d0c0"))
        elif unit_id == "mystic":
            rect([26, 11, 28, 41], "w")
            d.ellipse([23, 6, 31, 13], fill=C("6fd0d8"), outline=INK)
            d.point([(25, 8), (26, 8), (25, 9)], fill=C("ffffff"))
        elif unit_id == "scout":
            for x in (6, 25):
                d.polygon([(x, 33), (x + 2, 33), (x + 2, 40), (x + 1, 42), (x, 40)], fill=C(P["m"]), outline=INK)
        elif unit_id == "defender":
            # Tall kite/tower shield
            d.polygon([(1, 20), (12, 20), (12, 36), (6, 40), (1, 36)], fill=C(P["m"]), outline=INK)
            d.polygon([(3, 22), (10, 22), (10, 35), (6, 38), (3, 35)], fill=C(P["c"]))
            d.line([(6, 22), (6, 37)], fill=C(P["g"]))
            d.line([(3, 28), (10, 28)], fill=C(P["g"]))

    if back:
        weapon()
    body()
    if unit_id == "swordsman" and back:
        d.polygon([(12, 28), (21, 28), (25, 39), (9, 39)], fill=C(P["r"]), outline=INK)
    if unit_id == "mystic":
        d.polygon([(11, 35), (22, 35), (24, 39), (9, 39)], fill=C(P["c"]), outline=INK)
        d.polygon([(8, 19), (17, 3), (22, 5), (20, 9), (26, 19)], fill=C(P["c"]), outline=INK)
        d.polygon([(4, 20), (16, 16), (30, 20), (17, 22)], fill=C(P["a"]), outline=INK)
        d.line([(10, 18), (23, 18)], fill=C(P["g"]), width=2)
    if unit_id == "archer":
        d.polygon([(8, 18), (14, 11), (22, 13), (27, 19), (9, 19)], fill=C(P["c"]), outline=INK)
        d.line([(22, 14), (29, 7)], fill=C("e9e2d0"), width=2)
    if unit_id == "scout":
        rect([9, 19, 24, 21], "r")
        d.line([(24, 21), (28, 25)], fill=C(P["r"]), width=2)
    if unit_id == "defender":
        # Iron helmet crest
        d.polygon([(10, 17), (17, 10), (24, 17)], fill=C(P["m"]), outline=INK)
        d.rectangle([15, 7, 19, 12], fill=C(P["r"]), outline=INK)
    if not back:
        weapon()
    return im


def make_rider_sprite(P, back):
    im = Image.new("RGBA", (34, 44))
    d = ImageDraw.Draw(im)
    # Compact mount body
    d.rounded_rectangle([6, 25, 28, 35], radius=3, fill=C("8a6142"), outline=INK)
    d.rectangle([23, 21, 30, 28], fill=C("9e7250"), outline=INK)  # horse head
    d.point((28, 23), fill=INK)
    for lx in (9, 13, 21, 25):
        d.rectangle([lx, 35, lx + 2, 42], fill=C("5a3f2e"), outline=INK)
    # Saddle blanket in faction color
    d.rectangle([12, 25, 22, 31], fill=C(P["c"]), outline=INK)
    # Rider upper body
    d.ellipse([12, 11, 22, 20], fill=C(P["s"]), outline=INK)
    d.arc([12, 10, 22, 18], 180, 360, fill=C(P["c"]), width=4)
    d.rectangle([13, 20, 21, 27], fill=C(P["c"]), outline=INK)
    if not back:
        d.point([(15, 16), (19, 16)], fill=INK)
    # Diagonal lance
    d.line([(3, 7), (26, 28)], fill=INK, width=3)
    d.line([(4, 8), (25, 27)], fill=C(P["w"]), width=1)
    d.polygon([(1, 5), (6, 7), (4, 11)], fill=C(P["m"]), outline=INK)
    d.polygon([(7, 10), (13, 12), (9, 16)], fill=C(P["r"]), outline=INK)
    return im


def make_mortar_sprite(P, back):
    im = Image.new("RGBA", (34, 44))
    d = ImageDraw.Draw(im)
    # Wooden siege carriage + iron barrel
    d.rectangle([7, 29, 27, 36], fill=C("7a5235"), outline=INK)
    d.rectangle([10, 27, 24, 30], fill=C(P["c"]), outline=INK)
    # Barrel angled upward
    d.polygon([(10, 28), (19, 16), (26, 20), (18, 31)], fill=C("525663"), outline=INK)
    d.ellipse([19, 15, 26, 21], fill=C("241c22"), outline=C("a8b0bf"))
    # Spoked wheels
    for wx in (10, 24):
        d.ellipse([wx - 5, 31, wx + 5, 41], fill=C("5a3f2e"), outline=INK)
        d.ellipse([wx - 2, 34, wx + 2, 38], fill=C("cfd6dd"), outline=INK)
    # Operator helmet behind carriage
    d.ellipse([4, 19, 13, 28], fill=C(P["c"]), outline=INK)
    return im


def make_titan_sprite(P, back):
    im = Image.new("RGBA", (42, 52))
    d = ImageDraw.Draw(im)
    # Massive armored colossus
    d.rectangle([10, 18, 32, 37], fill=C(P["c"]), outline=INK)
    d.rectangle([13, 21, 29, 34], fill=C(P["a"]), outline=INK)
    d.rectangle([17, 25, 25, 31], fill=C("ffd54f"), outline=INK)
    # Pauldrons & fists
    d.ellipse([3, 16, 13, 26], fill=C(P["m"]), outline=INK)
    d.ellipse([29, 16, 39, 26], fill=C(P["m"]), outline=INK)
    d.rectangle([3, 26, 10, 38], fill=C(P["C"]), outline=INK)
    d.rectangle([32, 26, 39, 38], fill=C(P["C"]), outline=INK)
    # Head & crown
    d.rectangle([14, 7, 28, 18], fill=C(P["m"]), outline=INK)
    if not back:
        d.rectangle([17, 11, 25, 14], fill=C("38e8ff"), outline=INK)
    # Legs
    d.rectangle([11, 37, 19, 49], fill=C(P["C"]), outline=INK)
    d.rectangle([23, 37, 31, 49], fill=C(P["C"]), outline=INK)
    return im


def make_mob_sprite(mob_id):
    im = Image.new("RGBA", (38, 46))
    d = ImageDraw.Draw(im)
    if mob_id == "dire_boar":
        # Shaggy fantasy Dire Boar with curved ivory tusks & bristled ridge
        d.ellipse([5, 20, 31, 37], fill=C("5c3d30"), outline=INK)
        d.ellipse([8, 22, 27, 32], fill=C("785240"))
        # Bristled ridge mane along back
        for sx in (10, 14, 18, 22):
            d.polygon([(sx, 15), (sx + 3, 21), (sx - 2, 21)], fill=C("3d2922"), outline=INK)
        # Head, snout, ears & fierce eye
        d.ellipse([21, 21, 34, 34], fill=C("6b4738"), outline=INK)
        d.polygon([(22, 18), (25, 22), (20, 22)], fill=C("4a3026"), outline=INK)  # ear
        d.rectangle([31, 27, 36, 33], fill=C("b57b6b"), outline=INK)  # snout
        d.point([(27, 25), (28, 25)], fill=C("ffca47"))  # fierce eye
        # Curved ivory tusk
        d.polygon([(29, 32), (37, 25), (34, 34)], fill=C("f1e6c8"), outline=INK)
        # Hooved legs
        for lx in (9, 14, 22, 26):
            d.rectangle([lx, 36, lx + 2, 42], fill=C("382620"), outline=INK)
    elif mob_id == "flame_imp":
        # Horned winged crimson fantasy Flame Imp holding a blazing fireball
        # Bat wings
        d.polygon([(14, 24), (3, 16), (6, 28), (13, 29)], fill=C("7d2828"), outline=INK)
        d.polygon([(24, 24), (35, 16), (32, 28), (25, 29)], fill=C("7d2828"), outline=INK)
        # Pointed tail
        d.line([(23, 34), (31, 37), (33, 33)], fill=INK, width=2)
        # Body & legs
        d.ellipse([13, 23, 25, 35], fill=C("b53a32"), outline=INK)
        d.rectangle([14, 34, 17, 40], fill=C("8c2924"), outline=INK)
        d.rectangle([21, 34, 24, 40], fill=C("8c2924"), outline=INK)
        # Head & horns
        d.ellipse([13, 14, 25, 25], fill=C("cc473b"), outline=INK)
        d.polygon([(14, 16), (10, 9), (17, 14)], fill=C("f1e6c8"), outline=INK)
        d.polygon([(24, 16), (28, 9), (21, 14)], fill=C("f1e6c8"), outline=INK)
        d.point([(16, 19), (17, 19), (21, 19), (22, 19)], fill=C("fff07c"))  # yellow eyes
        # Blazing fireball held overhead
        d.ellipse([15, 3, 23, 11], fill=C("ff7a1a"), outline=INK)
        d.ellipse([17, 5, 21, 9], fill=C("fff07c"))
    elif mob_id == "goblin_sapper":
        # Green fantasy Goblin Sapper hefting a sparking black-powder bomb
        # Big pointy goblin ears
        d.polygon([(11, 21), (3, 18), (10, 25)], fill=C("5f8a42"), outline=INK)
        d.polygon([(25, 21), (33, 18), (26, 25)], fill=C("5f8a42"), outline=INK)
        # Leather tunic body & boots
        d.rectangle([12, 27, 24, 37], fill=C("7a5235"), outline=INK)
        d.rectangle([12, 32, 24, 34], fill=C("4a3222"))  # belt
        d.rectangle([13, 37, 17, 42], fill=C("3f3834"), outline=INK)
        d.rectangle([19, 37, 23, 42], fill=C("3f3834"), outline=INK)
        # Goblin head & grinning eyes
        d.ellipse([11, 16, 25, 28], fill=C("6f9e4c"), outline=INK)
        d.point([(15, 21), (21, 21)], fill=C("ff4757"))
        d.line([(16, 25), (20, 25)], fill=C("f1e6c8"))  # toothy grin
        # Sparking black-powder bomb held high
        d.ellipse([21, 7, 32, 18], fill=C("383642"), outline=INK)
        d.point([(24, 10), (25, 10)], fill=C("7a788a"))
        d.line([(28, 7), (31, 4)], fill=C("d9c4a3"), width=2)
        d.point([(32, 3), (33, 4), (31, 2)], fill=C("fff07c"))  # spark!
    elif mob_id == "stone_troll":
        # Massive moss-shouldered fantasy Stone Troll with spiked timber club
        # Huge timber club on right
        d.polygon([(27, 6), (35, 8), (33, 28), (28, 28)], fill=C("7a5235"), outline=INK)
        d.point([(29, 10), (33, 13), (29, 17), (33, 21)], fill=C("cfd6dd"))  # iron spikes
        # Broad hunched rocky torso & loincloth
        d.polygon([(7, 16), (18, 11), (29, 16), (30, 35), (6, 35)], fill=C("7d7870"), outline=INK)
        d.polygon([(9, 18), (18, 14), (27, 18), (26, 31), (10, 31)], fill=C("99948a"))
        # Green moss patches on shoulders
        d.ellipse([6, 14, 15, 20], fill=C("567a3b"), outline=INK)
        d.ellipse([22, 14, 29, 19], fill=C("6f9446"), outline=INK)
        # Small fierce troll face & tusks
        d.ellipse([13, 10, 23, 19], fill=C("8b877c"), outline=INK)
        d.point([(16, 14), (20, 14)], fill=C("ffca47"))
        d.point([(15, 18), (21, 18)], fill=C("f1e6c8"))
        # Brown hide loincloth & heavy legs
        d.rectangle([9, 31, 27, 36], fill=C("6e473b"), outline=INK)
        d.rectangle([9, 36, 16, 44], fill=C("66615a"), outline=INK)
        d.rectangle([20, 36, 27, 44], fill=C("66615a"), outline=INK)
    elif mob_id == "chain_wraith":
        # Hooded spectral fantasy Wraith swinging an iron soul-chain
        # Tattered dark-indigo cloak silhouette
        d.polygon([(19, 6), (28, 17), (26, 36), (22, 41), (19, 36), (15, 41), (11, 36), (10, 17)], fill=C("2d2945"), outline=INK)
        d.polygon([(14, 14), (24, 14), (19, 24)], fill=C("130f1c"))  # dark hood void
        d.point([(16, 18), (22, 18)], fill=C("6fd0d8"))  # glowing ghostly eyes
        # Spectral shoulder mantle
        d.polygon([(10, 20), (19, 17), (28, 20), (26, 25), (12, 25)], fill=C("444066"), outline=INK)
        # Glowing spectral iron chain & hook
        for cx, cy in [(7, 25), (5, 29), (4, 33), (30, 24), (33, 28)]:
            d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=C("8a94a6"), outline=INK)
        d.polygon([(33, 28), (36, 33), (31, 35)], fill=C("8ef6ff"), outline=INK)  # spectral hook
    elif mob_id == "cinder_dragon":
        # Iconic winged crimson & charcoal fantasy Cinder Dragon boss
        # Spread leathery dragon wings
        d.polygon([(15, 20), (2, 8), (4, 24), (13, 27)], fill=C("782424"), outline=INK)
        d.polygon([(22, 20), (36, 8), (34, 24), (24, 27)], fill=C("782424"), outline=INK)
        d.line([(15, 20), (3, 12)], fill=C("b53a32"), width=1)
        d.line([(22, 20), (35, 12)], fill=C("b53a32"), width=1)
        # Coiled crimson dragon body & golden ribbed belly
        d.ellipse([7, 24, 31, 41], fill=C("9e2c28"), outline=INK)
        d.rectangle([14, 25, 23, 39], fill=C("e8b954"), outline=INK)
        for by in (28, 32, 36):
            d.line([(15, by), (22, by)], fill=C("b07a2c"))
        # Dragon neck, fierce horned head & fiery jaws
        d.polygon([(13, 25), (16, 10), (24, 10), (24, 25)], fill=C("b5362f"), outline=INK)
        d.polygon([(16, 9), (32, 12), (29, 19), (16, 18)], fill=C("cc4237"), outline=INK)
        # Curved ivory horns
        d.line([(17, 10), (12, 3)], fill=C("f1e6c8"), width=2)
        d.line([(22, 10), (22, 3)], fill=C("f1e6c8"), width=2)
        # Glowing golden eye & flame breath ember
        d.point([(23, 13), (24, 13)], fill=C("fff07c"))
        d.point([(32, 15), (34, 16), (33, 14)], fill=C("ff7a1a"))
        # Claws
        d.rectangle([10, 39, 15, 43], fill=C("5c1c1c"), outline=INK)
        d.rectangle([23, 39, 28, 43], fill=C("5c1c1c"), outline=INK)
    return im


def make_structure_sprite(kind):
    im = Image.new("RGBA", (W, PAD + H + D))
    d = ImageDraw.Draw(im)
    cx, cy = W // 2, PAD + H // 2 + 2

    def iso_house(x, y, w, h, roof_col, wall_col="d9ccb4"):
        d.rectangle([x - w, y - h, x + w, y], fill=C(wall_col), outline=INK)
        d.rectangle([x, y - h, x + w, y], fill=C("bfb098"), outline=INK)
        d.polygon([(x - w - 2, y - h), (x, y - h - w - 2), (x + w + 2, y - h)], fill=C(roof_col), outline=INK)

    if kind == "village":
        iso_house(cx - 7, cy + 2, 6, 7, "8f5d47")
        iso_house(cx + 8, cy + 4, 5, 6, "7a5235")
    elif kind.startswith("city_l"):
        lvl = int(kind[-1])
        iso_house(cx, cy + 2, 8 + min(lvl, 3), 10 + lvl * 3, "b5403a", "e2d8c5")
        if lvl >= 2:
            iso_house(cx - 13, cy + 5, 5, 7, "8f5d47")
            iso_house(cx + 13, cy + 5, 5, 7, "8f5d47")
        if lvl >= 3:
            iso_house(cx - 6, cy - 6, 5, 9, "c98c2e")
        if lvl >= 4:
            iso_house(cx + 8, cy - 5, 5, 11, "3f5f96")
        if lvl >= 5:
            # Golden spire crown
            d.polygon([(cx - 3, cy - 26), (cx, cy - 36), (cx + 3, cy - 26)], fill=C("ffd54f"), outline=INK)
    elif kind == "city_wall":
        # Crenellated stone perimeter around diamond
        pts = [(cx, PAD + 3), (W - 6, PAD + H // 2), (cx, PAD + H - 3), (6, PAD + H // 2)]
        for i in range(4):
            a, b = pts[i], pts[(i + 1) % 4]
            d.line([a, b], fill=INK, width=5)
            d.line([a, b], fill=C("a5a092"), width=3)
    elif kind == "lumber_hut":
        iso_house(cx, cy + 3, 7, 7, "6e473b", "a37b56")
        d.rectangle([cx + 8, cy - 1, cx + 14, cy + 3], fill=C("7a5235"), outline=INK)
    elif kind == "sawmill":
        iso_house(cx, cy + 4, 10, 10, "7d7468", "c2b6a3")  # fireproof stone roof
        d.ellipse([cx + 7, cy - 6, cx + 15, cy + 2], fill=C("cfd6dd"), outline=INK)
    elif kind == "farm":
        for i in range(-12, 13, 6):
            d.line([(cx + i - 6, cy + 3), (cx + i + 6, cy - 3)], fill=C("8f6839"), width=2)
            d.line([(cx + i - 5, cy + 1), (cx + i + 5, cy - 4)], fill=C("e3be54"), width=2)
    elif kind == "windmill":
        d.polygon([(cx - 6, cy + 4), (cx - 4, cy - 16), (cx + 4, cy - 16), (cx + 6, cy + 4)], fill=C("d9ccb4"), outline=INK)
        for dx, dy in [(-11, -11), (11, 11), (-11, 11), (11, -11)]:
            d.line([(cx, cy - 13), (cx + dx, cy - 13 + dy)], fill=INK, width=3)
            d.line([(cx, cy - 13), (cx + dx, cy - 13 + dy)], fill=C("f1ead0"), width=1)
    elif kind == "mine":
        d.polygon([(cx - 10, cy + 5), (cx, cy - 9), (cx + 10, cy + 5)], fill=C("625a52"), outline=INK)
        d.rectangle([cx - 4, cy - 2, cx + 4, cy + 5], fill=INK)
        d.line([(cx - 5, cy - 2), (cx + 5, cy - 2)], fill=C("8a6142"), width=2)
    elif kind == "forge":
        iso_house(cx, cy + 4, 9, 9, "4b444c", "8b877c")
        d.rectangle([cx + 4, cy - 18, cx + 9, cy - 5], fill=C("544d46"), outline=INK)
        d.ellipse([cx - 3, cy - 2, cx + 3, cy + 3], fill=C("ff7a1a"), outline=INK)
    elif kind in ("port", "war_harbor"):
        d.polygon([(cx - 14, cy + 1), (cx + 2, cy - 7), (cx + 14, cy - 1), (cx - 2, cy + 7)], fill=C("8a6142"), outline=INK)
        if kind == "war_harbor":
            iso_house(cx - 2, cy - 2, 6, 8, "3f5f96", "a5a092")
    elif kind in ("market", "grand_exchange"):
        iso_house(cx, cy + 4, 10, 8, "c98c2e" if kind == "market" else "ffd54f", "e8dec8")
        d.rectangle([cx - 12, cy - 2, cx - 7, cy + 4], fill=C("b5403a"), outline=INK)
        d.rectangle([cx + 7, cy - 2, cx + 12, cy + 4], fill=C("3f5f96"), outline=INK)
    elif kind in ("watchpost", "overwatch_tower"):
        h = 16 if kind == "watchpost" else 24
        d.rectangle([cx - 5, cy - h, cx + 5, cy + 4], fill=C("8b877c"), outline=INK)
        d.rectangle([cx - 7, cy - h - 4, cx + 7, cy - h + 1], fill=C("a5a092"), outline=INK)
        if kind == "overwatch_tower":
            d.ellipse([cx - 3, cy - h - 9, cx + 3, cy - h - 3], fill=C("ff5252"), outline=INK)
    elif kind in ("reliquary", "grand_shrine"):
        d.polygon([(cx - 11, cy + 5), (cx, cy - 1), (cx + 11, cy + 5), (cx, cy + 10)], fill=C("b8b2a6"), outline=INK)
        h = 14 if kind == "reliquary" else 20
        d.rectangle([cx - 6, cy - h, cx - 3, cy + 4], fill=C("e2d8c5"), outline=INK)
        d.rectangle([cx + 3, cy - h, cx + 6, cy + 4], fill=C("e2d8c5"), outline=INK)
        d.polygon([(cx - 9, cy - h), (cx, cy - h - 7), (cx + 9, cy - h)], fill=C("c84bff" if kind == "reliquary" else "ffd54f"), outline=INK)
    elif kind in ("road", "stone_causeway"):
        col = "b59e7a" if kind == "road" else "a5a092"
        d.line([(cx - 18, cy - 9), (cx + 18, cy + 9)], fill=INK, width=7)
        d.line([(cx - 18, cy - 9), (cx + 18, cy + 9)], fill=C(col), width=5)
        d.line([(cx - 18, cy + 9), (cx + 18, cy - 9)], fill=INK, width=7)
        d.line([(cx - 18, cy + 9), (cx + 18, cy - 9)], fill=C(col), width=5)
    elif kind in ("firebreak_trench", "oil_moat"):
        fill_c = "3b2d24" if kind == "firebreak_trench" else "1d1629"
        d.polygon([(cx, cy - 9), (cx + 18, cy), (cx, cy + 9), (cx - 18, cy)], fill=C(fill_c), outline=INK)
        if kind == "oil_moat":
            d.line([(cx - 6, cy), (cx + 6, cy - 2)], fill=C("6a4c8a"), width=2)
    elif kind == "ancient_armory":
        d.rectangle([cx - 8, cy - 4, cx + 8, cy + 5], fill=C("8b877c"), outline=INK)
        d.polygon([(cx, cy - 18), (cx + 6, cy - 11), (cx, cy - 4), (cx - 6, cy - 11)], fill=C("38e8ff"), outline=INK)
        d.point([(cx, cy - 12), (cx - 1, cy - 11)], fill=C("ffffff"))
    elif kind == "elemental_brazier":
        d.polygon([(cx - 7, cy + 4), (cx - 9, cy - 5), (cx + 9, cy - 5), (cx + 7, cy + 4)], fill=C("625a52"), outline=INK)
        d.polygon([(cx, cy - 19), (cx + 6, cy - 6), (cx - 6, cy - 6)], fill=C("ff7a1a"), outline=INK)
        d.polygon([(cx, cy - 14), (cx + 3, cy - 7), (cx - 3, cy - 7)], fill=C("fff07c"))
    elif kind == "forgotten_vault":
        d.rectangle([cx - 8, cy - 6, cx + 8, cy + 4], fill=C("7a5235"), outline=INK)
        d.rectangle([cx - 8, cy - 6, cx + 8, cy - 2], fill=C("d9a840"), outline=INK)
        d.rectangle([cx - 2, cy - 3, cx + 2, cy + 1], fill=C("fff07c"), outline=INK)
    elif kind == "scholars_obelisk":
        d.polygon([(cx - 5, cy + 5), (cx - 3, cy - 22), (cx, cy - 27), (cx + 3, cy - 22), (cx + 5, cy + 5)], fill=C("7d7468"), outline=INK)
        d.line([(cx, cy - 18), (cx, cy - 4)], fill=C("38e8ff"), width=2)
    elif kind == "abandoned_foundry":
        d.rectangle([cx - 9, cy - 5, cx + 9, cy + 4], fill=C("544d46"), outline=INK)
        d.polygon([(cx - 6, cy - 5), (cx + 6, cy - 5), (cx + 3, cy - 12), (cx - 3, cy - 12)], fill=C("8b877c"), outline=INK)
        d.line([(cx - 2, cy - 12), (cx + 5, cy - 19)], fill=C("ffd54f"), width=2)
    elif kind == "watchmans_spire":
        d.polygon([(cx - 6, cy + 5), (cx - 2, cy - 24), (cx + 2, cy - 24), (cx + 6, cy + 5)], fill=C("a5a092"), outline=INK)
        d.ellipse([cx - 4, cy - 30, cx + 4, cy - 22], fill=C("fff07c"), outline=INK)
    return im


def make_relic_token(relic_id):
    colors = {
        "ember_torch": ("ff7a1a", "fff07c"),
        "kinetic_gauntlet": ("8ef6ff", "ffffff"),
        "storm_conduit": ("2de2e6", "e0ffff"),
        "void_singularity": ("c84bff", "ff6ec7"),
        "judgment_crest": ("ffd54f", "fffbe6"),
        "frost_sigil": ("80e5ff", "f0ffff"),
    }
    c1, c2 = colors[relic_id]
    im = Image.new("RGBA", (20, 20))
    d = ImageDraw.Draw(im)
    d.polygon([(10, 2), (17, 10), (10, 18), (3, 10)], fill=C(c1), outline=INK)
    d.polygon([(10, 5), (14, 10), (10, 15), (6, 10)], fill=C(c2))
    return im


def build_all():
    # 1. Tiles
    tile_variants = {
        "field": 3, "forest": 3, "burning_forest": 2, "ash": 1,
        "mountain": 2, "desert": 2, "beach": 1, "water": 2,
        "ice": 1, "cracked_ice": 1, "void": 1, "fog": 1,
    }
    for kind, count in tile_variants.items():
        for i in range(count):
            save_img(make_tile(kind, seed=i * 13 + len(kind)), "tiles", f"{kind}_{i}.png")

    for res in ("fruit", "animal", "fish", "crop", "ore"):
        save_img(make_resource_overlay(res), "tiles", f"resource_{res}.png")

    # 2. Units (all 9 classes x 4 factions x front/back)
    unit_ids = ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic", "titan"]
    for faction in FACTION_COLORS:
        for uid in unit_ids:
            save_img(make_unit_sprite(uid, faction, False), "units", faction, f"{uid}_front.png")
            save_img(make_unit_sprite(uid, faction, True), "units", faction, f"{uid}_back.png")

    # 3. Fantasy Monsters
    mob_ids = ["dire_boar", "flame_imp", "goblin_sapper", "stone_troll", "chain_wraith", "cinder_dragon"]
    for mid in mob_ids:
        save_img(make_mob_sprite(mid), "mobs", f"{mid}.png")

    # 4. Structures & Ruins
    struct_ids = [
        "village", "city_l1", "city_l2", "city_l3", "city_l4", "city_l5", "city_wall",
        "lumber_hut", "sawmill", "farm", "windmill", "mine", "forge",
        "port", "war_harbor", "market", "grand_exchange", "watchpost", "overwatch_tower",
        "reliquary", "grand_shrine", "road", "stone_causeway", "firebreak_trench", "oil_moat",
        "ancient_armory", "elemental_brazier", "forgotten_vault",
        "scholars_obelisk", "abandoned_foundry", "watchmans_spire",
    ]
    for sid in struct_ids:
        save_img(make_structure_sprite(sid), "structures", f"{sid}.png")

    # 5. Relic tokens
    for rid in ("ember_torch", "kinetic_gauntlet", "storm_conduit", "void_singularity", "judgment_crest", "frost_sigil"):
        save_img(make_relic_token(rid), "relics", f"{rid}.png")

    # 6. QA Contact Sheet
    sheet = Image.new("RGBA", (540, 320), BG)
    x = 8
    for t in ("forest", "burning_forest", "ash", "field", "mountain", "ice", "cracked_ice"):
        sheet.alpha_composite(make_tile(t, 0), (x, 8))
        x += 75
    x = 8
    for u in unit_ids[:8]:
        sheet.alpha_composite(make_unit_sprite(u, "blue", False), (x, 120))
        x += 46
    x = 8
    for m in mob_ids:
        sheet.alpha_composite(make_mob_sprite(m), (x, 180))
        x += 52
    x = 8
    for s in ("city_l3", "sawmill", "forge", "ancient_armory", "reliquary", "overwatch_tower"):
        sheet.alpha_composite(make_structure_sprite(s), (x, 215))
        x += 78
    qa_path = os.path.join(os.path.dirname(__file__), "preview_contact_sheet.png")
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(qa_path)
    print(f"Generated all sprites into {OUT_SPRITES}")
    print(f"Saved QA sheet: {qa_path}")


if __name__ == "__main__":
    build_all()
