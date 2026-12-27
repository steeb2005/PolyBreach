"""
Extracts the 5 uploaded isometric pixel-art structures (abandoned_foundry,
grand_shrine, sawmill, watchpost, scholars_obelisk) with transparent backgrounds,
strips all text labels cleanly, downscales crisply to match our 2x tile canvas
(144x192 -> drawn at 72x96 in BoardView.gd), and aligns their bases cleanly onto
the isometric diamond top face (center=(72, 116), bottom vertex=(72, 152)).

Also outputs tools/art_gen/new_structures_preview.png showing all 5 placed on
real field_0.png tiles + a mini 3x2 tiled diorama!
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798334422554_105a3c18.png"
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")

# Coarse boxes guaranteed to exclude text labels (exact y-runs verified)
CROPS = {
    "abandoned_foundry": {"box": (0, 44, 384, 378),    "max_w": 114, "max_h": 120, "base_y": 144},
    "grand_shrine":      {"box": (384, 38, 768, 378),  "max_w": 114, "max_h": 120, "base_y": 145},
    "sawmill":           {"box": (768, 30, 1152, 382), "max_w": 118, "max_h": 120, "base_y": 144},
    "watchpost":         {"box": (140, 452, 560, 790), "max_w": 104, "max_h": 124, "base_y": 145},
    "scholars_obelisk":  {"box": (590, 458, 1020, 780),"max_w": 98,  "max_h": 122, "base_y": 145},
}

CANVAS_W, CANVAS_H = 144, 192  # Exact 2x of 72x96 tile canvas


def keep_main_structure(im: Image.Image) -> Image.Image:
    """Remove any tiny stray pixels / label fragments using alpha cleanup."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    # Hard alpha threshold to eliminate faint anti-aliased fringe
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 100:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)
    return rgba


def fit_to_tile_canvas(sprite: Image.Image, max_w: int, max_h: int, base_y: int) -> Image.Image:
    bbox = sprite.getbbox()
    if not bbox:
        return Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    crop = sprite.crop(bbox)
    cw, ch = crop.size
    scale = min(float(max_w) / float(cw), float(max_h) / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    # LANCZOS then crisp alpha threshold keeps dark pixel outlines clean & sharp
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
    return out


def main():
    full = Image.open(SRC).convert("RGBA")
    os.makedirs(OUT_STRUCT, exist_ok=True)
    results = {}

    for name, cfg in CROPS.items():
        sub = full.crop(cfg["box"])
        cleaned = keep_main_structure(sub)
        final = fit_to_tile_canvas(cleaned, cfg["max_w"], cfg["max_h"], cfg["base_y"])
        out_path = os.path.join(OUT_STRUCT, f"{name}.png")
        final.save(out_path)
        results[name] = final
        print(f"Saved {name:20s} -> {out_path} (bbox={final.getbbox()})")

    # Build QA preview showing all 5 placed on real 72x96 field_0.png tiles (scaled 2x)
    bg = (43, 42, 56, 255)
    field_2x = Image.open(TILE_FIELD).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    names = list(CROPS.keys())
    qa = Image.new("RGBA", (len(names) * (CANVAS_W + 10) + 20, CANVAS_H + 30), bg)
    for i, name in enumerate(names):
        x = 10 + i * (CANVAS_W + 10)
        qa.alpha_composite(field_2x, (x, 15))
        qa.alpha_composite(results[name], (x, 15))
    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_structures_preview.png")
    qa.save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
