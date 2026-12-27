# PolyBreach *(Working Title)* — 4X Tactical Displacement Strategy

A deterministic turn-based strategy game built in **Godot 4.7.2** that fuses ***The Battle of Polytopia*'s crisp 4X empire loop** (compact square grid, Stars economy, city leveling, deterministic combat previews) with ***Into the Breach*'s tactical displacement puzzle** (telegraphed enemy attacks, push/pull knockback, collision damage, ignitable forests, once-per-turn Relic abilities).

---

## Core Pillars

1. **Deterministic Dual-Math Tactics:** Zero dice-roll RNG. Base clashes use *Polytopia* health-weighted math; Awakened Relic abilities use *Into the Breach* flat integer damage, zero retaliation, and terrain/displacement chain reactions.
2. **Telegraphed Puzzle Tension:** Neutral map mobs and rival heavy units telegraph attacks one turn ahead. Push, pull, smoke, freeze, or redirect them into mountains, burning forests, water, or their own allies.
3. **Tight Stars Economy & Anti-Snowball Rules:** Single currency (`★`), rising tech cost formula `(Tier × Cities) + 4`, Awakening Slot caps, and Drop-on-Death Relic tokens keep late-game turns sharp and reversible.
4. **Crisp Isometric Pixel-Diorama Readability:** Grounded in the dark-ink (`#241c22`) 2:1 isometric pixel-art diorama style established in [`references/`](references/), paired with high-contrast neon telegraph arrows, displacement preview arcs, and pixel-sharp elemental VFX.

---

## Target Engine & Tooling

- **Engine:** Godot `4.7.2-stable` (GDScript, 2D isometric pixel-crisp rendering)
- **Art Generation Pipeline:** Python 3 + Pillow (extending [`references/generate_art.py`](references/generate_art.py)) for deterministic, style-locked sprite generation
- **Headless Verification:** Automated simulation tests run via `Godot_v4.7.2-stable_win64_console.exe --headless`

---

## Project Documentation

| Document | Purpose |
| :--- | :--- |
| [`docs/GDD.md`](docs/GDD.md) | Complete Game Design Document: turn loop, dual combat math, economy, 5-branch tech tree, terrain hazards, mobs, units, relics, buildings, ruins, worked Turn 6 example, and victory modes |
| [`docs/ART_STYLE_GUIDE.md`](docs/ART_STYLE_GUIDE.md) | Visual specification derived from `references/`: tile geometry (`72×36`, `D=20`, `PAD=40`), character templates (`34×44`), color palettes, hazard/building/mob extensions, tactical overlays, and VFX |
| [`docs/GODOT_ARCHITECTURE.md`](docs/GODOT_ARCHITECTURE.md) | Godot 4.7.2 architecture: Simulation/View split, Clone-Based Live Preview Engine, Undo Stack, isometric grid & picking math, data schemas, AI architecture, and directory layout |
| [`docs/IMPLEMENTATION_PLAN.md`](docs/IMPLEMENTATION_PLAN.md) | Phased milestone roadmap (M0–M7), acceptance criteria, testing plan, and pre-build design decisions |

---

## Reference Assets

Existing visual style references live in [`references/`](references/):
- `1_terrain_tiles.png` — Base isometric terrain blocks (Forest, Field, Mountain, Desert, Beach, Ocean)
- `2_characters.png` — Front/back character sprite templates (Base, Knight, Archer, Mage, Rogue)
- `3_scale_mockup.png` — 7×7 isometric diorama composition and unit-to-tile scale target
- `generate_art.py` — Authoritative PIL pixel-art generator defining palette, tile dimensions, and character pixel maps
