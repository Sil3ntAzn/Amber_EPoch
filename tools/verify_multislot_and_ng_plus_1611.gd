extends Node

## Live GPU Verification & Visual Capture Suite for v1.6.11:
##   1. Multiple Independent Save Slots (4 Slots: user://save_slot_0..3.json)
##   2. Pokémon Infinite Fusion-Style New Game+ (Lv.5 Base-Stage Carry-Over, Shinies & Fusions Preserved, Scaled Challenge)
##   3. In-Game Pause Menu Save/Load Modal & Return to Title Screen Confirmation
##
## Safely backs up and restores any existing user://save_slot_0..3.json + active_save_slot.txt!

const OUT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc/"

var _passes: int = 0
var _fails: Array[String] = []
var _backup_files: Dictionary = {}


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg)
	else:
		var full := msg + ((" :: " + detail) if not detail.is_empty() else "")
		_fails.append(full)
		push_error("  [FAIL] " + full)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _save_vp(filename: String) -> void:
	await _wait_frames(3)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + filename)
		print("  [CAP] ", OUT_DIR + filename, " (", img.get_width(), "x", img.get_height(), ")")


func _count_stylebox_flats(root: Node) -> int:
	if root == null:
		return 0
	var count := 0
	if root is Control:
		var c := root as Control
		for k in ["panel", "normal", "hover", "focus", "pressed", "disabled"]:
			if c.has_theme_stylebox_override(k):
				var sb := c.get_theme_stylebox(k)
				if sb is StyleBoxFlat:
					count += 1
	for ch in root.get_children():
		count += _count_stylebox_flats(ch)
	return count


func _backup_user_saves() -> void:
	_backup_files.clear()
	var paths: Array[String] = [GameState.ACTIVE_SAVE_SLOT_PATH, GameState.LEGACY_SAVE_PATH]
	for i in range(GameState.SAVE_SLOT_COUNT):
		var sp := GameState.get_save_slot_path(i)
		paths.append(sp)
		paths.append(GameState.get_backup_save_path(sp))
		paths.append(sp + ".bak")
	paths.append(GameState.AUTOSAVE_PATH)
	paths.append(GameState.get_backup_save_path(GameState.AUTOSAVE_PATH))
	for p in paths:
		if FileAccess.file_exists(p):
			_backup_files[p] = FileAccess.get_file_as_string(p)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _restore_user_saves() -> void:
	GameState.delete_autosave()
	for i in range(GameState.SAVE_SLOT_COUNT):
		GameState.delete_save_slot(i)
	if FileAccess.file_exists(GameState.ACTIVE_SAVE_SLOT_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.ACTIVE_SAVE_SLOT_PATH))
	for p_k in _backup_files.keys():
		var f := FileAccess.open(str(p_k), FileAccess.WRITE)
		if f != null:
			f.store_string(str(_backup_files[p_k]))
			f.close()


