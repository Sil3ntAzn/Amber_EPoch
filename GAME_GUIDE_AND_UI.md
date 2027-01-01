# Pokémon: Amber Epoch — Complete UI & Player Field Guide

Welcome to **Pokémon: Amber Epoch**, a **Pokémon Black 2 & White 2–style 2.5D** adventure set inside **Pangea Basin** — a modern high-tech region built within a living Mesozoic jungle where ancient dinosaurs, modern species, and **Infinite Fusion 2** DNA Splicing collide in **Real-Time Action-Arena Combat**.

---

## Bellwick and the old ore line

On the bridge between **Ochre Town** and **Galvona**, walk to the north lookout halfway across and speak to **Kit**. Ask about the last train to begin *The 8:17 to Sea*. Head west towards Galvona and turn north at the Bellwick sign before leaving the viaduct.

The Sound Archive stands on the east bank. The Whistle Works and Net Loft share the west bank. Both bridges cross the nursery, and Rib Pier extends into the water south of the Archive. Check the dispatch board by the Archive for visiting trainers’ forwarding addresses.

After you visit Bellwick you can return by Jurassic Mover. Use the **Field Kit [H]** to check local departures for Manaphy, Phione and Meloetta when their trails become available. You can also inspect the trail list from another town.

## Battle Tower

The registration desk shows which partners will enter. Singles takes the first three hatched party members and doubles takes the first four. Change your party order before registering. Everyone competes at level 50 and your original team returns when you leave the court.

The star on the floor display marks the next Kronos match. The fourth one takes place on floor 28. A loss sends you back to floor 1. Your best streak, total wins, Battle Points and Relic Shards stay on record.

## 1. Controls Quick Reference

### Overworld Exploration (2.5D World)
| Key / Input | Action |
|---|---|
| `WASD` / `Arrow Keys` | Walk across Towns, Cities, Routes, Bridges & Sanctuaries |
| `Shift` (Hold) | Sprint (Running Shoes) |
| `Space` / `Enter` / `Z` / `E` | Talk to NPCs, read Steles, enter **Hidden Grottos**, or summon **Legendary Sanctuaries** |
| `M` | Open the **Pangea Basin Town Map** (14 Towns/Cities, 23 Routes, 13 Legendary Sanctuaries + **Quetzal Fast-Travel**) |
| `H` | Open the in-game **Field Manual & Controls Guide** |

### Real-Time Action-Arena Combat (Amber Epoch RT)
| Key / Input | Action |
|---|---|
| `1`, `2`, `3`, `4` | Fire Move Slots 1–4 (Slot 2 / Beam Signature requires **100% Energy `★ READY!`**) |
| `G` or `Space` | **Timed Brace (0.5s window)** — Blocks **65% damage**, cancels knockback, triggers golden `PERFECT BRACE!`, and resets cooldown! |
| `Shift` | **Dodge Dash (1.5s CD)** — Quick evasive burst leaving Section 5 after-images |
| `Tab` | Toggle **AUTO** (AI weaves & fights while you call shots) vs **MANUAL** (`WASD` direct arena movement!) |
| **Style Dropdown** | Switch AI Strategy live: `Balanced`, `Fight`, `Dodge`, `Guard`, or `Keep-Away` |
| **Cast Amber** | Throw an Amber Relic mid-battle to bond with weakened wild creatures |

### BW2 Turn-Based Mode (Optional Toggle)
- Click **Combat: Amber Epoch RT** in the top bar anytime to switch to classic **BW2 Tactical Turn-Based** battles (still featuring beams, dynamic camera zooms, and the `G / Space` Timed Brace prompt on enemy attacks!).

---

## 2. Understanding the Unique Game UI

1. **Top Real-Time Battle HUD**:
   - **Gold `*` Nameplate (`#ffe680`)**: Identifies a **Shiny** creature (Curated 4-Color Palette + 4 orbiting golden star crosshairs).
   - **Warm-White HP Lag Trail**: Shows exact burst damage taken (holds `0.35s`, eases `0.45s`).
   - **Cyan → Gold Energy Bar (`0–100`)**: Charges `+14/sec`, `+6` on hit dealt, `+10` on hit taken. At `100`, your Signature Beam card glows gold (`★ READY!`).
   - **Ability Pill**: **Amber/Gold (`#8a6818`) with `★`** = Rare **Hidden Ability**; **Blue (`#2a3a5e`)** = Standard Ability.
   - **B2W2 Slide-In Ability Callout Plaque**: Slides beneath the top HUD whenever an ability activates.
2. **Amber Epoch VN/Pokémon Dialogue Box**:
   - Rounded dark-navy panel tinted to the active speaker's signature color, with floating Nameplate + Role Subtitle, framed pixel portrait with **talking bounce**, **cream expression emote pill** (`! ? ♪ ♥ ...`), punctuation pauses, and pitched character voice blips. Press `Space` while typing to finish a page instantly; press again to advance!
