"""Import the uploaded 6x4 Sunblade Sultanate (desert) Mystic attack sheet.

Matches exact cell dimensions (76x64 -> 456x256), character height (54 px),
and foot baseline (y=60) of assets/sprites/units/sunblade_sultanate/mystic_4dir.png.
Preserves bright turquoise sun-disk staff glow & floating incense censer.
Fixes Row 2 (NW) frame 5 which was flipped to NE in the source sheet.
"""
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT = r"e:\Slop\Personal Projects\Turn Based Game"
UPLOAD = r"C:\Users\user\.gemini\antigravity\brain\6d433cb4-8da0-4634-8b93-244c2466537d\.user_uploaded\media_1798626412136_3519cd52.png"
OUT_MAIN = os.path.join(ROOT, "assets", "sprites", "units", "sunblade_sultanate", "mystic_attack.png")
OUT_STAGE = os.path.join(ROOT, "proposed_desert_biome", "sunblade_sultanate", "mystic_attack.png")
IDLE_PATH = os.path.join(ROOT, "assets", "sprites", "units", "sunblade_sultanate", "mystic_4dir.png")
PREVIEW_OUT = os.path.join(ROOT, "temp", "art_previews", "sunblade_mystic_attack_check.png")

CELL_W, CELL_H = 76, 64
COLS, ROWS = 6, 4
TARGET_H = 54.0
TARGET_BOT = 60  # inclusive bottom pixel matching mystic_4dir.png


def crop_alpha(im: Image.Image, thresh: int = 24) -> tuple[Image.Image, tuple[int, int, int, int]]:
    arr = np.array(im)
    ys, xs = np.where(arr[:, :, 3] > thresh)
    if len(ys) == 0:
        return Image.new("RGBA", (1, 1), (0, 0, 0, 0)), (0, 0, 0, 0)
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    return im.crop((x0, y0, x1, y1)), (x0, y0, x1, y1)


def find_grid_bands(alpha: np.ndarray, expected: int, axis: int) -> list[tuple[int, int]]:
    proj = (alpha > 24).any(axis=axis)
    bands: list[tuple[int, int]] = []
    in_b = False
    start = 0
    for i, val in enumerate(proj):
        if val and not in_b:
            in_b = True
            start = i
        elif not val and in_b:
            in_b = False
            if i - start >= 8:
                bands.append((start, i))
    if in_b and len(proj) - start >= 8:
        bands.append((start, len(proj)))
    if len(bands) == expected:
        return bands
    total = alpha.shape[1 - axis]
    step = total / expected
    return [(int(round(i * step)), int(round((i + 1) * step))) for i in range(expected)]


def clean_pixels(im: Image.Image) -> Image.Image:
    """Crisp dark outlines while keeping glowing turquoise staff magic & censer smoke."""
    arr = np.array(im).copy()
    a = arr[:, :, 3]
    cyan_glow = (arr[:, :, 1].astype(int) + arr[:, :, 2].astype(int)) > 320
    lum = arr[:, :, 0].astype(int) + arr[:, :, 1].astype(int) + arr[:, :, 2].astype(int)
    keep = (a >= 95) | ((a >= 40) & (cyan_glow | (lum > 460)))
    arr[~keep] = [0, 0, 0, 0]
    arr[a >= 120, 3] = 255
    return Image.fromarray(arr, "RGBA")


