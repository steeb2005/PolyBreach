"""
Extracts frames 1..7 from the user-uploaded fog-clear bursting cloud PNG into
a clean horizontal 7-frame sprite strip:
  assets/sprites/tiles/fog_clear_sheet.png  (672 x 96 = 7 frames of 96 x 96)

Also writes tools/art_gen/new_fog_clear_preview.png showing:
  fog_0 -> F1 -> F2 -> F3 -> F4 -> F5 -> F6 -> F7 over field_0.png!
"""
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798375978902_f8ff2c2f.png"
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

FRAME_W, FRAME_H = 96, 96
NUM_FRAMES = 7
SCALE = 78.0 / 336.0  # F1 cloud spans ~78px wide to fully cover the 72px tile while clearing!


def main():
    full = Image.open(SRC).convert("RGBA")
    cw, ch = full.width // 4, full.height // 2
    art_h = int(ch * 0.84)  # Excludes faint FRAME label text below each cloud

    # Vertical center of the original cloud mass in F1 (art coords)
    f1_cell = full.crop((0, 0, cw, art_h))
    f1_bb = f1_cell.getbbox()
    cloud_cy_src = (f1_bb[1] + f1_bb[3]) * 0.5

    sheet = Image.new("RGBA", (FRAME_W * NUM_FRAMES, FRAME_H), (0, 0, 0, 0))
    frames = []

    for i in range(NUM_FRAMES):
        c, r = i % 4, i // 4
        cell = full.crop((c * cw, r * ch, (c + 1) * cw, r * ch + art_h))
        nw = int(round(cw * SCALE))
        nh = int(round(art_h * SCALE))
        resized = cell.resize((nw, nh), Image.LANCZOS)

        # Keep crisp pixel-art look while letting the dissolving wisps in F6/F7 fade smoothly
        rp = resized.load()
        for y in range(nh):
            for x in range(nw):
                rr, g, b, a = rp[x, y]
                if i <= 4:
                    rp[x, y] = (rr, g, b, 255 if a >= 85 else 0)
                else:
                    # F6 & F7 keep delicate dissolving translucent pixels
                    rp[x, y] = (rr, g, b, a if a >= 30 else 0)

        frame = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
        ox = (FRAME_W - nw) // 2
        oy = int(round(FRAME_H * 0.5 - cloud_cy_src * SCALE))
        frame.alpha_composite(resized, (ox, oy))
        sheet.paste(frame, (i * FRAME_W, 0))
        frames.append(frame)

    out_path = os.path.join(OUT_TILES, "fog_clear_sheet.png")
    sheet.save(out_path)
    print(f"Saved fog_clear_sheet.png ({sheet.size[0]}x{sheet.size[1]}, {NUM_FRAMES} frames)")

    # Build QA strip: fog_0 | F1 | F2 | F3 | F4 | F5 | F6 | F7 over field_0.png
    bg = (43, 42, 56, 255)
    field = Image.open(os.path.join(OUT_TILES, "field_0.png")).convert("RGBA")
    fog0 = Image.open(os.path.join(OUT_TILES, "fog_0.png")).convert("RGBA")
    slot_w = 100
    qa = Image.new("RGBA", (slot_w * 8 + 8, 108), bg)

    # Slot 0: fog_0 alone
    qa.alpha_composite(fog0, (4 + (slot_w - 72) // 2, 6))
    # Slots 1..7: field_0 with clearing cloud frame centered slightly above diamond center
    for i, fr in enumerate(frames):
        bx = 4 + (i + 1) * slot_w
        fx = bx + (slot_w - 72) // 2
        qa.alpha_composite(field, (fx, 6))
        # Tile diamond center in field_0 is (36, 58); cloud sits around y=53 -> center frame at (36, 53)
        cx = fx + 36 - FRAME_W // 2
        cy = 6 + 53 - FRAME_H // 2
        qa.alpha_composite(fr, (cx, cy))

    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_fog_clear_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
