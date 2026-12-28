"""
Imports the uploaded Skirmisher's Sigil emerald diamond relic into:
  - assets/sprites/relics/skirmishers_sigil.png (40x40 RGBA)
  - assets/sprites/structures/ancient_armory_skirmishers_sigil.png (144x192 RGBA)
Also saves a QA preview into temp/art_previews/skirmishers_sigil_preview.png.
"""
import os
import colorsys
from PIL import Image
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_PATH = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798463574186_06538e6a.png"
OUT_RELIC = os.path.join(ROOT, "assets", "sprites", "relics", "skirmishers_sigil.png")
OUT_ARMORY = os.path.join(ROOT, "assets", "sprites", "structures", "ancient_armory_skirmishers_sigil.png")
BASE_ARMORY = os.path.join(ROOT, "assets", "sprites", "structures", "ancient_armory_frost_sigil.png")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")
PREVIEW_OUT = os.path.join(ROOT, "temp", "art_previews", "skirmishers_sigil_preview.png")


def fit_crisp(im: Image.Image, target_w: int, target_h: int, alpha_thresh: int = 115) -> Image.Image:
    bbox = im.getbbox()
    crop = im.crop(bbox) if bbox else im
    scale = min(float(target_w) / float(crop.width), float(target_h) / float(crop.height))
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    res = crop.resize((nw, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= alpha_thresh else 0)
    return res


def recolor_pedestal_blue_to_green(armory_rgba: Image.Image) -> Image.Image:
    """Shift only the icy cyan/blue rune glow on the pedestal to emerald green."""
    arr = np.array(armory_rgba).copy()
    h, w, _ = arr.shape
    for y in range(86, 120):
        for x in range(52, 92):
            r, g, b, a = arr[y, x]
            if a == 0:
                continue
            rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
            hh, ss, vv = colorsys.rgb_to_hsv(rf, gf, bf)
            hue_deg = hh * 360.0
            # Match cyan/ice-blue glow pixels (avoid warm mossy greens and neutral grey stone)
            if 175.0 <= hue_deg <= 235.0 and ss >= 0.08 and vv >= 0.35:
                new_h = 138.0 / 360.0  # crisp emerald green matching #5ce67e
                new_s = min(1.0, ss * 1.15)
                nr, ng, nb = colorsys.hsv_to_rgb(new_h, new_s, vv)
                arr[y, x] = [int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255)), a]
    return Image.fromarray(arr, "RGBA")


def main() -> None:
    src = Image.open(SRC_PATH).convert("RGBA")

    # 1. Relic icon: 40x40 centered (matching frost_sigil.png bbox ~ 37x40)
    relic_fit = fit_crisp(src, 38, 40, alpha_thresh=110)
    relic_canvas = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
    rx = (40 - relic_fit.width) // 2
    ry = (40 - relic_fit.height) // 2
    relic_canvas.alpha_composite(relic_fit, (rx, ry))
    relic_canvas.save(OUT_RELIC, format="PNG")
    print(f"Saved {OUT_RELIC} ({relic_fit.width}x{relic_fit.height} at {rx},{ry})")

    # 2. Ancient Armory variant: replace floating frost diamond + tint pedestal glow green
    base = Image.open(BASE_ARMORY).convert("RGBA")
    arr = np.array(base).copy()

    # Clear the old floating frost diamond (rows 62..87 full center, rows 88..93 tapered tip inside blue hue)
    for y in range(60, 88):
        for x in range(56, 88):
            arr[y, x] = [0, 0, 0, 0]
    # Clear the lowest tip (y=88..93, x=66..78) only where it's the diamond (not stone deck)
    for y in range(88, 94):
        half_w = max(0, 93 - y + 1)
        for x in range(72 - half_w, 72 + half_w):
            r, g, b, a = arr[y, x]
            if a == 0:
                continue
            rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
            hh, ss, vv = colorsys.rgb_to_hsv(rf, gf, bf)
            if (170.0 <= hh * 360.0 <= 240.0 and ss >= 0.08) or vv < 0.30:
                arr[y, x] = [0, 0, 0, 0]

    armory = recolor_pedestal_blue_to_green(Image.fromarray(arr, "RGBA"))

    # Paste crisp Skirmisher's Sigil floating diamond at the exact same spot (center x=72, top y=62, 28x30)
    dia = fit_crisp(src, 29, 30, alpha_thresh=110)
    dx = 72 - dia.width // 2
    dy = 62
    armory.alpha_composite(dia, (dx, dy))
    armory.save(OUT_ARMORY, format="PNG")
    print(f"Saved {OUT_ARMORY} (diamond {dia.width}x{dia.height} at {dx},{dy})")

    # 3. QA preview sheet
    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)
    bg = (43, 42, 56, 255)
    qa = Image.new("RGBA", (420, 260), bg)

    # Top row: Relic icons at 2x
    r_frost = Image.open(os.path.join(ROOT, "assets", "sprites", "relics", "frost_sigil.png")).convert("RGBA")
    r_judg = Image.open(os.path.join(ROOT, "assets", "sprites", "relics", "judgment_crest.png")).convert("RGBA")
    for i, im in enumerate([r_frost, r_judg, relic_canvas]):
        big = im.resize((80, 80), Image.NEAREST)
        qa.alpha_composite(big, (30 + i * 120, 12))

    # Bottom row: Ancient Armory structures on field_0.png
    field = Image.open(TILE_FIELD).convert("RGBA").resize((144, 192), Image.NEAREST)
    for i, st in enumerate([base, armory]):
        comp = field.copy()
        comp.alpha_composite(st)
        crop = comp.crop((14, 52, 130, 152)).resize((174, 150), Image.NEAREST)
        qa.alpha_composite(crop, (24 + i * 196, 102))

    qa.save(PREVIEW_OUT, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_OUT}")


if __name__ == "__main__":
    main()
