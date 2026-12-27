"""
Processes the user-uploaded 6x4 Rider lance sheet (transparent RGBA) across all
4 factions (blue, red, amber, teal) into:
  - rider_attack.png  (492 x 272 = 6x4 of 82x68, full lance/arc headroom)
  - rider_4dir.png    (272 x 68  = 4x1 of 68x68, from Frame 0 of each row)
  - rider_front.png   (68 x 68, SW idle)
  - rider_back.png    (68 x 68, NW idle)

Fixes Row 0 Col 2 (SW wind-up frame that faced SE) by flipping it horizontally
so the entire SW attack row charges consistently toward the bottom-left.
"""
import colorsys
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_UNITS = os.path.join(ROOT, "assets", "sprites", "units")
RIDER_SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798379861285_cdd5eeb9.png"

FACTIONS = {
    "blue": None,
    "red": 0.012,
    "amber": 0.105,
    "teal": 0.465,
}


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
            if 205.0 <= deg <= 258.0 and ss >= 0.30 and vv >= 0.16:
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
            elif aa >= 45 and (rr + gg + bb) > 420:
                rp[x, y] = (rr, gg, bb, aa)
            else:
                rp[x, y] = (0, 0, 0, 0)
    return im


def main():
    src = Image.open(RIDER_SRC).convert("RGBA")
    sw, sh = src.width // 6, src.height // 4

    raw_cells = []
    for r in range(4):
        row = []
        for c in range(6):
            sub = src.crop((c * sw, r * sh, (c + 1) * sw, (r + 1) * sh))
            # Fix Row 0 Col 2 which faced SE instead of SW in the source sheet
            if r == 0 and c == 2:
                sub = sub.transpose(Image.FLIP_LEFT_RIGHT)
            row.append(sub)
        raw_cells.append(row)

    # Shared scale matching existing rider_4dir target height (58 px) & bot_margin (3 px)
    c0_bb = raw_cells[0][0].getbbox()
    target_h = 58
    scale = float(target_h) / float(c0_bb[3] - c0_bb[1])
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))

    # 1. Build 6x4 attack sheet (82x68 per cell)
    aw, ah = 82, 68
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

    # 2. Build 4dir strip (68x68 per cell) from Frame 0 of each row
    dw, dh = 68, 68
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
        atk_im = recolor_faction(atk_blue, hue)
        strip_im = recolor_faction(strip_blue, hue)
        atk_im.save(os.path.join(fdir, "rider_attack.png"))
        strip_im.save(os.path.join(fdir, "rider_4dir.png"))
        strip_im.crop((0, 0, dw, dh)).save(os.path.join(fdir, "rider_front.png"))
        strip_im.crop((2 * dw, 0, 3 * dw, dh)).save(os.path.join(fdir, "rider_back.png"))
        print(f"Saved {fcol}/rider_{{4dir,attack,front,back}}.png (scale={scale:.3f})")

    # QA preview: 4dir strip on top row, SW 6-frame attack row on bottom row
    bg = (43, 42, 56, 255)
    qa = Image.new("RGBA", (aw * 6 + 16, dh + ah + 24), bg)
    qa.alpha_composite(strip_blue, (8, 8))
    qa.alpha_composite(atk_blue.crop((0, 0, aw * 6, ah)), (8, dh + 16))
    qa_p = os.path.join(ROOT, "tools", "art_gen", "new_rider_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_p)
    print(f"Saved QA preview -> {qa_p}")


if __name__ == "__main__":
    main()
