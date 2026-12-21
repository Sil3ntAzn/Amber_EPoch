extends Node

## End-to-end automated & visual verification for the True 3D HD-2D 1F Living Room & Kitchen
## (res://scenes/interior/player_house_1f.tscn & res://scenes/interiors/player_house_f1_interior.tscn)
## + Unified Global HD2DDialogueBox (res://ui/dialogue_box.tscn) with Pokémon-style typewriter & lock.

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


func _wait_sec(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	await _tick(2)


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
	if DisplayServer.get_name() == "headless":
		return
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
	print("=== VERIFY PLAYER HOUSE 1F (TRUE 3D HD-2D DIORAMA, SINGLE SAPSHELL & POKEMON DIALOGUE) ===")

	if GameState != null:
		GameState.reset_for_new_game(false)
		GameState.trainer_name = "Aurora"
		GameState.trainer_style = "scout_b"
		GameState.set_flag("mom_intro_seen", false, false)
		GameState.set_flag("has_running_shoes", false, false)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)

	# 1. Boot 2F Bedroom first and verify seamless stairs -> 1F connection + 3D HD2DInteriorStage
	var ps_2f := load("res://scenes/interior/player_house_2f.tscn") as PackedScene
	_check(ps_2f != null, "res://scenes/interior/player_house_2f.tscn loads cleanly")
	var house_2f := ps_2f.instantiate() as PlayerBedroomInterior
	add_child(house_2f)
	await _tick(6)
	var stairs_down := house_2f.get_node_or_null("StairsDownTo1F") as OverworldWarp
	_check(
		stairs_down != null and stairs_down.target_scene_path == "res://scenes/interiors/player_house_f1_interior.tscn"
		and house_2f.hd2d_stage != null and house_2f.get_node_or_null("HD2DBedroomStage") != null,
		"2F Bedroom mounts 3D HD2DBedroomStage and stairs link cleanly to 1F"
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
	await _tick(8)

	# 3. True 3D HD-2D Stage Architecture (matching Prof. Lab & all Kindle Isles buildings!)
	var stage := f1.hd2d_stage
	var cam_3d := stage.camera if stage != null else null
	var player_bb := stage.get_node_or_null("HD2DPlayer") if stage != null else null
	var mom_bb := stage.get_node_or_null("HD2DMom") if stage != null else null
	var pet_bb := stage.get_node_or_null("HD2DHousePartner") if stage != null else null
	var floor_legacy := f1.get_node_or_null("FloorTileMap") as CanvasItem
	_check(
		stage != null and f1.get_node_or_null("HD2DHouseF1Stage") != null
		and cam_3d != null and cam_3d.current
		and player_bb != null and mom_bb != null and pet_bb != null
		and (floor_legacy == null or not floor_legacy.visible),
		"1F renders true 3D HD2DInteriorStage ('house_f1') with 3D Player/Mom/Sapshell billboards & legacy flat 2D hidden"
	)

	# 4. All interactive 1F props present & wired
	var required_props := [
		"KitchenFridge", "KitchenStovePot", "LivingRoomMesozoicMap",
		"LivingRoomTV", "LivingRoomBookshelf", "EntryFoyerCoatRack",
		"StairsUpTo2F", "FrontDoorToBasaltHaven",
	]
	var missing_props: Array[String] = []
	for rn in required_props:
		if f1.find_child(rn, true, false) == null:
			missing_props.append(rn)
	_check(missing_props.is_empty(), "All 1F kitchen/living props & warps mounted (missing=%s)" % [missing_props])

	# 5. Strictly ONE companion amber tortoise (duplicate fix!) between Mom & Aurora
	var tortoise_count := _count_tortoises_recursive(f1)
	var pet_between := (
		f1.mom_npc != null and f1.house_partner != null and f1.player != null
		and f1.mom_npc.position.x < f1.house_partner.position.x
		and f1.house_partner.position.x < f1.player.position.x
	)
	_check(
		tortoise_count == 1 and pet_between and f1.player.modulate.a == 0.0 and f1.mom_npc.modulate.a == 0.0,
		"Strictly ONE companion tortoise between Mom & Aurora, 2D sprites hidden behind 3D billboards (count=%d)" % tortoise_count
	)

	# 6. Walkability check through central corridor
	f1.player.set_movement_locked(false)
	f1.player.global_position = Vector2(192.0, 174.0)
	await get_tree().physics_frame
	var start_p := f1.player.global_position
	for _s in range(28):
		f1.player.velocity = Vector2(0.0, -78.0)
		f1.player.move_and_slide()
		await get_tree().physics_frame
	var moved_north := start_p.y - f1.player.global_position.y
	var mid_p := f1.player.global_position
	for _s in range(22):
		f1.player.velocity = Vector2(78.0, 0.0)
		f1.player.move_and_slide()
		await get_tree().physics_frame
	var moved_east := f1.player.global_position.x - mid_p.x
	_check(
		moved_north >= 24.0 and moved_east >= 20.0,
		"Central walkway is unobstructed north (%.1fpx) & east (%.1fpx) with zero collider snags" % [moved_north, moved_east]
	)

	# 7. Position Aurora cleanly on the rug facing Mom & Sapshell, verify bottom HUD bar visible, capture exploration PNG
	f1.player.global_position = Vector2(212.0, 138.0)
	f1.player.set_facing(Vector2.LEFT)
	await _tick(8)
	var hint_bar := f1.find_child("HouseF1ControlHintBar", true, false) as Control
	_check(hint_bar != null and hint_bar.visible, "Exploration HUD bottom bar is visible prior to dialogue")
	await _capture_png("res://_visual_check/house_1f_exploration.png")

	# 8. Interact with Mom -> verify upgraded HD2DDialogueBox + typewriter reveal + player frozen + HUD bar hidden
	f1.mom_npc.interact(f1.player)
	await _tick(4)
	var dlg := f1.dialogue_box
	_check(
		dlg != null and dlg.is_dialogue_open() and dlg.visible
		and f1.player.is_dialogue_or_modal_blocking(),
		"HD2DDialogueBox opens and freezes OverworldPlayer immediately"
	)
	# Wait past OPEN_DEBOUNCE_SEC, tap Space/Enter to finish revealing line 0 WITHOUT closing!
	await _wait_sec(0.18)
	if dlg.is_typing():
		await _tap_accept()
		await _tick(2)
	var dlg_ok := (
		dlg != null and dlg.is_dialogue_open() and dlg.visible
		and dlg.get_line_index() == 0
		and not dlg.is_typing()
		and dlg.nameplate_panel != null and dlg.nameplate_panel.visible
		and dlg.speaker_label != null and dlg.speaker_label.text == "MOM"
		and dlg.portrait_holder != null and dlg.portrait_holder.visible
		and dlg.portrait_rect != null and dlg.portrait_rect.texture != null
		and dlg.portrait_rect.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and dlg.body_label != null and not dlg.body_label.text.is_empty()
		and dlg.advance_label != null and dlg.advance_label.visible and dlg.advance_label.text == "▼ [ENTER / E / CLICK]"
	)
	_check(dlg_ok, "HD2DDialogueBox reveals full line 0 without skipping, showing MOM nameplate, portrait & prompt")
	_check(hint_bar != null and not hint_bar.visible, "Bottom exploration HUD bar hides cleanly while DialogueBox is open")
	await _capture_png("res://_visual_check/house_1f_mom_dialogue.png")

	# 9. Advance cleanly through all Mom intro lines (respecting typewriter + 0.12s debounce!) -> verify completion flags & HUD restoration
	var safety := 0
	while dlg.is_dialogue_open() and safety < 24:
		safety += 1
		await _wait_sec(0.16)
		await _tap_accept()
	await _tick(6)
	_check(
		not dlg.is_dialogue_open() and not dlg.visible
		and not f1.player.is_dialogue_or_modal_blocking()
		and bool(GameState.get_flag("mom_intro_seen", false))
		and bool(GameState.get_flag("has_running_shoes", false))
		and hint_bar != null and hint_bar.visible,
		"Mom intro completes line-by-line, unlocks player, grants Running Shoes, closes DialogueBox & restores bottom HUD bar"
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
		_count_tortoises_recursive(live_f1) == 1 and live_f1.hd2d_stage != null,
		"Live canonical scene res://scenes/interiors/player_house_f1_interior.tscn mounts 3D HD2DInteriorStage with strictly 1 tortoise"
	)
	live_f1.queue_free()

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