func _make_key(kc: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = true
	ev.echo = false
	return ev


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_backup_user_saves()
	print("=== v1.6.11 MULTI-SLOT SAVES, INFINITE FUSION NG+ & PAUSE LOAD/TITLE VERIFICATION ===")
	await _wait_frames(2)

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	_check(errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(rep.get("checks_run", 0)), str(errs))

	# 2. Seed Slot 1 (Champion-cleared Post-Game Save) & Slot 2 (Mid-Game Save)
	_seed_slot_1_champion_save()
	_seed_slot_2_midgame_save()
	GameState.set_active_save_slot(0, true)
	if EpochMedalManager != null:
		EpochMedalManager.dismiss_active_toast()
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()

	var previews := GameState.get_all_save_slot_previews()
	_check(previews.size() == 4, "4 independent save slot previews returned")
	_check(bool(previews[0].get("exists", false)) and bool(previews[0].get("ng_plus_eligible", false)),
		"Slot 1 exists & is NG+ eligible (Champion cleared)")
	_check(bool(previews[1].get("exists", false)) and not bool(previews[1].get("ng_plus_eligible", false)),
		"Slot 2 exists (mid-game Kai) & is NOT NG+ eligible yet")
	_check((not bool(previews[2].get("exists", false))) and (not bool(previews[3].get("exists", false))),
		"Slots 3 and 4 start empty")

	# 3. TitleScreen Multi-Slot UI + Slot Switching + SaveSlotsModal + NG+ Wizard
	var title_ps := ResourceLoader.load("res://ui/title_screen.tscn") as PackedScene
	var ts := title_ps.instantiate() as TitleScreen
	ts.perform_scene_change = false
	ts.allow_process_quit = false
	ts.start_in_main_menu = true
	add_child(ts)
	await get_tree().create_timer(0.35, true).timeout
	await _wait_frames(5)

	var title_flats := _count_stylebox_flats(ts.title_ui)
	_check(title_flats == 0, "TitleScreen Multi-Slot Main Menu uses ZERO StyleBoxFlat boxes", "flats=%d" % title_flats)
	var slot_strip := ts._continue_card.find_child("SaveSlotStripRow", true, false)
	var ng_btn := ts._continue_card.find_child("TitleNewGamePlusBtn", true, false)
	var loc_s1 := ts._continue_card.find_child("SaveLocationLabel", true, false) as Label
	_check(slot_strip != null and ng_btn != null, "TitleScreen renders 4-Slot Tab Strip & ★ NG+ button")
	_check(loc_s1 != null and loc_s1.text.contains("APEX"), "TitleScreen Slot 1 card shows Champion location", loc_s1.text if loc_s1 != null else "null")
	await _save_vp("v1611_01_title_multislot.png")

	# Press [D] to switch to Slot 2 (Kai @ Fernhollow)
	ts._unhandled_input(_make_key(KEY_D))
	await _wait_frames(4)
	var loc_s2 := ts._continue_card.find_child("SaveLocationLabel", true, false) as Label
	var name_s2 := ts._continue_card.find_child("TrainerNameLabel", true, false) as Label
	_check(name_s2 != null and name_s2.text.contains("KAI") and loc_s2 != null and loc_s2.text.contains("FERNHOLLOW"),
		"Pressing [D] switches TitleScreen live to Slot 2 (KAI @ FERNHOLLOW)",
		"%s / %s" % [name_s2.text if name_s2 != null else "null", loc_s2.text if loc_s2 != null else "null"])

	# Press [D] again to switch to Empty Slot 3
	ts._unhandled_input(_make_key(KEY_D))
	await _wait_frames(4)
	var emp_body := ts._continue_card.find_child("EmptySlotCardBody", true, false)
	_check(emp_body != null and ts._continue_btn.disabled and ts._continue_card.visible,
		"Pressing [D] onto Empty Slot 3 keeps card open with Empty Slot New Game / NG+ actions & disables CONTINUE")

	# Switch back to Slot 1 & open SaveSlotsModal("title_manage") via [F]
	ts.select_save_slot(0)
	await _wait_frames(3)
	var modal := ts.open_save_slots_modal("title_manage")
	await _wait_frames(5)
	_check(is_instance_valid(modal), "SaveSlotsModal opens cleanly from TitleScreen")
	var modal_flats := _count_stylebox_flats(modal)
	_check(modal_flats == 0, "SaveSlotsModal uses ZERO StyleBoxFlat boxes (100% Carved-Bronze 9-slice)", "flats=%d" % modal_flats)
	await _save_vp("v1611_02_save_slots_modal.png")

	# Switch SaveSlotsModal into Infinite Fusion NG+ Setup Wizard & capture!
	modal._show_ng_wizard()
	await _wait_frames(5)
	_check(modal._ng_view.visible, "Infinite Fusion New Game+ Wizard view opens cleanly")
	await _save_vp("v1611_03_ng_plus_wizard.png")
	modal.close_modal()
	await _wait_frames(4)

	# 4. Execute Infinite Fusion New Game+ (Slot 1 -> Slot 3, with Scaled Challenge ON!)
	var ng_res := GameState.start_new_game_plus(0, 2, {
		"carry_pokemon": true,
		"carry_dex": true,
		"carry_unlocks": true,
		"scaled_challenge": true,
	}, {})
	_check(bool(ng_res.get("ok", false)), "GameState.start_new_game_plus(Slot 1 -> Slot 3) succeeded", str(ng_res))
	_check(GameState.active_save_slot == 2 and GameState.ng_plus_cycle == 1 and GameState.ng_plus_scaled_challenge,
		"NG+ activated Slot 3, incremented ng_plus_cycle=1 & enabled Scaled Challenge")
	_check(GameState.has_save_file(GameState.get_save_slot_path(0)),
		"Original Slot 1 post-game save preserved untouched!")
	_check(GameState.cleared_apex_trials.is_empty() and not GameState.get_flag("champion_defeated", false),
		"Story progress, Warden Trials & Champion flags reset cleanly for fresh playthrough")
	_check(GameState.wallet == 48500 and GameState.has_shiny_charm() and GameState.paleodex.size() >= 4,
		"Wallet (₽48,500), Shiny Charm & Paleodex carried over cleanly",
		"wallet=%d charm=%s dex=%d" % [GameState.wallet, str(GameState.has_shiny_charm()), GameState.paleodex.size()])
	_check(GameState.get_ng_plus_scaled_level(10) == 12,
		"NG+ Scaled Challenge boosts enemy levels +20% per cycle (Lv.10 -> Lv.12)",
		"got=%d" % GameState.get_ng_plus_scaled_level(10))
	var fresh_shiny_leg := GameState.get_destined_shiny_legendary()
	_check(not fresh_shiny_leg.is_empty(),
		"Fresh random guaranteed Shiny Legendary rolled for NG+ run: %s" % fresh_shiny_leg)

	# Inspect devolved Lv.5 Base-Stage Pokémon inside AmberBox!
	var found_shiny_kindlony := false
	var found_shiny_fused_base := false
	var found_lv5_giratina := false
	var found_lv5_gible := false
	for bm in GameState.storage_box:
		if not (bm is Dictionary):
			continue
		var d := bm as Dictionary
		var sp := str(d.get("species_id", ""))
		var lv := int(d.get("level", 0))
		var sh := bool(d.get("is_shiny", false))
		var fused := bool(d.get("is_fused", false))
		if sp == "kindlony" and lv == 5 and sh and not fused:
			found_shiny_kindlony = true
		if fused and str(d.get("head_species_id", "")) == "finnyx" and str(d.get("body_species_id", "")) == "cycylo" and lv == 5 and sh:
			found_shiny_fused_base = true
		if sp == "giratina" and lv == 5:
			found_lv5_giratina = true
		if sp == "gible" and lv == 5:
			found_lv5_gible = true
	_check(found_shiny_kindlony, "Pyrodon Lv.82 ★ devolved cleanly -> Kindlony Lv.5 ★ in AmberBox")
	_check(found_shiny_fused_base, "Fused Mosurge+Frillfern Lv.78 ★ devolved cleanly -> Fused Finnyx+Cycylo Lv.5 ★ in AmberBox")
	_check(found_lv5_giratina, "Legendary Giratina Lv.75 carried over at Lv.5 in AmberBox")
	_check(found_lv5_gible, "Pseudo-Legendary Garchomp Lv.80 devolved cleanly -> Gible Lv.5 in AmberBox")

	ts.queue_free()
	await _wait_frames(3)

	# 5. Live Overworld Pause Menu: SAVE / LOAD + TITLE MENU Return Verification!
	# Put a starter into party on our NG+ Slot 3 file and save so Pause Menu shows live NG+ Slot 3 party
	GameState.party.append(GameState.create_creature("kindlony", 5))
	GameState.party[0]["is_shiny"] = true
	GameState.last_saved_scene_path = "res://scenes/overworld/basalt_haven.tscn"
	GameState.save_game(GameState.get_save_slot_path(2))

	var zone_ps := ResourceLoader.load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var zone := zone_ps.instantiate() as OverworldZone2D
	add_child(zone)
	await _wait_frames(8)

	var pm := zone.find_child("OverworldPauseMenu", true, false) as OverworldPauseMenu
	if pm == null:
		pm = OverworldPauseMenu.new()
		zone.add_child(pm)
		await _wait_frames(3)
	pm.perform_scene_transitions = false
	pm.open_menu(false)
	await _wait_frames(5)

	var save_load_btn := pm.find_child("DrawerBtn_save_game", true, false) as Button
	var title_menu_btn := pm.find_child("DrawerBtn_title_menu", true, false) as Button
	var return_btn := pm.find_child("DrawerBtn_return", true, false) as Button
	_check(save_load_btn != null and title_menu_btn != null and return_btn != null,
		"Pause Menu mounts SAVE / LOAD, TITLE MENU & BACK [ESC] buttons")
	_check(pm._trainer_name_lbl.text.contains("S3★"),
		"Pause Menu header shows active slot & NG+ star badge (%s)" % pm._trainer_name_lbl.text)
	await _save_vp("v1611_04_pause_menu_save_load_title.png")

	# Open SAVE / LOAD Modal from Pause Menu, save to Slot 4, capture, then Load Slot 2 live!
	var pause_modal := pm.open_save_slots_modal()
	await _wait_frames(5)
	pause_modal.select_slot(3)
	pause_modal._commit_save_to_slot(3)
	await _wait_frames(4)
	_check(GameState.has_save_file(GameState.get_save_slot_path(3)),
		"Pause Menu SAVE / LOAD saved current adventure into empty Slot 4")
	await _save_vp("v1611_05_pause_save_load_modal.png")

	var loaded_slot_ref := [-1, ""]
	pm.save_slot_loaded.connect(func(si: int, sc: String) -> void:
		loaded_slot_ref[0] = si
		loaded_slot_ref[1] = sc
	)
	pause_modal.select_slot(1)
	pause_modal._on_load_selected_pressed()
	await _wait_frames(5)
	_check(loaded_slot_ref[0] == 1 and GameState.active_save_slot == 1 and GameState.trainer_name == "Kai",
		"Pause Menu SAVE / LOAD loaded Slot 2 (Kai) live in-game & closed pause menu cleanly!",
		"slot=%d active=%d trainer=%s" % [loaded_slot_ref[0], GameState.active_save_slot, GameState.trainer_name])
	_check(not pm.is_menu_open() and not get_tree().paused,
		"Tree cleanly unpaused after loading a save slot from Pause Menu")

	# Re-open Pause Menu & test TITLE MENU Confirmation Dialog!
	pm.open_menu(false)
	await _wait_frames(4)
	var confirm_cl := pm.open_return_to_title_confirm()
	await _wait_frames(5)
	_check(is_instance_valid(confirm_cl), "Return to Title Screen confirmation dialog opens cleanly")
	await _save_vp("v1611_06_pause_title_confirm.png")

	var title_req := [false, false]
	pm.title_menu_requested.connect(func(saved: bool) -> void:
		title_req[0] = true
		title_req[1] = saved
	)
	pm._execute_return_to_title(true)
	await _wait_frames(4)
	_check(title_req[0] and title_req[1] and (not pm.is_menu_open()) and (not get_tree().paused),
		"SAVE & TITLE saves active slot, unpauses cleanly, and emits return-to-title transition")

	zone.queue_free()
	await _wait_frames(3)
	_check_slot_isolation()
	_restore_user_saves()

	print("===================================================================")
	print("v1.6.11 VERIFY SUMMARY: PASS=%d  FAIL=%d" % [_passes, _fails.size()])
	if not _fails.is_empty():
		for f in _fails:
			print("  FAILED: ", f)
	print("===================================================================")
	get_tree().quit(0 if _fails.is_empty() else 1)


func _seed_slot_1_champion_save() -> void:
	GameState.reset_for_new_game(false, GameState.get_save_slot_path(0))
	GameState.trainer_name = "Aurora"
	GameState.trainer_gender = "female"
	GameState.trainer_style = "scout_b"
	GameState.wallet = 48500
	GameState.battle_points = 145
	GameState.playtime_seconds = 9540.0
	GameState.last_saved_scene_path = "res://scenes/overworld/apex_summit_plateau.tscn"
	GameState.current_zone_id = "apex_summit_plateau"
	GameState.cleared_apex_trials = ["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8"]
	GameState.set_flag("champion_defeated", true, false)
	GameState.is_prime_sovereign = true
	GameState.shiny_charm_awarded = true
	GameState.bag["shiny_charm"] = 1
	GameState.party.clear()
	var m1 := GameState.create_creature("pyrodon", 82)
	m1["is_shiny"] = true
	GameState.party.append(m1)
	var fused := PostgameEncounterManager.create_fused_creature("tidalyx", "verdalo", 78, true, false)
	fused["is_shiny"] = true
	GameState.party.append(fused)
	GameState.party.append(GameState.create_creature("giratina", 75))
	GameState.party.append(GameState.create_creature("garchomp", 80))
	GameState.storage_box.clear()
	GameState.storage_box.append(GameState.create_creature("volcarona", 70))
	for sp in ["kindlony", "pyrodon", "finnyx", "tidalyx", "cycylo", "verdalo", "giratina", "garchomp"]:
		GameState.mark_species_caught(sp, false)
	GameState.save_game(GameState.get_save_slot_path(0))


func _seed_slot_2_midgame_save() -> void:
	GameState.reset_for_new_game(false, GameState.get_save_slot_path(1))
	GameState.trainer_name = "Kai"
	GameState.trainer_gender = "male"
	GameState.trainer_style = "scout_a"
	GameState.wallet = 6200
	GameState.playtime_seconds = 1920.0
	GameState.last_saved_scene_path = "res://scenes/overworld/fernhollow_town.tscn"
	GameState.current_zone_id = "fernhollow_town"
	GameState.cleared_apex_trials = ["t1", "t2"]
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("cycylo", 24))
	GameState.party.append(GameState.create_creature("finnyx", 22))
	GameState.party.append(GameState.create_creature("trilobug", 20))
	for sp in ["kindlony", "cycylo", "finnyx", "trilobug"]:
		GameState.mark_species_caught(sp, false)
	GameState.save_game(GameState.get_save_slot_path(1))


