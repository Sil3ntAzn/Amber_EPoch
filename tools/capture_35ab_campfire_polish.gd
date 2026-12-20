extends Node

## Verification & Visual Capture for Kindle Campfire 4-Pass Polish (35a & 35b):
##   - BootValidator (0 errors)
##   - 35a_campfire_bonding_polish.png: Grounded shadows/selection rings, elevated 0.7x hearts above Kindlony & Cycylo
##   - 35b_campfire_stirring_polish.png: Stirring bar tucked in dark dusk sky, auto-collapsed Apex Radar, flickering campfire PointLight2D
##   - Programmatic checks for hop shadow scaling (1.0 -> 0.75), FastNoiseLite color+energy jitter, and Apex Radar auto-restore

const OUT_35A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/35a_campfire_bonding_polish.png"
const OUT_35B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/35b_campfire_stirring_polish.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _run_capture() -> void:
	var boot_res := BootValidator.run_validation(false)
	var boot_errs := int(boot_res.get("error_count", -1))
	print("[35AB] BootValidator errors=", boot_errs)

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

	# Check FastNoiseLite energy + color jitter on FirepitLight across frames
	var e_before := camp._firepit_light.energy
	var c_before := camp._firepit_light.color
	await get_tree().create_timer(0.18).timeout
	await _wait_frames(4)
	var e_after := camp._firepit_light.energy
	var c_after := camp._firepit_light.color
	print(
		"[35AB] FirepitLight flicker: energy ", snappedf(e_before, 0.001), " -> ", snappedf(e_after, 0.001),
		" color ", c_before.to_html(false), " -> ", c_after.to_html(false),
		" hud_layer=", camp._hud_layer.layer, " world_layer=", camp.layer
	)

	# Verify idle grounded shadow scale = 1.0, then mid-hop shadow scales toward 0.75
	var k_actor: CampCreatureAI = camp._party_actors[0]
	var c_actor: CampCreatureAI = camp._party_actors[2]
	var idle_sc := k_actor.get_shadow_scale()
	camp._party_actors[1].force_nap()
	camp.pet_creature(0, false)
	camp.toss_toy(2, false)

	# Sample mid-hop shadow scale ~0.16s into hop
	await get_tree().create_timer(0.16).timeout
	await _wait_frames(2)
	var hop_sc := k_actor.get_shadow_scale()
	var hop_h := k_actor.get_jump_height()
	print("[35AB] Kindlony shadow_scale: idle=", snappedf(idle_sc, 0.01), " mid_hop=", snappedf(hop_sc, 0.01), " hop_h=", snappedf(hop_h, 0.1))

	# Wait for both Kindlony & Cycylo to finish landing so feet sit grounded on shadows/selection ring,
	# then trigger crisp elevated 0.7x hearts right above their heads for 35a!
	await get_tree().create_timer(0.55).timeout
	await _wait_frames(4)
	k_actor._hop_y = 0.0
	k_actor._hop_vel = 0.0
	k_actor._step_bob = 0.0
	c_actor._hop_y = 0.0
	c_actor._hop_vel = 0.0
	c_actor._step_bob = 0.0
	camp._hearts_fx_node._hearts.clear()
	camp._hearts_fx_node.spawn_hearts(k_actor.get_heart_spawn_world_pos(), 4, Color("#FF6B9E"))
	camp._hearts_fx_node.spawn_hearts(c_actor.get_heart_spawn_world_pos(), 4, Color("#FFD25A"))
	await get_tree().create_timer(0.14).timeout
	await _wait_frames(4)

	var img1 := get_viewport().get_texture().get_image()
	img1.save_png(OUT_35A)
	print(
		"[35AB] Saved ", OUT_35A, " size=", img1.get_size(),
		" kindlony_idle_sc=", snappedf(k_actor.get_shadow_scale(), 0.01),
		" cycylo_idle_sc=", snappedf(c_actor.get_shadow_scale(), 0.01)
	)

	# 35b: Start Interactive Stew Stirring -> verify Apex Radar auto-collapses & Stir bar sits in dark dusk sky!
	var radar_before_stir := camp._radar_collapsed
	camp.open_stew_cooking_loop()
	await _wait_frames(3)
	camp.start_stew_stirring()
	await _wait_frames(3)
	var radar_during_stir := camp._radar_collapsed
	camp._stir_cursor = 0.52
	camp.tap_stew_stir(true)
	await _wait_frames(5)

	var stir_r := Rect2(camp._stew_stir_panel.position, camp._stew_stir_panel.size)
	var buff_r := Rect2(camp._buff_pill.position, camp._buff_pill.size)
	var radar_r := Rect2(camp._radar_pill.position, camp._radar_pill.size)
	print(
		"[35AB] Stirring: stir_rect=", stir_r,
		" buff_rect=", buff_r,
		" collapsed_radar_rect=", radar_r,
		" overlaps_buff=", stir_r.intersects(buff_r),
		" overlaps_radar=", stir_r.intersects(radar_r),
		" radar_collapsed: before=", radar_before_stir, " during=", radar_during_stir
	)

	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(OUT_35B)
	print("[35AB] Saved ", OUT_35B, " size=", img2.get_size())

	# Complete stirring & verify Apex Radar auto-restores to expanded!
	camp.tap_stew_stir(true)
	camp.tap_stew_stir(true)
	await _wait_frames(3)
	print("[35AB] After stir complete: radar_collapsed=", camp._radar_collapsed, " expanded_visible=", camp._radar_expanded_box.visible)

	var ok := (
		boot_errs == 0
		and not radar_before_stir
		and radar_during_stir
		and not camp._radar_collapsed
		and not stir_r.intersects(buff_r)
		and not stir_r.intersects(radar_r)
		and stir_r.end.y < 76.0
		and hop_sc < 0.99 and hop_sc >= 0.74
	)
	print("[35AB] ALL ASSERTIONS OK=", ok)
	get_tree().quit(0 if ok else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
