# Amber Epoch — Overnight Build, QA & Telemetry Morning Report

**Build Target:** `D:\Amber Epoch\build\AmberEpoch.exe` (`203.41 MB`, sidecar `assets/ported_dex/sprites/` verified)  
**Engine:** Godot `4.7.2-stable` (Forward+, `TEXTURE_FILTER_NEAREST`, `amber_hd2d_theme.tres`)  
**Final Error Count:** **`0` errors | `0` failed checks** across `--import`, `BootValidator`, `qa_playthrough_bot.gd`, `overnight_qa_harness.gd`, `morning_visual_and_fps.gd`, and Windows release export.

---

## 1. Overnight Checklist (PASS / FIXED / FAILED)

| Status | Pillar / Check | Summary & Details |
| :--- | :--- | :--- |
| **PASS** | **1. Missing Data, Sprites & Cries Audit** | All 11 featured species (3 starters, 5 Honey-Tree exclusives: `amberglow`, `nectaraptor`, `resinmaw`, `cycadwing`, `gildodon`; 3 Weather exclusives: `ashenmaw`, `monsoodon`, `fulgurops`), all 46 Mesozoic cutouts (`96×96`, `0` alpha-halo pixels, `0` stray white-border pixels), all 46 deterministic `.wav` cries, all 565 `-6.0 dB` canon Pokémon `.ogg` cries (`611` total cries), all foraging items, and all held relics (`charred_relic`, `damp_amber_shard`, `conductive_core`, competitive staples) verified intact. |
| **PASS** | **2. Full Automated Regression Sweep** | `BootValidator`: **`PASSED (0 errors, 7,067 checks)`**. `qa_playthrough_bot.gd`: **`256 PASSED \| 0 FAILED`** (Lv. 5 2-move starters -> Lv. 6 STAB auto-learn; Split Pause Menu, 7-Pocket Bag, Summary Rename & Move Swap, Mission Log `[J]`; zero duplicate `"Check Route 1!"` barks & Rival Vex 3-stage reactivity; Aurora's House / Vex's House / Von Valencius's Lab / Med-Bay 1F & 2F warp & collision safety; Berry Stall, Berry Tree plant/water/shake, Honey Tree slather/trigger, Day/Night dusk lights, Weather interior muting & Arena hazard handoff). |
| **FIXED & PASS** | **3. Morning Visual Check Pack (`_visual_check\`)** | Captured and visually inspected all **6 requested screenshots** (+ bonus Night+Storm shot) at `1152×720`. Caught and fixed a lingering mission toast persisting after `MissionManager.reset_all_missions()` by adding `MissionManager.dismiss_active_toast()` in `autoload/mission_manager.gd`, then refreshed `02_hd2d_basalt_haven.png`. |
| **FIXED & PASS** | **5. Save/Load Round-Trip Stress Test** | Caught and fixed **two real JSON serialization bugs** in `scripts/core/game_state.gd`: (1) `missions["claimed_milestones"]` and `missions["progress"]` deserialized JSON numbers as `float` (`3.0`) instead of `int` (`3`), allowing milestones to be re-claimed after reload; (2) `rename_creature()` did not set `is_nicknamed`, and `_serialize_creature_dict()` / `_normalize_creature_dict()` dropped `"nickname"`. Re-run passed **`8 / 8`** round-trip assertions with zero data loss. |
| **PASS** | **6. 50-Match Headless PB Ranked AI Balance Sim** | Completed 50 real-time 1v1 matches (`--headless --fixed-fps 60`) across all 11 featured species (`471` moves fired, `6.69s` avg match duration, **`0` null-move errors, `0` broken cooldowns, `0` AI stalls, `0` timeouts**). See full Win-Rate table below. |
| **FIXED & PASS** | **7. Sprite, Audio, Resource Hygiene & Leak Audit** | Caught and fixed **3 broken `res://` asset references**: `overworld/route1_professor_intercept.gd` (`portrait_valencius.png` → `portraits/valencius_portrait.png`) and `scenes/props/hd2d_tree.gd` + `scripts/hd2d/hd2d_environment.gd` (`sand_path_bw2.png` → `stone_ruin_bw2.png`). Verified `0` missing `.import` sidecars, clean `--import --quit` (`IMPORT_EXIT=0`, `0` errors), and **`0` orphan nodes (`[0, 0, 0]`, growth `0`)** across 3 full scene-transition cycles (`Basalt Haven <-> Med-Bay 1F <-> Med-Bay 2F <-> Battle Arena`). |
| **PASS** | **8. Worst-Case Night + Amber Storm FPS Check** | Measured 180 live GPU frames in `basalt_haven.tscn` at **Night (`22:00`) + Amber Storm** (all dusk lanterns + storm particles + ACES bloom + shadows active): **`146.2 FPS` avg (`6.84 ms`)**, **`72.1 FPS` p95 (`13.87 ms`)**, **`70.0 FPS` min (`14.30 ms` worst frame)** — comfortably within the `16.67 ms` 60 FPS frame budget. |
| **PASS** | **Windows Release Export** | Re-exported `D:\Amber Epoch\build\AmberEpoch.exe` (`EXPORT_EXIT=0`, `203.41 MB`, sidecar `assets/ported_dex/sprites/` present). |

**Failed Items:** None (`0 FAILED`).

---

## 2. Exact Error Counts by Runner

| Suite / Command | Exit Code | Errors | Result |
| :--- | :---: | :---: | :--- |
| `godot --headless --path . --import --quit` | `0` | **`0`** | Clean reimport; all `.uid` & `.import` sidecars valid |
| `BootValidator` (`qa_playthrough_runner.tscn`) | `0` | **`0`** | `7,067` checks passed |
| `qa_playthrough_bot.gd` (Phases 1–4.22) | `0` | **`0`** | `256 PASSED \| 0 FAILED` |
| `overnight_qa_harness.tscn` (`--headless --fixed-fps 60`) | `0` | **`0`** | Save/Load (`8/8`) + 50-Match Sim + Orphan Audit (`0` leaks) |
| `morning_visual_and_fps.tscn` (GPU `1152×720`) | `0` | **`0`** | 7 PNGs captured + 180-frame Night+Storm FPS telemetry |
| `godot --headless --export-release "Windows Desktop"` | `0` | **`0`** | `AmberEpoch.exe` (`203.41 MB`, sidecar OK) |

---

## 3. Save/Load Round-Trip Stress Test Results

Tested full `save_game()` → full state wipe (`reset_for_new_game` + manager resets) → `load_game()` round-trip:

| Persistent Field | Status | Verified Value After Reload |
| :--- | :---: | :--- |
| `GameState.berry_plots` | **PASS** | `basalt_soil_1` (`oran_sap_berry`, `mulched=true`, `is_watered=true`, `stage=3`) + `route1_soil_2` |
| `GameState.honey_trees` | **PASS** | `basalt_honey_1` (`sweet_amber_honey`) + `route1_honey_2` (`spiced_honey_bait`, `HoneyTreeState.ATTRACTED`) |
| `GameState.missions` | **PASS** | Active `basalt_harvest` (`progress=3`), completed `["amber_sample_run", "route1_scout"]`, `total_completed_count=2`, `claimed_milestones=[3]` (strict `int`) |
| `GameState.world_time_hours` | **PASS** | `21.75` (Night phase preserved) |
| `GameState.current_weather` | **PASS** | `"amber_storm"` (synced to `WeatherManager`) |
| Custom Creature Nicknames | **PASS** | Party: `"PyroFang"`, `"TideFin"`; AmberBox: `"FernWing"` (`nickname`, `display_name`, `is_nicknamed=true`) |
| 2-Move Lv. 5 Starter Kit | **PASS** | `kindlony` Lv. 5 with exact `["scratch", "growl"]` (slots 3–4 empty) |

---

## 4. Headless PB Ranked 1v1 AI Balance Simulation (50 Matches, Lv. 25, `--fixed-fps 60`)

- **Total Matches:** `50` | **Avg Match Duration:** `6.69s` | **Total Moves Fired:** `471`
- **Null-Move Errors:** `0` | **Broken Cooldowns:** `0` | **AI Stall Incidents:** `0` | **Timeouts:** `0`

| Species | Tier / Origin | Matches | W–L | Win Rate | Avg Match Duration | Moves Fired |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| **`resinmaw`** | Honey-Tree Exclusive (505 BST) | 10 | 7–3 | **70.0%** | 6.68s | 44 |
| **`gildodon`** | Honey-Tree Ultra-Rare (540 BST) | 9 | 6–3 | **66.7%** | 10.53s | 54 |
| **`fulgurops`** | Weather Exclusive (Amber Storm) | 9 | 6–3 | **66.7%** | 9.97s | 61 |
| **`amberglow`** | Honey-Tree Exclusive (465 BST) | 9 | 5–4 | **55.6%** | 4.87s | 42 |
| **`nectaraptor`** | Honey-Tree Exclusive (490 BST) | 9 | 5–4 | **55.6%** | 5.48s | 34 |
| **`cycadwing`** | Honey-Tree Exclusive (495 BST) | 9 | 5–4 | **55.6%** | 2.86s | 21 |
| **`ashenmaw`** | Weather Exclusive (Ashfall) | 9 | 5–4 | **55.6%** | 6.69s | 51 |
| **`monsoodon`** | Weather Exclusive (Tropical Rain) | 9 | 5–4 | **55.6%** | 5.95s | 35 |
| **`kindlony`** | Stage-1 Fire Starter (~315 BST) | 9 | 2–7 | **22.2%** | 5.24s | 30 |
| **`finnyx`** | Stage-1 Water Starter (~315 BST) | 9 | 2–7 | **22.2%** | 3.38s | 32 |
| **`cycylo`** | Stage-1 Grass Starter (~315 BST) | 9 | 2–7 | **22.2%** | 11.94s | 67 |

**Balance Takeaway:**
- All three Stage-1 starters (`kindlony`, `finnyx`, `cycylo`) landed in an exact 3-way tie (`22.2%`, 2–7 each) against higher-BST rare species—strong internal starter parity (`cycylo`'s longer `11.94s` bouts reflect `Synthesis` sustain).
- Mid-tier exclusives (`amberglow`, `nectaraptor`, `cycadwing`, `ashenmaw`, `monsoodon`) all sit cleanly at `55.6%`.
- `resinmaw` (`70.0%`, 7–3) edges slightly ahead of ultra-rare `gildodon` (`66.7%`) and `fulgurops` (`66.7%`)—worth keeping an eye on if you want `gildodon` to hold the solo #1 spot, though nothing is broken or overtuned (no >75% outliers).

---

## 5. Scene-Transition Orphan Node & Resource Hygiene Audit

Repeated **3 full loops** of `basalt_haven.tscn` → `med_bay_interior.tscn` → `medbay_2f.tscn` → `arena_battle.tscn` → `basalt_haven.tscn`:

- **Baseline Orphan Nodes:** `0` | **Cycle Orphans:** `[0, 0, 0]` (**`0` growth**)
- **Baseline Active Nodes:** `39` | **Cycle Active Nodes:** `[39, 39, 39]` (**`0` growth**)
- **Audio Catalog:** `BGM = 30/30 | SFX = 40/40 | Jingles = 10/10 | Cries = 611 (46 Mesozoic .wav + 565 -6 dB Pokémon .ogg) | Missing slots: 0`
- **Sprite Hygiene:** `46/46` cutouts (`0` alpha-halo, `0` white-border) + `24/24` normalized Infinite Fusion cache PNGs (`0` alpha-halo), `0` missing `.import` sidecars.

---

## 6. Worst-Case Lighting & Weather FPS Telemetry (`basalt_haven.tscn`)

**Condition:** Night (`22:00`) + **Amber Storm** (all dusk lanterns, glowing windows & Med-Bay crest, storm rain/amber-spark particles, wet puddles, directional shadows, and ACES bloom active simultaneously at `1152×720`, VSync enabled).

| Metric (180 GPU Frames Sampled) | Measured Value | 60 FPS Target (`16.67 ms`) |
| :--- | :---: | :---: |
| **Average FPS** | **`146.2 FPS`** | PASS (`2.4×` headroom) |
| **Average Frame Time** | **`6.84 ms`** | PASS |
| **95th-Percentile FPS / Frame Time** | **`72.1 FPS` (`13.87 ms`)** | PASS |
| **Worst Frame Time (Min FPS)** | **`14.30 ms` (`70.0 FPS`)** | PASS (`< 16.67 ms`) |
| **Best Frame Time** | `1.24 ms` | — |
| **Total Draw Calls / Primitives** | `2,577` draws / `84,598` tris | Healthy (`192.71 MB` VRAM) |

**Tuning Takeaway:** No immediate particle-count or shadow-distance cuts needed—even the single slowest frame under Night + Amber Storm stayed under `14.30 ms` (`70.0 FPS`). If targeting low-power integrated GPUs later, merging static town cobblestone/fence props into a `MultiMeshInstance3D` would cut draw calls (`2,577`) by ~50%.

---

## 7. Generated Morning Visual Check Screenshots (`_visual_check\`)

All freshly captured at `1152×720` and verified clean:
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\02_hd2d_basalt_haven.png` — Basalt Haven (Day `10:00`, Clear)
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\02e_basalt_haven_dusk.png` — Basalt Haven (Dusk `18:30`, Golden Hour + Lanterns)
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\02f_basalt_haven_night.png` — Basalt Haven (Night `22:00`, Fireflies + Dusk Lights)
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\01d_hd2d_medbay_2f.png` — 2F Amber-Core Med-Bay Lounge (Kindle Guild, Tea Counter, Sparring Ring)
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\03_hd2d_pause_menu.png` — Split Obsidian/Gold Pause Menu over Basalt Haven
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\03b_hd2d_bag_menu.png` — 7-Pocket Pokémon Bag (`MEDS` tab)
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\02h_basalt_haven_night_storm.png` — Bonus: Worst-case Night (`22:00`) + Amber Storm benchmark frame

### Raw Telemetry Artifacts
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\overnight_headless_report.json`
- `D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\overnight_fps_report.json`
