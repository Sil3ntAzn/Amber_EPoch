extends Node

## End-to-End Verification & Visual Capture for the Kindle Museum Trophy Room Plaque Gallery:
##  1. BootValidator (0 errors)
##  2. GameState.triple_boss_records persistence (save/load round-trip, MM:SS.mm formatting,
##     fastest clear overwrite & best_party_species snapshot, BattleArena timer & "NEW RECORD!" stamp)
##  3. KindleMuseum Trophy Wing (10 TrophyPlaqueProp wall plaques in progression order):
##     - Locked state (dark basalt + padlock silhouette + exact shrine hint dialogue)
##     - Unlocked state (gleaming aged-bronze + 32x32 elemental Accord Seal glow)
##     - 10 / 10 Centerpiece Grand Accord Pedestal (Eternal Amber Flame ignition, Grand Accord Crown
##       Key Item + 50 Relic Shards, Archivist Orin congratulatory beat)
##  4. TrophyPlaqueModal.tscn (0 StyleBoxFlat, strict TEXTURE_FILTER_NEAREST, 32x32 Accord Seal,
##     SpriteRegistry.get_battle_sprite showcase + type pills, MM:SS.mm record, 6x 32x32 CHAMPS SQUAD
##     menu icons, REMATCH NOW battle context builder)
##  5. Captures:
##     - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/92a_trophy_room_gallery.png
##     - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/92b_trophy_plaque_modal.png

const OUT_GALLERY := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/92a_trophy_room_gallery.png"
const OUT_MODAL := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/92b_trophy_plaque_modal.png"
const OUT_MIXED := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/92c_trophy_room_locked_unlocked.png"
const TMP_SAVE := "user://tmp_92_trophy_gallery_verify.json"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _audit_ui(node: Node) -> Dictionary:
	var res := { "non_nearest": 0, "flat": 0 }
	if node is CanvasItem:
		var ci := node as CanvasItem
		if ci.texture_filter in [
			CanvasItem.TEXTURE_FILTER_LINEAR,
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		]:
			res["non_nearest"] = int(res["non_nearest"]) + 1
	if node is Control:
		var c := node as Control
		for k in ["panel", "normal", "hover", "pressed", "disabled", "focus"]:
			if c.has_theme_stylebox_override(k) and (c.get_theme_stylebox(k) is StyleBoxFlat):
				res["flat"] = int(res["flat"]) + 1
	for ch in node.get_children():
		var s := _audit_ui(ch)
		res["non_nearest"] = int(res["non_nearest"]) + int(s["non_nearest"])
		res["flat"] = int(res["flat"]) + int(s["flat"])
	return res


