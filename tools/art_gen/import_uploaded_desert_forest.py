"""Import uploaded desert_forest_0 (oasis) and desert_forest_1 (middle acacia scrub).

Saves 72x96 RGBA tiles aligned to bot=94 (W=72, H=36, D=20, PAD=40) into:
  assets/sprites/tiles/desert_forest_0.png
  assets/sprites/tiles/desert_forest_1.png
  proposed_desert_biome/desert_forest_0.png
  proposed_desert_biome/desert_forest_1.png
And builds temp/art_previews/desert_forest_new_preview.png.
"""
import os
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TILES_DIR = os.path.join(ROOT, "assets", "sprites", "tiles")
PROP_DIR = os.path.join(ROOT, "proposed_desert_biome")
PREV_DIR = os.path.join(ROOT, "temp", "art_previews")
UP_DIR = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded"

SCRUB_SHEET = os.path.join(UP_DIR, "media_1798554178776_5a3945d9.jpg")
OASIS_IMG = os.path.join(UP_DIR, "media_1798554222648_02ba7a83.jpg")

W, H, D, PAD = 72, 36, 20, 40
CANVAS_H = PAD + H + D  # 96
TARGET_BOT_Y = 94


def remove_white_bg(im_rgb: Image.Image, thresh: int = 230, strip_enclosed: bool = True) -> Image.Image:
    arr = np.array(im_rgb)
    h, w, _ = arr.shape
    is_w = (arr[:, :, 0] >= thresh) & (arr[:, :, 1] >= thresh) & (arr[:, :, 2] >= thresh) & (
        (arr.max(axis=2) - arr.min(axis=2)) <= 24
    )
    vis = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_w[y, x] and not vis[y, x]:
                vis[y, x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_w[y, x] and not vis[y, x]:
                vis[y, x] = True
                q.append((x, y))
    while q:
        x, y = q.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not vis[ny, nx] and is_w[ny, nx]:
                vis[ny, nx] = True
                q.append((nx, ny))

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = arr
    if strip_enclosed:
        rgba[:, :, 3] = np.where(is_w, 0, 255).astype(np.uint8)
    else:
        rgba[:, :, 3] = np.where(vis, 0, 255).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def keep_largest_component(rgba: Image.Image) -> Image.Image:
    arr = np.array(rgba)
    h, w, _ = arr.shape
    solid = arr[:, :, 3] > 0
    vis = np.zeros((h, w), dtype=bool)
    best_mask = None
    best_area = 0
    for y in range(h):
        for x in range(w):
            if solid[y, x] and not vis[y, x]:
                q = deque([(x, y)])
                vis[y, x] = True
                pts = []
                while q:
                    cx, cy = q.popleft()
                    pts.append((cx, cy))
                    for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                        if 0 <= nx < w and 0 <= ny < h and solid[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((nx, ny))
                if len(pts) > best_area:
                    best_area = len(pts)
                    best_mask = pts
    out = np.zeros_like(arr)
    if best_mask:
        for cx, cy in best_mask:
            out[cy, cx] = arr[cy, cx]
    return Image.fromarray(out, "RGBA")


def fit_tile_72x96(rgba: Image.Image) -> Image.Image:
    clean = keep_largest_component(rgba)
    a = np.array(clean)[:, :, 3] > 0
    ys, xs = np.where(a)
    top_y, bot_y = int(ys.min()), int(ys.max())
    # Measure exact sandstone base block width in lower ~34% so overhanging canopy never squishes block!
    block_y0 = top_y + int((bot_y - top_y) * 0.64)
    _by, bx = np.where(a[block_y0 : bot_y + 1, :])
    bx0, bx1 = int(bx.min()), int(bx.max()) + 1
    bw = bx1 - bx0

    crop = clean.crop((bx0, top_y, bx1, bot_y + 1))
    scale = float(W) / float(bw)
    nh = max(1, int(round(crop.height * scale)))
    res = crop.resize((W, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(W):
            r, g, b, al = rp[x, y]
            rp[x, y] = (r, g, b, 255 if al >= 115 else 0)

    bot_out = max(y for y in range(nh) for x in range(W) if rp[x, y][3] == 255)
    paste_y = TARGET_BOT_Y - bot_out
    if paste_y < 0:
        res = res.crop((0, -paste_y, W, nh))
        paste_y = 0

    out = Image.new("RGBA", (W, CANVAS_H), (0, 0, 0, 0))
    out.alpha_composite(res, (0, paste_y))
    return out


def main() -> None:
    os.makedirs(PREV_DIR, exist_ok=True)
    os.makedirs(PROP_DIR, exist_ok=True)

    # 1. desert_forest_0: uploaded oasis tile (desert_forest_2 label at bottom)
    oasis_rgb = Image.open(OASIS_IMG).convert("RGB")
    oasis_top = oasis_rgb.crop((0, 0, oasis_rgb.width, int(oasis_rgb.height * 0.87)))
    oasis_raw = remove_white_bg(oasis_top, thresh=228, strip_enclosed=False)
    # Strip enclosed neutral-white background gaps behind palm trunks WITHOUT touching cyan pond sheen!
    oarr = np.array(oasis_raw)
    oh, ow, _ = oarr.shape
    chroma = oarr[:, :, :3].max(axis=2).astype(np.int16) - oarr[:, :, :3].min(axis=2).astype(np.int16)
    luma = oarr[:, :, :3].mean(axis=2)
    # Only above lower sandstone block (y < 70% of image height)
    bg_hole = (oarr[:, :, 3] > 0) & (luma >= 210) & (chroma <= 22)
    bg_hole[int(oh * 0.65):, :] = False
    oarr[bg_hole, 3] = 0
    oasis_tile = fit_tile_72x96(Image.fromarray(oarr, "RGBA"))

    # 2. desert_forest_1: MIDDLE tile (desert_scrub_1) from 3-tile sheet
    scrub_rgb = Image.open(SCRUB_SHEET).convert("RGB")
    sw, sh = scrub_rgb.size
    mid_crop = scrub_rgb.crop((int(sw * 0.31), 0, int(sw * 0.68), int(sh * 0.82)))
    scrub_raw = remove_white_bg(mid_crop, thresh=205, strip_enclosed=True)

    # Aggressively strip enclosed neutral white/grey gaps in the upper canopy & branches
    sarr = np.array(scrub_raw)
    sh2, sw2, _ = sarr.shape
    schroma = sarr[:, :, :3].max(axis=2).astype(np.int16) - sarr[:, :, :3].min(axis=2).astype(np.int16)
    sluma = sarr[:, :, :3].mean(axis=2)
    sbg_hole = (sarr[:, :, 3] > 0) & (((sluma >= 180) & (schroma <= 28)) | ((sluma >= 140) & (schroma <= 18)))
    sbg_hole[int(sh2 * 0.60):, :] = False
    sarr[sbg_hole, 3] = 0

    # Iteratively peel pale JPEG white-halo fringe pixels touching transparency (full resolution!)
    # Stops right at the dark crisp ink outline / rich foliage & sandstone colors.
    for _pass in range(4):
        alpha = sarr[:, :, 3] > 0
        trans = ~alpha
        touches_trans = np.zeros_like(alpha)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            touches_trans |= (alpha & np.roll(np.roll(trans, dy, axis=0), dx, axis=1))
        touches_trans[0, :] |= alpha[0, :]
        touches_trans[-1, :] |= alpha[-1, :]
        touches_trans[:, 0] |= alpha[:, 0]
        touches_trans[:, -1] |= alpha[:, -1]

        luma = 0.299 * sarr[:, :, 0] + 0.587 * sarr[:, :, 1] + 0.114 * sarr[:, :, 2]
        chroma = sarr[:, :, :3].max(axis=2).astype(np.int16) - sarr[:, :, :3].min(axis=2).astype(np.int16)
        # Pale white/grey/cream halo (keep dark outlines & rich foliage/sandstone)
        fringe = touches_trans & ((luma >= 165) | ((luma >= 125) & (chroma <= 26)))
        # Protect warm saturated golden sand top faces (high chroma) on the lower block edge
        fringe &= ~((np.arange(sh2)[:, None] >= int(sh2 * 0.52)) & (chroma >= 55) & (luma < 215))
        if not np.any(fringe):
            break
        sarr[fringe, 3] = 0

    scrub_tile = fit_tile_72x96(Image.fromarray(sarr, "RGBA"))

    # Final 72x96 pass on desert_forest_1: darken any residual bright edge-blend pixels
    # touching transparency & clear tiny white flecks inside the canopy/branch gaps.
    fa = np.array(scrub_tile).copy()
    fh, fw, _ = fa.shape
    f_solid = fa[:, :, 3] > 0
    f_trans = ~f_solid
    f_edge = np.zeros_like(f_solid)
    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
        f_edge |= (f_solid & np.roll(np.roll(f_trans, dy, axis=0), dx, axis=1))
    f_edge[0, :] |= f_solid[0, :]
    f_edge[-1, :] |= f_solid[-1, :]
    f_edge[:, 0] |= f_solid[:, 0]
    f_edge[:, -1] |= f_solid[:, -1]
    for y in range(fh):
        for x in range(fw):
            if not f_solid[y, x]:
                continue
            r, g, b, _a = int(fa[y, x, 0]), int(fa[y, x, 1]), int(fa[y, x, 2]), int(fa[y, x, 3])
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            chr_v = max(r, g, b) - min(r, g, b)
            # Clear pale neutral white/grey gaps inside canopy branches
            if y < 50 and lum >= 150 and chr_v <= 24:
                fa[y, x] = [0, 0, 0, 0]
                continue
            # Remove pale outer fringe halo pixels left by resize interpolation
            if f_edge[y, x]:
                if lum >= 168 and chr_v <= 50:
                    fa[y, x] = [0, 0, 0, 0]
                elif y < 58 and lum >= 145 and chr_v <= 48:
                    # Trim light olive-white halo around acacia foliage
                    fa[y, x] = [int(r * 0.62), int(g * 0.64), int(b * 0.52), 255]
                elif y >= 58 and lum >= 130 and chr_v <= 36:
                    # Darken pale greyish-white sandstone rim edges to match warm brown ink
                    fa[y, x] = [int(r * 0.50), int(g * 0.36), int(b * 0.28), 255]
    scrub_tile = Image.fromarray(fa, "RGBA")

    for name, tile in (("desert_forest_0.png", oasis_tile), ("desert_forest_1.png", scrub_tile)):
        tile.save(os.path.join(TILES_DIR, name), format="PNG")
        tile.save(os.path.join(PROP_DIR, name), format="PNG")
        print(f"Saved {name}: bbox={tile.getbbox()}")

    # QA composite: standalone + 3x3 isometric desert blend test
    d3 = Image.open(os.path.join(TILES_DIR, "desert_3.png")).convert("RGBA")
    d0 = Image.open(os.path.join(TILES_DIR, "desert_0.png")).convert("RGBA")
    dm = Image.open(os.path.join(TILES_DIR, "desert_mountain_0.png")).convert("RGBA")

    qa = Image.new("RGBA", (320, 230), (36, 32, 46, 255))
    draw = ImageDraw.Draw(qa)
    qa.alpha_composite(d3, (18, 12))
    qa.alpha_composite(oasis_tile, (116, 12))
    qa.alpha_composite(scrub_tile, (214, 12))
    draw.text((22, 110), "desert_3", fill=(240, 225, 190, 255))
    draw.text((104, 110), "desert_forest_0", fill=(240, 225, 190, 255))
    draw.text((202, 110), "desert_forest_1", fill=(240, 225, 190, 255))

    grid = [
        [dm, oasis_tile, d3],
        [scrub_tile, d3, scrub_tile],
        [d0, oasis_tile, d3],
    ]
    ox, oy = 124, 118
    for s in range(5):
        for r in range(3):
            c = s - r
            if 0 <= c < 3:
                qa.alpha_composite(grid[r][c], (ox + (c - r) * 36, oy + (c + r) * 18))

    out_prev = os.path.join(PREV_DIR, "desert_forest_new_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(out_prev, format="PNG")
    print(f"Saved QA preview -> {out_prev}")


if __name__ == "__main__":
    main()
