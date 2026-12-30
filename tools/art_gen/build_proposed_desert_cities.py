"""
Extracts and color-harmonizes all 8 Desert City sprites (L1-L5 unwalled + L3-L5 walled)
from the generated sheets onto 144x192 transparent RGBA canvases in:
  proposed_desert_biome/desert_city_l1..l5.png
  proposed_desert_biome/desert_city_l3_walled..l5_walled.png

Also generates 4-frame animated 576x192 burning siege sheets for ALL 8 desert cities
(using temporal-diff + core-connected flame/smoke extraction from the forest burning sheets):
  proposed_desert_biome/desert_city_l1_burning_sheet.png .. desert_city_l5_walled_burning_sheet.png

And builds QA previews:
  proposed_desert_biome/desert_cities_preview.png
  temp/art_previews/fire_stamps_debug.png
"""
import colorsys
import os
from collections import deque
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "proposed_desert_biome")
STRUCT_DIR = os.path.join(ROOT, "assets", "sprites", "structures")
PREVIEW_DIR = os.path.join(ROOT, "temp", "art_previews")

SHEET_A = r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\desert_cities_sheet_a_1798555540221.jpg"
SHEET_B = r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\desert_cities_sheet_b_1798555545435.jpg"

CANVAS_W, CANVAS_H = 144, 192
FRAME_W = 144
SHARED_SCALE = 128.0 / 482.0

CITY_SPECS = [
    ("desert_city_l1",        SHEET_A, 0, 0, 140, False),
    ("desert_city_l2",        SHEET_A, 1, 0, 141, False),
    ("desert_city_l3",        SHEET_A, 0, 1, 142, False),
    ("desert_city_l4",        SHEET_A, 1, 1, 144, False),
    ("desert_city_l5",        SHEET_B, 0, 0, 145, True),
    ("desert_city_l3_walled", SHEET_B, 1, 0, 143, True),
    ("desert_city_l4_walled", SHEET_B, 0, 1, 145, False),
    ("desert_city_l5_walled", SHEET_B, 1, 1, 147, True),
]


def remove_slate_bg_floodfill(im_rgb: Image.Image, thresh: float = 22.0) -> Image.Image:
    """Flood-fills uniform #2a2a36 dark slate background from borders, preserving dark outlines."""
    arr = np.array(im_rgb)
    h, w, _ = arr.shape
    bg = np.median(np.array([arr[4, 4], arr[4, w - 5], arr[h - 5, 4], arr[h - 5, w - 5]]), axis=0)
    diff = np.linalg.norm(arr.astype(np.float32) - bg[None, None, :], axis=2)
    is_bg = diff <= thresh

    vis = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg[y, x] and not vis[y, x]:
                vis[y, x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg[y, x] and not vis[y, x]:
                vis[y, x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
            if 0 <= nx < w and 0 <= ny < h and not vis[ny, nx] and is_bg[ny, nx]:
                vis[ny, nx] = True
                q.append((nx, ny))

    rgba = np.zeros((h, w, 4), dtype=np.uint8)
    rgba[:, :, :3] = arr
    rgba[:, :, 3] = np.where(vis, 0, 255).astype(np.uint8)

    to_clear = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if rgba[y, x, 3] == 255 and np.linalg.norm(rgba[y, x, :3].astype(float) - bg) <= 28.0:
                if (rgba[y - 1, x, 3] == 0 or rgba[y + 1, x, 3] == 0 or
                        rgba[y, x - 1, 3] == 0 or rgba[y, x + 1, 3] == 0):
                    to_clear.append((x, y))
    for x, y in to_clear:
        rgba[y, x] = [0, 0, 0, 0]

    return Image.fromarray(rgba, "RGBA")


def harmonize_to_sandstone(rgba: Image.Image, name: str) -> Image.Image:
    """
    Shifts pale grey/cool stone walls and dark medieval brown roofs onto the warm
    golden-ochre sandstone & terracotta palette of desert_city_l1..l4 / l4_walled.
    """
    arr = np.array(rgba).copy()
    h, w, _ = arr.shape
    v_boost = 1.16 if name == "desert_city_l3_walled" else 1.09
    for y in range(h):
        for x in range(w):
            r, g, b, a = arr[y, x]
            if a == 0:
                continue
            hh, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            deg = hh * 360.0

            if v < 0.22:
                continue
            if 160.0 <= deg <= 245.0 and s >= 0.24:
                continue
            if (deg >= 340.0 or deg <= 14.0) and s >= 0.45:
                continue

            if s < 0.36 and v >= 0.28:
                target_h = 29.0 / 360.0
                target_s = min(0.54, max(0.34, s * 1.48 + 0.14))
                target_v = min(0.94, v * v_boost)
                nr, ng, nb = colorsys.hsv_to_rgb(target_h, target_s, target_v)
                arr[y, x, :3] = [int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255))]
                continue

            if 20.0 <= deg <= 50.0 and s < 0.46 and v >= 0.36:
                target_h = (28.5 + (deg - 28.5) * 0.4) / 360.0
                target_s = min(0.56, s * 1.24)
                target_v = min(0.94, v * v_boost)
                nr, ng, nb = colorsys.hsv_to_rgb(target_h, target_s, target_v)
                arr[y, x, :3] = [int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255))]
                continue

            if 15.0 <= deg <= 36.0 and 0.38 <= s <= 0.80 and 0.22 <= v <= 0.56:
                target_h = 27.5 / 360.0
                target_s = min(0.56, s * 0.86)
                target_v = min(0.82, v * (1.44 if name == "desert_city_l3_walled" else 1.28))
                nr, ng, nb = colorsys.hsv_to_rgb(target_h, target_s, target_v)
                arr[y, x, :3] = [int(round(nr * 255)), int(round(ng * 255)), int(round(nb * 255))]

    return Image.fromarray(arr, "RGBA")


