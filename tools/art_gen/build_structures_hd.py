"""
PolyBreach High-Detail 2:1 Isometric Structure Pipeline (144x192, exact 2x of 72x96).
- Directly extracts the 6 reference structures from temp/structures_reference.png
  (city_l5, city_wall, farm, lumber_hut, village, windmill) with zero text labels.
- Generates all 25 remaining medieval structures in true 2:1 isometric projection
  using the exact sampled limestone/timber/thatch/crimson/gold/blue/ink palette.
- Exports all 31 PNGs to assets/sprites/structures/ + QA sheet tools/art_gen/structures_showcase.png.
"""
import math
import os
import random
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
REF_PATH = os.path.join(ROOT, "temp", "structures_reference.png")
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")

# Exact 2x tile geometry (maps cleanly onto 72x96 tile origin in BoardView.gd)
W, H, D, PAD = 144, 72, 40, 80
CANVAS_W, CANVAS_H = W, PAD + H + D  # 144 x 192
CX, CY = W // 2, PAD + H // 2        # Diamond center = (72, 116)


def C(hex_str, a=255):
    return tuple(int(hex_str[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


# Exact palette sampled from temp/structures_reference.png
INK = C("282020")
STONE_TOP = C("c8b898")
STONE_L = C("b8a888")
STONE_R = C("8a7a68")
STONE_D = C("62564a")
STONE_MORTAR = C("6e6256")
PALE_TOP = C("ded5c2")
PALE_L = C("cec2ab")
PALE_R = C("9e927f")

WOOD_TOP = C("b88856")
WOOD_L = C("9e6e40")
WOOD_R = C("734c2a")
WOOD_D = C("4f331c")

THATCH_L = C("dfb85a")
THATCH_R = C("b58c38")

ROOF_RED_L = C("c95044")
ROOF_RED_R = C("96342e")
ROOF_GOLD_L = C("e3b242")
ROOF_GOLD_R = C("b58328")
ROOF_BLUE_L = C("4e80b8")
ROOF_BLUE_R = C("345a8a")
ROOF_SLATE_L = C("6b707c")
ROOF_SLATE_R = C("4b4f5a")
ROOF_VIOLET_L = C("8a549c")
ROOF_VIOLET_R = C("5e3570")

GRASS_MOSS = C("5f8540")
WATER_L = C("4a8cac")
WATER_D = C("2a5a80")
OIL_DARK = C("241e2e")
OIL_SHEEN = C("5a4475")
FIRE_OUT = C("ff7a1a")
FIRE_IN = C("fff07c")
CYAN_GLOW = C("56e8ff")
CYAN_CORE = C("e8ffff")
GOLD_GLOW = C("ffd54f")


def iso(u: float, v: float, z: float = 0.0):
    """Project normalized diamond coords u,v in [-1, 1] and height z (px) to 144x192 screen coords.
    u = +1 goes SE (down-right), v = +1 goes SW (down-left).
    """
    x = CX + (u - v) * (W * 0.25)
    y = CY + (u + v) * (H * 0.25) - z
    return (int(round(x)), int(round(y)))


class IsoBuilder:
    def __init__(self, seed=0):
        self.im = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.im)
        self.r = random.Random(seed)

    def poly(self, pts, fill, outline=INK):
        self.d.polygon(pts, fill=fill, outline=outline)

    def line(self, p0, p1, fill=INK, width=1):
        self.d.line([p0, p1], fill=fill, width=width)

    def box(self, u0, v0, u1, v1, z0, z1, top_c=STONE_TOP, left_c=STONE_L, right_c=STONE_R, bricks=True, door=None, windows=0):
        """Draw a true 2:1 isometric 3D box (u0<u1, v0<v1, z0<z1)."""
        # Corners on bottom & top
        t_n = iso(u0, v0, z1)
        t_e = iso(u1, v0, z1)
        t_s = iso(u1, v1, z1)
        t_w = iso(u0, v1, z1)
        b_e = iso(u1, v0, z0)
        b_s = iso(u1, v1, z0)
        b_w = iso(u0, v1, z0)

        # Left visible face (v = v1, facing SW/left-front)
        self.poly([t_w, t_s, b_s, b_w], fill=left_c, outline=INK)
        # Right visible face (u = u1, facing SE/right-front)
        self.poly([t_s, t_e, b_e, b_s], fill=right_c, outline=INK)
        # Top face
        self.poly([t_n, t_e, t_s, t_w], fill=top_c, outline=INK)

        # Horizontal masonry brick courses
        if bricks and (z1 - z0) >= 8:
            step = 5
            for zb in range(int(z0) + step, int(z1) - 1, step):
                self.line(iso(u0, v1, zb), iso(u1, v1, zb), fill=STONE_MORTAR, width=1)
                self.line(iso(u1, v0, zb), iso(u1, v1, zb), fill=STONE_D, width=1)
                # Subtle brick stagger tick
                mid_u = u0 + (u1 - u0) * (0.35 if (zb // step) % 2 == 0 else 0.65)
                mid_v = v0 + (v1 - v0) * (0.35 if (zb // step) % 2 == 0 else 0.65)
                self.line(iso(mid_u, v1, zb), iso(mid_u, v1, min(z1 - 1, zb + step)), fill=STONE_MORTAR, width=1)
                self.line(iso(u1, mid_v, zb), iso(u1, mid_v, min(z1 - 1, zb + step)), fill=STONE_D, width=1)

        # Arched doorway
        if door == "sw":
            du = (u0 + u1) * 0.5
            dw = (u1 - u0) * 0.22
            dh = min(11, (z1 - z0) * 0.65)
            p_bl = iso(du - dw, v1, z0)
            p_br = iso(du + dw, v1, z0)
            p_tr = iso(du + dw, v1, z0 + dh)
            p_tl = iso(du - dw, v1, z0 + dh)
            self.poly([p_bl, p_br, p_tr, p_tl], fill=WOOD_D, outline=INK)
        elif door == "se":
            dv = (v0 + v1) * 0.5
            dw = (v1 - v0) * 0.22
            dh = min(11, (z1 - z0) * 0.65)
            p_bl = iso(u1, dv + dw, z0)
            p_br = iso(u1, dv - dw, z0)
            p_tr = iso(u1, dv - dw, z0 + dh)
            p_tl = iso(u1, dv + dw, z0 + dh)
            self.poly([p_bl, p_br, p_tr, p_tl], fill=WOOD_D, outline=INK)

        # Small medieval dark slit/arch windows
        if windows > 0 and (z1 - z0) >= 12:
            for i in range(windows):
                frac = float(i + 1) / float(windows + 1)
                wz = z0 + (z1 - z0) * 0.58
                wx, wy = iso(u0 + (u1 - u0) * frac, v1, wz)
                self.d.rectangle([wx - 2, wy - 3, wx + 1, wy + 2], fill=INK)
                rx, ry = iso(u1, v0 + (v1 - v0) * frac, wz)
                self.d.rectangle([rx - 1, ry - 3, rx + 2, ry + 2], fill=INK)

    def battlements(self, u0, v0, u1, v1, z_base, h=4):
        """Draw crenellated stone merlons around top rim of a tower/wall."""
        # Back edges first, then front edges for crisp painter order
        for frac in (0.0, 0.5, 1.0):
            u = u0 + (u1 - u0) * frac
            v = v0 + (v1 - v0) * frac
            ms = 0.14 * min(u1 - u0, v1 - v0)
            if frac < 1.0:
                self.box(u, v0, min(u1, u + ms * 2.2), v0 + ms * 1.8, z_base, z_base + h, STONE_TOP, STONE_L, STONE_R, bricks=False)
                self.box(u0, v, u0 + ms * 1.8, min(v1, v + ms * 2.2), z_base, z_base + h, STONE_TOP, STONE_L, STONE_R, bricks=False)
        for frac in (0.0, 0.45, 0.85):
            u = u0 + (u1 - u0) * frac
            v = v0 + (v1 - v0) * frac
            ms = 0.15 * min(u1 - u0, v1 - v0)
            self.box(u, v1 - ms * 1.6, min(u1, u + ms * 2.0), v1, z_base, z_base + h, STONE_TOP, STONE_L, STONE_R, bricks=False)
            self.box(u1 - ms * 1.6, v, u1, min(v1, v + ms * 2.0), z_base, z_base + h, STONE_TOP, STONE_L, STONE_R, bricks=False)

    def gable_roof(self, u0, v0, u1, v1, z_base, peak_h, col_l=WOOD_L, col_r=WOOD_R, axis="u"):
        """Draw a pitched medieval gable roof with overhang."""
        ov = 0.06
        u0, v0, u1, v1 = u0 - ov, v0 - ov, u1 + ov, v1 + ov
        if axis == "u":
            vm = (v0 + v1) * 0.5
            r0 = iso(u0, vm, z_base + peak_h)
            r1 = iso(u1, vm, z_base + peak_h)
            c_n = iso(u0, v0, z_base)
            c_e = iso(u1, v0, z_base)
            c_s = iso(u1, v1, z_base)
            c_w = iso(u0, v1, z_base)
            # Back slope, front SW slope, and SE gable triangle
            self.poly([r0, r1, c_e, c_n], fill=col_r, outline=INK)
            self.poly([r0, r1, c_s, c_w], fill=col_l, outline=INK)
            self.poly([r1, c_e, c_s], fill=STONE_R, outline=INK)
            # Roof shingle ribs
            for t in (0.25, 0.5, 0.75):
                p_top = iso(u0 + (u1 - u0) * t, vm, z_base + peak_h)
                p_bot = iso(u0 + (u1 - u0) * t, v1, z_base)
                self.line(p_top, p_bot, fill=col_r, width=1)
        else:
            um = (u0 + u1) * 0.5
            r0 = iso(um, v0, z_base + peak_h)
            r1 = iso(um, v1, z_base + peak_h)
            c_n = iso(u0, v0, z_base)
            c_e = iso(u1, v0, z_base)
            c_s = iso(u1, v1, z_base)
            c_w = iso(u0, v1, z_base)
            self.poly([r0, r1, c_w, c_n], fill=col_l, outline=INK)
            self.poly([r0, r1, c_s, c_e], fill=col_r, outline=INK)
            self.poly([r1, c_w, c_s], fill=STONE_L, outline=INK)

    def spire(self, u0, v0, u1, v1, z_base, spire_h, col_l=ROOF_RED_L, col_r=ROOF_RED_R, flag_col=None):
        """Draw a 4-sided pointed medieval castle spire roof + optional pennant flag."""
        ov = 0.05
        u0, v0, u1, v1 = u0 - ov, v0 - ov, u1 + ov, v1 + ov
        um, vm = (u0 + u1) * 0.5, (v0 + v1) * 0.5
        apex = iso(um, vm, z_base + spire_h)
        c_e = iso(u1, v0, z_base)
        c_s = iso(u1, v1, z_base)
        c_w = iso(u0, v1, z_base)
        self.poly([apex, c_w, c_s], fill=col_l, outline=INK)
        self.poly([apex, c_s, c_e], fill=col_r, outline=INK)
        # Subtle golden finial
        self.d.ellipse([apex[0] - 2, apex[1] - 2, apex[0] + 2, apex[1] + 2], fill=ROOF_GOLD_L, outline=INK)
        if flag_col is not None:
            pole_top = (apex[0], apex[1] - 11)
            self.line(apex, pole_top, fill=INK, width=2)
            self.poly([pole_top, (pole_top[0] + 10, pole_top[1] + 2), (pole_top[0] + 8, pole_top[1] + 5), (pole_top[0], pole_top[1] + 5)], fill=flag_col, outline=INK)

    def dome(self, u, v, z_base, rx, ry, col_l, col_r):
        cx, cy = iso(u, v, z_base)
        self.d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry // 2], fill=col_r, outline=INK)
        self.d.chord([cx - rx + 2, cy - ry + 1, cx + rx // 2, cy + ry // 2 - 2], 140, 320, fill=col_l)
        self.d.line([(cx, cy - ry), (cx, cy - ry - 7)], fill=INK, width=2)
        self.d.ellipse([cx - 2, cy - ry - 9, cx + 2, cy - ry - 5], fill=ROOF_GOLD_L, outline=INK)

    def smoke(self, u, v, z_start):
        sx, sy = iso(u, v, z_start)
        for i, (dx, dy, rad, a) in enumerate([(2, -5, 4, 150), (6, -11, 5, 115), (12, -17, 6, 80)]):
            self.d.ellipse([sx + dx - rad, sy + dy - rad, sx + dx + rad, sy + dy + rad], fill=(225, 222, 218, a))

    def fence(self, u0, v0, u1, v1, z=0, posts=4):
        for i in range(posts):
            t = float(i) / float(max(posts - 1, 1))
            u = u0 + (u1 - u0) * t
            v = v0 + (v1 - v0) * t
            p0 = iso(u, v, z)
            p1 = iso(u, v, z + 7)
            self.line(p0, p1, fill=INK, width=3)
            self.line(p0, p1, fill=WOOD_L, width=1)
        for rz in (z + 2, z + 5):
            self.line(iso(u0, v0, rz), iso(u1, v1, rz), fill=INK, width=3)
            self.line(iso(u0, v0, rz), iso(u1, v1, rz), fill=WOOD_TOP, width=1)


# ---------- 1. Extract the 6 exact structures from temp/structures_reference.png ----------
def extract_reference_structures():
    im = Image.open(REF_PATH).convert("RGBA")
    cw, ch = im.width // 3, im.height // 2
    # Each entry: (grid_col, grid_row, out_name, target_w, bottom_y)
    # Diamond sits from y=80 (top) to y=152 (bottom), center y=116
    mapping = [
        (0, 0, "city_l5",    140, 152),
        (1, 0, "city_wall",  142, 152),
        (2, 0, "farm",       120, 146),
        (0, 1, "lumber_hut", 124, 148),
        (1, 1, "village",    132, 148),
        (2, 1, "windmill",   112, 148),
    ]
    for c, r, name, target_w, bottom_y in mapping:
        cell = im.crop((c * cw, r * ch, (c + 1) * cw, r * ch + 380))
        bbox = cell.getbbox()
        crop = cell.crop(bbox)
        scale = min(float(target_w) / float(crop.width), float(bottom_y - 6) / float(crop.height))
        nw = max(1, int(round(crop.width * scale)))
        nh = max(1, int(round(crop.height * scale)))
        resized = crop.resize((nw, nh), Image.LANCZOS)
        # Keep crisp pixel edges while preserving smooth chimney smoke alpha
        canvas = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
        ox = (CANVAS_W - nw) // 2
        oy = bottom_y - nh
        canvas.alpha_composite(resized, (ox, max(0, oy)))
        canvas.save(os.path.join(OUT_STRUCT, f"{name}.png"))
        print(f"Extracted reference: {name}.png ({nw}x{nh})")


# ---------- 2. Craft all 25 remaining structures in matching 144x192 2:1 isometric style ----------
def build_city_l1():
    b = IsoBuilder(1)
    b.fence(-0.65, 0.55, 0.35, 0.55, 0, 5)
    # Small timber-stone town hall + cozy side cottage
    b.box(-0.45, -0.45, 0.25, 0.20, 0, 20, STONE_TOP, STONE_L, STONE_R, door="sw", windows=1)
    b.gable_roof(-0.45, -0.45, 0.25, 0.20, 20, 13, WOOD_L, WOOD_R, axis="u")
    b.box(0.10, -0.25, 0.22, -0.12, 24, 34, STONE_TOP, STONE_L, STONE_R, bricks=False)
    b.smoke(0.16, -0.18, 35)
    b.box(0.15, 0.05, 0.62, 0.48, 0, 13, STONE_TOP, STONE_L, STONE_R, door="se")
    b.gable_roof(0.15, 0.05, 0.62, 0.48, 13, 9, THATCH_L, THATCH_R, axis="v")
    return b.im


def build_city_l2():
    b = IsoBuilder(2)
    # Two-story stone keep + two warm cottages + flag
    b.box(-0.55, -0.55, 0.15, 0.05, 0, 28, STONE_TOP, STONE_L, STONE_R, door="sw", windows=2)
    b.gable_roof(-0.55, -0.55, 0.15, 0.05, 28, 14, ROOF_RED_L, ROOF_RED_R, axis="u")
    b.box(0.05, -0.40, 0.58, 0.15, 0, 16, STONE_TOP, STONE_L, STONE_R, door="se", windows=1)
    b.gable_roof(0.05, -0.40, 0.58, 0.15, 16, 10, WOOD_L, WOOD_R, axis="v")
    b.box(-0.35, 0.18, 0.28, 0.62, 0, 14, STONE_TOP, STONE_L, STONE_R, door="sw", windows=1)
    b.gable_roof(-0.35, 0.18, 0.28, 0.62, 14, 9, THATCH_L, THATCH_R, axis="u")
    b.box(0.32, 0.25, 0.60, 0.52, 0, 9, STONE_TOP, STONE_L, STONE_R, bricks=False)  # well
    b.fence(-0.68, 0.20, -0.68, 0.68, 0, 4)
    return b.im


def build_city_l3():
    b = IsoBuilder(3)
    # Fortified medieval stone keep + red roof tower + gold side turret + cottages
    b.box(-0.62, -0.52, -0.22, -0.12, 0, 36, STONE_TOP, STONE_L, STONE_R, windows=1)
    b.spire(-0.62, -0.52, -0.22, -0.12, 36, 18, ROOF_GOLD_L, ROOF_GOLD_R, flag_col=ROOF_RED_L)
    b.box(-0.30, -0.55, 0.35, 0.12, 0, 34, STONE_TOP, STONE_L, STONE_R, door="sw", windows=2)
    b.battlements(-0.30, -0.55, 0.35, 0.12, 34, 4)
    b.spire(-0.22, -0.47, 0.27, 0.04, 38, 20, ROOF_RED_L, ROOF_RED_R)
    b.box(0.20, -0.15, 0.68, 0.35, 0, 18, STONE_TOP, STONE_L, STONE_R, door="se", windows=1)
    b.gable_roof(0.20, -0.15, 0.68, 0.35, 18, 10, WOOD_L, WOOD_R, axis="v")
    b.box(-0.48, 0.18, 0.12, 0.62, 0, 16, STONE_TOP, STONE_L, STONE_R, door="sw", windows=1)
    b.gable_roof(-0.48, 0.18, 0.12, 0.62, 16, 10, WOOD_L, WOOD_R, axis="u")
    return b.im


def build_city_l4():
    b = IsoBuilder(4)
    # Grand castle keep with red center spire + gold & blue flanking spires (matches reference CITY!)
    b.box(-0.68, -0.52, -0.32, -0.16, 0, 42, STONE_TOP, STONE_L, STONE_R, windows=1)
    b.spire(-0.68, -0.52, -0.32, -0.16, 42, 20, ROOF_GOLD_L, ROOF_GOLD_R, flag_col=ROOF_RED_L)
    b.box(0.24, -0.58, 0.60, -0.22, 0, 42, STONE_TOP, STONE_L, STONE_R, windows=1)
    b.spire(0.24, -0.58, 0.60, -0.22, 42, 20, ROOF_BLUE_L, ROOF_BLUE_R, flag_col=ROOF_BLUE_L)
    # Tall central crimson citadel keep
    b.box(-0.32, -0.52, 0.28, 0.08, 0, 48, STONE_TOP, STONE_L, STONE_R, door="sw", windows=2)
    b.battlements(-0.32, -0.52, 0.28, 0.08, 48, 4)
    b.spire(-0.28, -0.48, 0.24, 0.04, 52, 26, ROOF_RED_L, ROOF_RED_R, flag_col=ROOF_GOLD_L)
    # Foreground stone courtyard houses
    b.box(-0.52, 0.12, 0.05, 0.58, 0, 20, STONE_TOP, STONE_L, STONE_R, door="sw", windows=1)
    b.gable_roof(-0.52, 0.12, 0.05, 0.58, 20, 11, WOOD_L, WOOD_R, axis="u")
    b.box(0.14, 0.05, 0.68, 0.52, 0, 18, STONE_TOP, STONE_L, STONE_R, door="se", windows=1)
    b.gable_roof(0.14, 0.05, 0.68, 0.52, 18, 10, WOOD_L, WOOD_R, axis="v")
    return b.im


def build_sawmill():
    b = IsoBuilder(10)
    # Fireproof slate-roofed stone-and-timber sawmill + giant circular iron saw & plank stack
    b.box(-0.55, -0.42, 0.32, 0.28, 0, 24, STONE_TOP, STONE_L, STONE_R, door="sw", windows=1)
    b.gable_roof(-0.55, -0.42, 0.32, 0.28, 24, 15, ROOF_SLATE_L, ROOF_SLATE_R, axis="u")
    b.box(-0.42, -0.32, -0.26, -0.16, 30, 44, STONE_TOP, STONE_L, STONE_R, bricks=False)
    b.smoke(-0.34, -0.24, 45)
    # External wooden waterwheel / iron sawblade wheel on SE face
    wx, wy = iso(0.46, 0.02, 14)
    b.d.ellipse([wx - 12, wy - 14, wx + 12, wy + 14], fill=ROOF_SLATE_L, outline=INK)
    b.d.ellipse([wx - 8, wy - 10, wx + 8, wy + 10], fill=WOOD_L, outline=INK)
    b.d.ellipse([wx - 3, wy - 3, wx + 3, wy + 3], fill=STONE_TOP, outline=INK)
    # Cut plank stacks in foreground
    for i in range(3):
        b.box(-0.20, 0.42, 0.50, 0.66, i * 4, i * 4 + 4, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    return b.im


def build_mine():
    b = IsoBuilder(11)
    # Rugged craggy rock outcrop + timber-framed dark tunnel + wooden rail ties + gold ore cart
    b.box(-0.68, -0.58, 0.56, 0.14, 0, 26, STONE_TOP, STONE_L, STONE_R, bricks=True)
    b.box(-0.54, -0.48, 0.34, 0.04, 26, 38, STONE_TOP, STONE_L, STONE_R, bricks=True)
    # Rugged boulders flanking entrance
    for bu, bv, br in [(-0.62, 0.22, 9), (0.48, 0.18, 8), (-0.40, -0.35, 11)]:
        bx, by = iso(bu, bv, 5 if bv > 0 else 36)
        b.d.ellipse([bx - br, by - br // 2 - 2, bx + br, by + br // 2 + 2], fill=STONE_R, outline=INK)
    # Dark arched mine tunnel portal on SW face + heavy timber frame
    b.poly([iso(-0.26, 0.15, 0), iso(0.24, 0.15, 0), iso(0.24, 0.15, 22), iso(-0.26, 0.15, 22)], fill=INK, outline=INK)
    b.line(iso(-0.28, 0.16, 0), iso(-0.28, 0.16, 24), fill=WOOD_L, width=5)
    b.line(iso(0.26, 0.16, 0), iso(0.26, 0.16, 24), fill=WOOD_R, width=5)
    b.line(iso(-0.34, 0.16, 24), iso(0.32, 0.16, 24), fill=WOOD_TOP, width=6)
    # Wooden railroad ties & iron rails leading out SW
    for rv in (0.26, 0.42, 0.58, 0.74):
        b.line(iso(-0.18, rv, 1), iso(0.22, rv, 1), fill=WOOD_D, width=3)
    for off in (-0.10, 0.14):
        b.line(iso(off, 0.15, 2), iso(off, 0.80, 2), fill=ROOF_SLATE_L, width=2)
    # Ore cart brimming with gleaming gold ore
    b.box(-0.14, 0.34, 0.24, 0.64, 3, 14, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    for gx, gy in [iso(-0.02, 0.46, 16), iso(0.10, 0.50, 16), iso(0.02, 0.56, 15)]:
        b.d.polygon([(gx, gy - 4), (gx + 5, gy), (gx, gy + 3), (gx - 5, gy)], fill=ROOF_GOLD_L, outline=INK)
    return b.im


def build_forge():
    b = IsoBuilder(12)
    # Heavy stone blacksmith forge + tall brick furnace chimney + glowing orange hearth + anvil
    b.box(-0.55, -0.45, 0.35, 0.25, 0, 24, STONE_TOP, STONE_L, STONE_R, windows=1)
    b.gable_roof(-0.55, -0.45, 0.35, 0.25, 24, 14, ROOF_SLATE_L, ROOF_SLATE_R, axis="u")
    # Tall smoking brick furnace chimney
    b.box(0.05, -0.52, 0.38, -0.20, 20, 56, STONE_TOP, ROOF_RED_L, ROOF_RED_R, bricks=True)
    b.smoke(0.22, -0.36, 58)
    # Glowing orange furnace mouth on SW wall
    fx, fy = iso(-0.12, 0.26, 7)
    b.d.ellipse([fx - 9, fy - 7, fx + 9, fy + 7], fill=FIRE_OUT, outline=INK)
    b.d.ellipse([fx - 5, fy - 4, fx + 5, fy + 4], fill=FIRE_IN)
    # Iron anvil & coal pile in courtyard
    b.box(-0.35, 0.44, -0.05, 0.64, 0, 7, ROOF_SLATE_L, ROOF_SLATE_L, ROOF_SLATE_R, bricks=False)
    ax, ay = iso(0.32, 0.52, 4)
    b.d.polygon([(ax - 8, ay - 3), (ax + 8, ay - 3), (ax + 5, ay + 4), (ax - 5, ay + 4)], fill=ROOF_SLATE_R, outline=INK)
    return b.im


def build_port():
    b = IsoBuilder(13)
    # Timber dock pier on pilings + crates, barrels & moored wooden rowboat
    for u, v in [(-0.6, -0.3), (-0.6, 0.4), (0.3, -0.3), (0.3, 0.4)]:
        b.line(iso(u, v, -6), iso(u, v, 8), fill=WOOD_D, width=4)
    b.box(-0.68, -0.38, 0.36, 0.46, 5, 10, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    # Plank deck lines
    for t in range(1, 6):
        u = -0.68 + 1.04 * (t / 6.0)
        b.line(iso(u, -0.38, 10), iso(u, 0.46, 10), fill=WOOD_R, width=1)
    # Cargo crates & mooring posts
    b.box(-0.48, -0.20, -0.18, 0.08, 10, 20, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    b.box(-0.22, -0.25, 0.02, -0.02, 10, 18, ROOF_GOLD_L, WOOD_L, WOOD_R, bricks=False)
    # Compact moored wooden rowboat on right
    b.poly([iso(0.45, -0.15, 2), iso(0.82, 0.10, 4), iso(0.68, 0.55, 2), iso(0.38, 0.30, 2)], fill=WOOD_L, outline=INK)
    b.poly([iso(0.50, -0.02, 4), iso(0.72, 0.14, 4), iso(0.62, 0.42, 4), iso(0.45, 0.25, 4)], fill=WOOD_D, outline=INK)
    return b.im


def build_war_harbor():
    b = IsoBuilder(14)
    # Fortified stone naval quay + harbor bastion tower + wooden crane + warship prow
    b.box(-0.72, -0.48, 0.42, 0.48, 0, 12, STONE_TOP, STONE_L, STONE_R, bricks=True)
    # Stone harbor watchtower
    b.box(-0.62, -0.45, -0.12, 0.05, 12, 44, STONE_TOP, STONE_L, STONE_R, windows=2)
    b.battlements(-0.62, -0.45, -0.12, 0.05, 44, 4)
    b.spire(-0.58, -0.41, -0.16, 0.01, 48, 16, ROOF_BLUE_L, ROOF_BLUE_R, flag_col=ROOF_RED_L)
    # Timber harbor crane
    c_base = iso(0.18, -0.22, 12)
    c_top = iso(0.18, -0.22, 38)
    c_tip = iso(0.62, 0.05, 34)
    b.line(c_base, c_top, fill=WOOD_D, width=4)
    b.line(c_top, c_tip, fill=WOOD_L, width=3)
    b.line(c_tip, (c_tip[0], c_tip[1] + 14), fill=INK, width=1)
    # Armored medieval cog warship moored along SE pier
    b.poly([iso(0.42, -0.10, 2), iso(0.88, 0.18, 6), iso(0.72, 0.68, 2), iso(0.36, 0.40, 2)], fill=WOOD_R, outline=INK)
    b.line(iso(0.62, 0.28, 6), iso(0.62, 0.28, 34), fill=WOOD_D, width=3)
    b.poly([iso(0.62, 0.28, 30), iso(0.86, 0.16, 22), iso(0.84, 0.18, 12), iso(0.62, 0.28, 14)], fill=ROOF_BLUE_L, outline=INK)
    return b.im


def build_market():
    b = IsoBuilder(15)
    # Cobble market base + 3 colorful striped merchant awning stalls + crates/barrels
    b.poly([iso(-0.75, -0.75, 0), iso(0.75, -0.75, 0), iso(0.75, 0.75, 0), iso(-0.75, 0.75, 0)], fill=STONE_L, outline=INK)
    # Back-left red stall
    b.box(-0.62, -0.52, -0.05, -0.12, 0, 14, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    b.gable_roof(-0.64, -0.54, -0.03, -0.10, 14, 10, ROOF_RED_L, ROOF_RED_R, axis="u")
    # Back-right blue stall
    b.box(0.08, -0.58, 0.62, -0.10, 0, 14, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    b.gable_roof(0.06, -0.60, 0.64, -0.08, 14, 10, ROOF_BLUE_L, ROOF_BLUE_R, axis="v")
    # Front-left gold stall
    b.box(-0.58, 0.12, 0.02, 0.56, 0, 13, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    b.gable_roof(-0.60, 0.10, 0.04, 0.58, 13, 9, ROOF_GOLD_L, ROOF_GOLD_R, axis="u")
    # Goods crates & barrels
    b.box(0.22, 0.22, 0.48, 0.48, 0, 9, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    return b.im


def build_grand_exchange():
    b = IsoBuilder(16)
    # Ornate medieval guildhall + gilded golden dome + colonnade arches + banners
    b.box(-0.68, -0.62, 0.62, 0.58, 0, 6, PALE_TOP, PALE_L, PALE_R, bricks=False)
    b.box(-0.56, -0.50, 0.50, 0.42, 6, 32, PALE_TOP, PALE_L, PALE_R, door="sw", windows=3)
    b.battlements(-0.56, -0.50, 0.50, 0.42, 32, 3)
    b.dome(-0.03, -0.04, 48, 22, 18, ROOF_GOLD_L, ROOF_GOLD_R)
    # Twin side merchant awnings (crimson & royal blue)
    b.gable_roof(-0.68, 0.05, -0.32, 0.55, 16, 7, ROOF_RED_L, ROOF_RED_R, axis="u")
    b.gable_roof(0.28, 0.05, 0.66, 0.55, 16, 7, ROOF_BLUE_L, ROOF_BLUE_R, axis="v")
    return b.im


def build_watchpost():
    b = IsoBuilder(17)
    # Sturdy square stone-and-timber medieval watchtower with cantilevered wooden balcony
    b.box(-0.34, -0.34, 0.34, 0.34, 0, 38, STONE_TOP, STONE_L, STONE_R, door="sw", windows=1)
    # Overhanging wooden lookout platform
    b.box(-0.44, -0.44, 0.44, 0.44, 38, 48, WOOD_TOP, WOOD_L, WOOD_R, bricks=False)
    b.spire(-0.44, -0.44, 0.44, 0.44, 48, 18, WOOD_L, WOOD_R, flag_col=ROOF_BLUE_L)
    b.fence(-0.60, 0.48, 0.35, 0.48, 0, 4)
    return b.im


def build_overwatch_tower():
    b = IsoBuilder(18)
    # Tall fortified stone bastion tower with battlements + blazing crimson sentinel brazier
    b.box(-0.42, -0.42, 0.42, 0.42, 0, 12, STONE_TOP, STONE_L, STONE_R)
    b.box(-0.34, -0.34, 0.34, 0.34, 12, 54, STONE_TOP, STONE_L, STONE_R, windows=2)
    b.box(-0.42, -0.42, 0.42, 0.42, 54, 62, STONE_TOP, STONE_L, STONE_R, bricks=False)
    b.battlements(-0.42, -0.42, 0.42, 0.42, 62, 5)
    # Glowing crimson sentinel beacon atop tower
    bx, by = iso(0.0, 0.0, 69)
    b.d.polygon([(bx - 8, by + 3), (bx + 8, by + 3), (bx + 5, by + 9), (bx - 5, by + 9)], fill=ROOF_SLATE_R, outline=INK)
    b.d.polygon([(bx, by - 12), (bx + 7, by + 2), (bx - 7, by + 2)], fill=C("ff3b4e"), outline=INK)
    b.d.polygon([(bx, by - 6), (bx + 4, by + 2), (bx - 4, by + 2)], fill=FIRE_IN)
    return b.im


def build_reliquary():
    b = IsoBuilder(19)
    # Pale-stone stepped pillared chapel shrine with violet dome & glowing cyan relic altar
    b.box(-0.62, -0.62, 0.62, 0.62, 0, 6, PALE_TOP, PALE_L, PALE_R, bricks=False)
    b.box(-0.48, -0.48, 0.48, 0.48, 6, 11, PALE_TOP, PALE_L, PALE_R, bricks=False)
    # Four corner pillars (back first, glowing altar in middle, front pillars)
    for pu, pv in [(-0.38, -0.38), (0.30, -0.38), (-0.38, 0.30)]:
        b.box(pu, pv, pu + 0.14, pv + 0.14, 11, 38, PALE_TOP, PALE_L, PALE_R, bricks=False)
    # Glowing cyan relic crystal in center
    rx, ry = iso(0.0, 0.0, 24)
    b.d.polygon([(rx, ry - 9), (rx + 6, ry), (rx, ry + 9), (rx - 6, ry)], fill=CYAN_GLOW, outline=INK)
    b.d.polygon([(rx, ry - 5), (rx + 3, ry), (rx, ry + 5), (rx - 3, ry)], fill=CYAN_CORE)
    b.box(0.30, 0.30, 0.44, 0.44, 11, 38, PALE_TOP, PALE_L, PALE_R, bricks=False)
    b.box(-0.46, -0.46, 0.46, 0.46, 38, 43, PALE_TOP, PALE_L, PALE_R, bricks=False)
    b.dome(0.0, 0.0, 46, 22, 16, ROOF_VIOLET_L, ROOF_VIOLET_R)
    return b.im


def build_grand_shrine():
    b = IsoBuilder(20)
    # Monumental cathedral sanctuary with twin spires, golden-violet grand dome & radiant altar
    b.box(-0.74, -0.74, 0.74, 0.74, 0, 7, PALE_TOP, PALE_L, PALE_R, bricks=False)
    b.box(-0.58, -0.58, 0.58, 0.58, 7, 13, PALE_TOP, PALE_L, PALE_R, bricks=False)
    # Flanking sanctuary towers
    b.box(-0.62, -0.56, -0.28, -0.22, 13, 46, PALE_TOP, PALE_L, PALE_R, windows=1)
    b.spire(-0.62, -0.56, -0.28, -0.22, 46, 18, ROOF_VIOLET_L, ROOF_VIOLET_R)
    b.box(0.22, -0.62, 0.56, -0.28, 13, 46, PALE_TOP, PALE_L, PALE_R, windows=1)
    b.spire(0.22, -0.62, 0.56, -0.28, 46, 18, ROOF_VIOLET_L, ROOF_VIOLET_R)
    # Grand central hall & golden dome
    b.box(-0.34, -0.34, 0.36, 0.36, 13, 44, PALE_TOP, PALE_L, PALE_R, door="sw", windows=2)
    b.dome(0.01, 0.01, 48, 24, 19, ROOF_GOLD_L, ROOF_GOLD_R)
    # Radiant gem emblem above doorway
    gx, gy = iso(0.0, 0.38, 30)
    b.d.polygon([(gx, gy - 6), (gx + 5, gy), (gx, gy + 6), (gx - 5, gy)], fill=GOLD_GLOW, outline=INK)
    return b.im


def build_road():
    b = IsoBuilder(21)
    # Flat 2:1 isometric cobbled medieval dirt-and-flagstone crossroads + signpost
    rw = 0.28
    b.poly([iso(-0.92, -rw), iso(0.92, -rw), iso(0.92, rw), iso(-0.92, rw)], fill=C("b89d76"), outline=INK)
    b.poly([iso(-rw, -0.92), iso(rw, -0.92), iso(rw, 0.92), iso(-rw, 0.92)], fill=C("b89d76"), outline=INK)
    b.poly([iso(-rw, -rw), iso(rw, -rw), iso(rw, rw), iso(-rw, rw)], fill=C("c8b08a"), outline=None)
    # Cobblestone stepping stones
    for u, v in [(-0.55, 0), (0.55, 0), (0, -0.55), (0, 0.55), (-0.15, 0.10), (0.15, -0.10)]:
        px, py = iso(u, v, 0)
        b.d.ellipse([px - 5, py - 3, px + 5, py + 3], fill=STONE_L, outline=STONE_D)
    # Little wooden road signpost
    p0, p1 = iso(-0.48, -0.48, 0), iso(-0.48, -0.48, 16)
    b.line(p0, p1, fill=INK, width=3)
    b.line(p0, p1, fill=WOOD_L, width=1)
    b.poly([(p1[0] - 1, p1[1] + 2), (p1[0] + 9, p1[1] - 1), (p1[0] + 11, p1[1] + 2), (p1[0] + 9, p1[1] + 5), (p1[0] - 1, p1[1] + 6)], fill=WOOD_TOP, outline=INK)
    return b.im


def build_stone_causeway():
    b = IsoBuilder(22)
    # Heavy carved gray limestone bridge/causeway crossroads with raised stone parapets
    rw = 0.34
    b.box(-0.92, -rw, 0.92, rw, 0, 5, STONE_TOP, STONE_L, STONE_R, bricks=False)
    b.box(-rw, -0.92, rw, 0.92, 0, 5, STONE_TOP, STONE_L, STONE_R, bricks=False)
    # Flagstone grid markings
    for s in (-0.6, -0.3, 0.0, 0.3, 0.6):
        b.line(iso(s, -rw, 5), iso(s, rw, 5), fill=STONE_MORTAR, width=1)
        b.line(iso(-rw, s, 5), iso(rw, s, 5), fill=STONE_MORTAR, width=1)
    # Four low corner parapet blocks
    for cu, cv in [(-0.48, -0.48), (0.34, -0.48), (-0.48, 0.34), (0.34, 0.34)]:
        b.box(cu, cv, cu + 0.16, cv + 0.16, 5, 11, STONE_TOP, STONE_L, STONE_R, bricks=False)
    return b.im


def build_firebreak_trench():
    b = IsoBuilder(23)
    # Recessed isometric earthen firebreak trench reinforced with sharpened wooden stakes
    b.poly([iso(-0.78, -0.78), iso(0.78, -0.78), iso(0.78, 0.78), iso(-0.78, 0.78)], fill=WOOD_R, outline=INK)
    b.poly([iso(-0.56, -0.56), iso(0.56, -0.56), iso(0.56, 0.56), iso(-0.56, 0.56)], fill=WOOD_D, outline=INK)
    # Sharpened wooden defensive stakes along edges
    for u, v in [(-0.62, -0.4), (-0.62, 0.1), (-0.4, -0.62), (0.1, -0.62), (0.62, -0.2), (0.62, 0.3), (-0.2, 0.62), (0.3, 0.62)]:
        p0 = iso(u, v, 0)
        p1 = iso(u, v, 9)
        b.line(p0, p1, fill=INK, width=3)
        b.line(p0, p1, fill=WOOD_TOP, width=1)
    return b.im


def build_oil_moat():
    b = IsoBuilder(24)
    # Stone-rimmed dark glistening pitch/oil moat + iron oil barrels
    b.poly([iso(-0.80, -0.80), iso(0.80, -0.80), iso(0.80, 0.80), iso(-0.80, 0.80)], fill=STONE_R, outline=INK)
    b.poly([iso(-0.60, -0.60), iso(0.60, -0.60), iso(0.60, 0.60), iso(-0.60, 0.60)], fill=OIL_DARK, outline=INK)
    # Iridescent oil slick highlights
    for u0, v0, u1, v1 in [(-0.35, -0.20, 0.15, -0.20), (-0.15, 0.22, 0.38, 0.15), (-0.25, 0.05, 0.05, 0.05)]:
        b.line(iso(u0, v0, 0), iso(u1, v1, 0), fill=OIL_SHEEN, width=2)
    # Two wooden-iron oil barrels on the stone rim
    for bu, bv in [(-0.66, -0.15), (0.58, -0.42)]:
        bx, by = iso(bu, bv, 4)
        b.d.ellipse([bx - 5, by - 7, bx + 5, by + 4], fill=WOOD_R, outline=INK)
        b.d.line([(bx - 5, by - 2), (bx + 5, by - 2)], fill=ROOF_SLATE_L, width=2)
    return b.im


def build_ancient_armory():
    b = IsoBuilder(25)
    # Moss-draped ancient stone ruin dais + broken columns + floating glowing cyan Relic sword
    b.box(-0.62, -0.62, 0.62, 0.62, 0, 7, STONE_TOP, STONE_L, STONE_R, bricks=False)
    b.box(-0.38, -0.38, 0.38, 0.38, 7, 14, PALE_TOP, PALE_L, PALE_R, bricks=False)
    # Broken weathered columns
    b.box(-0.56, -0.52, -0.36, -0.32, 7, 30, STONE_TOP, STONE_L, STONE_R, bricks=False)
    b.box(0.32, -0.54, 0.52, -0.34, 7, 22, STONE_TOP, STONE_L, STONE_R, bricks=False)
    # Moss tufts
    for mu, mv, mz in [(-0.50, -0.35, 29), (0.35, 0.45, 7), (-0.42, 0.42, 7)]:
        mx, my = iso(mu, mv, mz)
        b.d.ellipse([mx - 6, my - 3, mx + 6, my + 3], fill=GRASS_MOSS, outline=INK)
    # Floating glowing cyan Relic crystal/sword above altar
    cx, cy = iso(0.0, 0.0, 34)
    b.d.ellipse([cx - 12, cy - 12, cx + 12, cy + 12], fill=(86, 232, 255, 70))
    b.d.polygon([(cx, cy - 16), (cx + 8, cy), (cx, cy + 14), (cx - 8, cy)], fill=CYAN_GLOW, outline=INK)
    b.d.polygon([(cx, cy - 9), (cx + 4, cy), (cx, cy + 8), (cx - 4, cy)], fill=CYAN_CORE)
    return b.im


def build_elemental_brazier():
    b = IsoBuilder(26)
    # Ancient carved stone temple bowl burning with magical orange-gold eternal flames
    b.box(-0.62, -0.62, 0.62, 0.62, 0, 6, STONE_TOP, STONE_L, STONE_R, bricks=False)
    b.box(-0.40, -0.40, 0.40, 0.40, 6, 18, STONE_TOP, STONE_L, STONE_R)
    # Runic corner posts
    for pu, pv in [(-0.55, -0.55), (0.40, -0.55), (-0.55, 0.40), (0.40, 0.40)]:
        b.box(pu, pv, pu + 0.16, pv + 0.16, 6, 20, STONE_TOP, STONE_L, STONE_R, bricks=False)
    # Iron brazier bowl & roaring flames
    fx, fy = iso(0.0, 0.0, 22)
    b.d.ellipse([fx - 16, fy - 7, fx + 16, fy + 8], fill=ROOF_SLATE_R, outline=INK)
    b.d.polygon([(fx, fy - 32), (fx + 14, fy + 1), (fx - 14, fy + 1)], fill=FIRE_OUT, outline=INK)
    b.d.polygon([(fx - 9, fy - 18), (fx - 2, fy + 1), (fx - 14, fy + 1)], fill=FIRE_OUT, outline=INK)
    b.d.polygon([(fx + 9, fy - 20), (fx + 14, fy + 1), (fx + 2, fy + 1)], fill=FIRE_OUT, outline=INK)
    b.d.polygon([(fx, fy - 20), (fx + 7, fy + 1), (fx - 7, fy + 1)], fill=FIRE_IN)
    return b.im


def build_forgotten_vault():
    b = IsoBuilder(27)
    # Overgrown ancient stone vault archway + ornate gold-banded treasure chest overflowing with gold
    b.box(-0.58, -0.58, 0.42, -0.15, 0, 34, STONE_TOP, STONE_L, STONE_R)
    b.poly([iso(-0.34, -0.14, 0), iso(0.18, -0.14, 0), iso(0.18, -0.14, 22), iso(-0.34, -0.14, 22)], fill=INK, outline=INK)
    # Moss draping top of vault
    for mu, mv in [(-0.45, -0.35), (0.10, -0.38)]:
        mx, my = iso(mu, mv, 34)
        b.d.ellipse([mx - 10, my - 4, mx + 10, my + 4], fill=GRASS_MOSS, outline=INK)
    # Ornate wooden-and-gold chest in foreground
    b.box(-0.34, 0.12, 0.36, 0.56, 0, 14, ROOF_GOLD_L, WOOD_L, WOOD_R, bricks=False)
    b.box(-0.36, 0.10, 0.38, 0.58, 13, 18, ROOF_GOLD_L, ROOF_GOLD_L, ROOF_GOLD_R, bricks=False)
    # Gleaming gold coins spilled beside chest
    for cu, cv in [(0.45, 0.38), (0.32, 0.64), (-0.42, 0.45)]:
        cx, cy = iso(cu, cv, 1)
        b.d.ellipse([cx - 4, cy - 2, cx + 4, cy + 2], fill=GOLD_GLOW, outline=INK)
    return b.im


def build_scholars_obelisk():
    b = IsoBuilder(28)
    # Tall ancient carved limestone obelisk glowing with vertical cyan arcane runes
    b.box(-0.54, -0.54, 0.54, 0.54, 0, 7, STONE_TOP, STONE_L, STONE_R, bricks=False)
    b.box(-0.36, -0.36, 0.36, 0.36, 7, 14, PALE_TOP, PALE_L, PALE_R, bricks=False)
    # Tapered stone obelisk shaft
    apex = iso(0.0, 0.0, 74)
    t_w, t_s, t_e = iso(-0.18, 0.18, 60), iso(0.18, 0.18, 60), iso(0.18, -0.18, 60)
    b_w, b_s, b_e = iso(-0.26, 0.26, 14), iso(0.26, 0.26, 14), iso(0.26, -0.26, 14)
    b.poly([t_w, t_s, b_s, b_w], fill=PALE_L, outline=INK)
    b.poly([t_s, t_e, b_e, b_s], fill=PALE_R, outline=INK)
    b.poly([apex, t_w, t_s], fill=CYAN_GLOW, outline=INK)
    b.poly([apex, t_s, t_e], fill=ROOF_BLUE_L, outline=INK)
    # Glowing cyan carved rune lines down both faces
    for rz in (22, 32, 42, 52):
        lx, ly = iso(0.0, 0.22, rz)
        rx, ry = iso(0.22, 0.0, rz)
        b.d.rectangle([lx - 2, ly - 3, lx + 1, ly + 2], fill=CYAN_GLOW)
        b.d.rectangle([rx - 1, ry - 3, rx + 2, ry + 2], fill=CYAN_GLOW)
    return b.im


def build_abandoned_foundry():
    b = IsoBuilder(29)
    # Ancient weathered stone forge ruin + glowing golden runic anvil & warhammer
    b.box(-0.62, -0.58, 0.55, 0.48, 0, 6, STONE_TOP, STONE_L, STONE_R, bricks=False)
    # Cracked ancient stone smelter tower
    b.box(-0.56, -0.54, 0.15, -0.02, 6, 36, STONE_TOP, STONE_L, STONE_R)
    b.box(-0.34, -0.42, -0.02, -0.12, 36, 48, STONE_TOP, STONE_L, STONE_R, bricks=False)
    # Glowing ember mouth
    fx, fy = iso(-0.20, 0.0, 14)
    b.d.ellipse([fx - 8, fy - 6, fx + 8, fy + 6], fill=FIRE_OUT, outline=INK)
    b.d.ellipse([fx - 4, fy - 3, fx + 4, fy + 3], fill=FIRE_IN)
    # Moss patches
    mx, my = iso(-0.42, -0.25, 36)
    b.d.ellipse([mx - 8, my - 3, mx + 8, my + 3], fill=GRASS_MOSS, outline=INK)
    # Glowing runic anvil in foreground
    ax, ay = iso(0.24, 0.34, 10)
    b.d.polygon([(ax - 11, ay - 5), (ax + 12, ay - 5), (ax + 7, ay + 4), (ax - 7, ay + 4)], fill=ROOF_SLATE_L, outline=INK)
    b.d.rectangle([ax - 5, ay + 4, ax + 5, ay + 10], fill=ROOF_SLATE_R, outline=INK)
    b.d.line([(ax - 3, ay - 4), (ax + 9, ay - 16)], fill=GOLD_GLOW, width=3)  # golden hammer glow
    return b.im


def build_watchmans_spire():
    b = IsoBuilder(30)
    # Tall ancient pale-stone lookout spire crowned with a blazing golden sun-lantern
    b.box(-0.52, -0.52, 0.52, 0.52, 0, 8, PALE_TOP, PALE_L, PALE_R, bricks=False)
    b.box(-0.36, -0.36, 0.36, 0.36, 8, 22, PALE_TOP, PALE_L, PALE_R, door="sw")
    b.box(-0.24, -0.24, 0.24, 0.24, 22, 58, PALE_TOP, PALE_L, PALE_R, windows=2)
    b.box(-0.32, -0.32, 0.32, 0.32, 58, 64, PALE_TOP, PALE_L, PALE_R, bricks=False)
    # Glowing golden lantern beacon at peak
    lx, ly = iso(0.0, 0.0, 74)
    b.d.ellipse([lx - 15, ly - 15, lx + 15, ly + 15], fill=(255, 213, 79, 80))
    b.d.ellipse([lx - 8, ly - 8, lx + 8, ly + 8], fill=GOLD_GLOW, outline=INK)
    b.d.ellipse([lx - 4, ly - 4, lx + 4, ly + 4], fill=FIRE_IN)
    return b.im


CUSTOM_BUILDERS = {
    "city_l1": build_city_l1,
    "city_l2": build_city_l2,
    "city_l3": build_city_l3,
    "city_l4": build_city_l4,
    "sawmill": build_sawmill,
    "mine": build_mine,
    "forge": build_forge,
    "port": build_port,
    "war_harbor": build_war_harbor,
    "market": build_market,
    "grand_exchange": build_grand_exchange,
    "watchpost": build_watchpost,
    "overwatch_tower": build_overwatch_tower,
    "reliquary": build_reliquary,
    "grand_shrine": build_grand_shrine,
    "road": build_road,
    "stone_causeway": build_stone_causeway,
    "firebreak_trench": build_firebreak_trench,
    "oil_moat": build_oil_moat,
    "ancient_armory": build_ancient_armory,
    "elemental_brazier": build_elemental_brazier,
    "forgotten_vault": build_forgotten_vault,
    "scholars_obelisk": build_scholars_obelisk,
    "abandoned_foundry": build_abandoned_foundry,
    "watchmans_spire": build_watchmans_spire,
}


def build_showcase():
    all_names = [
        "village", "city_l1", "city_l2", "city_l3", "city_l4", "city_l5", "city_wall",
        "lumber_hut", "sawmill", "farm", "windmill", "mine", "forge",
        "port", "war_harbor", "market", "grand_exchange", "watchpost", "overwatch_tower",
        "reliquary", "grand_shrine", "road", "stone_causeway", "firebreak_trench", "oil_moat",
        "ancient_armory", "elemental_brazier", "forgotten_vault",
        "scholars_obelisk", "abandoned_foundry", "watchmans_spire",
    ]
    cols = 7
    rows = (len(all_names) + cols - 1) // cols
    bg = C("2b2a38")
    tile_bg = Image.open(os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    sheet = Image.new("RGBA", (cols * (CANVAS_W + 8) + 16, rows * (CANVAS_H + 18) + 16), bg)
    draw = ImageDraw.Draw(sheet)
    for idx, name in enumerate(all_names):
        r, c = divmod(idx, cols)
        x = 8 + c * (CANVAS_W + 8)
        y = 8 + r * (CANVAS_H + 18)
        sheet.alpha_composite(tile_bg, (x, y))
        sp = Image.open(os.path.join(OUT_STRUCT, f"{name}.png")).convert("RGBA")
        sheet.alpha_composite(sp, (x, y))
        draw.text((x + 6, y + CANVAS_H + 2), name, fill=C("f1e6c8"))
    out_qa = os.path.join(ROOT, "tools", "art_gen", "structures_showcase.png")
    sheet.save(out_qa)
    print(f"Saved 31-structure QA showcase: {out_qa}")


def main():
    os.makedirs(OUT_STRUCT, exist_ok=True)
    extract_reference_structures()
    for name, fn in CUSTOM_BUILDERS.items():
        img = fn()
        img.save(os.path.join(OUT_STRUCT, f"{name}.png"))
    print(f"Built {len(CUSTOM_BUILDERS)} custom 144x192 isometric structures")
    build_showcase()


if __name__ == "__main__":
    main()
