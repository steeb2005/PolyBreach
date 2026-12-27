"""
Extracts the Separate Mine sprite from row 1 of the uploaded image (JPEG on solid
black background) onto a 144x192 (2x of 72x96) transparent canvas at
assets/sprites/structures/mine.png, nestled cleanly at the front base of the
mountain tile (matching row 2!).
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798343246082_4801a427.jpg"
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

CANVAS_W, CANVAS_H = 144, 192


def remove_black_bg(im: Image.Image, thresh: int = 16) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(r, g, b, a):
        return max(r, g, b) <= thresh

    visited = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_bg(*px[nx, ny]):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Clear single-pixel near-black JPEG compression fringe bordering transparency
    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if max(r, g, b) <= thresh + 10:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

    return rgba


def main():
    raw = Image.open(SRC).convert("RGBA")
    rw, rh = raw.size
    print(f"Uploaded size: {raw.size}")

    # Row 1 "SEPARATE MINE" sits above label "MINE (SEPARATE)" (strictly y=75..272)
    sub = raw.crop((rw // 3, 75, (rw * 2) // 3, 272))
    cleaned = remove_black_bg(sub, 16)
    bbox = cleaned.getbbox()
    print(f"Mine bbox: {bbox}")
    crop = cleaned.crop(bbox)

    # Compact fit so the snowy mountain peaks stay clearly visible behind the mine entrance (like Row 2!)
    max_w, max_h, base_y = 66, 62, 141
    scale = min(float(max_w) / float(crop.width), float(max_h) / float(crop.height))
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    resized = crop.resize((nw, nh), Image.LANCZOS)

    rp = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 115 else 0)

    out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    ox = (CANVAS_W - nw) // 2
    oy = max(2, base_y - nh)
    out.alpha_composite(resized, (ox, oy))
    out_path = os.path.join(OUT_STRUCT, "mine.png")
    out.save(out_path)
    print(f"Saved {out_path} (bbox={out.getbbox()})")

    # Build QA preview on mountain_0, mountain_1, and field_0
    bg = (43, 42, 56, 255)
    tiles = ["mountain_0.png", "mountain_1.png", "field_0.png"]
    qa = Image.new("RGBA", (len(tiles) * (CANVAS_W + 12) + 12, CANVAS_H + 24), bg)
    for i, tname in enumerate(tiles):
        t_im = Image.open(os.path.join(OUT_TILES, tname)).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
        x = 12 + i * (CANVAS_W + 12)
        qa.alpha_composite(t_im, (x, 12))
        qa.alpha_composite(out, (x, 12))
    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_mine_preview.png")
    qa.save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
