# Art Style Guide & Asset Pipeline

> **Visual Anchor:** All sprites and tiles strictly follow the crisp, dark-ink-outlined **2:1 isometric pixel-art diorama** aesthetic established in [`references/generate_art.py`](../references/generate_art.py) and demonstrated in `references/1_terrain_tiles.png`, `references/2_characters.png`, and `references/3_scale_mockup.png`.

---

## 1. Visual Identity & Readability Rules

1. **Muted Earthy Pixel Diorama Base:** Terrain tiles and structures use warm, low-saturation matte board-game colors (kraft-tan dirt, speckled stone-gray mountains, sage/olive pine forests, muted slate ocean) framed by a consistent **`#241c22` (warm charcoal-plum ink)** 1px pixel outline over a deep slate backdrop (`#2b2a38`).
2. **Integer Pixel Crispness:** Every sprite is authored at `1×` pixel resolution and displayed strictly with `NEAREST` filtering and pixel-snapped camera/transforms (`1×`, `2×`, `3×`, or `4×` integer zoom steps—no subpixel blurring or bilinear softening).
3. **High-Contrast Tactical Overlays:** Because the terrain is muted and low-frequency, neon tactical indicators (red/amber dashed telegraph arrows, cyan/white curved displacement arcs, glowing Relic VFX) pop instantaneously without visual clutter.

---

## 2. Exact Isometric Tile Geometry

Locked directly to `references/generate_art.py`:

| Parameter | Value (`1×` px) | Meaning |
| :--- | :--- | :--- |
| `W` | `72` | Diamond top face width |
| `H` | `36` | Diamond top face height (exact `2:1` isometric ratio) |
| `D` | `20` | Visible beveled block side-wall thickness (`1px` ink bottom edge, 2-tone left/right brick/earth facets, turf lip) |
| `PAD` | `40` | Vertical headroom above diamond top for tall mountains, pine canopies, city towers, and spires |
| **Tile Sprite Canvas** | **`72 × 96`** | `width = W`, `height = PAD + H + D` |
| **Grid → Screen Projection** | `x = (c - r) * 36`<br>`y = (c + r) * 18` | Top-left origin of the `72×96` tile sprite; diamond center sits at `(x + 36, y + PAD + 18)` |
| **Unit Foot Anchor** | `(x + 36, y + PAD + 24)` | Center of translucent oval ground shadow (`24×8`, `rgba(20,20,30,110)`); `34×44` character sprite placed at `(cx - 17, cy - 41)` |

### Y-Sort / Painter's Order
Tiles and entities render in back-to-front diagonal depth order (`s = c + r`, ascending from `0` to `2N - 2`). Within the same tile `(c, r)`, sub-layer z-order is:
1. Terrain block (`72×96`)
2. Tile improvement / Road / Trench / Building / City base
3. Ground highlight (reachable move / attack / hover diamond outline)
4. Ground shadow (`24×8` oval)
5. Unit / Mob sprite (`34×44`) or Relic pickup token
6. Smoke / Fire / Elemental VFX overlay
7. World-space UI: HP pip bar, status icons, numbered telegraph badge (`1`, `2`, `3`), dashed telegraph arrow, curved knockback preview arc

---

## 3. Master Color Palettes

### 3.1 Core Environment Palettes (From `generate_art.py`)

| Role | Primary | Highlight | Shadow / Detail | Side Wall (L / R / Mortar) |
| :--- | :--- | :--- | :--- | :--- |
| **Ink Outline** | `#241c22` | — | — | — |
| **Void Canvas BG** | `#2b2a38` | — | — | — |
| **Grass / Forest** | `#6f9446` | `#8cab55` | `#567a3b` | `#8d7455` / `#6e5943` / `#4e3f35` |
| **Desert / Beach** | `#d9bd7e` | `#e8d29a` | `#bd9c63` | `#b08f62` / `#8f724f` / `#6b533d` |
| **Mountain Rock** | `#8b877c` | `#a5a092` | `#6c6960` | `#7d7468` / `#625a52` / `#443f3d` |
| **Ocean / Water** | `#356f95` | `#4a8cac` | `#2a5a80` | `#2b587c` / `#214666` / `#193450` |

