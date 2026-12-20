extends Node

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY 102: MULTITYPE HELPER & ARCEUS JUDGMENT ===")

	_test_plate_table_and_fallbacks()
	_test_battler_multitype_and_damage()
	await _test_vfx_judgment_palettes()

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


func _test_plate_table_and_fallbacks() -> void:
	_assert_ok(MultitypeHelper.PLATE_TABLE.size() == 17, "MultitypeHelper.PLATE_TABLE defines all 17 Plates")

	var lfm_plates := LegendaryFormManager.get_all_arceus_plate_ids()
	var all_match := lfm_plates.size() == 17
	for pid in MultitypeHelper.PLATE_TABLE.keys():
		var t_lower := MultitypeHelper.resolve_arceus_type(str(pid))
		var t_upper := MultitypeHelper.resolve_arceus_type(str(pid).to_upper())
		var pal := MultitypeHelper.resolve_judgment_palette(str(pid))
		var lfm_elem := str(LegendaryFormManager.get_arceus_plate_data(str(pid)).get("element", "")).to_lower()
		if t_lower != t_upper or t_lower != lfm_elem or pal.size() != 3:
			all_match = false
			push_error("Plate mismatch for %s: t=%s lfm=%s pal_size=%d" % [pid, t_lower, lfm_elem, pal.size()])
	_assert_ok(all_match, "All 17 Plates resolve identical lowercase types, match LegendaryFormManager, and return 3-Color palettes")

	_assert_ok(MultitypeHelper.resolve_arceus_type("") == "normal", "Empty held item falls back to 'normal'")
	_assert_ok(MultitypeHelper.resolve_arceus_type("life_orb") == "normal", "Non-plate item falls back to 'normal'")

	var def_pal := MultitypeHelper.resolve_judgment_palette("")
	var def_ok := (
		def_pal.size() == 3
		and def_pal[0].is_equal_approx(Color("#E6B800"))
		and def_pal[1].is_equal_approx(Color("#FFF6C4"))
		and def_pal[2].is_equal_approx(Color("#FFFFFF"))
	)
	_assert_ok(def_ok, "Unequipped Judgment palette defaults to Celestial Gold [#E6B800, #FFF6C4, #FFFFFF]")


