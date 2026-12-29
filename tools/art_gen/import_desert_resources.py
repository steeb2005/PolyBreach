"""Import & align the 3 desert natural resource overlays to 144x192 PNGs.

Outputs:
  assets/sprites/tiles/resource_date_palm.png
  assets/sprites/tiles/resource_spice.png
  assets/sprites/tiles/resource_camel.png
  temp/art_previews/desert_resources_preview.png
"""
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TILES_DIR = os.path.join(ROOT, "assets", "sprites", "tiles")
PREVIEW_DIR = os.path.join(ROOT, "temp", "art_previews")
ART_DIR = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523"

SPECS = [
    (
        os.path.join(ART_DIR, "dates_cactus_figs_sprite_1798551704184.jpg"),
        "resource_date_palm.png",
        84,  # compact inside tile diamond like resource_fruit
        62,
        140,
        True, # also strip enclosed white gaps between fronds/pads
    ),
    (
        os.path.join(ART_DIR, "spice_patch_saffron_sprite_1798551686196.jpg"),
        "resource_spice.png",
        90,
        66,
        146,
        True, # clear center white diamond trapped between the 4 tufts!
    ),
    (
        os.path.join(ART_DIR, "desert_dromedary_camel_sprite_1798551687620.jpg"),
        "resource_camel.png",
        50,
        50,
        140,
        False, # keep eye gleam intact
    ),
]


def remove_white_bg_floodfill(im: Image.Image, thresh: int = 230, strip_enclosed: bool = False) -> Image.Image:
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(x: int, y: int) -> bool:
        r, g, b, _ = px[x, y]
        return r >= thresh and g >= thresh and b >= thresh and (max(r, g, b) - min(r, g, b)) <= 24

    visited = bytearray(w * h)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            idx = y * w + x
            if not visited[idx] and is_bg(x, y):
                visited[idx] = 1
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            idx = y * w + x
            if not visited[idx] and is_bg(x, y):
                visited[idx] = 1
                q.append((x, y))

    while q:
        cx, cy = q.popleft()
        px[cx, cy] = (0, 0, 0, 0)
        for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx] and is_bg(nx, ny):
                    visited[idx] = 1
                    q.append((nx, ny))

    if strip_enclosed:
        for y in range(h):
            for x in range(w):
                if px[x, y][3] > 0 and is_bg(x, y):
                    px[x, y] = (0, 0, 0, 0)
    return rgba


def fit_on_canvas(src: Image.Image, max_w: int, max_h: int, bot_y: int) -> Image.Image:
    bbox = src.getbbox()
    if not bbox:
        raise ValueError("Empty sprite after background removal!")
    cropped = src.crop(bbox)
    cw, ch = cropped.size
    scale = min(float(max_w) / cw, float(max_h) / ch)
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))

    resized = cropped.resize((nw, nh), Image.LANCZOS)
    rp = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 120 else 0)

    # Darken pale fringe pixels adjacent to transparency
    # (avoid white JPEG halos on dark or sandy tiles)
    out = Image.new("RGBA", (144, 192), (0, 0, 0, 0))
    px_x = (144 - nw) // 2
    px_y = bot_y - nh
    out.alpha_composite(resized, (px_x, px_y))
    return out


def main() -> None:
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    saved = {}
    for src_path, out_name, mw, mh, bot_y, strip_enclosed in SPECS:
        raw = Image.open(src_path)
        clean = remove_white_bg_floodfill(raw, strip_enclosed=strip_enclosed)
        final = fit_on_canvas(clean, mw, mh, bot_y)
        out_path = os.path.join(TILES_DIR, out_name)
        final.save(out_path, format="PNG")
        saved[out_name] = final
        print(f"Saved {out_name}: bbox={final.getbbox()}")

    # Build side-by-side QA sheet against desert tiles + forest reference resources
    bg = (36, 32, 46, 255)
    tiles = [
        ("fruit (ref)", "field_0.png", Image.open(os.path.join(TILES_DIR, "resource_fruit.png")).convert("RGBA")),
        ("crop (ref)", "field_0.png", Image.open(os.path.join(TILES_DIR, "resource_crop.png")).convert("RGBA")),
        ("animal (ref)", "field_0.png", Image.open(os.path.join(TILES_DIR, "resource_animal.png")).convert("RGBA")),
        ("date_palm", "desert_3.png", saved["resource_date_palm.png"]),
        ("spice", "desert_3.png", saved["resource_spice.png"]),
        ("camel", "desert_3.png", saved["resource_camel.png"]),
        ("date_palm+oasis", "desert_forest_0.png", saved["resource_date_palm.png"]),
        ("camel+oasis", "desert_forest_0.png", saved["resource_camel.png"]),
        ("ore+mesa", "desert_mountain_0.png", Image.open(os.path.join(TILES_DIR, "resource_ore.png")).convert("RGBA")),
    ]
    cols, cw, ch = 3, 96, 118
    rows = 3
    sheet = Image.new("RGBA", (cols * cw + 20, rows * ch + 20), bg)
    draw = ImageDraw.Draw(sheet)
    for idx, (lbl, t_name, res_im) in enumerate(tiles):
        r, c = idx // cols, idx % cols
        ox, oy = 10 + c * cw + 12, 10 + r * ch + 4
        t_im = Image.open(os.path.join(TILES_DIR, t_name)).convert("RGBA")
        # Draw tile scaled 1x (72x96) and overlay resource scaled to (72x96)
        sheet.alpha_composite(t_im, (ox, oy))
        sheet.alpha_composite(res_im.resize((72, 96), Image.NEAREST), (ox, oy))
        draw.text((ox + 2, oy + 98), lbl, fill=(240, 225, 190, 255))

    prev_path = os.path.join(PREVIEW_DIR, "desert_resources_preview.png")
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(prev_path, format="PNG")
    print(f"Saved preview -> {prev_path}")


if __name__ == "__main__":
    main()
