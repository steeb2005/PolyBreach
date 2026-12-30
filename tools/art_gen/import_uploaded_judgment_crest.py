"""Extracts the user-uploaded 6-frame Judgment Crest VFX sheet into a crisp
480x216 (6 x 80x216) transparent RGBA sprite sheet:
  assets/sprites/vfx/judgment_crest_sheet.png

Impact center Y sits at y=190 inside each 80x216 cell so the golden sky beam
pierces from high above straight into the center of any 72x36 isometric tile.

Also saves QA preview overlaid on field_0.png:
  temp/art_previews/judgment_crest_preview.png
"""
import os
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\.user_uploaded\media_1798593452931_ca1c3c54.jpg"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "judgment_crest_sheet.png")
TILE_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
PREVIEW_PATH = os.path.join(ROOT, "temp", "art_previews", "judgment_crest_preview.png")

CELL_W, CELL_H = 80, 216
CENTERS_X = [124, 343, 562, 782, 1000, 1220]
SRC_HALF_W = 108
SRC_Y0, SRC_Y1 = 0, 588
SCALE = 0.365
IMPACT_Y_IN_CELL = 190  # Src y=520 * 0.365 = 190


def extract_judgment_frame(sub_rgb: Image.Image) -> Image.Image:
    """Isolates white-cream / blazing gold / amber sky beam, shockwaves, chevrons, and sparkles."""
    arr = np.array(sub_rgb).astype(np.int16)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    # Reject dark slate background, grass green (g > r + 10), and dirt brown (r < 175, g < 115)
    is_white_hot = (r >= 220) & (g >= 210) & (b >= 155)
    is_bright_gold = (r >= 178) & (g >= 122) & (r >= g - 10) & ((r - b) >= 18)
    is_warm_amber = (r >= 165) & (g >= 100) & ((r - g) >= 20) & ((r - b) >= 55)
    # Soft outer golden-glow pixels around sparkles / chevron wings (never green/brown)
    is_spark_glow = (r >= 125) & (g >= 95) & (r >= g + 4) & (b <= 115) & (np.arange(h)[:, None] < 450)
    mask = is_white_hot | is_bright_gold | is_warm_amber | is_spark_glow

    # Extra grass + dirt protection in tile zone (y >= 460):
    # - Grass: green dominates red
    # - Dirt lip: dull tan-brown (r < 206 or g < 148)
    in_tile = np.arange(h)[:, None] >= 460
    grass_guard = in_tile & (g > r + 6)
    dirt_guard = in_tile & ((r < 206) | (g < 148))
    mask &= ~(grass_guard | dirt_guard)
    # Also exclude very bottom dirt face below the tile's golden ring (y >= 572)
    mask[572:, :] = False

    # Drop tiny 1-2px JPEG specks (keep crisp 3px+ sparkles & diamond dots)
    vis = np.zeros((h, w), dtype=bool)
    clean = np.zeros((h, w), dtype=bool)
    for y in range(h):
        for x in range(w):
            if mask[y, x] and not vis[y, x]:
                q = deque([(x, y)])
                vis[y, x] = True
                pts = []
                while q:
                    qx, qy = q.popleft()
                    pts.append((qx, qy))
                    for nx, ny in ((qx - 1, qy), (qx + 1, qy), (qx, qy - 1), (qx, qy + 1),
                                   (qx - 1, qy - 1), (qx + 1, qy - 1), (qx - 1, qy + 1), (qx + 1, qy + 1)):
                        if 0 <= nx < w and 0 <= ny < h and mask[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((nx, ny))
                # Keep small floating spark dots in the upper sky area, larger solid elements anywhere
                if len(pts) >= 4 or (y < 470 and len(pts) >= 2):
                    for qx, qy in pts:
                        clean[qy, qx] = True

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.array(sub_rgb)
    rgba[:, :, 3] = np.where(clean, 255, 0).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def main() -> None:
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)

    full = Image.open(SRC).convert("RGB")
    strip = Image.new("RGBA", (CELL_W * 6, CELL_H), (0, 0, 0, 0))

    nw = int(round(SRC_HALF_W * 2 * SCALE))
    nh = int(round((SRC_Y1 - SRC_Y0) * SCALE))
    ox = (CELL_W - nw) // 2
    oy = 0

    for i, cx in enumerate(CENTERS_X):
        sub = full.crop((cx - SRC_HALF_W, SRC_Y0, cx + SRC_HALF_W, SRC_Y1))
        vfx = extract_judgment_frame(sub)
        res = vfx.resize((nw, nh), Image.LANCZOS)
        rp = res.load()
        for py in range(nh):
            for px in range(nw):
                rr, gg, bb, aa = rp[px, py]
                if aa >= 95:
                    rp[px, py] = (rr, gg, bb, 255)
                elif aa >= 45 and rr >= 190 and gg >= 145:
                    rp[px, py] = (rr, gg, bb, 255)
                else:
                    rp[px, py] = (0, 0, 0, 0)

        cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        cell.alpha_composite(res, (ox, oy))
        strip.alpha_composite(cell, (i * CELL_W, 0))
        print(f"Frame {i}: bbox={cell.getbbox()}")

    strip.save(OUT_PATH, format="PNG")
    print(f"Saved -> {OUT_PATH} ({strip.size})")

    field = Image.open(TILE_PATH).convert("RGBA")
    qa = Image.new("RGBA", (6 * 96 + 16, 256), (36, 33, 46, 255))
    draw = ImageDraw.Draw(qa)
    for i in range(6):
        px = 16 + i * 96
        # Draw tile diamond center at (px+44, 196) -> field top-left is (px+8, 138)
        qa.alpha_composite(field, (px + 8, 138))
        fr = strip.crop((i * CELL_W, 0, (i + 1) * CELL_W, CELL_H))
        qa.alpha_composite(fr, (px + 44 - CELL_W // 2, 196 - IMPACT_Y_IN_CELL))
        draw.text((px + 18, 238), f"Frame {i+1}", fill=(255, 224, 128, 255))

    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(PREVIEW_PATH, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
