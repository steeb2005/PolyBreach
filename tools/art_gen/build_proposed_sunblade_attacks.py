"""
Builds crisp 6x4 animated attack sheets [SW, SE, NW, NE] for all 9 Sunblade Sultanate
desert units, referencing the exact cell sizes, frame counts, timings, and VFX styles
of assets/sprites/units/blue/*_attack.png.

Outputs staged inside proposed_desert_biome/sunblade_sultanate_attacks/
plus QA preview sheets:
  - proposed_desert_biome/sunblade_attacks_preview.png  (SW frames F0..F5)
  - temp/art_previews/sunblade_attacks_4dir_check.png   (F3 impact across SW, SE, NW, NE)
"""
import math
import os
import random
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AMBER_DIR = os.path.join(ROOT, "assets", "sprites", "units", "amber")
OUT_DIR = os.path.join(ROOT, "proposed_desert_biome", "sunblade_sultanate_attacks")
PREVIEW_PATH = os.path.join(ROOT, "proposed_desert_biome", "sunblade_attacks_preview.png")
CHECK_4DIR_PATH = os.path.join(ROOT, "temp", "art_previews", "sunblade_attacks_4dir_check.png")

UNIT_ORDER = [
    "warrior", "scout", "rider", "archer",
    "defender", "swordsman", "mortar", "mystic", "titan",
]

# Match exact cell sizes of assets/sprites/units/blue/*_attack.png
ATTACK_CELL_SIZES = {
    "warrior":   (72, 64),
    "scout":     (78, 64),
    "rider":     (82, 68),
    "archer":    (76, 64),
    "defender":  (72, 68),
    "swordsman": (78, 64),
    "mortar":    (84, 68),
    "mystic":    (76, 64),
    "titan":     (88, 76),
}

# Row order: 0=SW (down-left), 1=SE (down-right), 2=NW (up-left), 3=NE (up-right)
DIR_VEC = {
    0: (-1,  1),
    1: ( 1,  1),
    2: (-1, -1),
    3: ( 1, -1),
}


def shear_lean(img: Image.Image, top_shift_px: float, squash_y: int = 0) -> Image.Image:
    """
    Row-by-row horizontal lean shear + optional 1-2px vertical crouch squash.
    Preserves 100% of every horizontal 1px dark outline cleanly without rotation holes!
    """
    src = img.convert("RGBA")
    w, h = src.size
    bb = src.getbbox()
    if not bb:
        return src
    top_y, bot_y = bb[1], bb[3]
    span = max(1.0, float(bot_y - top_y))

    pad = 8
    out = Image.new("RGBA", (w + pad * 2, h + pad * 2), (0, 0, 0, 0))

    # Optional vertical crouch (squash_y > 0 compresses slightly toward feet; < 0 stretches slightly)
    if squash_y != 0:
        crop = src.crop((0, top_y, w, bot_y))
        new_h = max(4, crop.height - squash_y)
        crop = crop.resize((w, new_h), Image.NEAREST)
        tmp = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        tmp.alpha_composite(crop, (0, bot_y - new_h))
        src = tmp
        top_y = max(0, bot_y - new_h)
        span = max(1.0, float(bot_y - top_y))

    sp = src.load()
    op = out.load()
    for y in range(top_y, bot_y):
        t = float(bot_y - y) / span  # 0 at feet, 1 at head/crown
        sx_off = int(round(top_shift_px * t))
        for x in range(w):
            p = sp[x, y]
            if p[3] > 0:
                nx = x + pad + sx_off
                ny = y + pad
                if 0 <= nx < out.width and 0 <= ny < out.height:
                    op[nx, ny] = p
    return out


def paste_centered(canvas: Image.Image, sprite: Image.Image, dx: int, dy: int, bot_shift: int = 0) -> None:
    cw, ch = canvas.size
    sw, sh = sprite.size
    x = (cw - sw) // 2 + dx
    y = (ch - sh) // 2 + dy + bot_shift
    canvas.alpha_composite(sprite, (x, y))


