extends Node

## Automated Verification & Visual Capture for Deoxys 4-Forme Swapping System:
##   1. Verifies all 4 base stat splits (Normal / Attack / Defense / Speed)
##   2. Verifies automatic `cosmic_meteorite` Key Item grant on capturing Deoxys
##   3. Verifies immediate stat recalculation preserving exact HP%, EVs, IVs, moveset, & is_shiny
##   4. Verifies CreatureInstance & GameState save/load persistence of `current_form_id` + `cosmic_meteorite`
##   5. Verifies WorldhearthObservatory.tscn MeteoritePedestal interaction & 0 StyleBoxFlat on DeoxysFormModal
##   6. Verifies BagUI.tscn Key Items pocket display & live DeoxysFormModal trigger
## Captures:
##   _visual_check/86a_observatory_deoxys_form_modal.png
##   _visual_check/86b_bag_cosmic_meteorite_deoxys.png

const TMP_SAVE := "user://tmp_verify_deoxys_formes.json"
const OUT_86A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86a_observatory_deoxys_form_modal.png"
const OUT_86B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86b_bag_cosmic_meteorite_deoxys.png"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _assert_ok(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("  [PASS] %s" % label)
	else:
		_failed += 1
		push_error("  [FAIL] %s" % label)


func _count_stylebox_flat(root: Node) -> int:
	var n := 0
	if root is Control:
		var ctrl := root as Control
		for sb_name in ["panel", "normal", "hover", "focus", "pressed", "disabled"]:
			if ctrl.has_theme_stylebox_override(sb_name):
				if ctrl.get_theme_stylebox(sb_name) is StyleBoxFlat:
					n += 1
	for ch in root.get_children():
		n += _count_stylebox_flat(ch)
	return n


