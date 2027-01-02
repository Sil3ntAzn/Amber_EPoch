# Amber Epoch v1.10.3 · Three Knocks

At 5:17 the lab goes quiet. A signal travels along the Saltwind Line and an empty mail car lights up. The same three notes turn up again when you meet Patty in Basalt Haven.

| Fossil lab | Saltwind Line |
| --- | --- |
| ![The pulse on the lab's instruments](signal.png) | ![Mail car above the valley](saltwind.png) |

## Where to start

Choose a starter, then press **H → Island stories → Three knocks** in Basalt Haven. Nora has directions. A save from later in the game can pick up the first chapter in the same place.

| Chapter | Departure | What to do |
| --- | --- | --- |
| The empty car | Basalt Haven | Find the tooth, answer the brake bell and look beneath the seat. |
| The night post | Port Nautilus, after five emblems | Find Nell, battle Sky Courier Patty and tune the buoy. |
| A quiet crossing | Port Nautilus, after winning the League and completing the Lost Continent’s Open Court | Work with Pearl to silence the alarm and help the hatchlings cross. The sample decision changes how the switch works. |

**M** shows the route. **E** inspects the next stop. On the bell screen, use **A** for low, **D** for high or **E** to replay. Watch the height and labels of the notes if playing without sound. A wrong answer repeats the call. The final chapter awards five Relic Shards once.

| The car at the station | Visual bell cues |
| --- | --- |
| ![The stopped car, gantries and wheel assembly](car.png) | ![Three notes with high and low labels](bell.png) |
| **The night post** | **Nursery** |
| ![Lamps lead across the jetty](night-post.png) | ![Three hatchlings leave the nest](nursery.png) |

## Rooms and streets

The side galleries have continuous window views and a solid floor edge. Seven homes have different furnishings at their two work areas. Bellwick’s net frame, the apothecary’s herb cabinet and Rosa’s chart easel tie the objects to the notes you can read there. Waterfront buildings sit on raised supports where needed.

| Rosa’s chartroom before | Daylight | After dark |
| --- | --- | --- |
| ![Duplicate desks and bright panes](survey-before.png) | ![Easel and survey mirror](survey.png) | ![Night light across the gallery](survey-night.png) |

| Bellwick | Apothecary | Galvona City |
| --- | --- | --- |
| ![Net loft](loft.png) | ![Shelves over a fitted cabinet](apothecary.png) | ![Generator and moving roof turbine](generator.png) |

## Verification

These are scripted Godot tests, captured gameplay views and a visual review. They cover the changed content without a fresh manual campaign. The courier test verifies her battle setup and progression by simulating victory.

- Opening timeline and skip tests reached the title once per run. The opening story suite passed 22 checks.
- Island stories passed 150 stop checks, including the new chapter gates, dialogue leads, both sample outcomes, one-time rewards and a save reload. The island capture exercised incorrect notes, replay, correct input and the receiver.
- Floor-plan tests covered 119 rooms, 1,083 interactions, 166 routes and 166 arenas. The cast audit covered 238 scenes.
- The local gallery combines 477 world views, four additional nighttime interiors, 166 domains, 207 island views including maps and interface checks, and 16 opening frames. It includes 30 regional overviews and 113 facades. Targeted recaptures replace earlier frames. All 870 screenshots decoded at 1152 × 720 and passed a blank-frame check.
- Three legacy scene files in `scenes/interiors` have no standalone game camera. The pass captured the playable house, lab and medical interiors through their active scenes. Screenshots sample camera positions and times of day. They cannot establish visibility from every possible angle.

Run the Godot tools in a separate save profile. Use `--fixed-fps 60` for `tools/capture_opening_timeline.tscn` and `tools/capture_shore.tscn`. For world captures use `tools/capture_epoch_world.tscn -- world facades`, followed by `-- galleries galleries world` to reuse the building list, and `-- domains domains` for the domain pass.