func _test_battler_multitype_and_damage() -> void:
	var judgment := MoveDatabase.get_move("judgment")
	var knock_off := MoveDatabase.get_move("knock_off")
	_assert_ok(judgment != null and knock_off != null, "Judgment and Knock Off moves loaded from MoveDatabase")

	var arceus := ArenaBattler.new()
	add_child(arceus)
	arceus.species_id = "arceus"
	arceus.ability = "multitype"
	arceus.level = 80
	arceus.max_hp = 320
	arceus.hp = 320
	arceus.sp_atk = 260
	arceus.def = 240
	arceus.sp_def = 240
	arceus.held_item = "flame_plate"
	arceus.sync_multitype_from_held_item()

	_assert_ok(arceus.types == ["Fire"] and arceus.current_form_id == "arceus_fire", "Flame Plate shifts Arceus types -> ['Fire'] and form -> 'arceus_fire'")
	_assert_ok(arceus.get_effective_move_type(judgment) == "Fire", "Judgment effective move type becomes 'Fire' with Flame Plate")
	_assert_ok(arceus.is_multitype_plate_locked(), "Arceus Flame Plate is Knock Off locked")

	var grass_target := ArenaBattler.new()
	add_child(grass_target)
	grass_target.species_id = "cycylo"
	grass_target.types = ["Grass"]
	grass_target.level = 80
	grass_target.max_hp = 500
	grass_target.hp = 500
	grass_target.sp_def = 200

	var fire_dmg := arceus._calculate_move_damage(judgment, grass_target, false)
	arceus.held_item = ""
	arceus.sync_multitype_from_held_item()
	var normal_dmg := arceus._calculate_move_damage(judgment, grass_target, false)
	_assert_ok(arceus.types == ["Normal"] and arceus.get_effective_move_type(judgment) == "Normal", "Removing Plate reverts Arceus & Judgment to 'Normal'")
	_assert_ok(fire_dmg > int(round(float(normal_dmg) * 2.1)), "Flame Plate Judgment deals SE (2x) + Plate (+20%%) > 2.1x Normal Judgment vs Grass (%d vs %d)" % [fire_dmg, normal_dmg])

	# Spooky Plate Ghost Judgment vs Normal target -> 0 damage (Immune!)
	var normal_target := ArenaBattler.new()
	add_child(normal_target)
	normal_target.species_id = "snorlax"
	normal_target.types = ["Normal"]
	normal_target.level = 80
	normal_target.max_hp = 500
	normal_target.hp = 500
	normal_target.sp_def = 200
	arceus.held_item = "spooky_plate"
	arceus.sync_multitype_from_held_item()
	var ghost_vs_normal := arceus._calculate_move_damage(judgment, normal_target, false)
	_assert_ok(ghost_vs_normal == 0, "Spooky Plate Ghost Judgment respects Normal immunity (damage = %d)" % ghost_vs_normal)

	# Knock Off cannot strip Arceus's held Plate
	arceus.take_damage(10, MoveVFXData.Category.PHYSICAL, 1.0, normal_target, knock_off)
	_assert_ok(arceus.get_held_item_id() == "spooky_plate", "Knock Off cannot remove Arceus's held Plate")

	# AbilityManager.on_switch_in fires Multitype sync cleanly
	arceus.held_item = "pixie_plate"
	AbilityManager.on_switch_in(arceus)
	_assert_ok(arceus.types == ["Fairy"] and arceus.get_effective_move_type(judgment) == "Fairy", "AbilityManager.on_switch_in syncs Pixie Plate -> Fairy")

	arceus.queue_free()
	grass_target.queue_free()
	normal_target.queue_free()


func _test_vfx_judgment_palettes() -> void:
	var arceus := ArenaBattler.new()
	var target := ArenaBattler.new()
	add_child(arceus)
	add_child(target)
	arceus.species_id = "arceus"
	arceus.ability = "multitype"
	arceus.held_item = "draco_plate"
	arceus.sync_multitype_from_held_item()
	arceus.position = Vector2(100, 120)
	target.position = Vector2(260, 120)

	var judgment := MoveDatabase.get_move("judgment")
	var plate_info := MesozoicVFXManager.resolve_arceus_plate_palette(arceus, judgment)
	var draco_expected := MultitypeHelper.resolve_judgment_palette("draco_plate")
	var pal_core_mid_edge: Array = plate_info.get("palette", []) as Array
	var info_ok := (
		str(plate_info.get("element", "")) == "Dragon"
		and pal_core_mid_edge.size() == 3
		and (pal_core_mid_edge[0] as Color).is_equal_approx(draco_expected[2])
		and (pal_core_mid_edge[1] as Color).is_equal_approx(draco_expected[1])
		and (pal_core_mid_edge[2] as Color).is_equal_approx(draco_expected[0])
	)
	_assert_ok(info_ok, "MesozoicVFXManager.resolve_arceus_plate_palette maps Draco Plate [core, mid, edge] cleanly")

	await MesozoicVFXManager.play_signature_move_vfx("judgment", arceus, target)
	var tel := MesozoicVFXManager.last_signature_move_vfx_telemetry
	var tel_pal: Array = tel.get("palette", []) as Array
	var vfx_ok := (
		bool(tel.get("ok", false))
		and str(tel.get("arceus_type", "")) == "dragon"
		and tel_pal.size() == 3
		and (tel_pal[0] as Color).is_equal_approx(Color("#3A0CA3"))
		and (tel_pal[1] as Color).is_equal_approx(Color("#4361EE"))
		and (tel_pal[2] as Color).is_equal_approx(Color("#72EFDD"))
	)
	_assert_ok(vfx_ok, "play_signature_move_vfx('judgment') uses dynamic Draco Plate palette [#3A0CA3, #4361EE, #72EFDD]")

	arceus.queue_free()
	target.queue_free()
