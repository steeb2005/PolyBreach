"""
Imports the user's 4-frame animated isometric water sprite sheet (2000x500) into:
  - assets/sprites/tiles/water_0.png .. water_3.png (72x96 canvas, aligned at (0, 40))

Uses exterior-only BFS white flood-fill so bright white wave-crest highlights on the
top surface stay crisp and intact, and writes a QA strip to temp/art_previews/.
"""
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_PATH = r"C:\Users\user\.gemini\antigravity\brain\3fba6ce5-6cbc-4f0c-9810-ef6bbf337e84\.user_uploaded\media_1798446603377_a5e460b6.jpg"
OUT_DIR = os.path.join(ROOT, "assets", "sprites", "tiles")
FIELD_PATH = os.path.join(OUT_DIR, "field_0.png")
QA_PATH = os.path.join(ROOT, "temp", "art_previews", "new_water_4frame_qa.png")

TILE_W, TILE_H = 72, 96
BLOCK_W, BLOCK_H = 72, 55
BLOCK_X, BLOCK_Y = 0, 40


def is_bg_white(r: int, g: int, b: int) -> bool:
    mn, mx = min(r, g, b), max(r, g, b)
    return mn >= 220 and (mx - mn) <= 24


def extract_frame(cell_rgb: Image.Image) -> Image.Image:
    im = cell_rgb.convert("RGBA")
    w, h = im.size
    px = im.load()

    # Exterior-only BFS flood fill so bright wave foam highlights inside remain intact!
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

    # Defringe outer bright JPEG edge halos bordering transparency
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
            if near_trans and min(r, g, b) >= 185 and (max(r, g, b) - min(r, g, b)) <= 30:
                to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

    # Crop strictly to exact union bbox inside this quadrant
    bbox = im.getbbox()
    if not bbox:
        raise RuntimeError("Empty water frame after background removal")
    crop = im.crop(bbox)

    # Fit exact 72x55 block matching field_0.png (0, 40, 72, 95)
    res = crop.resize((BLOCK_W, BLOCK_H), Image.LANCZOS)
    rp = res.load()
    for y in range(BLOCK_H):
        for x in range(BLOCK_W):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 115 else 0)

    out = Image.new("RGBA", (TILE_W, TILE_H), (0, 0, 0, 0))
    out.alpha_composite(res, (BLOCK_X, BLOCK_Y))

    # Mask strictly to field_0.png's silhouette so adjacent tile seams are 100% seamless!
    ref = Image.open(FIELD_PATH).convert("RGBA")
    ref_px = ref.load()
    out_px = out.load()
    for y in range(TILE_H):
        for x in range(TILE_W):
            if ref_px[x, y][3] == 0:
                out_px[x, y] = (0, 0, 0, 0)
    return out


def main():
    src = Image.open(SRC_PATH).convert("RGB")
    w, h = src.size
    step = w // 4
    frames = []
    for i in range(4):
        quad = src.crop((i * step, 0, (i + 1) * step, h))
        tile = extract_frame(quad)
        out_p = os.path.join(OUT_DIR, f"water_{i}.png")
        tile.save(out_p)
        frames.append(tile)
        print(f"Saved {out_p}: bbox={tile.getbbox()}")

    # Build QA strip: 4 individual frames + a 2x2 water patch beside field_0.png
    field = Image.open(FIELD_PATH).convert("RGBA")
    cw, ch = 84, 72
    qa = Image.new("RGBA", (cw * 4 + 180, ch + 40), (30, 30, 40, 255))
    d = ImageDraw.Draw(qa)
    for i, f in enumerate(frames):
        qa.alpha_composite(f.crop((0, 36, 72, 96)), (6 + i * cw, 22))
        d.text((6 + i * cw, 4), f"Frame {i}", fill=(240, 225, 190, 255))

    # Tiled seam check (top=field, left/right/bottom=water frames)
    ox, oy = cw * 4 + 44, -6
    for gx, gy, t in ((0, 0, field), (1, 0, frames[0]), (0, 1, frames[1]), (1, 1, frames[2])):
        qa.alpha_composite(t, (ox + (gx - gy) * 36, oy + (gx + gy) * 18))
    d.text((cw * 4 + 8, 4), "Seamless join", fill=(240, 225, 190, 255))

    os.makedirs(os.path.dirname(QA_PATH), exist_ok=True)
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(QA_PATH)
    print(f"Saved QA strip -> {QA_PATH}")


if __name__ == "__main__":
    main()
