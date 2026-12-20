extends Node

const BattleArenaShowcaseScript = preload("res://scenes/debug/BattleArenaShowcase.gd")
const OUT_96A_ORIGINALS := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/96_battle_arena_showcase.png"
const OUT_96B_TRIPLE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/96b_battle_arena_showcase_triple.png"
const OUT_96C_UB := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/96c_showcase_ultra_beast.png"
const OUT_96D_PARADOX := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/96d_showcase_ancient_paradox.png"
const OUT_96E_SHADOW := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/96e_showcase_shadow_anomaly.png"
const TMP_SAVE := "user://tmp_96_showcase_verify.json"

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


func _count_stylebox_flats(node: Node) -> int:
	var n := 0
	if node is Control:
		var c := node as Control
		for sname in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if c.has_theme_stylebox_override(sname) and (c.get_theme_stylebox(sname) is StyleBoxFlat):
				n += 1
	for ch in node.get_children():
		n += _count_stylebox_flats(ch)
	return n


func _run_all() -> void:
	print("=== VERIFY 96: BATTLE ARENA SHOWCASE (5 CATEGORIES / 52 SPECIES) ===")

	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_chk(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks_run", 0)))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 75)]
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)

	var ps := load("res://scenes/debug/BattleArenaShowcase.tscn") as PackedScene
	var sc := ps.instantiate() as BattleArenaShowcaseScript
	add_child(sc)
	for _i in range(12):
		await get_tree().process_frame

	var orig_list: Array = sc._categories.get("ORIGINALS (16)", []) as Array
	var tri_list: Array = sc._categories.get("TRIPLE BOSSES (10)", []) as Array
	var ub_list: Array = sc._categories.get("ULTRA BEASTS (11)", []) as Array
	var para_list: Array = sc._categories.get("ANCIENT PARADOX (10)", []) as Array
	var shad_list: Array = sc._categories.get("SHADOW ANOMALIES (5)", []) as Array
	var total_species := orig_list.size() + tri_list.size() + ub_list.size() + para_list.size() + shad_list.size()
	var tb_flats := _count_stylebox_flats(sc._ui_layer)
	_chk(
		orig_list.size() == 16 and tri_list.size() == 10 and ub_list.size() == 11 and para_list.size() == 10 and shad_list.size() == 5 and tb_flats == 0,
		"All 5 dynamic rosters loaded cleanly (Total=%d: Orig=16, Tri=10, UB=11, Para=10, Shad=5, toolbar StyleBoxFlats=%d)" % [total_species, tb_flats]
	)

	# Sweep ALL 52 species across all 5 categories to guarantee valid sprite textures and zero errors
	var missing_tex: Array[String] = []
	for ci in range(sc._category_keys.size()):
		var ck: String = sc._category_keys[ci]
		var clist: Array = sc._categories.get(ck, []) as Array
		for ei in range(clist.size()):
			sc.set_category_and_entry(ci, ei)
			var sid := str((clist[ei] as Dictionary).get("id", ""))
			if sc.arena.enemy_battler.species_id != sid or sc.arena._showcase_base_tex == null:
				missing_tex.append(sid)
	_chk(missing_tex.is_empty(), "All %d species across 5 tabs swap live with valid textures (missing=%s)" % [total_species, str(missing_tex)])

	# 1. Originals Tab -> Pyrotitan (96a)
	sc.set_category_and_entry(0, 0)
	for _f1 in range(6):
		await get_tree().process_frame
	var path_a := await sc.capture_visual_check(OUT_96A_ORIGINALS)
	print("[CAPTURE 96a] %s" % path_a)

	# 2. Triple Bosses Tab -> Zekyushiram + Shiny + Overdrive (96b)
	sc.set_category_and_entry(1, 9)
	sc.toggle_shiny()
	sc.toggle_overdrive()
	var tri_vis_ok := sc._overdrive_btn.visible and sc._tri_btn.visible and (not sc._beast_boost_btn.visible) and (not sc._proto_btn.visible) and (not sc._shadow_btn.visible)
	for _f2 in range(6):
		await get_tree().process_frame
	var path_b := await sc.capture_visual_check(OUT_96B_TRIPLE)
	print("[CAPTURE 96b] %s" % path_b)

	# 3. Ultra Beasts Tab -> Nihilego (reset shiny OFF) + Beast Boost 2/3 + Ultra Rift Entry test (96c)
	sc.toggle_shiny() # back to OFF
	sc.set_category_and_entry(2, 0) # nihilego
	var ub_vis_ok := sc._beast_boost_btn.visible and sc._rift_entry_btn.visible and (not sc._overdrive_btn.visible) and (not sc._proto_btn.visible)
	sc.cycle_beast_boost() # 1/3
	await get_tree().create_timer(0.18).timeout
	sc.cycle_beast_boost() # 2/3
	await get_tree().create_timer(0.70).timeout
	var has_bb_aura: bool = sc.arena.enemy_battler.get_node_or_null("BeastBoostAura") != null
	var path_c := await sc.capture_visual_check(OUT_96C_UB)
	print("[CAPTURE 96c] %s" % path_c)
	# Also verify Ultra Rift Entry runs cleanly without hanging or leaking
	await sc.trigger_ultra_rift_entry()
	await get_tree().process_frame

	# 4. Ancient Paradox Tab -> Walking Wake + Protosynthesis ON (96d)
	sc.set_category_and_entry(3, 7) # walking_wake
	var para_vis_ok := sc._proto_btn.visible and (not sc._beast_boost_btn.visible) and (not sc._shadow_btn.visible)
	sc.toggle_protosynthesis()
	for _f4 in range(8):
		await get_tree().process_frame
	var proto_ok: bool = sc._protosynthesis_active and bool(sc.arena.enemy_battler.protosynthesis_active)
	var path_d := await sc.capture_visual_check(OUT_96D_PARADOX)
	print("[CAPTURE 96d] %s" % path_d)

	# 5. Shadow Anomalies Tab -> Shadow Lugia (auto-enables Shadow Aura!) + F12 capture + VFX zero-leak (96e)
	sc.set_category_and_entry(4, 0) # shadow_lugia
	var shad_vis_ok: bool = sc._shadow_btn.visible and sc._shadow_aura_active and bool(sc.arena.enemy_battler.is_shadow)
	for _f5 in range(8):
		await get_tree().process_frame
	var path_e := await sc.capture_visual_check(OUT_96E_SHADOW)
	print("[CAPTURE 96e] %s" % path_e)

	# Verify [SPACE] signature VFX triggers & cleans up with 0 leaked VFX nodes
	await sc.trigger_current_vfx(false, 0.0)
	await get_tree().process_frame
	await get_tree().process_frame
	var leaked := MesozoicVFXManager.get_active_vfx_node_count(sc.arena)

	_chk(
		tri_vis_ok and ub_vis_ok and para_vis_ok and shad_vis_ok and has_bb_aura and proto_ok,
		"Context-aware mechanic toggles verified (Triple=%s, UB+Aura=%s/%s, Paradox+Proto=%s/%s, ShadowAuto=%s)" % [tri_vis_ok, ub_vis_ok, has_bb_aura, para_vis_ok, proto_ok, shad_vis_ok]
	)
	_chk(
		not path_a.is_empty() and not path_b.is_empty() and not path_c.is_empty() and not path_d.is_empty() and not path_e.is_empty() and leaked == 0,
		"All 5 category [F12] PNG captures & live VFX zero-leak verified (leaked=%d)" % leaked
	)

	sc.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== VERIFY 96 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
