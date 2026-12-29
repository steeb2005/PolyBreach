"""
Extracts all 12 proposed desert biome tiles from the generated dark-slate sheets
onto exact 72x96 (W=72, H=36, D=20, PAD=40, bot=94) transparent RGBA canvases in:
  proposed_desert_biome/

Also builds proposed_desert_biome/desert_biome_preview.png showing all tiles + a
mini isometric desert diorama.
"""
import os
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "proposed_desert_biome")
ARTIFACT_DIR = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523"

W, H, D, PAD = 72, 36, 20, 40
CANVAS_H = PAD + H + D  # 96
TARGET_BOT_Y = 94

SOURCES = [
    (os.path.join(ARTIFACT_DIR, "desert_tiles_2_3_1798546589995.jpg"), 2, ["desert_2", "desert_3"]),
    (os.path.join(ARTIFACT_DIR, "desert_forest_tiles_1798546592216.jpg"), 2, ["desert_forest_0", "desert_forest_1"]),
    (os.path.join(ARTIFACT_DIR, "desert_mountain_tiles_sheet_1798546595482.jpg"), 2, ["desert_mountain_0", "desert_mountain_1"]),
    (os.path.join(ARTIFACT_DIR, "desert_hazards_tiles_1798546598752.jpg"), 2, ["desert_quicksand_0", "desert_void_0"]),
    (os.path.join(ARTIFACT_DIR, "desert_beach_tiles_1798546652368.jpg"), 4, ["desert_beach_0", "desert_beach_1", "desert_beach_2", "desert_beach_3"]),
]


