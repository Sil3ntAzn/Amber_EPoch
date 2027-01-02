# Amber Epoch v1.10.4 · Wren’s field notes

## Three Knocks

Follow **The empty car** from Basalt Haven, take **The night post** at Port Nautilus, then bring Pearl’s second key back for **A quiet crossing**. Wren opened the nursery and left the lamp dark. [Read Nell’s reply](three-knocks.png).

The jetty battle keeps the rain, the three opponents at levels 41–43 and the 2,150-credit purse. [Patty warns about the handoff](11-jetty.png). Pteravolt keeps Volt Switch and Air Slash. Thunder Shock and Aerial Ace replace Thunderbolt and Roost. Nautilore carries the one healing berry and uses Water Pulse. Frondart brings Heavy-Duty Boots to get past entry hazards. The separate Mover Cup team is unchanged.

I played the fight from the same five-emblem checkpoint with a level 40–44 party. The runs differed in timing, moves and critical hits. These results show ways through the fight, not a win-rate estimate.

| Encounter | Fainted | What happened |
| --- | ---: | --- |
| Original | 2 | [Pteravolt returned at full health](08-jetty-result-before.png) and beat Aurorus in a beam clash. Gildodon finished on 69 HP. |
| Revised | 0 | Aurorus landed a critical hit on the lead. Frillfern handled Nautilore. [Aurorus finished on 100 HP](13-jetty-win.png). |
| Revised, separate replay | 1 | [Volt Switch brought in Nautilore](second-jetty.png). Frillfern fainted. [Gildodon beat the returning Pteravolt on 33 HP](jetty-pivot-win.png). The next objective was [the buoy transmitter](jetty-advance.png). |

## How I played

I started a new profile at the opening, picked [Standard](standard.png) and used [real-time manual control](manual.png). I chose routes, dialogue, attacks, dodges, guards and switches and sent keyboard and mouse inputs to Godot in batches. I reused recorded movement sequences for familiar routes and puzzles. The simulation ran at 60 frames per game second and waited between inputs for inspection. I reloaded ordinary saves to retest changes. I used no quest flag edits, teleport commands or forced battle results in this playthrough.

The [arena log](arena-settings.txt) contains 254 entries across the run, including losses, wild encounters and rematches, followed by one separate courier replay. The logger reads live engine settings during active battles. All 255 entries recorded Standard, real-time manual control and both assists off. The Preserve uses a separate capture minigame.

I used a level 72 Orreryx caught at Pteros Peak after six emblems to get past Basil on the retry. That part of the run overstates what a level-matched team could do. I won the [Champion match](champion-victory.png) on the third attempt.

## What the save records

- All eight emblems, the League, **32 completed journal entries and none active**, 14 distinct guild missions, 22 claimed contracts and 30 Farshore chapters at stage five. All six ranch upgrades are built.
- Ten Guardian entries, six Accord tablets, the crown, nine Mover Cup opponents, the four lifts, the Proving Pit, Mess Hall, outpost, museum, Ossuary, Last Ferry and Kit’s final recording. Finished First Footprints, the Lost Continent, Operation Synapse, Sun Plume Covenant, Fractured Sky, Echoes of the Accord, Ultra Necrozma and the four homage stories.
- [Dr. March and Specimen Zero](specimen-zero.png), [four title defenses](fourth-defense.png), the [First Accord Champion](first-accord.png) and all seven visiting trainers. [Lance](lance.png) was last. Grand Champion Mastery is recorded.
- [28 Basin species](basin.png), all three Preserve domes, three hollows, [six survey caches](last-cache.png) and [eight research rewards](research.png). The broader collection and repeatable challenges remain open.
- Ten consecutive Tower wins, including [Kronos on floor 7](kronos.png). The party returned to its original levels. Won the [Warden Cup](warden-cup.png) on the second try after [Frillfern survived the semifinal on 1 HP](one-hp.png). Won [Catch & Evolve](catch-evolve.png) on the third attempt with Kindlony evolving into Pyrodon. Pteravolt finished the final on 5 HP.
- [Reloaded in Galvona](reload.png) on the final source revision and checked the journal, chapters and contracts again. The release executable was tested separately for startup and exit.

## Other fixes and checks

The [rental cards](rental-cards.png) show the moves that the drafted creatures actually receive. The receiver skips solved rings and clears stale errors. Move management scrolls by keyboard and reveals clipped rows before equipping them. The Sound Archive gives a nearby resident priority over a poster behind them.

Citadel pillars sit behind the fighting area. Roaming notices clear when combat opens, team changes avoid duplicate banners and capture text uses the fused creature’s display name. Dialogue and directions reflect the current story. Real-time Quick Balls respect the opening 15 seconds. The Ossuary and Observatory block duplicate Giratina and Jirachi encounters after capture.

Independent regression profiles passed the Standard curve and Bellwick checks. The Three Knocks check covered 19 views with zero issues. The boot validator passed 55,028 checks. These checks supplement the playthrough. The full story was played across successive fixes, with targeted retests on the final build.