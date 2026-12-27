"""
Extracts the uploaded fluffy-cloud Fog of War tile (JPEG on solid black background)
into an exact 72x96 (W=72, H=36, D=20, PAD=40) transparent isometric tile matching
field_0.png / mountain_0.png masonry alignment.

Writes assets/sprites/tiles/fog_0.png and tools/art_gen/new_fog_preview.png.
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798338822656_fc92b2bb.jpg"
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

W, H, D, PAD = 72, 36, 20, 40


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

    return rgba


def main():
    raw = Image.open(SRC).convert("RGBA")
    print(f"Uploaded fog size: {raw.size}")
    cleaned = remove_black_bg(raw, 16)
    bbox = cleaned.getbbox()
    print(f"Cleaned bbox: {bbox}")
    crop = cleaned.crop(bbox)
    cw, ch = crop.size

    # Measure the bottom masonry block width by finding the widest horizontal span in the lower 40%
    cp = crop.load()
    lower_y0 = int(ch * 0.55)
    max_span = 0
    for y in range(lower_y0, ch):
        xs = [x for x in range(cw) if cp[x, y][3] > 200]
        if xs:
            span = xs[-1] - xs[0] + 1
            if span > max_span:
                max_span = span
    print(f"Masonry base max_span={max_span} px (crop={cw}x{ch})")

    # Scale so the masonry block width aligns cleanly to W=72 (tiny cloud overhang up to ~74 is fine,
    # or clamp overall width to 72 to guarantee zero stray edge clipping with draw_texture!)
    scale = float(W) / float(max(max_span, cw))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.LANCZOS)

    # Crisp pixel-art alpha threshold
    rp = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 110 else 0)

    out = Image.new("RGBA", (W, PAD + H + D), (0, 0, 0, 0))
    ox = (W - nw) // 2
    oy = (PAD + H + D) - 1 - nh  # Align bottom vertex right at y=95 (same as field_0 / mountain_0!)
    out.alpha_composite(resized, (ox, max(0, oy)))
    out_path = os.path.join(OUT_TILES, "fog_0.png")
    out.save(out_path)
    print(f"Saved {out_path} (size={out.size}, bbox={out.getbbox()})")

    # Build 4x3 mosaic QA preview mixing field_0, mountain_0, forest_0 and fog_0!
    bg = (43, 42, 56, 255)
    tiles = {
        "f": out,
        "g": Image.open(os.path.join(OUT_TILES, "field_0.png")).convert("RGBA"),
        "t": Image.open(os.path.join(OUT_TILES, "forest_0.png")).convert("RGBA"),
        "m": Image.open(os.path.join(OUT_TILES, "mountain_0.png")).convert("RGBA"),
    }
    grid = [
        "mttf",
        "gtff",
        "ggff",
    ]
    qa = Image.new("RGBA", (360, 200), bg)
    ox_base, oy_base = 120, 14
    for s in range(7):
        for r in range(3):
            c = s - r
            if 0 <= c < 4:
                x = ox_base + (c - r) * (W // 2)
                y = oy_base + (c + r) * (H // 2)
                qa.alpha_composite(tiles[grid[r][c]], (x, y))
    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_fog_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
