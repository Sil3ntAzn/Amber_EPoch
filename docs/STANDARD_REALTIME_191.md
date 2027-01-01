# Amber Epoch 1.9.1 • Wren's postgame

## What was played

Continued an isolated copy of Wren's existing Standard save in real-time battle mode. Wren started this pass with the original League title, eight trials, the quest catalog and the mission list complete. Earlier campaign progress was checked against the save. This pass did not replay those battles from a new game.

I chose the routes, dialogue, puzzle moves, party switches, items and battle commands through the Godot test input scene. It sends keyboard and mouse events in batches and advances fixed 60 Hz frames between observations. The existing save settings had auto-attacks and auto-guard enabled. I left both enabled. This verifies progression and outcomes. It does not measure uninterrupted human reaction times. The tests that create fixtures run under a separate save directory.

## Results

| Progress | On disk after play |
| --- | --- |
| Trials, quests and missions | 8 trials, 31 quests, 14 missions, no active quests or missions |
| Side stories | Echoes of the Accord, Fractured Sky and Sun Plume Covenant each at 4 of 4 |
| Island stories | All 27 at 5 of 5, including the six Lost Continent chapters |
| Amber Pasture | All six projects built |
| Open Court | Beat Pearl, Rory and Champion Pearl. Earned the second key and registered the team |
| Title defenses | Scout Toby, Diver Nell, Nana Nellie and Rory. The desk returned to Scout Toby after four wins |
| Synapse echoes | Caught Norn Emissary and Hierotitan. Defeated Old One Eye, Norn Assimilator and Harridan. All five support rematches |
| Survey caches | All six puzzles solved. The rewards added twelve Ultra Balls |

At the Walking City, Wren shared the research and destroyed the last vial. The sealed-vial branch was not played. Completing the quest log does not imply a full collection or every repeatable battle.

## Changes to check on a returning save

- Press H and choose **Legendary habitats**. After the Swarmlord, **Rift echoes** lists each hunt, its level, location and status. After the League, **Survey caches** allows a return to each trail from its departure town even after a catch. Inspect both signs. The survey gives a one-time reward and never starts a guardian rematch.
- At the Open Court, stand against the trophy and then walk behind it. The character should stay visible with the Compatibility renderer. The hint should fit above the scene. The twelve dial puzzles have distinct combinations.
- In a Level 50 exhibition, check the reserve cards, switch, take damage and finish. Party HP should return to exactly the pre-battle values. A voluntary switch should count once. The match with Nana Nellie showed four switches for four manual changes. The shared EXP message should equal the sum of the party awards.
- The five remote hunts use separate venues. Island battles use the event location. The Open Court and title defense have separate rival dialogue. The dialogue correction was checked through the battle scene regression test after playing both matches.

## Regression scenes

The Godot scenes in `tools/verify_field_kit.tscn` and `tools/verify_shore_stories.tscn` cover menu access, return selection, encounter sites, progress gates, all 135 island stops, puzzle combinations, party switching, reward protection, rival dialogue and save round trips. Run them in a disposable user data directory.
