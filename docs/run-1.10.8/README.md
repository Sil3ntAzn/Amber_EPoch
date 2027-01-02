# Amber Epoch 1.10.8 • Routes and rooms

[166 domain plans](domains.svg) · [25 sanctuary plans](sanctuaries.svg)

Each map shows the measured walkway in gold, the summit in jade and the landmark positions as diamonds. The diagrams connect survey points with straight lines and scale each map to fit. The game rounds the bends on natural surfaces.

| Flooded depths | Bell Tower |
| --- | --- |
| ![A split causeway over the water](Domain__kyogre.png) | ![A rooftop walk between hanging bells](Domain__ho_oh.png) |

## In-game captures

| Collection | Review sheets | More full-size examples |
| --- | --- | --- |
| 166 domain approaches | [1–56](routes-0.png) · [57–112](routes-1.png) · [113–166](routes-2.png) | [Southern Island](Domain__latias.png) · [Power plant](Domain__zapdos.png) |
| 20 close views | [Summits](approach-0.png) | [Forest shrine](Approach__celebi.png) |
| 25 smaller sanctuaries | [Sanctuaries](sanctuary-0.png) | [Whitecap Village](Sanctuary__shrine_orig_glaciopleur.png) |
| 42 service addresses | [Town exteriors](towns-0.png) | [Von Valencius Lab](Outside__basalt_valencius_lab.png) |
| 42 primary rooms and 20 lounges | [Interiors](rooms-0.png) | [Cycad lab](Inside__cycad_fuse_crucible_lab.png) · [Fernhollow clinic](Inside__fernhollow_med_bay.png) · [Splice lounge](Upstairs__fusion_splice_med_bay.png) |

The exterior survey backs the camera up to include roof details. The summit survey moves the player close to the entrance trigger. These are rendered scenes in a separate test profile. The survey does not simulate quest progression or victory in each fight.

## Checks

- The route test measured 191 distinct approaches and 191 distinct summit outlines. The gallery builder also rejects exact left-right reflections, including the widths and open channels. Some paths share a straight centerline.
- The movement check used both steering directions inbound and outbound for all 166 domains, including 42 with forks. The smaller sanctuaries use free movement and were checked in the room test.
- The regional test passed 1,303 interaction checks across 139 rooms. Counters, stairs and story equipment retain familiar roles. Towns share parts of the service architecture.
- The album contains 315 distinct full-size captures at 1152 × 720. The local album also links 275 comparable views from the previous build. Camera placement can differ between versions.

## Reproduce in Godot 4.7.2

Use a separate profile because some room entries autosave. Run the first capture to create the door catalog if `.godot/frames107/doors.json` is absent. The optional previous captures live in a sibling `1.10.7/screens` gallery and `.godot/before108/screens` for exteriors. Python with Pillow builds the offline gallery.

```powershell
$env:APPDATA = (New-Item -ItemType Directory -Force -Path .godot/visual-review-108).FullName
$game = (Get-Command Godot*console.exe | Select-Object -First 1).Source
$opts = @('--path', '.', '--audio-driver', 'Dummy', '--resolution', '1152x720', '--fixed-fps', '60', '--disable-vsync')
& $game @opts --headless res://tools/verify_domain_layouts.tscn
& $game @opts --headless res://tools/verify_regional_floorplans.tscn
if (-not (Test-Path .godot/frames107/doors.json)) {
    & $game @opts res://tools/capture_dioramas.tscn
}
foreach ($batch in 'horizons','near','sanctuaries','fronts','districts') {
    & $game @opts res://tools/capture_districts.tscn -- $batch
}
py -3 tools/build_domain_gallery.py .godot/album/1.10.8
```
