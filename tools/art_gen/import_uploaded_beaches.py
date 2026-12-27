"""
Extracts all 4 directional isometric Beach Coast tiles (transparent RGBA) onto
exact 72x96 (W=72, H=36, D=20, PAD=40) tile canvases:
  - beach_0.png = South-East Coast (water faces grid +x)
  - beach_1.png = South-West Coast (water faces grid +y)
  - beach_2.png = North-West Coast (water faces grid -x)
  - beach_3.png = North-East Coast (water faces grid -y)

Writes tools/art_gen/new_beaches_preview.png showing all 4 coasts bordering water_0.
"""
import os
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798338932728_e378ba0a.png"
OUT_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")

W, H, D, PAD = 72, 36, 20, 40


def main():
    full = Image.open(SRC).convert("RGBA")
    fw, fh = full.size
    cw = fw // 4
    results = []

    for i in range(4):
        sub = full.crop((i * cw, 250, (i + 1) * cw, 515))
        # Crisp alpha cleanup
        sp = sub.load()
        for y in range(sub.height):
            for x in range(sub.width):
                r, g, b, a = sp[x, y]
                sp[x, y] = (r, g, b, 255) if a >= 110 else (0, 0, 0, 0)
        bbox = sub.getbbox()
        crop = sub.crop(bbox)
        # Scale exact width to W=72 (keep aspect ratio so the 2:1 diamond & D=20 match field_0!)
        scale = float(W) / float(crop.width)
        nw = W
        nh = int(round(crop.height * scale))
        resized = crop.resize((nw, nh), Image.LANCZOS)
        rp = resized.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = rp[x, y]
                rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
        out = Image.new("RGBA", (W, PAD + H + D), (0, 0, 0, 0))
        out.alpha_composite(resized, (0, PAD)) # Lock top vertex flush to PAD=40 like field_0 & water_0!
        out_path = os.path.join(OUT_TILES, f"beach_{i}.png")
        out.save(out_path)
        results.append(out)
        print(f"Saved beach_{i}.png (bbox={out.getbbox()})")

    # Build QA preview: 4 individual coasts + a 3x3 island ringed by water_0!
    bg = (43, 42, 56, 255)
    water = Image.open(os.path.join(OUT_TILES, "water_0.png")).convert("RGBA")
    field = Image.open(os.path.join(OUT_TILES, "field_0.png")).convert("RGBA")
    qa = Image.new("RGBA", (360, 260), bg)
    for i, b in enumerate(results):
        qa.alpha_composite(b, (18 + i * 82, 0))

    # 3x3 coastal island test: each beach tile faces OUTWARD toward adjacent water_0
    # Grid (c, r): (-x)=NW (top-left), (+x)=SE (bot-right), (-y)=NE (top-right), (+y)=SW (bot-left)
    # Wait: in a 3x3 diamond, center=(1,1) field; (1,0)=NE -> beach_3, (2,1)=SE -> beach_0, (1,2)=SW -> beach_1, (0,1)=NW -> beach_2
    # Add outer water ring visually with a 3x3 cross
    island = [
        [water,      results[3], water],
        [results[2], field,      results[0]],
        [water,      results[1], water],
    ]
    ox, oy = 144, 108
    for s in range(5):
        for r in range(3):
            c = s - r
            if 0 <= c < 3:
                x = ox + (c - r) * (W // 2)
                y = oy + (c + r) * (H // 2)
                qa.alpha_composite(island[r][c], (x, y))

    qa_path = os.path.join(ROOT, "tools", "art_gen", "new_beaches_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_path)
    print(f"Saved QA preview -> {qa_path}")


if __name__ == "__main__":
    main()
