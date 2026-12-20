extends Node

## Visual verification capture for Dual-Variant Fusion Sprites (30e Badass & 30f Reference):
##   - 30e_fusion_variants_badass.png    (PYROALYX + TIDAODON in BADASS apex-predator mode)
##   - 30f_fusion_variants_reference.png (PYROALYX SHIN LEVIATHAN + TIDAODON ATOMIC KAIJU in REF mode)

const OUT_30E := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30e_fusion_variants_badass.png"
const OUT_30F := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30f_fusion_variants_reference.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_captures")


func _run_captures() -> void:
	var mon_a := GameState.create_creature("pyrodon", 42)
	mon_a["ability"] = "blaze"
	mon_a["anomaly_variant"] = "eclipse"
	var mon_b := GameState.create_creature("tidalyx", 42)
	mon_b["ability"] = "torrent"
	GameState.party = [mon_a, mon_b]
	GameState.bag[FusionSystem.ITEM_RESONANCE_SPLICER] = 3
	GameState.bag[FusionSystem.ITEM_DNA_REVERSER] = 2

	FusionSpriteBuilder.clear_composite_cache()
	var ui := (load("res://ui/ResonanceSplicerUI.tscn") as PackedScene).instantiate() as ResonanceSplicerUI
	add_child(ui)
	ui.setup_pair(0, 1)
	ui.set_sprite_variant(FusionSpriteBuilder.VARIANT_BADASS, "both")
	for _i in range(6):
		await get_tree().process_frame

	var img_e := get_viewport().get_texture().get_image()
	img_e.save_png(OUT_30E)
	print("[30e Capture] Saved ", OUT_30E, " size=", img_e.get_size())

	# Toggle to REFERENCE variant (SHIN LEVIATHAN vs ATOMIC KAIJU!)
	ui.toggle_sprite_variant("both")
	for _j in range(6):
		await get_tree().process_frame

	var img_f := get_viewport().get_texture().get_image()
	img_f.save_png(OUT_30F)
	print("[30f Capture] Saved ", OUT_30F, " size=", img_f.get_size())

	get_tree().quit(0)
