"""
Updates:
  1. assets/sprites/structures/lumber_hut.png (from uploaded transparent PNG, scaled smaller to fit cleanly on tile)
  2. assets/sprites/structures/abandoned_foundry.png (replaced with uploaded Sunken Barracks art; black BG floodfill removed)
Saves QA preview to temp/art_previews/lumber_barracks_preview.png.
"""
import os
from collections import deque
from PIL import Image
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
LUMBER_SRC = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798463745320_037a738c.png"
BARRACKS_SRC = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798464022569_dfdfcfec.jpg"

OUT_LUMBER = os.path.join(ROOT, "assets", "sprites", "structures", "lumber_hut.png")
OUT_FOUNDRY = os.path.join(ROOT, "assets", "sprites", "structures", "abandoned_foundry.png")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
PREVIEW_OUT = os.path.join(ROOT, "temp", "art_previews", "lumber_barracks_preview.png")

CANVAS_W, CANVAS_H = 144, 192


def remove_black_bg_floodfill(im_rgb: Image.Image) -> Image.Image:
    rgba = im_rgb.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(r, g, b):
        return max(r, g, b) <= 18

    vis = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not vis[y][x] and is_bg(*px[x, y][:3]):
                vis[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not vis[y][x] and is_bg(*px[x, y][:3]):
                vis[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not vis[ny][nx] and is_bg(*px[nx, ny][:3]):
                vis[ny][nx] = True
                q.append((nx, ny))

    # Gentle dark JPEG halo defringe only along outer border touching transparency
    to_clr = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 255 and max(r, g, b) <= 28:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    # Keep outline pixels if they have a brighter inner pixel adjacent? Actually clear pure black JPEG dust
                    if max(r, g, b) <= 22:
                        to_clr.append((x, y))
    for x, y in to_clr:
        px[x, y] = (0, 0, 0, 0)
    return rgba


def get_solid_bbox(rgba: Image.Image, min_alpha: int = 128, min_pixels: int = 8) -> tuple[int, int, int, int]:
    """Ignore faint edge haze and tiny isolated specks when finding sprite bounds."""
    arr = np.array(rgba)
    mask = arr[:, :, 3] >= min_alpha
    row_counts = mask.sum(axis=1)
    col_counts = mask.sum(axis=0)
    ys = np.where(row_counts >= min_pixels)[0]
    xs = np.where(col_counts >= min_pixels)[0]
    if len(xs) == 0 or len(ys) == 0:
        return rgba.getbbox()
    return (int(xs[0]), int(ys[0]), int(xs[-1]) + 1, int(ys[-1]) + 1)


def fit_to_canvas(rgba: Image.Image, max_w: int, max_h: int, base_y: int, alpha_thresh: int = 115) -> tuple[Image.Image, tuple[int, int, int, int]]:
    bb = get_solid_bbox(rgba, min_alpha=128, min_pixels=8)
    crop = rgba.crop(bb) if bb else rgba
    scale = min(float(max_w) / float(crop.width), float(max_h) / float(crop.height))
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    res = crop.resize((nw, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= alpha_thresh else 0)
    out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    ox = (CANVAS_W - nw) // 2
    oy = max(2, base_y - nh)
    out.alpha_composite(res, (ox, oy))
    return out, (ox, oy, nw, nh)


def main() -> None:
    # 1. Lumber Hut — smaller than the old 97x84 and sawmill so it sits neatly on the tile
    lumber_src = Image.open(LUMBER_SRC).convert("RGBA")
    lumber_out, l_info = fit_to_canvas(lumber_src, max_w=78, max_h=72, base_y=139, alpha_thresh=110)
    tmp_l = OUT_LUMBER + ".tmp"
    lumber_out.save(tmp_l, format="PNG")
    os.replace(tmp_l, OUT_LUMBER)
    print(f"Saved lumber_hut.png (size={l_info[2]}x{l_info[3]} at ox={l_info[0]}, oy={l_info[1]})")

    # 2. Sunken Barracks replacing abandoned_foundry.png — matching ruin scale (~104w)
    barracks_rgba = remove_black_bg_floodfill(Image.open(BARRACKS_SRC).convert("RGB"))
    barracks_out, b_info = fit_to_canvas(barracks_rgba, max_w=104, max_h=102, base_y=141, alpha_thresh=115)
    tmp_b = OUT_FOUNDRY + ".tmp"
    barracks_out.save(tmp_b, format="PNG")
    os.replace(tmp_b, OUT_FOUNDRY)
    print(f"Saved abandoned_foundry.png [Sunken Barracks] (size={b_info[2]}x{b_info[3]} at ox={b_info[0]}, oy={b_info[1]})")

    # 3. QA preview sheet seated on field_0.png
    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)
    bg = (43, 42, 56, 255)
    field = Image.open(TILE_FIELD).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    old_armory = Image.open(os.path.join(ROOT, "assets", "sprites", "structures", "ancient_armory_judgment_crest.png")).convert("RGBA")
    sawmill = Image.open(os.path.join(ROOT, "assets", "sprites", "structures", "sawmill.png")).convert("RGBA")

    items = [
        ("lumber_hut", lumber_out),
        ("sawmill", sawmill),
        ("sunken_barracks", barracks_out),
        ("ancient_armory", old_armory),
    ]
    qa = Image.new("RGBA", (len(items) * 160 + 16, 170), bg)
    for i, (_name, st) in enumerate(items):
        comp = field.copy()
        comp.alpha_composite(st)
        crop = comp.crop((4, 38, 140, 178))
        qa.alpha_composite(crop, (16 + i * 160, 14))
    qa.save(PREVIEW_OUT, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_OUT}")


if __name__ == "__main__":
    main()
