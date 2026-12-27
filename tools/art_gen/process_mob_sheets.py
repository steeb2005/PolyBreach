"""
Processes the Flame Imp 6x12 animated reference sheet and all other fantasy monsters
into crisp transparent 4-direction isometric sprites in assets/sprites/mobs/:
  - flame_imp_sheet.png   (6x12 animated: 63x56 per frame, Idle/Walk/Fireball Attack)
  - <mob>_4dir.png        (4-column horizontal strip [SW, SE, NW, NE])
  - <mob>.png             (SW front thumbnail for MainMenu & DebugMenu)
Also creates tools/art_gen/mobs_showcase.png for visual QA.
"""
import colorsys
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEMP_DIR = os.path.join(ROOT, "temp")
OUT_MOBS = os.path.join(ROOT, "assets", "sprites", "mobs")
OUT_UNITS = os.path.join(ROOT, "assets", "sprites", "units")
ARTIFACT_DIR = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f"

INK = (36, 24, 30, 255)


def C(h, a=255):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def remove_white_bg(im: Image.Image) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg_candidate(r, g, b, a):
        if a < 16:
            return True
        mx, mn = max(r, g, b), min(r, g, b)
        return mn > 222 and (mx - mn) < 30

    visited = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_candidate(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg_candidate(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_bg_candidate(*px[nx, ny]):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            mx, mn = max(r, g, b), min(r, g, b)
            lum = (r * 299 + g * 587 + b * 114) // 1000
            if lum > 195 and (mx - mn) < 32:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)
    return rgba


def fit_to_cell(sprite: Image.Image, canvas_size: int, target_h: int) -> Image.Image:
    bbox = sprite.getbbox()
    if not bbox:
        return Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    crop = sprite.crop(bbox)
    cw, ch = crop.size
    scale = min(float(target_h) / float(max(ch, 1)), float(canvas_size - 4) / float(max(cw, 1)))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.LANCZOS)
    rp = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
    cell = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    ox = (canvas_size - nw) // 2
    oy = canvas_size - 3 - nh
    cell.alpha_composite(resized, (ox, max(0, oy)))
    return cell


