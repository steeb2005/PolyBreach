"""
Post-processes generated 2-view (SW + NW/NE) Sunblade Sultanate unit sheets into
crisp 4-direction sprite strips [SW, SE, NW, NE] staged inside proposed_desert_biome/units/
plus a side-by-side QA contact sheet (with existing blue units for scale/style check).

Does NOT touch assets/sprites/units/ until the user approves the visuals!
"""
import glob
import os
from collections import deque
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
ARTIFACT_DIR = r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82"
OUT_DIR = os.path.join(ROOT, "proposed_desert_biome", "sunblade_sultanate")
PREVIEW_PATH = os.path.join(ROOT, "proposed_desert_biome", "sunblade_units_preview.png")
BLUE_DIR = os.path.join(ROOT, "assets", "sprites", "units", "blue")

UNIT_ORDER = [
    "warrior", "scout", "rider", "archer",
    "defender", "swordsman", "mortar", "mystic", "titan",
]

# Exact canvas sizes, heights, baselines matched to assets/sprites/units/blue/
# right_dir: "NW" if right-hand sprite faces top-left, "NE" if it faces top-right
UNIT_SPECS = {
    "warrior":   {"canvas": 64, "target_h": 49, "bot": 60, "right_dir": "NE", "glob": "sunblade_warrior_sheet_*.jpg"},
    "scout":     {"canvas": 64, "target_h": 46, "bot": 60, "right_dir": "NW", "glob": "sunblade_scout_sheet_*.jpg"},
    "rider":     {"canvas": 68, "target_h": 56, "bot": 63, "right_dir": "NW", "glob": "sunblade_rider_sheet_*.jpg"},
    "archer":    {"canvas": 64, "target_h": 49, "bot": 60, "right_dir": "NW", "glob": "sunblade_archer_sheet_*.jpg"},
    "defender":  {"canvas": 64, "target_h": 52, "bot": 61, "right_dir": "NE", "glob": "sunblade_defender_sheet_*.jpg"},
    "swordsman": {"canvas": 64, "target_h": 51, "bot": 60, "right_dir": "NW", "glob": "sunblade_swordsman_sheet_*.jpg"},
    "mortar":    {
        "canvas": 68, "target_h": 55, "bot": 64, "mode": "4dir",
        "src_path": r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\.user_uploaded\media_1798600104458_ef3c19fe.png",
        "glob": "sunblade_mortar_sheet_*.jpg",
    },
    "mystic":    {
        "canvas": 64, "target_h": 54, "bot": 61, "mode": "4dir", "equal_quarters": True,
        "preserve_soft_alpha": True,
        "src_path": r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\.user_uploaded\media_1798600136278_7cd08c1d.png",
        "glob": "sunblade_mystic_sheet_*.jpg",
    },
    "titan":     {
        "canvas": 76, "target_h": 66, "bot": 72, "mode": "4dir",
        "src_path": r"C:\Users\user\.gemini\antigravity\brain\0adfa00d-ae81-4e73-be73-a7f3ebe37f82\.user_uploaded\media_1798600395114_f3afd8bd.png",
        "glob": "sunblade_titan_sheet_*.jpg",
    },
}


def find_source(spec: dict) -> str:
    sp = spec.get("src_path", "")
    if sp and os.path.exists(sp):
        return sp
    pattern = spec["glob"]
    matches = sorted(glob.glob(os.path.join(ARTIFACT_DIR, pattern)))
    if not matches:
        # Also allow png fallback
        matches = sorted(glob.glob(os.path.join(ARTIFACT_DIR, pattern.replace(".jpg", ".png"))))
    return matches[-1] if matches else ""