func _check_slot_isolation() -> void:
	var original := FileAccess.get_sha256(GameState.get_save_slot_path(0))
	var second := GameState.get_save_slot_path(1)
	var third := GameState.get_save_slot_path(2)
	var fourth := GameState.get_save_slot_path(3)
	_check(GameState.load_game(third) and GameState.ng_plus_cycle == 1 and GameState.storage_box.size() == 5,
		"Reload keeps the inherited party and original box in NG+ storage")
	_check(not GameState.is_save_slot_ng_plus_eligible(2), "A new cycle requires its own clear")
	GameState.cleared_apex_trials.assign(["t1", "t2", "t3", "t4", "t5", "t6", "t7", "t8"])
	GameState.ng_plus_cycle = 0
	GameState.last_saved_scene_path = "res://overworld/epoch_citadel_hub.tscn"
	GameState.hall_of_epochs_records.clear()
	for cid in GameState.CITADEL_COUNCILOR_IDS:
		GameState.mark_councilor_cleared(cid)
	_check(GameState.save_game(fourth) and not GameState.is_save_slot_ng_plus_eligible(3), "Four Council wins do not beat the Champion")
	var other := FileAccess.get_sha256(second)
	_check(not GameState.start_new_game_plus(3, 1).ok and not GameState.start_new_game_plus(0, -1).ok and FileAccess.get_sha256(second) == other,
		"Reject locked sources and invalid save slots without overwriting")
	GameState.reset_citadel_run()
	_check(GameState.load_game(fourth) and GameState.all_councilors_cleared(), "Resuming inside the Citadel restores progress")
	GameState.reset_citadel_run()
	GameState.save_game(fourth)
	_check(GameState.load_game(fourth) and not GameState.citadel_run_active, "Withdrawal remains final on reload")
	GameState.save_game(GameState.AUTOSAVE_PATH)
	var auto := GameState.to_save_dict()
	auto["autosave_source_slot"] = 3
	GameState._atomic_write_text(GameState.AUTOSAVE_PATH, JSON.stringify(auto))
	GameState.load_game(second)
	_check(GameState.load_autosave() and GameState.active_save_slot == 3, "Recover to the correct manual slot")
	var skip := GameState.start_new_game_plus(0, 3, {"carry_dex": false, "carry_unlocks": false, "carry_pokemon": false})
	_check(skip.ok and GameState.storage_box.is_empty() and GameState.wallet != 48500 and not GameState.has_shiny_charm() and GameState.get_ng_plus_scaled_level(10) == 10, "Disabled transfers and optional normal difficulty")
	_check(FileAccess.get_sha256(GameState.get_save_slot_path(0)) == original, "The original Champion slot is unchanged")
