# Pokémon: Amber Epoch — Godot 4 (2.5D BW2 × Infinite Fusion 2 × PB Ranked)

A ready-to-open **Godot 4.3+** 2.5D starter project combining:
- **Pokémon Black 2 & White 2** DS 2.5D rendering (`384×240` viewport, nearest-neighbor filtering, dynamic angled `DSCameraController` with bridge sweep zones, `ds_pixel_3d.gdshader`).
- **Infinite Fusion 2** DNA Splicing (`scripts/fusion_system.gd` — Head/Body 2/3–1/3 stat weighting, dual typing, Prime Splicer, Helix Reverser, Resin Extractor defuse).
- **PB Ranked** Non-Traditional Real-Time Action-Arena Combat (`scripts/realtime_battle_arena.gd` — Auto/Manual steering, 4 cooldown moves, traveling beams, Mid-Arena Beam Clashes, 1.5s Dodge dash, 0.5s Timed Guard parry for -65% damage, hitstop).
- **13 Mesozoic Legendaries & Mythicals** (`data/legendaries_13.json`) including **Quetzalquaza** (*Ancient Primal Rayquaza*) and **Aurevoir** (*Primal Gardevoir*).

## Project Layout
```
amber_epoch_godot/
├── project.godot
├── assets/sprites/            # Sliced BW2-style Mesozoic primal & legendary PNG sprites
├── data/legendaries_13.json   # Full 13-legendary/mythical database
├── scenes/
│   ├── overworld.tscn         # 2.5D BW2 jungle overworld + dynamic camera
│   └── realtime_battle.tscn   # PB Ranked real-time action arena
├── scripts/
│   ├── ds_camera.gd
│   ├── player_controller.gd
│   ├── fusion_system.gd
│   └── realtime_battle_arena.gd
└── shaders/
    └── ds_pixel_3d.gdshader
```

## Importing Your Existing `F:\PokemonAmberEpoch` Sprites & Mechanics
1. Drop your custom sprites into `assets/sprites/` (PNG with transparency; Godot is already configured for crisp `Nearest` pixel filtering).
2. Or zip up your `F:\PokemonAmberEpoch` folder (sprites + battle scripts) and upload it into chat — I can automatically convert your sprites into Godot `SpriteFrames` and port your custom battle mechanics directly into `scripts/realtime_battle_arena.gd`!
