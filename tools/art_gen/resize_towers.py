"""
Resizes overwatch_tower.png and watchpost.png to compact diorama proportions
matching sawmill (80x81), forge (77x82), and scholars_obelisk (61x87) so neither
tower blocks adjacent cities while preserving the upgrade height hierarchy:
  - watchpost.png       : 77x106 -> 60x82 (base_y=138)
  - overwatch_tower.png : 78x120 -> 57x88 (base_y=138)
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
STRUCT_DIR = os.path.join(ROOT, "assets", "sprites", "structures")
FIELD_PATH = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
CITY_PATH = os.path.join(STRUCT_DIR, "city_l3.png")
QA_PATH = os.path.join(ROOT, "temp", "art_previews", "towers_resize_qa.png")

CANVAS_W, CANVAS_H = 144, 192
TARGETS = {
    "overwatch_tower.png": (88, 138),
    "watchpost.png": (82, 138),
}


def resize_structure(im: Image.Image, target_h: int, base_y: int) -> Image.Image:
    b = im.getbbox()
    if not b:
        return im
    crop = im.crop(b)
    scale = float(target_h) / float(crop.height)
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    res = crop.resize((nw, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b_, a = rp[x, y]
            rp[x, y] = (r, g, b_, 255 if a >= 115 else 0)
    out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    ox = (CANVAS_W - nw) // 2
    oy = base_y - nh
    out.alpha_composite(res, (ox, oy))
    return out


def render_pair(field: Image.Image, city: Image.Image, tower: Image.Image) -> Image.Image:
    tw, th = 72, 36
    cw, ch = tw * 2 + 24, th * 2 + 96
    c = Image.new("RGBA", (cw, ch), (32, 32, 42, 255))
    ox0, oy0 = cw // 2 - tw // 2, 12

    def origin(gx: int, gy: int):
        return (ox0 + (gx - gy) * (tw // 2), oy0 + (gx + gy) * (th // 2))

    for gx, gy, st in ((0, 0, city), (1, 0, None), (0, 1, tower)):
        o = origin(gx, gy)
        c.alpha_composite(field, o)
        if st is not None:
            c.alpha_composite(st.resize((72, 96), Image.NEAREST), o)
    return c


def main():
    field = Image.open(FIELD_PATH).convert("RGBA")
    city = Image.open(CITY_PATH).convert("RGBA")
    panels = []

    for fname, (th, by) in TARGETS.items():
        path = os.path.join(STRUCT_DIR, fname)
        before = Image.open(path).convert("RGBA")
        after = resize_structure(before, th, by)
        after.save(path)
        bb = before.getbbox()
        ab = after.getbbox()
        print(f"{fname:20s}: {bb[2]-bb[0]}x{bb[3]-bb[1]} -> {ab[2]-ab[0]}x{ab[3]-ab[1]} (base_y={ab[3]})")
        short = "OW" if "overwatch" in fname else "WP"
        panels.append((f"{short} BEFORE ({bb[3]-bb[1]})", before))
        panels.append((f"{short} AFTER ({ab[3]-ab[1]})", after))

    pw, ph = 72 * 2 + 24, 36 * 2 + 96
    sheet = Image.new("RGBA", (pw * len(panels), ph), (32, 32, 42, 255))
    for i, (lbl, im) in enumerate(panels):
        p = render_pair(field, city, im)
        ImageDraw.Draw(p).text((6, 4), lbl, fill=(240, 225, 190, 255))
        sheet.alpha_composite(p, (i * pw, 0))
    os.makedirs(os.path.dirname(QA_PATH), exist_ok=True)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(QA_PATH)
    print(f"Saved QA sheet -> {QA_PATH}")


if __name__ == "__main__":
    main()
