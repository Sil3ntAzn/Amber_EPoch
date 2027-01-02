# Amber Epoch 1.10.7 • Field and battle review

![Stone crossing over the river gardens](Spans__lock.png)

These frames were rendered with Godot 4.7.2 at 1152 × 720. The scenes use the game's own sprites, materials, cameras, lighting and effects. The Windows build also ran separately with an isolated player profile.

## Full-size samples

| Area | Views |
| --- | --- |
| Expeditions | [Stone bridge](Spans__lock.png) · [Rope bridge](Spans__swing.png) · [Riverbank](Field__crumb.png) · [Circuit walk](Field__meter.png) |
| City and interiors | [Galvona City](Regions__sparkcrag_city.png) · [Von Valencius Lab](Buildings__basalt_valencius_lab.png) · [Bellwick loft](Homes__bellwick_loft.png) |
| Legendary approach | [Bell Tower with the restored wooden deck](Domain__ho_oh.png) |
| Battles | [Real time](realtime_01_meadow_clearing.png) · [Turn based](turn_based_01_meadow_clearing.png) · [Champion venue](realtime_17_league_champion.png) · [Recall beam](recall_01.png) |

## Contact sheets

| Capture set | Frames | Sheets |
| --- | ---: | --- |
| Regional scenes, details and night views | 43 | [Towns and routes](towns0.png) |
| Expedition sites and crossings | 41 | [Field](field0.png) |
| Interiors, gyms, grottos, landmarks and sanctuaries | 168 | [1](rooms0.png) · [2](rooms1.png) · [3](rooms2.png) |
| Legendary approaches | 166 | [1](domains0.png) · [2](domains1.png) · [3](domains2.png) |
| Battle stage comparisons | 44 | [Both modes](battles0.png) |
| Animation samples | 72 | [Field](river-motion0.png) · [Battle](motion0.png) |

The 534 full-size captures were checked for empty images and identical files. The field sequences sample eight fixed viewpoints. The battle comparison uses the same pair of fighters across 22 stage presentations per mode so scale, shadows and HUD clearance are easy to compare. The HUD can retain the original wild battle's field label during these changes. The action checks use simulated key presses with Standard difficulty, auto attacks off and auto guard off. Both modes registered damage. A separate trainer exchange records the recall beam and replacement.

Some locations share a base scene, including clinics and research branches. Captures use individual door identities for the furnishings and residents. The four archived test scenes are excluded. This review covers scene rendering and specific interactions. It does not represent a campaign playthrough or every encounter, move, weather state and camera angle.

## Repeating the checks

Use a separate save profile for these scenes. Some interiors request autosaves. In a fresh PowerShell session at the project root, use the Godot 4.7.2 console executable on PATH. The first scan produces the door inventory used by the rooms scan.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Force -Path .godot/visual-review-profile).FullName
$game = (Get-Command Godot*console.exe | Select-Object -First 1).Source
$opts = @('--path', '.', '--audio-driver', 'Dummy', '--resolution', '1152x720', '--fixed-fps', '60', '--disable-vsync')
& $game @opts res://tools/capture_dioramas.tscn
& $game @opts res://tools/capture_dioramas.tscn -- towns
& $game @opts res://tools/capture_dioramas.tscn -- rooms
& $game @opts res://tools/capture_dioramas.tscn -- domains
& $game @opts res://tools/capture_battle_motion.tscn
& $game @opts res://tools/verify_classic_turn_based_battle.tscn -- --recall-frames
& $game @opts res://tools/verify_battle_controls_ux.tscn
& $game @opts --headless res://tools/verify_regional_floorplans.tscn
```

Look under `.godot/{frames,towns,rooms,domains,arenas}107` for the new frames. Timing and weather can change their exact appearance. The floor-plan check passed across 119 interiors, 1,083 interactions and 166 routes and arenas. It now checks front-facing walkway triangles as well as movement bounds.
