extends Node

## Visual verification capture for the overhauled Resonance Splicer UI (30d).
## Captures PYRODON + TIDALYX -> PYROALYX (A/B) vs TIDAODON (B/A) with true
## pixel-composited hybrid sprites, Parent->Result lineage mini-icons, widened
## 24px center swap channel, carved-basalt beveled cards, and +/- stat deltas.

const OUT_30D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30d_resonance_splicer_overhaul.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _run_capture() -> void:
	var mon_a := GameState.create_creature("pyrodon", 42)
	mon_a["ability"] = "blaze"
	mon_a["anomaly_variant"] = "eclipse"
	var mon_b := GameState.create_creature("tidalyx", 42)
	mon_b["ability"] = "torrent"
	GameState.party = [mon_a, mon_b]
	GameState.bag[FusionSystem.ITEM_RESONANCE_SPLICER] = 3
	GameState.bag[FusionSystem.ITEM_DNA_REVERSER] = 2

	FusionSpriteBuilder.clear_composite_cache()
	var prev_ui := (load("res://ui/ResonanceSplicerUI.tscn") as PackedScene).instantiate() as ResonanceSplicerUI
	add_child(prev_ui)
	prev_ui.setup_pair(0, 1)
	for _i in range(6):
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_30D)
	print("[30d Capture] Saved ", OUT_30D, " size=", img.get_size())
	get_tree().quit(0)
