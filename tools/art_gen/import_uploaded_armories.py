"""
Extracts all 6 relic-specific Ancient Armory shrine sprites from the user-uploaded
white-background JPEGs onto identical 144x192 (2x of 72x96) transparent RGBA canvases:
  - ancient_armory_ember_torch.png
  - ancient_armory_frost_sigil.png
  - ancient_armory_judgment_crest.png
  - ancient_armory_kinetic_gauntlet.png
  - ancient_armory_storm_conduit.png
  - ancient_armory_void_singularity.png
Also updates ancient_armory.png (default fallback = judgment_crest).
"""
import os
import shutil
from collections import deque
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_STRUCT = os.path.join(ROOT, "assets", "sprites", "structures")
TILE_FIELD = os.path.join(ROOT, "assets", "sprites", "tiles", "field_0.png")

SOURCES = [
    ("ember_torch",      r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798432467356_59863c85.jpg"),
    ("frost_sigil",      r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798432486021_17161b2a.jpg"),
    ("judgment_crest",   r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798432490008_a724b423.jpg"),
    ("kinetic_gauntlet", r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798432493403_ada48905.jpg"),
    ("storm_conduit",    r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798432497483_65be1b91.jpg"),
    ("void_singularity", r"C:\Users\user\.gemini\antigravity\brain\5ea93e00-99dd-4a50-a025-c76bc74ff09f\.user_uploaded\media_1798432501947_5687acdb.jpg"),
]

CANVAS_W, CANVAS_H = 144, 192
MAX_W, MAX_H, BASE_Y = 104, 114, 141


def remove_white_bg_floodfill(im_rgb: Image.Image) -> Image.Image:
    rgba = im_rgb.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(r, g, b):
        mx, mn = max(r, g, b), min(r, g, b)
        return mn > 234 and (mx - mn) < 22

    vis = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not vis[y][x] and is_bg(*px[x, y][:3]):
                vis[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not vis[y][x] and is_bg(*px[x, y][:3]):
                vis[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not vis[ny][nx] and is_bg(*px[nx, ny][:3]):
                vis[ny][nx] = True
                q.append((nx, ny))

    # Gentle edge defringe for JPEG anti-aliasing halos
    to_clr = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 255 and min(r, g, b) > 205 and (max(r, g, b) - min(r, g, b)) < 26:
                if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    to_clr.append((x, y))
    for x, y in to_clr:
        px[x, y] = (0, 0, 0, 0)
    return rgba


def main():
    saved = []
    # Measure first image bbox for identical shared scale across all 6 pedestals
    first_rgba = remove_white_bg_floodfill(Image.open(SOURCES[0][1]).convert("RGB"))
    ref_bb = first_rgba.getbbox()
    scale = min(float(MAX_W) / float(ref_bb[2] - ref_bb[0]), float(MAX_H) / float(ref_bb[3] - ref_bb[1]))

    for relic_id, path in SOURCES:
        rgba = first_rgba if relic_id == SOURCES[0][0] else remove_white_bg_floodfill(Image.open(path).convert("RGB"))
        bb = rgba.getbbox()
        crop = rgba.crop(bb)
        nw = max(1, int(round(crop.width * scale)))
        nh = max(1, int(round(crop.height * scale)))
        res = crop.resize((nw, nh), Image.LANCZOS)
        rp = res.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = rp[x, y]
                rp[x, y] = (r, g, b, 255 if a >= 115 else 0)
        out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
        ox = (CANVAS_W - nw) // 2
        oy = max(2, BASE_Y - nh)
        out.alpha_composite(res, (ox, oy))
        out_p = os.path.join(OUT_STRUCT, f"ancient_armory_{relic_id}.png")
        tmp_p = out_p + ".tmp"
        out.save(tmp_p, format="PNG")
        os.replace(tmp_p, out_p)
        saved.append((relic_id, out))
        print(f"Saved ancient_armory_{relic_id}.png ({nw}x{nh}, ox={ox}, oy={oy})")

    # Keep default ancient_armory.png updated as fallback
    shutil.copyfile(
        os.path.join(OUT_STRUCT, "ancient_armory_judgment_crest.png"),
        os.path.join(OUT_STRUCT, "ancient_armory.png"),
    )

    # QA preview: all 6 armories seated on field_0.png
    bg = (43, 42, 56, 255)
    field_2x = Image.open(TILE_FIELD).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    qa = Image.new("RGBA", (6 * 80 + 8, 112), bg)
    for i, (_rid, img) in enumerate(saved):
        cell = field_2x.copy()
        cell.alpha_composite(img)
        qa.alpha_composite(cell.resize((72, 96), Image.NEAREST), (8 + i * 80, 8))
    qa_p = os.path.join(ROOT, "tools", "art_gen", "new_armories_preview.png")
    qa.resize((qa.width * 2, qa.height * 2), Image.NEAREST).save(qa_p)
    print(f"Saved QA preview -> {qa_p}")


if __name__ == "__main__":
    main()
