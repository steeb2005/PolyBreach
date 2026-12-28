"""
Imports the uploaded berry-bush trio (864x1152, exactly 6x of 144x192) into
assets/sprites/tiles/resource_fruit.png with clean white background removal,
defringing, and crisp alignment inside the isometric field diamond.
"""
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_PATH = r"C:\Users\user\.gemini\antigravity\brain\3fba6ce5-6cbc-4f0c-9810-ef6bbf337e84\.user_uploaded\media_1798446145508_a70a612b.jpg"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "resource_fruit.png")
FIELD_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
QA_PATH = os.path.join(ROOT, "temp", "art_previews", "new_fruit_qa.png")

CANVAS_W, CANVAS_H = 144, 192


def is_bg_white(r: int, g: int, b: int) -> bool:
    mn, mx = min(r, g, b), max(r, g, b)
    return mn >= 220 and (mx - mn) <= 24


def main():
    before = Image.open(OUT_PATH).convert("RGBA")

    src = Image.open(SRC_PATH).convert("RGBA")
    w, h = src.size
    px = src.load()

    # BFS flood fill exterior white background
    bg = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = px[x, y]
            if is_bg_white(r, g, b):
                bg[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            r, g, b, _ = px[x, y]
            if not bg[y][x] and is_bg_white(r, g, b):
                bg[y][x] = True
                q.append((x, y))
    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            nx, ny = cx + dx, cy + dy
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx]:
                r, g, b, _ = px[nx, ny]
                if is_bg_white(r, g, b):
                    bg[ny][nx] = True
                    q.append((nx, ny))

    # Clear enclosed white JPEG pixels (none exist in dark green bushes / red berries)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and is_bg_white(r, g, b):
                px[x, y] = (0, 0, 0, 0)

    # Defringe bright halos adjacent to transparency
    to_clear = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            near_trans = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if nx < 0 or ny < 0 or nx >= w or ny >= h or px[nx, ny][3] == 0:
                    near_trans = True
                    break
            if near_trans and min(r, g, b) >= 180 and (max(r, g, b) - min(r, g, b)) <= 30:
                to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

    # Downsample cleanly by exact 6x (864x1152 -> 144x192)
    after = src.resize((CANVAS_W, CANVAS_H), Image.BOX)
    ap = after.load()
    for y in range(CANVAS_H):
        for x in range(CANVAS_W):
            r, g, b, a = ap[x, y]
            ap[x, y] = (r, g, b, 255 if a >= 120 else 0)

    # Crop tight & confirm it fits cleanly inside the diamond center
    ab = after.getbbox()
    print(f"Old bbox: {before.getbbox()} | New bbox: {ab} (size={ab[2]-ab[0]}x{ab[3]-ab[1]})")
    after.save(OUT_PATH)

    # Build side-by-side before/after QA preview on field_0.png
    field = Image.open(FIELD_PATH).convert("RGBA")
    cw, ch = 84, 108
    sheet = Image.new("RGBA", (cw * 2, ch), (32, 32, 42, 255))
    for i, (lbl, im) in enumerate((("BEFORE", before), ("AFTER", after))):
        cell = Image.new("RGBA", (cw, ch), (32, 32, 42, 255))
        cell.alpha_composite(field, (6, 8))
        cell.alpha_composite(im.resize((72, 96), Image.NEAREST), (6, 8))
        ImageDraw.Draw(cell).text((6, 2), lbl, fill=(240, 225, 190, 255))
        sheet.alpha_composite(cell, (i * cw, 0))
    os.makedirs(os.path.dirname(QA_PATH), exist_ok=True)
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.NEAREST).save(QA_PATH)
    print(f"Saved {OUT_PATH} and QA -> {QA_PATH}")


if __name__ == "__main__":
    main()
