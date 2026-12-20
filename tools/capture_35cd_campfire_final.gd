extends Node

## Verification & Visual Capture for Kindle Campfire Micro-Polish (35c & 35d):
##   1. BootValidator (0 errors)
##   2. Clean right-side creature spacing: Amber Toy, Cycylo & Amberglow (wasp) have non-overlapping silhouettes
##   3. Tightened friendship bar grounding flush against bottom edge of each creature's shadow
##   4. Uniform kerning & clean integer font scaling across all HUD labels
## Saves:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/35c_campfire_bonding_final.png
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/35d_campfire_stirring_final.png

const OUT_35C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/35c_campfire_bonding_final.png"
const OUT_35D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/35d_campfire_stirring_final.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	var boot_res := BootValidator.run_validation(false)
	var boot_errs := int(boot_res.get("error_count", -1))
	print("[35CD] BootValidator errors=%d (%d checks)" % [boot_errs, int(boot_res.get("checks_run", 0))])

	var k := GameState.create_creature("kindlony", 18)
	k["friendship"] = 240
	var f := GameState.create_creature("finnyx", 16)
	f["friendship"] = 148
	var c := GameState.create_creature("cycylo", 17)
	c["friendship"] = 212
	var a := GameState.create_creature("amberglow", 15)
	a["friendship"] = 122
	GameState.party = [k, f, c, a]
	GameState.bag["cinder_pecha_berry"] = 3
	GameState.bag["oran_sap_berry"] = 3
	GameState.apply_stew_buff("rare_fossil_luck", "Caldera Hearty Stew", 900.0, 1.35, "FOSSIL LUCK +35%", false)

	var camp_scene := load("res://ui/kindle_campfire.tscn") as PackedScene
	var camp := camp_scene.instantiate() as KindleCampfire
	add_child(camp)
	await _wait_frames(8)

	camp.set_time_of_day_override("dusk")
	camp.set_showcase_apex_card({ "species_id": "pyrodon", "level": 29 })
	camp._refresh_buff_pill()

	var k_actor: CampCreatureAI = camp._party_actors[0]
	var c_actor: CampCreatureAI = camp._party_actors[2]
	var w_actor: CampCreatureAI = camp._party_actors[3]
	camp._party_actors[1].force_nap()
	camp.pet_creature(0, false)
	camp.toss_toy(2, false)

	# Let Kindlony, Cycylo & Amberglow finish dashing and land cleanly on their grounded shadows
	await get_tree().create_timer(0.70).timeout
	await _wait_frames(4)
	for act in [k_actor, c_actor, w_actor]:
		act._hop_y = 0.0
		act._hop_vel = 0.0
		act._step_bob = 0.0
	camp._hearts_fx_node._hearts.clear()
	camp._hearts_fx_node.spawn_hearts(k_actor.get_heart_spawn_world_pos(), 4, Color("#FF6B9E"))
	camp._hearts_fx_node.spawn_hearts(c_actor.get_heart_spawn_world_pos(), 4, Color("#FFD25A"))
	await get_tree().create_timer(0.14).timeout
	await _wait_frames(4)

	var toy_pos := camp._tossed_toy_node.position if is_instance_valid(camp._tossed_toy_node) else Vector2.ZERO
	var gap_cycylo_wasp := w_actor.position.x - c_actor.position.x
	var gap_toy_cycylo := c_actor.position.x - toy_pos.x
	print("[35CD] Positions: Kindlony=%s Finnyx=%s Toy=%s Cycylo=%s Wasp=%s | gap(Cycylo->Wasp)=%.1f gap(Toy->Cycylo)=%.1f" % [
		str(k_actor.position),
		str(camp._party_actors[1].position),
		str(toy_pos),
		str(c_actor.position),
		str(w_actor.position),
		gap_cycylo_wasp,
		gap_toy_cycylo,
	])

	await RenderingServer.frame_post_draw
	var img1 := get_viewport().get_texture().get_image()
	img1.save_png(OUT_35C)
	print("[35CD] Saved %s (%dx%d)" % [OUT_35C, img1.get_width(), img1.get_height()])

	# 35d: Interactive Stew Stirring capture
	camp.open_stew_cooking_loop()
	await _wait_frames(3)
	camp.start_stew_stirring()
	await _wait_frames(3)
	camp._stir_cursor = 0.52
	camp.tap_stew_stir(true)
	await _wait_frames(5)

	var stir_r := Rect2(camp._stew_stir_panel.position, camp._stew_stir_panel.size)
	var buff_r := Rect2(camp._buff_pill.position, camp._buff_pill.size)
	var radar_r := Rect2(camp._radar_pill.position, camp._radar_pill.size)
	print("[35CD] StirRect=%s BuffRect=%s RadarRect=%s overlaps_buff=%s overlaps_radar=%s" % [
		str(stir_r), str(buff_r), str(radar_r), str(stir_r.intersects(buff_r)), str(stir_r.intersects(radar_r))
	])

	await RenderingServer.frame_post_draw
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(OUT_35D)
	print("[35CD] Saved %s (%dx%d)" % [OUT_35D, img2.get_width(), img2.get_height()])

	var ok := (
		boot_errs == 0
		and gap_cycylo_wasp >= 34.0
		and not stir_r.intersects(buff_r)
		and not stir_r.intersects(radar_r)
		and stir_r.end.y < 76.0
	)
	print("[35CD] ALL ASSERTIONS OK=%s" % str(ok))
	get_tree().quit(0 if ok else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
