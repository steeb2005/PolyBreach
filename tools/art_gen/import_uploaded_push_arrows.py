"""
Extracts the 4 flat-on-the-ground 2:1 isometric beveled arrows from the user's
reference sheet (2000x500), recolors them to rich beveled golden-yellow with a
crisp 1px dark outline, and packs them into:
  assets/sprites/vfx/move_arrow_4dir.png (144x24, 4 equal 36x24 cells)
Ordered to match PolyBreach's grid directions:
  0 = SE (+x), 1 = SW (+y), 2 = NW (-x), 3 = NE (-y)
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_PATH = r"C:\Users\user\.gemini\antigravity\brain\3fba6ce5-6cbc-4f0c-9810-ef6bbf337e84\.user_uploaded\media_1798460491772_2b6b58c7.jpg"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "move_arrow_4dir.png")
QA_PATH = os.path.join(ROOT, "temp", "art_previews", "move_arrow_flat_qa.png")

# Source layout: 0=NW, 1=NE, 2=SE, 3=SW -> Target: 0=SE, 1=SW, 2=NW, 3=NE
SRC_FOR_DIR = [2, 3, 0, 1]
CELL_W, CELL_H = 36, 24
TARGET_W = 30
INK = (28, 20, 30, 255)


def extract_arrow_yellow(sub_rgb: Image.Image) -> Image.Image:
    # Restrict strictly to the arrow region on top of the grass (excludes brown dirt walls!)
    sub = sub_rgb.crop((180, 185, 320, 282))
    w, h = sub.size
    px = sub.load()
    mask = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    mp = mask.load()

    # Select strictly the red/pink/crimson beveled arrow pixels
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y]
            if r > 135 and (r - g) > 50 and b > 35:
                lum = (r * 0.45 + g * 0.35 + b * 0.20) / 255.0
                if lum > 0.62:
                    mp[x, y] = (255, 246, 152, 255)  # top highlight rim
                elif lum > 0.44:
                    mp[x, y] = (255, 212, 50, 255)   # bright golden top face
                else:
                    mp[x, y] = (202, 130, 18, 255)   # beveled amber side wall

    bbox = mask.getbbox()
    if not bbox:
        raise RuntimeError("No arrow pixels found in quadrant")
    crop = mask.crop(bbox)

    # Preserve exact 2:1 isometric aspect ratio while fitting inside CELL_W x CELL_H minus 1px outline
    scale = float(TARGET_W) / float(crop.width)
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    res = crop.resize((nw, nh), Image.LANCZOS)
    rp = res.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = rp[x, y]
            rp[x, y] = (r, g, b, 255 if a >= 115 else 0)

    # Place centered in 36x24 cell and add a razor-sharp 1px dark outline
    cell = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    ox = (CELL_W - nw) // 2
    oy = (CELL_H - nh) // 2
    cell.alpha_composite(res, (ox, oy))

    outlined = cell.copy()
    cp = cell.load()
    op = outlined.load()
    for y in range(CELL_H):
        for x in range(CELL_W):
            if cp[x, y][3] > 0:
                continue
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < CELL_W and 0 <= ny < CELL_H and cp[nx, ny][3] > 0:
                    op[x, y] = INK
                    break
    return outlined


def main():
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(QA_PATH), exist_ok=True)

    src = Image.open(SRC_PATH).convert("RGB")
    step = src.width // 4
    sheet = Image.new("RGBA", (CELL_W * 4, CELL_H), (0, 0, 0, 0))
    arrows = []
    for dir_idx, src_idx in enumerate(SRC_FOR_DIR):
        sub = src.crop((src_idx * step, 0, (src_idx + 1) * step, src.height))
        arrow = extract_arrow_yellow(sub)
        sheet.alpha_composite(arrow, (dir_idx * CELL_W, 0))
        arrows.append(arrow)

    sheet.save(OUT_PATH)

    # QA preview: show each flat arrow straddling the exact seam between 2 real field_0 tiles!
    field = Image.open(os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")).convert("RGBA")
    dirs = [(1, 0), (0, 1), (-1, 0), (0, -1)]
    labels = ["0: SE (+x)", "1: SW (+y)", "2: NW (-x)", "3: NE (-y)"]
    pw, ph = 128, 92
    qa = Image.new("RGBA", (pw * 4, ph), (28, 30, 38, 255))
    d = ImageDraw.Draw(qa)
    for i, (dx, dy) in enumerate(dirs):
        cell = Image.new("RGBA", (pw, ph), (28, 30, 38, 255))
        ox0, oy0 = pw // 2 - 36, 4
        # Draw 2 adjacent tiles back-to-front
        pts = [(0, 0), (dx, dy)]
        pts.sort(key=lambda t: (t[0] + t[1], t[1]))
        for gx, gy in pts:
            cell.alpha_composite(field, (ox0 + (gx - gy) * 36, oy0 + (gx + gy) * 18))
        # Exact seam midpoint between the 2 diamond centers!
        c0 = (ox0 + 36, oy0 + 58)
        c1 = (ox0 + (dx - dy) * 36 + 36, oy0 + (dx + dy) * 18 + 58)
        mid = ((c0[0] + c1[0]) // 2, (c0[1] + c1[1]) // 2)
        cell.alpha_composite(arrows[i], (mid[0] - CELL_W // 2, mid[1] - CELL_H // 2))
        d.text((6 + i * pw, 4), labels[i], fill=(240, 225, 190, 255))
        qa.alpha_composite(cell, (i * pw, 0))
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(QA_PATH)
    print(f"Saved {OUT_PATH} ({sheet.size}) and QA -> {QA_PATH}")


if __name__ == "__main__":
    main()
