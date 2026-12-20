extends Node

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/37a_resonance_splicer_polish.png"

func _ready() -> void:
	call_deferred("_run_capture")


func _run_capture() -> void:
	await get_tree().process_frame
	var bv := BootValidator.run_validation(false)
	var bv_errs := int(bv.get("error_count", -1))
	print("[37A] BootValidator errors=%d checks=%d" % [bv_errs, int(bv.get("checks_run", 0))])

	GameState.reset_for_new_game(false)
	var p := GameState.create_creature("pyrodon", 42)
	p["anomaly_variant"] = "eclipse"
	var t := GameState.create_creature("tidalyx", 42)
	GameState.party = [p, t]
	GameState.bag[FusionSystem.ITEM_RESONANCE_SPLICER] = 3
	GameState.bag[FusionSystem.ITEM_DNA_REVERSER] = 2

	var ui := (load("res://ui/ResonanceSplicerUI.tscn") as PackedScene).instantiate() as ResonanceSplicerUI
	add_child(ui)
	await _wait_frames(3)
	ui.setup_pair(0, 1)
	await _wait_frames(6)

	var clip_ok := (
		is_instance_valid(ui._fwd_portrait_clip)
		and ui._fwd_portrait_clip.clip_children == CanvasItem.CLIP_CHILDREN_ONLY
		and is_instance_valid(ui._rev_portrait_clip)
		and ui._rev_portrait_clip.clip_children == CanvasItem.CLIP_CHILDREN_ONLY
		and ui._rev_sprite_rect.position.x > ui._swap_hit_btn.get_rect().end.x
	)
	print("[37A] Circular clip=%s rev_x=%.1f swap_end_x=%.1f" % [str(clip_ok), ui._rev_sprite_rect.position.x, ui._swap_hit_btn.get_rect().end.x])

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[37A] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])
	get_tree().quit(0 if bv_errs == 0 and clip_ok else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