def main() -> None:
    src = Image.open(UPLOAD).convert("RGBA")
    arr = np.array(src)
    alpha = arr[:, :, 3]

    row_bands = find_grid_bands(alpha, ROWS, axis=1)
    col_bands = find_grid_bands(alpha, COLS, axis=0)
    print("Row bands:", row_bands)
    print("Col bands:", col_bands)

    crops = []
    ref_heights = []
    for r in range(ROWS):
        y0, y1 = row_bands[r]
        row_crops = []
        for c in range(COLS):
            x0, x1 = col_bands[c]
            cell_im = src.crop((x0, y0, x1, y1))
            cropped, _ = crop_alpha(cell_im, thresh=24)
            row_crops.append(cropped)
            if c in (0, 5):
                ref_heights.append(cropped.height)
        crops.append(row_crops)

    # Fix Row 2 (NW) frame 5 (was facing NE with staff on right in source image)
    crops[2][5] = crops[2][0].copy()

    median_h = float(np.median(ref_heights))
    scale = TARGET_H / median_h
    max_sw = max(im.width * scale for row in crops for im in row)
    max_sh = max(im.height * scale for row in crops for im in row)
    print(f"Median idle height: {median_h:.1f} px -> uniform scale: {scale:.4f}")
    print(f"Scaled max frame size: {max_sw:.1f} x {max_sh:.1f} (cell {CELL_W}x{CELL_H})")
    if max_sw > CELL_W - 2:
        scale *= (CELL_W - 2) / max_sw
        print(f"Clamped uniform scale for width: {scale:.4f}")

    sheet = Image.new("RGBA", (CELL_W * COLS, CELL_H * ROWS), (0, 0, 0, 0))
    for r in range(ROWS):
        for c in range(COLS):
            im = crops[r][c]
            nw = max(1, int(round(im.width * scale)))
            nh = max(1, int(round(im.height * scale)))
            resized = im.resize((nw, nh), Image.Resampling.LANCZOS)
            resized = clean_pixels(resized)
            resized, _ = crop_alpha(resized, thresh=50)

            rarr = np.array(resized)
            ys, xs = np.where(rarr[:, :, 3] > 128)
            bot_cut = int(resized.height * 0.72)
            foot_xs = xs[ys >= bot_cut]
            foot_cx = float(np.mean(foot_xs)) if len(foot_xs) > 0 else resized.width * 0.5

            px = int(round(CELL_W * 0.5 - foot_cx))
            px = max(1, min(CELL_W - resized.width - 1, px))
            py = (TARGET_BOT + 1) - resized.height
            py = max(1, min(CELL_H - resized.height, py))

            sheet.alpha_composite(resized, (c * CELL_W + px, r * CELL_H + py))

    os.makedirs(os.path.dirname(OUT_MAIN), exist_ok=True)
    sheet.save(OUT_MAIN)
    print("Saved:", OUT_MAIN, sheet.size)

    if os.path.isdir(os.path.dirname(OUT_STAGE)):
        sheet.save(OUT_STAGE)
        print("Saved:", OUT_STAGE)

    idle = Image.open(IDLE_PATH).convert("RGBA")
    prev_w = CELL_W * (COLS + 1)
    prev_h = CELL_H * ROWS
    prev = Image.new("RGBA", (prev_w, prev_h), (38, 34, 48, 255))
    draw = ImageDraw.Draw(prev)
    labels = ["SW", "SE", "NW", "NE"]
    for r in range(ROWS):
        by = r * CELL_H + TARGET_BOT
        draw.line([(0, by), (prev_w, by)], fill=(80, 220, 120, 120), width=1)
        id_cell = idle.crop((r * 64, 0, (r + 1) * 64, 64))
        prev.alpha_composite(id_cell, (6, r * CELL_H))
        draw.text((2, r * CELL_H + 2), labels[r], fill=(255, 225, 110, 255))
        draw.line([(CELL_W, r * CELL_H), (CELL_W, (r + 1) * CELL_H)], fill=(200, 160, 80, 180), width=1)
        for c in range(COLS):
            ac = sheet.crop((c * CELL_W, r * CELL_H, (c + 1) * CELL_W, (r + 1) * CELL_H))
            prev.alpha_composite(ac, ((c + 1) * CELL_W, r * CELL_H))

    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)
    prev_2x = prev.resize((prev_w * 2, prev_h * 2), Image.Resampling.NEAREST)
    prev_2x.save(PREVIEW_OUT)
    print("Saved preview:", PREVIEW_OUT)


if __name__ == "__main__":
    main()
