# Game Design Document (GDD)

> **Working Title:** PolyBreach  
> **Genre:** Deterministic 4X / Turn-Based Tactical Displacement Puzzle  
> **Target Engine:** Godot 4.7.2  

---

## 1. High Concept & Core Loop Fusion

Units begin as straightforward ***Polytopia*-style pawns** within a compact, fast-paced 4X empire loop (small square grid, single Stars economy, city leveling, deterministic combat previews). Once a unit earns enough XP or claims a **Tactical Relic** from a map Ruin, it ascends into an **Awakened Specialist**—gaining a **1×/turn *Into the Breach* ability** that manipulates terrain, redirects enemy telegraphs, and triggers multi-step chain reactions.

### Visual Readability Philosophy
The world uses muted, earthy isometric pixel-diorama tiles (see [`ART_STYLE_GUIDE.md`](ART_STYLE_GUIDE.md)) so high-clarity tactical overlays pop immediately:
- **Telegraph Arrows:** Dashed neon-red/amber arrows hover over units locking in next turn's attacks; displacement previews render crisp curving arcs, destination ghosts, and impact/drown icons.
- **Elemental VFX:** Pixel-sharp cyan lightning, golden-white sky strikes, orange embers, pale-cyan frost crystals, and magenta-violet void pulls read cleanly against muted terrain.

---

## 2. Turn Structure & Resolution Order

Matches run on a compact square grid (**14×14** for fast duels, **16×16** standard, up to **20×20** for 4-player skirmishes) rendered in 2:1 isometric projection, with **one unit per tile** and **zero dice-roll RNG**.

Every round cycles through **4 fixed phases**:

### Phase 1: Upkeep & Hazard Tick (Start of Turn)
1. Collect **Star (`★`)** income from owned Cities, Trade Connections, Markets, and Embassies.
2. **Burning tiles tick:** Units standing on a Burning Forest or Ember tile take **`1` flat Fire damage** (`2` if *Oil-Soaked*).
3. **Fire lifecycle:** Each Burning Forest burns for **`2` turns**, spreads fire to **`1` orthogonal adjacent Forest** (deterministic seeded tie-break when multiple exist so previews/replays stay reproducible), then collapses into **Ash**.
4. Reset all **`1×/turn` Relic Abilities** and clear 1-turn temporary statuses (Smoke clouds dissipate, 1-turn Stun/Shields expire as specified).

### Phase 2: Player Economy & Tactics Phase (Free Order)
- **Economy Actions (inside owned territory):** Harvest resources, construct/upgrade tile buildings, research techs, choose City Level-Up forks, train units in unoccupied owned cities, or purchase **Unit Star Upgrades** directly on unit cards.
- **Tactical Actions:** Each unit gets **`1` Move** + **`1` Action** (standard *Polytopia* attack, `1×/turn` Relic Ability, Ruin claim, City capture, or Heal/Recover). Units with `Dash` can move and act on the same turn; units with `Escape` can move again after acting.
- **Live Combat & Displacement Preview:** Hovering any attack or Relic target executes a deterministic lookahead preview showing:
  - Exact final HP and retaliation damage
  - Push/pull destination path and **Bump (`+1` / `+2`)** icons on colliding units/obstacles
  - Lethal **Drown / Void / Burn** indicators
  - Whether the hit **cancels, shifts, or redirects** an enemy's telegraphed attack onto a new tile (including friendly fire onto other enemies!)
- **Smart Undo (`Undo Move`):** Unlimited undo for non-discovery moves (before uncovering new Fog of War tiles, claiming Ruins, or committing combat/economy RNG-equivalent reveals), mirroring *Into the Breach* so players can solve displacement puzzles without misclick penalties.

