# Amber Epoch 1.10.9 • Legendary routes

[Encounter log with all 184 records](encounters.csv)

The Field Kit now lists 183 postgame sightings by departure town. Its original 128 rift entries are joined by 38 more domain routes and 17 survey targets. Lapras adds a separate encounter at the Friday Pool in the Abyssal Trench. The count includes alternate forms and other inhabitants of legendary areas.

## Finding the entrances

- After the League, open **Field Kit → Legendary habitats**. Select a town to see the requirements. A plus sign marks a catch. The town listing preserves the Accord, Operation Synapse and Sun Plume requirements.
- At Apex Sanctum, cross with the Conduit Grapple and head west of Giratina’s gate. Scan the violet gate for the Apex Resonance Key, then interact again. The gate and return point now stand clear of the clinic.
- At Megalo Tower, defeat Ultra Necrozma and return for the base form. The first fight has a story objective and disables capture.
- In Cycadia, attune the sun dial, enter the Solar-Amber Ziggurat and follow the wind bells. Report the result to Itzel.
- To reach Lapras, take the ferry from Central Station to Splice Port. Cross Coral Atoll to the Abyssal Trench and bring the Deep Dive Module. Follow the buoys at the Friday Pool.

| The relocated Apex gate | Inside the Temporal Colonnade |
| --- | --- |
| ![Gate west of Giratina](apex-gate.png) | ![Dialga and the column walkway](temporal-chamber.png) |
| Return to the new gate | Solar-Amber Ziggurat |
| ![Return to Apex Sanctum](dialga-exit.png) | ![Quetzalquaza at the altar](sun-chamber.png) |
| Ultra Ruin | Lapras capture |
| ![Entrance to Ultra Ruin](ultra-ruin.png) | ![Lapras caught](lapras-catch.png) |
| Shiny Rayquaza | Pteros Peak battle |
| ![Shiny arrival](shiny-arrival.png) | ![Battle after the arrival](sky-battle.png) |

## What was tested

The runs used isolated copies of postgame saves. Each distinct catch had a matching battle log with Standard difficulty, real-time manual controls, auto attacks off and auto guard off. Each one was then checked in the saved Paleodex and AmberBox. The input log spans the original build and fixes made during this pass.

- **Graphical** covers seven first captures using keyboard and mouse input through a Godot harness with the game rendered. Dialga and Rayquaza were also replayed graphically at their alternate chambers on the final code. The shiny Rayquaza retained its shiny state in storage.
- **Assisted** covers 177 first captures. The harness ran Godot headlessly with fixed simulation steps. It sent batches of input for town menus, trail movement, selected move sequences, switches and throws. It checked the target and stun window before throwing. Failed attempts were retried. This was a mixed manual and scripted run. Headless play skips the graphical nickname and sprite prompts.
- **Separate checks** ran 166 domain fights, 17 survey fights and 25 chamber fights. These overlap. Tests instantiated the relevant scene or battle payload and checked the caught record and storage after the throw. The chamber test supplied missing relics in isolated fixtures as recorded in the CSV. A separate portal test exercised gate conditions. The Level caught column uses the level from the input runs, which can differ from the level at another entrance.

## Repeatable checks

Run these from the project directory with an isolated Godot user data directory. The checks create test state.

| Godot scene | Result |
| --- | --- |
| `tools/verify_legendary_trails.tscn` | 2,249 checks on 168 trail layouts, 25 entrances and 183 listings. No failures. |
| `tools/verify_cameo_legend_access.tscn` | 73 targets, including 45 portals, 25 sanctuary destinations and 12 vaults. No failures. |
| `tools/verify_field_collection.tscn` | 821 entries stored and reloaded. 9,553 checks with no failures. |
