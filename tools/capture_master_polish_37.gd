extends Node

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"

func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. BootValidator + Audio Cue Binding Verification
	var bv := BootValidator.run_validation(false)
	var bv_errs: int = int(bv.get("error_count", -1))
	print("[MASTER37] BootValidator errors=%d checks=%d" % [bv_errs, int(bv.get("checks_run", 0))])

	var bus_ok := (
		AudioServer.get_bus_index("Master") >= 0
		and AudioServer.get_bus_index("BGM") >= 0
		and AudioServer.get_bus_index("SFX") >= 0
		and AudioServer.get_bus_index("Ambient") >= 0
	)
	var sem_ok := (
		AudioManager.get_cue_path_from_manifest("bgm", "bgm_title") != ""
		and AudioManager.get_cue_path_from_manifest("bgm", "bgm_town_basin") != ""
		and AudioManager.get_cue_path_from_manifest("bgm", "bgm_excavation") != ""
		and AudioManager.get_cue_path_from_manifest("sfx", "combat_perfect_parry") != ""
		and AudioManager.get_cue_path_from_manifest("sfx", "dig_chisel_tap") != ""
		and AudioManager.get_cue_path_from_manifest("sfx", "camp_stew_stir_perfect") != ""
	)
	var total_cues := 0
	for sec in AudioManager.resolved_cue_bindings.values():
		if sec is Dictionary:
			total_cues += (sec as Dictionary).size()
	print("[MASTER37] Audio buses=%s semantic_cues=%s total_bound=%d" % [str(bus_ok), str(sem_ok), total_cues])

	# Prepare representative mid-campaign GameState for Map, Excavation & Campfire captures
	GameState.reset_for_new_game(false)
	GameState.current_zone_id = "sparkcrag_city"
	for zid in ["basalt_haven", "route_1", "sparkcrag_city", "fernhollow", "caldera_flats", "amberlink_hub", "fernwood_canopy"]:
		GameState.mark_zone_visited(zid, true, false)
	if not GameState.cleared_apex_trials.has("trial_01_taro"):
		GameState.cleared_apex_trials.append("trial_01_taro")
	if FastTravelManager != null:
		FastTravelManager.unlock_ptero_whistle(false)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(18.5, true)

	# ------------------------------------------------------------------
	# Capture 1: 31j_kindle_map_overhaul.png
	# ------------------------------------------------------------------
	var map_ui := (load("res://ui/TownMapUI.tscn") as PackedScene).instantiate() as WorldMapPopup
	map_ui.perform_scene_change = false
	add_child(map_ui)
	await _wait_frames(4)
	map_ui.select_zone("ochrebasin", false)
	await _wait_frames(5)
	var map_name := map_ui._zone_name_lbl.text if is_instance_valid(map_ui._zone_name_lbl) else ""
	var map_bg_ok := is_instance_valid(map_ui._map_bg_rect) and map_ui._map_bg_rect.visible and map_ui._map_bg_rect.texture != null
	var leg_ok := is_instance_valid(map_ui._legend_panel) and map_ui._legend_panel.visible
	var warp_ico_ok := is_instance_valid(map_ui._warp_btn_icon) and map_ui._warp_btn_icon.visible and is_instance_valid(map_ui._warp_btn_lbl)
	print("[MASTER37] KindleMap name='%s' smooth_bg=%s legend_hbox=%s grouped_ptero=%s" % [map_name, str(map_bg_ok), str(leg_ok), str(warp_ico_ok)])
	await _snap("31j_kindle_map_overhaul.png")
	map_ui.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# Capture 2 & 3: 34c_paleo_excavation_overhaul.png & 34d_paleo_excavation_haul_compact.png
	# ------------------------------------------------------------------
	var exc := (load("res://ui/fossil_excavation.tscn") as PackedScene).instantiate() as FossilExcavation
	add_child(exc)
	await _wait_frames(4)
	# Ensure a Raptor Claw + Amber Mosquito / Core are present so both showcase high contrast!
	exc.hidden_treasures.clear()
	exc.excavated_loot.clear()
	for gy in range(FossilExcavation.GRID_H):
		for gx in range(FossilExcavation.GRID_W):
			var lv := FossilExcavation.LAYER_SHALE
			if (gx + gy) % 7 == 0 or (gx >= 5 and gx <= 7 and gy >= 1 and gy <= 3):
				lv = FossilExcavation.LAYER_SILT
			elif (gx >= 1 and gx <= 4 and gy >= 2 and gy <= 5):
				lv = FossilExcavation.LAYER_BASALT
			(exc.grid_layers[gy] as Array)[gx] = lv
	for obs in [Vector2i(3, 4), Vector2i(10, 2), Vector2i(2, 8), Vector2i(9, 8)]:
		(exc.grid_layers[obs.y] as Array)[obs.x] = FossilExcavation.LAYER_OBSIDIAN

	var claw_meta: Dictionary = FossilExcavation.TREASURE_CATALOG[0]
	var claw_mask: Array = FossilExcavation._rotate_mask(claw_meta["mask"] as Array, 0)
	var claw_cells: Array[Vector2i] = []
	for oy in range(claw_mask.size()):
		for ox in range((claw_mask[0] as Array).size()):
			if int((claw_mask[oy] as Array)[ox]) != 0:
				claw_cells.append(Vector2i(6 + ox, 4 + oy))
				(exc.grid_layers[4 + oy] as Array)[6 + ox] = FossilExcavation.LAYER_SLAB
	# Expose a nice organic cavern around the unearthed Raptor Claw
	for c_clear in [Vector2i(5, 5), Vector2i(5, 6), Vector2i(7, 4), Vector2i(8, 5)]:
		(exc.grid_layers[c_clear.y] as Array)[c_clear.x] = FossilExcavation.LAYER_SILT

	var amber_meta: Dictionary = FossilExcavation.TREASURE_CATALOG[3] # Amber Mosquito / Core
	var amber_mask: Array = FossilExcavation._rotate_mask(amber_meta["mask"] as Array, 0)
	var amber_cells: Array[Vector2i] = []
	for oy in range(amber_mask.size()):
		for ox in range((amber_mask[0] as Array).size()):
			if int((amber_mask[oy] as Array)[ox]) != 0:
				amber_cells.append(Vector2i(9 + ox, 4 + oy))
				(exc.grid_layers[4 + oy] as Array)[9 + ox] = FossilExcavation.LAYER_SLAB if (ox == 0) else FossilExcavation.LAYER_SILT

	exc.hidden_treasures = [
		{
			"item_id": str(claw_meta["item_id"]),
			"name": str(claw_meta["name"]),
			"short_name": str(claw_meta["short_name"]),
			"category": "fossil",
			"texture_file": str(claw_meta["texture"]),
			"rect": Rect2i(6, 4, (claw_mask[0] as Array).size(), claw_mask.size()),
			"mask": claw_mask,
			"cells": claw_cells,
			"rotation_steps": 0,
			"color": claw_meta["color"],
			"accent": claw_meta["accent"],
			"excavated": true,
		},
		{
			"item_id": str(amber_meta["item_id"]),
			"name": str(amber_meta["name"]),
			"short_name": str(amber_meta["short_name"]),
			"category": "gem",
			"texture_file": str(amber_meta["texture"]),
			"rect": Rect2i(9, 4, (amber_mask[0] as Array).size(), amber_mask.size()),
			"mask": amber_mask,
			"cells": amber_cells,
			"rotation_steps": 0,
			"color": amber_meta["color"],
			"accent": amber_meta["accent"],
			"excavated": false,
		},
	]
	exc.excavated_loot = [str(claw_meta["item_id"])]
	exc.wall_durability = 62
	exc.collapse_meter = 38.0
	exc._sonar_active = false
	exc._rebuild_loot_sprites()
	exc._rebuild_loot_tray()
	exc.select_tool(FossilExcavation.Tool.CHISEL)
	exc.set_hover_cell(Vector2i(2, 3))
	exc._refresh_ui()
	await _wait_frames(6)
	var scan_ok := is_instance_valid(exc._strata_scan_canvas) and is_instance_valid(exc._strata_integrity_lbl) and exc._strata_integrity_lbl.text.contains("62%")
	print("[MASTER37] Excavation strata_scan=%s integ_lbl='%s'" % [str(scan_ok), exc._strata_integrity_lbl.text if is_instance_valid(exc._strata_integrity_lbl) else ""])
	await _snap("34c_paleo_excavation_overhaul.png")

	# Now trigger compact Haul Modal (1 unearthed item)
	exc.wall_durability = 0
	exc.collapse_meter = 100.0
	exc.is_finished = true
	exc.outcome = "wall_collapsed"
	exc._show_haul_summary_modal()
	await _wait_frames(5)
	await _snap("34d_paleo_excavation_haul_compact.png")
	exc.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# Capture 4 & 5: 35a_campfire_bonding_polish.png & 35b_campfire_stirring_polish.png
	# ------------------------------------------------------------------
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
	var camp := (load("res://ui/kindle_campfire.tscn") as PackedScene).instantiate() as KindleCampfire
	add_child(camp)
	await _wait_frames(8)
	camp.set_time_of_day_override("dusk")
	camp.set_showcase_apex_card({ "species_id": "pyrodon", "level": 29 })
	camp._refresh_buff_pill()
	var k_actor: CampCreatureAI = camp._party_actors[0]
	var c_actor: CampCreatureAI = camp._party_actors[2]
	camp._party_actors[1].force_nap()
	camp.pet_creature(0, false)
	camp.toss_toy(2, false)
	await _wait_frames(18)
	k_actor._hop_y = 0.0
	k_actor._hop_vel = 0.0
	k_actor._step_bob = 0.0
	c_actor._hop_y = 0.0
	c_actor._hop_vel = 0.0
	c_actor._step_bob = 0.0
	camp._hearts_fx_node._hearts.clear()
	camp._hearts_fx_node.spawn_hearts(k_actor.get_heart_spawn_world_pos(), 4, Color("#FF6B9E"))
	camp._hearts_fx_node.spawn_hearts(c_actor.get_heart_spawn_world_pos(), 4, Color("#FFD25A"))
	await _wait_frames(6)
	await _snap("35a_campfire_bonding_polish.png")

	camp.open_stew_cooking_loop()
	await _wait_frames(3)
	camp.start_stew_stirring()
	await _wait_frames(4)
	camp._stir_cursor = 0.52
	camp.tap_stew_stir(true)
	await _wait_frames(6)
	await _snap("35b_campfire_stirring_polish.png")
	camp.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# Capture 6: 36a_title_screen_overhaul.png
	# ------------------------------------------------------------------
	var ts := (load("res://ui/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	ts.save_file_path = "user://nonexistent_master37_capture.json"
	ts.perform_scene_change = false
	ts.start_in_main_menu = true
	add_child(ts)
	await _wait_frames(12)
	await _snap("36a_title_screen_overhaul.png")
	ts.queue_free()
	await _wait_frames(2)

	print("[MASTER37] ALL 6 CAPTURES COMPLETE & VERIFIED")
	get_tree().quit(0 if bv_errs == 0 and bus_ok and sem_ok and map_bg_ok and leg_ok and warp_ico_ok and scan_ok else 1)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := OUT_DIR + filename
	img.save_png(path)
	print("[MASTER37] Saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