def extract_fire_stamps() -> list[list[Image.Image]]:
    """
    Uses temporal frame difference across the 4 frames of city_l1_burning_sheet and
    city_l2_burning_sheet to isolate ONLY pure dynamic flame, ember, and smoke pixels
    (excluding all stationary roofs, straw patches, flags, and clipped edges).
    """
    stamp_defs = [
        # (source_sheet, x0, y0, x1, y1, flip_x)
        ("city_l2_burning_sheet.png", 18, 42,  62, 112, False),  # 0: Tall clean swaying blaze + smoke
        ("city_l2_burning_sheet.png", 18, 42,  62, 112, True),   # 1: Mirrored tall swaying blaze
        ("city_l1_burning_sheet.png", 18, 50,  46, 106, False),  # 2: Medium left blaze + rising smoke
        ("city_l1_burning_sheet.png", 18, 50,  46, 106, True),   # 3: Mirrored medium blaze
        ("city_l2_burning_sheet.png", 68, 24,  98,  88, False),  # 4: High spire blaze + heavy smoke
        ("city_l1_burning_sheet.png", 60, 44,  84, 116, False),  # 5: Compact courtyard flame + sparks
    ]

    stamps: list[list[Image.Image]] = []
    for fname, x0, y0, x1, y1, flip_x in stamp_defs:
        sheet = Image.open(os.path.join(STRUCT_DIR, fname)).convert("RGBA")
        boxes = [np.array(sheet.crop((fi * FRAME_W + x0, y0, fi * FRAME_W + x1, y1))) for fi in range(4)]
        stack = np.stack([b.astype(np.float32) for b in boxes], axis=0)

        h, w = stack.shape[1], stack.shape[2]
        frames = []
        for fi in range(4):
            cur = stack[fi]
            med = np.median(stack, axis=0)
            diff_med = np.linalg.norm(cur[:, :, :3] - med[:, :, :3], axis=2)
            diff_alpha = np.abs(cur[:, :, 3] - med[:, :, 3])
            ref_quiet = stack[3] if fi != 3 else stack[0]
            diff_quiet = np.linalg.norm(cur[:, :, :3] - ref_quiet[:, :, :3], axis=2)

            a = cur[:, :, 3] > 0
            r = cur[:, :, 0]
            g = cur[:, :, 1]
            b = cur[:, :, 2]

            # Reject muted straw/sand/wood pixels (yellow-tan roofs have g > 115 & (r-g) < 58)
            is_straw_or_wood = (r < 240) & (g >= 115) & ((r - g) < 58) & (b >= 45)
            is_dynamic = a & ((diff_med > 30.0) | (diff_alpha > 80.0) | (diff_quiet > 40.0))

            # Glowing fire pixels (deep crimson, blazing orange, bright gold, white-hot core)
            is_fire_color = (r >= 175) & ((r - b) >= 75) & (~is_straw_or_wood)
            is_hot_core = a & (r >= 235) & (g >= 135) & ((r - b) >= 105) & (~is_straw_or_wood)

            # Dark charcoal smoke & soot embers (low-saturation dark greys in upper area)
            is_smoke = (np.abs(r - b) <= 26) & (r <= 105) & (g <= 105) & (b <= 115)

            seed = (is_dynamic & (is_fire_color | is_smoke)) | is_hot_core

            # Grow 1px dark rim around bright fire pixels
            is_fire_px = seed & is_fire_color
            keep = seed.copy()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ys = slice(max(0, dy), h + min(0, dy))
                    xs = slice(max(0, dx), w + min(0, dx))
                    yd = slice(max(0, -dy), h + min(0, -dy))
                    xd = slice(max(0, -dx), w + min(0, -dx))
                    near = np.zeros((h, w), dtype=bool)
                    near[yd, xd] = is_fire_px[ys, xs]
                    keep |= (near & a & (r <= 95) & (g <= 70) & (b <= 70))

            # Keep only the primary fire body + smoke/embers above it; drop detached small fragments in bottom 40%
            comp_vis = np.zeros((h, w), dtype=bool)
            comps = []
            for py in range(h):
                for px in range(w):
                    if keep[py, px] and not comp_vis[py, px]:
                        comp = []
                        cq = deque([(px, py)])
                        comp_vis[py, px] = True
                        fire_cnt = 0
                        while cq:
                            cx, cy = cq.popleft()
                            comp.append((cx, cy))
                            if is_fire_px[cy, cx]:
                                fire_cnt += 1
                            for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1),
                                           (cx - 1, cy - 1), (cx + 1, cy - 1), (cx - 1, cy + 1), (cx + 1, cy + 1)):
                                if 0 <= nx < w and 0 <= ny < h and keep[ny, nx] and not comp_vis[ny, nx]:
                                    comp_vis[ny, nx] = True
                                    cq.append((nx, ny))
                        comps.append((comp, fire_cnt))

            # Find main fire component (largest fire pixel count)
            if comps:
                main_fire = max(c[1] for c in comps)
                for comp, fcnt in comps:
                    min_y = min(c[1] for c in comp)
                    # Drop detached small bottom artifacts or tiny stray side specks
                    if fcnt < max(12, main_fire * 0.25) and min_y > int(h * 0.45):
                        for cx, cy in comp:
                            keep[cy, cx] = False

            out_arr = np.where(keep[:, :, None], boxes[fi], 0).astype(np.uint8)
            fr_img = Image.fromarray(out_arr, "RGBA")
            if flip_x:
                fr_img = fr_img.transpose(Image.FLIP_LEFT_RIGHT)
            frames.append(fr_img)
        stamps.append(frames)
    return stamps


