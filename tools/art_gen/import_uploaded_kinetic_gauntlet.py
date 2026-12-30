"""Extracts ONLY frames 1 & 2 (the 2 glowing fist punch frames, no wave frames)
from the user-uploaded 4-dir Kinetic Gauntlet VFX sheet into a crisp,
EXACTLY 2:1-isometric-aligned 192x192 (actually 192x384: 2 cols x 4 rows of 96x96)
transparent RGBA sheet:
  assets/sprites/vfx/kinetic_gauntlet_sheet.png

Fixes:
  1. Uses UNIFORM scaling (no vertical squash!).
  2. Measures each source cell's exact 2-tile grass-top seam & tile slope,
     deskewing/rotating each cell onto exact 2:1 isometric (±26.565°) matching
     move_arrow_4dir.png and field_0.png.
  3. Centers the fist cleanly over the seam midpoint (CELL_W/2, CELL_H/2 + 8).

Row order matches PolyBreach 4-dir convention:
  0 = SW (+y), 1 = SE (+x), 2 = NW (-x), 3 = NE (-y)

Also builds QA preview with move_arrow_4dir.png underneath:
  temp/art_previews/kinetic_gauntlet_preview.png
"""
import math
import os
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\.user_uploaded\media_1798596163947_10420a2a.jpg"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "kinetic_gauntlet_sheet.png")
TILE_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
ARROW_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "move_arrow_4dir.png")
PREVIEW_PATH = os.path.join(ROOT, "temp", "art_previews", "kinetic_gauntlet_preview.png")

CELL_W, CELL_H = 96, 96
COLS, ROWS = 2, 4
TARGET_ISO_DEG = math.degrees(math.atan(0.5))  # exact 26.56505°
SCALE = 0.48  # uniform X & Y scale!

# Source grid bounds on 1152x864 sheet (excluding SW/SE/NW/NE labels at x<80)
ROW_BOUNDS = [(25, 218), (233, 430), (448, 646), (668, 862)]
COL_BOUNDS = [(82, 274), (299, 491)]


def measure_tile_slope_and_seam(sub_rgb: Image.Image, row_idx: int) -> tuple[float, float, float]:
    """Returns (rotation_correction_deg, seam_x, seam_y) from the source grass+dirt strip."""
    arr = np.array(sub_rgb).astype(np.int16)
    red, grn, blu = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    is_dirt = (red > 70) & (red < 200) & (red > grn + 15) & (grn > blu + 8)
    is_grass = (grn > red + 8) & (grn > blu + 18) & (grn > 65)

    xs_use, bot_ys = [], []
    for x in range(arr.shape[1]):
        ys = np.where(is_dirt[:, x])[0]
        if len(ys) > 3:
            xs_use.append(x)
            bot_ys.append(ys.max())
    xs_use = np.array(xs_use)
    bot_ys = np.array(bot_ys)

    apex_x = float(xs_use[np.argmax(bot_ys)])
    left = xs_use < apex_x - 6
    right = xs_use > apex_x + 6
    # Use the LONG edge of the 2-tile strip for the rock-solid angle measurement!
    if row_idx in (0, 3):  # SW / NE: right edge is long (-26.565°)
        slope = float(np.polyfit(xs_use[right], bot_ys[right], 1)[0])
        actual_deg = math.degrees(math.atan(slope))
        # Rotate clockwise if actual is too steep negative, so actual -> -26.565°
        corr_deg = actual_deg - (-TARGET_ISO_DEG)
    else:  # SE / NW: left edge is long (+26.565°)
        slope = float(np.polyfit(xs_use[left], bot_ys[left], 1)[0])
        actual_deg = math.degrees(math.atan(slope))
        corr_deg = actual_deg - (+TARGET_ISO_DEG)

    # Clamp small noise corrections to keep pixel lines razor clean
    if abs(corr_deg) < 0.6:
        corr_deg = 0.0
    corr_deg = max(-5.0, min(5.0, corr_deg))

    # Use the UNOCCLUDED dirt strip bounding box (never covered by the fist above!)
    # for rock-solid seam centering across every row & frame.
    dys, dxs = np.where(is_dirt)
    dirt_min_x, dirt_max_x = float(dxs.min()), float(dxs.max())
    dirt_min_y, dirt_max_y = float(dys.min()), float(dys.max())
    seam_x = (dirt_min_x + dirt_max_x) * 0.5
    # Grass top center sits ~36px above the dirt strip's vertical midpoint in source coords
    seam_y = (dirt_min_y + dirt_max_y) * 0.5 - 32.0
    return corr_deg, seam_x, seam_y


