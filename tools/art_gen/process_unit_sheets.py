"""
Post-processes the Warrior 6x12 reference sheet and all 8 generated 2x2 4-direction
unit sheets into crisp transparent RGBA sprites for all 4 factions (blue, red, amber, teal).

Outputs into assets/sprites/units/<faction>/:
  - warrior_sheet.png   (6x12 animated sheet: 63x56 per frame, 378x672 total)
  - <unit>_4dir.png     (4-column horizontal strip [SW, SE, NW, NE], 64x64 or 72x72 per cell)
  - <unit>_front.png    (SW frame thumbnail for UI/MainMenu)
  - <unit>_back.png     (NW frame thumbnail)
Also creates tools/art_gen/units_showcase.png for visual QA!
"""
import colorsys
import glob
import os
from collections import deque
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TEMP_DIR = os.path.join(ROOT, "temp")
OUT_UNITS = os.path.join(ROOT, "assets", "sprites", "units")
ARTIFACT_DIR = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f"

FACTIONS = {
    "blue": None,       # original royal blue
    "red": 0.012,       # crimson red hue (0..1)
    "amber": 0.105,     # imperial gold/amber hue
    "teal": 0.465,      # emerald-teal hue
}

# Target character heights on 64x64 (or 72x72 for titan) canvas to match 72x36 isometric tiles
UNIT_SPECS = {
    "scout":     {"canvas": 64, "target_h": 48},
    "rider":     {"canvas": 68, "target_h": 58},
    "archer":    {"canvas": 64, "target_h": 50},
    "defender":  {"canvas": 64, "target_h": 52},
    "swordsman": {"canvas": 64, "target_h": 52},
    "mortar":    {"canvas": 68, "target_h": 56},
    "mystic":    {"canvas": 64, "target_h": 54},
    "titan":     {"canvas": 76, "target_h": 66},
}


def find_latest_gen(unit_id: str) -> str:
    # Prefer temp/gen_<unit>.png if copied, else latest artifact matching *<unit>*
    for pat in [
        os.path.join(TEMP_DIR, f"gen_{unit_id}.*"),
        os.path.join(ARTIFACT_DIR, f"gen_{unit_id}_*.*"),
        os.path.join(ARTIFACT_DIR, f"*{unit_id}*.*"),
    ]:
        matches = sorted(glob.glob(pat))
        if matches:
            return matches[-1]
    return ""


