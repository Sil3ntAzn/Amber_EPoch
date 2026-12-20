extends Node

## Visual Verification Capture Suite for Phase 2 Master Bundle:
##  - 28a_route1_rival_vex.png            (Route 1 north exit: Rival Vex dialogue + follower + amber capsule + wild route COMBO pill)
##  - 28b_ochrebasin_town_hub.png         (Ochrebasin clean first hub: Med-Bay, Tech-Mart, Trial #1 Arena, lifted bark bubble, 0 COMBO pill)
##  - 28c_warden_taro_trial.png           (Warden Taro's Rock/Ground Apex Trial #1 hall: conduit plates, Trialists, raised Battle Dais)
##  - 28d_thematic_party_and_amberbox.png (Side-by-side Carved-Basalt Party Menu + AmberBox Containment Matrix with Quick-Inspect Card)
##  - 28e_fossil_dig_and_campsite.png     (Side-by-side Route 1 Fossil Digging Mini-Game + Cozy Route 1 Campsite clearing with idling party)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _stitch_side_by_side(img_l: Image, img_r: Image) -> Image:
	if img_l.get_format() != Image.FORMAT_RGBA8:
		img_l.convert(Image.FORMAT_RGBA8)
	if img_r.get_format() != Image.FORMAT_RGBA8:
		img_r.convert(Image.FORMAT_RGBA8)
	var w := img_l.get_width() + img_r.get_width() + 8
	var h := maxi(img_l.get_height(), img_r.get_height())
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color("#121016"))
	out.blit_rect(img_l, Rect2i(Vector2i.ZERO, img_l.get_size()), Vector2i(0, 0))
	out.blit_rect(img_r, Rect2i(Vector2i.ZERO, img_r.get_size()), Vector2i(img_l.get_width() + 8, 0))
	# Crisp 2px amber divider seam between panels
	for py in range(h):
		for dx in range(3, 5):
			out.set_pixel(img_l.get_width() + dx, py, Color("#C89B4B"))
	return out


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _wait_frames(3)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	# Prepare realistic Phase 2 player party & box
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag(StoryFlags.ACT1_VEX_ROUTE1_EXIT, false, false)
	GameState.set_flag(StoryFlags.APEX_TRIAL_1_CLEARED, false, false)
	GameState.defeated_trainers.erase("rival_vex_route1_exit")
	GameState.player_starter_id = "kindlony"
	GameState.trainer_name = "Aurora"
	GameState.wallet = 2450

	var p0 := GameState.create_creature("kindlony", 8, "adamant")
	p0["held_item"] = "oran_sap_berry"
	p0["exp"] = int(GameState.get_exp_for_next_level(8) * 0.65)
	var p1 := GameState.create_creature("trilobug", 6, "impish")
	p1["is_shiny"] = true
	p1["hp"] = int(p1["max_hp"]) - 6
	p1["exp"] = int(GameState.get_exp_for_next_level(6) * 0.40)
	var p2 := GameState.create_creature("sapshell", 6, "bold")
	p2["status"] = "par"
	p2["held_item"] = "amber_sitrus_berry"
	var p3 := GameState.create_creature("microrapt", 5, "jolly")
	GameState.party = [p0, p1, p2, p3]
	GameState.storage_box = [
		GameState.create_creature("finnyx", 7, "modest"),
		GameState.create_creature("cycylo", 7, "careful"),
		GameState.create_creature("archaoplume", 6, "timid"),
		GameState.create_creature("tricerock", 10, "adamant"),
		GameState.create_creature("amberglow", 8, "calm"),
		GameState.create_creature("tyrunt", 9, "jolly"),
	]
	GameState.storage_box[3]["is_shiny"] = true
	GameState.storage_box[3]["held_item"] = "charred_relic"

	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true, false)

	# ------------------------------------------------------------------
	# 1. 28a_route1_rival_vex.png (Route 1 north exit + Rival Vex encounter + wild COMBO pill)
	# ------------------------------------------------------------------
	CatchComboManager.reset_combo()
	CatchComboManager.on_species_caught("trilobug")
	CatchComboManager.on_species_caught("trilobug")
	CatchComboManager.on_species_caught("trilobug")
	GameState.pending_warp_spawn_id = "Route1Spawn"
	var r1 := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1)
	await _wait_frames(8)
	r1.player.global_position = Vector2(384.0, 166.0)
	r1.player.set_facing(Vector2.UP)
	if is_instance_valid(r1.follower):
		r1.follower.global_position = Vector2(362.0, 180.0)
	r1._refresh_ecosystem_hud_pills()
	EpochMedalManager.dismiss_active_toast()
	var vex_node := r1.ysort_entities.get_node_or_null("Route1RivalVexEncounter") as Route1RivalVexEncounter
	if vex_node != null:
		vex_node.trigger_encounter(r1.player)
		vex_node._finish_line_instantly()
	await _wait_frames(12)
	EpochMedalManager.dismiss_active_toast()
	await _wait_frames(2)
	var img_28a := get_viewport().get_texture().get_image()
	img_28a.save_png("%s/28a_route1_rival_vex.png" % OUT_DIR)
	print("[CAPTURE] Saved 28a_route1_rival_vex.png (%dx%d)" % [img_28a.get_width(), img_28a.get_height()])

	# Also capture Route 1 Campsite clearing live (right side of 28e!)
	if vex_node != null:
		vex_node._close_dialogue_ui(true)
	r1.player.global_position = Vector2(452.0, 452.0)
	r1.player.set_facing(Vector2.UP)
	if is_instance_valid(r1.follower):
		r1.follower.global_position = Vector2(430.0, 456.0)
	EpochMedalManager.dismiss_active_toast()
	await _wait_frames(14)
	var img_camp_world := get_viewport().get_texture().get_image()
	r1.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 2. 28b_ochrebasin_town_hub.png (Clean First Hub + Lifted Bark + Hidden COMBO Pill)
	# ------------------------------------------------------------------
	GameState.pending_warp_spawn_id = "OchrebasinSpawn"
	var ob := (load("res://scenes/overworld/ochrebasin.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(ob)
	await _wait_frames(8)
	ob.player.global_position = Vector2(352.0, 268.0)
	ob.player.set_facing(Vector2.UP)
	if is_instance_valid(ob.follower):
		ob.follower.global_position = Vector2(332.0, 282.0)
	ob._refresh_ecosystem_hud_pills()
	EpochMedalManager.dismiss_active_toast()
	# Trigger Foreman Dax's ambient bark bubble cleanly so we visually verify +10px upward clearance!
	if is_instance_valid(ob.hd2d_stage):
		var dax := ob.ysort_entities.get_node_or_null("OchrebasinQuarryGuide") as Node2D
		var bark := ob.hd2d_stage.get_ambient_bark_for_node(dax)
		if is_instance_valid(bark):
			bark.reset_cooldown()
			bark._apply_text("Check the Med-Bay Quest Board for fresh quarry bounties!")
			bark.state = AmbientBarkBubble.BarkState.VISIBLE
			bark.state_timer = 0.2
			bark.visible = true
			bark._set_visual_alpha(1.0)
			bark._sync_screen_space_position()
	await _wait_frames(14)
	EpochMedalManager.dismiss_active_toast()
	await _wait_frames(2)
	var img_28b := get_viewport().get_texture().get_image()
	img_28b.save_png("%s/28b_ochrebasin_town_hub.png" % OUT_DIR)
	print("[CAPTURE] Saved 28b_ochrebasin_town_hub.png (%dx%d)" % [img_28b.get_width(), img_28b.get_height()])

	# ------------------------------------------------------------------
	# 3. 28d_thematic_party_and_amberbox.png (Left: Carved-Basalt Party Menu, Right: AmberBox Matrix)
	# ------------------------------------------------------------------
	# Capture Party Menu directly over live Ochrebasin HD-2D world!
	if is_instance_valid(ob.pause_menu):
		ob.pause_menu.open_menu(false)
		ob.pause_menu._focus_party_strip()
	await _wait_frames(8)
	var img_party := get_viewport().get_texture().get_image()
	if is_instance_valid(ob.pause_menu):
		ob.pause_menu.close_menu()
	await _wait_frames(4)

	# Capture AmberBox Containment Matrix over live Ochrebasin HD-2D world!
	var abox := AmberBoxUI.new()
	add_child(abox)
	await _wait_frames(4)
	abox.set_wallpaper_index(3) # Amber Cavern rich golden hexagonal wallpaper!
	abox.select_entry("box", 3) # Highlight Shiny Lv.10 Tricerock holding Charred Relic in Quick-Inspect Card!
	await _wait_frames(8)
	var img_amberbox := get_viewport().get_texture().get_image()
	abox.close()
	ob.queue_free()
	await _wait_frames(4)

	var img_28d := _stitch_side_by_side(img_party, img_amberbox)
	img_28d.save_png("%s/28d_thematic_party_and_amberbox.png" % OUT_DIR)
	print("[CAPTURE] Saved 28d_thematic_party_and_amberbox.png (%dx%d)" % [img_28d.get_width(), img_28d.get_height()])

	# ------------------------------------------------------------------
	# 4. 28c_warden_taro_trial.png (Apex Trial #1 Rock/Ground Hall: Conduit Plates, Trialists & Warden Taro)
	# ------------------------------------------------------------------
	var t1 := (load("res://overworld/interiors/apex_trial_1.tscn") as PackedScene).instantiate() as ApexTrial1Interior
	add_child(t1)
	await _wait_frames(10)
	if is_instance_valid(t1.player):
		t1.player.global_position = Vector2(0.0, 26.0)
		t1.player.set_facing(Vector2.UP)
	if is_instance_valid(t1.follower):
		t1.follower.global_position = Vector2(-22.0, 40.0)
	await _wait_frames(12)
	var img_28c := get_viewport().get_texture().get_image()
	img_28c.save_png("%s/28c_warden_taro_trial.png" % OUT_DIR)
	print("[CAPTURE] Saved 28c_warden_taro_trial.png (%dx%d)" % [img_28c.get_width(), img_28c.get_height()])
	t1.queue_free()
	await _wait_frames(4)

	# ------------------------------------------------------------------
	# 5. 28e_fossil_dig_and_campsite.png (Left: Route 1 Fossil Dig Mini-Game, Right: Cozy Route 1 Campsite Clearing)
	# ------------------------------------------------------------------
	var dig_ui := (load("res://ui/fossil_dig.tscn") as PackedScene).instantiate() as FossilDigMiniGame
	dig_ui.generate_wall("route_1_basalt_wall", 4242)
	add_child(dig_ui)
	await _wait_frames(4)
	if not dig_ui.hidden_treasures.is_empty():
		var tr0: Dictionary = dig_ui.hidden_treasures[0]
		var r0: Rect2i = tr0["rect"] as Rect2i
		dig_ui.select_tool(FossilDigMiniGame.Tool.SLEDGEHAMMER)
		dig_ui.strike_cell(r0.position.x + 1, r0.position.y + 1)
		dig_ui.select_tool(FossilDigMiniGame.Tool.CHISEL)
		for cy in range(r0.position.y, r0.end.y):
			for cx in range(r0.position.x, r0.end.x):
				for _k in range(4):
					if int((dig_ui.grid_layers[cy] as Array)[cx]) > 0:
						dig_ui.strike_cell(cx, cy)
	if dig_ui.hidden_treasures.size() >= 2:
		var tr1: Dictionary = dig_ui.hidden_treasures[1]
		var r1_rect: Rect2i = tr1["rect"] as Rect2i
		dig_ui.select_tool(FossilDigMiniGame.Tool.CHISEL)
		for _k in range(3):
			dig_ui.strike_cell(r1_rect.position.x, r1_rect.position.y)
	await _wait_frames(6)
	var img_dig := get_viewport().get_texture().get_image()
	dig_ui.queue_free()

	var img_28e := _stitch_side_by_side(img_dig, img_camp_world)
	img_28e.save_png("%s/28e_fossil_dig_and_campsite.png" % OUT_DIR)
	print("[CAPTURE] Saved 28e_fossil_dig_and_campsite.png (%dx%d)" % [img_28e.get_width(), img_28e.get_height()])

	CatchComboManager.reset_combo()
	await _wait_frames(2)
	get_tree().quit(0)
