"""
Extracts Batch 2 of the uploaded isometric pixel-art structures:
  - reliquary.png
  - war_harbor.png
  - watchmans_spire.png (preserves golden beacon glow alpha!)
  - port.png
  - forge.png

Fits each cleanly onto 144x192 (2x of 72x96 tile canvas) and saves a QA preview
placed on real field_0.png / water_0.png tiles.
"""
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798335511285_6d6435d2.png"
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
TILE_WATER = os.path.join(ROOT, "assets", "sprites", "tiles", "water_0.png")

CANVAS_W, CANVAS_H = 144, 192

CROPS = {
    "reliquary":       {"box": (0, 50, 384, 392),     "max_w": 114, "max_h": 122, "base_y": 145, "bg": "field", "soft_alpha": False},
    "war_harbor":      {"box": (384, 28, 768, 392),   "max_w": 118, "max_h": 126, "base_y": 146, "bg": "water", "soft_alpha": False},
    "watchmans_spire": {"box": (768, 20, 1152, 392),  "max_w": 108, "max_h": 130, "base_y": 145, "bg": "field", "soft_alpha": True},
    "port":            {"box": (140, 545, 576, 792),  "max_w": 122, "max_h": 110, "base_y": 144, "bg": "water", "soft_alpha": False},
    "forge":           {"box": (576, 476, 1020, 796), "max_w": 118, "max_h": 122, "base_y": 145, "bg": "field", "soft_alpha": False},
}


def clean_alpha(im: Image.Image, soft_alpha: bool) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if soft_alpha:
                # Preserve golden beacon glow halos on Watchman's Spire
                if a < 18:
                    px[x, y] = (0, 0, 0, 0)
            else:
                if a < 100:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    px[x, y] = (r, g, b, 255)
    return rgba


def fit_to_tile_canvas(sprite: Image.Image, max_w: int, max_h: int, base_y: int, soft_alpha: bool) -> Image.Image:
    bbox = sprite.getbbox()
    if not bbox:
        return Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    crop = sprite.crop(bbox)
    cw, ch = crop.size
    scale = min(float(max_w) / float(cw), float(max_h) / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.LANCZOS)
    if not soft_alpha:
        rp = resized.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = rp[x, y]
                rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
    out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    ox = (CANVAS_W - nw) // 2
    oy = max(2, base_y - nh)
    out.alpha_composite(resized, (ox, oy))
    return out


def main():
    full = Image.open(SRC).convert("RGBA")
    os.makedirs(OUT_STRUCT, exist_ok=True)
    results = {}

    for name, cfg in CROPS.items():
        sub = full.crop(cfg["box"])
        cleaned = clean_alpha(sub, cfg["soft_alpha"])
        final = fit_to_tile_canvas(cleaned, cfg["max_w"], cfg["max_h"], cfg["base_y"], cfg["soft_alpha"])
        out_path = os.path.join(OUT_STRUCT, f"{name}.png")
        final.save(out_path)
        results[name] = final
        print(f"Saved {name:18s} -> {out_path} (bbox={final.getbbox()})")

    # Build QA preview placed on real field_0 / water_0 tiles
    bg = (43, 42, 56, 255)
    field_2x = Image.open(TILE_FIELD).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    water_2x = Image.open(TILE_WATER).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    names = list(CROPS.keys())
    qa = Image.new("RGBA", (len(names) * (CANVAS_W + 10) + 20, CANVAS_H + 30), bg)
    for i, name in enumerate(names):
        x = 10 + i * (CANVAS_W + 10)
        tile_im = water_2x if CROPS[name]["bg"] == "water" else field_2x
        qa.alpha_composite(tile_im, (x, 15))
        qa.alpha_composite(results[name], (x, 15))
    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_structures_batch2_preview.png")
    qa.save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