### 3.2 Extended Hazard & Biome Palettes (New, Style-Matched)

| Terrain / State | Primary | Highlight | Shadow / Detail | Visual Treatment |
| :--- | :--- | :--- | :--- | :--- |
| **Burning Forest** | `#5a392c` | `#ff8c2e` | `#3a2420` | Charred pine trunks + animated 2-frame orange/gold pixel embers (`#ff6b2b`, `#ffd24c`) |
| **Ash / Scorched** | `#575255` | `#736d70` | `#3e3a3d` | Flat speckled ash top, charred tree stumps, cracked dark earth side |
| **Ice** | `#b8e3ec` | `#e5f7fa` | `#85bfd0` | Glossy diagonal specular pixel streaks, translucent cyan side block |
| **Cracked Ice** | `#9ecfd9` | `#dff5fa` | `#467c94` | Dark-blue `#241c22` / `#2a5a80` fracture lines across diamond |
| **Void Chasm** | `#1f172b` | `#592b6b` | `#120d1a` | Recessed pit (no top surface), dark violet sheer rim + subtle floating magenta motes |
| **Firebreak Trench** | `#6e5943` | `#8d7455` | `#3b2d24` | Recessed earthen furrow with timber retaining stakes |
| **Oil Moat** | `#2c2733` | `#4d3f5c` | `#191520` | Dark iridescent slick sheen inside trench |
| **Fog of War** | `#3a3848` | `#4a475c` | `#2b2a38` | Soft cloud-puff paper-block tiles obscuring unexplored terrain |

### 3.3 High-Contrast Tactical Overlay & Elemental VFX Palette

| Element / Indicator | Primary Neon | Core Highlight | Use |
| :--- | :--- | :--- | :--- |
| **Enemy Telegraph Arrow** | `#ff3b4e` | `#ffb84d` | Dashed directional arrows, pulsing target tile border, priority numbers |
| **Displacement / Push Arc** | `#38e8ff` | `#ffffff` | Curved knockback arrows, ghost landing silhouette, Bump `!` badge |
| **Lethal / Drown Warning** | `#ff2e63` | `#ffe66d` | Skull/splash icon on water/void/lethal collision preview |
| **Ember / Fire VFX** | `#ff7a1a` | `#fff07c` | Ember Arrow, Burning Forest sparks, Cinder Wisp blast |
| **Kinetic / Wind VFX** | `#8ef6ff` | `#ffffff` | Shove shockwaves, wind arcs, Mortar radial ring |
| **Storm / Lightning VFX** | `#2de2e6` | `#e0ffff` | Jagged 1–2px chain-lightning bolts between wet/adjacent targets |
| **Void / Pull VFX** | `#c84bff` | `#ff6ec7` | Imploding cross-vortex rings, Rift Stalker tether |
| **Judgment / Sky Strike** | `#ffd54f` | `#fffbe6` | Vertical beam pillar + golden shockwave ring |
| **Frost / Freeze VFX** | `#80e5ff` | `#f0ffff` | Faceted crystal cage around frozen units + ice sheen |

---

## 4. Character, Mob, Building & Ruin Sprite Specs

### 4.1 Playable Units (`34 × 44`, Front & Back Views)
Built directly on the `22 × 27` pixel body template (`FRONT` / `BACK`) in `references/generate_art.py`, using `INK = #241c22` outlines, consistent skin/hair/tunic shading, and **tribe-colored tunic/cape accents** (Player Blue `#3f5f96`, Rival Red `#b5403a`, Rival Amber `#c98c2e`, Rival Teal `#2f8a7a`):

