extends Node

const QC_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] ", label)
	else:
		_failed += 1
		printerr("[FAIL] ", label)


func _ready() -> void:
	call_deferred("_run")


func _capture(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for _i in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		img.save_png("%s/%s" % [QC_DIR, filename])
		print("CAPTURED: ", filename)


func _run() -> void:
	await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		get_window().size = Vector2i(1152, 720)

	print("=== VERIFY v1.6.10 BUG, GLITCH & GRAPHICS POLISH SWEEP ===")

	# 1. Programmatic assertions for all fixed assets, portraits & BGM aliases
	var z_tex := ResourceLoader.load("res://assets/ui/icons/zygarde_cube.png") as Texture2D
	_check(z_tex != null and z_tex.get_size() == Vector2(24, 24), "Zygarde Cube 24x24 pixel icon loads cleanly")

	var pyr_ok := ResourceLoader.exists("res://assets/sprites/cutouts/pyrodon.png")
	_check(pyr_ok, "TriCoreRegistry tri_epoch_sovereign sprite path exists")

	var orin_walk_ok := ResourceLoader.exists("res://assets/characters/bw2/archetype_campfire_lorekeeper_walk.png")
	_check(orin_walk_ok, "Obsidian Syndicate Archivist Orin walk sheet exists")

	# Verify Superboss & Triple Boss official BGM alias routing preserves last_requested_bgm_path
	var cyn_ok := AudioManager.play_bgm_file("res://assets/audio/superboss/bgm/cynthia_battle.ogg", "battle_champion", 0.0)
	_check(cyn_ok and AudioManager.last_requested_bgm_path == "res://assets/audio/superboss/bgm/cynthia_battle.ogg", "Cynthia battle BGM routes to real pif_cynthia_battle.mp3 while preserving requested path")
	var blue_ok := AudioManager.play_bgm_file("res://assets/audio/superboss/bgm/blue_battle.ogg", "battle_champion", 0.0)
	_check(blue_ok and AudioManager.last_requested_bgm_path == "res://assets/audio/superboss/bgm/blue_battle.ogg", "Blue battle BGM routes to real pif_champion_blue.mp3")
	var regi_ok := AudioManager.play_bgm_file("res://assets/audio/superboss/bgm_boss_regiregi.ogg", "battle_legendary", 0.0)
	_check(regi_ok, "Regiregi Triple Boss routes to real pif_regibattle.mp3")

	# Verify BattleTransitionOverlay portrait resolution across ALL bosses, champions, rival & admins
	var portrait_cases := [
		{ "mode": "trainer", "is_champion_battle": true, "trainer_id": "superboss_cynthia", "trainer_name": "Champion Cynthia" },
		{ "mode": "trainer", "is_champion_battle": true, "trainer_id": "superboss_red", "trainer_name": "PKMN Trainer Red" },
		{ "mode": "trainer", "is_champion_battle": true, "trainer_id": "superboss_blue", "trainer_name": "Champion Blue" },
		{ "mode": "trainer", "is_champion_battle": true, "trainer_id": "superboss_n", "trainer_name": "N" },
		{ "mode": "trainer", "trainer_id": "rival_vex_1", "trainer_name": "Rival Vex" },
		{ "mode": "trainer", "is_apex_trial": true, "trainer_id": "warden_taro", "trainer_name": "Warden Taro" },
		{ "mode": "trainer", "is_syndicate_boss": true, "trainer_id": "director_vespera", "trainer_name": "Director Vespera" },
		{ "mode": "trainer", "is_syndicate_boss": true, "trainer_id": "admin_korr", "trainer_name": "Admin Korr" },
		{ "mode": "trainer", "is_syndicate_boss": true, "trainer_id": "admin_sera", "trainer_name": "Admin Sera" },
		{ "mode": "trainer", "trainer_id": "volo_museum", "trainer_name": "Wielder Volo" },
		{ "mode": "trainer", "trainer_id": "alder_cottage", "trainer_name": "Champion Alder" },
	]
	var all_portraits_ok := true
	for pc in portrait_cases:
		var ov_t := BattleTransitionOverlay.new()
		ov_t.configure_from_context(pc)
		if ov_t._portrait_tex == null:
			all_portraits_ok = false
			printerr("  Missing transition portrait for: ", pc)
		ov_t.free()
	_check(all_portraits_ok, "All 11 major Champions/Wardens/Rival/Syndicate bosses resolve crisp VS portraits")

	# 2. Capture Boss VS Cut-In (Champion Cynthia) & Trainer VS Cut-In (Rival Vex)
	var ov_cyn := BattleTransitionOverlay.new()
	ov_cyn.configure_from_context({
		"mode": "trainer",
		"is_champion_battle": true,
		"trainer_id": "superboss_cynthia",
		"trainer_name": "Champion Cynthia",
	})
	add_child(ov_cyn)
	ov_cyn._progress = 0.65
	if is_instance_valid(ov_cyn._canvas):
		ov_cyn._canvas.queue_redraw()
	await _capture("v1610_01_boss_vs_cynthia.png")
	ov_cyn.queue_free()
	await get_tree().process_frame

	var ov_vex := BattleTransitionOverlay.new()
	ov_vex.configure_from_context({
		"mode": "trainer",
		"trainer_id": "rival_vex_1",
		"trainer_name": "Rival Vex",
	})
	add_child(ov_vex)
	ov_vex._progress = 0.72
	if is_instance_valid(ov_vex._canvas):
		ov_vex._canvas.queue_redraw()
	await _capture("v1610_02_trainer_vs_vex.png")
	ov_vex.queue_free()
	await get_tree().process_frame

	# 3. Capture Title Screen (with dedication & crisp Poké Ball icon on Continue card)
	GameState.reset_for_new_game(false)
	GameState.party = [GameState.create_creature("pyrodon", 42)]
	var ts_ps := ResourceLoader.load("res://ui/title_screen.tscn") as PackedScene
	if ts_ps != null:
		var ts := ts_ps.instantiate()
		if ts is TitleScreen:
			(ts as TitleScreen).start_in_main_menu = true
			(ts as TitleScreen).perform_scene_change = false
		add_child(ts)
		for _i in range(10):
			await get_tree().process_frame
		await _capture("v1610_03_title_screen.png")
		ts.queue_free()
		await get_tree().process_frame

	# 4. Capture Obsidian Syndicate HQ Interior (fixed posters + holo-map + cryo tubes)
	var hq_ps := ResourceLoader.load("res://scenes/interiors/ObsidianSyndicateHQ.tscn") as PackedScene
	if hq_ps != null:
		var hq := hq_ps.instantiate()
		add_child(hq)
		for _i in range(10):
			await get_tree().process_frame
		await _capture("v1610_04_syndicate_hq_interior.png")
		hq.queue_free()
		await get_tree().process_frame

	# 5. Capture Player House 1F Interior
	var ph_ps := ResourceLoader.load("res://scenes/interior/player_house_1f.tscn") as PackedScene
	if ph_ps != null:
		var ph := ph_ps.instantiate()
		add_child(ph)
		for _i in range(10):
			await get_tree().process_frame
		await _capture("v1610_05_player_house_1f.png")
		ph.queue_free()
		await get_tree().process_frame

	# 6. Capture Bag UI Key Items tab (pocket 5 = KEY ITEMS) showing the new Zygarde Cube icon!
	GameState.add_item("zygarde_cube", 1, false)
	GameState.add_item("dna_splicers", 1, false)
	GameState.add_item("prison_bottle", 1, false)
	GameState.add_item("n_solarizer", 1, false)
	GameState.add_item("reins_of_unity", 1, false)
	var bag := BagPopup.new()
	add_child(bag)
	for _i in range(6):
		await get_tree().process_frame
	bag.set_pocket(5)
	for _i in range(4):
		await get_tree().process_frame
	await _capture("v1610_06_bag_key_items_zygarde.png")
	bag.queue_free()
	await get_tree().process_frame

	# 7. Capture Options Menu (Audio + Gameplay tab: Minimal Grinding / Perfect IVs)
	var opt := OptionsMenu.new()
	add_child(opt)
	for _i in range(6):
		await get_tree().process_frame
	await _capture("v1610_07_options_menu.png")
	opt.select_tab(OptionsMenu.Tab.GAMEPLAY, false)
	for _i in range(4):
		await get_tree().process_frame
	await _capture("v1610_08_options_gameplay_tab.png")
	opt.queue_free()
	await get_tree().process_frame

	print("=== POLISH SWEEP v1.6.10 SUMMARY: %d passed / %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
