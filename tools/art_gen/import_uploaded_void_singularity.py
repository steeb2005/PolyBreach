"""Extracts the NEW user-uploaded 6-frame flat 2:1-isometric Void Singularity VFX sheet
onto a crisp 840x116 (6 x 140x116) transparent RGBA sprite sheet:
  assets/sprites/vfx/void_singularity_sheet.png

Each frame is centered on the exact target-tile diamond center inside the + cross
so anchoring at `p1` (Grid diamond center) in VfxLayer.gd aligns Frame 1..6 flat
on the ground across all 5 tiles of the cross!

Also builds a zoomed QA preview overlaid on a real 5-tile isometric + cross:
  temp/art_previews/void_singularity_preview.png
"""
import os
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\.user_uploaded\media_1798597569963_0b8d4f37.jpg"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "void_singularity_sheet.png")
TILE_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
PREVIEW_PATH = os.path.join(ROOT, "temp", "art_previews", "void_singularity_preview.png")

CELL_W, CELL_H = 140, 116
# Exact centers of all 6 grass + crosses on 1344x756 sheet (224px spacing, y=381 grass top center)
CENTERS = [(112, 381), (335, 381), (559, 381), (784, 381), (1007, 381), (1231, 381)]
SRC_HALF_W, SRC_HALF_H = 108, 90
# PolyBreach 5-tile + cross is 144px wide (vs source 211px) -> uniform exact scale 0.65
SCALE = 0.65


def extract_void_frame(sub_rgb: Image.Image, frame_idx: int) -> Image.Image:
    """Isolates flat magenta/violet/pink energy, Frame 5 white-pink core, and Frame 1-3 dark hole."""
    arr = np.array(sub_rgb).astype(np.int16)
    h, w, _ = arr.shape
    r, g, b = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2]

    # Void violet / magenta / neon pink energy (disjoint from grass green & dirt brown)
    is_void = (b >= 68) & ((b - g) >= 20) & ((r - g) >= 4)
    # Bright white-pink starburst core (Frame 5)
    is_pink_white = (r >= 175) & (b >= 165) & ((r - g) >= 12) & ((b - g) >= 12)
    mask = is_void | is_pink_white

    # Preserve the flat dark black-violet hole inside the ring/spiral on Frames 0..2
    if frame_idx in (0, 1, 2):
        yy, xx = np.mgrid[0:h, 0:w]
        cx, cy = w * 0.5, h * 0.5
        rx, ry = [11.0, 22.0, 26.0][frame_idx], [7.0, 13.0, 15.0][frame_idx]
        norm_d = np.sqrt(((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2)
        is_dark_hole = (norm_d <= 1.0) & (g <= 52) & (r <= 82) & (b <= 112) & (b >= g)
        mask |= is_dark_hole

    # Also keep crisp bright white center of Frame 4 (index 4 = Frame 5)
    if frame_idx == 4:
        yy, xx = np.mgrid[0:h, 0:w]
        dist = np.sqrt((xx - w * 0.5) ** 2 + (yy - h * 0.5) ** 2)
        mask |= (dist <= 16.0) & (r >= 225) & (g >= 205) & (b >= 225)

    # Extra guard: strip any dull dirt-brown pixels in lower half
    dirt_guard = (r > b + 12) & (g < r) & (b < 95)
    mask &= ~dirt_guard

    # Drop tiny 1-2px JPEG specks (keep tiny sky sparks on Frame 5 / index 5)
    vis = np.zeros((h, w), dtype=bool)
    clean = np.zeros((h, w), dtype=bool)
    min_area = 2 if frame_idx == 5 else 4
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
                if len(pts) >= min_area:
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
    nh = int(round(SRC_HALF_H * 2 * SCALE))
    ox = (CELL_W - nw) // 2
    oy = (CELL_H - nh) // 2

    for i, (cx, cy) in enumerate(CENTERS):
        sub = full.crop((cx - SRC_HALF_W, cy - SRC_HALF_H, cx + SRC_HALF_W, cy + SRC_HALF_H))
        vfx = extract_void_frame(sub, i)
        res = vfx.resize((nw, nh), Image.LANCZOS)
        rp = res.load()
        for py in range(nh):
            for px in range(nw):
                rr, gg, bb, aa = rp[px, py]
                if aa >= 100:
                    rp[px, py] = (rr, gg, bb, 255)
                elif aa >= 50 and bb > gg + 22:
                    rp[px, py] = (rr, gg, bb, 255)
                else:
                    rp[px, py] = (0, 0, 0, 0)

        cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        cell.alpha_composite(res, (ox, oy))
        strip.alpha_composite(cell, (i * CELL_W, 0))
        print(f"Frame {i}: bbox={cell.getbbox()}")

    strip.save(OUT_PATH, format="PNG")
    print(f"Saved -> {OUT_PATH} ({strip.size})")

    # Build QA preview overlaid on a real 5-tile isometric + cross of field_0.png!
    field = Image.open(TILE_PATH).convert("RGBA")
    cross_offsets = sorted([(0, -1), (-1, 0), (0, 0), (1, 0), (0, 1)], key=lambda p: p[0] + p[1])
    qa = Image.new("RGBA", (3 * 168 + 20, 2 * 144 + 20), (36, 33, 46, 255))
    draw = ImageDraw.Draw(qa)

    for i in range(6):
        col, row = i % 3, i // 3
        cx = 10 + col * 168 + 84
        cy = 10 + row * 144 + 70
        for gx, gy in cross_offsets:
            px = cx + (gx - gy) * 36 - 36
            py = cy + (gx + gy) * 18 - 58
            qa.alpha_composite(field, (px, py))
        fr = strip.crop((i * CELL_W, 0, (i + 1) * CELL_W, CELL_H))
        qa.alpha_composite(fr, (cx - CELL_W // 2, cy - CELL_H // 2))
        draw.text((cx - 22, cy + 54), f"Frame {i+1}", fill=(224, 168, 255, 255))

    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(PREVIEW_PATH, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
