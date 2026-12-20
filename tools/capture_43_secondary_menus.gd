extends Node

## GPU Visual Verification Capture: Phase 1 Secondary Menus Batch (43a-43d)
## Saves to D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/:
##   - 43a_party_box.png        (Active Party + AmberBox Matrix side-by-side)
##   - 43b_bag_relics.png       (7-Pocket HD-2D Bag UI on Held Relics pocket)
##   - 43c_mart_crafting.png    (Ochre Basin Tech-Mart + Apricorn Ball-Crafting side-by-side)
##   - 43d_trainer_settings.png (TrainerSettings / OptionsMenu Audio + Gameplay/Battle tabs)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_captures")


func _wait_frames(n: int = 4) -> void:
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
	for py in range(h):
		for dx in range(3, 5):
			out.set_pixel(img_l.get_width() + dx, py, Color("#C89B4B"))
	return out


func _run_captures() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(4)

	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: int = int(bv.get("error_count", 1))
	print("[CAPTURE 43] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.player_starter_id = "kindlony"
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	GameState.wallet = 2450
	GameState.cleared_apex_trials = ["trial_01_taro"]

	var p0 := GameState.create_creature("kindlony", 8, "adamant")
	p0["caught_ball_id"] = "poke_ball"
	p0["held_item"] = "charred_relic"
	p0["exp"] = int(GameState.get_exp_for_next_level(8) * 0.65)
	var p1 := GameState.create_creature("trilobug", 6, "impish")
	p1["caught_ball_id"] = "net_ball"
	p1["is_shiny"] = true
	p1["hp"] = int(p1["max_hp"]) - 6
	var p2 := GameState.create_creature("sapshell", 6, "bold")
	p2["caught_ball_id"] = "dusk_ball"
	p2["status"] = "par"
	var p3 := GameState.create_creature("microrapt", 5, "jolly")
	p3["caught_ball_id"] = "friend_ball"
	GameState.party = [p0, p1, p2, p3]

	var b0 := GameState.create_creature("finnyx", 7, "modest")
	b0["caught_ball_id"] = "dive_ball"
	var b1 := GameState.create_creature("cycylo", 7, "careful")
	b1["caught_ball_id"] = "great_ball"
	var b2 := GameState.create_creature("archaoplume", 6, "timid")
	b2["caught_ball_id"] = "quick_ball"
	var b3 := GameState.create_creature("tricerock", 11, "adamant")
	b3["caught_ball_id"] = "heavy_ball"
	b3["is_shiny"] = true
	b3["held_item"] = "charred_relic"
	var b4 := GameState.create_creature("trilobug", 11, "impish")
	b4["caught_ball_id"] = "nest_ball"
	var b5 := GameState.create_creature("amberglow", 8, "calm")
	b5["caught_ball_id"] = "moon_ball"
	GameState.storage_box = [b0, b1, b2, b3, b4, b5]

	GameState.bag = {
		"potion": 6,
		"super_potion": 3,
		"antidote": 4,
		"revive": 2,
		"poke_ball": 12,
		"great_ball": 5,
		"quick_ball": 4,
		"dusk_ball": 3,
		"heavy_ball": 2,
		"moon_ball": 2,
		"oran_sap_berry": 5,
		"amber_sitrus_berry": 3,
		"cinder_pecha_berry": 4,
		"charred_relic": 2,
		"primal_fang": 1,
		"amber_heart": 1,
		"leftovers": 1,
		"chrono_capacitor": 1,
		"everstone": 1,
		"ember_relic": 1,
		"tm_rock_slide": 1,
		"raptor_claw_fossil": 1,
		"amber_rod_old": 1,
		"ptero_whistle": 1,
		"amber_shard": 4,
		"white_apricorn": 5,
		"red_apricorn": 4,
		"blue_apricorn": 6,
		"black_apricorn": 3,
		"pink_apricorn": 4,
		"green_apricorn": 5,
		"yellow_apricorn": 4,
	}
	# Enable an active Lure pill in overworld to verify modal overlay cleanly suppresses it!
	GameState.active_lure_steps = 45
	GameState.active_repel_steps = 30

	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.5, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true, false)

	# Mount Ochre Basin live backdrop
	GameState.pending_warp_spawn_id = "OchrebasinSpawn"
	var ob := (load("res://scenes/overworld/ochrebasin.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(ob)
	await _wait_frames(8)

	# --- 43a: Active Party + AmberBox Matrix side-by-side ---
	ob.pause_menu.open_menu(false)
	ob.pause_menu._focus_party_strip()
	if ob.pause_menu._party_card_buttons.size() > 1:
		ob.pause_menu._party_card_buttons[1].grab_focus()
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_party := get_viewport().get_texture().get_image()
	ob.pause_menu.close_menu()
	await _wait_frames(3)

	var abox := AmberBoxUI.new()
	add_child(abox)
	await _wait_frames(4)
	abox.set_wallpaper_index(3)
	abox.select_entry("box", 3)
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_box := get_viewport().get_texture().get_image()
	abox.close()
	await _wait_frames(3)

	var stitched := _stitch_side_by_side(img_party, img_box)
	stitched.save_png("%s/43a_party_box.png" % OUT_DIR)
	print("[CAPTURE 43] Saved 43a_party_box.png (%dx%d)" % [stitched.get_width(), stitched.get_height()])

	# --- 43b: Bag / Held Relics (7-Pocket HD-2D BagPopup opened via PauseMenu transition check) ---
	ob.pause_menu.open_menu(false)
	await _wait_frames(3)
	var bag_ui := ob.pause_menu.open_bag()
	await _wait_frames(4)
	bag_ui.set_pocket(3) # HELD RELICS pocket
	await _wait_frames(3)
	# Verify keyboard navigation [W/S] steps cleanly across Held Relics
	var s_ev := InputEventKey.new()
	s_ev.keycode = KEY_S
	s_ev.pressed = true
	bag_ui._unhandled_input(s_ev)
	await _wait_frames(2)
	var bag_nav_ok := bag_ui.selected_item_index == 1
	# Select charred_relic via select_item so focus + amber highlight stay strictly single-row
	for ri in range(bag_ui._current_items.size()):
		if str(bag_ui._current_items[ri].get("id", "")) == "charred_relic":
			bag_ui.select_item(ri)
			break
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_bag := get_viewport().get_texture().get_image()
	img_bag.save_png("%s/43b_bag_relics.png" % OUT_DIR)
	print("[CAPTURE 43] Saved 43b_bag_relics.png (%dx%d) nav_ok=%s" % [img_bag.get_width(), img_bag.get_height(), str(bag_nav_ok)])
	bag_ui.close_popup()
	await _wait_frames(3)
	var pause_restored_ok: bool = ob.pause_menu.is_menu_open() and ob.pause_menu._root_control.visible
	ob.pause_menu.close_menu()
	await _wait_frames(3)
	print("[CAPTURE 43] Pause-menu Bag transition restored=%s" % str(pause_restored_ok))

	# --- 43c: Mart (Tech-Mart) + Apricorn Pokéball Crafting side-by-side ---
	var shop_ui := TradingPostShopPopup.new()
	add_child(shop_ui)
	await _wait_frames(4)
	shop_ui.set_buy_quantity_index(1) # x5 quantity selector active
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_shop := get_viewport().get_texture().get_image()
	shop_ui.queue_free()
	await _wait_frames(3)

	var craft_ui := ApricornCraftShopPopup.new()
	add_child(craft_ui)
	await _wait_frames(4)
	craft_ui.set_craft_quantity_index(1) # x3 batch selector active
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_craft := get_viewport().get_texture().get_image()
	var craft_only_7 := craft_ui.get_displayed_ball_ids().size() == 7
	craft_ui.queue_free()
	await _wait_frames(3)

	var stitched_mart := _stitch_side_by_side(img_shop, img_craft)
	stitched_mart.save_png("%s/43c_mart_crafting.png" % OUT_DIR)
	print("[CAPTURE 43] Saved 43c_mart_crafting.png (%dx%d) apricorn_count_7=%s" % [stitched_mart.get_width(), stitched_mart.get_height(), str(craft_only_7)])

	# --- 43d: TrainerSettings / OptionsMenu (Audio sliders left + Gameplay/Battle & Extinction indicator right) ---
	var opt_ps := load("res://ui/options_menu.tscn") as PackedScene
	var opt_ui := opt_ps.instantiate() as OptionsMenu
	add_child(opt_ui)
	await _wait_frames(6)
	var pills_hidden_ok: bool = not ob._ecosystem_hud_box.visible
	await RenderingServer.frame_post_draw
	var img_opt_audio := get_viewport().get_texture().get_image()

	# Switch to Gameplay tab showing Extinction Mode indicator + Text Speed
	opt_ui.select_tab(OptionsMenu.Tab.GAMEPLAY, false)
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_opt_game := get_viewport().get_texture().get_image()

	# Also verify Battle tab has Battle Animations toggle & persists cleanly
	opt_ui.select_tab(OptionsMenu.Tab.BATTLE, false)
	await _wait_frames(3)
	var has_battle_anim_row := false
	for re in opt_ui._row_entries:
		if str(re.get("key", "")) == "battle_animations":
			has_battle_anim_row = true
	opt_ui.queue_free()
	await _wait_frames(3)

	var stitched_opt := _stitch_side_by_side(img_opt_audio, img_opt_game)
	stitched_opt.save_png("%s/43d_trainer_settings.png" % OUT_DIR)
	print("[CAPTURE 43] Saved 43d_trainer_settings.png (%dx%d) pills_hidden=%s battle_anim_row=%s" % [
		stitched_opt.get_width(), stitched_opt.get_height(), str(pills_hidden_ok), str(has_battle_anim_row)
	])

	GameState.active_lure_steps = 0
	GameState.active_repel_steps = 0
	ob.queue_free()
	await _wait_frames(4)

	var all_ok := (bv_errs == 0) and bag_nav_ok and pause_restored_ok and craft_only_7 and pills_hidden_ok and has_battle_anim_row
	print("[CAPTURE 43] ALL CHECKS PASSED=%s" % str(all_ok))
	get_tree().quit(0 if all_ok else 1)
