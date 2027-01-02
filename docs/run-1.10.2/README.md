# Amber Epoch v1.10.2 · Champion save field notes

## Caldera Observatory

![Caldera Observatory after the expansion](observatory.png)

Compare the [previous floor during the Guzzlord scene](observatory-before.png) with the restored observatory after the quest, including the [skylight](skylight.png), [west telescope](west-instruments.png) and [signal desk](east-console.png). The observatory now has space to walk around the instruments. Follow the brass rings to Salma’s telescope, an ammonite used to reconstruct ancient tides, Rory’s signal desk and the night register. The star field and mountain silhouettes shift as you walk. Furniture, inspection prompts and walking limits share the same coordinates.

Use WASD to move and E to inspect nearby stations. Q opens the astrolabe without interfering with movement. After Fractured Sky, R opens the [Ultra Beast selector](ultra-picker.png). Escape closes the menu or leaves the observatory.

The first three encounters introduce the breach. Rory entrusts you with Poipole before the [Guzzlord showdown](guzzlord-capture.png). Closing the breach unlocks repeat visits to all eleven Ultra Beasts. Compare [Kartana’s forest](ultra-forest.png) with [Guzzlord’s ruins](ultra-ruin.png). The location changes the battlefield and its effects.

## How the run was performed

Aurora’s Champion save was copied to an isolated Godot profile. The original slots were left alone. I chose routes, responses, attacks and switches manually and sent key and mouse inputs in batches at 60 simulation frames per second. The game waited between batches. I reloaded regular saves to retest fixes. I used separate regression scenes for checks that need seeded state. The playthrough used no quest flag edits, teleport commands or instant wins.

All 147 logged arena entries used Standard difficulty and real-time manual control with auto attacks and auto guard turned off. The count includes losses, rematches and wild encounters.

## Completion and choices

- The save contains 32 completed journal entries, zero active entries, all 14 unique guild missions and all 22 claimed contracts. This includes the entries already completed on the Champion save.
- The 27 Farshore stories each reached stage five, including [First Footprints](first-footprints.png) and [the Sunday ferry](sunday-ferry.png). Finished the six pasture upgrades and Lost Continent chapters. Shared the research and destroyed the vial.
- Completed the [Guardian reports](guardian-recording.png), six Accord tablets, all nine [Mover Cup](mover-cup.png) matches, the outpost, Mess Hall and Proving Pit, the final [Pearl challenge](champion-pearl.png), the [second key](second-key.png) and four [title defenses](open-court.png).
- Finished [Operation Synapse](swarmlord.png), the [Red Scale](red-scale.png), [Sun Plume Covenant](sun-plume.png), the [Ossuary](hallowed-cairn.png), [Museum Critters](museum-victory.png), the [Kindle Isles](alder.png), [Echoes of the Accord](final-accord.png), Fractured Sky, all [four lifts](four-lifts.png) and [Ultra Necrozma](necrozma.png).
- Reached [28 of 28 in the Basin](basin-complete.png), claimed all eight [research rewards](research-complete.png), found the six survey caches and visited the Triassic, Jurassic and Cretaceous domes. The wider species collection remains open.
- Won the [Warden Cup](warden-cup.png) across a save and reload. Won [Catch & Evolve](catch-evolve.png) after several attempts, starting with Finnyx and evolving it to Mosurge. That capture predates the corrected post-match copy.
- Three Tower attempts ended at six wins, four wins and [seven wins](kronos-desk.png). Chonk 2.0 landed the last Earthquake against [Kronos](kronos.png). The Tower remains repeatable.
- Defeated the [First Accord Champion](first-accord.png) and all seven visiting trainers. The save records [Red](red.png), [Steven](steven.png), [Ash](kilnwick.png), [Cynthia](villa-return.png), [N](cycadia.png), [Blue](blue.png), [Lance](lance.png) and Grand Champion Mastery. The path to Lance ran through Fernhollow, Caldera Flats, Amberlink, Canopy Basin, Stormcrest Highlands and Pteros Peak.

## Fixes exercised on the route

- Fast opponents can still chase and dodge. Their retreat and circling speeds have limits against manual players. The Guardian’s final phase leaves room for close attacks.
- The Colosseum saves each cup independently. The draft honors the chosen starter, gives opponents the same training rules and keeps the correct team size as recruits join.
- Cynthia’s villa forwards dialogue controls from the window to the trainer in the 3D scene. The fixed rematch returned to her parlor for the victory conversation. Leaving through the door returned to Port Nautilus.
- Field Kit hints identify fainted partners, surveys use the intended terrain and weather, and the Ossuary keeps focus on the cairn. The Accord quest now points to the correct destination and displays the actual 20-shard reward.
- The cast check covered 235 scenes and 638 distinct NPC looks. The Standard difficulty, Field Kit and cup checks passed. Further checks covered 135 island stops, 76 Synapse checks, 14 legendary domain checks, 12 Fractured Sky checks, seven Accord checks and 43 visiting trainer checks.
- The Windows v1.10.2 release was launched from the export and again after installation. The installer, game executable and sprite archive were checked against the release manifest. The gameplay captures come from the development run across the fixes above. The packaged launch checks used an isolated profile and silent audio.
