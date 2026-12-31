# AMBER EPOCH — KINDLE ISLES WORLD & PROGRESSION BIBLE

> **Master Architectural & Narrative Blueprint**
> Synchronized 1:1 with `res://data/world_progression.json`, `res://scripts/core/story_flags.gd`, and the `WorldProgression` autoload (`res://autoload/world_progression.gd`).
> Compatible with PB Ranked real-time combat (`1v1`, `2v2`, and story-only `1v3` Trio Bosses) and *Pokémon Infinite Fusion* DNA Splicing rules.

---

## 1. Design Philosophy: "One Identity Per Town" & Metroidvania-Lite Loop

Every settlement across the **Kindle Isles** owns **one unmistakable prehistoric identity, one core gameplay utility, and one reason to revisit** as traversal Key Items unlock new back-paths:

- **No Homogenized Hubs**: Starting town **Basalt Haven** intentionally keeps a cozy classic Pokémon starter-village layout (Player's House, Rival Rory's House, Prof. von Valencius's Lab, village cottages, and your customizable **Basalt Haven Outpost** cabin) — omitting any Med-Bay, Berry Stall, Warden Trial, Wheelworks, or Tech-Mart so the player is propelled north through **Route 1 (Cycad Trail)** toward **Ochre Town** and **Galvona City**.
- **Skyscraper Metropolis & Villain HQ**: **Galvona City** anchors the region's urban skyline with **Amber Exchange Tower**, **Skyline Tower NE**, **Galvona Guildhall**, **Med-Bay**, **Tech-Mart**, **Berry & Sap Stall**, and the towering **Preservation Society HQ** (complete with Corporate Reception, Tactical Holo-Map War Room, East R&D Wing with Med-Pod & Vault Cache, and the North Executive Command Dais).
- **Prehistoric Traversal Loop**: The central towns form a connected ring spanning **Triassic -> Jurassic -> Cretaceous** biomes. Four non-HM Key Items gate shortcuts, hidden fossil alcoves, and late-game dungeons without consuming move slots:
  1. **`KEY_PALEO_BIKE`** (*Amber-Drive Paleo-Bike*, earned in **Ochre Town** after the Preservation Society Bike Heist): Scales muddy volcanic slopes & amber-crystal ramps (`1.7×` overworld speed, `[Space]` Acro-Hop).
  2. **`KEY_AMBER_CUTTER`** (*Amber-Edge Cutter*, earned after **Trial #2 in Fernhollow**): Clears dense Triassic cycad briars blocking forest shortcuts and Hidden Base vents.
  3. **`KEY_TIDE_RAFT`** (*Tide-Strider Raft*, earned after **Trial #4 in Galvona**): Crosses geothermal bays, marsh channels, and the Jurassic sea strait to **Kilnwick**.
  4. **`KEY_CLIFF_CLAW`** (*Obsidian Cliff Claw*, earned after **Trial #6 in Whitecap Village**): Scales sheer basalt cliff faces leading to **Pteros Peak**, **Steamworks**, **The Caldera**, and **Camp Cretacea**.

---

## 2. Kindle Isles Master Town Directory (9 Settlements, 8 Warden Trials)

| # | Town / Settlement | Era & Biome | Signature Utility Building(s) | Warden Trial & Warden | Unlock Gate |
|---|---|---|---|---|---|
| 0 | **Basalt Haven** (`basalt_haven`) | Triassic Basin (Volcanic Coastal Village) | Player's House (Mom heals), Rival Rory's House, **Professor Buckland's Lab** (Starter Showcase: Kindlony, Finnyx, Cycylo) | *None* (Starting Town — zero Trial, zero Wheelworks, zero standalone Tech-Mart) | Start of Journey |
| 1 | **Ochre Town** (`ochrebasin`) | Triassic Steppe (Ochre Quarry Hub) | **Med-Bay + Town Quest Board**, **Tech-Mart**, **Basalt Wheelworks** (Master Cog's `1,000,000G` gag + Preservation Society Bike Heist) | **Trial #1 — Warden Monty** (Rock / Ground, Lv. 14) | `HAS_STARTER` via Route 1 |
| 2 | **Fernhollow** (`fernhollow`) | Triassic–Jurassic Canopy (Misty Redwood Hollow) | **Battle Dojo** (sparring, AI behavior drills, Move Reminder), Med-Bay + Quest Board | **Trial #2 — Warden Moss** (Grass / Bug, Lv. 22) | `APEX_TRIAL_1_CLEARED` + `KEY_PALEO_BIKE` |
| 3 | **Bogstilt** (`bogstilt`) | Jurassic Marsh (Stilted Amber Bayou) | **Fossil & Resonance Splicer Lab** (fossil revival & early Infinite Fusion research), Med-Bay + Quest Board | **Trial #3 — Warden Silt** (Water / Poison, Lv. 30) | `APEX_TRIAL_2_CLEARED` + `KEY_AMBER_CUTTER` |
| 4 | **Galvona** (`sparkcrag`) | Jurassic Spire (Geothermal Trade Hub) | **Galvona Trading Post** (central department market) + **Hidden Preservation Society Base** underneath, Med-Bay + Quest Board | **Trial #4 — Warden Volt** (Electric / Steel, Lv. 38) | `APEX_TRIAL_3_CLEARED` |
| 5 | **Kilnwick** (`ashcradle`) | Jurassic–Cretaceous Caldera (Warm Volcanic Basin) | **Nursery & Hatchery** (egg & fossil incubation, breeding), Med-Bay + Quest Board | **Trial #5 — Warden Cinder** (Fire / Dragon, Lv. 45) | `APEX_TRIAL_4_CLEARED` + `KEY_TIDE_RAFT` |
| 6 | **Whitecap Village** (`frosthearth`) | Cretaceous Highlands (Glacial Hot-Springs) | **Relic Crafter & Move Tutor** (custom Held Relics & tutor techniques), Med-Bay + Quest Board | **Trial #6 — Warden Glacia** (Ice / Psychic, Lv. 52) | `APEX_TRIAL_5_CLEARED` + `ACT2_FUSE_CRUCIBLE_CLEARED` |
| 7 | **Pteros Peak** (`drakeperch`) | Cretaceous Aerie (Basalt Sky-Cliffs) | **Steamworks** & **Fuse Crucible** gateway, Med-Bay + Quest Board | **Trial #7 — Warden Zephyr** (Flying / Rock, Lv. 58) & **Trial #8 — Grand Warden Ernest** (Ancient / Dragon, Lv. 64) | `APEX_TRIAL_6_CLEARED` + `KEY_CLIFF_CLAW` |
| 8 | **Camp Cretacea** (`rimwatch_camp`) | Cretaceous Summit (Caldera Rim Citadel) | **Circuit Council Checkpoint**, **Apex Cup**, & **Battle Tower** (Post-Game PB Ranked 1v1/2v2 ladder) | **Circuit Council (Elite 4) & Apex Cup Champion** (Lv. 68–75) | `ALL_8_TRIALS_CLEARED` + `ACT3_WORLDHEARTH_STABILIZED` |

---

## 3. Routes 1–11 & Prehistoric Traversal Graph

| Route | Name | Connection | Era / Biome | Lv. Range | Traversal Gate & Shortcuts | Key Narrative Events |
|---|---|---|---|---|---|---|
| **Route 1** | Cycad Trail | Basalt Haven -> Ochre Town | Triassic Meadow | 3–8 | Starter Gate (`HAS_STARTER`); Amber Cutter shortcut to Amber Hollow | Professor Buckland intercept (pre-starter); **Rival Rory Ambush #1** at exit; Preservation Society Grunts fleeing with Paleo-Bike |
| **Route 2** | Ochre Gorge & Amber Spine Pass | Ochre Town -> Fernhollow / Bogstilt | Triassic Canyon / Cavern | 10–16 | Muddy Volcanic Slope (`KEY_PALEO_BIKE`); one-way hop ledges | **Amber Spine Pass**: Preservation Society first fossil-dig raid (claim first Ancient Fossil) & **Rival Rory Cavern Exit Ambush** (`AMBER_SPINE_CLEARED`) |
| **Route 3** | Briarwood Canopy | Fernhollow -> Bogstilt | Triassic–Jurassic Forest | 17–24 | Cycad Briar Wall (`KEY_AMBER_CUTTER`) | First Resonance Splicer field test; Preservation Society scouts harvesting sap conduits |
| **Route 4** | Siltwater Causeway | Bogstilt -> Galvona | Jurassic Bayou | 25–31 | Open boardwalk; Tide Raft cove hides Rare Relic | **Rival Rory Ambush #3** on suspended timber bridge; Preservation Society cargo interception |
| **Route 5** | Conduit Ridge | Galvona -> Ochre Town *(Loop Shortcut)* | Jurassic Basalt Steppe | 26–33 | Amber Ramp (`KEY_PALEO_BIKE`) + Briars (`KEY_AMBER_CUTTER`) | Metroidvania loop back to early towns for high-tier fossil digs & Quest Board turn-ins |
| **Route 6** | Boiling Strait | Galvona -> Kilnwick | Jurassic Geothermal Sea | 34–41 | Geothermal Channel (`KEY_TIDE_RAFT`) | Preservation Society sea-barge skirmish en route to caldera |
| **Route 7** | Cinder Ascent | Kilnwick -> Fuse Crucible Approach | Cretaceous Lava Terrace | 41–47 | Open basalt road; Cliff Claw ledge hides Dragon Fossil | **Fuse Crucible Siege** — Scripted **2v2 Double Battle** alongside Rival Rory vs. Foreman Angus & Dr. Webb |
| **Route 8** | Rimeglass Pass *(Caldera Lower Tunnels)* | Kilnwick -> Whitecap Village | Cretaceous Alpine Thermal | 46–52 | `KEY_PALEO_BIKE` / `KEY_AMBER_CUTTER` (`WORLDHEARTH_LOWER_CROSSED`) | Central mountain spine lower tunnels linking Galvona, Kilnwick & Whitecap Village |
| **Route 9** | Talonshear Crags | Whitecap Village -> Pteros Peak | Cretaceous Basalt Cliffs | 52–58 | Sheer Basalt Wall (`KEY_CLIFF_CLAW`) | Steep vertical climbing trail with aerial Mesozoic ambushes |
| **Route 10** | Caldera Ridge *(Upper Switchbacks)* | Pteros Peak -> The Caldera | Cretaceous Magma Summit | 58–65 | `KEY_CLIFF_CLAW` + blizzard/ash transitions (`WORLDHEARTH_SUMMIT_CLEARED`) | Act III Climax summit climb into **The Caldera** (**Story-Only `1v3` Trio Fusion Boss**) |
| **Route 11** | **Caldera Ascent** *(Pre-League Gauntlet)* | Pteros Peak -> Camp Cretacea | Cretaceous Caldera Ridge | 64–70 | `KEY_PALEO_BIKE` + `KEY_CLIFF_CLAW` + `KEY_TIDE_RAFT` (`CALDERA_ASCENT_CLEARED`) | Elite trainer gauntlet, rare late-game prehistoric spawns & **Final Rival Rory Summit Gate Test** |

---

## 4. The Three Classic Mountain Paths (Kindle Isles Spine)

To anchor the region's vertical exploration and Metroidvania-lite pacing, three signature mountain paths punctuate Acts I, II, and III:

| Mountain Path | Classic Archetype | Act(s) | Connects | Required Key Items | Design & Story Beats | Story Flag(s) |
|---|---|---|---|---|---|---|
| **Amber Spine Pass** (`amber_spine_pass`) | *Mt. Moon* Equivalent | Act I | Ochre Town -> Fernhollow / Bogstilt | `KEY_PALEO_BIKE` *(optional `KEY_AMBER_CUTTER`)* | Winding volcanic cliff trail + glowing amber cavern with one-way hop-down ledges for fast backtracking. First **Preservation Society** fossil-dig raid (protect researcher + claim your first choice of **Ancient Fossil**), followed by **Rival Rory's** bottleneck ambush right outside the far cavern exit. | `StoryFlags.AMBER_SPINE_CLEARED` |
| **Caldera Ridge** (`worldhearth_ridge`) | *Mt. Coronet* Equivalent | Acts II & III | Central Spine: Galvona <-> Kilnwick <-> Whitecap Village -> **The Caldera** | **Lower (Act II)**: `KEY_PALEO_BIKE` / `KEY_AMBER_CUTTER`; **Upper (Act III)**: `KEY_CLIFF_CLAW` | Bisects the entire Kindle Isles. **Lower Tunnels** bridge the central Jurassic towns mid-game; **Upper Switchbacks** scale sheer basalt cliffs through blizzard/ash weather transitions straight to the volcanic summit (**The Caldera**) for the **Story-Only `1v3` Trio Fusion Boss Encounter** (`STORY_TRIO_BOSS_1V3`). | `StoryFlags.WORLDHEARTH_LOWER_CROSSED`, `StoryFlags.WORLDHEARTH_SUMMIT_CLEARED` |
| **Caldera Ascent** (`caldera_ascent`) | *Victory Road* Equivalent | Act III Finale | Pteros Peak -> Camp Cretacea | `KEY_PALEO_BIKE` + `KEY_CLIFF_CLAW` + `KEY_TIDE_RAFT` | Rugged multi-tier volcanic mountain-and-cavern gauntlet combining amber jump ramps, sheer cliff faces, and subterranean magma-cooled river crossings, lined with elite trainers and rare late-game prehistoric spawns. Culminates in **Rival Rory's Final Pre-League Test** at the summit gate before Camp Cretacea. | `StoryFlags.CALDERA_ASCENT_CLEARED` |

---

## 5. Major Prehistoric Landmarks & Dungeons

1. **Amber Hollow** (`amber_hollow`, Route 1 — *Optional / `KEY_AMBER_CUTTER`*): Secret crystalline grotto with rare Triassic starters' held items and high-odds Shiny/Honey encounters.
2. **Basalt Wheelworks** (`basalt_wheelworks`, Ochre Town — *Act I*): Master Cog's workshop featuring the classic `1,000,000G` price gag (`999,999G` wallet cap) and the **Preservation Society Paleo-Bike Heist** questline.
3. **Fossil & Resonance Splicer Lab** (`fossil_splicer_sanctuary`, Bogstilt — *Act II*): Restores excavated Triassic/Jurassic/Cretaceous fossils and unlocks player **Infinite Fusion** splicing.
4. **Galvona Trading Post** (`sparkcrag_trading_post`, Galvona — *Act II*): Multi-floor central department market selling TMs, specialty Capture Orbs, berries, and battle items.
5. **Hidden Preservation Society Base** (`hidden_talon_base`, beneath Galvona Trading Post — *Act II*): Secret subterranean bunker behind a rigged fossil display switch; houses stolen Splicers and the first **Preservation Society Admin** boss fight.
6. **Steamworks** (`geyserwind_hall`, Pteros Peak — *Act III*): Ancient wind-carved amphitheater where the **Accord** between humans and prehistoric Titans was originally forged; houses Trial #8.
7. **Fuse Crucible** (`fuse_crucible`, between Kilnwick & Pteros Peak — *Act II Finale*): High-energy amber resonance chamber seized by Preservation Society; site of the scripted **2v2 Double Battle** with Rival Rory and the first 1v1 clash with Preservation Society's Leader.
8. **The Caldera** (`the_worldhearth`, deep beneath Pteros Peak Caldera — *Act III Climax*): Living geothermal heart of the Kindle Isles where the **Three Legendary Fossils** are force-fused into an unstable **Legendary Trio Fusion** (`STORY_TRIO_BOSS_1V3`).
9. **Apex Cup Citadel & Battle Tower** (`apex_cup_citadel`, Camp Cretacea — *Climax & Post-Game*): Houses the **Circuit Council** (Elite 4), **Apex Cup** championship arena, and endless **Battle Tower** PB Ranked 1v1/2v2 formats.

---

## 6. Three-Act Mesozoic Narrative Arc (`StoryFlags.gd`)

### Act I — The Triassic Awakening (*Trials 1–2: Basalt Haven, Ochre Town, Amber Spine Pass, Fernhollow*)
- **Spark of the Journey**: Aurora wakes in Basalt Haven, visits **Professor Buckland (von Valencius)**'s sunlit Paleo-Lab, selects **Kindlony**, **Finnyx**, or **Cycylo** (`HAS_STARTER`), and faces **Rival Rory**'s first test (`DEFEATED_VEX_R1`).
- **Petty Heists & Early Friction**: Crossing Route 1's stone arch into **Ochre Town**, Aurora encounters **Preservation Society Grunts** running brazen raids—stealing Master Cog's prototype **Amber-Drive Paleo-Bike** (`BIKE_HEIST_CLEARED` -> `KEY_PALEO_BIKE`).
- **Amber Spine Pass (*Mt. Moon* Equivalent)**: Winding up the volcanic cliff trail and glowing amber cavern (with one-way hop ledges for fast backtracking), Aurora stops **Preservation Society's first fossil-dig raid** to protect a researcher, claims her first choice of **Ancient Fossil**, and faces **Rival Rory's bottleneck ambush** right outside the far cavern exit (`AMBER_SPINE_CLEARED`).
- **Act I Finale**: Clearing **Trial #1 (Warden Monty)** and **Trial #2 (Warden Moss)** unlocks `KEY_AMBER_CUTTER` and reveals Preservation Society's interest in ancient splicing technology (`ACT1_TRIASSIC_COMPLETE`).

### Act II — The Jurassic Escalation (*Trials 3–5: Bogstilt, Galvona, Caldera Lower Tunnels, Kilnwick*)
- **Resonance Splicers & The Accord**: In **Bogstilt**, Professor Buckland's colleagues explain the **Accord**—the ancient pact keeping the **Three Legendary Fossils** (`Ignisaur Prime`, `Voltrax Prime`, `K-Pg Apex`) separate so the Kindle Isles' volcanic crust stays stable.
- **Hidden Preservation Society Base & Caldera Ridge Lower Tunnels**: Beneath **Galvona Trading Post**, Aurora uncovers **Preservation Society's Hidden Base** (`ACT2_HIDDEN_BASE_FOUND`), defeats **Preservation Society Foreman Angus** (`ACT2_ADMIN_KORR_BASE_DEFEATED`), and traverses the **Lower Tunnels of Caldera Ridge** (`KEY_PALEO_BIKE` / `KEY_AMBER_CUTTER` -> `WORLDHEARTH_LOWER_CROSSED`) linking Galvona, Kilnwick, and Whitecap Village.
- **Fuse Crucible Siege (Act II Climax)**: Preservation Society seizes the **Fuse Crucible** (`ACT2_FUSE_CRUCIBLE_SIEGE`). **Rival Rory** fights shoulder-to-shoulder with Aurora in a **scripted 2v2 Double Battle (`DOUBLES_2V2`)** against **Foreman Angus & Dr. Webb** (`ACT2_VEX_CRUCIBLE_2V2_CLEARED`), followed immediately by Aurora's intense **1v1 clash** against **Preservation Society Leader Dr. March** (`ACT2_TALON_LEADER_CLASH_1V1`), who escapes toward the Cretaceous summit (`ACT2_FUSE_CRUCIBLE_CLEARED`).

### Act III — The Cretaceous Climax (*Trials 6–8: Whitecap Village, Pteros Peak, Caldera Summit -> Caldera Ascent -> Camp Cretacea*)
- **The Highlands Ascent**: Armed with `KEY_CLIFF_CLAW` from **Whitecap Village** (Trial #6), Aurora climbs to **Pteros Peak** and **Steamworks** (Trials #7–#8) as volcanic tremors shake the archipelago.
- **Caldera Ridge Upper Switchbacks & Summit (*Mt. Coronet* Equivalent)**: Scaling sheer basalt walls through blizzard/ash weather transitions to **The Caldera**, Aurora confronts Preservation Society's unstable **Legendary Trio Fusion** in the **Story-Only `1v3` Boss Encounter (`STORY_TRIO_BOSS_1V3`)** featuring **3 independent boss health bars and synchronized elemental assaults** (`WORLDHEARTH_SUMMIT_CLEARED` / `ACT3_WORLDHEARTH_STABILIZED`). *(Strict Rule: Outside this scripted story climax, any player-owned or standard Trio Fusion counts as **1 single creature with 1 HP bar** under Infinite Fusion rules.)*
- **Caldera Ascent (*Victory Road* Equivalent) & The Final Rival Gate**: Navigating the multi-tier volcanic ridge using `KEY_PALEO_BIKE` (amber jump ramps), `KEY_CLIFF_CLAW` (cliff faces), and `KEY_TIDE_RAFT` (magma-cooled subterranean rivers), Aurora battles elite trainers and passes **Rival Rory's Final Pre-League Test** at the summit gate (`CALDERA_ASCENT_CLEARED` / `ACT3_VEX_RIMWATCH_FINAL_DUEL`) before entering **Camp Cretacea** for the **Circuit Council** and **Apex Cup** (`ACT3_APEX_CUP_CHAMPION`).

---

## 7. Post-Game Expansions, 154 Canon Domains & Classic Homage Chronicles

1. **The Fractured Sky (`WorldhearthObservatory.tscn`)**: Post-Caldera Ultra Beast skylight breaches (Waves 1 & 2, Rival Rory's Lv. 60 Poipole gift, and Summit Boss Guzzlord Lv. 75).
2. **Echoes of the Accord & 154 Canon Legendary Domains (`ObsidianOssuary.tscn`)**: Archivist Basil's 4-tier Chrono-Rift Archway spanning Waves 1–5 1-for-1 HD-2D Legendary Domains, Primal/Origin/Fusion form items, and the **Megalo Tower Summit Ultra Necrozma (Lv. 85)** boss gate (`ultra_necrozma_defeated` awards `N-Solarizer`, `N-Lunarizer`, `Ultranecrozium Z` & unlocks catchable base Necrozma).
3. **Operation Synapse — "The Shadow in the Amber" (`BasaltChasmChronoRift.tscn`)**: Post-Champion 4-Act epilogue triggered via Prof. von Valencius's lab comms in Basalt Haven — log 10 of 37 Swarm bio-forms for the **Synapse Dampener**, sever 3 Synapse Spires, defeat **#093 Swarmlord (Lv. 85)** for the **Synapse Medal**, and hunt 5 Lv. 88–95 **Mythic Rift Echoes** on the World Map.
4. **Classic Homage Events & Superbosses**: Sleeping **Chonk 2.0** (Route 1 Eastern Bridge — 50% Shiny chance, awakened by NW Shrine's Amber Flute), **Shiny Red Gyarados** & **Champion Alder's Beach Cottage** (Port Nautilus), **Wielder Volo + Giratina** (Kindle Museum East Wing), **Champion Cynthia's Coastal Villa**, **Static Shiny Haxorus** (Amber Preserve Sanctuary), **Relic Volcarona** (Galvona Sanctum), and the **Hallowed Spiritomb Cairn** (Bone Cathedral + Caldera Flats Odd Keystone).

---

## 8. Infinite Fusion-Style Med-Bay Town Quest Board (`QuestBoardUI.gd`)

Every **Med-Bay** across the Kindle Isles houses an interactable **Town Quest Board** (`MedBayTownQuestBoard`) powered by `WorldProgression.gd`. Each town offers local prehistoric contracts tied to its biome and utility—rewarding **Resonance Splicers**, **Held Relics**, **rare Capture Orbs**, **foraging supplies**, and **Kindle Isles lore** without cluttering the main story path.