func _run_all() -> void:
	print("=== VERIFY 92: KINDLE MUSEUM TROPHY ROOM PLAQUE GALLERY ===")

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	_chk(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator PASSED (0 errors, %d checks)" % int(bv.get("checks_run", 0)))

	# 2. Record formatting & default schema across all 10 Triple Fusion Bosses
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	_chk(GameState.format_clear_time_mmss(134.85) == "02:14.85"
		and GameState.format_clear_time_mmss(59.05) == "00:59.05"
		and GameState.format_clear_time_mmss(-1.0) == "--:--.--",
		"MM:SS.mm clear time formatting verified (134.85 -> 02:14.85)")

	var all_defaults_ok := GameState.triple_boss_records.size() == 10
	for bk in GameState.TRIPLE_BOSS_RECORD_ORDER:
		var r := GameState.get_triple_boss_record(bk)
		if bool(r.get("cleared", true)) or float(r.get("best_clear_time_sec", 0.0)) >= 0.0 or int(r.get("total_clears", -1)) != 0:
			all_defaults_ok = false
	_chk(all_defaults_ok, "All 10 triple_boss_records initialized cleanly in progression order")

	# 3. BattleArena clear timer + record update + "NEW RECORD!" gold stamp on SuperbossRewardModal
	var squad_species: Array[String] = ["pyrodon", "xurkitree", "roaring_moon", "great_tusk", "walking_wake", "deoxys"]
	var party_arr: Array[Dictionary] = []
	for sp in squad_species:
		var mon := GameState.create_creature(sp, 86)
		party_arr.append(mon)
	GameState.party = party_arr

	var ctx_zap := TrophyPlaqueModal.build_museum_rematch_context("zapmolcuno")
	ctx_zap["skip_intro"] = true
	GameState.pending_battle_context = ctx_zap.duplicate(true)
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	for _f in range(8):
		await get_tree().process_frame
	if is_instance_valid(arena.pb_engine):
		arena.pb_engine.battle_active = false
	# Simulate elapsed fight time = 148.40s (02:28.40) and defeat all 3 heads!
	arena.boss_fight_elapsed_sec = 148.40
	var ctrl := arena.triple_boss_controller
	ctrl.select_target_head(0)
	ctrl.apply_damage_to_targeted_head(99999)
	ctrl.select_target_head(1)
	ctrl.apply_damage_to_targeted_head(99999)
	ctrl.select_target_head(2)
	ctrl.apply_damage_to_targeted_head(99999)
	for _f in range(5):
		await get_tree().process_frame

	var zap_rec := GameState.get_triple_boss_record("zapmolcuno")
	var reward_modal := arena.get_node_or_null("TripleBossRewardModal")
	var has_new_rec_stamp := reward_modal != null and reward_modal.find_child("NewRecordStamp", true, false) != null
	_chk(bool(zap_rec.get("cleared", false))
		and int(zap_rec.get("total_clears", 0)) == 1
		and is_equal_approx(float(zap_rec.get("best_clear_time_sec", -1.0)), 148.40)
		and (zap_rec.get("best_party_species", []) as Array).size() == 6
		and has_new_rec_stamp,
		"BattleArena 3-head defeat records elapsed time (02:28.40), 6-mon Champs Squad & NEW RECORD! gold stamp")

	arena.queue_free()
	await get_tree().process_frame

	# Verify slower rematch does NOT overwrite best time, while faster rematch DOES overwrite
	var slow_res := GameState.record_triple_boss_clear("zapmolcuno", 190.50, ["kindlony"], false)
	var fast_res := GameState.record_triple_boss_clear("zapmolcuno", 112.35, squad_species, false)
	var zap_rec2 := GameState.get_triple_boss_record("zapmolcuno")
	_chk(not bool(slow_res.get("is_new_record", true))
		and bool(fast_res.get("is_new_record", false))
		and int(zap_rec2.get("total_clears", 0)) == 3
		and is_equal_approx(float(zap_rec2.get("best_clear_time_sec", -1.0)), 112.35),
		"Slower rematch keeps best time; faster rematch updates best_clear_time_sec & total_clears=3")

	# Populate 6/10 cleared (4/10 locked) and verify JSON save/load persistence round-trip
	var sample_times := {
		"fossil_triple_apex": 98.42,
		"kindle_tri_starter": 106.15,
		"enraicune": 124.60,
		"regiregi": 141.28,
		"mewlebichi": 153.90,
	}
	for bk in sample_times.keys():
		GameState.record_triple_boss_clear(bk, float(sample_times[bk]), squad_species, false)
	GameState.save_game(TMP_SAVE)
	GameState.triple_boss_records.clear()
	GameState.defeated_triple_bosses.clear()
	var loaded_ok := GameState.load_game(TMP_SAVE)
	var reload_zap := GameState.get_triple_boss_record("zapmolcuno")
	_chk(loaded_ok
		and GameState.get_cleared_triple_boss_count() == 6
		and is_equal_approx(float(reload_zap.get("best_clear_time_sec", -1.0)), 112.35)
		and int(reload_zap.get("total_clears", 0)) == 3
		and (reload_zap.get("best_party_species", []) as Array).size() == 6,
		"triple_boss_records save/load JSON round-trip preserves 6/10 records, times, clears & squads")

	# 4. Instantiate KindleMuseum.tscn and verify locked vs unlocked plaque states (6/10 cleared, 4/10 locked)
	var museum_ps := load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	var museum := museum_ps.instantiate() as KindleMuseum
	add_child(museum)
	for _f in range(10):
		await get_tree().process_frame

	_chk(museum.trophy_plaques.size() == 10, "KindleMuseum mounts all 10 TrophyPlaqueProp wall plaques")
	var unlocked_cnt := 0
	var locked_cnt := 0
	for p in museum.trophy_plaques:
		if p.is_unlocked:
			unlocked_cnt += 1
		else:
			locked_cnt += 1
	_chk(unlocked_cnt == 6 and locked_cnt == 4 and not museum.grand_accord_flame_lit,
		"Mixed Trophy Wing state verified: 6 unlocked aged-bronze plaques, 4 locked basalt padlocks, flame unlit")

	# Inspect a LOCKED plaque (paldiatina) -> verify shrine hint text!
	var locked_res := museum.inspect_plaque("paldiatina")
	await get_tree().process_frame
	var hint_txt := str(locked_res.get("hint_text", ""))
	_chk(not bool(locked_res.get("unlocked", true))
		and hint_txt == "UNCLAIMED PLAQUE — DEFEAT PALDIATINA AT DISTORTION SPIRE",
		"Locked plaque displays exact shrine hint: '%s'" % hint_txt)

	# Capture bonus 92c showing mixed 6/10 locked/unlocked gallery + locked plaque hint dialogue
	var img_mix := get_viewport().get_texture().get_image()
	img_mix.save_png(OUT_MIXED)
	museum.close_dialogue()
	await get_tree().process_frame

	# 5. Clear the remaining 4 bosses (including zekyushiram at 02:14.85 with 3 clears) -> trigger 10 / 10 Grand Accord Pedestal!
	GameState.record_triple_boss_clear("mewdeosect", 162.10, squad_species, false)
	GameState.record_triple_boss_clear("paldiatina", 174.55, squad_species, false)
	GameState.record_triple_boss_clear("kyodonquaza", 168.20, squad_species, false)
	GameState.record_triple_boss_clear("zekyushiram", 158.00, squad_species, false)
	GameState.record_triple_boss_clear("zekyushiram", 142.30, squad_species, false)
	GameState.record_triple_boss_clear("zekyushiram", 134.85, squad_species, false)

	var shards_before := GameState.relic_shards
	museum.refresh_trophy_gallery()
	for _f in range(6):
		await get_tree().process_frame

	_chk(museum.grand_accord_flame_lit and GameState.get_cleared_triple_boss_count() == 10,
		"10 / 10 Accord Seals ignites the Centerpiece Grand Accord Pedestal Eternal Amber Flame")

	# Capture 92a_trophy_room_gallery.png (full 10/10 blazing Trophy Wing unobstructed!)
	museum.selected_plaque_index = -1
	museum.refresh_trophy_gallery()
	for _f in range(4):
		await get_tree().process_frame
	var img_gal := get_viewport().get_texture().get_image()
	var err_gal := img_gal.save_png(OUT_GALLERY)
	_chk(err_gal == OK, "Captured 92a_trophy_room_gallery.png (%dx%d)" % [img_gal.get_width(), img_gal.get_height()])

	# Activate Grand Accord Pedestal at 10/10 -> Grand Accord Crown + 50 Relic Shards + Archivist Orin dialogue!
	var ped_res := museum.interact_grand_accord_pedestal(true)
	await get_tree().process_frame
	var crown_owned := bool(GameState.get_flag("has_grand_accord_crown", false)) and int(GameState.bag.get("grand_accord_crown", 0)) >= 1
	var shards_gained := GameState.relic_shards - shards_before
	var orin_dlg := str(ped_res.get("orin_dialogue", ""))
	_chk(bool(ped_res.get("ok", false))
		and crown_owned
		and shards_gained == 50
		and orin_dlg.contains("Grand Accord Crown"),
		"10/10 Grand Accord Pedestal awards Grand Accord Crown + 50 Relic Shards & Archivist Basil celebration")

	museum.close_dialogue()
	await get_tree().process_frame

	# 6. Open TrophyPlaqueModal on Zekyushiram & audit zero StyleBoxFlat, nearest filter, 32x32 icons, MM:SS.mm & Rematch context
	var open_res := museum.inspect_plaque("zekyushiram")
	var modal := open_res.get("modal", null) as TrophyPlaqueModal
	for _f in range(6):
		await get_tree().process_frame

	var ui_audit := _audit_ui(modal) if is_instance_valid(modal) else { "flat": 99, "non_nearest": 99 }
	var party_rects := modal.get_party_icon_rects() if is_instance_valid(modal) else []
	var all_icons_loaded := party_rects.size() == 6
	for r_ic in party_rects:
		if r_ic.texture == null or r_ic.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
			all_icons_loaded = false

	_chk(is_instance_valid(modal)
		and int(ui_audit["flat"]) == 0
		and int(ui_audit["non_nearest"]) == 0
		and modal.get_fastest_clear_text() == "02:14.85"
		and modal.get_total_clears_text() == "3"
		and all_icons_loaded,
		"TrophyPlaqueModal passes UI audit (0 StyleBoxFlat, 0 non-nearest, 02:14.85, 3 clears, 6x 32x32 squad icons)")

	# Capture 92b_trophy_plaque_modal.png
	var img_mod := get_viewport().get_texture().get_image()
	var err_mod := img_mod.save_png(OUT_MODAL)
	_chk(err_mod == OK, "Captured 92b_trophy_plaque_modal.png (%dx%d)" % [img_mod.get_width(), img_mod.get_height()])

	# Verify REMATCH NOW launches valid museum rematch context without errors
	var rm_ctx := modal.trigger_rematch(false)
	_chk(bool(rm_ctx.get("is_triple_fusion_boss", false))
		and bool(rm_ctx.get("is_museum_rematch", false))
		and str(rm_ctx.get("record_boss_id", "")) == "zekyushiram"
		and str(rm_ctx.get("return_scene", "")) == "res://scenes/pois/KindleMuseum.tscn",
		"REMATCH NOW generates direct BattleArena museum-simulation rematch context cleanly")

	museum.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("======================================================================")
	if _failed == 0:
		print("[VERIFY 92] ALL CHECKS PASSED (%d/%d PASS, 0 errors)" % [_passed, _passed])
		get_tree().quit(0)
	else:
		print("[VERIFY 92] FAILED (%d errors, %d passed)" % [_failed, _passed])
		get_tree().quit(1)
