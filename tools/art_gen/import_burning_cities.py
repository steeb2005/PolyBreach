"""
Extracts all 7 animated 4-frame burning city sheets into 576x192 (4 x 144x192)
transparent RGBA sheets aligned pixel-for-pixel with field_0.png (2x: W=144, bot=188):
  - city_l1_burning_sheet.png
  - city_l2_burning_sheet.png
  - city_l3_burning_sheet.png
  - city_l4_burning_sheet.png
  - city_l3_walled_burning_sheet.png
  - city_l4_walled_burning_sheet.png
  - city_l5_walled_burning_sheet.png

Saves QA preview into temp/art_previews/burning_cities_preview.png.
"""
import os
from collections import deque
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
PREVIEW_OUT = os.path.join(ROOT, "temp", "art_previews", "burning_cities_preview.png")

FRAME_W, FRAME_H = 144, 192
TARGET_BOT_Y = 188  # Matches field_0.png bottom opaque row (94 * 2)
BG_RGB = np.array([42.0, 40.0, 53.0])

SHEETS = [
    ("city_l1",        r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798469133864_293661a5.jpg"),
    ("city_l2",        r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798469147450_dfce4e3d.jpg"),
    ("city_l3",        r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798469150802_fec5f3d2.jpg"),
    ("city_l4",        r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798469155813_f3dd8796.jpg"),
    ("city_l3_walled", r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798469197379_8dd71026.jpg"),
    ("city_l4_walled", r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798469202329_5632b9e9.jpg"),
    ("city_l5_walled", r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798469206476_97b74d65.jpg"),
]


def remove_slate_bg_floodfill(im_rgb: Image.Image, thresh: float = 20.0) -> Image.Image:
    """Flood-fills uniform #2a2835 dark slate background from borders, preserving dark outlines & smoke."""
    arr = np.array(im_rgb)
    h, w, _ = arr.shape
    diff = np.linalg.norm(arr.astype(np.float32) - BG_RGB[None, None, :], axis=2)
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


def strip_dirt_cliff_and_outer_grass(frame: Image.Image) -> Image.Image:
    """
    Removes the isometric dirt cliff faces below the top diamond lip (y > lip_y(x))
    and flood-fills away the flat grass turf rim from the diamond border so the
    burning city/village sits seamlessly on top of ANY ground tile (no elevated block!).
    """
    arr = np.array(frame).copy()
    h, w, _ = arr.shape

    # 1. Clear everything below the top-surface isometric diamond front lip
    #    (0, 114) -> (72, 148) -> (143, 114)  [inset 2px above dark overhanging grass rim]
    for x in range(w):
        dist_mid = abs(x - 71.5)
        lip_y = int(round(148.0 - (dist_mid / 71.5) * 34.0))
        arr[lip_y + 1 :, x] = [0, 0, 0, 0]

    # 2. Flood-fill remove flat grass/edge pixels starting from the outer transparent perimeter
    #    Only removes green grass hues (g clearly dominant over r & b) and very dark grass-edge lip
    def is_grass_rim(r: int, g: int, b: int) -> bool:
        if r == 0 and g == 0 and b == 0:
            return False
        # Flat grass green (avoids warm thatch/wood/stone/fire/smoke/blue-roofs)
        if g >= 70 and (g - r) >= 16 and (g - b) >= 20:
            return True
        # Dark mossy underside lip right at the tile perimeter
        if g >= 40 and g >= r and (g - b) >= 12 and r < 95:
            return True
        return False

    vis = np.zeros((h, w), dtype=bool)
    q = deque()
    for y in range(74, 152):
        for x in range(w):
            if arr[y, x, 3] == 0:
                continue
            # Seed any opaque grass pixel touching transparency
            touches_trans = False
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                if nx < 0 or nx >= w or ny < 0 or ny >= h or arr[ny, nx, 3] == 0:
                    touches_trans = True
                    break
            if touches_trans and is_grass_rim(int(arr[y, x, 0]), int(arr[y, x, 1]), int(arr[y, x, 2])):
                vis[y, x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        arr[y, x] = [0, 0, 0, 0]
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 70 <= ny < 152 and not vis[ny, nx] and arr[ny, nx, 3] > 0:
                if is_grass_rim(int(arr[ny, nx, 0]), int(arr[ny, nx, 1]), int(arr[ny, nx, 2])):
                    vis[ny, nx] = True
                    q.append((nx, ny))

    return Image.fromarray(arr, "RGBA")


def main() -> None:
    saved = []
    for name, path in SHEETS:
        full = Image.open(path).convert("RGB")
        fw = full.width // 4
        fh = full.height

        # Measure shared soil-block X bounds & bottom Y across all 4 frames for zero jitter
        x0s, x1s, bot_ys = [], [], []
        cleaned_frames = []
        for fi in range(4):
            raw = full.crop((fi * fw, 0, (fi + 1) * fw, fh))
            rgba = remove_slate_bg_floodfill(raw, thresh=20.0)
            cleaned_frames.append(rgba)
            a = np.array(rgba)[:, :, 3] > 0
            # Block rows guaranteed below roof/smoke line
            ys, xs = np.where(a[int(fh * 0.60):, :])
            x0s.append(int(xs.min()))
            x1s.append(int(xs.max()) + 1)
            bot_ys.append(int(ys.max()) + int(fh * 0.60))

        bx0 = min(x0s)
        bx1 = max(x1s)
        b_bot = int(round(np.median(bot_ys)))
        scale = float(FRAME_W) / float(bx1 - bx0)

        strip = Image.new("RGBA", (FRAME_W * 4, FRAME_H), (0, 0, 0, 0))
        for fi, rgba in enumerate(cleaned_frames):
            crop = rgba.crop((bx0, 0, bx1, b_bot + 1))
            nh = max(1, int(round(crop.height * scale)))
            res = crop.resize((FRAME_W, nh), Image.LANCZOS)
            rp = res.load()
            for y in range(nh):
                for x in range(FRAME_W):
                    r, g, b, a = rp[x, y]
                    if a >= 100:
                        rp[x, y] = (r, g, b, 255)
                    elif a >= 45 and r > 170 and g > 60 and b < 120:
                        rp[x, y] = (r, g, b, 255)
                    else:
                        rp[x, y] = (0, 0, 0, 0)

            paste_y = TARGET_BOT_Y - (nh - 1)
            if paste_y < 0:
                res = res.crop((0, -paste_y, FRAME_W, nh))
                paste_y = 0
            out = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
            out.alpha_composite(res, (0, paste_y))
            # Strip dirt cliff & outer grass rim so the burning building overlays seamlessly!
            out = strip_dirt_cliff_and_outer_grass(out)
            strip.alpha_composite(out, (fi * FRAME_W, 0))

        out_p = os.path.join(OUT_STRUCT, f"{name}_burning_sheet.png")
        tmp_p = out_p + ".tmp"
        strip.save(tmp_p, format="PNG")
        os.replace(tmp_p, out_p)
        saved.append((name, strip))
        print(f"Saved {name}_burning_sheet.png (block={bx1-bx0}px, bot={b_bot}, scale={scale:.3f})")

    # Build QA preview showing all 7 burning cities (frame 1) OVERLAID on field_0.png neighborhoods
    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)
    field = Image.open(TILE_FIELD).convert("RGBA").resize((FRAME_W, FRAME_H), Image.NEAREST)
    bg = (43, 42, 56, 255)
    qa = Image.new("RGBA", (4 * 230 + 20, 2 * 200 + 20), bg)
    for idx, (_name, strip) in enumerate(saved):
        r, c = idx // 4, idx % 4
        bframe = strip.crop((FRAME_W, 0, FRAME_W * 2, FRAME_H)) # peak flame frame 1
        ox = 20 + c * 230
        oy = 12 + r * 200
        for dr, dc in ((0, 0), (0, 1), (1, 0), (1, 1)):
            tx = ox + (dc - dr) * 36 + 50
            ty = oy + (dc + dr) * 18 + 10
            qa.alpha_composite(field.resize((72, 96), Image.NEAREST), (tx, ty))
            if dr == 0 and dc == 1:
                qa.alpha_composite(bframe.resize((72, 96), Image.NEAREST), (tx, ty))
    qa.save(PREVIEW_OUT, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_OUT}")


if __name__ == "__main__":
    main()
