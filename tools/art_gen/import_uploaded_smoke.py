"""
Extracts the new compact Smoke cloud sprite from row 1 onto a 72x96 transparent
tile overlay (assets/sprites/tiles/smoke_0.png), centered cleanly inside the
field diamond so a crisp border of grass shows all around it (just like row 2!).
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798341470843_91460b48.jpg"
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

W, H, D, PAD = 72, 36, 20, 40


def remove_black_bg(im: Image.Image, thresh: int = 18) -> Image.Image:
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

    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if max(r, g, b) <= thresh + 14:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)
    return rgba


def main():
    raw = Image.open(SRC).convert("RGBA")
    rw, rh = raw.size
    sub = raw.crop((rw // 4, 80, (rw * 3) // 4, 285))
    cleaned = remove_black_bg(sub, 18)
    crop = cleaned.crop(cleaned.getbbox())

    # Compact fit strictly inside tile diamond (target_w=46 leaves clear grass border all around!)
    target_w = 46
    scale = float(target_w) / float(crop.width)
    nw = target_w
    nh = max(1, int(round(crop.height * scale)))
    resized = crop.resize((nw, nh), Image.LANCZOS)

    rp = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 218) if a >= 110 else (0, 0, 0, 0)

    out = Image.new("RGBA", (W, PAD + H + D), (0, 0, 0, 0))
    ox = (W - nw) // 2
    oy = 70 - nh  # sits centered over diamond (center y=58, bottom edge y=70)
    out.alpha_composite(resized, (ox, max(0, oy)))
    out_path = os.path.join(OUT_TILES, "smoke_0.png")
    out.save(out_path)
    print(f"Saved compact {out_path} (bbox={out.getbbox()})")

    # Build QA preview on field, forest, ash, water
    bg = (43, 42, 56, 255)
    tiles = ["field_0.png", "forest_0.png", "ash_0.png", "water_0.png"]
    qa = Image.new("RGBA", (len(tiles) * (W + 10) + 14, (PAD + H + D) + 20), bg)
    for i, tname in enumerate(tiles):
        t_im = Image.open(os.path.join(OUT_TILES, tname)).convert("RGBA")
        x = 7 + i * (W + 10)
        qa.alpha_composite(t_im, (x, 10))
        qa.alpha_composite(out, (x, 10))
    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_smoke_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
