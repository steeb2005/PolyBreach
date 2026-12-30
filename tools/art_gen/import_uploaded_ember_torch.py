"""Extracts the user-uploaded 6-frame Ember Torch VFX sheet into a crisp
384x80 (6 x 64x80) transparent RGBA sprite sheet:
  assets/sprites/vfx/ember_torch_sheet.png

Also saves a zoomed QA preview overlaid on field_0.png:
  temp/art_previews/ember_torch_preview.png
"""
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\.user_uploaded\media_1798592494275_ac869e5c.png"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "ember_torch_sheet.png")
TILE_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
PREVIEW_PATH = os.path.join(ROOT, "temp", "art_previews", "ember_torch_preview.png")

CELL_W, CELL_H = 64, 80
TARGET_BOT_Y = 72
SCALE = 0.20  # Widest frame (294px) -> ~59px wide, filling a 72x36 isometric tile crisply


def main() -> None:
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)

    full = Image.open(SRC).convert("RGBA")
    arr = np.array(full)
    col_has = (arr[:, :, 3] > 20).any(axis=0)

    segs = []
    in_seg = False
    start = 0
    for x, v in enumerate(col_has):
        if v and not in_seg:
            start = x
            in_seg = True
        elif not v and in_seg:
            segs.append((start, x))
            in_seg = False
    if in_seg:
        segs.append((start, len(col_has)))

    if len(segs) != 6:
        raise ValueError(f"Expected 6 frames, found {len(segs)}: {segs}")

    # Common baseline from ground frames 1..5 so the drop -> impact -> burst aligns perfectly
    frame_boxes = []
    for x0, x1 in segs:
        sub = arr[:, x0:x1]
        ys, xs = np.where(sub[:, :, 3] > 20)
        frame_boxes.append((x0 + int(xs.min()), int(ys.min()), x0 + int(xs.max()) + 1, int(ys.max()) + 1))

    ground_bot_src = int(round(np.median([b[3] for b in frame_boxes[1:]])))

    strip = Image.new("RGBA", (CELL_W * 6, CELL_H), (0, 0, 0, 0))
    for i, (x0, y0, x1, y1) in enumerate(frame_boxes):
        crop = full.crop((x0, y0, x1, y1))
        nw = max(1, int(round(crop.width * SCALE)))
        nh = max(1, int(round(crop.height * SCALE)))
        # Preserve crisp pixel-art edges without mushy gray fringes
        res = crop.resize((nw, nh), Image.NEAREST)
        rp = res.load()
        for py in range(nh):
            for px in range(nw):
                r, g, b, a = rp[px, py]
                rp[px, py] = (r, g, b, 255 if a >= 115 else 0)

        ox = (CELL_W - nw) // 2
        if i == 0:
            # Frame 0 is the falling ember above the tile — preserve its relative height above ground baseline!
            dist_above_ground = (ground_bot_src - y1) * SCALE
            oy = max(2, int(round(TARGET_BOT_Y - dist_above_ground - nh)))
        else:
            oy = max(2, TARGET_BOT_Y - nh)

        cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        cell.alpha_composite(res, (ox, oy))
        strip.alpha_composite(cell, (i * CELL_W, 0))
        print(f"Frame {i}: {x1-x0}x{y1-y0} -> {nw}x{nh} at ({ox}, {oy}) bot={oy+nh}")

    strip.save(OUT_PATH, format="PNG")
    print(f"Saved -> {OUT_PATH} ({strip.size})")

    # Build QA preview showing all 6 frames overlaid on field_0.png tiles at 2x zoom
    field = Image.open(TILE_PATH).convert("RGBA")
    qa = Image.new("RGBA", (6 * 88 + 16, 124), (38, 35, 48, 255))
    draw = ImageDraw.Draw(qa)
    labels = ["0 Drop", "1 Impact", "2 Blaze", "3 Burst", "4 Smoke", "5 Embers"]
    for i in range(6):
        ox = 16 + i * 88
        qa.alpha_composite(field, (ox, 16))
        fr = strip.crop((i * CELL_W, 0, (i + 1) * CELL_W, CELL_H))
        # Diamond center of field_0 (72x96) is (36, 58); anchor flame base (y=72) at (36, 66)
        qa.alpha_composite(fr, (ox + 36 - CELL_W // 2, 16 + 66 - TARGET_BOT_Y))
        draw.text((ox + 12, 108), labels[i], fill=(242, 224, 186, 255))

    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(PREVIEW_PATH, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
