# Amber Epoch v1.10.6

After a catch, finish the nickname prompt and pick a main sprite. **Use Sprite** applies to this partner. **Set Default** also sets the species or fusion preference. **Keep** or Esc leaves the choice alone. The same gallery is available from Summary and the Paleodex. In the Dex, use Tab, Shift+Tab or the target button to switch between the default and individual party or box members.

## Field requests

Open **Field Kit → Island stories → Field requests**. The list shows where to depart, progress, partner needs and payouts. Return from a trip with Esc. The next trip resumes from the last completed stop. You keep every partner you bring.

| Request | Departure | Requirement | Job reward |
| --- | --- | --- | --- |
| A left foot twice | Basalt Haven | Starter | 3 Jungle Herbs |
| The bread thief | Fernhollow | 1 emblem, Water partner | 2 Sweet Strawberries |
| A bill for thunder | Galvona City | 2 emblems, Lv. 22 duel | 2 Exp. Candies M |
| The bell under the bog | Bogstilt | 3 emblems | 2 Revives |
| The missing negative | Port Nautilus | 5 emblems, fused partner | 3 Full Restores |
| Room for six | Port Nautilus | Champion, The missing negative, Lv. 74 duel | 2 Max Revives |

Each job pays credits and one ranch upgrade. Your second stamp adds two DNA Splicers, the fourth adds two Rare Candies and the sixth adds twelve Relic Shards.

## Art sources and verification

The November 2026 Full Sprite Pack 1–132 and the existing Infinite Fusion library supply the community artwork. The picker uses exact tags and credits from Sprite_Credits.csv where matched. A missing artist credit uses the community label. The three binary files contain just the additional PNGs and use stable keys with a content suffix. The pre-existing sprite PAK stays unchanged. Generated references use native-resolution illustrated poses and palettes. These use shared anatomical constructions, with species-specific recipes and separate designs for registered trios. See the [community spriting guidelines](https://hackmd.io/%40PIF-Staff/SpritingGuidelines) for background on proportions and outlines.

[Import report](import.json) · [Catch screen](catch106.png) · [Individual selection](owned106.png) · [Field visit](request_crumb.png) · [Scene review](overall106.png) · [Triple examples](myth_triples.png)

- 255,267 production files checked. 243,924 matches to the installed collection, five repeated images and one placeholder were skipped.
- 11,337 new distinct images verified by decoding the stored bytes. 10,492 can be selected for matching parents. The remaining 845 are stored with their original numbers and stay unassigned until the correct parents are supported. The pack's working directory, UI, icons, eggs and other non-battler resources are excluded.
- Duplicate detection compares visible RGBA at game resolution, ignoring padding, placement and hidden color. It does not collapse different visible pixels or group similar poses. Five damaged profile chunks were ignored after checking the PNGs' image data. The input ZIP was read only.

Reproduce from the project root with Python, Pillow and NumPy. Use the original ZIP and original installed PAK.

```powershell
python tools/scan_sprite_pack.py archive $zip .godot/archive106.tsv
python tools/scan_sprite_pack.py installed build/windows/ported_dex_sprites.pak .godot/installed106.tsv
python tools/import_sprite_pack.py $zip .godot/archive106.tsv .godot/installed106.tsv --verify
```

## QA scope

These are isolated Godot simulations. Some scenes use keyboard and mouse events, some directly supply battle contexts, quest prerequisites and item stock. Combat and capture tests use accelerated timing. The tests do not establish uninterrupted human completion, natural encounter odds, or balance for every party.

| Check | Result |
| --- | --- |
| New gallery entries | 10,492 rendered and reselected |
| Catch gallery | 23 checks, including storage, cancel, nickname, Dex and save/load |
| Sprite coverage | 821 species, 30 triples, 2,223 sampled dual orientations |
| Picker and party | 142 checks, including one HP pool and a player attack in each mode |
| Keyboard and mouse scenarios | 85 checks, opening through postgame, save recovery and limits |
| Completion fixtures | 104 checks, including 22 journal quests, two postgame story arcs, Operation Synapse and 128 rift entries |
| National storage | 821 stored and reloaded, 9,553 checks |
| Access | 73 targets, 45 portals, 25 sanctuaries, seven cameo trainers and 12 vaults |
| Level 100 stress | 98 trainer scenarios won in each battle style, 821 species registered in each using guaranteed throws. The first run included two extra outdated showcase IDs that fell back to placeholder art. Both were replaced with current roster IDs in the test. |
| Standard, full teams at the opponent's highest level | 16/16 real-time wins and 11/16 turn-based wins. Both automation options were off. The first, smaller trial party lost two early real-time gym fights. A full party with type coverage won both. |
| Island route checks | 150 existing stops plus 30 new stops, including partner requirements and one-time payouts |
| Island input replay | All 180 legs walked via keyboard events in 36 outings, nine real-time victories, no unfinished stops. A prepared Champion team, ferry access and progression prerequisites were supplied. |

The level-matched sample used freshly created parties with default level-up moves and no healing items during each match. A smaller team with a Fire lead won 14/16 real-time and 4/16 turn-based trials. The six-member trial used a different lead and type coverage, so this does not isolate the effect of any one change. The results are a regression sample, not a target win rate. [Per-match results](matchups.txt)

The Windows package was checked against the three complete binary chunks and two data indexes. The PC copies were installed after backing up v1.10.5 separately. Save data was isolated from all test scenarios.