def extract_kinetic_vfx(sub_rgb: Image.Image) -> Image.Image:
    """Isolates electric cyan / ice-blue / white kinetic gauntlet pixels."""
    arr = np.array(sub_rgb).astype(np.int16)
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    is_white_core = (r >= 195) & (g >= 210) & (b >= 215)
    is_cyan_glow = (b >= 115) & ((b - r) >= 16) & ((b - g) >= -26)
    is_deep_cyan = (b >= 80) & ((b - r) >= 24) & ((g - r) >= 8) & (g <= b + 16)
    is_sky_edge = (b >= 95) & ((b - r) >= 30) & (r <= 145)
    mask = is_white_core | is_cyan_glow | is_deep_cyan | is_sky_edge

    h, w = mask.shape
    vis = np.zeros((h, w), dtype=bool)
    clean = np.zeros((h, w), dtype=bool)
    for y in range(h):
        for x in range(w):
            if mask[y, x] and not vis[y, x]:
                q = deque([(x, y)])
                vis[y, x] = True
                pts = []
                while q:
                    cx, cy = q.popleft()
                    pts.append((cx, cy))
                    for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1),
                                   (cx - 1, cy - 1), (cx + 1, cy - 1), (cx - 1, cy + 1), (cx + 1, cy + 1)):
                        if 0 <= nx < w and 0 <= ny < h and mask[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((nx, ny))
                if len(pts) >= 5:
                    for cx, cy in pts:
                        clean[cy, cx] = True

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = np.array(sub_rgb)
    rgba[:, :, 3] = np.where(clean, 255, 0).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def main() -> None:
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)

    full = Image.open(SRC).convert("RGB")
    strip = Image.new("RGBA", (CELL_W * COLS, CELL_H * ROWS), (0, 0, 0, 0))

    # Measure rotation correction once per row (consistent across frames 0 & 1)
    for ri, (y0, y1) in enumerate(ROW_BOUNDS):
        for ci, (x0, x1) in enumerate(COL_BOUNDS):
            sub = full.crop((x0, y0, x1, y1))
            corr_deg, seam_x, seam_y = measure_tile_slope_and_seam(sub, ri)
            vfx = extract_kinetic_vfx(sub)

            # Uniform square-pixel scale centered on the grass-top seam midpoint
            # Pad canvas first so rotation never clips fist knuckles or sparks
            pad = 24
            big = Image.new("RGBA", (vfx.width + pad * 2, vfx.height + pad * 2), (0, 0, 0, 0))
            big.alpha_composite(vfx, (pad, pad))

            if abs(corr_deg) >= 0.6:
                # PIL rotate(+deg) is counter-clockwise in screen coords (math +angle = screen -angle)
                big = big.rotate(corr_deg, resample=Image.BICUBIC, center=(seam_x + pad, seam_y + pad))

            # Crop to exact square around rotated seam point so scaling is 100% uniform
            # Fist hovers ~18px above the grass-top seam in source coords
            cx_big = seam_x + pad
            cy_big = seam_y + pad - 20.0
            half_src = (CELL_W * 0.5) / SCALE  # 100px -> covers 200x200 source px uniformly!
            crop_box = (
                int(round(cx_big - half_src)),
                int(round(cy_big - half_src)),
                int(round(cx_big + half_src)),
                int(round(cy_big + half_src)),
            )
            sq = big.crop(crop_box)
            res = sq.resize((CELL_W, CELL_H), Image.LANCZOS)
            rp = res.load()
            for py in range(CELL_H):
                for px in range(CELL_W):
                    rr, gg, bb, aa = rp[px, py]
                    if aa >= 100:
                        rp[px, py] = (rr, gg, bb, 255)
                    elif aa >= 55 and bb > rr + 30:
                        rp[px, py] = (rr, gg, bb, 255)
                    else:
                        rp[px, py] = (0, 0, 0, 0)

            strip.alpha_composite(res, (ci * CELL_W, ri * CELL_H))
            print(f"R{ri} C{ci}: corr_deg={corr_deg:+.2f}°, seam=({seam_x:.1f},{seam_y:.1f}), bbox={res.getbbox()}")

    strip.save(OUT_PATH, format="PNG")
    print(f"Saved -> {OUT_PATH} ({strip.size})")

    # Build QA preview showing BOTH frames overlaid on paired field_0.png tiles + move_arrow_4dir.png!
    field = Image.open(TILE_PATH).convert("RGBA")
    arrows = Image.open(ARROW_PATH).convert("RGBA")
    afw, afh = arrows.width // 4, arrows.height
    # move_arrow_4dir order is 0=SE(+x), 1=SW(+y), 2=NW(-x), 3=NE(-y)
    arrow_idx_for_row = [1, 0, 2, 3]
    dir_names = ["SW (+y)", "SE (+x)", "NW (-x)", "NE (-y)"]
    dir_vecs = [(0, 1), (1, 0), (-1, 0), (0, -1)]
    qa = Image.new("RGBA", (COLS * 130 + 70, ROWS * 112 + 24), (36, 33, 46, 255))
    draw = ImageDraw.Draw(qa)

    for ri in range(ROWS):
        draw.text((8, 50 + ri * 112), dir_names[ri], fill=(160, 240, 255, 255))
        dx, dy = dir_vecs[ri]
        ai = arrow_idx_for_row[ri]
        a_fr = arrows.crop((ai * afw, 0, (ai + 1) * afw, afh))
        for ci in range(COLS):
            cx = 70 + ci * 130 + 65
            cy = 14 + ri * 112 + 56
            pairs = [((0, 0), (-dx * 0.5, -dy * 0.5)), ((1, 1), (dx * 0.5, dy * 0.5))]
            ordered = sorted(pairs, key=lambda p: p[1][0] + p[1][1])
            for _tag, (gx, gy) in ordered:
                px = int(round(cx + (gx - gy) * 36 - 36))
                py = int(round(cy + (gx + gy) * 18 - 58))
                qa.alpha_composite(field, (px, py))
            # Draw the game's exact isometric seam arrow underneath for visual angle check!
            qa.alpha_composite(a_fr, (cx - afw // 2, cy - afh // 2))
            fr = strip.crop((ci * CELL_W, ri * CELL_H, (ci + 1) * CELL_W, (ri + 1) * CELL_H))
            # Draw scaled at 0.72x centered on (cx, cy - 10) matching VfxLayer.gd!
            dsz = (int(round(CELL_W * 0.72)), int(round(CELL_H * 0.72)))
            fr_s = fr.resize(dsz, Image.NEAREST)
            qa.alpha_composite(fr_s, (cx - dsz[0] // 2, cy - 10 - dsz[1] // 2))

    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(PREVIEW_PATH, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
