"""
Processes the user-uploaded 6x4 Titan warhammer sheet across all 4 factions
(blue, red, amber, teal) into:
  - titan_attack.png  (528 x 304 = 6x4 of 88x76, generous room for hammer slam arcs)
  - titan_4dir.png    (304 x 76  = 4x1 of 76x76, from Frame 0 of each row)
  - titan_front.png   (76 x 76, SW idle)
  - titan_back.png    (76 x 76, NW idle)

Uses strict white flood-fill so white/cyan slam arcs remain intact and keeps
glowing pale-cyan runes intact during faction recoloring.
"""
import colorsys
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_UNITS = os.path.join(ROOT, "assets", "sprites", "units")
TITAN_SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798379669004_e82af1b2.jpg"

FACTIONS = {
    "blue": None,
    "red": 0.012,
    "amber": 0.105,
    "teal": 0.465,
}


def remove_white_bg_strict(im_rgb: Image.Image) -> Image.Image:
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

    # Also clear trapped pure-white background gaps (between arm, hammer shaft, legs)
    # while skipping the silver/cyan slam arcs (frames 3 & 4)
    to_clear_gaps = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            mx, mn = max(r, g, b), min(r, g, b)
            if mn >= 242 and (mx - mn) <= 10:
                to_clear_gaps.append((x, y))
    for x, y in to_clear_gaps:
        px[x, y] = (0, 0, 0, 0)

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


def recolor_titan_faction(im: Image.Image, target_hue) -> Image.Image:
    """Shifts royal-blue armor trim/tabard (208-258 deg) while leaving pale cyan runes alone."""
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
            if 208.0 <= deg <= 258.0 and ss >= 0.32 and vv >= 0.16:
                new_s = min(1.0, ss * (1.05 if target_hue < 0.05 else 0.96))
                new_v = min(1.0, vv * (1.08 if target_hue == 0.105 else 1.0))
                nr, ng, nb = colorsys.hsv_to_rgb(target_hue, new_s, new_v)
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    return out


def clean_alpha(im: Image.Image) -> Image.Image:
    rp = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            rr, gg, bb, aa = rp[x, y]
            if aa >= 115:
                rp[x, y] = (rr, gg, bb, 255)
            elif aa >= 45 and (rr + gg + bb) > 460:
                rp[x, y] = (rr, gg, bb, aa)
            else:
                rp[x, y] = (0, 0, 0, 0)
    return im


def main():
    src = Image.open(TITAN_SRC).convert("RGB")
    sw, sh = src.width // 6, src.height // 4

    raw_cells = []
    for r in range(4):
        row = []
        for c in range(6):
            sub = src.crop((c * sw, r * sh, (c + 1) * sw, (r + 1) * sh))
            row.append(remove_white_bg_strict(sub))
        raw_cells.append(row)

    # Shared scale matching titan_4dir target height (66 px) & bot_margin (3 px)
    c0_bb = raw_cells[0][0].getbbox()
    target_h = 66
    scale = float(target_h) / float(c0_bb[3] - c0_bb[1])
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))

    # 1. Build 6x4 attack sheet (88x76 per cell)
    aw, ah = 88, 76
    feet_y_a = ah - 3
    atk_blue = Image.new("RGBA", (aw * 6, ah * 4), (0, 0, 0, 0))
    for r in range(4):
        row_feet_y = raw_cells[r][0].getbbox()[3]
        for c in range(6):
            res = clean_alpha(raw_cells[r][c].resize((nw, nh), Image.LANCZOS))
            cell = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
            ox = (aw - nw) // 2
            oy = int(round(feet_y_a - row_feet_y * scale))
            cell.alpha_composite(res, (ox, oy))
            atk_blue.paste(cell, (c * aw, r * ah))

    # 2. Build 4dir strip (76x76 per cell) from Frame 0 of each row
    dw, dh = 76, 76
    feet_y_d = dh - 3
    strip_blue = Image.new("RGBA", (dw * 4, dh), (0, 0, 0, 0))
    for r in range(4):
        c0 = raw_cells[r][0]
        bb = c0.getbbox()
        res = clean_alpha(c0.resize((nw, nh), Image.LANCZOS))
        cell = Image.new("RGBA", (dw, dh), (0, 0, 0, 0))
        ox = (dw - nw) // 2
        oy = int(round(feet_y_d - bb[3] * scale))
        cell.alpha_composite(res, (ox, oy))
        strip_blue.paste(cell, (r * dw, 0))

    # Save all 4 factions
    for fcol, hue in FACTIONS.items():
        fdir = os.path.join(OUT_UNITS, fcol)
        os.makedirs(fdir, exist_ok=True)
        atk_im = recolor_titan_faction(atk_blue, hue)
        strip_im = recolor_titan_faction(strip_blue, hue)
        atk_im.save(os.path.join(fdir, "titan_attack.png"))
        strip_im.save(os.path.join(fdir, "titan_4dir.png"))
        strip_im.crop((0, 0, dw, dh)).save(os.path.join(fdir, "titan_front.png"))
        strip_im.crop((2 * dw, 0, 3 * dw, dh)).save(os.path.join(fdir, "titan_back.png"))
        print(f"Saved {fcol}/titan_{{4dir,attack,front,back}}.png (scale={scale:.3f})")

    # QA preview: 4dir strip on top row, SW 6-frame attack row on bottom row
    bg = (43, 42, 56, 255)
    qa = Image.new("RGBA", (aw * 6 + 16, dh + ah + 24), bg)
    qa.alpha_composite(strip_blue, (8, 8))
    qa.alpha_composite(atk_blue.crop((0, 0, aw * 6, ah)), (8, dh + 16))
    qa_p = os.path.join(ROOT, "tools", "art_gen", "new_titan_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_p)
    print(f"Saved QA preview -> {qa_p}")


if __name__ == "__main__":
    main()
