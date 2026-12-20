extends Node

## Verification Suite for Chrono-Rift & Paradox Ported-Sprite Gating:
##  1. BootValidator (0 errors)
##  2. SpriteRegistry.get_battle_sprite_path() resolves ported sprites (manifest + infinite_fusion/base)
##     and returns "" for unported Gen 8/9 species (never leaking placeholder blobs)
##  3. ChronoRiftManager.get_available_rift_species() hides unported Gen 8/9 species cleanly
##  4. ChronoRiftManager.filter_paradox_encounters() keeps all 10 ported Ancient Paradox species
##     and skips synthetic/unported missing-sprite entries cleanly
##  5. WorldhearthDescent & RimwatchAscent wild tables and static apexes route through filter_paradox_encounters
##  6. ChronoRiftUI.tscn shows only ported species, renders dormant empty-tier state with 0 StyleBoxFlat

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
	print("=== VERIFY CHRONO-RIFT & PARADOX SPRITE GATING ===")

	# 1. BootValidator
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_chk(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks", bv.get("checks_run", 0))))

	const TMP_SAVE := "user://tmp_verify_sprite_gating.json"
	GameState.reset_for_new_game(false, TMP_SAVE)

	# 2. SpriteRegistry.get_battle_sprite_path & ChronoRiftManager.has_valid_ported_sprite
	var must_pass := [
		"regigigas", "groudon", "koraidon", "lugia", "ho_oh",
		"nihilego", "xurkitree", "tornadus", "thundurus",
		"great_tusk", "scream_tail", "brute_bonnet", "flutter_mane", "slither_wing",
		"sandy_shocks", "roaring_moon", "walking_wake", "gouging_fire", "raging_bolt",
	]
	var missing_expected: Array[String] = []
	for sp in must_pass:
		var p := SpriteRegistry.get_battle_sprite_path(sp)
		if p.is_empty() or not ResourceLoader.exists(p) or not ChronoRiftManager.has_valid_ported_sprite(sp):
			missing_expected.append(sp)
	_chk(missing_expected.is_empty(), "All %d ported Legendaries/UBs/Paradox resolve valid battle sprite paths" % must_pass.size())

	var must_hide := ["zacian", "zamazenta", "miraidon", "eternatus", "terapagos", "ogerpon", "ting_lu", "iron_valiant", "missing_fake_species"]
	var leaked_unported: Array[String] = []
	for sp in must_hide:
		if ChronoRiftManager.has_valid_ported_sprite(sp):
			leaked_unported.append(sp)
	_chk(leaked_unported.is_empty(), "All %d unported Gen 8/9 species cleanly blocked (leaked=%s)" % [must_hide.size(), str(leaked_unported)])

	# 3. ChronoRiftManager.get_available_rift_species across all 4 tiers
	var t0 := ChronoRiftManager.get_available_rift_species("tectonic_rift", false)
	var t1 := ChronoRiftManager.get_available_rift_species("sky_storm_rift", false)
	var t2 := ChronoRiftManager.get_available_rift_species("sylvan_guardian_rift", false)
	var t3 := ChronoRiftManager.get_available_rift_species("cosmic_crown_rift", false)
	var t0_ids: Array[String] = []
	for e in t0:
		t0_ids.append(str(e["species_id"]))
	var t1_ids: Array[String] = []
	for e in t1:
		t1_ids.append(str(e["species_id"]))
	_chk(
		t0_ids.has("regigigas") and t0_ids.has("groudon") and t0_ids.has("koraidon")
		and not t0_ids.has("ting_lu") and not t0_ids.has("regieleki"),
		"tectonic_rift returns ported %s and hides unported species" % str(t0_ids)
	)
	_chk(
		t1_ids.has("lugia") and t1_ids.has("ho_oh")
		and not t1_ids.has("miraidon") and not t1_ids.has("galarian_articuno"),
		"sky_storm_rift returns ported %s and hides unported species" % str(t1_ids)
	)
	_chk(
		t2.is_empty() and t3.is_empty(),
		"Unported tiers (sylvan_guardian_rift=%d, cosmic_crown_rift=%d) cleanly filter out all placeholder entries" % [t2.size(), t3.size()]
	)

	# 4. filter_paradox_encounters with mixed valid + missing entries
	var mixed_table: Array[Dictionary] = [
		{ "species_id": "great_tusk", "weight": 30 },
		{ "species_id": "iron_valiant", "weight": 30 },
		{ "species_id": "roaring_moon", "weight": 10 },
		{ "species_id": "unported_paradox_xyz", "weight": 30 },
	]
	var filtered := ChronoRiftManager.filter_paradox_encounters(mixed_table, false)
	var f_ids: Array[String] = []
	for e in filtered:
		f_ids.append(str(e["species_id"]))
	_chk(
		f_ids == ["great_tusk", "roaring_moon"],
		"filter_paradox_encounters keeps ported Paradox entries and drops missing ones (%s)" % str(f_ids)
	)

	# 5. WorldhearthDescent & RimwatchAscent live wild pools + static apexes
	var wd_ps := load("res://scenes/landmarks/WorldhearthDescent.tscn") as PackedScene
	var wd := wd_ps.instantiate() as WorldhearthDescent
	add_child(wd)
	await get_tree().process_frame
	var wd_tbl := wd.get_paradox_wild_table()
	var wd_roll := wd.roll_paradox_wild_encounter(0.98) # Roaring Moon 5% alcove
	var wd_apex := wd.trigger_static_apex_encounter("gouging_fire", false)
	_chk(
		wd_tbl.size() == 4 and str(wd_roll.get("enemy_species_id", "")) == "roaring_moon"
		and str(wd_apex.get("enemy_species_id", "")) == "gouging_fire",
		"WorldhearthDescent filtered wild table (4/4), Roaring Moon roll & Gouging Fire static apex PASS"
	)
	wd.queue_free()

	var ra_ps := load("res://scenes/landmarks/RimwatchAscent.tscn") as PackedScene
	var ra := ra_ps.instantiate() as RimwatchAscent
	add_child(ra)
	await get_tree().process_frame
	var ra_tbl := ra.get_paradox_wild_table()
	var ra_roll := ra.roll_paradox_wild_encounter(0.10)
	var ra_wake := ra.trigger_static_apex_encounter("walking_wake", false)
	var ra_bolt := ra.trigger_static_apex_encounter("raging_bolt", false)
	_chk(
		ra_tbl.size() == 3 and not str(ra_roll.get("enemy_species_id", "")).is_empty()
		and str(ra_wake.get("enemy_species_id", "")) == "walking_wake"
		and str(ra_bolt.get("enemy_species_id", "")) == "raging_bolt",
		"RimwatchAscent filtered wild table (3/3), wild roll & Walking Wake / Raging Bolt static apexes PASS"
	)
	ra.queue_free()

	# 6. ChronoRiftUI populated + empty-tier dormant UI + 0 StyleBoxFlat
	var ui_ps := load("res://ui/ChronoRiftUI.tscn") as PackedScene
	var ui := ui_ps.instantiate() as ChronoRiftUI
	add_child(ui)
	await get_tree().process_frame
	ui.set_tier(0)
	var ui_t0 := ui.get_visible_entries().size()
	ui.set_tier(3) # cosmic_crown_rift (0 ported sprites currently)
	var ui_t3 := ui.get_visible_entries().size()
	var empty_notice := ui.find_child("ChronoRiftEmptyTierNotice", true, false)
	var flats := _count_stylebox_flats(ui)
	_chk(
		ui_t0 == t0.size() and ui_t3 == 0 and empty_notice != null and ui._enter_btn.disabled and flats == 0,
		"ChronoRiftUI shows %d ported rows in Tier 0, dormant notice + disabled button in Tier 3, 0 StyleBoxFlat" % ui_t0
	)
	ui.queue_free()

	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