def build_burning_city(base_city: Image.Image, stamps: list[list[Image.Image]],
                       placements: list[tuple[int, int, int, float]]) -> Image.Image:
    """Composites 4-frame fire+smoke+ember plumes onto `base_city` (144x192 RGBA)."""
    strip = Image.new("RGBA", (CANVAS_W * 4, CANVAS_H), (0, 0, 0, 0))
    base_arr = np.array(base_city).astype(np.float32)

    charred = base_arr.copy()
    yy, xx = np.mgrid[0:CANVAS_H, 0:CANVAS_W]
    for _si, cx, by, sc in placements:
        dist2 = ((xx - cx) / (10.0 * sc)) ** 2 + ((yy - (by - 3.0 * sc)) / (6.5 * sc)) ** 2
        soot = np.clip(1.0 - dist2, 0.0, 1.0) * 0.30
        m = base_arr[:, :, 3] > 0
        charred[:, :, 0] = np.where(m, charred[:, :, 0] * (1.0 - soot * 0.65), charred[:, :, 0])
        charred[:, :, 1] = np.where(m, charred[:, :, 1] * (1.0 - soot * 0.90), charred[:, :, 1])
        charred[:, :, 2] = np.where(m, charred[:, :, 2] * (1.0 - soot * 1.00), charred[:, :, 2])

    for fi in range(4):
        frame_arr = charred.copy()
        flicker = [0.75, 1.15, 1.10, 0.65][fi]
        for _si, cx, by, sc in placements:
            dist2 = ((xx - cx) / (13.0 * sc)) ** 2 + ((yy - (by - 6.0 * sc)) / (9.0 * sc)) ** 2
            glow = np.clip(1.0 - dist2, 0.0, 1.0) * 0.22 * flicker
            m = frame_arr[:, :, 3] > 0
            frame_arr[:, :, 0] = np.where(m, np.clip(frame_arr[:, :, 0] + glow * 130.0, 0, 255), 0)
            frame_arr[:, :, 1] = np.where(m, np.clip(frame_arr[:, :, 1] + glow * 55.0, 0, 255), 0)

        frame_img = Image.fromarray(np.clip(frame_arr, 0, 255).astype(np.uint8), "RGBA")
        for s_idx, cx, by, sc in placements:
            st = stamps[s_idx][fi]
            bbox = st.getbbox()
            if not bbox:
                continue
            crop = st.crop(bbox)
            nw = max(1, int(round(crop.width * sc)))
            nh = max(1, int(round(crop.height * sc)))
            res = crop.resize((nw, nh), Image.NEAREST)
            px_x = int(round(cx - nw * 0.5))
            px_y = int(round(by - nh))
            frame_img.alpha_composite(res, (px_x, px_y))

        strip.alpha_composite(frame_img, (fi * CANVAS_W, 0))
    return strip


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    sheet_cache = {
        SHEET_A: Image.open(SHEET_A).convert("RGB"),
        SHEET_B: Image.open(SHEET_B).convert("RGB"),
    }

    saved_static: dict[str, Image.Image] = {}
    for name, spath, qx, qy, base_y, harmonize in CITY_SPECS:
        full = sheet_cache[spath]
        w, h = full.size
        sub = full.crop((qx * w // 2, qy * h // 2, (qx + 1) * w // 2, (qy + 1) * h // 2))
        rgba = remove_slate_bg_floodfill(sub, thresh=22.0)
        if harmonize:
            rgba = harmonize_to_sandstone(rgba, name)

        bbox = rgba.getbbox()
        crop = rgba.crop(bbox)
        cw, ch = crop.size
        nw = max(1, int(round(cw * SHARED_SCALE)))
        nh = max(1, int(round(ch * SHARED_SCALE)))
        res = crop.resize((nw, nh), Image.LANCZOS)
        rp = res.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = rp[x, y]
                rp[x, y] = (r, g, b, 255 if a >= 115 else 0)

        out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
        ox = (CANVAS_W - nw) // 2
        oy = max(2, base_y - nh)
        out.alpha_composite(res, (ox, oy))

        out.save(os.path.join(OUT_DIR, f"{name}.png"), format="PNG")
        saved_static[name] = out
        print(f"Saved {name:22s}: {cw}x{ch} -> {nw}x{nh} (ox={ox}, oy={oy}, bot={oy+nh})")

    stamps = extract_fire_stamps()

    # Save debug sheet of extracted fire stamps
    dbg = Image.new("RGBA", (4 * 60 + 16, len(stamps) * 86 + 16), (43, 42, 56, 255))
    for si, frames in enumerate(stamps):
        for fi, fr in enumerate(frames):
            dbg.alpha_composite(fr, (8 + fi * 60, 8 + si * 86))
    dbg.save(os.path.join(PREVIEW_DIR, "fire_stamps_debug.png"), format="PNG")

    burning_layouts = {
        "desert_city_l1": [
            (0, 46, 118, 0.72),
            (1, 74, 108, 0.68),
            (2, 95, 118, 0.70),
        ],
        "desert_city_l2": [
            (0, 44, 114, 0.78),
            (4, 78,  92, 0.76),
            (2, 98, 116, 0.78),
            (1, 68, 126, 0.66),
        ],
        "desert_city_l3": [
            (3, 40, 114, 0.80),
            (4, 73,  88, 0.84),
            (5, 104, 112, 0.80),
            (1, 65, 128, 0.68),
        ],
        "desert_city_l4": [
            (0, 34, 116, 0.84),
            (4, 72,  82, 0.90),
            (5, 108, 112, 0.84),
            (1, 56, 126, 0.74),
            (2, 92, 126, 0.74),
        ],
        "desert_city_l5": [
            (0, 32, 112, 0.86),
            (4, 72,  76, 0.94),
            (5, 112, 112, 0.86),
            (3, 52, 122, 0.76),
            (2, 90, 124, 0.76),
        ],
        "desert_city_l3_walled": [
            (0, 42, 112, 0.78),
            (4, 72,  92, 0.82),
            (5, 102, 112, 0.78),
            (1, 70, 128, 0.66),
        ],
        "desert_city_l4_walled": [
            (3, 36, 112, 0.82),
            (4, 72,  86, 0.90),
            (5, 106, 112, 0.82),
            (1, 54, 128, 0.72),
            (2, 92, 126, 0.72),
        ],
        "desert_city_l5_walled": [
            (0, 32, 108, 0.84),
            (4, 72,  78, 0.94),
            (5, 112, 108, 0.84),
            (3, 52, 124, 0.76),
            (2, 92, 124, 0.76),
        ],
    }

    saved_burning: dict[str, Image.Image] = {}
    for name, placements in burning_layouts.items():
        strip = build_burning_city(saved_static[name], stamps, placements)
        strip.save(os.path.join(OUT_DIR, f"{name}_burning_sheet.png"), format="PNG")
        saved_burning[name] = strip
        print(f"Saved {name}_burning_sheet.png")

    d_tile = Image.open(os.path.join(OUT_DIR, "desert_2.png")).convert("RGBA").resize((CANVAS_W, CANVAS_H), Image.NEAREST)
    bg = (38, 35, 48, 255)
    cols = 5
    cell_w, cell_h = 156, 212
    qa = Image.new("RGBA", (cols * cell_w + 24, 4 * cell_h + 44), bg)
    draw = ImageDraw.Draw(qa)

    layout = [
        (0, 0, "desert_city_l1", "L1 Nomad Outpost"),
        (1, 0, "desert_city_l2", "L2 Caravan Town"),
        (2, 0, "desert_city_l3", "L3 Oasis Citadel"),
        (3, 0, "desert_city_l4", "L4 Sun Palace"),
        (4, 0, "desert_city_l5", "L5 Sultanate Capital"),
        (2, 1, "desert_city_l3_walled", "L3 Walled"),
        (3, 1, "desert_city_l4_walled", "L4 Walled"),
        (4, 1, "desert_city_l5_walled", "L5 Walled"),
    ]

    for col, row, key, label in layout:
        ox = 12 + col * cell_w
        oy = 12 + row * cell_h
        cell = d_tile.copy()
        cell.alpha_composite(saved_static[key])
        qa.alpha_composite(cell, (ox, oy))
        draw.text((ox + 16, oy + 194), label, fill=(242, 224, 186, 255))

        boy = 24 + (row + 2) * cell_h
        bcell = d_tile.copy()
        bcell.alpha_composite(saved_burning[key].crop((CANVAS_W, 0, CANVAS_W * 2, CANVAS_H)))
        qa.alpha_composite(bcell, (ox, boy))
        draw.text((ox + 16, boy + 194), label + " (Burn)", fill=(255, 165, 110, 255))

    prev_p = os.path.join(OUT_DIR, "desert_cities_preview.png")
    qa.save(prev_p, format="PNG")
    print(f"Saved QA preview -> {prev_p}")


if __name__ == "__main__":
    main()
