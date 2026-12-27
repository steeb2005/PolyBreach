"""
Extracts Batch 3 of the uploaded isometric pixel-art structures (JPEG on black BG):
  - grand_exchange.png
  - forgotten_vault.png
  - oil_moat.png
  - market.png
  - stone_causeway.png
  - elemental_brazier.png
  - firebreak_trench.png
  - ancient_armory.png

Uses exterior flood-fill to strip ONLY the outer black background while keeping
dark outlines, Forgotten Vault's interior archway, and Oil Moat's black oil pool
100% intact. Fits each onto 144x192 (2x of 72x96 tile canvas).
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798336903891_826c7230.jpg"
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
TILE_WATER = os.path.join(ROOT, "assets", "sprites", "tiles", "water_0.png")

CANVAS_W, CANVAS_H = 144, 192
CW, RH = 336, 378  # 1344/4, 756/2

# Exact crops excluding text labels (top label bleed ends at y=8 in row 1)
SPECS = {
    "grand_exchange":    {"box": (0, 20, CW, 322),                 "max_w": 120, "max_h": 128, "base_y": 146, "bg": "field", "thresh": 14},
    "forgotten_vault":   {"box": (CW, 55, CW * 2, 318),            "max_w": 116, "max_h": 120, "base_y": 145, "bg": "field", "thresh": 14},
    "oil_moat":          {"box": (CW * 2, 110, CW * 3, 320),       "max_w": 122, "max_h": 108, "base_y": 144, "bg": "field", "thresh": 14},
    "market":            {"box": (CW * 3, 88, CW * 4, 320),        "max_w": 118, "max_h": 114, "base_y": 144, "bg": "field", "thresh": 14},
    "stone_causeway":    {"box": (0, RH + 60, CW, RH + 276),       "max_w": 134, "max_h": 108, "base_y": 146, "bg": "water", "thresh": 14},
    "elemental_brazier": {"box": (CW, RH + 32, CW * 2, RH + 278),  "max_w": 116, "max_h": 126, "base_y": 146, "bg": "field", "thresh": 14, "halo": "fire"},
    "firebreak_trench":  {"box": (CW * 2, RH + 78, CW * 3, RH + 278), "max_w": 124, "max_h": 106, "base_y": 145, "bg": "field", "thresh": 14},
    "ancient_armory":    {"box": (CW * 3, RH + 26, CW * 4, RH + 278), "max_w": 120, "max_h": 128, "base_y": 146, "bg": "field", "thresh": 14, "halo": "cyan"},
}


def remove_black_bg(im: Image.Image, thresh: int = 14, halo: str = "") -> Image.Image:
    """Flood-fill exterior near-black pixels to transparent, preserving dark sprite interiors."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(x, y):
        r, g, b, a = px[x, y]
        if max(r, g, b) <= thresh:
            return True
        # Remove soft dark radial glow halos on black JPEG bg only in the upper flame/crystal zone
        if halo == "fire" and y < int(h * 0.56):
            if r < 95 and g < 36 and b < 24 and (r - g) >= 0:
                return True
        elif halo == "cyan" and y < int(h * 0.62):
            if r < 28 and g < 55 and b < 95 and b >= r:
                return True
        return False

    visited = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(x, y):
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
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_bg(nx, ny):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Clear single-pixel near-black JPEG compression halo bordering transparency
    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lim = thresh + 10
            is_edge_halo = max(r, g, b) <= lim
            if not is_edge_halo and halo == "fire" and y < int(h * 0.56):
                is_edge_halo = (r < 110 and g < 45 and b < 28)
            elif not is_edge_halo and halo == "cyan" and y < int(h * 0.62):
                is_edge_halo = (r < 35 and g < 65 and b < 110)
            if is_edge_halo:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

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

    for name, cfg in SPECS.items():
        sub = full.crop(cfg["box"])
        cleaned = remove_black_bg(sub, cfg["thresh"], cfg.get("halo", ""))
        final = fit_to_tile_canvas(cleaned, cfg["max_w"], cfg["max_h"], cfg["base_y"])
        out_path = os.path.join(OUT_STRUCT, f"{name}.png")
        final.save(out_path)
        results[name] = final
        print(f"Saved {name:18s} -> bbox={final.getbbox()}")

    # QA Preview: 4x2 grid placed on real field_0 / water_0 tiles
    bg = (43, 42, 56, 255)
    field_2x = Image.open(TILE_FIELD).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    water_2x = Image.open(TILE_WATER).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    names = list(SPECS.keys())
    qa = Image.new("RGBA", (4 * (CANVAS_W + 12) + 12, 2 * (CANVAS_H + 12) + 12), bg)
    for i, name in enumerate(names):
        col = i % 4
        row = i // 4
        x = 12 + col * (CANVAS_W + 12)
        y = 12 + row * (CANVAS_H + 12)
        tile_im = water_2x if SPECS[name]["bg"] == "water" else field_2x
        qa.alpha_composite(tile_im, (x, y))
        qa.alpha_composite(results[name], (x, y))
    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_structures_batch3_preview.png")
    qa.save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
