"""
Imports the Goblin Sapper 6x4 bomb-throw attack animation sheet into:
  - assets/sprites/mobs/goblin_sapper_attack.png (384x256 RGBA; 6x4 frames of 64x64)
Row order matches PolyBreach's facing_dir: 0=SW, 1=SE, 2=NW, 3=NE.
Saves QA preview sheet to temp/art_previews/goblin_sapper_attack_preview.png.
"""
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798541517952_cf7de73e.png"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "mobs", "goblin_sapper_attack.png")
PREVIEW_OUT = os.path.join(ROOT, "temp", "art_previews", "goblin_sapper_attack_preview.png")

ROWS = [(24, 204), (204, 394), (394, 582), (582, 756)]
COLS = [(12, 215), (215, 446), (446, 688), (688, 898), (898, 1116), (1116, 1344)]

FRAME_W, FRAME_H = 64, 64
MAX_W, MAX_H = 60, 56
FOOT_Y = 60


def main() -> None:
    src = Image.open(SRC).convert("RGBA")
    cells = []
    max_cw = 0
    max_ch = 0

    for y0, y1 in ROWS:
        row_cells = []
        for x0, x1 in COLS:
            raw = src.crop((x0, y0, x1, y1))
            bb = raw.getbbox()
            crop = raw.crop(bb) if bb else raw
            max_cw = max(max_cw, crop.width)
            max_ch = max(max_ch, crop.height)
            row_cells.append(crop)
        cells.append(row_cells)

    scale = min(float(MAX_W) / float(max_cw), float(MAX_H) / float(max_ch))
    sheet = Image.new("RGBA", (FRAME_W * 6, FRAME_H * 4), (0, 0, 0, 0))

    for ri in range(4):
        for ci in range(6):
            crop = cells[ri][ci]
            nw = max(1, int(round(crop.width * scale)))
            nh = max(1, int(round(crop.height * scale)))
            res = crop.resize((nw, nh), Image.LANCZOS)
            rp = res.load()
            for y in range(nh):
                for x in range(nw):
                    r, g, b, a = rp[x, y]
                    # Preserve tiny orange/gold bomb fuse sparks
                    if a >= 95:
                        rp[x, y] = (r, g, b, 255)
                    elif a >= 45 and r > 170 and g > 80 and b < 110:
                        rp[x, y] = (r, g, b, 235)
                    else:
                        rp[x, y] = (0, 0, 0, 0)
            frame = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
            ox = (FRAME_W - nw) // 2
            oy = max(1, FOOT_Y - nh)
            frame.alpha_composite(res, (ox, oy))
            sheet.alpha_composite(frame, (ci * FRAME_W, ri * FRAME_H))

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    tmp_p = OUT_PATH + ".tmp"
    sheet.save(tmp_p, format="PNG")
    os.replace(tmp_p, OUT_PATH)
    print(f"Saved {OUT_PATH} ({sheet.size}, scale={scale:.3f}, max src={max_cw}x{max_ch})")

    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)
    qa = Image.new("RGBA", sheet.size, (43, 42, 56, 255))
    qa.alpha_composite(sheet)
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(PREVIEW_OUT, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_OUT}")


if __name__ == "__main__":
    main()
