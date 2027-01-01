# Amber Epoch 1.9.7

## Along the water

In Bellwick, cross the northern bridge and look for the fishing rod clipped to the upstream rail. Talk to Fisherman Gus to challenge his Lv. 12 Poliwag and Lv. 13 Krabby. If you’re delivering the recording to the Whistle Works, you can pass him without starting a battle.

![Bellwick’s north bridge and Fisherman Gus](field/bellwick-gus.png)

The river’s shallows, broken reflections and foam follow a single bank-distance map. The current and light run in world coordinates so they continue under a bridge or across the ends of adjacent mesh sections. The wet edge has low stone shelves and clusters of sedges. Tide, depth and the existing regional palettes determine the water’s appearance.

## From a house to a gym

![The Net Loft, Bellwick](field/net-loft.png)

The Net Loft uses a timber floor, keel-shaped supports and sea-green inset panels. The city interiors use metal ribs and light strips. In other districts the same corner pieces use kiln stone or vaulted masonry. Fitted details leave exits and interaction points in place.

![The electric gym](field/circuit-floor.png)

Gym platforms use local materials such as inset conduits, cracked ice and volcanic rock. Switches, doors and lifts retain their own feedback. The field camera grades the landscape and softens distant scenery below the HUD. Inspection views disable that effect.

## Where the trail ends

![Ice shelf in the Seafoam Islands](field/seafoam-ice.png)

The outer edges of the sanctuary paths swell between the original control points. Each biome has its own surface treatment, including irregular bedrock, wind-polished ice, circuit panels and weathered timber. The original traversal markers and moving platforms remain in place.

## Reproducing the screenshots

Use the project’s Godot 4.7 Windows console executable. These scenes can autosave. The capture utility checks for an isolated profile under the project’s `.godot` directory before it loads a map. Run from the repository root with a disposable profile.

```powershell
$previous = $env:APPDATA
try {
    $env:APPDATA = Join-Path $PWD ".godot\qa-world-photos"
    New-Item -ItemType Directory -Path $env:APPDATA -Force | Out-Null
    $godot = (Get-ChildItem "$HOME\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*\Godot*console.exe" | Select-Object -First 1).FullName
    $opts = @("--path", ".", "--audio-driver", "Dummy", "--resolution", "1152x720", "--disable-vsync", "--fixed-fps", "60")
    & $godot @opts res://tools/capture_epoch_world.tscn -- world
    & $godot @opts res://tools/capture_epoch_world.tscn -- habitats domains
} finally {
    $env:APPDATA = $previous
}
```

The utility writes full PNGs, thumbnails and a JSON lines index under `.godot/world` and `.godot/habitats`. Pass `sample` or `outdoors` after the folder name for a smaller run. The full capture includes player views, overhead layouts and selected nighttime views. Legacy scenes without a game camera are skipped. Lighting, precipitation and ambient actor movement can differ between captures.

The separate headless test scenes `verify_bellwick`, `verify_regional_floorplans`, `verify_iconic_cities_and_interiors` and `verify_abilities_and_hd2d_overhaul` check access and interaction, trainer state, room loading and rendering resources. Use isolated profiles for those tests as well.