def remove_white_bg(im: Image.Image) -> Image.Image:
    """Flood-fill exterior near-white background to alpha=0, preserving interior cream/white."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_bg(r, g, b, a):
        if a < 16:
            return True
        mx, mn = max(r, g, b), min(r, g, b)
        return mn > 224 and (mx - mn) < 28

    visited = [[False] * w for _ in range(h)]
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x] and is_bg(*px[x, y]):
                visited[y][x] = True
                q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                if is_bg(*px[nx, ny]):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Clear enclosed pure-white gaps (e.g., between bowstring & arm, legs, camel legs, weapon handles)
    # Only target very bright neutral white pixels (>242, sat<14) in sizable components or bordering dark outline
    visited2 = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if visited2[y][x]:
                continue
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            mx, mn = max(r, g, b), min(r, g, b)
            if mn > 240 and (mx - mn) < 16:
                comp = []
                cq = deque([(x, y)])
                visited2[y][x] = True
                while cq:
                    cx, cy = cq.popleft()
                    comp.append((cx, cy))
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = cx + dx, cy + dy
                        if 0 <= nx < w and 0 <= ny < h and not visited2[ny][nx]:
                            nr, ng, nb, na = px[nx, ny]
                            if na > 0 and min(nr, ng, nb) > 240 and (max(nr, ng, nb) - min(nr, ng, nb)) < 16:
                                visited2[ny][nx] = True
                                cq.append((nx, ny))
                # Clear pure-white pockets of >= 8 px (never tiny 1-3px eye glints or blade shines)
                if len(comp) >= 12:
                    for cx, cy in comp:
                        px[cx, cy] = (0, 0, 0, 0)

    # Remove faint JPEG light halo pixels hugging transparency (2 gentle passes)
    for _ in range(2):
        to_clear = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                mx, mn = max(r, g, b), min(r, g, b)
                lum = (r * 299 + g * 587 + b * 114) // 1000
                if lum > 205 and (mx - mn) < 28:
                    if any(px[x + dx, y + dy][3] == 0 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        to_clear.append((x, y))
        if not to_clear:
            break
        for x, y in to_clear:
            px[x, y] = (0, 0, 0, 0)

    return rgba


def split_two_sprites(rgba: Image.Image):
    """Split a side-by-side 2-view sheet into (left_crop, right_crop) via vertical alpha projection."""
    w, h = rgba.size
    px = rgba.load()
    col_has_px = [False] * w
    for x in range(w):
        for y in range(h):
            if px[x, y][3] > 16:
                col_has_px[x] = True
                break

    # Find contiguous X runs of opaque columns, merge tiny gaps (<12px) within the same sprite
    runs = []
    in_run = False
    start = 0
    for x, has in enumerate(col_has_px):
        if has and not in_run:
            start = x
            in_run = True
        elif not has and in_run:
            runs.append([start, x])
            in_run = False
    if in_run:
        runs.append([start, w])

    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < 24:
            merged[-1][1] = r[1]
        else:
            merged.append(r)

    # Filter tiny dust speckles
    merged = [r for r in merged if r[1] - r[0] > 40]
    if len(merged) >= 2:
        # Pick the two widest spans in left-to-right order
        top2 = sorted(sorted(merged, key=lambda r: r[1] - r[0], reverse=True)[:2], key=lambda r: r[0])
        mid = (top2[0][1] + top2[1][0]) // 2
    else:
        mid = w // 2

    left = rgba.crop((0, 0, mid, h))
    right = rgba.crop((mid, 0, w, h))
    left_bb = left.getbbox()
    right_bb = right.getbbox()
    if left_bb:
        left = left.crop(left_bb)
    if right_bb:
        right = right.crop(right_bb)
    return left, right


def downsample_crisp(sprite: Image.Image, target_h: int, max_w: int, preserve_soft_alpha: bool = False) -> Image.Image:
    """Downsample high-res pixel art cleanly to game sprite size with crisp binary alpha & dark edge preservation."""
    sw, sh = sprite.size
    scale = target_h / float(sh)
    nw = max(1, int(round(sw * scale)))
    nh = target_h
    if nw > max_w:
        scale = max_w / float(sw)
        nw = max_w
        nh = max(1, int(round(sh * scale)))

    # Box-average RGB with premultiplied alpha so dark outlines don't wash out into gray halos
    rgba = sprite.convert("RGBA")
    arr_px = rgba.load()
    premul = Image.new("RGBA", (sw, sh))
    pm_px = premul.load()
    for y in range(sh):
        for x in range(sw):
            r, g, b, a = arr_px[x, y]
            if a < 16:
                pm_px[x, y] = (0, 0, 0, 0)
            else:
                pm_px[x, y] = (r * a // 255, g * a // 255, b * a // 255, a)

    # First check if NEAREST preserves line art cleanly vs BOX
    small_box = premul.resize((nw, nh), Image.BOX)
    spx = small_box.load()
    out = Image.new("RGBA", (nw, nh), (0, 0, 0, 0))
    opx = out.load()
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = spx[x, y]
            if a >= 96:
                ur = min(255, r * 255 // a)
                ug = min(255, g * 255 // a)
                ub = min(255, b * 255 // a)
                opx[x, y] = (ur, ug, ub, 255)
            elif preserve_soft_alpha and a >= 28:
                ur = min(255, r * 255 // a)
                ug = min(255, g * 255 // a)
                ub = min(255, b * 255 // a)
                # Keep delicate smoke wisps translucent without turning them into solid blobs
                opx[x, y] = (ur, ug, ub, min(200, a * 2))

    # Subtle edge darkening: if an opaque pixel borders alpha=0 and is already fairly dark, snap closer to INK (#241c22)
    ink = (36, 28, 34)
    edge_px = []
    for y in range(nh):
        for x in range(nw):
            r, g, b, a = opx[x, y]
            if a == 0:
                continue
            borders_empty = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if nx < 0 or ny < 0 or nx >= nw or ny >= nh or opx[nx, ny][3] == 0:
                    borders_empty = True
                    break
            if borders_empty:
                lum = (r * 299 + g * 587 + b * 114) // 1000
                if lum < 95:
                    # Blend firmly toward #241c22 for crisp diorama silhouette
                    nr = (r + ink[0] * 2) // 3
                    ng = (g + ink[1] * 2) // 3
                    nb = (b + ink[2] * 2) // 3
                    edge_px.append((x, y, nr, ng, nb))
    for x, y, r, g, b in edge_px:
        opx[x, y] = (r, g, b, 255)

    # Remove stray 1px floating dust islands
    visited = [[False] * nw for _ in range(nh)]
    for y in range(nh):
        for x in range(nw):
            if opx[x, y][3] == 0 or visited[y][x]:
                continue
            comp = []
            q = deque([(x, y)])
            visited[y][x] = True
            while q:
                cx, cy = q.popleft()
                comp.append((cx, cy))
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < nw and 0 <= ny < nh and not visited[ny][nx] and opx[nx, ny][3] > 0:
                        visited[ny][nx] = True
                        q.append((nx, ny))
            if len(comp) <= 2:
                for cx, cy in comp:
                    opx[cx, cy] = (0, 0, 0, 0)

    return out


def place_in_cell(sprite: Image.Image, canvas: int, bot: int) -> Image.Image:
    cell = Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    bb = sprite.getbbox()
    if not bb:
        return cell
    cropped = sprite.crop(bb)
    cw, ch = cropped.size
    x = (canvas - cw) // 2
    y = bot - ch
    if y < 1:
        y = 1
    cell.alpha_composite(cropped, (x, y))
    return cell


def split_four_sprites(rgba: Image.Image):
    """Split a 4-column horizontal [SW, SE, NW, NE] strip into 4 tight-cropped RGBA frames."""
    w, h = rgba.size
    px = rgba.load()
    col_has = [any(px[x, y][3] > 16 for y in range(h)) for x in range(w)]
    runs = []
    in_r = False
    start = 0
    for x, has in enumerate(col_has):
        if has and not in_r:
            start = x
            in_r = True
        elif not has and in_r:
            runs.append([start, x])
            in_r = False
    if in_r:
        runs.append([start, w])
    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < 20:
            merged[-1][1] = r[1]
        else:
            merged.append(r)
    merged = [r for r in merged if r[1] - r[0] > 30]
    if len(merged) == 4:
        crops = []
        for x0, x1 in merged:
            sub = rgba.crop((x0, 0, x1, h))
            bb = sub.getbbox()
            crops.append(sub.crop(bb) if bb else sub)
        return crops
    # Fallback equal quarters
    fw = w // 4
    crops = []
    for i in range(4):
        sub = rgba.crop((i * fw, 0, (i + 1) * fw, h))
        bb = sub.getbbox()
        crops.append(sub.crop(bb) if bb else sub)
    return crops


def build_strip(unit_id: str, spec: dict, src_path: str):
    raw = Image.open(src_path).convert("RGBA")
    # Preserve clean pre-transparent PNG sheets directly; flood-fill white on opaque JPEGs
    has_transparent_corners = all(
        raw.getpixel((cx, cy))[3] < 16
        for cx, cy in ((0, 0), (raw.width - 1, 0), (0, raw.height - 1), (raw.width - 1, raw.height - 1))
    )
    cleaned = raw if has_transparent_corners else remove_white_bg(raw)

    canvas = spec["canvas"]
    target_h = spec["target_h"]
    bot = spec["bot"]
    max_w = canvas - 4

    if spec.get("mode") == "4dir":
        if spec.get("equal_quarters"):
            fw = cleaned.width // 4
            frames_raw = []
            for i in range(4):
                sub = cleaned.crop((i * fw, 0, (i + 1) * fw, cleaned.height))
                bb = sub.getbbox()
                frames_raw.append(sub.crop(bb) if bb else sub)
        else:
            frames_raw = split_four_sprites(cleaned)
        psa = bool(spec.get("preserve_soft_alpha", False))
        sw_small = downsample_crisp(frames_raw[0], target_h, max_w, preserve_soft_alpha=psa)
        scale_ratio = sw_small.height / float(frames_raw[0].height)
        placed = []
        for fr in frames_raw:
            fh = max(1, int(round(fr.height * scale_ratio)))
            fr_small = downsample_crisp(fr, min(fh, canvas - 4), max_w, preserve_soft_alpha=psa)
            placed.append(place_in_cell(fr_small, canvas, bot))
        sw, se, nw, ne = placed
    else:
        left_raw, right_raw = split_two_sprites(cleaned)

        # Use uniform scale factor derived from the SW (left) view so back view stays identical scale
        sw_small = downsample_crisp(left_raw, target_h, max_w)
        scale_ratio = sw_small.height / float(left_raw.height)
        right_h = max(1, int(round(right_raw.height * scale_ratio)))
        right_small = downsample_crisp(right_raw, min(right_h, canvas - 4), max_w)

        # Mirror cleanly into [SW, SE, NW, NE]
        sw = place_in_cell(sw_small, canvas, bot)
        se = sw.transpose(Image.FLIP_LEFT_RIGHT)
        if spec["right_dir"] == "NE":
            ne = place_in_cell(right_small, canvas, bot)
            nw = ne.transpose(Image.FLIP_LEFT_RIGHT)
        else:
            nw = place_in_cell(right_small, canvas, bot)
            ne = nw.transpose(Image.FLIP_LEFT_RIGHT)

    strip = Image.new("RGBA", (canvas * 4, canvas), (0, 0, 0, 0))
    for i, frame in enumerate((sw, se, nw, ne)):
        strip.alpha_composite(frame, (i * canvas, 0))

    os.makedirs(OUT_DIR, exist_ok=True)
    for name, img in ((f"{unit_id}_4dir.png", strip), (f"{unit_id}_front.png", sw), (f"{unit_id}_back.png", nw)):
        out_p = os.path.join(OUT_DIR, name)
        for attempt in range(4):
            try:
                img.save(out_p)
                break
            except OSError:
                if attempt == 3:
                    raise
                import time
                time.sleep(0.25)
    return strip


def build_preview(built: dict):
    """Build QA contact sheet comparing existing blue SW vs Sunblade Sultanate [SW, SE, NW, NE]."""
    scale = 3
    cw, ch = 76, 76
    pad = 10
    label_w = 110
    cols = 5  # [REF Blue SW, SW, SE, NW, NE]
    rows = len(UNIT_ORDER)

    header_h = 34
    W = label_w + pad + cols * (cw * scale + pad)
    H = header_h + pad + rows * (ch * scale + pad)
    sheet = Image.new("RGBA", (W, H), (43, 42, 56, 255))
    dr = ImageDraw.Draw(sheet)

    try:
        font = ImageFont.truetype(r"C:\Windows\Fonts\consolab.ttf", 18)
        font_sm = ImageFont.truetype(r"C:\Windows\Fonts\consolab.ttf", 14)
    except Exception:
        font = ImageFont.load_default()
        font_sm = font

    col_labels = ["BLUE REF (SW)", "SUNBLADE SW", "SUNBLADE SE", "SUNBLADE NW", "SUNBLADE NE"]
    for c, lbl in enumerate(col_labels):
        cx = label_w + pad + c * (cw * scale + pad)
        dr.text((cx + 8, 8), lbl, fill=(235, 224, 195, 255), font=font_sm)

    # Load desert sand tile background for authentic desert readability check
    desert_tile_path = os.path.join(ROOT, "assets", "sprites", "tiles", "desert_0.png")
    desert_tile = Image.open(desert_tile_path).convert("RGBA") if os.path.exists(desert_tile_path) else None

    for r, uid in enumerate(UNIT_ORDER):
        y0 = header_h + pad + r * (ch * scale + pad)
        dr.text((12, y0 + ch * scale // 2 - 10), uid.upper(), fill=(240, 210, 140, 255), font=font)

        # Col 0: Existing blue unit SW
        bp = os.path.join(BLUE_DIR, f"{uid}_4dir.png")
        x0 = label_w + pad
        dr.rectangle([x0, y0, x0 + cw * scale, y0 + ch * scale], fill=(56, 54, 72, 255), outline=(90, 88, 114, 255))
        if os.path.exists(bp):
            bim = Image.open(bp).convert("RGBA")
            fw, fh = bim.width // 4, bim.height
            cell = bim.crop((0, 0, fw, fh)).resize((fw * scale, fh * scale), Image.NEAREST)
            sheet.alpha_composite(cell, (x0 + (cw - fw) * scale // 2, y0 + (ch - fh) * scale))

        # Cols 1..4: Sunblade 4dir
        strip = built.get(uid)
        for c in range(4):
            cx = label_w + pad + (c + 1) * (cw * scale + pad)
            bg_col = (72, 65, 58, 255) if c == 0 else (56, 54, 72, 255)
            dr.rectangle([cx, y0, cx + cw * scale, y0 + ch * scale], fill=bg_col, outline=(120, 110, 96, 255))
            if strip is None:
                dr.text((cx + 58, y0 + ch * scale // 2 - 8), "PENDING", fill=(180, 140, 140, 255), font=font_sm)
                continue
            fw, fh = strip.width // 4, strip.height
            if c == 0 and desert_tile is not None:
                dt_s = desert_tile.resize((desert_tile.width * scale, desert_tile.height * scale), Image.NEAREST)
                # Center diamond roughly under unit feet (bot ~60/64)
                dy = y0 + (ch - 4) * scale - int((40 + 24) * scale)
                # Clip inside cell box
                cell_bg = Image.new("RGBA", (cw * scale, ch * scale), (56, 54, 72, 255))
                cell_bg.alpha_composite(dt_s, ((cw - desert_tile.width) * scale // 2, (ch - 4) * scale - 64 * scale))
                sheet.alpha_composite(cell_bg, (cx, y0))
                dr.rectangle([cx, y0, cx + cw * scale, y0 + ch * scale], outline=(165, 138, 86, 255))
            frame = strip.crop((c * fw, 0, (c + 1) * fw, fh)).resize((fw * scale, fh * scale), Image.NEAREST)
            sheet.alpha_composite(frame, (cx + (cw - fw) * scale // 2, y0 + (ch - fh) * scale))

    os.makedirs(os.path.dirname(PREVIEW_PATH), exist_ok=True)
    sheet.save(PREVIEW_PATH)
    print(f"Saved preview -> {PREVIEW_PATH} ({sheet.size})")


def main():
    import sys
    only = set()
    if "--only" in sys.argv:
        idx = sys.argv.index("--only")
        only = set(a.strip() for a in sys.argv[idx + 1:] if not a.startswith("--"))

    built = {}
    for uid in UNIT_ORDER:
        spec = UNIT_SPECS[uid]
        existing_strip = os.path.join(OUT_DIR, f"{uid}_4dir.png")
        if only and uid not in only:
            if os.path.exists(existing_strip):
                built[uid] = Image.open(existing_strip).convert("RGBA")
                print(f"[KEEP] {uid:10s} strip={built[uid].size}")
            continue
        src = find_source(spec)
        if not src:
            print(f"[SKIP] {uid}: no source found")
            continue
        strip = build_strip(uid, spec, src)
        built[uid] = strip
        print(f"[OK]   {uid:10s} <- {os.path.basename(src)}  strip={strip.size}")
    build_preview(built)


if __name__ == "__main__":
    main()