3. **DNA Splicer Lab (Infinite Fusion 2 Rules)**:
   - **Head** = `2/3` HP, SpA, SpD + Primary Type + Colors & Crest.
   - **Body** = `2/3` Atk, Def, Spd + Secondary Type + Silhouette & Tail.
   - **Prime Splice** keeps the higher level (+1) and higher IVs; **Double-Shiny Fusion** grants a permanent **`+1 Atk` bonus**!
   - **Helix Reverser** swaps Head ↔ Body without defusing; **Defuse** splits them safely back into your Primal Pack.
4. **Shinies, Hidden Grottos & B2W2 Shaking Tall Grass**:
   - **Let's Go Overworld Shiny Cue**: Roaming Shinies chime at `11.5` tiles, orbit 4 golden stars, and re-ping every `4.6s`.
   - **Hidden Grottos** (carved into north canyon cliff walls): Strictly grant **EITHER** a **Rare Shiny** (`shiny=true, hidden=false`) **XOR** a **Hidden Ability Rare** (`hidden=true, shiny=false`) **XOR** a **Prime Splicer** treasure!
   - **B2W2 Shaking Tall Grass**: Rustles violently with golden-emerald leaves every `8–14s` — step into it for a guaranteed rare Hidden Ability encounter!
5. **Gameplay Options (`Options` Menu — `O` key)**:
   - **Perfect 31 IVs (Zero Grinding)**: Forces `31/31/31/31/31/31` IVs on all existing party members and every future catch, starter, fossil revival, and fusion.
   - **Nuzlocke Mode**: Enforces **1 capture per Zone/Route** (with **Shiny Clause** exception!) and sends fainted creatures permanently to the **Fallen Memorial Box** (`☠ FALLEN`).
   - **Save slots** — Keep up to four journeys. The separate autosave remembers the slot it came from. Saving inside the Citadel preserves earned gates. Leaving the League or losing the challenge resets them.
   - **New Game+** — Beat the Champion, then select the star on the title screen. Choose an empty destination to keep the original journey. The new story begins in Basalt Haven with no badges. Your party and boxed Pokémon can return to AmberBox at Level 5 in their base forms, keeping Shinies and fusions. You can independently bring your Dex and unlocks, including money and TMs. Harder battles are optional and raise enemy levels by 20% per cycle, up to 60% and the level limit. Beat the Champion in the new journey to unlock the next cycle.

---

## 3. Running the Godot 4 Project & Importing Your Local Files (Windows)

1. Extract `amber_epoch_godot_v1.zip` and open `project.godot` in **Godot 4.3+**.
2. Press **F5** to launch `scenes/title_intro.tscn` → `scenes/fernhollow_camp.tscn` → `scenes/realtime_battle.tscn`.
3. To import all 200k+ custom fusion sprites & classic Pokémon audio from your local Windows drives (`D:\InfiniteFusion2` and `F:\PokemonAmberEpoch`):
   ```bash
   python tools/import_if2_and_amber_epoch.py --if2-dir "D:\InfiniteFusion2" --amber-dir "F:\PokemonAmberEpoch"
   ```
   *(Your 142 original Main Character & Professor Von Valencius sprites from `PokemonAmberEpoch-MainCharacters-Sprites.zip` are already pre-imported in `assets/characters/main_characters/` and `assets/portraits/`!)*
## 6. Exploration, NPCs, Side-Quests & Ground Items (`J` Key)
- **Exploration & Quest Journal (`J` / Journal Button)**: Tracks NPCs met, Ground Item Balls & buried Fossils found, Route Trainers defeated, Hidden Grottos charted, and active/completed Side-Quests.
- **Ground Item Balls (Visible Poké Ball Capsules)**: Classic red, amber, and purple item capsules sit across town corners, routes, bridges, and Ammonite Pier — walk up and press `SPACE` / `E` to pick them up!
- **Hidden Buried Ground Items (Dowsing Sparkles)**: Golden ground sparkles appear when you walk within 6.5 tiles of buried Fossils, Prime Splicers, or DNA Reversers. Press `SPACE` / `E` to dig them up!
- **26+ Interactive Townsfolk, Trainers & Specialists** (in the playable 6-zone slice, plus regional population blueprints across all 14 Towns & Cities in `data/world_npcs_and_quests.json`):
  - **Healers & Home**: Healer Tala (Fernhollow), Mom Clara (heals + gifts Jungle Herbs), Nurse Joy (Caldera Port).
  - **Specialists**: Dr. Soren's Fossil Revival Lab (revives found Fossils into Lv. 10 ★ Hidden Ability dinos), Master Kuro (Move Tutor / Primal Instinct stat training), Trader Pippa (in-game Ambershell trade), Engineer Nina (DNA Foundry quest), Gym Guide Clyde, Merchant Tomas.
  - **Route Trainers & Quests**: Rival Kael, Botanist Ivy, Ranger Cora, Syndicate Grunts, Warden Magmaron (1st Gym), Ace Climber Tark, Fisher Brine, Scout Milo, Prof. Von Valencius, and Sage Orin.