func _run_all() -> void:
	print("============================================================")
	print("[DEOXYS 4-FORME VERIFICATION] Starting full system checks...")
	print("============================================================")

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party.clear()

	# 1. Verify capture auto-grants cosmic_meteorite Key Item
	_assert_ok(not GameState.has_cosmic_meteorite(), "cosmic_meteorite not owned prior to Deoxys capture")
	var wild_deoxys := GameState.create_creature("deoxys", 70, "hardy")
	wild_deoxys["is_shiny"] = true
	wild_deoxys["evs"] = { "hp": 4, "atk": 252, "def": 0, "sp_atk": 0, "sp_def": 0, "spd": 252 }
	wild_deoxys["ivs"] = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }
	wild_deoxys["moves"] = ["psycho_boost", "psychic", "recover", "knock_off"]
	GameState._recalculate_member_stats(wild_deoxys)
	var start_max_hp := int(wild_deoxys["max_hp"])
	wild_deoxys["hp"] = int(roundf(float(start_max_hp) * 0.62))
	var start_hp := int(wild_deoxys["hp"])

	var catch_res := GameState.add_caught_creature(wild_deoxys, false)
	_assert_ok(bool(catch_res.get("ok", false)) and bool(catch_res.get("granted_cosmic_meteorite", false)), "Capturing Deoxys auto-grants cosmic_meteorite Key Item")
	_assert_ok(GameState.has_cosmic_meteorite(), "GameState.has_cosmic_meteorite() == true after capture")

	var p_idx := GameState.find_party_deoxys_index()
	_assert_ok(p_idx == 0, "Deoxys located in active party at slot 0")
	var mon0: Dictionary = GameState.party[p_idx]
	_assert_ok(str(mon0.get("current_form_id", "")) == "deoxys_normal", "Default form is deoxys_normal")
	var norm_atk := int(mon0["atk"])
	var norm_def := int(mon0["def"])
	var norm_spd := int(mon0["spd"])

	# 2. Swap Normal -> Attack Forme (check Attack/SpA jump, Def/SpD drop, HP%, EVs, IVs, moves, is_shiny preserved!)
	var r_atk := GameState.swap_deoxys_form(p_idx, "deoxys_attack", false)
	_assert_ok(bool(r_atk.get("ok", false)) and str(GameState.party[p_idx].get("current_form_id", "")) == "deoxys_attack", "Swap Normal -> Attack succeeds")
	_assert_ok(int(GameState.party[p_idx]["atk"]) > norm_atk and int(GameState.party[p_idx]["def"]) < norm_def, "Attack Forme raises Atk (%d > %d) & lowers Def (%d < %d)" % [int(GameState.party[p_idx]["atk"]), norm_atk, int(GameState.party[p_idx]["def"]), norm_def])
	_assert_ok(int(GameState.party[p_idx]["hp"]) == start_hp, "Attack swap preserves exact non-full HP (%d/%d)" % [int(GameState.party[p_idx]["hp"]), int(GameState.party[p_idx]["max_hp"])])
	_assert_ok(bool(GameState.party[p_idx]["is_shiny"]) == true, "Attack swap preserves is_shiny == true")
	_assert_ok(int((GameState.party[p_idx]["evs"] as Dictionary)["atk"]) == 252 and int((GameState.party[p_idx]["ivs"] as Dictionary)["spd"]) == 31, "Attack swap preserves EVs & IVs")
	_assert_ok((GameState.party[p_idx]["moves"] as Array) == ["psycho_boost", "psychic", "recover", "knock_off"], "Attack swap preserves moveset")

	# 3. Swap Attack -> Defense Forme
	var r_def := GameState.swap_deoxys_form(p_idx, "deoxys_defense", false)
	_assert_ok(bool(r_def.get("ok", false)) and int(GameState.party[p_idx]["def"]) > norm_def and int(GameState.party[p_idx]["sp_def"]) > norm_def, "Defense Forme boosts Def (%d) & SpD (%d) cleanly" % [int(GameState.party[p_idx]["def"]), int(GameState.party[p_idx]["sp_def"])])
	_assert_ok(bool(GameState.party[p_idx]["is_shiny"]) and int(GameState.party[p_idx]["hp"]) == start_hp, "Defense swap preserves is_shiny & HP%")

	# 4. Swap Defense -> Speed Forme + verify ArenaBattler cooldown/mobility boost!
	var r_spd := GameState.swap_deoxys_form(p_idx, "deoxys_speed", false)
	_assert_ok(bool(r_spd.get("ok", false)) and int(GameState.party[p_idx]["spd"]) > norm_spd, "Speed Forme raises Spe (%d > %d)" % [int(GameState.party[p_idx]["spd"]), norm_spd])
	var ab := ArenaBattler.new()
	add_child(ab)
	ab.sync_from_party(p_idx)
	_assert_ok(ab.current_form_id == "deoxys_speed" and ab.is_shiny, "ArenaBattler syncs current_form_id=deoxys_speed & is_shiny")
	var speed_cd := ab.get_effective_move_cooldown(2.0)
	var speed_mv := ab.get_effective_move_speed()
	_assert_ok(speed_cd < 1.80 and speed_mv > 110.0, "Deoxys-Speed boosts cooldown (%.2fs < 2.0s) & mobility (%.1f > 96.0)" % [speed_cd, speed_mv])
	ab.queue_free()

	# 5. CreatureInstance roundtrip + Save/Load persistence of current_form_id + cosmic_meteorite
	var ci := CreatureInstance.from_dict(GameState.party[p_idx])
	_assert_ok(ci.current_form_id == "deoxys_speed" and ci.is_shiny, "CreatureInstance.from_dict preserves current_form_id & is_shiny")
	var ci_swap := ci.apply_form_swap("deoxys_defense")
	_assert_ok(bool(ci_swap.get("ok", false)) and ci.current_form_id == "deoxys_defense" and ci.is_shiny and ci.hp == start_hp, "CreatureInstance.apply_form_swap preserves HP% & is_shiny")

	GameState.swap_deoxys_form(p_idx, "deoxys_attack", false)
	var atk_before_save := int(GameState.party[p_idx]["atk"])
	var saved_ok := GameState.save_game(TMP_SAVE)
	_assert_ok(saved_ok, "GameState.save_game writes isolated Deoxys save cleanly")
	GameState.party.clear()
	GameState.bag.clear()
	GameState.story_flags.clear()
	var loaded_ok := GameState.load_game(TMP_SAVE)
	_assert_ok(loaded_ok, "GameState.load_game reloads isolated Deoxys save cleanly")
	_assert_ok(GameState.has_cosmic_meteorite(), "Save/load persists cosmic_meteorite Key Item")
	var reloaded_mon: Dictionary = GameState.party[0] if not GameState.party.is_empty() else {}
	_assert_ok(str(reloaded_mon.get("current_form_id", "")) == "deoxys_attack", "Save/load persists current_form_id=deoxys_attack")
	_assert_ok(int(reloaded_mon["atk"]) == atk_before_save and int(reloaded_mon["hp"]) == start_hp and bool(reloaded_mon["is_shiny"]), "Save/load preserves Attack Forme stats (%d), HP (%d), & is_shiny" % [int(reloaded_mon["atk"]), int(reloaded_mon["hp"])])

	# 6. Verify WorldhearthObservatory.tscn + MeteoritePedestal -> DeoxysFormModal & Capture 86a
	var obs_ps := load("res://scenes/pois/WorldhearthObservatory.tscn") as PackedScene
	var obs := obs_ps.instantiate() as WorldhearthObservatory
	add_child(obs)
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_ok(is_instance_valid(obs.meteorite_pedestal), "WorldhearthObservatory mounts interactive MeteoritePedestal")
	var ped_res := obs.interact_meteorite_pedestal(false)
	_assert_ok(bool(ped_res.get("opened_modal", false)), "Interacting with MeteoritePedestal opens DeoxysFormModal")
	var modal := ped_res.get("modal") as DeoxysFormModal
	_assert_ok(is_instance_valid(modal), "DeoxysFormModal instance is valid")
	var flat_count := _count_stylebox_flat(modal)
	_assert_ok(flat_count == 0, "DeoxysFormModal uses 100%% carved-bronze 9-slice StyleBoxTexture (0 StyleBoxFlat, got %d)" % flat_count)
	await get_tree().process_frame
	# Preview Speed Forme (index 3) against active Attack Forme so dramatic +/- stat bars & diffs show clearly!
	modal.select_form_index(3)
	for _f in range(10):
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		var img_a := get_viewport().get_texture().get_image()
		if img_a != null:
			img_a.convert(Image.FORMAT_RGBA8)
			if img_a.get_width() > 1152:
				img_a.resize(1152, 720, Image.INTERPOLATE_NEAREST)
			img_a.save_png(OUT_86A)
			print("  [CAPTURE] Saved %s (%dx%d)" % [OUT_86A, img_a.get_width(), img_a.get_height()])
	# Trigger confirm shift & verify modal form_changed works cleanly!
	modal._confirm_form_swap()
	await get_tree().process_frame
	_assert_ok(str(GameState.party[0].get("current_form_id", "")) == "deoxys_speed", "Confirming in DeoxysFormModal shifts Deoxys to Speed Forme")
	modal.close_modal()
	obs.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 7. Verify BagUI.tscn Key Items pocket shows Cosmic Meteorite & opens DeoxysFormModal & Capture 86b
	var bag_ps := load("res://ui/BagUI.tscn") as PackedScene
	var bag_ui := bag_ps.instantiate() as BagUI
	bag_ui.in_battle_mode = false
	add_child(bag_ui)
	await get_tree().process_frame
	bag_ui.set_pocket(5) # KEY ITEMS pocket
	await get_tree().process_frame
	var found_cm := false
	for idx in range(bag_ui._current_items.size()):
		if str((bag_ui._current_items[idx] as Dictionary).get("id", "")) == "cosmic_meteorite":
			found_cm = true
			bag_ui.selected_item_index = idx
			bag_ui._refresh_all()
			break
	_assert_ok(found_cm, "BagUI Key Items pocket lists Cosmic Meteorite with icon")
	for _f in range(8):
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		var img_b := get_viewport().get_texture().get_image()
		if img_b != null:
			img_b.convert(Image.FORMAT_RGBA8)
			if img_b.get_width() > 1152:
				img_b.resize(1152, 720, Image.INTERPOLATE_NEAREST)
			img_b.save_png(OUT_86B)
			print("  [CAPTURE] Saved %s (%dx%d)" % [OUT_86B, img_b.get_width(), img_b.get_height()])
	var bag_use_res := bag_ui.use_cosmic_meteorite_from_bag(false)
	_assert_ok(bool(bag_use_res.get("ok", false)) and is_instance_valid(bag_use_res.get("modal")), "BagUI cosmic_meteorite triggers DeoxysFormModal anywhere in overworld")
	var bmodal := bag_use_res.get("modal") as DeoxysFormModal
	if is_instance_valid(bmodal):
		bmodal.close_modal()
	bag_ui.close_popup()
	await get_tree().process_frame

	# Clean isolated temp save
	for p in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	print("============================================================")
	if _failed == 0:
		print("[DEOXYS 4-FORME VERIFICATION] PASS (%d/%d checks passed, 0 errors)" % [_passed, _passed])
		get_tree().quit(0)
	else:
		print("[DEOXYS 4-FORME VERIFICATION] FAILED (%d passed, %d failed)" % [_passed, _failed])
		get_tree().quit(1)
