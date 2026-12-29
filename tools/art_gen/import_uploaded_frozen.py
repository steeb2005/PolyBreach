"""
Imports the reusable 4-direction ice block overlay sheet into:
  - assets/sprites/vfx/unit_frozen_4dir.png (256x64 RGBA; 4 frames of 64x64: SW, SE, NW, NE)
Outer dark-blue crystal outlines stay crisp/opaque while the interior icy faces are
semi-translucent so any unit or mob underneath remains clearly readable inside the ice block.
Saves QA preview to temp/art_previews/unit_frozen_preview.png.
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = r"C:\Users\user\.gemini\antigravity\brain\64270d5c-dde4-4185-af5a-47df6d7fc523\.user_uploaded\media_1798500858014_f7637f58.png"
OUT_PATH = os.path.join(ROOT, "assets", "sprites", "vfx", "unit_frozen_4dir.png")
PREVIEW_OUT = os.path.join(ROOT, "temp", "art_previews", "unit_frozen_preview.png")

FRAME_W, FRAME_H = 64, 64
MAX_W, MAX_H = 54, 58
FOOT_Y = 60


def apply_ice_translucency(frame: Image.Image) -> Image.Image:
    """Keep crisp outer crystal outlines/highlights sharp while making flat icy interior translucent."""
    arr = np.array(frame).copy()
    h, w, _ = arr.shape
    opaque = arr[:, :, 3] > 0

    # Detect outer 1-2px perimeter outline
    border = np.zeros((h, w), dtype=bool)
    for y in range(h):
        for x in range(w):
            if not opaque[y, x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if nx < 0 or nx >= w or ny < 0 or ny >= h or not opaque[ny, nx]:
                    border[y, x] = True
                    break

    for y in range(h):
        for x in range(w):
            if not opaque[y, x]:
                continue
            r, g, b, _a = int(arr[y, x, 0]), int(arr[y, x, 1]), int(arr[y, x, 2]), int(arr[y, x, 3])
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            if border[y, x] or lum < 110:
                # Crisp dark-blue outer outline stays strong
                arr[y, x, 3] = 240
            elif lum > 225:
                # Bright specular facet ridges stay prominent
                arr[y, x, 3] = 175
            else:
                # Soft translucent crystal body so encased unit reads clearly!
                arr[y, x, 3] = 128

    return Image.fromarray(arr, "RGBA")


def main() -> None:
    src = Image.open(SRC).convert("RGBA")
    fw_src = src.width // 4
    fh_src = src.height

    crops = []
    for i in range(4):
        cell = src.crop((i * fw_src, 0, (i + 1) * fw_src, fh_src))
        bb = cell.getbbox()
        crops.append(cell.crop(bb))

    max_cw = max(c.width for c in crops)
    max_ch = max(c.height for c in crops)
    scale = min(float(MAX_W) / float(max_cw), float(MAX_H) / float(max_ch))

    strip = Image.new("RGBA", (FRAME_W * 4, FRAME_H), (0, 0, 0, 0))
    for i, c in enumerate(crops):
        nw = max(1, int(round(c.width * scale)))
        nh = max(1, int(round(c.height * scale)))
        res = c.resize((nw, nh), Image.LANCZOS)
        rp = res.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = rp[x, y]
                rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
        res = apply_ice_translucency(res)
        frame = Image.new("RGBA", (FRAME_W, FRAME_H), (0, 0, 0, 0))
        ox = (FRAME_W - nw) // 2
        oy = max(1, FOOT_Y - nh)
        frame.alpha_composite(res, (ox, oy))
        strip.alpha_composite(frame, (i * FRAME_W, 0))

    os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
    tmp_p = OUT_PATH + ".tmp"
    strip.save(tmp_p, format="PNG")
    os.replace(tmp_p, OUT_PATH)
    print(f"Saved {OUT_PATH} (scale={scale:.3f}, src max={max_cw}x{max_ch})")

    # QA preview: overlay on archer, warrior, and dire_boar (all 4 directions)
    os.makedirs(os.path.dirname(PREVIEW_OUT), exist_ok=True)
    samples = [
        ("archer", os.path.join(ROOT, "assets", "sprites", "units", "blue", "archer_4dir.png")),
        ("warrior", os.path.join(ROOT, "assets", "sprites", "units", "blue", "warrior_4dir.png")),
        ("dire_boar", os.path.join(ROOT, "assets", "sprites", "mobs", "dire_boar_4dir.png")),
    ]
    qa = Image.new("RGBA", (4 * 72 + 16, len(samples) * 72 + 16), (43, 42, 56, 255))
    for ri, (_name, p) in enumerate(samples):
        if not os.path.exists(p):
            continue
        ush = Image.open(p).convert("RGBA")
        ufw = ush.width // 4
        ufh = ush.height
        for ci in range(4):
            cell = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            ufr = ush.crop((ci * ufw, 0, (ci + 1) * ufw, ufh)).resize((64, 64), Image.NEAREST)
            cell.alpha_composite(ufr)
            ifr = strip.crop((ci * 64, 0, (ci + 1) * 64, 64))
            cell.alpha_composite(ifr)
            qa.alpha_composite(cell, (12 + ci * 72, 12 + ri * 72))
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(PREVIEW_OUT, format="PNG")
    print(f"Saved QA preview -> {PREVIEW_OUT}")


if __name__ == "__main__":
    main()
