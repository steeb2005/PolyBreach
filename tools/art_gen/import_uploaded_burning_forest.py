"""
Extracts burning_forest_0.png (TILE 1) and burning_forest_1.png (TILE 2) from
the user-uploaded transparent PNG onto exact 72x96 (W=72, H=36, D=20, PAD=40)
tile canvases aligned pixel-for-pixel with field_0.png and forest_0.png.

Also writes tools/art_gen/new_burning_forest_preview.png showing both frames
side-by-side plus seated inside a forest/field/ash isometric neighborhood.
"""
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798347369264_837b0e47.png"
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

W, H, D, PAD = 72, 36, 20, 40
CANVAS_H = PAD + H + D  # 96
TARGET_BOTTOM_Y = 94    # Matches field_0.png and forest_0.png bottom opaque row

# Verified exact solid-block bounds in each half (672 px wide):
# x = 42..629 (width 588 px), bottom vertex y = 681
BLOCK_X0 = 42
BLOCK_X1 = 630  # exclusive -> 588 px wide
BLOCK_BOT_Y = 681


def extract_tile(half: Image.Image) -> Image.Image:
    # Crop horizontal span to exact soil-block width, keeping full headroom down to bottom vertex
    crop = half.crop((BLOCK_X0, 0, BLOCK_X1, BLOCK_BOT_Y + 1))
    scale = float(W) / float(crop.width)
    nh = int(round(crop.height * scale))
    resized = crop.resize((W, nh), Image.LANCZOS)

    # Crisp pixel-art alpha threshold while keeping glowing ember sparks readable
    rp = resized.load()
    for y in range(nh):
        for x in range(W):
            r, g, b, a = rp[x, y]
            if a >= 90:
                rp[x, y] = (r, g, b, 255)
            elif a >= 40 and r > 180 and g > 60 and b < 110:
                # Preserve delicate tiny flying ember dots
                rp[x, y] = (r, g, b, 255)
            else:
                rp[x, y] = (0, 0, 0, 0)

    # Align bottom opaque pixel to TARGET_BOTTOM_Y (94), matching field_0 & forest_0
    bot_y = max(y for y in range(nh) for x in range(W) if rp[x, y][3] == 255)
    paste_y = TARGET_BOTTOM_Y - bot_y

    out = Image.new("RGBA", (W, CANVAS_H), (0, 0, 0, 0))
    # Guard against any pixel going above y=0
    if paste_y < 0:
        resized = resized.crop((0, -paste_y, W, nh))
        paste_y = 0
    out.alpha_composite(resized, (0, paste_y))
    return out


def main():
    full = Image.open(SRC).convert("RGBA")
    hw = full.width // 2
    tiles = []

    for i in range(2):
        half = full.crop((i * hw, 0, (i + 1) * hw, 690))
        out = extract_tile(half)
        out_path = os.path.join(OUT_TILES, f"burning_forest_{i}.png")
        out.save(out_path)
        tiles.append(out)
        # Verify alignment
        opx = out.load()
        ys_x0 = [y for y in range(CANVAS_H) if opx[0, y][3] == 255]
        bot = max(y for y in range(CANVAS_H) for x in range(W) if opx[x, y][3] == 255)
        print(f"Saved burning_forest_{i}.png bbox={out.getbbox()} x0_y={min(ys_x0)}..{max(ys_x0)} bot={bot}")

    # Build QA preview
    bg = (43, 42, 56, 255)
    field = Image.open(os.path.join(OUT_TILES, "field_0.png")).convert("RGBA")
    forest = Image.open(os.path.join(OUT_TILES, "forest_0.png")).convert("RGBA")
    ash = Image.open(os.path.join(OUT_TILES, "ash_0.png")).convert("RGBA")

    qa = Image.new("RGBA", (380, 210), bg)
    # Top row: isolated Tile 1 & Tile 2
    qa.alpha_composite(tiles[0], (20, -4))
    qa.alpha_composite(tiles[1], (108, -4))

    # Mini 3x3 patches for Frame 0 and Frame 1 bordered by forest/field/ash
    for p_idx, btile in enumerate(tiles):
        grid = [
            [forest, forest, field],
            [forest, btile,  ash],
            [field,  ash,    field],
        ]
        ox = 72 + p_idx * 176
        oy = 80
        for s in range(5):
            for r in range(3):
                c = s - r
                if 0 <= c < 3:
                    x = ox + (c - r) * (W // 2)
                    y = oy + (c + r) * (H // 2)
                    qa.alpha_composite(grid[r][c], (x, y))

    # Check if frame 0 peeking behind frame 1 would look bad (debug info)
    diff_0_over_1 = 0
    p0, p1 = tiles[0].load(), tiles[1].load()
    for y in range(CANVAS_H):
        for x in range(W):
            if p0[x, y][3] == 255 and p1[x, y][3] == 0:
                diff_0_over_1 += 1
    print(f"Pixels opaque in frame 0 but transparent in frame 1: {diff_0_over_1}")

    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_burning_forest_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