| Unit Class | Silhouette & Equipment (Based on `2_characters.png`) |
| :--- | :--- |
| **Warrior** | Base tunic + round wooden/iron buckler + short iron club/sword |
| **Scout** | Rogue template: dark hood/headband + trailing scarf + twin daggers / spyglass |
| **Rider** | Compact pixel mount (pony/stag) + rider with lance (canvas expanded to `38×46` if needed, same anchor) |
| **Archer** | Exact `archer` reference: green feathered cap + tall longbow |
| **Defender** | Heavy tower shield covering left flank + crested iron helm |
| **Swordsman** | Exact `knight` reference: broadsword + pauldrons + back cape |
| **Mortar** | Wheeled timber-and-iron pixel mortar/catapult + operator helmet |
| **Mystic** | Exact `mage` reference: tall pointed hat + glowing cyan orb staff |
| **Titan (L5)** | Oversized `44×54` armored golem/colossus towering over standard units |

*Visual Progression Indicators:*
- **Veteran:** Small golden chevron/star badge beside HP pips + subtle gold trim on shoulder/helm.
- **Awakened:** Orbiting `4×4` elemental Relic gem icon floating over shoulder (color-coded to equipped Relic) + crisp aura shimmer when `1×/turn` ability is ready.

### 4.2 Neutral Fantasy Monsters (`38 × 46`)
Classic medieval-fantasy silhouettes so players immediately separate wild PvE threats from tribe armies:
- **Dire Boar:** Hulking shaggy dark-umber boar with curved ivory tusks and bristled ridge.
- **Flame Imp:** Horned winged crimson demon imp hoisting an orange-gold fireball overhead.
- **Goblin Sapper:** Pointy-eared green goblin in a leather vest hefting a sparking black-powder bomb.
- **Stone Troll:** Towering moss-shouldered stone/cave troll wielding a huge spiked timber war-club.
- **Chain Wraith:** Hooded dark-indigo specter with pale-cyan eyes swinging a hooked spectral iron chain.
- **Cinder Dragon:** Winged crimson-and-gold fantasy dragon boss with curved horns and fiery jaws.

### 4.3 Cities, Buildings & Ruins (`72 × 96` Tile Overlays)
Rendered in matching `2:1` isometric pixel perspective with `#241c22` outlines:
- **Cities (Levels 1–5):** Progressive clustered cardstock/timber/stone miniature houses scaling from 1 hut (L1) to walled citadel keep (L3+ Wall adds crisp crenellated stone perimeter around the diamond edges!).
- **Tile Buildings:** Lumber Hut, Stone-Roofed Sawmill, Crop Farm, Windmill (rotating pixel sails), Ore Mine, Glowing Forge, Port / War Harbor, Market / Grand Exchange, Watchpost / Overwatch Tower, Reliquary / Grand Shrine, Roads, Stone Causeway, Firebreak Trench / Oil Moat.
- **Ruins:** Ancient Armory (stone pedestal + floating glowing Relic), Elemental Brazier, Forgotten Vault, Scholar's Obelisk, Abandoned Foundry, Watchman's Spire.

---

## 5. Procedural Pixel-Art Asset Pipeline (`tools/art_gen/`)

Rather than hand-drawing disconnected sprites that drift off-style, we will evolve `references/generate_art.py` into a modular deterministic Python generator (`tools/art_gen/build_assets.py`):
- **Single Palette & Primitives Module (`palette.py`):** Exact colors, `block()`, `diamond()`, `ink_outline()`, `shadow()` helpers from `generate_art.py`.
- **Tileset Generator (`gen_tiles.py`):** Exports `assets/sprites/tiles/*.png` (`72×96` per tile + variant seeds for Forest/Field/Mountain/Ocean so the board looks hand-crafted and organic, just like `3_scale_mockup.png`).
- **Units & Mobs Generator (`gen_units.py`, `gen_mobs.py`):** Exports `assets/sprites/units/<tribe>/<unit>_front.png` & `_back.png`, plus `assets/sprites/mobs/<mob>.png`.
- **Structures & Icons Generator (`gen_structures.py`, `gen_icons.py`):** Exports cities, buildings, ruins, relics, and crisp `16×16` UI icons (Star, Shield, Push arrow, Bump, Fire, Frost, Lightning, Void, Crown).
- **Contact Sheet Previewer:** Generates a visual QA sheet (`tools/art_gen/preview_sheet.png`) after every run so we can inspect scale and readability before launching Godot.
