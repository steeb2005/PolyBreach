"""
Imports the user's 4-direction isometric pier/port sprite sheet into:
  - assets/sprites/structures/port_0.png (SE / +x, ladder facing SE)
  - assets/sprites/structures/port_1.png (SW / +y, ladder facing SW)
  - assets/sprites/structures/port_2.png (NW / -x, ladder facing NW)
  - assets/sprites/structures/port_3.png (NE / -y, ladder facing NE)
  - assets/sprites/structures/port.png   (copy of port_0.png for UI/gallery previews)

Uses crisp background + enclosed white gap removal (ladder rungs, under-deck braces,
life preserver ring hole) and fits every pier cleanly onto the 144x192 isometric
tile canvas (diamond center=(72, 116)).
"""
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_PATH = r"C:\Users\user\.gemini\antigravity\brain\3fba6ce5-6cbc-4f0c-9810-ef6bbf337e84\.user_uploaded\media_1798443052508_ea1a52e8.jpg"
OUT_DIR = os.path.join(ROOT, "assets", "sprites", "structures")
TILE_WATER = os.path.join(ROOT, "assets", "sprites", "tiles", "water_0.png")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
TILE_BEACH = [os.path.join(ROOT, "assets", "sprites", "tiles", f"beach_{i}.png") for i in range(4)]
QA_PATH = os.path.join(ROOT, "temp", "art_previews", "new_port_4dir_qa.png")

CANVAS_W, CANVAS_H = 144, 192
TARGET_W = 94  # crisp pier spanning comfortably inside the 144px diamond


def is_bg_white(r: int, g: int, b: int) -> bool:
    mn, mx = min(r, g, b), max(r, g, b)
    # Warm pier palette has zero white/light gray anywhere inside the sprite
    return mn >= 218 and (mx - mn) <= 26


def clean_quadrant(img: Image.Image) -> Image.Image:
    im = img.convert("RGBA")
    w, h = im.size
    px = im.load()

    # 1. Remove exterior white + enclosed white gaps (ladder rungs, posts, ring hole)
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

    # Also clear interior enclosed pure/near-white holes (no white exists on the wooden pier)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and is_bg_white(r, g, b):
                px[x, y] = (0, 0, 0, 0)

    # 2. Defringe bright JPEG edge halo pixels bordering transparent pixels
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
            if near_trans and min(r, g, b) >= 175 and (max(r, g, b) - min(r, g, b)) <= 32:
                to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

    # Crop tight
    bbox = im.getbbox()
    if not bbox:
        raise RuntimeError("Empty quadrant after background removal")
    crop = im.crop(bbox)

    # Scale cleanly to crisp target width
    scale = float(TARGET_W) / float(crop.width)
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    res = crop.resize((nw, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 120 else 0)

    # Subtle nudge so deck sits centered on diamond (72, 116) while wooden pilings dip into the water!
    out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    ox = (CANVAS_W - nw) // 2
    oy = 114 - int(round(nh * 0.48))
    out.alpha_composite(res, (ox, oy))
    return out


def render_qa(ports):
    water = Image.open(TILE_WATER).convert("RGBA")
    field = Image.open(TILE_FIELD).convert("RGBA")
    beaches = [Image.open(p).convert("RGBA") for p in TILE_BEACH]
    dirs = [(1, 0), (0, 1), (-1, 0), (0, -1)]  # SE, SW, NW, NE
    labels = ["0: SE (+x)", "1: SW (+y)", "2: NW (-x)", "3: NE (-y)"]

    tw, th = 72, 36
    cw, ch = tw * 3 + 10, th * 3 + 64
    sheet = Image.new("RGBA", (cw * 4, ch * 2), (28, 28, 38, 255))

    for i in range(4):
        dx, dy = dirs[i]
        port_sm = ports[i].resize((72, 96), Image.NEAREST)
        for mode in range(2):
            # mode 0: port on WATER connected to LAND at opposite (-dx, -dy)
            # mode 1: port on BEACH connected to WATER at (dx, dy)
            canvas = Image.new("RGBA", (cw, ch), (28, 28, 38, 255))
            ox0, oy0 = cw // 2 - tw // 2, 16

            def origin(c, r):
                return (ox0 + (c - r) * (tw // 2), oy0 + (c + r) * (th // 2))

            for s in range(5):
                for r in range(3):
                    c = s - r
                    if 0 <= c < 3:
                        o = origin(c, r)
                        is_center = (c == 1 and r == 1)
                        if mode == 0:
                            is_land = (c == 1 - dx and r == 1 - dy)
                            t = beaches[i] if is_land else water
                        else:
                            is_water = (c == 1 + dx and r == 1 + dy)
                            t = water if is_water else (beaches[i] if is_center else field)
                        canvas.alpha_composite(t, o)
                        if is_center:
                            canvas.alpha_composite(port_sm, o)
            o = origin(1, 1)
            pts = [
                (o[0] + 36, o[1] + 40),
                (o[0] + 72, o[1] + 58),
                (o[0] + 36, o[1] + 76),
                (o[0], o[1] + 58),
            ]
            ImageDraw.Draw(canvas).polygon(pts, outline=(255, 220, 90, 120))
            ImageDraw.Draw(canvas).text((6, 4), f"{labels[i]} ({'water' if mode == 0 else 'beach'})", fill=(235, 225, 200, 255))
            sheet.alpha_composite(canvas, (i * cw, mode * ch))

    os.makedirs(os.path.dirname(QA_PATH), exist_ok=True)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(QA_PATH)
    print(f"Saved QA sheet -> {QA_PATH}")


def main():
    src = Image.open(SRC_PATH)
    w, h = src.size
    # Sheet layout:
    #   TL = ladder SW (1)   |  TR = ladder SE (0)
    #   BL = ladder NW (2)   |  BR = ladder NE (3)
    quads = {
        0: src.crop((w // 2, 0, w, h // 2)),      # SE (+x) <- TR
        1: src.crop((0, 0, w // 2, h // 2)),      # SW (+y) <- TL
        2: src.crop((0, h // 2, w // 2, h)),      # NW (-x) <- BL
        3: src.crop((w // 2, h // 2, w, h)),      # NE (-y) <- BR
    }
    ports = []
    for i in range(4):
        im = clean_quadrant(quads[i])
        out_p = os.path.join(OUT_DIR, f"port_{i}.png")
        im.save(out_p)
        ports.append(im)
        print(f"Saved {out_p}: bbox={im.getbbox()}")

    # Also update port.png (UI / Debug Gallery thumbnail) to match port_0.png
    ports[0].save(os.path.join(OUT_DIR, "port.png"))
    print("Updated port.png from port_0.png")

    render_qa(ports)


if __name__ == "__main__":
    main()