def add_pixel_outline(im: Image.Image, col=INK) -> Image.Image:
    out = im.copy()
    w, h = out.size
    src = im.load()
    dst = out.load()
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if src[x, y][3] == 0:
                if any(src[x + dx, y + dy][3] > 200 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    dst[x, y] = col
    return out


def process_flame_imp():
    src = os.path.join(TEMP_DIR, "imp_reference_sheet.png")
    full = Image.open(src).convert("RGBA")
    half = full.resize((full.width // 2, full.height // 2), Image.NEAREST)
    os.makedirs(OUT_MOBS, exist_ok=True)
    half.save(os.path.join(OUT_MOBS, "flame_imp_sheet.png"))

    fw, fh = 126, 112
    strip = Image.new("RGBA", (64 * 4, 64), (0, 0, 0, 0))
    for i in range(4):
        cell = full.crop((0, i * fh, fw, (i + 1) * fh))
        fitted = fit_to_cell(cell, 64, 48)
        strip.alpha_composite(fitted, (i * 64, 0))
    strip.save(os.path.join(OUT_MOBS, "flame_imp_4dir.png"))
    strip.crop((0, 0, 64, 64)).save(os.path.join(OUT_MOBS, "flame_imp.png"))
    print("Processed flame_imp (6x12 animated sheet + 4dir)")


def process_2x2_mob(mob_id: str, src_path: str, canvas_size: int, target_h: int):
    raw = Image.open(src_path).convert("RGBA")
    w, h = raw.size
    hw, hh = w // 2, h // 2
    quads = [
        raw.crop((0, 0, hw, hh)),
        raw.crop((hw, 0, w, hh)),
        raw.crop((0, hh, hw, h)),
        raw.crop((hw, hh, w, h)),
    ]
    strip = Image.new("RGBA", (canvas_size * 4, canvas_size), (0, 0, 0, 0))
    for i, q in enumerate(quads):
        cleaned = remove_white_bg(q)
        fitted = fit_to_cell(cleaned, canvas_size, target_h)
        strip.alpha_composite(fitted, (i * canvas_size, 0))
    strip.save(os.path.join(OUT_MOBS, f"{mob_id}_4dir.png"))
    strip.crop((0, 0, canvas_size, canvas_size)).save(os.path.join(OUT_MOBS, f"{mob_id}.png"))
    print(f"Processed {mob_id} from {os.path.basename(src_path)} ({canvas_size}x{canvas_size} x 4 dirs)")


def build_chain_wraith():
    """
    Craft a matching 16-bit tactics 4-dir Chain Wraith derived directly from Scout's
    clean 4-dir hooded silhouette, transformed into a dark-indigo spectral phantom
    with pitch-black hood void, glowing cyan eyes, tattered wispy robe hem, and an
    iron chain + glowing cyan soul-hook!
    """
    scout_4dir_path = os.path.join(OUT_UNITS, "blue", "scout_4dir.png")
    scout = Image.open(scout_4dir_path).convert("RGBA")
    cs = 64
    strip = Image.new("RGBA", (cs * 4, cs), (0, 0, 0, 0))

    for d_idx in range(4):
        cell = scout.crop((d_idx * cs, 0, (d_idx + 1) * cs, cs)).copy()
        px = cell.load()
        # 1. Transform palette into spectral deep-indigo / charcoal shadow robes
        for y in range(cs):
            for x in range(cs):
                r, g, b, a = px[x, y]
                if a < 128:
                    continue
                lum = (r * 299 + g * 587 + b * 114) / 1000.0
                hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
                deg = hh * 360.0
                if lum < 45:
                    px[x, y] = (24, 18, 34, 255)  # crisp dark spectral ink
                elif 185 <= deg <= 255 and ss > 0.25:
                    # Hood/cloak -> deep ghostly indigo-violet
                    px[x, y] = (int(42 + lum * 0.28), int(38 + lum * 0.30), int(78 + lum * 0.42), 255)
                elif 12 <= deg <= 48 and ss > 0.28 and y < 34:
                    # Skin/face inside front hood -> deep shadowy hood void!
                    if d_idx < 2:
                        px[x, y] = (18, 14, 28, 255)
                    else:
                        px[x, y] = (46, 42, 74, 255)
                elif ss < 0.20 and lum > 130:
                    # Steel dagger blades -> ghostly iron links / cyan sheen
                    px[x, y] = (int(110 + lum * 0.35), int(155 + lum * 0.38), int(190 + lum * 0.25), 255)
                else:
                    # Tunic/leather/boots -> dark smoky charcoal-indigo robe
                    px[x, y] = (int(32 + lum * 0.22), int(32 + lum * 0.24), int(54 + lum * 0.32), 255)

        dr = ImageDraw.Draw(cell)
        # 2. Flowing tattered spectral hem covering boots
        dr.polygon([(20, 44), (44, 44), (46, 56), (40, 52), (35, 59), (30, 53), (24, 58), (18, 53)], fill=C("282442"), outline=INK)
        dr.polygon([(23, 45), (41, 45), (42, 53), (35, 56), (25, 54)], fill=C("3a355e"))
        # Soft cyan spectral wisp highlight along bottom hem
        for wx, wy in [(24, 56), (35, 57), (43, 54)]:
            dr.point([(wx, wy), (wx, wy - 1)], fill=C("6fd0d8"))

        # 3. Eerie glowing cyan eyes inside hood on front views (SW=0, SE=1)
        if d_idx == 0:  # SW (looking left-down)
            dr.rectangle([24, 24, 26, 26], fill=C("5cf2ff"))
            dr.rectangle([29, 25, 31, 27], fill=C("5cf2ff"))
            # Spectral iron chain + hooked blade trailing left
            for cx, cy in [(18, 38), (14, 40), (10, 43)]:
                dr.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=C("9aa8bd"), outline=INK)
            dr.polygon([(10, 43), (4, 46), (8, 51), (12, 46)], fill=C("6ef5ff"), outline=INK)
        elif d_idx == 1:  # SE (looking right-down)
            dr.rectangle([33, 25, 35, 27], fill=C("5cf2ff"))
            dr.rectangle([38, 24, 40, 26], fill=C("5cf2ff"))
            for cx, cy in [(46, 38), (50, 40), (54, 43)]:
                dr.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=C("9aa8bd"), outline=INK)
            dr.polygon([(54, 43), (60, 46), (56, 51), (52, 46)], fill=C("6ef5ff"), outline=INK)
        elif d_idx == 2:  # NW
            for cx, cy in [(16, 37), (12, 39), (8, 42)]:
                dr.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=C("9aa8bd"), outline=INK)
            dr.polygon([(8, 42), (3, 45), (7, 49)], fill=C("6ef5ff"), outline=INK)
        else:  # NE
            for cx, cy in [(48, 37), (52, 39), (56, 42)]:
                dr.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=C("9aa8bd"), outline=INK)
            dr.polygon([(56, 42), (61, 45), (57, 49)], fill=C("6ef5ff"), outline=INK)

        strip.alpha_composite(cell, (d_idx * cs, 0))

    strip.save(os.path.join(OUT_MOBS, "chain_wraith_4dir.png"))
    strip.crop((0, 0, cs, cs)).save(os.path.join(OUT_MOBS, "chain_wraith.png"))
    print("Built chain_wraith (4-dir spectral hood + iron soul-chain)")


