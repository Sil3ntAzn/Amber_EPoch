extends Node

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY 107: GUILDHALL TUNING SHOP ===")

	_test_catalog_and_apply_hooks()
	await _test_guildhall_modal()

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


func _test_catalog_and_apply_hooks() -> void:
	_assert_ok(GuildhallTuningShop.TRADE_EVOLUTIONS.size() == 11, "All 11 Trade Evolutions registered")
	_assert_ok(GuildhallTuningShop.SHOP_CATALOG.size() == 7, "All 7 Guildhall tuning items registered")

	GameState.currency = 5000
	GameState.battle_points = 200

	var haunter := GameState.create_creature("haunter", 40)
	haunter["ivs"] = {"hp": 5, "atk": 5, "def": 5, "sp_atk": 5, "sp_def": 5, "spd": 5}
	haunter["nature"] = "hardy"
	GameState._recalculate_member_stats(haunter)

	var kindlony := GameState.create_creature("kindlony", 30)
	kindlony["hidden_ability"] = false
	kindlony["has_hidden_ability"] = false
	GameState.party = [haunter, kindlony]

	# 1. Linking Cord fails cleanly on non-trade species without deducting currency
	var gold_before := GameState.currency
	_assert_ok(
		not GuildhallTuningShop.purchase_and_apply("linking_cord", 1) and GameState.currency == gold_before,
		"Linking Cord rejects non-trade species without deducting gold"
	)

	# 2. Linking Cord evolves Haunter -> Gengar, deducts 1500g, registers Gengar caught
	_assert_ok(
		GuildhallTuningShop.purchase_and_apply("linking_cord", 0)
		and str(GameState.party[0].get("species_id", "")) == "gengar"
		and GameState.currency == gold_before - 1500
		and GameState.is_species_registered("gengar"),
		"Linking Cord evolves Haunter -> Gengar, charges 1500g, and registers Paleodex"
	)

	# 3. Bottle Cap Hyper Trains all IVs to 31 and raises live stats
	var spa_before := int(GameState.party[0].get("sp_atk", 0))
	var bp_before := GameState.battle_points
	_assert_ok(
		GuildhallTuningShop.purchase_and_apply("bottle_cap", 0)
		and bool(GameState.party[0].get("hyper_trained", false))
		and int((GameState.party[0]["ivs"] as Dictionary).get("sp_atk", 0)) == 31
		and int((GameState.party[0]["ivs"] as Dictionary).get("special-attack", 0)) == 31
		and int(GameState.party[0].get("sp_atk", 0)) > spa_before
		and GameState.battle_points == bp_before - 30,
		"Bottle Cap Hyper Trains all IVs to 31, raises live Sp.Atk (%d -> %d), and charges 30 BP" % [spa_before, int(GameState.party[0].get("sp_atk", 0))]
	)

	# 4. Modest Mint shifts nature & boosts Sp.Atk further
	var spa_pre_mint := int(GameState.party[0].get("sp_atk", 0))
	_assert_ok(
		GuildhallTuningShop.purchase_and_apply("modest_mint", 0)
		and str(GameState.party[0].get("nature", "")) == "modest"
		and int(GameState.party[0].get("sp_atk", 0)) > spa_pre_mint,
		"Modest Mint shifts nature -> modest and boosts live Sp.Atk (%d -> %d)" % [spa_pre_mint, int(GameState.party[0].get("sp_atk", 0))]
	)

	# 5. Ability Patch unlocks Hidden Ability once and blocks duplicate charge
	var bp_pre_patch := GameState.battle_points
	var first_ok := GuildhallTuningShop.purchase_and_apply("ability_patch", 1)
	var bp_after_first := GameState.battle_points
	var dup_ok := GuildhallTuningShop.purchase_and_apply("ability_patch", 1)
	_assert_ok(
		first_ok
		and bool(GameState.party[1].get("hidden_ability", false))
		and bp_after_first == bp_pre_patch - 50
		and not dup_ok
		and GameState.battle_points == bp_after_first,
		"Ability Patch unlocks Hidden Ability for 50 BP and blocks duplicate application"
	)


func _test_guildhall_modal() -> void:
	var ps := ResourceLoader.load("res://scenes/interiors/SparkcragGuildhall.tscn") as PackedScene
	var gh := ps.instantiate() as SparkcragGuildhall
	add_child(gh)
	await get_tree().process_frame

	_assert_ok(
		is_instance_valid(gh.tuning_bench) and gh.tuning_bench.position == Vector2(118, 44),
		"SparkcragGuildhall mounts GuildhallTuningBench at integer (118, 44)"
	)
	var modal := gh.open_tuning_shop(gh.player)
	await get_tree().process_frame
	_assert_ok(is_instance_valid(modal), "SparkcragGuildhall opens carved-bronze GuildhallTuningModal cleanly")
	gh.close_active_modal()
	gh.queue_free()
	await get_tree().process_frame
