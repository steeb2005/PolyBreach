"""
Gently fits every structure sprite in assets/sprites/structures/*.png so it sits
cleanly INSIDE its own isometric tile diamond (144x192 canvas, diamond x=0..144,
y=80..152, center=(72, 116)) with a crisp margin so adjacent buildings never bleed
into neighboring tiles.

Never crushes sprites tiny — uses clean proportional max_w / max_h bounds!
"""
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
TILE_WATER = os.path.join(ROOT, "assets", "sprites", "tiles", "water_0.png")

CANVAS_W, CANVAS_H = 144, 192

# Clean per-category fit targets (normal structures leave crisp ~18px side margins)
WIDE_EDGE_OK = {"road", "stone_causeway"}
TALL_HERO = {"city_l5", "city_l4", "city_l5_walled", "city_l4_walled", "watchmans_spire", "scholars_obelisk", "windmill"}


def main():
    files = sorted(f for f in os.listdir(OUT_STRUCT) if f.endswith(".png"))
    for f in files:
        name = f[:-4]
        if name == "road":
            continue
        p = os.path.join(OUT_STRUCT, f)
        im = Image.open(p).convert("RGBA")
        bbox = im.getbbox()
        if not bbox:
            continue
        crop = im.crop(bbox)
        cw, ch = crop.size

        if name == "stone_causeway":
            max_w, max_h, base_y = 126, 90, 144
        elif name in ("city_l5", "city_l5_walled"):
            max_w, max_h, base_y = 128, 130, 147
        elif name in ("city_l4", "city_l4_walled"):
            max_w, max_h, base_y = 122, 118, 145
        elif name in ("city_l3", "city_l3_walled"):
            max_w, max_h, base_y = 108, 96, 143
        elif name in TALL_HERO:
            max_w, max_h, base_y = 92, 118, 140
        elif name in ("oil_moat", "firebreak_trench"):
            max_w, max_h, base_y = 98, 70, 138
        elif name in ("farm", "village", "lumber_hut", "market", "port"):
            max_w, max_h, base_y = 98, 92, 139
        else:
            max_w, max_h, base_y = 96, 106, 139

        scale = min(1.0, float(max_w) / float(cw), float(max_h) / float(ch))
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))

        if scale < 0.995 or bbox[3] > base_y + 2:
            res = crop.resize((nw, nh), Image.LANCZOS)
            if name != "watchmans_spire":
                rp = res.load()
                for y in range(nh):
                    for x in range(nw):
                        r, g, b, a = rp[x, y]
                        rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
            out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
            ox = (CANVAS_W - nw) // 2
            oy = max(2, base_y - nh)
            out.alpha_composite(res, (ox, oy))
            out.save(p)
            print(f"Fit {name:20s}: {cw:3d}x{ch:3d} -> {nw:3d}x{nh:3d} (scale={scale:.2f}, base_y={oy+nh})")

    # Build full 31-structure single-tile grid QA sheet
    bg = (43, 42, 56, 255)
    field_2x = Image.open(TILE_FIELD).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    water_2x = Image.open(TILE_WATER).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    cols = 8
    rows = (len(files) + cols - 1) // cols
    qa = Image.new("RGBA", (cols * (CANVAS_W // 2 + 6) + 8, rows * (CANVAS_H // 2 + 6) + 8), bg)
    for idx, f in enumerate(files):
        name = f[:-4]
        tile_src = water_2x if name in ("port", "war_harbor", "stone_causeway") else field_2x
        cell = tile_src.copy()
        cell.alpha_composite(Image.open(os.path.join(OUT_STRUCT, f)).convert("RGBA"))
        cell_sm = cell.resize((CANVAS_W // 2, CANVAS_H // 2), Image.NEAREST)
        c, r = idx % cols, idx // cols
        qa.alpha_composite(cell_sm, (4 + c * (CANVAS_W // 2 + 6), 4 + r * (CANVAS_H // 2 + 6)))
    qa_path = os.path.join(ROOT, "tools", "art_gen", "all_structures_fit_qa.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_path)
    print(f"Saved full 31-structure QA sheet -> {qa_path}")


if __name__ == "__main__":
    main()
