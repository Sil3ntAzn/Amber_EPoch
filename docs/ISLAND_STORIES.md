# Amber Epoch 1.9.0 • Island stories

After choosing a starter, open the Field Kit with **H** and select **Island stories**. A **>** marks an available trip. Finished jobs have a **+**. The right pane names the departure town and any missing requirement. You can leave a survey and pick up at your last completed stop.

## Follow the old power lines

The first electrical grid used fossil shells to measure floods and carried voices through the roots of a tree. Four crossings still have live cables. Look for the amber pylons and the glow of a cyan coil after the circuit closes.

| Departure | Crossing | What to look for |
|---|---|---|
| Fernhollow | The ammonite lock | The flood mark on the inside of the shell |
| Port Nautilus | Saltwind cableway | A strand of blue down inside the copper braid |
| Basalt Haven | The listening tree | A voice in the roots |
| Kilnwick | The ember aqueduct | The night shift on the old stone bridge |

![The ammonite lock](field/lock.png)

![Saltwind cableway](field/swing.png)

![The listening tree](field/elder.png)

![The ember aqueduct](field/archway.png)

### Field controls

* Walk with the arrows or **WASD**. Hold **Shift** to run. Press **E** at the next stop to talk, inspect or confirm.
* Press **M** for a route map. **Esc** closes a prompt or returns from a walk.
* On a dial, rotate with **W/S**, select a ring with **A/D** and press **E** to lock each match.
* Press **P** on a walk to take a picture. Each save keeps its eight most recent pictures. Browse them in the pasture's trophy gallery.

## Local projects and the pasture

Each completed story earns credits, friendship and one building permit. In Basalt Haven, complete **The warm shelf** after earning an emblem to open **Your ranch**. Press **B** to build a pond, garden, den, lab, trophy gallery or guest cottage. Press **E** on a completed cottage to change guests. Browse groups of six with **A/D** in the building book. The pasture shows your stored partners without moving them out of storage.

Other early stops include the tooth railway in Ochre Town and a museum complaint with an unusually old claimant. In Galvona City, follow the failed lift circuit at Storm Grid headquarters. After three emblems, fix the low boardwalk in Bogstilt. The Sunday Ferry also requires four emblems and Pip's **The Last Ferry**.

![Storm Grid headquarters](field/works.png)

## After the League

* Invite your rival to join surveys. Complete Operation Synapse and earn the Hive Mind Master emblem for **First Footprints** in Basalt Haven.
* Return to Port Nautilus for the six chapters of the **Lost Continent**. The wild creature near each landing can be challenged and caught. Once a chapter is complete, interact at the final stop again to continue. After a battle, reopen the trip from the Field Kit.
* After the fourth chapter, visit the pasture's fossil lab with an unfused Microrapt or Sapshell at level 38 or higher in front. Remove any Everstone. Confirm the alternate evolution if you want it.
* Finish **Champion's terrace** at Camp Cretacea. Choose challengers' team size or a level 50 exhibition at the Champion's desk and cycle the weather. **Battle records** shows recent trainer matches as animated attack summaries. Use **E** to pause and left or right to step through hits.

## Legendary trails

At either gold light, inspect the clue to open the route to the lookout. On the Articuno, Zapdos, Moltres, Rayquaza, Giratina and Glaciopleur hikes, check both lights for an optional puzzle. Use the arrows, **E** to reset, or **Esc** to return to the hike. Each cache awards two Ultra Balls once per save.

## People of the islands

![Sample of 144 character designs](field/island-cast.png)

Characters share movement templates. Their hair, fabric, badges and field equipment are assigned by identity. Look for the same trainer at the side of the pitch after a challenge. Returning characters keep their appearance across visits.

## Checks for contributors

Use an isolated Godot user profile. The verification scenes reset their test profile and exercise autosaves.

* `tools/verify_cast.tscn` compares front-facing frames across regions, interiors, expedition phases and stadium seats. Returning cast members retain their identities. The test writes a contact sheet to `.godot/cast.png`.
* `tools/verify_shore_stories.tscn` checks access, walkable links, battle handoffs, one-time awards, branches, title defences and save restoration. It simulates story victories and loads both battle modes for the exhibition checks.
* `tools/verify_legendary_trails.tscn` checks route connectivity, departures and solutions for the optional caches.
* Run `tools/capture_shore.tscn` with a graphics renderer to inspect the landings, stops, water and maps. Run `tools/capture_away.tscn` with `--fixed-fps 24` to record movement through five locations.
