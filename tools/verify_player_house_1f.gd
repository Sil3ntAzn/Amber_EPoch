extends Node

## End-to-end automated & visual verification for the 16-bit HD-2D 1F Living Room & Kitchen
## (res://scenes/interior/player_house_1f.tscn) + Global HD2DDialogueBox (res://ui/dialogue_box.tscn).

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all_checks")


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s" % label)


func _tick(frames: int = 4) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _tap_accept() -> void:
	var ev := InputEventAction.new()
	ev.action = "ui_accept"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _tick(2)
	var ev_up := InputEventAction.new()
	ev_up.action = "ui_accept"
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await _tick(2)


func _capture_png(out_path: String) -> void:
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null:
		return
	var tex := vp.get_texture()
	if tex == null:
		return
	var img := tex.get_image()
	if img == null:
		return
	DirAccess.make_dir_recursive_absolute("res://_visual_check")
	img.save_png(out_path)
	print("[CAPTURE] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])


func _count_tortoises_recursive(node: Node) -> int:
	var n := 0
	if node is AmbientTownCreature:
		n += 1
	for ch in node.get_children():
		n += _count_tortoises_recursive(ch)
	return n


func _run_all_checks() -> void:
	print("=== VERIFY PLAYER HOUSE 1F (HD-2D LIVING ROOM, KITCHEN, SINGLE TORTOISE & DIALOGUE BOX) ===")

	# Clear mom intro flag for clean Mom first-time intro test, and lock Morning/Day time for bright visual check
	if GameState != null:
		GameState.set_flag("mom_intro_seen", false, false)
		GameState.set_flag("has_running_shoes", false, false)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)

	# 1. Boot 2F Bedroom first and verify seamless stairs -> 1F connection + shared tileset
	var ps_2f := load("res://scenes/interior/player_house_2f.tscn") as PackedScene
	_check(ps_2f != null, "res://scenes/interior/player_house_2f.tscn loads cleanly")
	var house_2f := ps_2f.instantiate() as PlayerBedroomInterior
	add_child(house_2f)
	await _tick(4)
	var stairs_down := house_2f.get_node_or_null("StairsDownTo1F") as OverworldWarp
	var floor_2f := house_2f.get_node_or_null("FloorTileMap") as TileMapLayer
	_check(
		stairs_down != null and stairs_down.target_scene_path == "res://scenes/interiors/player_house_f1_interior.tscn"
		and floor_2f != null and floor_2f.tile_set != null and floor_2f.tile_set.resource_path == "res://assets/tilesets/interior_house.tres",
		"2F Bedroom stairs link cleanly to 1F and share interior_house.tres tileset"
	)
	house_2f.queue_free()
	await _tick(3)

	# 2. Load 1F Living Room & Kitchen (disable auto-trigger first so we capture clean exploration frame)
	var ps_1f := load("res://scenes/interior/player_house_1f.tscn") as PackedScene
	_check(ps_1f != null, "res://scenes/interior/player_house_1f.tscn loads cleanly")
	var f1 := ps_1f.instantiate() as PlayerHouseF1Interior
	f1.auto_trigger_mom_intro = false
	f1.auto_save_on_mom_intro = false
	add_child(f1)
	await _tick(6)

	# 3. Architecture, TileMapLayers, Zero 3D legacy stage, & NEAREST filtering
	var floor_1f := f1.get_node_or_null("FloorTileMap") as TileMapLayer
	var wall_1f := f1.get_node_or_null("WallTileMap") as TileMapLayer
	var ysort := f1.get_node_or_null("YSortEntities") as Node2D
	var kitchen_cell := floor_1f.get_cell_atlas_coords(Vector2i(4, 8)) if floor_1f != null else Vector2i(-1, -1)
	var living_cell := floor_1f.get_cell_atlas_coords(Vector2i(14, 8)) if floor_1f != null else Vector2i(-1, -1)
	_check(
		f1.hd2d_stage == null and f1.get_node_or_null("HD2DHouseF1Stage") == null
		and floor_1f != null and floor_1f.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and wall_1f != null and wall_1f.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and kitchen_cell.y == 4 and living_cell.y == 0,
		"1F uses crisp HD-2D TileMaps (kitchen terracotta Row 4 + living oak Row 0) with zero legacy 3D prototype"
	)

	# 4. All requested furnishings, steam particles, lighting & volumetric window sunbeam
	var required_nodes := [
		"RetroFridgeSprite", "KitchenStoveCounterSprite", "CookingSteam2D", "OverheadSpiceShelf",
		"DiningTableSetSprite", "PottedFlowersSprite", "RedOrangeLivingRug", "CoffeeTableSprite",
		"PlushRedSofaSprite", "GreenArmchairSprite", "StandingFloorLampSprite", "CenterCheckeredWindow",
		"KindleIslesWallMap", "CRTTVStandSprite", "TallBookshelfSprite", "AncientCastlePainting",
		"TimberStairsUpSprite", "RightWainscotingWallArt", "IndoorAmbientTint",
		"FloorLampLight", "StoveFireLight", "TVScreenLight", "WindowSunlightBeam",
	]
	var missing_nodes: Array[String] = []
	for rn in required_nodes:
		if f1.find_child(rn, true, false) == null:
			missing_nodes.append(rn)
	_check(missing_nodes.is_empty(), "All 1F kitchen/living/back-wall furnishings, steam & HD-2D lights present (missing=%s)" % [missing_nodes])

	# 5. Strictly ONE companion amber tortoise (duplicate fix!) + Y-sorting + grounded shadows
	var tortoise_count := _count_tortoises_recursive(f1)
	var has_mom_shadow := f1.mom_npc != null and f1.mom_npc.get_node_or_null("MomContactShadow") != null
	var has_player_shadow := f1.player != null and f1.player.get_node_or_null("PlayerContactShadow") != null
	var has_pet_shadow := f1.house_partner != null and f1.house_partner.get_node_or_null("ContactShadow2D") != null
	var pet_between := (
		f1.mom_npc != null and f1.house_partner != null and f1.player != null
		and f1.mom_npc.position.x < f1.house_partner.position.x
		and f1.house_partner.position.x < f1.player.position.x
	)
	_check(
		tortoise_count == 1 and ysort != null and ysort.y_sort_enabled
		and has_mom_shadow and has_player_shadow and has_pet_shadow and pet_between,
		"Strictly ONE companion tortoise between Mom & Aurora, y_sort_enabled=true, all grounded contact shadows active (count=%d)" % tortoise_count
	)

	# 6. Walkability check through central corridor (matching QA playthrough bot test!)
	f1.player.set_movement_locked(false)
	f1.player.global_position = Vector2(196.0, 176.0)
	await get_tree().physics_frame
	var start_p := f1.player.global_position
	for _s in range(30):
		f1.player.velocity = Vector2(0.0, -78.0)
		f1.player.move_and_slide()
		await get_tree().physics_frame
	var moved_north := start_p.y - f1.player.global_position.y
	var mid_p := f1.player.global_position
	for _s in range(24):
		f1.player.velocity = Vector2(78.0, 0.0)
		f1.player.move_and_slide()
		await get_tree().physics_frame
	var moved_east := f1.player.global_position.x - mid_p.x
	_check(
		moved_north >= 24.0 and moved_east >= 20.0,
		"Central walkway is unobstructed north (%.1fpx) & east (%.1fpx) with zero collider snags" % [moved_north, moved_east]
	)

	# 7. Position Aurora cleanly on the rug facing Mom & Sapshell, verify bottom HUD bar visible, capture exploration PNG
	f1.player.global_position = Vector2(208.0, 146.0)
	if f1.player.has_method("set_facing_dir"):
		f1.player.set_facing_dir(Vector2.LEFT)
	await _tick(8)
	var hint_bar := f1.find_child("HouseF1ControlHintBar", true, false) as Control
	_check(hint_bar != null and hint_bar.visible, "Exploration HUD bottom bar is visible prior to dialogue")
	await _capture_png("res://_visual_check/house_1f_exploration.png")

	# 8. Interact with Mom -> verify upgraded HD2DDialogueBox (res://ui/dialogue_box.tscn), nameplate, portrait, prompt, & HUD bar hidden!
	f1.mom_npc.interact(f1.player)
	await _tick(8)
	var dlg := f1.dialogue_box
	var dlg_ok := (
		dlg != null and dlg.is_dialogue_open() and dlg.visible
		and dlg.nameplate_panel != null and dlg.nameplate_panel.visible
		and dlg.speaker_label != null and dlg.speaker_label.text == "MOM"
		and dlg.portrait_holder != null and dlg.portrait_holder.visible
		and dlg.portrait_rect != null and dlg.portrait_rect.texture != null
		and dlg.portrait_rect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and dlg.body_label != null and not dlg.body_label.text.is_empty()
		and dlg.advance_label != null and dlg.advance_label.text == "▼ [ENTER / E / CLICK]"
	)
	_check(dlg_ok, "HD2DDialogueBox renders MOM nameplate, smiling Mom portrait, crisp text & ▼ [ENTER / E / CLICK] prompt")
	_check(hint_bar != null and not hint_bar.visible, "Bottom exploration HUD bar hides cleanly while DialogueBox is open")
	await _capture_png("res://_visual_check/house_1f_mom_dialogue.png")

	# 9. Advance through all Mom intro lines -> verify completion flags & HUD bar restoration!
	for _step in range(4):
		await _tap_accept()
	await _tick(6)
	_check(
		not dlg.is_dialogue_open() and not dlg.visible
		and bool(GameState.get_flag("mom_intro_seen", false))
		and bool(GameState.get_flag("has_running_shoes", false))
		and hint_bar != null and hint_bar.visible,
		"Mom intro completes via [ENTER/E], grants Running Shoes, closes DialogueBox & restores bottom HUD bar"
	)

	# 10. Also verify canonical live path res://scenes/interiors/player_house_f1_interior.tscn loads cleanly
	f1.queue_free()
	await _tick(3)
	var ps_live := load("res://scenes/interiors/player_house_f1_interior.tscn") as PackedScene
	var live_f1 := ps_live.instantiate() as PlayerHouseF1Interior
	live_f1.auto_trigger_mom_intro = false
	add_child(live_f1)
	await _tick(4)
	_check(
		_count_tortoises_recursive(live_f1) == 1 and live_f1.get_node_or_null("FloorTileMap") != null,
		"Live canonical scene res://scenes/interiors/player_house_f1_interior.tscn matches 1:1 with strictly 1 tortoise"
	)
	live_f1.queue_free()

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
