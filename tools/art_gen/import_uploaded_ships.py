"""
Extracts all 4 watercraft classes x 4 facing directions from the uploaded black-background
sprite sheet into game-ready 256x64 strips (4 frames of 64x64 in game order SW, SE, NW, NE):
  - assets/sprites/units/ships/raft_4dir.png
  - assets/sprites/units/ships/scout_ship_4dir.png
  - assets/sprites/units/ships/rammer_ship_4dir.png
  - assets/sprites/units/ships/bomber_ship_4dir.png

Uploaded column order: [SE, SW, NE, NW]
Game facing_dir order: 0=SW, 1=SE, 2=NW, 3=NE  => reorder [1, 0, 3, 2].
Saves QA preview to temp/art_previews/ships_preview.png.
"""
import os
from collections import deque
from PIL import Image
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798466725311_ca56475d.jpg"
OUT_DIR = os.path.join(ROOT, "assets", "sprites", "units", "ships")
WATER_TILE = os.path.join(ROOT, "assets", "sprites", "tiles", "water_0.png")
PREVIEW_OUT = os.path.join(ROOT, "temp", "art_previews", "ships_preview.png")

ROWS = [
    ("raft",        84, 240),
    ("scout_ship", 240, 412),
    ("rammer_ship", 412, 568),
    ("bomber_ship", 568, 750),
]

# Uploaded sheet column bounds: SE, SW, NE, NW (tightened past left-margin labels)
COLS = [
    (216, 420),   # SE -> game idx 1
    (480, 700),   # SW -> game idx 0
    (755, 975),   # NE -> game idx 3
    (1035, 1260), # NW -> game idx 2
]
GAME_ORDER_FROM_SHEET = [1, 0, 3, 2] # [SW, SE, NW, NE]

FRAME_W, FRAME_H = 64, 64
MAX_W, MAX_H = 60, 58
FOOT_Y = 59


def remove_black_bg_floodfill(im_rgb: Image.Image) -> Image.Image:
    rgba = im_rgb.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(r, g, b):
        return max(r, g, b) <= 20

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

    # Gentle outer dust defringe
    to_clr = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 255 and max(r, g, b) <= 26:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clr.append((x, y))
    for x, y in to_clr:
        px[x, y] = (0, 0, 0, 0)
    return rgba


def get_solid_bbox(rgba: Image.Image) -> tuple[int, int, int, int]:
    arr = np.array(rgba)
    mask = arr[:, :, 3] > 0
    ys = np.where(mask.sum(axis=1) >= 2)[0]
    xs = np.where(mask.sum(axis=0) >= 2)[0]
    if len(xs) == 0 or len(ys) == 0:
        return rgba.getbbox()
    return (int(xs[0]), int(ys[0]), int(xs[-1]) + 1, int(ys[-1]) + 1)


def drop_tiny_specks(rgba: Image.Image, min_area: int = 40) -> Image.Image:
    """Remove small disconnected artifacts (e.g. stray label fragments)."""
    arr = np.array(rgba).copy()
    h, w, _ = arr.shape
    vis = np.zeros((h, w), dtype=bool)
    for y in range(h):
        for x in range(w):
            if arr[y, x, 3] == 0 or vis[y, x]:
                continue
            comp = []
            q = deque([(x, y)])
            vis[y, x] = True
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and not vis[ny, nx] and arr[ny, nx, 3] > 0:
                        vis[ny, nx] = True
                        q.append((nx, ny))
            if len(comp) < min_area:
                for cx, cy in comp:
                    arr[cy, cx] = [0, 0, 0, 0]
    return Image.fromarray(arr, "RGBA")


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    sheet = Image.open(SRC).convert("RGB")
    strips = []

    for ship_name, y0, y1 in ROWS:
        raw_frames = []
        bboxes = []
        for x0, x1 in COLS:
            cell = sheet.crop((x0, y0, x1, y1))
            clean = drop_tiny_specks(remove_black_bg_floodfill(cell), min_area=40)
            bb = get_solid_bbox(clean)
            raw_frames.append(clean.crop(bb))
            bboxes.append(bb)

        max_cw = max(f.width for f in raw_frames)
        max_ch = max(f.height for f in raw_frames)
        scale = min(float(MAX_W) / float(max_cw), float(MAX_H) / float(max_ch))

        strip = Image.new("RGBA", (FRAME_W * 4, FRAME_H), (0, 0, 0, 0))
        for game_idx, sheet_idx in enumerate(GAME_ORDER_FROM_SHEET):
            cropped = raw_frames[sheet_idx]
            nw = max(1, int(round(cropped.width * scale)))
            nh = max(1, int(round(cropped.height * scale)))
            res = cropped.resize((nw, nh), Image.LANCZOS)
            rp = res.load()
            for y in range(nh):
                for x in range(nw):
                    r, g, b, a = rp[x, y]
                    rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
            frame = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
            ox = (FRAME_W - nw) // 2
            oy = max(1, FOOT_Y - nh)
            frame.alpha_composite(res, (ox, oy))
            strip.alpha_composite(frame, (game_idx * FRAME_W, 0))

        out_p = os.path.join(OUT_DIR, f"{ship_name}_4dir.png")
        tmp_p = out_p + ".tmp"
        strip.save(tmp_p, format="PNG")
        os.replace(tmp_p, out_p)
        strips.append((ship_name, strip))
        print(f"Saved {ship_name}_4dir.png (scale={scale:.3f}, src max={max_cw}x{max_ch})")

    # QA Preview: all 4 ships x 4 game directions (SW, SE, NW, NE) on water_0.png
    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)
    bg = (28, 30, 44, 255)
    water = Image.open(WATER_TILE).convert("RGBA")
    scale_draw = 0.78
    dw = int(round(64 * scale_draw))
    dh = int(round(64 * scale_draw))
    qa = Image.new("RGBA", (4 * 88 + 16, 4 * 96 + 16), bg)
    for r_idx, (_name, strip) in enumerate(strips):
        for c_idx in range(4):
            tile = water.copy()
            fr = strip.crop((c_idx * 64, 0, (c_idx + 1) * 64, 64)).resize((dw, dh), Image.NEAREST)
            cell = Image.new("RGBA", (80, 96), (0, 0, 0, 0))
            cell.alpha_composite(tile, ((80 - tile.width) // 2, 16))
            # Seat ship on water diamond center (y=16 + 40 + 18 ~ 54 foot)
            cell.alpha_composite(fr, ((80 - dw) // 2, 74 - dh))
            qa.alpha_composite(cell, (12 + c_idx * 88, 8 + r_idx * 96))
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(PREVIEW_OUT, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_OUT}")


if __name__ == "__main__":
    main()
