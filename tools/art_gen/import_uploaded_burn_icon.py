"""
Imports the uploaded pixel-art flame icon into assets/sprites/vfx/burn_icon.png
(24x24 RGBA with transparent background, keeping the cream-yellow flame core intact)
and saves a preview to temp/art_previews/burn_icon_qa.png.
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_PATH = r"C:\Users\user\.gemini\antigravity\brain\3fba6ce5-6cbc-4f0c-9810-ef6bbf337e84\.user_uploaded\media_1798453986273_d2eb7fc6.png"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "burn_icon.png")
QA_PATH = os.path.join(ROOT, "temp", "art_previews", "burn_icon_qa.png")


def is_bg_white(r: int, g: int, b: int) -> bool:
    return r >= 235 and g >= 235 and b >= 235


def main():
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(QA_PATH), exist_ok=True)

    im = Image.open(SRC_PATH).convert("RGBA")
    w, h = im.size
    px = im.load()

    # Exterior-only BFS flood fill so the pale cream core inside the flame is untouched!
    bg = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            r, g, b, a = px[x, y]
            if a == 0 or is_bg_white(r, g, b):
                bg[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b, a = px[x, y]
            if not bg[y][x] and (a == 0 or is_bg_white(r, g, b)):
                bg[y][x] = True
                q.append((x, y))
    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx]:
                r, g, b, a = px[nx, ny]
                if a == 0 or is_bg_white(r, g, b):
                    bg[ny][nx] = True
                    q.append((nx, ny))

    bbox = im.getbbox()
    if not bbox:
        raise RuntimeError("Empty burn icon after background removal")
    crop = im.crop(bbox)

    # Fit cleanly inside 24x24 preserving aspect ratio & crisp pixel outlines
    scale = 22.0 / float(max(crop.width, crop.height))
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    res = crop.resize((nw, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 120 else 0)

    out = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    out.alpha_composite(res, ((24 - nw) // 2, 24 - nh - 1))
    out.save(OUT_PATH)

    qa = Image.new("RGBA", (96, 96), (34, 28, 42, 255))
    qa.alpha_composite(out.resize((96, 96), Image.NEAREST))
    qa.save(QA_PATH)
    print(f"Saved {OUT_PATH}: src_crop={crop.size} -> placed=({nw}x{nh})")


if __name__ == "__main__":
    main()