### Phase 3: Enemy Telegraph Execution (End-of-Turn Resolution)
- Enemy mobs and rival heavy units execute telegraphed attacks in **fixed priority order** (displayed as numbered badges `1`, `2`, `3` on the board so chain order is 100% predictable).
- A telegraphed unit fires at its **locked relative direction or locked target tile** (per attack type: directional charges/beams shift with the unit when pushed; lobbed arcs shift by the unit's displacement vector) — *even if pushed sideways onto its own allies or into empty air!*
- Units pushed into **Water**, **Void Chasms**, or **Lethal Collisions** die immediately during Phase 2 before Phase 3 fires.
- **Stunned**, **Frozen**, or **Smoked** attackers have their telegraphs cancelled for the turn.

### Phase 4: AI / Rival Movement & New Telegraphs
- Neutral mobs advance, guard ruins, and lock next turn's attack telegraphs against player units, buildings, or forests.
- Rival AI tribes take their 4X economy + combat turns; heavy/telegraphing rival units lock telegraphs for the next resolution cycle.
- **Multiplayer Overwatch/Intent Lock Rule (Future PvP):** Standard base attacks strike immediately; heavy *ITB* telegraphed abilities lock a target tile/vector that resolves after the opponent's counter-turn unless disrupted.

---

## 3. Dual Combat Math & Collision Rules

### 3.1 Standard Attack (*Polytopia* Clash)
Health-weighted deterministic math so wounded units hit softer and attack sequencing matters:

$$aF = \text{ATK} \times \frac{\text{HP}}{\text{maxHP}}, \qquad dF = \text{DEF} \times \frac{\text{HP}}{\text{maxHP}} \times \text{TerrainBonus}$$

$$\text{Damage} = \operatorname{round}\!\left(\frac{aF}{aF + dF} \times \text{ATK} \times 4.5\right)$$

$$\text{Retaliation} = \operatorname{round}\!\left(\frac{dF}{aF + dF} \times \text{DEF} \times 4.5\right)$$

**Standard Clash Rules:**
- **Retaliation** triggers only if the defender survives, has `DEF > 0`, and the attacker is within the defender's counterattack range.
- **Defense Multipliers (`TerrainBonus`):**
  - Default Open Field / Burning Forest / Ash: `×1.0`
  - Forest (with Hunting/Archery bonus), Mountain (with Climbing), Water (with Aquatism): `×1.5`
  - City (without Wall) with `Fortify` unit: `×1.5`
  - City with **City Wall** (`Fortify` unit): `×4.0`
- **Rounding:** Standard half-up integer rounding (`floor(x + 0.5)`), minimum `0`. If `aF + dF == 0`, damage is `0`.
- **Safe-Melee Kill:** Killing a melee defender with a melee unit advances the attacker onto the defender's tile (unless the tile is impassable or unsafe, or blocked by a special rule).

### 3.2 Special Ability (*Into the Breach* Flat Math)
- Always deals **fixed integer damage** (`1` to `4` flat), independent of attacker's current HP.
- Ignores standard `Fortify` defense multipliers (reduced only by explicit flat `Armor` stacks or elemental immunity).
- **Never triggers melee retaliation.**
- Applies displacement, terrain state change, or status effects in exact deterministic order: **Direct Damage → Terrain/Status Effect → Displacement → Bump/Hazard Resolution → Telegraph Update**.

### 3.3 Bump (Collision) & Chain Push Rules
- Pushing or pulling a unit into an impassable obstacle (**Mountain**, **City Wall**, **Solid Building**, **Map Edge** if walled, or **another Unit**) stops movement at the last open tile before the obstacle.
- **Bump Damage:** Deals **`+1` flat Bump damage** (`+2` with Kinetic / Forge / Sturdy bonuses, reduced by `-1` with Smithery Bump Resist, minimum `0`) to **both** the pushed unit and the struck unit/building.
- **Anchor / Push-Immune:** Units with `Anchor` (Veteran Defender) or `Push-Immune` (Dread Wyrm, unless hit by a 2-tile kinetic push) do not move; if another unit is pushed into them, the pushed unit still takes Bump damage.
- **Multi-Tile Push (`Push 2`):** Steps tile-by-tile (`step 1`, then `step 2`). Stops immediately on first collision or hazard drop (Water/Void kills immediately on entry).

---

## 4. Economy, Stars & Anti-Snowball Systems

### Single Currency: Stars (`★`)
- **Capital (Level 1):** Starts at **`2★/turn`** (`+1` Capital bonus + `1` Level).
- **Cities/Villages:** **`1★/turn` per City Level** (`0★` while occupied by an enemy or burning).
- **Trade Connections:** Linking a city to the Capital via Roads or Ports grants **`+1★/turn`** per connected city (and `+1` Population to both linked endpoints on first connection).
- **Markets:** **`+1★/turn`** per combined level of adjacent Sawmills, Windmills, and Forges.

### Tech Cost Formula (*Polytopia* Anti-Snowball)
$$\text{Tech Cost} = (\text{Tier} \times \text{Number of Cities}) + 4$$
- **Philosophy** reduces all future tech costs by **`33%`** (rounded up: `ceil(base_cost * 0.67)`).

### Unit Capacity & Awakening Cap
- **Unit Cap per City:** Each city supports units up to its **City Level** (excluding Independent spawned units).
- **Relic Awakening Cap:** A tribe starts with **`2` Awakening Slots**. Capacity rises by **`+1`** for each **Level 4+ City** (if Option B chosen) or each built **Grand Shrine**.
- **Drop-on-Death Relic Rule:** When an Awakened unit dies, its glowing **Relic Token** drops onto its tile (or nearest valid dry tile if drowned/voided). Any unit (friendly or enemy!) can step on it to claim/steal it.

### 5-Branch Tech Tree (15 Techs)

| Branch (Tier 1) | Tier 2 → Tier 3 (Path A) | Tier 2 → Tier 3 (Path B) |
| :--- | :--- | :--- |
| **Climbing** *(mountains, see ore)* | **Mining** *(Mine, Quarry)* → **Smithery** *(Swordsman, Forge, +1 Bump resist)* | **Meditation** *(Stone Temple, Brace bonus)* → **Philosophy** *(Mystic, Literacy -33% cost)* |
| **Fishing** *(fish, Port, Raft)* | **Sailing** *(Push-Scout Ship, Ocean)* → **Navigation** *(Shock Bomber, Starfish)* | **Ramming** *(Rammer Ship, wake push)* → **Aquatism** *(Water DEF `×1.5`, flood immunity)* |
| **Hunting** *(animals, Forest DEF)* | **Archery** *(Archer, Volley)* → **Spiritualism** *(Grow Forest, Extinguish Fire)* | **Forestry** *(Lumber Hut, Clear Forest)* → **Mathematics** *(Mortar, Sawmill)* |
| **Organization** *(fruit, crop)* | **Farming** *(Farm, Firebreak Trench)* → **Construction** *(Windmill, Burn Forest)* | **Strategy** *(Defender, Brace/Swap)* → **Diplomacy** *(Cloak, Embassy, Peace)* |
| **Riding** *(Rider, Road)* | **Roads** *(Connect cities, Move bonus)* → **Trade** *(Market, Relic Discount -2★)* | **Free Spirit** *(Temple, Disband for ★)* → **Chivalry** *(Knight, Destroy tile)* |

---

## 5. Map, Biomes & Interactive Terrain Hazards

| Terrain / State | Movement & Defense | Push / Special Interaction | Turn-End / Burn Lifecycle |
| :--- | :--- | :--- | :--- |
| **Open Field** | Move `1`, DEF `×1` | Standard landing tile | Holds Buildings, Roads, Ruins |
| **Desert / Beach** | Move `1`, DEF `×1` | Visual biome variants of Open Field; Beach borders Water | Standard |
| **Forest** | Move `1–2` (ends move unless Fleet), DEF `×1.5` *(with Hunting/Archery)* | Ignitable! Fire abilities instantly convert to **Burning Forest** | Normal until lit |
| **Burning Forest** | Move `1`, **DEF drops to `×1`** (strips cover) | Entering or pushed-into deals **`1` instant Fire dmg** | Deals **`1` Fire dmg** at turn start; spreads to **`1` orthogonal adjacent Forest**; collapses into **Ash** after `2` turns |
| **Ash / Scorched Tile** | Move `1`, DEF `×1` | No cover; Buildings built on Ash cost **`+1★`** until Cleared or Regrown | Cannot re-ignite; **Grow Forest** restores Forest |
| **Mountain** | Needs **Climbing**; DEF `×1.5`, Vision `2` | **Hard Bumper:** Pushing a unit *into* a Mountain deals **`+1` Bump dmg** (`+2` upgraded) and halts them adjacent | Fireproof |
| **Water / Deep Ocean** | Needs **Sailing** (Port/Raft/Ship) | **Hazard Kill:** Pushing a non-flying, non-amphibious unit into Water instantly **drowns** it (Heavy bosses take `4` plunge dmg & drop to `1` Move) | Instantly **extinguishes** Fire on units pushed in |
| **Ice / Cracked Ice** | Move `1` | `1st` impact/fire turns Ice → **Cracked Ice**; `2nd` hit shatters into **Water** | Fire melts Cracked Ice directly |
| **Void Rift / Chasm** | Flying only | Instant deletion for standard units/mobs; heavy bosses take `5` dmg & teleport to nearest dry tile | Absorbs spreading fire |
| **Smoke Cloud** *(overlay)* | Passable, DEF `×1` | **Cancels telegraphed attacks** of any unit inside | Lasts `1` turn (or `2` upgraded), smothers Fire |
| **Firebreak Trench** *(improvement)* | Slows enemy Move | Blocks spreading Forest fire; pushing units *into* Trench deals **`+1` stumble dmg** & locks `Escape` | Permanent earthwork |

---

## 6. Neutral & Enemy Fantasy Monsters (PvE Threats)

Classic fantasy monsters guard high-value Relic Ruins and prowl contested wilds, telegraphing their intent every turn:

| Monster | HP / ATK / DEF | MV / RNG | Telegraphed Behavior | Tactical Counterplay |
| :--- | :--- | :--- | :--- | :--- |
| **Dire Boar** | `10 / 2 / 1` | `2 / 1` | Straight **Tusk Charge** (`2` dmg + pushes target `1` tile back) | Push sideways into a tree or another monster so it charges them instead |
| **Flame Imp** | `6 / 1 / 0` | `2 / 1` | **Firebrand** ignites adjacent Forest or unit (`1` Fire dmg + Burning tile); **explodes in fire** on death (`1` dmg + ignite orthogonal neighbors) | Push into a cluster before killing—or dunk in Water to suppress explosion |
| **Goblin Sapper** | `8 / 2 / 0` | `1 / 2` | **Powder Keg** targeting a fixed offset tile (`2` dmg + `1`-tile knockback outward from impact) | Shove `1` tile left/right so its locked bomb splashes its allies |
| **Stone Troll** *(Ruin Guard)* | `16 / 3 / 3` | `1 / 1` | **Club Quake** hitting all `4` orthogonal neighbors for `2` dmg + `1` push | Lure near Mountain/Water; Freeze, Smoke, or Storm Conduit to cancel |
| **Chain Wraith** | `10 / 2 / 1` | `2 / 2` | **Spectral Hook** pulling target `1` tile toward a Chasm or Water | Swap/brace with Defender (`Anchor`), or pull Wraith into its own gap |
| **Cinder Dragon** *(Late Boss)* | `28 / 4 / 3` | `2 / 2` | **Dragon Breath** (`3` tiles straight, burning every Forest for `3` dmg); `Push-Immune` *unless* hit by `2`-tile kinetic push | Freeze, Smoke, or focus-fire with Void / Judgment / Kinetic+2 |

---

## 7. Playable Units, Progression & Upgrades

### 3-Stage Unit Growth Path
1. **Base (*Polytopia* Tier):** Standard HP-weighted attack, base movement, innate keywords.
2. **Veteran (`3` Kills, or `2` Kills + `1` Ruin/Capture):** Gains **`+5` max HP**, instant **`+5` HP heal**, and unlocks **Minor Passive Trait**.
3. **Awakened Specialist (Equipped with Map Relic or Promoted at Reliquary):** Unlocks **`1×/turn` Active Ability**, upgradeable with **Stars** directly on the unit card (Branch A and/or Branch B).

| Unit (`Cost`) | Base Stats *(HP/ATK/DEF/MV/RNG)* | Keywords | Veteran Trait | Signature Awakening (`1×/turn` Active) | Star Upgrades *(Unit Card)* |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Warrior** (`2★`) | `10 / 2 / 2 / 1 / 1` | `Dash`, `Fortify` | **Sturdy:** `+1` Bump dmg dealt | **Ram Punch** — `1` flat dmg + push `1` tile | **A (`5★`):** `+1` dmg · **B (`7★`):** Push `2` tiles |
| **Scout** (`2★`) | `8 / 1 / 1 / 2 / 1` | Vision `2`, `Dash` | **Fleet:** Ignores Forest slow | **Smoke Dash** — Leap `1` tile & drop Smoke | **A (`5★`):** Smoke lasts `2` turns · **B (`7★`):** `+1` push gust on landing |
| **Rider** (`3★`) | `10 / 2 / 1 / 2 / 1` | `Dash`, `Escape` | **Momentum:** `+1` dmg after moving `2+` | **Joust Skewer** — Charge through target, pushing `1` tile aside | **A (`6★`):** `+1` flat dmg · **B (`8★`):** Leaves Dust/Smoke behind |
| **Archer** (`3★`) | `10 / 2 / 1 / 1 / 2` | `Dash` | **Keen Eye:** `+1` Range on Mountains | **Ember Arrow** — `1` flat dmg + ignites tile/Forest | **A (`6★`):** Push `1` tile on hit · **B (`8★`):** Ignite `2`-tile line |
| **Defender** (`3★`) | `15 / 1 / 3 / 1 / 1` | `Fortify` | **Anchor:** Immune to push/pull | **Shield Brace** — Swap with adjacent ally *or* push adjacent foe `1` tile | **A (`6★`):** Grant ally `+1` Armor · **B (`7★`):** Push deals `2` dmg |
| **Swordsman** (`5★`) | `15 / 3 / 3 / 1 / 1` | `Dash` | **Executioner:** `+1` dmg vs Burning/Cracked | **Judgment Drop** — Jump `2` tiles, slam `2` flat dmg & push `4` neighbors outward `1` | **A (`7★`):** `+1` slam dmg · **B (`9★`):** Golden crater (Cracks Ice / clears Burn) |
| **Mortar** (`8★`) | `10 / 4 / 0 / 1 / 3` | `Stiff` | **Dialed In:** Never damages friendly buildings | **Shock Shell** — Arc over walls, `1` dmg center & push `4` orthogonal neighbors outward `1` | **A (`8★`):** `+2` dmg center · **B (`9★`):** Ignite center tile |
| **Mystic** (`5★`) | `10 / 0 / 1 / 1 / 1` | `Heal Others (+4)`, `Convert` | **Siphon:** Heals `+2` HP when canceling an attack | **Void Pull / Chain Arc** — Pull target `1` tile inward *or* chain lightning across wet/adjacent foes | **A (`7★`):** Pull all `4` neighbors `1` inward · **B (`9★`):** Apply Stun |

*Relic Flexibility:* Any unit can equip any Relic from a Ruin or Reliquary, replacing/supplementing its active with that Relic's `1×/turn` ability!

---

## 8. Dedicated Relic Library (6 Core Relics)

| Relic | Element / VFX | Exact `1×/turn` Active Effect | Range / Shape | Tactical Role |
| :--- | :--- | :--- | :--- | :--- |
| **Ember Torch** | Orange-gold flame burst | `1` flat dmg; ignites tile & Forest (`+1` DoT, strips cover, spreads, melts Ice) | Range `1–2` (`1` tile; upgrades to `3`-tile line) | Flush cover, chain-burn clusters, melt Ice |
| **Kinetic Gauntlet** | Crisp white-cyan wind wave | `1` flat dmg; shoves target `1` tile straight back (`+1` Bump if blocked; upgrades to `2` tiles) | Melee `1` (or `2`-tile gust) | Drown/Mountain bumps, telegraph disruption |
| **Storm Conduit** | Electric cyan jagged arc | `2` flat dmg to target + jumps `1` dmg to up to `2` adjacent/wet units; cancels telegraph on wet targets | Range `2` (chain lightning) | Punish clumps, wet-water combos |
| **Void Singularity** | Deep violet / neon-pink vortex | Target tile pulls all `4` orthogonal neighbors `1` tile inward (`+1` Bump each if colliding) | Range `2` (cross pull) | Group enemies for AoE/Fire, pull off walls |
| **Judgment Crest** | Golden-white vertical sky blade | `2` flat dmg center + pushes all `4` surrounding tiles `1` tile outward | Range `2` (radial push) | Emergency city point-defense |
| **Frost Sigil** | Pale-cyan crystal snap | Freezes target (locked, cancels telegraph, breaks on `1` dmg) & freezes Water beneath | Range `2` (`1` tile) | Lock bosses, build temporary Ice bridges |

---

## 9. Cities, Buildings & Ruins

### City Level-Up Binary Forks
Reaching Level `n` requires `n` Population and raises city income by `+1★/turn`:

| City Level | Option A | Option B |
| :--- | :--- | :--- |
| **Level 2** | **Workshop** (`+1★/turn`) | **Explorer** (roams fog revealing Ruins & contact Stars) |
| **Level 3** | **City Wall** (`×4` DEF for `Fortify` + hard Bump wall) | **Resources** (`+5★` instant) |
| **Level 4** | **Border Growth** (expands territory 1 ring outward) | **Relic Slot (`+1` Awakening Cap)** *(or `+3` Population)* |
| **Level 5+** | **Park** (`+250` score & `+1★/turn`) | **Titan / Super Unit** (`30 HP` juggernaut with innate `Push-Slam`) |

### Tile Buildings & Upgraded Counterparts

| Base Building (`Cost`) | Base Function | Upgraded Counterpart (`Cost`) | Upgrade & *ITB* Hazard Interaction |
| :--- | :--- | :--- | :--- |
| **Lumber Hut** (`3★`) | `+1` Pop on Forest | **Sawmill** (`6★`) | `+1` Pop per adjacent Lumber Hut; **Fireproof stone roof** |
| **Farm** (`5★`) | `+2` Pop on Crop | **Windmill** (`7★`) | `+1` Pop per adjacent Farm; boosts adjacent Market |
| **Mine** (`5★`) | `+2` Pop on Ore Mountain | **Forge** (`7★`) | `+2` Pop per adjacent Mine; adjacent friendly units gain **`+1` Bump dmg** |
| **Port** (`7★`) | `+1` Pop, embarks into Rafts | **War Harbor** (`9★`) | Embarked ships start with `+1` Armor or Push-Ram wake |
| **Market** (`6★`) | `+1★/turn` per level of adjacent Sawmill/Windmill/Forge | **Grand Exchange** (`10★`) | Range `2` *or* reduces nearby Relic Star Upgrades by `-2★` |
| **Watchpost** (`5★`) | Bumper obstacle; Vision `2` | **Overwatch Tower** (`8★`) | Auto-fires `1` ping dmg at first enemy pushed/moving into range per turn |
| **Reliquary** (`8★`) | Heals `+4` HP to adjacent units; swaps Relics cleanly | **Grand Shrine** (`12★`) | `+1` Awakening Cap; adjacent Veterans can forge a fresh Relic (`10★`) |
| **Road / Bridge** (`3★` / `5★`) | Faster move + City Star link | **Stone Causeway** (`6★`) | Fireproof; immune to cracking into Water |
| **Firebreak Trench** (`2★`) | Halts spreading fires | **Oil Moat** (`5★`) | Pushing a Burning unit in deals `+2` Blaze dmg instead of extinguishing |

### Map Ruins & Landmarks

| Ruin / Landmark | Guard | Reward |
| :--- | :--- | :--- |
| **Ancient Armory** | Guarded (`1` mob) | Guaranteed Tactical Relic (auto-equips if slot free, else drops pickup token) |
| **Elemental Brazier** | Guarded (Flame Imp) | Matching elemental resistance (e.g. Fireproof) + `1` free Relic Ability upgrade |
| **Forgotten Vault** | Light / None | `+10★` (`+12★` in contested border zones) |
| **Scholar's Obelisk** | Light / None | `1` Free Tech Unlock from lowest unresearched tier |
| **Abandoned Foundry** | Guarded (Stone Troll) | Instant Veteran Promotion (`+5 max HP` + Trait) + permanent `+1` flat dmg on specials |
| **Watchman's Spire** | None | Wide Fog reveal & pins all unvisited Ancient Armories |

---

## 10. Worked Turn 6 Golden-Path Test Scenario

This canonical turn serves as our **vertical-slice acceptance test** in headless simulation and UI:
1. **Board Setup:** Two Dire Boars near player's Sawmill (`Boar A: 8 HP` telegraphs `2`-dmg Tusk Charge into Sawmill; `Boar B: 6 HP` in front of a Forest; Mountain behind Boar A). Player controls Awakened Archer (`Ember Arrow`), Awakened Mortar (`Shock Shell`), and Base Warrior (`10 HP`) beside an unguarded Ancient Armory.
2. **Upkeep:** `+8★` collected; `1×/turn` flags reset.
3. **Economy:** Build Mine (`5★`) on adjacent Ore Mountain → Capital levels to `L3` → pick **City Wall**.
4. **Mortar (`Shock Shell`):** Targets empty tile between Boar A and Boar B → radial push shoves Boar A sideways away from Sawmill and Boar B backward into Forest.
5. **Archer (`Ember Arrow`):** Hits Boar B in Forest (`1` flat dmg → `5 HP`, ignites Forest, drops DEF from `×1.5` to `×1.0`).
6. **Warrior:** Moves onto Ancient Armory → claims **Kinetic Gauntlet** Relic, ascending to Awakened Warrior.
7. **End Turn Resolution:** Boar A's shifted Tusk Charge fires harmlessly; Burning Forest ticks `1` Fire dmg onto Boar B (`4 HP` left) and spreads to adjacent Forest.

---

## 11. Victory Conditions

- **Domination:** Capture all rival Capitals.
- **Glory:** First tribe to reach **`10,000` score** (Cities, Techs, Relics awakened, Mobs cleared, Hazard kills).
- **Perfection (Solo 30-Turn Challenge):** Highest score in `30` turns on a fixed map seed with multiplier bonuses for zero damaged buildings.
