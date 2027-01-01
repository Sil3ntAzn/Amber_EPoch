# Amber Epoch 1.9.9 playthrough notes

Aurora earned all eight emblems, defeated Chief Engineer Briggs and Champion Rory, and reached the Hall of Epochs. The team finished the League at levels 78–80. Rampardos, Armaldo and Aerodactyl came from this run’s excavations.

[Champion victory](champion.png) · [Hall of Epochs](hall.png) · [Party and AmberBox](storage.png) · [15 finds and 15 revivals](fifteen.png)

## How this run worked

I started a separate profile at the intro on 1.9.8. I chose the movement, dialogue, excavation and battle inputs and sent them through the project’s Godot input harness. The game ran at a fixed 60 FPS with the dummy audio driver, pausing between batches so I could read the state and examine screenshots. I used previous route notes as a guide. This checks the real-time rules and controls. It does not measure continuous combat pacing, sound or controller latency.

The [battle log](battle-settings.csv) covers 128 arena entries including retries, training and wild encounters. The first 127 run through the Champion battle. The last entry is the Project K-Pg follow-up after reloading on the updated source. Every entry recorded Standard difficulty, manual real-time control, auto attacks off and auto guard off. The encounter names in the CSV are internal IDs.

## Excavation route

The [revival log](revivals.csv) lists each successful revival in order. The first two joined the party directly. The next thirteen went to AmberBox. The final row is a deliberate repeat after the first fifteen. See the [field guide](../FOSSIL_FIELD_GUIDE.md) for the individual sites.

| Part of the run | Specimens in recovery order |
| --- | --- |
| Through the League | Skull, Armor, Scale, Dome, Jaw, Claw, Helix, Sail, Old Amber |
| Primordial Shelf | [Lace](lace.png), [Quill](quill.png) |
| Fusion Archipelago | [Root](root.png), [Kiln](kiln.png), [Lamp](lamp.png), [Frond](frond.png) |

I flew back to Basalt Haven with [the four island specimens](island-haul.png). The first Champion save had 15 excavations, 15 revivals, and all 15 partners in the party or storage, including evolved partners. Its Hall record survived loading and saving on 1.9.9. I also checked the level-up lines for Glimray, Cindlet and Tuftalon in a separate test profile.

## Battle and story checks

* After the guards, my depleted party lost to Briggs. The rematch succeeded, and I caught K-Pg Apex with a Quick Ball. Rory now supplies a field kit before Briggs.
* I lost to Pearl, restocked and tried different orders. K-Pg Apex gave me a ranged answer to Amberglow. I verified that the nurse locks during the gauntlet and that a loss resets the count.
* Rory’s Fulgurops survived the first Champion attempt at 33 HP. I cleared the four chambers again. K-Pg Apex beat his Pyrodon in the winning battle.
* After loading the Champion save in the updated game, I went south from the Stormcrest mosaic. Dr. March acknowledged the Caldera shutdown. I battled [Specimen Zero](specimen.png), [defeated March](march.png), and verified the Project K-Pg completion flag.

## Interior checks

I visited homes, labs, gyms, the League chambers, clinics, a second-floor lounge, shops, Dojos and Society facilities. The [Cycadia Receiver](cycadia.png) led to the right Lamp Fossil site. The Splice Port lab still had a second starter display. I replaced it with working research stations and four exhibits. I spoke to Dr. Pike, restored [a second Tuftalon](branch-revival.png), checked the PC, and returned to the correct port doorway.

| Splice Port before | Splice Port after |
| --- | --- |
| ![Starter display](splice-before.png) | ![Splice Port research lab](splice-after.png) |

The manual visits were a sample. The separate floorplan test checked 119 rooms, 1,083 interactions, 166 routes and 166 arenas. Other checks covered all fifteen walls and revivals, the Standard progression curve, 66 battle balance assertions, 194 ability and graphics checks and 143 city and interior checks. This was a campaign and fossil run. Optional quest completion, the Battle Tower and a second campaign on the packaged executable were outside this pass.