def find_weapon_edge(frame: Image.Image, fx: int, fy: int):
    bb = frame.getbbox()
    if not bb:
        return (frame.width // 2, frame.height // 2)
    px = frame.load()
    best = None
    best_score = -99999
    for y in range(bb[1], bb[3]):
        for x in range(bb[0], bb[2]):
            if px[x, y][3] > 64:
                score = x * fx + int(y * fy * 0.25)
                if score > best_score:
                    best_score = score
                    best = (x, y)
    return best if best else ((bb[0] + bb[2]) // 2, (bb[1] + bb[3]) // 2)


def find_color_centroid(frame: Image.Image, pred, x_side: int = 0):
    """Find centroid of pixels matching predicate (e.g. cyan orb on Mystic staff)."""
    w, h = frame.size
    px = frame.load()
    sx = sy = cnt = 0
    mid = w // 2
    for y in range(h):
        for x in range(w):
            if x_side < 0 and x >= mid:
                continue
            if x_side > 0 and x < mid:
                continue
            r, g, b, a = px[x, y]
            if a > 128 and pred(r, g, b):
                sx += x
                sy += y
                cnt += 1
    if cnt == 0:
        return None
    return (sx / float(cnt), sy / float(cnt))


def draw_slash_arc(img: Image.Image, cx: float, cy: float, radius_x: float, radius_y: float,
                   start_deg: float, end_deg: float, thickness: float, facing_left: bool,
                   primary=(145, 240, 255, 255), core=(255, 255, 255, 255), rim=(36, 128, 178, 220),
                   with_lines: bool = True) -> None:
    dr = ImageDraw.Draw(img)
    steps = 48

    def build_band(t_scale: float, out_mul: float, in_mul: float):
        pts_o, pts_i = [], []
        for i in range(steps + 1):
            t = i / float(steps)
            ang = math.radians(start_deg + (end_deg - start_deg) * t)
            taper = math.sin(math.pi * t) ** 0.72
            w = max(0.0, thickness * t_scale * taper)
            ox = math.cos(ang) * (radius_x + w * out_mul)
            oy = math.sin(ang) * (radius_y + w * out_mul)
            ix = math.cos(ang) * (radius_x - w * in_mul)
            iy = math.sin(ang) * (radius_y - w * in_mul)
            if not facing_left:
                ox, ix = -ox, -ix
            pts_o.append((cx + ox, cy + oy))
            pts_i.append((cx + ix, cy + iy))
        return pts_o, pts_i

    po, pi = build_band(1.0, 0.45, 0.75)
    dr.polygon(po + list(reversed(pi)), fill=rim)
    pm1, pm2 = build_band(0.68, 0.35, 0.55)
    dr.polygon(pm1 + list(reversed(pm2)), fill=primary)

    edge = []
    for i in range(2, steps - 1):
        t = i / float(steps)
        ang = math.radians(start_deg + (end_deg - start_deg) * t)
        w = thickness * 0.25 * (math.sin(math.pi * t) ** 0.7)
        ox = math.cos(ang) * (radius_x + w * 0.35)
        oy = math.sin(ang) * (radius_y + w * 0.35)
        if not facing_left:
            ox = -ox
        edge.append((cx + ox, cy + oy))
    if len(edge) >= 2:
        dr.line(edge, fill=core, width=1)

    if with_lines:
        # Subtle inner speed-line trailing inside crescent like blue reference sheets
        trail = []
        for i in range(8, steps - 10):
            t = i / float(steps)
            ang = math.radians(start_deg + (end_deg - start_deg) * t)
            ox = math.cos(ang) * (radius_x - thickness * 1.1)
            oy = math.sin(ang) * (radius_y - thickness * 1.1)
            if not facing_left:
                ox = -ox
            trail.append((cx + ox, cy + oy))
        if len(trail) >= 2:
            dr.line(trail, fill=(core[0], core[1], core[2], 190), width=1)


def draw_spark_burst(img: Image.Image, x: float, y: float, r: float, col=(255, 255, 255, 255),
                     outer=(110, 232, 255, 230), n: int = 5, seed: int = 0) -> None:
    dr = ImageDraw.Draw(img)
    rng = random.Random(seed)
    for i in range(n):
        ang = (i / float(n)) * math.pi * 2 + rng.uniform(-0.22, 0.22)
        l = r * rng.uniform(0.68, 1.2)
        ex = x + math.cos(ang) * l
        ey = y + math.sin(ang) * l
        dr.line([(x, y), (ex, ey)], fill=outer, width=1)
        dr.line([(x, y), (x + math.cos(ang) * l * 0.55, y + math.sin(ang) * l * 0.55)], fill=col, width=1)
    dr.point((int(round(x)), int(round(y))), fill=col)


def draw_arrow_flight(img: Image.Image, x0: float, y0: float, fx: int, fy: int, length: float = 9.0, alpha: int = 255) -> None:
    dr = ImageDraw.Draw(img)
    ang = math.atan2(fy * 0.45, fx)
    ex = x0 + math.cos(ang) * length
    ey = y0 + math.sin(ang) * length
    # Dark wood shaft
    dr.line([(x0, y0), (ex, ey)], fill=(120, 82, 46, alpha), width=1)
    # Crisp white fletching at tail
    dr.point((int(round(x0)), int(round(y0 - 1))), fill=(255, 255, 255, alpha))
    dr.point((int(round(x0)), int(round(y0 + 1))), fill=(235, 240, 255, alpha))
    # Bright steel arrowhead tip
    dr.point((int(round(ex)), int(round(ey))), fill=(255, 255, 240, alpha))
    dr.point((int(round(ex + math.cos(ang))), int(round(ey + math.sin(ang)))), fill=(255, 224, 130, alpha))


def draw_muzzle_blast(img: Image.Image, mx: float, my: float, fx: int, fy: int, stage: int) -> None:
    dr = ImageDraw.Draw(img)
    if stage == 1:
        dr.rectangle([mx - 1, my - 1, mx + 1, my + 1], fill=(255, 210, 70, 255))
        dr.point((int(round(mx)), int(round(my - 2))), fill=(255, 250, 200, 255))
    elif stage == 2:
        draw_spark_burst(img, mx, my, 4.2, col=(255, 250, 200, 255), outer=(255, 130, 30, 255), n=5, seed=7)
    elif stage == 3:
        ang = math.atan2(fy * 0.35, fx)
        for spread, length, col in [
            (-0.42, 10, (235, 86, 28, 255)),
            ( 0.42, 10, (235, 86, 28, 255)),
            (-0.18, 13, (255, 148, 38, 255)),
            ( 0.18, 13, (255, 148, 38, 255)),
            ( 0.0,  15, (255, 232, 115, 255)),
        ]:
            a = ang + spread
            tip = (mx + math.cos(a) * length, my + math.sin(a) * length)
            perp = (-math.sin(a) * 2.0, math.cos(a) * 2.0)
            dr.polygon([(mx + perp[0], my + perp[1]), tip, (mx - perp[0], my - perp[1])], fill=col)
        dr.ellipse([mx - 3, my - 3, mx + 3, my + 3], fill=(255, 248, 205, 255))
        # Crisp rising smoke puffs with soft shading
        for ox, oy, r, col in [
            (fx * 2, -6, 4.0, (148, 144, 154, 215)),
            (fx * 5, -10, 3.2, (206, 204, 212, 215)),
            (fx * 0, -10, 2.8, (228, 226, 235, 210)),
        ]:
            dr.ellipse([mx + ox - r, my + oy - r, mx + ox + r, my + oy + r], fill=col)
    elif stage == 4:
        for ox, oy, r, col in [
            (fx * 2, -7, 3.8, (162, 158, 168, 195)),
            (fx * 5, -12, 3.0, (214, 212, 220, 180)),
            (-fx * 1, -12, 2.2, (234, 232, 240, 165)),
        ]:
            dr.ellipse([mx + ox - r, my + oy - r, mx + ox + r, my + oy + r], fill=col)
    elif stage == 5:
        for ox, oy, r in [(fx * 2, -10, 2.0), (fx * 3, -14, 1.5), (fx * 1, -17, 1.1)]:
            dr.ellipse([mx + ox - r, my + oy - r, mx + ox + r, my + oy + r], fill=(228, 226, 236, 150))


def draw_magic_orb(img: Image.Image, sx: float, sy: float, fx: int, stage: int) -> None:
    dr = ImageDraw.Draw(img)
    if stage == 1:
        dr.ellipse([sx - 4, sy - 4, sx + 4, sy + 4], outline=(45, 226, 230, 215), width=1)
        for ox, oy in [(-5, -3), (5, 2), (0, -6)]:
            dr.point((int(round(sx + ox)), int(round(sy + oy))), fill=(205, 255, 255, 255))
    elif stage == 2:
        dr.ellipse([sx - 6, sy - 6, sx + 6, sy + 6], outline=(45, 226, 230, 235), width=1)
        dr.ellipse([sx - 4, sy - 4, sx + 4, sy + 4], fill=(120, 245, 255, 160))
        dr.ellipse([sx - 2, sy - 2, sx + 2, sy + 2], fill=(245, 255, 255, 255))
        draw_spark_burst(img, sx, sy, 7.5, col=(255, 255, 255, 255), outer=(45, 226, 230, 255), n=6, seed=11)
    elif stage == 3:
        tx = sx + fx * 5
        dr.line([(sx, sy), (tx, sy)], fill=(45, 226, 230, 255), width=3)
        dr.line([(sx, sy), (tx, sy)], fill=(245, 255, 255, 255), width=1)
        dr.ellipse([tx - 4, sy - 4, tx + 4, sy + 4], fill=(115, 248, 255, 200))
        dr.ellipse([tx - 2, sy - 2, tx + 2, sy + 2], fill=(255, 255, 255, 255))
        draw_spark_burst(img, tx, sy, 8.5, col=(255, 255, 255, 255), outer=(45, 226, 230, 255), n=8, seed=23)
    elif stage == 4:
        tx = sx + fx * 5
        draw_spark_burst(img, tx, sy, 5.2, col=(225, 255, 255, 205), outer=(45, 226, 230, 165), n=5, seed=31)


def draw_sand_motes(img: Image.Image, cx: float, by: float, spread: float, seed: int = 0) -> None:
    """Subtle scattered sand-dust pixel motes instead of blobby ovals."""
    dr = ImageDraw.Draw(img)
    rng = random.Random(seed)
    for i in range(6):
        ang = rng.uniform(-math.pi * 0.9, -math.pi * 0.1)
        dist = rng.uniform(spread * 0.35, spread)
        mx = cx + math.cos(ang) * dist
        my = by + math.sin(ang) * (dist * 0.35)
        col = (242, 222, 174, 215) if i % 2 == 0 else (204, 172, 118, 190)
        sz = 1 if i < 4 else 0
        dr.rectangle([mx - sz, my - sz, mx + sz, my + sz], fill=col)


def build_attack_sheet(unit_id: str) -> Image.Image:
    idle_path = os.path.join(AMBER_DIR, f"{unit_id}_4dir.png")
    idle_strip = Image.open(idle_path).convert("RGBA")
    iw, ih = idle_strip.width // 4, idle_strip.height
    cw, ch = ATTACK_CELL_SIZES[unit_id]

    sheet = Image.new("RGBA", (cw * 6, ch * 4), (0, 0, 0, 0))
    bot_shift = (ch - ih) // 2

    for row in range(4):
        base_frame = idle_strip.crop((row * iw, 0, (row + 1) * iw, ih))
        fx, fy = DIR_VEC[row]
        facing_left = fx < 0
        ox_idle = (cw - iw) // 2
        oy_idle = (ch - ih) // 2 + bot_shift
        wx, wy = find_weapon_edge(base_frame, fx, fy)
        lead_x = ox_idle + wx
        lead_y = oy_idle + wy
        cx_mid = cw * 0.5
        bb = base_frame.getbbox()
        foot_y = oy_idle + (bb[3] if bb else ih - 4)

        # Locate exact staff cyan orb for Mystic (in all 4 directions!)
        orb_c = None
        if unit_id == "mystic":
            # In SW/NW orb is on left side (-1); in SE/NE orb is on right side (+1)
            orb_c = find_color_centroid(
                base_frame,
                lambda r, g, b: g > 175 and b > 175 and r < 120,
                x_side=-1 if facing_left else 1,
            )

        # Locate exact cannon bronze muzzle for Mortar
        muzzle_x, muzzle_y = lead_x, foot_y - 25
        if unit_id == "mortar":
            # Muzzle sits near the upper bronze barrel on the facing side
            bc = find_color_centroid(
                base_frame,
                lambda r, g, b: r > 155 and g > 105 and b < 78,
                x_side=-1 if facing_left else 1,
            )
            if bc is not None:
                muzzle_x = ox_idle + bc[0] + fx * 6
                muzzle_y = oy_idle + bc[1] + (1 if fy > 0 else -4)

        for col in range(6):
            cell = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
            dx, dy, lean, sq = 0, 0, 0.0, 0

            if unit_id == "warrior":
                if col == 1: dx, dy, lean, sq = -fx * 1, 0, -fx * 2.0, 1
                elif col == 2: dx, dy, lean, sq = -fx * 2, -1, -fx * 3.5, 0
                elif col == 3: dx, dy, lean, sq = fx * 4, 0, fx * 4.0, 1
                elif col == 4: dx, dy, lean, sq = fx * 2, 0, fx * 2.0, 0
                elif col == 5: dx, dy, lean, sq = fx * 1, 0, 0.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                if col == 3:
                    draw_slash_arc(cell, cx_mid + fx * 8, foot_y - 20, 21, 18, 126, 252, 4.8, facing_left,
                                   primary=(215, 246, 255, 255), rim=(72, 162, 198, 210))
                elif col == 4:
                    draw_slash_arc(cell, cx_mid + fx * 10, foot_y - 16, 17, 13, 148, 234, 2.6, facing_left,
                                   primary=(242, 252, 255, 225), rim=(115, 195, 220, 160), with_lines=False)

            elif unit_id == "scout":
                if col == 1: dx, dy, lean, sq = -fx * 1, 0, -fx * 2.0, 2
                elif col == 2: dx, dy, lean, sq = fx * 2, 0, fx * 3.0, 1
                elif col == 3: dx, dy, lean, sq = fx * 6, 0, fx * 5.0, 1
                elif col == 4: dx, dy, lean, sq = fx * 4, 0, fx * 3.0, 0
                elif col == 5: dx, dy, lean, sq = fx * 1, 0, fx * 1.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                if col == 3:
                    draw_slash_arc(cell, cx_mid + fx * 9, foot_y - 20, 23, 20, 114, 256, 6.0, facing_left,
                                   primary=(145, 242, 255, 255), rim=(38, 148, 188, 225))
                    draw_sand_motes(cell, cx_mid - fx * 6, foot_y - 1, 7.0, seed=row * 5 + 3)
                elif col == 4:
                    draw_slash_arc(cell, cx_mid + fx * 12, foot_y - 18, 18, 14, 140, 238, 3.0, facing_left,
                                   primary=(235, 252, 255, 225), rim=(90, 188, 222, 165), with_lines=False)

            elif unit_id == "rider":
                if col == 1: dx, dy, lean, sq = -fx * 2, -1, -fx * 2.0, 0
                elif col == 2: dx, dy, lean, sq = -fx * 1, 0, -fx * 1.0, 0
                elif col == 3: dx, dy, lean, sq = fx * 5, 0, fx * 3.0, 1
                elif col == 4: dx, dy, lean, sq = fx * 3, 0, fx * 1.5, 0
                elif col == 5: dx, dy, lean, sq = fx * 1, 0, 0.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                if col == 3:
                    draw_slash_arc(cell, cx_mid + fx * 12, foot_y - 22, 22, 20, 128, 246, 5.2, facing_left,
                                   primary=(145, 242, 255, 255), rim=(45, 145, 200, 215))
                    draw_spark_burst(cell, lead_x + fx * 5, lead_y + 1, 7.0, seed=row * 10 + 3)
                    draw_sand_motes(cell, cx_mid - fx * 8, foot_y - 1, 10.0, seed=row * 7 + 2)
                elif col == 4:
                    draw_spark_burst(cell, lead_x + fx * 3, lead_y + 1, 4.8,
                                     col=(245, 255, 255, 220), outer=(125, 215, 245, 165), seed=row * 10 + 4)

            elif unit_id == "archer":
                if col == 1: dx, dy, lean, sq = -fx * 1, 0, -fx * 1.5, 0
                elif col == 2: dx, dy, lean, sq = -fx * 2, 0, -fx * 2.5, 1
                elif col == 3: dx, dy, lean, sq = fx * 1, 0, fx * 1.5, 0
                elif col == 4: dx, dy, lean, sq = fx * 1, 0, 0.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                bow_x = lead_x + fx * 1
                bow_y = foot_y - 21
                if col == 2:
                    draw_spark_burst(cell, bow_x - fx * 2, bow_y, 3.6,
                                     col=(255, 255, 215, 255), outer=(255, 215, 110, 220), n=4, seed=5)
                elif col == 3:
                    draw_arrow_flight(cell, bow_x + fx * 1, bow_y + fy * 1, fx, fy, 10.0, 255)
                elif col == 4:
                    draw_arrow_flight(cell, bow_x + fx * 7, bow_y + fy * 3, fx, fy, 8.0, 190)

            elif unit_id == "defender":
                if col == 1: dx, dy, lean, sq = -fx * 1, 0, -fx * 2.5, 1
                elif col == 2: dx, dy, lean, sq = -fx * 2, -1, -fx * 4.0, 0
                elif col == 3: dx, dy, lean, sq = fx * 4, 0, fx * 4.0, 1
                elif col == 4: dx, dy, lean, sq = fx * 2, 0, fx * 2.0, 0
                elif col == 5: dx, dy, lean, sq = fx * 1, 0, 0.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                if col == 3:
                    draw_slash_arc(cell, cx_mid + fx * 8, foot_y - 19, 20, 18, 120, 252, 5.2, facing_left,
                                   primary=(255, 248, 225, 255), rim=(215, 180, 95, 215))
                elif col == 4:
                    draw_slash_arc(cell, cx_mid + fx * 7, foot_y - 12, 19, 10, 145, 255, 3.0, facing_left,
                                   primary=(255, 252, 238, 225), rim=(195, 165, 95, 165), with_lines=False)

            elif unit_id == "swordsman":
                if col == 1: dx, dy, lean, sq = -fx * 2, 0, -fx * 3.5, 1
                elif col == 2: dx, dy, lean, sq = -fx * 1, -1, -fx * 2.0, 0
                elif col == 3: dx, dy, lean, sq = fx * 5, 0, fx * 4.5, 1
                elif col == 4: dx, dy, lean, sq = fx * 3, 0, fx * 2.5, 0
                elif col == 5: dx, dy, lean, sq = fx * 1, 0, 0.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                if col == 3:
                    draw_slash_arc(cell, cx_mid + fx * 9, foot_y - 20, 23, 20, 112, 258, 6.5, facing_left,
                                   primary=(110, 235, 242, 255), rim=(28, 128, 152, 225))
                elif col == 4:
                    draw_slash_arc(cell, cx_mid + fx * 11, foot_y - 13, 18, 12, 138, 245, 3.2, facing_left,
                                   primary=(230, 255, 255, 225), rim=(45, 170, 185, 165), with_lines=False)
                    draw_spark_burst(cell, lead_x + fx * 4, foot_y - 4, 5.2, seed=row * 7 + 9)

            elif unit_id == "mortar":
                if col == 3: dx, dy, lean, sq = -fx * 3, 0, -fx * 2.0, 1
                elif col == 4: dx, dy, lean, sq = -fx * 2, 0, -fx * 1.0, 0
                elif col == 5: dx, dy, lean, sq = -fx * 1, 0, 0.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                if col == 1:
                    draw_muzzle_blast(cell, muzzle_x, muzzle_y, fx, fy, 1)
                elif col == 2:
                    draw_muzzle_blast(cell, muzzle_x, muzzle_y, fx, fy, 2)
                elif col == 3:
                    draw_muzzle_blast(cell, muzzle_x + dx, muzzle_y, fx, fy, 3)
                    draw_sand_motes(cell, cx_mid - fx * 6, foot_y - 1, 10.0, seed=row * 11 + 3)
                elif col == 4:
                    draw_muzzle_blast(cell, muzzle_x + dx, muzzle_y, fx, fy, 4)
                elif col == 5:
                    draw_muzzle_blast(cell, muzzle_x + dx, muzzle_y, fx, fy, 5)

            elif unit_id == "mystic":
                if col == 1: dx, dy, lean, sq = 0, -1, 0.0, 0
                elif col == 2: dx, dy, lean, sq = 0, -2, -fx * 1.0, 0
                elif col == 3: dx, dy, lean, sq = fx * 3, -1, fx * 2.5, 0
                elif col == 4: dx, dy, lean, sq = fx * 2, 0, fx * 1.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                if orb_c is not None:
                    sx = ox_idle + orb_c[0] + dx + lean * 0.65
                    sy = oy_idle + orb_c[1] + dy
                else:
                    sx = lead_x - fx * 4 + dx
                    sy = oy_idle + 24 + dy
                if col in (1, 2, 3, 4):
                    draw_magic_orb(cell, sx, sy, fx, col)

            elif unit_id == "titan":
                if col == 1: dx, dy, lean, sq = -fx * 1, 0, -fx * 2.0, 2
                elif col == 2: dx, dy, lean, sq = -fx * 1, -3, -fx * 3.0, -1
                elif col == 3: dx, dy, lean, sq = fx * 4, 1, fx * 4.5, 2
                elif col == 4: dx, dy, lean, sq = fx * 2, 1, fx * 2.5, 1
                elif col == 5: dx, dy, lean, sq = fx * 1, 0, 0.0, 0
                paste_centered(cell, shear_lean(base_frame, lean, sq), dx, dy, bot_shift)
                if col == 2:
                    draw_spark_burst(cell, cx_mid + dx, oy_idle + 4, 8.0,
                                     col=(255, 250, 200, 255), outer=(255, 195, 55, 230), n=8, seed=13)
                elif col == 3:
                    draw_slash_arc(cell, cx_mid + fx * 11, foot_y - 24, 27, 23, 114, 258, 7.0, facing_left,
                                   primary=(255, 224, 120, 255), rim=(210, 120, 28, 225))
                    # Ground shockwave horizontal flare
                    draw_slash_arc(cell, cx_mid + fx * 10, foot_y - 5, 18, 5, 160, 268, 3.2, facing_left,
                                   primary=(255, 248, 205, 235), rim=(230, 165, 60, 180), with_lines=False)
                    draw_sand_motes(cell, cx_mid + fx * 10, foot_y, 14.0, seed=row * 9 + 4)
                elif col == 4:
                    draw_slash_arc(cell, cx_mid + fx * 12, foot_y - 13, 21, 10, 140, 252, 3.4, facing_left,
                                   primary=(255, 238, 175, 215), rim=(200, 130, 40, 165), with_lines=False)
                    draw_sand_motes(cell, cx_mid + fx * 10, foot_y, 16.0, seed=row * 9 + 5)

            sheet.alpha_composite(cell, (col * cw, row * ch))

    return sheet


def build_previews(sheets: dict) -> None:
    scale = 2
    cw, ch = 88, 76
    pad = 8
    label_w = 112
    hdr_h = 30
    try:
        font = ImageFont.truetype(r"C:\Windows\Fonts\consolab.ttf", 16)
        font_sm = ImageFont.truetype(r"C:\Windows\Fonts\consolab.ttf", 13)
    except Exception:
        font = ImageFont.load_default()
        font_sm = font

    # 1. Full SW F0..F5 sheet
    out = Image.new("RGBA", (label_w + pad + 6 * (cw * scale + pad), hdr_h + pad + len(UNIT_ORDER) * (ch * scale + pad)), (43, 42, 56, 255))
    dr = ImageDraw.Draw(out)
    for c in range(6):
        dr.text((label_w + pad + c * (cw * scale + pad) + 52, 8), f"F{c}", fill=(235, 224, 195, 255), font=font_sm)
    for r, uid in enumerate(UNIT_ORDER):
        y0 = hdr_h + pad + r * (ch * scale + pad)
        dr.text((10, y0 + ch * scale // 2 - 8), uid.upper(), fill=(255, 220, 110, 255), font=font)
        sheet = sheets[uid]
        fw, fh = sheet.width // 6, sheet.height // 4
        for c in range(6):
            x0 = label_w + pad + c * (cw * scale + pad)
            dr.rectangle([x0, y0, x0 + cw * scale, y0 + ch * scale], fill=(56, 54, 72, 255), outline=(92, 88, 116, 255))
            cell = sheet.crop((c * fw, 0, (c + 1) * fw, fh)).resize((fw * scale, fh * scale), Image.NEAREST)
            out.alpha_composite(cell, (x0 + (cw - fw) * scale // 2, y0 + (ch - fh) * scale))
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)
    out.save(PREVIEW_PATH)

    # 2. 4-dir F3 impact check (SW, SE, NW, NE)
    chk = Image.new("RGBA", (label_w + pad + 4 * (cw * scale + pad), hdr_h + pad + len(UNIT_ORDER) * (ch * scale + pad)), (43, 42, 56, 255))
    dr2 = ImageDraw.Draw(chk)
    for d_i, dl in enumerate(("SW F3", "SE F3", "NW F3", "NE F3")):
        dr2.text((label_w + pad + d_i * (cw * scale + pad) + 46, 8), dl, fill=(235, 224, 195, 255), font=font_sm)
    for r, uid in enumerate(UNIT_ORDER):
        y0 = hdr_h + pad + r * (ch * scale + pad)
        dr2.text((10, y0 + ch * scale // 2 - 8), uid.upper(), fill=(255, 220, 110, 255), font=font)
        sheet = sheets[uid]
        fw, fh = sheet.width // 6, sheet.height // 4
        for d_i in range(4):
            x0 = label_w + pad + d_i * (cw * scale + pad)
            dr2.rectangle([x0, y0, x0 + cw * scale, y0 + ch * scale], fill=(56, 54, 72, 255), outline=(92, 88, 116, 255))
            cell = sheet.crop((3 * fw, d_i * fh, 4 * fw, (d_i + 1) * fh)).resize((fw * scale, fh * scale), Image.NEAREST)
            chk.alpha_composite(cell, (x0 + (cw - fw) * scale // 2, y0 + (ch - fh) * scale))
    os.makedirs(os.path.dirname(CHECK_4DIR_PATH), exist_ok=True)
    chk.save(CHECK_4DIR_PATH)
    print(f"Saved previews -> {PREVIEW_PATH} & {CHECK_4DIR_PATH}")


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    sheets = {}
    for uid in UNIT_ORDER:
        sheet = build_attack_sheet(uid)
        sheet.save(os.path.join(OUT_DIR, f"{uid}_attack.png"))
        sheets[uid] = sheet
        print(f"[OK] {uid:10s} attack={sheet.size}")
    build_previews(sheets)


if __name__ == "__main__":
    main()
