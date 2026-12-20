extends Node

## Verification & Side-by-Side Capture for Active Party + AmberBox Matrix Polish:
##  1. Verifies exact level match between every AmberBox tile and right-hand inspection panel (zero Lv.11 vs Lv.10 mismatch).
##  2. Verifies warm amber-gold radial spotlight + recessed stone pedestal behind dark sprites (Tricerock, Trilobug)
##     and lighter inner cell recesses on selected/hovered slots.
##  3. Verifies per-creature canonical caught_ball_id Poké Ball icons (and clean poke_ball fallback on legacy unset saves)
##     on every Active Party card and in the AmberBox inspection header.
##  4. Verifies >= 6px logical horizontal spacing between dual-type pills (BUG/ROCK, BUG/POISON, GRASS/FLYING) and Lv. readout.
##  5. Saves side-by-side verification screenshot to _visual_check/31a_party_amberbox_fixed.png.

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/31a_party_amberbox_fixed.png"


func _wait_frames(n: int = 3) -> void:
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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _run() -> void:
	await _wait_frames(4)
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())

	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.player_starter_id = "kindlony"
	GameState.trainer_name = "Aurora"
	GameState.wallet = 2450

	# Active Party showcasing canonical caught_ball_id icons (including legacy unset -> poke_ball fallback!),
	# dark Trilobug portrait contrast, and dual-type pills (BUG/ROCK, BUG/POISON, GRASS/FLYING) + Lv. spacing!
	var p0 := GameState.create_creature("kindlony", 8, "adamant")
	p0.erase("caught_ball_id") # Deliberate legacy save omission -> must cleanly default to poke_ball!
	p0["held_item"] = "oran_sap_berry"
	p0["exp"] = int(GameState.get_exp_for_next_level(8) * 0.65)

	var p1 := GameState.create_creature("trilobug", 6, "impish")
	p1["caught_ball_id"] = "net_ball"
	p1["is_shiny"] = true
	p1["hp"] = int(p1["max_hp"]) - 6
	p1["exp"] = int(GameState.get_exp_for_next_level(6) * 0.40)

	var p2 := GameState.create_creature("sapshell", 6, "bold")
	p2["caught_ball_id"] = "dusk_ball"
	p2["status"] = "par"
	p2["held_item"] = "amber_sitrus_berry"

	var p3 := GameState.create_creature("microrapt", 5, "jolly")
	p3["caught_ball_id"] = "friend_ball"

	GameState.party = [p0, p1, p2, p3]

	# AmberBox showcasing dark sprites (Tricerock Lv.11, Trilobug Lv.11) + varied canonical Poké Balls + legacy fallback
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
	var b6 := GameState.create_creature("tyrunt", 9, "jolly")
	b6["caught_ball_id"] = "ultra_ball"
	var b7 := GameState.create_creature("ankylith", 12, "relaxed")
	b7.erase("caught_ball_id") # Legacy unset fallback check -> poke_ball!
	GameState.storage_box = [b0, b1, b2, b3, b4, b5, b6, b7]

	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.0, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true, false)

	# Mount live Ochrebasin HD-2D world behind both menus
	GameState.pending_warp_spawn_id = "OchrebasinSpawn"
	var ob := (load("res://scenes/overworld/ochrebasin.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(ob)
	await _wait_frames(8)

	# ------------------------------------------------------------------
	# 1. Capture Active Party Menu (Left Half) & assert pill spacing + balls!
	# ------------------------------------------------------------------
	ob.pause_menu.open_menu(false)
	ob.pause_menu._focus_party_strip()
	# Focus Trilobug (slot 1, dark sprite!) briefly or Lead slot 0 to verify focus highlight contrast!
	if ob.pause_menu._party_card_buttons.size() > 1:
		ob.pause_menu._party_card_buttons[1].grab_focus()
	await _wait_frames(6)

	var min_pill_lv_gap := 999.0
	var party_balls_ok := true
	var expected_party_balls := ["poke_ball", "net_ball", "dusk_ball", "friend_ball"]
	for i in range(ob.pause_menu._party_card_buttons.size()):
		var card := ob.pause_menu._party_card_buttons[i]
		var ball_nd := card.find_child("PartyCaughtBallIcon", true, false) as TextureRect
		var got_ball := str(ball_nd.get_meta("caught_ball_id", "")) if ball_nd != null else ""
		if ball_nd == null or ball_nd.texture == null or got_ball != expected_party_balls[i]:
			party_balls_ok = false
		var pills_row := card.find_child("PartyTypePillsRow", true, false) as Control
		var lv_lbl := card.find_child("PartyLevelLabel", true, false) as Control
		if pills_row != null and lv_lbl != null:
			var gap := lv_lbl.global_position.x - (pills_row.global_position.x + pills_row.size.x)
			min_pill_lv_gap = minf(min_pill_lv_gap, gap)

	await RenderingServer.frame_post_draw
	var img_party := get_viewport().get_texture().get_image()
	ob.pause_menu.close_menu()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 2. Capture AmberBox Matrix (Right Half) & assert EXACT level match + spotlight + balls!
	# ------------------------------------------------------------------
	var abox := AmberBoxUI.new()
	add_child(abox)
	await _wait_frames(4)
	abox.set_wallpaper_index(3) # Amber Cavern warm golden hexagonal wallpaper

	# Assert EVERY single box slot's tile level matches the inspection panel level identically!
	var all_levels_match := true
	var legacy_box_ball_ok := false
	for bi in range(GameState.storage_box.size()):
		abox.select_entry("box", bi)
		await _wait_frames(1)
		var tile_lv := abox.get_rendered_tile_level("box", bi)
		var insp_lv := abox.get_inspected_level()
		var expected_lv := int(GameState.storage_box[bi].get("level", 1))
		if tile_lv != insp_lv or insp_lv != expected_lv:
			all_levels_match = false
			push_error("AmberBox level mismatch at box[%d]: tile=%d insp=%d expected=%d" % [bi, tile_lv, insp_lv, expected_lv])
		if bi == 7:
			var insp_ball := abox.find_child("InspectorCaughtBallIcon", true, false) as TextureRect
			legacy_box_ball_ok = insp_ball != null and str(insp_ball.get_meta("caught_ball_id", "")) == "poke_ball"

	# Also check Party Strip slots inside AmberBox
	for pi in range(GameState.party.size()):
		abox.select_entry("party", pi)
		await _wait_frames(1)
		var p_tile_lv := abox.get_rendered_tile_level("party", pi)
		var p_insp_lv := abox.get_inspected_level()
		if p_tile_lv != p_insp_lv:
			all_levels_match = false

	# Leave selection on Shiny Lv.11 Tricerock (dark sprite + Heavy Ball + Charred Relic) for screenshot!
	abox.select_entry("box", 3)
	await _wait_frames(6)

	var tric_tile_lv := abox.get_rendered_tile_level("box", 3)
	var tric_insp_lv := abox.get_inspected_level()
	var has_pedestal := abox.find_child("InspectorSpotlightPedestal", true, false) != null
	var insp_ball_nd := abox.find_child("InspectorCaughtBallIcon", true, false) as TextureRect
	var tric_ball := str(insp_ball_nd.get_meta("caught_ball_id", "")) if insp_ball_nd != null else ""

	await RenderingServer.frame_post_draw
	var img_box := get_viewport().get_texture().get_image()
	abox.close()
	ob.queue_free()
	await _wait_frames(3)

	var stitched := _stitch_side_by_side(img_party, img_box)
	var err := stitched.save_png(OUT_PATH)
	print("[CAPTURE 31a FIXED] saved %s (%dx%d, err=%d) levels_match=%s tric_tile=%d tric_insp=%d tric_ball=%s legacy_ball_ok=%s pedestal=%s party_balls_ok=%s min_pill_lv_gap=%.1fpx" % [
		OUT_PATH, stitched.get_width(), stitched.get_height(), err,
		str(all_levels_match), tric_tile_lv, tric_insp_lv, tric_ball,
		str(legacy_box_ball_ok), str(has_pedestal), str(party_balls_ok), min_pill_lv_gap,
	])

	var ok := (
		err == OK
		and all_levels_match
		and tric_tile_lv == 11 and tric_insp_lv == 11
		and tric_ball == "heavy_ball"
		and legacy_box_ball_ok
		and has_pedestal
		and party_balls_ok
		and min_pill_lv_gap >= 6.0
	)
	get_tree().quit(0 if ok else 1)
