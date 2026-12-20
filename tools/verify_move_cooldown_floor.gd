extends Node

## Verification suite for MIN_MOVE_COOLDOWN_SEC (0.85s) & compute_effective_move_cooldown stacking:
##  1. BootValidator (0 errors)
##  2. BalanceConfig & ArenaBattler.compute_effective_move_cooldown exact math:
##     - Protosynthesis (spe & spd): 0.80x
##     - Apex Scarf: 0.75x
##     - Geyser Feather: 0.88x
##     - Apex Overdrive: 0.80x
##     - Hard floor at 0.85s under stacked modifiers (Protosynthesis + Apex Scarf + Apex Overdrive)
##  3. Live ArenaBattler (standard + PB Ranked modes) honoring 0.85s floor with stacked haste/relics/Primal/Tailwind/Deoxys-Speed
##  4. TripleFusionBossController Apex Overdrive 0.80x single-applied cooldown (no double-scaling) & >= 0.85s floor
##  5. Apex Scarf & Geyser Feather registered cleanly in RelicManager, GameState, RelicDistributionDB, and icons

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


func _run_all() -> void:
	print("=== VERIFY MOVE COOLDOWN FLOOR (0.85s) & STACKING ===")

	# 1. BootValidator
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_chk(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks", bv.get("checks_run", 0))))
	if not bv_errs.is_empty():
		for e in bv_errs:
			printerr("  BootValidator error: %s" % str(e))

	# 2. Constant & BalanceConfig resource
	var bal := BalanceConfig.reload_active()
	_chk(
		is_equal_approx(ArenaBattler.MIN_MOVE_COOLDOWN_SEC, 0.85)
		and is_equal_approx(BalanceConfig.MIN_MOVE_COOLDOWN_SEC, 0.85)
		and is_equal_approx(bal.min_move_cooldown_sec, 0.85),
		"MIN_MOVE_COOLDOWN_SEC == 0.85 across ArenaBattler & BalanceConfig.tres"
	)

	# 3. compute_effective_move_cooldown exact dictionary math
	var cd_plain := ArenaBattler.compute_effective_move_cooldown(3.0, {})
	var cd_proto_spe := ArenaBattler.compute_effective_move_cooldown(3.0, { "protosynthesis_stat": "spe" })
	var cd_proto_spd := ArenaBattler.compute_effective_move_cooldown(3.0, { "protosynthesis_stat": "spd" })
	var cd_apex := ArenaBattler.compute_effective_move_cooldown(3.0, { "held_relic": "apex_scarf" })
	var cd_geyser := ArenaBattler.compute_effective_move_cooldown(3.0, { "held_relic": "geyser_feather" })
	var cd_overdrive := ArenaBattler.compute_effective_move_cooldown(3.0, { "is_apex_overdrive": true })
	var cd_stacked_above := ArenaBattler.compute_effective_move_cooldown(3.0, {
		"protosynthesis_stat": "spe",
		"held_relic": "apex_scarf",
		"is_apex_overdrive": true,
	}) # 3.0 * 0.80 * 0.75 * 0.80 = 1.44
	var cd_stacked_clamped := ArenaBattler.compute_effective_move_cooldown(1.5, {
		"protosynthesis_stat": "spe",
		"held_relic": "apex_scarf",
		"is_apex_overdrive": true,
	}) # 1.5 * 0.80 * 0.75 * 0.80 = 0.72 -> clamped to 0.85!
	var cd_bal_clamped := BalanceConfig.compute_effective_move_cooldown(1.2, {
		"protosynthesis_stat": "spe",
		"held_relic": "geyser_feather",
		"is_apex_overdrive": true,
	}) # 1.2 * 0.80 * 0.88 * 0.80 = 0.67584 -> clamped to 0.85!

	_chk(is_equal_approx(cd_plain, 3.0), "Plain 3.0s base cooldown -> %.2fs" % cd_plain)
	_chk(is_equal_approx(cd_proto_spe, 2.40) and is_equal_approx(cd_proto_spd, 2.40), "Protosynthesis (spe/spd) -> 0.80x (%.2fs)" % cd_proto_spe)
	_chk(is_equal_approx(cd_apex, 2.25), "Apex Scarf -> 0.75x (%.2fs)" % cd_apex)
	_chk(is_equal_approx(cd_geyser, 2.64), "Geyser Feather -> 0.88x (%.2fs)" % cd_geyser)
	_chk(is_equal_approx(cd_overdrive, 2.40), "Apex Overdrive -> 0.80x (%.2fs)" % cd_overdrive)
	_chk(is_equal_approx(cd_stacked_above, 1.44), "Full stack above floor: 3.0 * 0.80 * 0.75 * 0.80 = %.2fs" % cd_stacked_above)
	_chk(
		is_equal_approx(cd_stacked_clamped, 0.85) and is_equal_approx(cd_bal_clamped, 0.85),
		"Hard floor clamps stacked cooldowns at 0.85s (got %.2fs & %.2fs)" % [cd_stacked_clamped, cd_bal_clamped]
	)

	# 4. Live ArenaBattler (Standard & PB Ranked) + extreme modifier stacking floor check
	var ab := ArenaBattler.new()
	ab.species_id = "flutter_mane"
	ab.ability = "protosynthesis"
	ab.max_hp = 200
	ab.hp = 200
	ab.spd = 180
	ab.protosynthesis_active = true
	ab.protosynthesis_stat = "spd"
	ab.held_item = "apex_scarf"
	ab.is_apex_overdrive = true
	ab.is_primal_awakened = true
	add_child(ab)

	var mv_fast := MoveVFXData.create_move("qa_quick_test", "Quick Strike", "Normal", MoveVFXData.Category.PHYSICAL, 40, 1.2)
	ab.pb_ranked_rules_enabled = false
	var live_std_cd := ab.start_move_cooldown(mv_fast)
	_chk(is_equal_approx(live_std_cd, 0.85), "Live ArenaBattler standard mode clamps extreme stack at 0.85s (got %.3fs)" % live_std_cd)

	ab.pb_ranked_rules_enabled = true
	var live_pb_cd := ab.start_move_cooldown(mv_fast) # base 1.25 + 40*0.032 = 2.53; *0.80(primal)*0.80(proto)*0.75(scarf)*0.80(overdrive) = 0.97152
	ab._salac_haste_timer = 5.0
	var live_pb_clamped := ab.start_move_cooldown(mv_fast) # 0.97152 * 0.80 = 0.7772 -> clamped to 0.85!
	_chk(
		live_pb_cd > 0.85 and is_equal_approx(live_pb_clamped, 0.85),
		"Live ArenaBattler PB Ranked mode stacks cleanly (%.3fs) and clamps at 0.85s with Salac Haste (%.3fs)" % [live_pb_cd, live_pb_clamped]
	)

	# Verify geyser_feather on live ArenaBattler
	ab.protosynthesis_active = false
	ab.is_apex_overdrive = false
	ab.is_primal_awakened = false
	ab._salac_haste_timer = 0.0
	ab.pb_ranked_rules_enabled = false
	ab.held_item = "geyser_feather"
	var live_gf_cd := ab.get_effective_move_cooldown(4.0)
	_chk(is_equal_approx(live_gf_cd, 3.52), "Live ArenaBattler Geyser Feather applies 0.88x CD (4.0s -> %.2fs)" % live_gf_cd)
	ab.queue_free()

	# 5. TripleFusionBossController Apex Overdrive single-applied 0.80x cooldown & >= 0.85s floor
	var ctrl := TripleFusionBossController.new()
	add_child(ctrl)
	ctrl.configure_boss("zekyushiram", 82, 900)
	ctrl.select_target_head(0)
	ctrl.apply_damage_to_targeted_head(9999)
	ctrl.apply_damage_to_targeted_head(9999)
	var rem_idx := ctrl.get_living_head_indices()[0]
	var max_cd := float(ctrl.heads[rem_idx]["max_cooldown"])
	ctrl.heads[rem_idx]["cooldown_timer"] = 0.0
	ctrl._global_cast_gap_timer = 0.0
	ctrl.tick(0.05, false)
	var expected_od_cd := maxf(TripleFusionBossController.MIN_HEAD_CAST_GAP + 0.4, maxf(max_cd * 0.80, 0.85))
	var actual_od_cd := float(ctrl.heads[rem_idx]["cooldown_timer"])
	_chk(
		ctrl.is_apex_overdrive and is_equal_approx(actual_od_cd, expected_od_cd),
		"TripleFusionBossController Apex Overdrive resets head CD to exact 0.80x (%.2fs -> %.2fs, no double-scaling)" % [max_cd, actual_od_cd]
	)
	ctrl.queue_free()

	# 6. Held Relic registries + icons for apex_scarf & geyser_feather
	RelicDistributionDB.reload()
	for rid in ["apex_scarf", "geyser_feather"]:
		var rdata := RelicManager.get_relic_data(rid)
		var gcat: bool = GameState.HELD_RELIC_CATALOG.has(rid)
		var dist := RelicDistributionDB.get_entry(rid)
		var tex := RelicManager.get_relic_icon_texture(rid)
		_chk(
			not rdata.is_empty() and gcat and not dist.is_empty() and tex != null,
			"Held Relic '%s' fully registered (RelicManager, GameState, DistributionDB, 24x24 icon)" % rid
		)

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
