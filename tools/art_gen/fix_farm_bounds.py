"""
Repositions the 4 disconnected pixel-art components of assets/sprites/structures/farm.png
(farmhouse, haystacks, wooden cart, front V-fence) so the entire farmstead footprint sits
strictly inside its 144x192 isometric tile diamond (top=(72,80), right=(144,116),
bottom=(72,152), left=(0,116)) with a crisp margin on every edge.
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
FARM_PATH = os.path.join(ROOT, "assets", "sprites", "structures", "farm.png")
FIELD_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
WATER_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "water_0.png")
QA_PATH = os.path.join(ROOT, "temp", "art_previews", "farm_fix_qa.png")

CANVAS_W, CANVAS_H = 144, 192


def diamond_dist(x: float, y: float) -> float:
    return abs(x - 72.0) / 72.0 + abs(y - 116.0) / 36.0


def extract_components(im: Image.Image):
    w, h = im.size
    px = im.load()
    visited = [[False] * w for _ in range(h)]
    comps = []
    for y in range(h):
        for x in range(w):
            if px[x, y][3] > 0 and not visited[y][x]:
                q = [(x, y)]
                visited[y][x] = True
                pts = []
                while q:
                    cx, cy = q.pop()
                    pts.append((cx, cy))
                    for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, -1), (-1, 1), (1, 1)):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx] and px[nx, ny][3] > 0:
                            visited[ny][nx] = True
                            q.append((nx, ny))
                if len(pts) >= 5:
                    mnx = min(p[0] for p in pts)
                    mxx = max(p[0] for p in pts)
                    mny = min(p[1] for p in pts)
                    mxy = max(p[1] for p in pts)
                    cimg = Image.new("RGBA", (mxx - mnx + 1, mxy - mny + 1), (0, 0, 0, 0))
                    cp = cimg.load()
                    for cx, cy in pts:
                        cp[cx - mnx, cy - mny] = px[cx, cy]
                    comps.append((len(pts), (mnx, mny, mxx + 1, mxy + 1), cimg))
    comps.sort(reverse=True)
    return comps


def crisp_scale(im: Image.Image, s: float) -> Image.Image:
    if abs(s - 1.0) < 0.005:
        return im.copy()
    nw = max(1, int(round(im.width * s)))
    nh = max(1, int(round(im.height * s)))
    res = im.resize((nw, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 120 else 0)
    return res


def render_tile_qa(before: Image.Image, after: Image.Image):
    field = Image.open(FIELD_PATH).convert("RGBA")
    water = Image.open(WATER_PATH).convert("RGBA")
    tw, th = 72, 36
    cw, ch = tw * 3 + 12, th * 3 + 64
    sheet = Image.new("RGBA", (cw * 2, ch * 2), (32, 32, 42, 255))

    for col_idx, fim in enumerate((before, after)):
        for row_idx in range(2):
            canvas = Image.new("RGBA", (cw, ch), (32, 32, 42, 255))
            ox0, oy0 = cw // 2 - tw // 2, 16

            def origin(c, r):
                return (ox0 + (c - r) * (tw // 2), oy0 + (c + r) * (th // 2))

            for s in range(5):
                for r in range(3):
                    c = s - r
                    if 0 <= c < 3:
                        o = origin(c, r)
                        t = water if (c == 0 and r in (0, 1)) or (c == 1 and r == 0) else field
                        canvas.alpha_composite(t, o)
                        if c == 1 and r == 1:
                            canvas.alpha_composite(fim.resize((72, 96), Image.NEAREST), o)
            if row_idx == 1:
                o = origin(1, 1)
                pts = [
                    (o[0] + 36, o[1] + 40),
                    (o[0] + 72, o[1] + 58),
                    (o[0] + 36, o[1] + 76),
                    (o[0], o[1] + 58),
                ]
                ImageDraw.Draw(canvas).polygon(pts, outline=(255, 70, 70, 200))
            sheet.alpha_composite(canvas, (col_idx * cw, row_idx * ch))

    os.makedirs(os.path.dirname(QA_PATH), exist_ok=True)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(QA_PATH)


def main():
    before = Image.open(FARM_PATH).convert("RGBA")
    comps = extract_components(before)
    if len(comps) != 4:
        raise RuntimeError(f"Expected 4 farm components (house, hay, fence, cart), found {len(comps)}")

    house = comps[0][2]
    hay = comps[1][2]
    fence = comps[2][2]
    cart = comps[3][2]

    after = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    # Back-to-front crisp placement tightly inside the isometric diamond with zero prop overlap
    hs = crisp_scale(house, 0.86)
    hy = crisp_scale(hay, 0.80)
    ct = crisp_scale(cart, 0.72)
    fn = crisp_scale(fence, 0.76)

    after.alpha_composite(hs, (46, 75))   # farmhouse + side fence seated cleanly in upper diamond
    after.alpha_composite(hy, (90, 108))  # haystacks tucked cleanly inside right corner
    after.alpha_composite(ct, (71, 111))  # wooden cart in open yard gap, clear of barn & fence
    after.alpha_composite(fn, (48, 123))  # front V-fence strictly inside bottom diamond edges

    # Measure ground-contact diamond distance across the entire sprite
    apx = after.load()
    max_bottom_d = 0.0
    worst = None
    for x in range(CANVAS_W):
        ys = [y for y in range(CANVAS_H) if apx[x, y][3] > 0]
        if ys:
            by = ys[-1]
            d = diamond_dist(x, by)
            if d > max_bottom_d:
                max_bottom_d = d
                worst = (x, by)

    after.save(FARM_PATH)
    render_tile_qa(before, after)
    print(f"Saved {FARM_PATH}: bbox={after.getbbox()}, max_bottom_diamond_d={max_bottom_d:.3f} at {worst}")
    print(f"Saved QA comparison -> {QA_PATH}")


if __name__ == "__main__":
    main()
