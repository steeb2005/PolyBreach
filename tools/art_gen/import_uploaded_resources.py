"""
Extracts the 5 separate resource icons from row 1 of the uploaded resource sheet
(JPEG on solid black background) and arranges them onto 144x192 (2x of 72x96)
transparent tile overlays matching row 2's exact in-tile placement.

Generates tools/art_gen/new_resources_preview.png showing all 6 combinations:
  fish (water), animal (field), animal (forest), fruit (field), crop (field), ore (mountain)
"""
import os
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798337798015_9ddfc500.jpg"
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

CANVAS_W, CANVAS_H = 144, 192

# Padded row-1 bounding boxes around the 5 icons (well above text labels at y ~ 260)
BOXES = {
    "fish":   (195, 150, 355, 236),
    "animal": (420, 128, 520, 248),
    "fruit":  (584, 144, 760, 244),
    "crop":   (822, 128, 938, 248),
    "ore":    (998, 138, 1140, 246),
}


def remove_black_bg(im: Image.Image, thresh: int = 18) -> Image.Image:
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

    # Defringe single-pixel near-black JPEG compression halo bordering transparency
    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if max(r, g, b) <= thresh + 12:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

    return rgba


def trim_and_scale(im: Image.Image, target_w: int, target_h: int) -> Image.Image:
    bbox = im.getbbox()
    if not bbox:
        return Image.new("RGBA", (1, 1), (0, 0, 0, 0))
    crop = im.crop(bbox)
    cw, ch = crop.size
    scale = min(float(target_w) / float(cw), float(target_h) / float(ch))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    res = crop.resize((nw, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
    return res


def paste_centered(canvas: Image.Image, sprite: Image.Image, cx: int, cy: int):
    canvas.alpha_composite(sprite, (cx - sprite.width // 2, cy - sprite.height // 2))


def main():
    full = Image.open(SRC).convert("RGBA")
    icons = {name: remove_black_bg(full.crop(box), 18) for name, box in BOXES.items()}

    # 1. FISH — crisp pair of blue fish swimming on water surface diamond
    fish_c = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    fish_s = trim_and_scale(icons["fish"], 66, 36)
    paste_centered(fish_c, fish_s, 72, 114)
    fish_c.save(os.path.join(OUT_TILES, "resource_fish.png"))

    # 2. ANIMAL — brown pixel deer standing in foreground center (works cleanly on BOTH field & forest!)
    animal_c = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    animal_s = trim_and_scale(icons["animal"], 38, 46)
    animal_c.alpha_composite(animal_s, (72 - animal_s.width // 2, 139 - animal_s.height))
    animal_c.save(os.path.join(OUT_TILES, "resource_animal.png"))

    # 3. FRUIT — lush cluster of red-berry bushes across the field diamond
    fruit_c = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    # Clear any stray interior black between the 3 bushes first
    fp = icons["fruit"].load()
    fw, fh = icons["fruit"].size
    for y in range(fh):
        for x in range(fw):
            r, g, b, a = fp[x, y]
            if a > 0 and max(r, g, b) <= 22:
                fp[x, y] = (0, 0, 0, 0)
    fruit_s = trim_and_scale(icons["fruit"], 86, 48)
    paste_centered(fruit_c, fruit_s, 72, 116)
    fruit_c.save(os.path.join(OUT_TILES, "resource_fruit.png"))

    # 4. CROP — lush golden wheat field (4 staggered sheaves filling the diamond like row 2!)
    crop_c = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    sheaf_sm = trim_and_scale(icons["crop"], 42, 42)
    sheaf_md = trim_and_scale(icons["crop"], 46, 46)
    # Back-to-front painter order inside the isometric diamond (center=(72, 116))
    for sx, sy, sh in [
        (72, 98, sheaf_sm),    # north sheaf
        (46, 112, sheaf_sm),   # west sheaf
        (98, 112, sheaf_sm),   # east sheaf
        (72, 126, sheaf_md),   # south sheaf
    ]:
        paste_centered(crop_c, sh, sx, sy)
    crop_c.save(os.path.join(OUT_TILES, "resource_crop.png"))

    # 5. ORE — bright golden ore nuggets nestled at the front rocky base of the mountain
    ore_c = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    ore_s = trim_and_scale(icons["ore"], 56, 38)
    paste_centered(ore_c, ore_s, 72, 129)
    ore_c.save(os.path.join(OUT_TILES, "resource_ore.png"))

    print("Saved all 5 resource overlays into assets/sprites/tiles/ (144x192 RGBA)")

    # Build QA Preview showing ALL 6 in-tile combinations from Row 2!
    combos = [
        ("water_0.png",    fish_c),
        ("field_0.png",    animal_c),
        ("forest_0.png",   animal_c),
        ("field_0.png",    fruit_c),
        ("field_0.png",    crop_c),
        ("mountain_0.png", ore_c),
    ]
    bg = (43, 42, 56, 255)
    qa = Image.new("RGBA", (len(combos) * (CANVAS_W + 8) + 16, CANVAS_H + 24), bg)
    for i, (tname, overlay) in enumerate(combos):
        tile = Image.open(os.path.join(OUT_TILES, tname)).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
        x = 8 + i * (CANVAS_W + 8)
        qa.alpha_composite(tile, (x, 12))
        qa.alpha_composite(overlay, (x, 12))
    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_resources_preview.png")
    qa.save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
