"""
Imports the user's 6-frame dual-flame burning sprite sheet (2000x329, black bg) into
assets/sprites/vfx/unit_burning_sheet.png (192x32, 6 equal 32x32 bottom-aligned frames)
and writes a QA preview strip to temp/art_previews/unit_burning_qa.png.
"""
import os
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC_PATH = r"C:\Users\user\.gemini\antigravity\brain\3fba6ce5-6cbc-4f0c-9810-ef6bbf337e84\.user_uploaded\media_1798456575724_c383d5f7.jpg"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "unit_burning_sheet.png")
QA_PATH = os.path.join(ROOT, "temp", "art_previews", "unit_burning_qa.png")

FRAME_X_RANGES = [
    (36, 294),
    (364, 636),
    (708, 965),
    (1035, 1292),
    (1364, 1621),
    (1707, 1964),
]
CELL = 32
TOP_Y = 44
BOT_Y = 316


def main():
    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    os.makedirs(os.path.dirname(QA_PATH), exist_ok=True)

    src = Image.open(SRC_PATH).convert("RGB")
    sheet = Image.new("RGBA", (CELL * 6, CELL), (0, 0, 0, 0))
    span_h = BOT_Y - TOP_Y
    scale = 29.0 / float(span_h)

    for i, (x0, x1) in enumerate(FRAME_X_RANGES):
        crop = src.crop((x0, TOP_Y, x1, BOT_Y)).convert("RGBA")
        cp = crop.load()
        cw, ch = crop.size
        # Remove pure black background cleanly while preserving bright orange/red/yellow flames
        for y in range(ch):
            for x in range(cw):
                r, g, b, _ = cp[x, y]
                mx = max(r, g, b)
                if mx <= 26:
                    cp[x, y] = (0, 0, 0, 0)
                elif mx <= 60 and r >= g:
                    # Slight clean edge alpha for JPEG anti-alias halo
                    cp[x, y] = (r, g, b, int(255 * (mx - 26) / 34.0))
                else:
                    cp[x, y] = (r, g, b, 255)

        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))
        res = crop.resize((nw, nh), Image.LANCZOS)
        rp = res.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = rp[x, y]
                rp[x, y] = (r, g, b, 235 if a >= 115 else 0)

        cell = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        ox = (CELL - nw) // 2
        oy = CELL - nh - 1
        cell.alpha_composite(res, (ox, oy))
        sheet.alpha_composite(cell, (i * CELL, 0))

    sheet.save(OUT_PATH)

    # QA strip over dark slate backdrop + a sample warrior unit!
    unit_p = os.path.join(ROOT, "assets", "sprites", "units", "blue", "warrior_front.png")
    unit_im = Image.open(unit_p).convert("RGBA") if os.path.exists(unit_p) else None
    qa = Image.new("RGBA", (CELL * 6, CELL + 12), (46, 56, 48, 255))
    d = ImageDraw.Draw(qa)
    for i in range(6):
        if unit_im is not None:
            u_sm = unit_im.resize((28, 28), Image.NEAREST)
            qa.alpha_composite(u_sm, (i * CELL + 2, 12))
        qa.alpha_composite(sheet.crop((i * CELL, 0, (i + 1) * CELL, CELL)), (i * CELL, 10))
        d.text((i * CELL + 4, 1), f"F{i}", fill=(240, 225, 190, 255))
    qa.resize((qa.width * 3, qa.height * 3), Image.NEAREST).save(QA_PATH)
    print(f"Saved {OUT_PATH} ({sheet.size}) and QA -> {QA_PATH}")


if __name__ == "__main__":
    main()