def build_cinder_dragon():
    """
    Craft a rich, multi-shaded 72x72 4-direction fantasy Cinder Dragon boss matching
    the exact 16-bit tactics pixel-art shading & crimson/gold palette of Flame Imp.
    """
    cs = 72
    strip = Image.new("RGBA", (cs * 4, cs), (0, 0, 0, 0))

    def draw_dragon_view(front: bool, flip_x: bool) -> Image.Image:
        # Draw at 1x crisp tactical pixel scale (36x36) then 2x nearest -> authentic chunky pixel art!
        im = Image.new("RGBA", (36, 36), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)

        RED_D = C("781f1e")
        RED_M = C("b53128")
        RED_H = C("de5235")
        WING_M = C("691b22")
        WING_L = C("94282c")
        GOLD_D = C("b87b28")
        GOLD_M = C("e8b448")
        GOLD_H = C("ffe382")
        HORN = C("e8dec5")
        HORN_D = C("9e927c")
        FIRE = C("ff8c2e")
        FIRE_H = C("fff07c")

        # Back wing
        d.polygon([(19, 15), (31, 5), (33, 15), (27, 19), (20, 19)], fill=WING_M)
        d.polygon([(20, 15), (29, 8), (30, 14), (24, 17)], fill=WING_L)
        d.line([(19, 15), (31, 5)], fill=RED_D)
        d.line([(20, 16), (31, 12)], fill=RED_D)

        # Front wing (left side)
        d.polygon([(15, 16), (4, 6), (2, 16), (8, 20), (14, 20)], fill=WING_M)
        d.polygon([(14, 16), (6, 9), (5, 15), (10, 18)], fill=WING_L)
        d.line([(15, 16), (4, 6)], fill=RED_D)

        # Tail curving right with fiery spade tip
        d.polygon([(21, 25), (30, 27), (33, 22), (31, 29), (21, 29)], fill=RED_M)
        d.polygon([(31, 21), (34, 19), (34, 23)], fill=FIRE)
        d.point((33, 21), fill=FIRE_H)

        # Muscular dragon body & legs
        d.ellipse([10, 17, 25, 30], fill=RED_M)
        d.arc([11, 18, 24, 29], 190, 350, fill=RED_H)
        d.arc([11, 18, 24, 29], 20, 170, fill=RED_D)

        # Ribbed golden belly on front, ridged dorsal spines on back
        if front:
            d.ellipse([13, 20, 21, 29], fill=GOLD_M)
            d.line([(14, 22), (20, 22)], fill=GOLD_D)
            d.line([(14, 25), (20, 25)], fill=GOLD_D)
            d.line([(15, 27), (19, 27)], fill=GOLD_D)
            d.point([(16, 21), (17, 24)], fill=GOLD_H)
        else:
            for sy in (14, 18, 22, 26):
                d.polygon([(17, sy - 1), (19, sy + 1), (16, sy + 1)], fill=GOLD_M)

        # Heavy clawed legs
        d.rectangle([11, 27, 15, 32], fill=RED_D)
        d.rectangle([12, 27, 14, 31], fill=RED_M)
        d.rectangle([20, 27, 24, 32], fill=RED_D)
        d.rectangle([21, 27, 23, 31], fill=RED_M)
        d.point([(11, 32), (13, 32), (21, 32), (23, 32)], fill=HORN)

        # Neck & fierce horned dragon head (facing SW = left-down)
        d.polygon([(13, 19), (14, 10), (21, 11), (20, 19)], fill=RED_M)
        d.line([(15, 11), (15, 18)], fill=RED_H)

        # Snout & jaw
        if front:
            d.polygon([(8, 12), (15, 8), (22, 10), (21, 16), (11, 17), (7, 15)], fill=RED_M)
            d.polygon([(9, 12), (15, 9), (20, 11), (14, 13)], fill=RED_H)
            # Fierce glowing golden eye & nostrils + flame ember at jaws
            d.rectangle([12, 11, 14, 13], fill=FIRE_H)
            d.point((12, 12), fill=INK)
            d.point([(8, 15), (9, 16)], fill=FIRE)
            d.point((7, 16), fill=FIRE_H)
            d.point([(10, 16), (13, 16)], fill=HORN)  # fangs
        else:
            d.polygon([(11, 10), (16, 8), (22, 10), (21, 16), (12, 16)], fill=RED_M)
            d.polygon([(13, 10), (19, 10), (19, 13), (13, 13)], fill=RED_D)

        # Curved ivory horns
        d.line([(15, 9), (12, 4)], fill=HORN, width=2)
        d.point((12, 4), fill=HORN_D)
        d.line([(20, 9), (23, 4)], fill=HORN, width=2)
        d.point((23, 4), fill=HORN_D)

        outlined = add_pixel_outline(im, INK)
        if flip_x:
            outlined = outlined.transpose(Image.FLIP_LEFT_RIGHT)
        return outlined.resize((cs, cs), Image.NEAREST)

    views = [
        draw_dragon_view(front=True, flip_x=False),   # SW
        draw_dragon_view(front=True, flip_x=True),    # SE
        draw_dragon_view(front=False, flip_x=False),  # NW
        draw_dragon_view(front=False, flip_x=True),   # NE
    ]
    for i, v in enumerate(views):
        strip.alpha_composite(v, (i * cs, 0))

    strip.save(os.path.join(OUT_MOBS, "cinder_dragon_4dir.png"))
    strip.crop((0, 0, cs, cs)).save(os.path.join(OUT_MOBS, "cinder_dragon.png"))
    print("Built cinder_dragon (72x72 x 4 dirs crimson/gold boss dragon)")


