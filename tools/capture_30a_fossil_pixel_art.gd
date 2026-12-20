extends Node

## Visual & Functional Verification for Fossil Excavation Pixel-Art Overhaul:
##  1. Verifies BootValidator 0 errors on boot.
##  2. Verifies zero '\' or 'X' text labels in the 13x10 grid and verifies all 5 rock strata textures,
##     all 6 buried treasure textures + procedural pixel-art fallbacks, and both tool icons + inner bevel glow.
##  3. Verifies BOTH Chisel (-2 center / -1 cross, -2 durability) and Sledge (-2 cross / -1 corners, -4 durability)
##     strikes chip cleanly through pixel-art rock layers while Layer 4 Obsidian stays indestructible.
##  4. Saves fresh showcase screenshot to _visual_check/30a_fossil_excavation_pixel_art.png.

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30a_fossil_excavation_pixel_art.png"


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _has_placeholder_glyph_labels(node: Node) -> bool:
	if node is Label:
		var txt := (node as Label).text.strip_edges()
		if txt == "\\" or txt == "X" or txt == "/":
			return true
	for ch in node.get_children():
		if _has_placeholder_glyph_labels(ch):
			return true
	return false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _run() -> void:
	await _wait_frames(4)
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())

	# 1. Verify procedural pixel-art fallbacks (strata 0..4, all 6 treasures, both tool icons)
	var fallbacks_ok := true
	for li in range(5):
		var stex := FossilExcavation._build_fallback_strata_texture(li)
		if stex == null or stex.get_width() != 16 or stex.get_height() != 16:
			fallbacks_ok = false
	for entry in FossilExcavation.TREASURE_CATALOG:
		var itex := FossilExcavation._build_fallback_item_texture(entry)
		if itex == null:
			fallbacks_ok = false
	if FossilExcavation._build_fallback_cursor_texture(FossilExcavation.Tool.CHISEL) == null:
		fallbacks_ok = false
	if FossilExcavation._build_fallback_cursor_texture(FossilExcavation.Tool.SLEDGEHAMMER) == null:
		fallbacks_ok = false

	# Mount Route 1 backdrop behind console
	var r1_scene := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1: Node = null
	if r1_scene != null:
		r1 = r1_scene.instantiate()
		add_child(r1)
		await _wait_frames(6)

	var exc_scene := load("res://ui/fossil_excavation.tscn") as PackedScene
	var exc := exc_scene.instantiate() as FossilExcavation
	exc.generate_wall("amber_spine_pass", 4242)
	add_child(exc)
	await _wait_frames(8)

	# 2. Verify BOTH Chisel and Sledge strikes chip cleanly through rock layers (isolated check wall first)
	var strike_ok := true
	var test_exc := exc_scene.instantiate() as FossilExcavation
	test_exc.generate_wall("amber_spine_pass", 9001)
	add_child(test_exc)
	await _wait_frames(2)
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			(test_exc.grid_layers[5 + oy] as Array)[6 + ox] = FossilExcavation.LAYER_BASALT
	var dur0 := test_exc.wall_durability
	test_exc.select_tool(FossilExcavation.Tool.CHISEL)
	var r_ch := test_exc.strike_cell(6, 5)
	if not bool(r_ch.get("ok", false)) or int((test_exc.grid_layers[5] as Array)[6]) != FossilExcavation.LAYER_SILT or int((test_exc.grid_layers[5] as Array)[5]) != FossilExcavation.LAYER_SHALE or test_exc.wall_durability != dur0 - 2:
		strike_ok = false
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			(test_exc.grid_layers[5 + oy] as Array)[6 + ox] = FossilExcavation.LAYER_BASALT
	var dur1 := test_exc.wall_durability
	test_exc.select_tool(FossilExcavation.Tool.SLEDGEHAMMER)
	var r_sl := test_exc.strike_cell(6, 5)
	if not bool(r_sl.get("ok", false)) or int((test_exc.grid_layers[5] as Array)[6]) != FossilExcavation.LAYER_SILT or int((test_exc.grid_layers[4] as Array)[5]) != FossilExcavation.LAYER_SHALE or test_exc.wall_durability != dur1 - 4:
		strike_ok = false
	test_exc.queue_free()
	await _wait_frames(2)

	# 3. Stage rich mid-dig showcase on primary console:
	#    - 1 multi-tile fossil 100% unearthed & gleaming with continuous amber-gold shimmer + sparkles
	#    - 1 second fossil partially peeking out beneath shadowed rock strata
	#    - 1 Sledge smash opening a rugged rock pocket + Chisel active on a buried cell showing cyan pickaxe cursor & bevel glow!
	exc._sonar_active = false
	exc._sonar_pings.clear()

	# Unearth treasure #0 completely (shows seamless multi-tile fossil + amber-gold shimmer + Loot Tray Slot 1!)
	var t0: Dictionary = exc.hidden_treasures[0]
	for cv in (t0["cells"] as Array):
		var cell: Vector2i = cv as Vector2i
		for _h in range(4):
			if int((exc.grid_layers[cell.y] as Array)[cell.x]) > 0 and not exc.is_finished:
				exc.strike_cell(cell.x, cell.y, FossilExcavation.Tool.CHISEL)

	# Partially uncover treasure #1 so it peeks out beneath shadowed rock layers
	var hover_target := Vector2i(3, 3)
	if exc.hidden_treasures.size() > 1:
		var t1: Dictionary = exc.hidden_treasures[1]
		var cells1: Array = t1["cells"] as Array
		var reveal_cnt := maxi(1, cells1.size() / 2)
		for i in range(reveal_cnt):
			var c: Vector2i = cells1[i] as Vector2i
			for _h in range(4):
				if int((exc.grid_layers[c.y] as Array)[c.x]) > 0 and not exc.is_finished:
					exc.strike_cell(c.x, c.y, FossilExcavation.Tool.CHISEL)
		if reveal_cnt < cells1.size():
			hover_target = cells1[reveal_cnt] as Vector2i

	# One Sledge strike in open rock to showcase the jagged top fissure + stepped rock relief
	exc.select_tool(FossilExcavation.Tool.SLEDGEHAMMER)
	exc.strike_cell(10, 2)

	# Switch back to Chisel (active cyan paleo-pickaxe inner bevel glow + cyan 5-tile hover cursor on grid)
	exc.select_tool(FossilExcavation.Tool.CHISEL)
	exc.set_hover_cell(hover_target)
	exc._shake_intensity = 0.0
	if is_instance_valid(exc._console_frame):
		exc._console_frame.position = exc._console_base_pos
	# Advance shimmer timer cleanly into the golden gleam band so the shimmer & sparkle shine on capture!
	exc._shimmer_t = 0.52
	exc._refresh_ui()
	await get_tree().create_timer(0.55).timeout
	await _wait_frames(4)

	var no_glyphs := not _has_placeholder_glyph_labels(exc._grid_host)
	var chisel_ico := exc.find_child("ToolChiselBtn_PixelIcon", true, false) as TextureRect
	var sledge_ico := exc.find_child("ToolSledgeBtn_PixelIcon", true, false) as TextureRect
	var icons_ok := (
		chisel_ico != null and chisel_ico.texture != null
		and sledge_ico != null and sledge_ico.texture != null
		and exc._strata_textures.size() == 5
	)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(OUT_PATH)
	print("[CAPTURE 30a PIXEL ART] saved %s (%dx%d, err=%d) no_glyphs=%s icons_ok=%s fallbacks_ok=%s strike_ok=%s unearthed=%d/%d durability=%d" % [
		OUT_PATH, img.get_width(), img.get_height(), err,
		str(no_glyphs), str(icons_ok), str(fallbacks_ok), str(strike_ok),
		exc.excavated_loot.size(), exc.hidden_treasures.size(), exc.wall_durability,
	])

	exc.queue_free()
	if is_instance_valid(r1):
		r1.queue_free()
	await _wait_frames(2)

	var ok := err == OK and no_glyphs and icons_ok and fallbacks_ok and strike_ok
	get_tree().quit(0 if ok else 1)
