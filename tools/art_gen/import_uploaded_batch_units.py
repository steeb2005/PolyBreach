"""
Processes the 3 user-uploaded 6x4 transparent RGBA sheets (Archer, Mortar, Swordsman)
across all 4 factions (blue, red, amber, teal) into:
  - <unit>_attack.png  (6x4 grid with generous arc/projectile headroom)
  - <unit>_4dir.png    (4x1 strip from Frame 0 of each row)
  - <unit>_front.png   (SW idle)
  - <unit>_back.png    (NW idle)

Fixes Swordsman Row 2 Col 5 (faced NE instead of NW) by flipping horizontally.
"""
import colorsys
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_UNITS = os.path.join(ROOT, "assets", "sprites", "units")

FACTIONS = {
    "blue": None,
    "red": 0.012,
    "amber": 0.105,
    "teal": 0.465,
}

SPECS = [
    {
        "name": "archer",
        "src": r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798380228483_a04396d0.png",
        "d_size": 64, "a_w": 76, "a_h": 64, "target_h": 50, "bot_margin": 3,
        "flip_cells": set(),
    },
    {
        "name": "mortar",
        "src": r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798380232342_c6a45ede.png",
        "d_size": 68, "a_w": 84, "a_h": 68, "target_h": 56, "bot_margin": 3,
        "flip_cells": set(),
    },
    {
        "name": "swordsman",
        "src": r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798380236021_85b3df25.png",
        "d_size": 64, "a_w": 78, "a_h": 64, "target_h": 52, "bot_margin": 3,
        "flip_cells": {(2, 5)},  # NW return frame faced NE
    },
]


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
            if aa >= 110:
                rp[x, y] = (rr, gg, bb, 255)
            elif aa >= 40 and (rr + gg + bb) > 380:
                rp[x, y] = (rr, gg, bb, aa)
            else:
                rp[x, y] = (0, 0, 0, 0)
    return im


def process_unit(spec: dict):
    name = spec["name"]
    src = Image.open(spec["src"]).convert("RGBA")
    sw, sh = src.width // 6, src.height // 4

    raw_cells = []
    for r in range(4):
        row = []
        for c in range(6):
            sub = src.crop((c * sw, r * sh, (c + 1) * sw, (r + 1) * sh))
            if (r, c) in spec["flip_cells"]:
                sub = sub.transpose(Image.FLIP_LEFT_RIGHT)
            row.append(sub)
        raw_cells.append(row)

    c0_bb = raw_cells[0][0].getbbox()
    scale = float(spec["target_h"]) / float(c0_bb[3] - c0_bb[1])
    nw = max(1, int(round(sw * scale)))
    nh = max(1, int(round(sh * scale)))

    aw, ah = spec["a_w"], spec["a_h"]
    feet_y_a = ah - spec["bot_margin"]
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

    ds = spec["d_size"]
    feet_y_d = ds - spec["bot_margin"]
    strip_blue = Image.new("RGBA", (ds * 4, ds), (0, 0, 0, 0))
    for r in range(4):
        c0 = raw_cells[r][0]
        bb = c0.getbbox()
        res = clean_alpha(c0.resize((nw, nh), Image.LANCZOS))
        cell = Image.new("RGBA", (ds, ds), (0, 0, 0, 0))
        ox = (ds - nw) // 2
        oy = int(round(feet_y_d - bb[3] * scale))
        cell.alpha_composite(res, (ox, oy))
        strip_blue.paste(cell, (r * ds, 0))

    for fcol, hue in FACTIONS.items():
        fdir = os.path.join(OUT_UNITS, fcol)
        os.makedirs(fdir, exist_ok=True)
        atk_im = recolor_faction(atk_blue, hue)
        strip_im = recolor_faction(strip_blue, hue)
        atk_im.save(os.path.join(fdir, f"{name}_attack.png"))
        strip_im.save(os.path.join(fdir, f"{name}_4dir.png"))
        strip_im.crop((0, 0, ds, ds)).save(os.path.join(fdir, f"{name}_front.png"))
        strip_im.crop((2 * ds, 0, 3 * ds, ds)).save(os.path.join(fdir, f"{name}_back.png"))
        print(f"Saved {fcol}/{name}_{{4dir,attack,front,back}}.png (scale={scale:.3f})")

    return strip_blue, atk_blue, spec


def main():
    results = [process_unit(s) for s in SPECS]
    bg = (43, 42, 56, 255)
    max_w = max(s["a_w"] * 6 for s in SPECS) + 16
    row_h = 80
    qa = Image.new("RGBA", (max_w, len(results) * row_h * 2 + 16), bg)
    y = 8
    for strip_im, atk_im, s in results:
        qa.alpha_composite(strip_im, (8, y))
        y += s["d_size"] + 6
        qa.alpha_composite(atk_im.crop((0, 0, s["a_w"] * 6, s["a_h"])), (8, y))
        y += s["a_h"] + 16
    qa = qa.crop((0, 0, max_w, y))
    qa_p = os.path.join(ROOT, "tools", "art_gen", "new_batch_units_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_p)
    print(f"Saved QA preview -> {qa_p}")


if __name__ == "__main__":
    main()