def build_showcase():
    bg = (43, 42, 56, 255)
    mobs = ["dire_boar", "flame_imp", "goblin_sapper", "stone_troll", "chain_wraith", "cinder_dragon"]
    sheet = Image.new("RGBA", (320, len(mobs) * 76 + 16), bg)
    for row, mid in enumerate(mobs):
        p = os.path.join(OUT_MOBS, f"{mid}_4dir.png")
        if os.path.exists(p):
            s4 = Image.open(p).convert("RGBA")
            sheet.alpha_composite(s4, (8, 8 + row * 76 + (72 - s4.height) // 2))
    out_qa = os.path.join(ROOT, "tools", "art_gen", "mobs_showcase.png")
    sheet.save(out_qa)
    print(f"Saved mob showcase: {out_qa}")


def main():
    process_flame_imp()
    process_2x2_mob("dire_boar", os.path.join(ARTIFACT_DIR, "dire_boar_4dir_sheet_1798298718304.jpg"), 64, 46)
    process_2x2_mob("goblin_sapper", os.path.join(ARTIFACT_DIR, "goblin_sapper_4dir_chunky_1798298732228.jpg"), 64, 46)
    process_2x2_mob("stone_troll", os.path.join(ARTIFACT_DIR, "stone_troll_4dir_1798298718511.jpg"), 68, 56)
    build_chain_wraith()
    build_cinder_dragon()
    build_showcase()


if __name__ == "__main__":
    main()
