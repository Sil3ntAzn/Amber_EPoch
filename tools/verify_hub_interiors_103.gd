extends Node

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	await get_tree().process_frame
	# Detach runner from current_scene after _ready tree setup finishes so ZoneManager never frees us
	var root := get_tree().root
	if get_tree().current_scene == self:
		var dummy := Node.new()
		dummy.name = "DisposableStartScene"
		root.add_child(dummy)
		get_tree().current_scene = dummy
		await get_tree().process_frame
	print("=== VERIFY 103: HUB INTERIORS WALK-TEST & SERVICES ===")

	if ZoneManager != null:
		ZoneManager.auto_launch_roamer_battles = false

	# Seed a party member with level-up learnset + Arceus + funds for service testing
	if GameState != null:
		GameState.currency = 50000
		var starter := GameState.create_creature("kindlony", 36)
		starter["hp"] = 10
		starter["moves"] = ["tackle"]
		var arceus := GameState.create_creature("arceus", 80)
		GameState.party = [starter, arceus]

	# 1. Walk-Test Building 1: Drakeperch <-> Apex Battle Colosseum
	await _walk_test_building(
		"Apex Battle Colosseum",
		"res://scenes/overworld/drakeperch.tscn",
		"ApexColosseumEntrancePortal",
		"res://scenes/interiors/ApexBattleColosseum.tscn",
		"FromApexColosseum",
		_verify_colosseum_services
	)

	# 2. Walk-Test Building 2: Sparkcrag <-> Sparkcrag Guildhall
	await _walk_test_building(
		"Galvona Guildhall",
		"res://scenes/overworld/sparkcrag_city.tscn",
		"SparkcragGuildhallPortal",
		"res://scenes/interiors/SparkcragGuildhall.tscn",
		"FromSparkcragGuildhall",
		_verify_guildhall_services
	)

	# 3. Walk-Test Bonus Stop 1: Bogstilt <-> Apricorn & Shell Workshop
	await _walk_test_building(
		"Apricorn & Shell Workshop",
		"res://scenes/overworld/bogstilt.tscn",
		"ApricornWorkshopPortal",
		"res://scenes/interiors/BogstiltApricornWorkshop.tscn",
		"FromApricornWorkshop",
		_verify_apricorn_services
	)

	# 4. Walk-Test Bonus Stop 2: Kindle Museum <-> Hall of Epochs
	await _walk_test_hall_of_epochs()

	print("")
	print("SUMMARY: %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _assert_ok(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)


func _walk_test_building(
	label: String,
	hub_scene_path: String,
	entrance_portal_name: String,
	interior_scene_path: String,
	expected_return_spawn: String,
	service_check: Callable
) -> void:
	print("-- Walk-Testing %s --" % label)
	var ok_hub := await ZoneManager.transition_to_zone({
		"scene_path": hub_scene_path,
		"spawn_id": expected_return_spawn,
		"facing": Vector2.UP,
	})
	_assert_ok(ok_hub, "%s: Loaded entrance hub %s" % [label, hub_scene_path.get_file()])

	var hub_scene := get_tree().current_scene
	var portal := hub_scene.find_child(entrance_portal_name, true, false) as ZoneTransitionPortal
	_assert_ok(
		portal != null and portal.require_interact and portal.target_scene_path == interior_scene_path and portal.target_spawn_id == "entry_door",
		"%s: Entrance ZoneTransitionPortal '%s' uses require_interact=true -> entry_door" % [label, entrance_portal_name]
	)
	_assert_ok(portal != null and portal.position == portal.position.round(), "%s: Entrance portal snapped to integer pixel coords" % label)

	# Enter building via ZoneTransitionPortal (fires ZoneManager fade + spawn alignment + follower snap)
	var enter_t_before := ZoneManager.transition_count
	portal.interact(null)
	var wait_frames := 0
	while (ZoneManager.is_transitioning or ZoneManager.transition_count == enter_t_before) and wait_frames < 180:
		await get_tree().process_frame
		wait_frames += 1

	var interior := get_tree().current_scene as HubInteriorBase
	_assert_ok(interior != null and interior.scene_file_path == interior_scene_path, "%s: ZoneManager transitioned cleanly into %s" % [label, interior_scene_path.get_file()])
	if interior == null:
		return

	_assert_ok(interior.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "%s: Root enforces TEXTURE_FILTER_NEAREST" % label)
	_assert_ok(interior.ysort_entities != null and interior.ysort_entities.y_sort_enabled and interior.ysort_entities.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "%s: YSortEntities enforces y_sort_enabled=true & TEXTURE_FILTER_NEAREST" % label)

	var entry_marker := interior.find_child("entry_door", true, false) as Marker2D
	_assert_ok(entry_marker != null and entry_marker.position == entry_marker.position.round(), "%s: entry_door Marker2D exists at integer coords %s" % [label, str(entry_marker.position) if entry_marker != null else "null"])
	_assert_ok(
		is_instance_valid(interior.player) and interior.player.global_position == entry_marker.global_position.round(),
		"%s: Player aligned at entry_door (%s)" % [label, str(interior.player.global_position) if is_instance_valid(interior.player) else "null"]
	)
	_assert_ok(
		is_instance_valid(interior.follower) and interior.follower.global_position == interior.follower.global_position.round(),
		"%s: Follower spawned cleanly inside YSortEntities at integer coords (%s)" % [label, str(interior.follower.global_position) if is_instance_valid(interior.follower) else "null"]
	)

	if service_check.is_valid():
		await service_check.call(interior)

	# Exit building back to hub via ExitPortal
	var exit_portal := interior.find_child("ExitPortal", true, false) as ZoneTransitionPortal
	_assert_ok(exit_portal != null and exit_portal.target_spawn_id == expected_return_spawn, "%s: ExitPortal targets %s" % [label, expected_return_spawn])
	var exit_t_before := ZoneManager.transition_count
	exit_portal.interact(interior.player)
	wait_frames = 0
	while (ZoneManager.is_transitioning or ZoneManager.transition_count == exit_t_before) and wait_frames < 180:
		await get_tree().process_frame
		wait_frames += 1

	var returned_hub := get_tree().current_scene
	var ret_marker := returned_hub.find_child(expected_return_spawn, true, false) as Marker2D
	var ret_player := ZoneManager._find_player(returned_hub)
	_assert_ok(
		returned_hub != null and returned_hub.scene_file_path == hub_scene_path and ret_marker != null and is_instance_valid(ret_player) and ret_player.global_position == ret_marker.global_position.round(),
		"%s: Exit returned player cleanly to %s:%s (got scene=%s pos=%s marker=%s)" % [
			label, hub_scene_path.get_file(), expected_return_spawn,
			returned_hub.scene_file_path.get_file() if returned_hub != null else "null",
			str(ret_player.global_position) if is_instance_valid(ret_player) else "null",
			str(ret_marker.global_position.round()) if ret_marker != null else "null",
		]
	)


func _verify_colosseum_services(col: ApexBattleColosseum) -> void:
	# Quick-Heal Amber Basin restores party HP cleanly
	var prev_hp := int(GameState.party[0]["hp"])
	var max_hp := int(GameState.party[0]["max_hp"])
	col.use_quick_heal_basin(col.player)
	col.close_dialogue()
	_assert_ok(int(GameState.party[0]["hp"]) == max_hp and prev_hp < max_hp, "ApexBattleColosseum: Quick-Heal Amber Basin restores full party HP (%d -> %d)" % [prev_hp, max_hp])

	# Battle Tower Desk, Tournament Desk, Battle Dojo, AmberBox PC all open cleanly
	var m_tower := col.open_battle_tower_desk(col.player)
	_assert_ok(is_instance_valid(m_tower) and m_tower.mode == "tower", "ApexBattleColosseum: Left Desk opens Battle Tower modal")
	col.close_active_modal()

	var m_tourn := col.open_tournament_desk(col.player)
	_assert_ok(is_instance_valid(m_tourn) and m_tourn.mode == "tournament", "ApexBattleColosseum: Center Desk opens Catch & Evolve Tournament modal")
	col.close_active_modal()

	var m_dojo := col.open_battle_dojo_desk(col.player)
	_assert_ok(is_instance_valid(m_dojo), "ApexBattleColosseum: Right Desk opens BattleDojoConsole")
	col.close_active_modal()

	var m_pc := col.open_amber_box_pc(col.player)
	_assert_ok(is_instance_valid(m_pc), "ApexBattleColosseum: Side Alcove opens AmberBoxUI PC terminal")
	col.close_active_modal()


func _verify_guildhall_services(gh: SparkcragGuildhall) -> void:
	# 1. Elder Kael (Move Relearner)
	var m_relearn := gh.open_move_relearner(gh.player)
	var relearnable := GameState.get_relearnable_moves(0)
	_assert_ok(is_instance_valid(m_relearn) and not relearnable.is_empty(), "SparkcragGuildhall: Elder Morris lists relearnable moves (%d available)" % relearnable.size())
	if not relearnable.is_empty():
		var target_mv := relearnable[0]
		m_relearn._request_relearn(target_mv)
		var moves_after: Array = GameState.party[0]["moves"] as Array
		_assert_ok(moves_after.has(target_mv), "SparkcragGuildhall: Elder Morris relearned '%s' cleanly" % target_mv)
	gh.close_active_modal()

	# 2. Sera (Relic & Plate Appraiser — all 17 Plates + Judgment preview)
	var m_sera := gh.open_relic_plate_appraiser(gh.player)
	await get_tree().process_frame
	m_sera._update_plate_preview("draco_plate")
	var draco_pal := MultitypeHelper.resolve_judgment_palette("draco_plate")
	var sw_ok := m_sera._swatch_rects.size() == 3 and m_sera._swatch_rects[0].color.is_equal_approx(draco_pal[0])
	m_sera._buy_item("flame_plate", RelicPlateAppraiserModal.PLATE_PRICE)
	_assert_ok(sw_ok and int(GameState.bag.get("flame_plate", 0)) >= 1, "SparkcragGuildhall: Webb previews 3-tone Judgment colors & sells Arceus Plates")
	gh.close_active_modal()

	# 3. Bram (Name Rater)
	var m_bram := gh.open_name_rater(gh.player)
	await get_tree().process_frame
	m_bram._name_input.text = "Emberclaw"
	m_bram._on_apply_rename()
	_assert_ok(str(GameState.party[0].get("display_name", "")) == "Emberclaw", "SparkcragGuildhall: Bram renamed party creature -> 'Emberclaw'")
	gh.close_active_modal()


func _verify_apricorn_services(shop: BogstiltApricornWorkshop) -> void:
	var popup := shop.open_apricorn_crafter(shop.player)
	_assert_ok(is_instance_valid(popup), "BogstiltApricornWorkshop: Artisan Kurtis opens ApricornCraftShopPopup")
	shop.close_active_modal()


func _walk_test_hall_of_epochs() -> void:
	print("-- Walk-Testing Hall of Epochs (Kindle Museum side wing) --")
	var ok_m := await ZoneManager.transition_to_zone({
		"scene_path": "res://scenes/pois/KindleMuseum.tscn",
		"spawn_id": "FromHallOfEpochs",
	})
	_assert_ok(ok_m, "Hall of Epochs: Loaded KindleMuseum.tscn")
	var museum := get_tree().current_scene as KindleMuseum
	_assert_ok(museum != null, "Hall of Epochs: KindleMuseum root active")

	var t_before := ZoneManager.transition_count
	museum.enter_hall_of_epochs_wing()
	var wait_frames := 0
	while (ZoneManager.is_transitioning or ZoneManager.transition_count == t_before) and wait_frames < 180:
		await get_tree().process_frame
		wait_frames += 1

	var hall := get_tree().current_scene as HallOfEpochsInterior
	_assert_ok(hall != null and hall.plaque_nodes.size() == 10 and is_instance_valid(hall.grand_pedestal), "Hall of Epochs: Entered side wing with 10 Trophy Plaques + Grand Accord Pedestal")
	if hall != null:
		hall.inspect_trophy_plaque("zapmolcuno")
		_assert_ok(is_instance_valid(hall._active_modal), "Hall of Epochs: Trophy plaque opens TrophyPlaqueModal")
		hall.close_active_modal()
		hall.inspect_grand_accord_pedestal(hall.player)
		hall.close_dialogue()
		var exit_p := hall.find_child("ExitPortal", true, false) as ZoneTransitionPortal
		var e_before := ZoneManager.transition_count
		exit_p.interact(hall.player)
		wait_frames = 0
		while (ZoneManager.is_transitioning or ZoneManager.transition_count == e_before) and wait_frames < 180:
			await get_tree().process_frame
			wait_frames += 1
		_assert_ok(get_tree().current_scene != null and get_tree().current_scene.scene_file_path == "res://scenes/pois/KindleMuseum.tscn", "Hall of Epochs: Exited cleanly back to KindleMuseum.tscn")