def remove_slate_bg_floodfill(im_rgb: Image.Image, thresh: float = 20.0) -> Image.Image:
    arr = np.array(im_rgb)
    h, w, _ = arr.shape
    # Sample actual corner background color for exact match on each JPG
    bg = np.median(np.array([arr[4, 4], arr[4, w - 5], arr[h - 5, 4], arr[h - 5, w - 5]]), axis=0)
    diff = np.linalg.norm(arr.astype(np.float32) - bg[None, None, :], axis=2)
    is_bg = diff <= thresh

    vis = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg[y, x] and not vis[y, x]:
                vis[y, x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg[y, x] and not vis[y, x]:
                vis[y, x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not vis[ny, nx] and is_bg[ny, nx]:
                vis[ny, nx] = True
                q.append((nx, ny))

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = arr
    rgba[:, :, 3] = np.where(vis, 0, 255).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def extract_tile(sub_rgb: Image.Image) -> Image.Image:
    rgba = remove_slate_bg_floodfill(sub_rgb, thresh=22.0)
    a = np.array(rgba)[:, :, 3] > 0
    # Measure exact sandstone block bounds in lower 35% of tile image
    ys_all, xs_all = np.where(a)
    top_y = int(ys_all.min())
    bot_y = int(ys_all.max())
    block_y0 = top_y + int((bot_y - top_y) * 0.58)
    _by, bx = np.where(a[block_y0 : bot_y + 1, :])
    bx0, bx1 = int(bx.min()), int(bx.max()) + 1

    # Also ensure tall trees/mesas aren't cropped on left/right: keep crop centered on block width
    # and handle any slight horizontal canopy overhang on a wider canvas first.
    crop = rgba.crop((bx0, top_y, bx1, bot_y + 1))
    scale = float(W) / float(bx1 - bx0)
    nh = max(1, int(round(crop.height * scale)))
    res = crop.resize((W, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(W):
            r, g, b, al = rp[x, y]
            rp[x, y] = (r, g, b, 255 if al >= 115 else 0)

    # Align bottom opaque pixel to TARGET_BOT_Y (94)
    bot_out = max(y for y in range(nh) for x in range(W) if rp[x, y][3] == 255)
    paste_y = TARGET_BOT_Y - bot_out
    if paste_y < 0:
        res = res.crop((0, -paste_y, W, nh))
        paste_y = 0

    out = Image.new("RGBA", (W, CANVAS_H), (0, 0, 0, 0))
    out.alpha_composite(res, (0, paste_y))
    return out


def shift_water_to_azure(tile: Image.Image) -> Image.Image:
    """Match desert_beach water pixels to water_0.png / beach_0..3.png azure blue."""
    import colorsys
    px = tile.load()
    w, h = tile.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            hh, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            deg = hh * 360.0
            if 160.0 <= deg <= 208.0 and s >= 0.08:
                nr, ng, nb = colorsys.hsv_to_rgb(205.5 / 360.0, min(1.0, s * 1.08), min(1.0, v * 1.03))
                px[x, y] = (int(round(nr * 255.0)), int(round(ng * 255.0)), int(round(nb * 255.0)), a)
    return tile


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    saved = {}

    for path, count, names in SOURCES:
        full = Image.open(path).convert("RGB")
        # Split strictly into count equal vertical strips (sheets have generous margin gaps)
        step = full.width // count
        for i, name in enumerate(names):
            sub = full.crop((i * step, 0, (i + 1) * step, full.height))
            tile = extract_tile(sub)
            if name.startswith("desert_beach_"):
                tile = shift_water_to_azure(tile)
            out_p = os.path.join(OUT_DIR, f"{name}.png")
            tile.save(out_p, format="PNG")
            saved[name] = tile
            print(f"Saved {name}.png bbox={tile.getbbox()}")

    # Also copy existing desert_0 and desert_1 reference tiles into preview only (leave originals untouched)
    d0 = Image.open(os.path.join(ROOT, "assets", "sprites", "tiles", "desert_0.png")).convert("RGBA")
    d1 = Image.open(os.path.join(ROOT, "assets", "sprites", "tiles", "desert_1.png")).convert("RGBA")

    # Build showcase sheet: top 2 rows = catalog of all 14 desert tiles; bottom = 4x4 mini diorama
    bg = (38, 35, 48, 255)
    catalog = [
        ("desert_0*", d0), ("desert_1*", d1), ("desert_2", saved["desert_2"]), ("desert_3", saved["desert_3"]),
        ("oasis", saved["desert_forest_0"]), ("scrub", saved["desert_forest_1"]),
        ("mesa", saved["desert_mountain_0"]), ("spire", saved["desert_mountain_1"]),
        ("quicksand", saved["desert_quicksand_0"]), ("sinkhole", saved["desert_void_0"]),
        ("beach_SE", saved["desert_beach_0"]), ("beach_SW", saved["desert_beach_1"]),
        ("beach_NW", saved["desert_beach_2"]), ("beach_NE", saved["desert_beach_3"]),
    ]

    cols = 7
    cw, ch = 84, 114
    qa = Image.new("RGBA", (cols * cw + 20, 2 * ch + 210), bg)
    draw = ImageDraw.Draw(qa)

    for idx, (lbl, im) in enumerate(catalog):
        r, c = idx // cols, idx % cols
        ox = 16 + c * cw
        oy = 8 + r * ch
        qa.alpha_composite(im, (ox, oy))
        draw.text((ox + 6, oy + 96), lbl, fill=(240, 225, 190, 255))

    # Mini 4x4 isometric desert diorama centered at bottom
    grid = [
        [saved["desert_mountain_0"], saved["desert_mountain_1"], saved["desert_3"], saved["desert_beach_0"]],
        [saved["desert_forest_0"],   saved["desert_2"],          d0,                  saved["desert_beach_0"]],
        [saved["desert_forest_1"],   saved["desert_quicksand_0"], d1,                 saved["desert_void_0"]],
        [saved["desert_3"],          saved["desert_beach_1"],    saved["desert_beach_1"], saved["desert_2"]],
    ]
    dox = qa.width // 2 - 36
    doy = 2 * ch + 18
    for s in range(7):
        for r in range(4):
            c = s - r
            if 0 <= c < 4:
                x = dox + (c - r) * 36
                y = doy + (c + r) * 18
                qa.alpha_composite(grid[r][c], (x, y))

    prev_p = os.path.join(OUT_DIR, "desert_biome_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(prev_p, format="PNG")
    print(f"Saved preview -> {prev_p}")


if __name__ == "__main__":
    main()
