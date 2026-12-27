"""
Processes the user-uploaded 6x4 attack sprite sheets for Defender and Warrior
across all 4 factions (blue, red, amber, teal) into:
  - assets/sprites/units/<faction>/defender_attack.png  (432 x 272 = 6x4 of 72x68)
  - assets/sprites/units/<faction>/warrior_attack.png   (432 x 256 = 6x4 of 72x64)

Each unit uses a single shared scale factor locked to its *_4dir.png idle height
and feet baseline so idle -> attack transitions stay seamlessly aligned!
"""
import colorsys
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_UNITS = os.path.join(ROOT, "assets", "sprites", "units")

DEFENDER_SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798378963777_0fdf1582.png"
WARRIOR_SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798379250206_35ec90eb.jpg"

FACTIONS = {
    "blue": None,
    "red": 0.012,
    "amber": 0.105,
    "teal": 0.465,
}


def remove_white_bg_strict(im_rgb: Image.Image) -> Image.Image:
    """Flood-fills pure white exterior background while keeping pale gray slash arcs solid."""
    rgba = im_rgb.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(r, g, b, a):
        if a < 16:
            return True
        mx, mn = max(r, g, b), min(r, g, b)
        return mn > 238 and (mx - mn) < 18

    visited = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx] and is_bg(*px[nx, ny]):
                visited[ny][nx] = True
                q.append((nx, ny))

    # Light single-pass trim only on bright near-white fringe pixels touching alpha=0
    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            mx, mn = max(r, g, b), min(r, g, b)
            if mn > 224 and (mx - mn) < 16:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)
    return rgba


def recolor_faction(im: Image.Image, target_hue) -> Image.Image:
    if target_hue is None:
        return im.copy()
    out = im.copy().convert("RGBA")
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 16:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            deg = hh * 360.0
            if 200.0 <= deg <= 258.0 and ss >= 0.28 and vv >= 0.16:
                new_s = min(1.0, ss * (1.05 if target_hue < 0.05 else 0.96))
                new_v = min(1.0, vv * (1.08 if target_hue == 0.105 else 1.0))
                nr, ng, nb = colorsys.hsv_to_rgb(target_hue, new_s, new_v)
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    return out


def build_attack_sheet(unit_name: str, src_path: str, cell_w: int, cell_h: int, target_c0_h: int, bot_margin: int, is_white_bg: bool):
    src = Image.open(src_path)
    sw, sh = src.width // 6, src.height // 4

    # First pass: extract all 24 cells cleanly as RGBA
    raw_cells = []
    for r in range(4):
        row = []
        for c in range(6):
            sub = src.crop((c * sw, r * sh, (c + 1) * sw, (r + 1) * sh))
            if is_white_bg:
                rgba = remove_white_bg_strict(sub)
            else:
                rgba = sub.convert("RGBA")
                px = rgba.load()
                for y in range(sh):
                    for x in range(sw):
                        rr, gg, bb, aa = px[x, y]
                        px[x, y] = (rr, gg, bb, aa if aa >= 45 else 0)
            row.append(rgba)
        raw_cells.append(row)

    # Shared scale locked to frame (0, 0) height matching *_4dir.png idle height!
    c0_bb = raw_cells[0][0].getbbox()
    scale = float(target_c0_h) / float(c0_bb[3] - c0_bb[1])
    feet_y = cell_h - bot_margin

    # Build blue master sheet
    blue_sheet = Image.new("RGBA", (cell_w * 6, cell_h * 4), (0, 0, 0, 0))
    for r in range(4):
        # Use row's frame 0 bottom so entire swing animation stays planted on the ground!
        r0_bb = raw_cells[r][0].getbbox()
        row_feet_src_y = r0_bb[3]
        for c in range(6):
            cell_im = raw_cells[r][c]
            nw = max(1, int(round(sw * scale)))
            nh = max(1, int(round(sh * scale)))
            res = cell_im.resize((nw, nh), Image.LANCZOS)
            # Keep crisp silhouette while letting delicate slash trail pixels fade naturally
            rp = res.load()
            for y in range(nh):
                for x in range(nw):
                    rr, gg, bb, aa = rp[x, y]
                    if aa >= 115:
                        rp[x, y] = (rr, gg, bb, 255)
                    elif aa >= 45 and (rr + gg + bb) > 480:
                        # Pale swing arc trail pixel
                        rp[x, y] = (rr, gg, bb, aa)
                    else:
                        rp[x, y] = (0, 0, 0, 0)

            out_cell = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
            ox = (cell_w - nw) // 2
            oy = int(round(feet_y - row_feet_src_y * scale))
            out_cell.alpha_composite(res, (ox, oy))
            blue_sheet.paste(out_cell, (c * cell_w, r * cell_h))

    # Save all 4 factions
    for fcol, hue in FACTIONS.items():
        fdir = os.path.join(OUT_UNITS, fcol)
        os.makedirs(fdir, exist_ok=True)
        out_im = recolor_faction(blue_sheet, hue)
        out_p = os.path.join(fdir, f"{unit_name}_attack.png")
        out_im.save(out_p)
        print(f"Saved {fcol}/{unit_name}_attack.png ({out_im.size[0]}x{out_im.size[1]}, cell={cell_w}x{cell_h}, scale={scale:.3f})")

    return blue_sheet


def main():
    d_blue = build_attack_sheet("defender", DEFENDER_SRC, cell_w=72, cell_h=68, target_c0_h=52, bot_margin=3, is_white_bg=False)
    w_blue = build_attack_sheet("warrior", WARRIOR_SRC, cell_w=72, cell_h=64, target_c0_h=42, bot_margin=4, is_white_bg=True)

    # QA preview: row 0 (SW) of Defender + Warrior side-by-side with their 4dir idle frames on dark slate
    bg = (43, 42, 56, 255)
    qa = Image.new("RGBA", (72 * 7 + 16, 68 * 2 + 24), bg)
    d4 = Image.open(os.path.join(OUT_UNITS, "blue", "defender_4dir.png")).convert("RGBA").crop((0, 0, 64, 64))
    w4 = Image.open(os.path.join(OUT_UNITS, "blue", "warrior_4dir.png")).convert("RGBA").crop((0, 0, 64, 64))

    qa.alpha_composite(d4, (8, 8))
    qa.alpha_composite(d_blue.crop((0, 0, 72 * 6, 68)), (8 + 72, 4))
    qa.alpha_composite(w4, (8, 84))
    qa.alpha_composite(w_blue.crop((0, 0, 72 * 6, 64)), (8 + 72, 84))

    qa_p = os.path.join(ROOT, "tools", "art_gen", "new_attacks_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_p)
    print(f"Saved QA preview -> {qa_p}")


if __name__ == "__main__":
    main()
