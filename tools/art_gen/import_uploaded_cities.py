"""
Extracts all 8 rebuilt City sprites from the user-uploaded JPEG (black background)
onto 144x192 (2x of 72x96) transparent RGBA canvases:
  - city_l1.png .. city_l5.png (unwalled cities)
  - city_l3_walled.png .. city_l5_walled.png (walled cities, replaces city_wall.png overlay)

Uses border flood-fill background removal so dark ink outlines, gate grates,
windows, and chimney shadows remain 100% solid.

Also builds tools/art_gen/new_cities_preview.png showing all 8 cities seated
on field_0.png tiles.
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798348643797_657a2b50.jpg"
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")

CANVAS_W, CANVAS_H = 144, 192
# Single shared scale so L1 -> L5 grows naturally while L5 stays neatly inside 144x192
SHARED_SCALE = 128.0 / 289.0

# Exact crop boxes (x0, y0, x1, y1) carefully excluding header & label text
CITIES = [
    ("city_l1",        (20,   160, 229, 322), 140),
    ("city_l2",        (232,  130, 464, 322), 141),
    ("city_l3",        (466,  95,  725, 323), 142),
    ("city_l4",        (730,  45,  1019, 323), 144),
    ("city_l5",        (1024, 20,  1335, 324), 145),
    ("city_l3_walled", (466,  472, 725, 693), 143),
    ("city_l4_walled", (730,  415, 1019, 694), 145),
    ("city_l5_walled", (1024, 385, 1335, 695), 147),
]


def remove_black_bg_floodfill(im_rgb: Image.Image, thresh: int = 24) -> Image.Image:
    """Flood-fills near-black background from all 4 borders, preserving dark outlines inside."""
    w, h = im_rgb.size
    rgba = im_rgb.convert("RGBA")
    px = rgba.load()
    visited = [[False] * w for _ in range(h)]
    q = deque()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, _ = px[x, y]
        return max(r, g, b) <= thresh

    for x in range(w):
        for y in (0, h - 1):
            if not visited[y][x] and is_bg(x, y):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg(x, y):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx] and is_bg(nx, ny):
                visited[ny][nx] = True
                q.append((nx, ny))

    # Light fringe cleanup: any opaque pixel touching transparent whose brightness is very dark
    # JPEG compression smear (< 18) gets trimmed so no blocky black JPEG aura lingers
    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 255 and max(r, g, b) <= 18:
                if any(px[nx, ny][3] == 0 for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))):
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

    # Also remove tiny isolated specks (< 12 px) from JPEG noise
    comp_vis = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if px[x, y][3] == 255 and not comp_vis[y][x]:
                comp = []
                cq = deque([(x, y)])
                comp_vis[y][x] = True
                while cq:
                    cx, cy = cq.popleft()
                    comp.append((cx, cy))
                    for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                        if 0 <= nx < w and 0 <= ny < h and not comp_vis[ny][nx] and px[nx, ny][3] == 255:
                            comp_vis[ny][nx] = True
                            cq.append((nx, ny))
                if len(comp) < 12:
                    for cx, cy in comp:
                        px[cx, cy] = (0, 0, 0, 0)

    return rgba


def main():
    full = Image.open(SRC).convert("RGB")
    saved = []

    for name, box, base_y in CITIES:
        sub = full.crop(box)
        rgba = remove_black_bg_floodfill(sub, thresh=24)
        bbox = rgba.getbbox()
        crop = rgba.crop(bbox)
        cw, ch = crop.size
        nw = max(1, int(round(cw * SHARED_SCALE)))
        nh = max(1, int(round(ch * SHARED_SCALE)))
        res = crop.resize((nw, nh), Image.LANCZOS)
        rp = res.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = rp[x, y]
                rp[x, y] = (r, g, b, 255 if a >= 115 else 0)

        out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
        ox = (CANVAS_W - nw) // 2
        oy = max(2, base_y - nh)
        out.alpha_composite(res, (ox, oy))
        out_path = os.path.join(OUT_STRUCT, f"{name}.png")
        out.save(out_path)
        saved.append((name, out))
        print(f"Saved {name:16s}: {cw:3d}x{ch:3d} -> {nw:3d}x{nh:3d} (ox={ox:2d}, oy={oy:2d}, bot={oy+nh})")

    # Build QA preview showing all 8 cities seated on field_0.png
    bg = (43, 42, 56, 255)
    field_2x = Image.open(TILE_FIELD).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    qa = Image.new("RGBA", (5 * (CANVAS_W // 2 + 12) + 12, 2 * (CANVAS_H // 2 + 10) + 10), bg)

    layout = [
        (0, 0, "city_l1"), (1, 0, "city_l2"), (2, 0, "city_l3"), (3, 0, "city_l4"), (4, 0, "city_l5"),
        (2, 1, "city_l3_walled"), (3, 1, "city_l4_walled"), (4, 1, "city_l5_walled"),
    ]
    by_name = dict(saved)
    for col, row, name in layout:
        cell = field_2x.copy()
        cell.alpha_composite(by_name[name])
        cell_sm = cell.resize((CANVAS_W // 2, CANVAS_H // 2), Image.NEAREST)
        qa.alpha_composite(cell_sm, (12 + col * (CANVAS_W // 2 + 12), 10 + row * (CANVAS_H // 2 + 10)))

    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_cities_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