def remove_white_bg(im: Image.Image) -> Image.Image:
    """Flood-fill exterior near-white background to alpha=0, preserving interior whites."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg_candidate(r, g, b, a):
        if a < 16:
            return True
        mx, mn = max(r, g, b), min(r, g, b)
        return mn > 222 and (mx - mn) < 30

    visited = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg_candidate(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg_candidate(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_bg_candidate(*px[nx, ny]):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # One gentle defringe pass for JPEG anti-aliased light halo pixels directly bordering alpha=0
    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            mx, mn = max(r, g, b), min(r, g, b)
            lum = (r * 299 + g * 587 + b * 114) // 1000
            if lum > 195 and (mx - mn) < 32:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clear.append((x, y))
    for x, y in to_clear:
        px[x, y] = (0, 0, 0, 0)

    return rgba


def recolor_faction(im: Image.Image, target_hue) -> Image.Image:
    """Surgically shift royal-blue faction pixels (Hue 200-255 deg, Sat >= 0.28) to faction hue."""
    if target_hue is None:
        return im.copy()
    out = im.copy().convert("RGBA")
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 16:
                continue
            hh, ss, vv = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            deg = hh * 360.0
            if 200.0 <= deg <= 258.0 and ss >= 0.28 and vv >= 0.16:
                # Keep cyan orb highlights untouched (< 200 deg) and armor grays untouched (sat < 0.28)
                new_h = target_hue
                new_s = min(1.0, ss * (1.05 if target_hue < 0.05 else 0.96))
                new_v = min(1.0, vv * (1.08 if target_hue == 0.105 else 1.0))
                nr, ng, nb = colorsys.hsv_to_rgb(new_h, new_s, new_v)
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    return out


def fit_to_cell(sprite: Image.Image, canvas_size: int, target_h: int) -> Image.Image:
    bbox = sprite.getbbox()
    if not bbox:
        return Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    crop = sprite.crop(bbox)
    cw, ch = crop.size
    scale = min(float(target_h) / float(max(ch, 1)), float(canvas_size - 4) / float(max(cw, 1)))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = crop.resize((nw, nh), Image.LANCZOS)
    # Sharpen alpha channel so pixel silhouette stays crisp (no mushy semi-transparent fog)
    rp = resized.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
    cell = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    ox = (canvas_size - nw) // 2
    oy = canvas_size - 3 - nh
    cell.alpha_composite(resized, (ox, max(0, oy)))
    return cell


def process_warrior():
    src = os.path.join(TEMP_DIR, "warrior_reference_sheet.png")
    if not os.path.exists(src):
        print("ERROR: Missing warrior_reference_sheet.png")
        return None
    full = Image.open(src).convert("RGBA")
    # Downscale 756x1344 -> exact 0.5x = 378x672 (63x56 per frame, crisp pixel art!)
    half = full.resize((full.width // 2, full.height // 2), Image.NEAREST)
    # Also build 4-dir idle strip (64x64 x 4) and front/back thumbnails
    fw, fh = 126, 112
    dirs_base = []
    for row_idx in range(4):
        cell = full.crop((0, row_idx * fh, fw, (row_idx + 1) * fh))
        dirs_base.append(fit_to_cell(cell, 64, 50))
    strip = Image.new("RGBA", (64 * 4, 64), (0, 0, 0, 0))
    for i, d_im in enumerate(dirs_base):
        strip.alpha_composite(d_im, (i * 64, 0))

    for fname, hue in FACTIONS.items():
        fdir = os.path.join(OUT_UNITS, fname)
        os.makedirs(fdir, exist_ok=True)
        recolor_faction(half, hue).save(os.path.join(fdir, "warrior_sheet.png"))
        r_strip = recolor_faction(strip, hue)
        r_strip.save(os.path.join(fdir, "warrior_4dir.png"))
        r_strip.crop((0, 0, 64, 64)).save(os.path.join(fdir, "warrior_front.png"))
        r_strip.crop((128, 0, 192, 64)).save(os.path.join(fdir, "warrior_back.png"))
    print("Processed warrior (6x12 animated sheet + 4dir) for all 4 factions")
    return strip


def process_generated_unit(unit_id: str, spec: dict):
    src = find_latest_gen(unit_id)
    if not src:
        print(f"MISSING generated image for {unit_id}")
        return None
    raw = Image.open(src).convert("RGBA")
    w, h = raw.size
    hw, hh = w // 2, h // 2
    quads = [
        raw.crop((0, 0, hw, hh)),      # SW (Front-Left)
        raw.crop((hw, 0, w, hh)),      # SE (Front-Right)
        raw.crop((0, hh, hw, h)),      # NW (Back-Left)
        raw.crop((hw, hh, w, h)),      # NE (Back-Right)
    ]
    cs = spec["canvas"]
    th = spec["target_h"]
    strip = Image.new("RGBA", (cs * 4, cs), (0, 0, 0, 0))
    for i, q in enumerate(quads):
        cleaned = remove_white_bg(q)
        fitted = fit_to_cell(cleaned, cs, th)
        strip.alpha_composite(fitted, (i * cs, 0))

    for fname, hue in FACTIONS.items():
        fdir = os.path.join(OUT_UNITS, fname)
        os.makedirs(fdir, exist_ok=True)
        r_strip = recolor_faction(strip, hue)
        r_strip.save(os.path.join(fdir, f"{unit_id}_4dir.png"))
        r_strip.crop((0, 0, cs, cs)).save(os.path.join(fdir, f"{unit_id}_front.png"))
        r_strip.crop((cs * 2, 0, cs * 3, cs)).save(os.path.join(fdir, f"{unit_id}_back.png"))

    print(f"Processed {unit_id} from {os.path.basename(src)} ({cs}x{cs} x 4 dirs x 4 factions)")
    return strip


def build_showcase():
    # Create visual QA contact sheet showing all 9 classes (4 dirs blue + 4 factions front row)
    bg = (43, 42, 56, 255)
    all_units = ["warrior", "scout", "rider", "archer", "defender", "swordsman", "mortar", "mystic", "titan"]
    sheet = Image.new("RGBA", (620, len(all_units) * 76 + 16), bg)
    for row, uid in enumerate(all_units):
        y = 8 + row * 76
        # Blue 4-dir strip
        p4 = os.path.join(OUT_UNITS, "blue", f"{uid}_4dir.png")
        if os.path.exists(p4):
            s4 = Image.open(p4).convert("RGBA")
            sheet.alpha_composite(s4, (8, y + (72 - s4.height) // 2))
        # Red, Amber, Teal front previews on right
        for fi, fn in enumerate(("red", "amber", "teal")):
            pf = os.path.join(OUT_UNITS, fn, f"{uid}_front.png")
            if os.path.exists(pf):
                sf = Image.open(pf).convert("RGBA")
                sheet.alpha_composite(sf, (340 + fi * 82, y + (72 - sf.height) // 2))
    out_qa = os.path.join(ROOT, "tools", "art_gen", "units_showcase.png")
    sheet.save(out_qa)
    print(f"Saved visual QA sheet: {out_qa}")


def main():
    process_warrior()
    for uid, spec in UNIT_SPECS.items():
        process_generated_unit(uid, spec)
    build_showcase()


if __name__ == "__main__":
    main()
