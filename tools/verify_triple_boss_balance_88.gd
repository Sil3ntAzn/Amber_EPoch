extends Node

## Verification Suite for res://data/triple_boss_balance.json,
## TripleFusionBossController exact per-head HP & level scaling,
## and BattleArena + SuperbossRewardModal First-Clear vs. Rematch reward branching.

const CAP_FIRST := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88a_triple_boss_first_clear_modal.png"
const CAP_REMATCH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88b_triple_boss_rematch_modal.png"

const ORDERED_TEN_BOSSES: Array[Array] = [
	["fossil_triple_apex", 72, [1150, 1300, 1100]],
	["kindle_tri_starter", 74, [1250, 1350, 1280]],
	["zapmolcuno",         76, [1420, 1480, 1420]],
	["enraicune",          78, [1460, 1620, 1580]],
	["regiregi",           80, [1780, 1860, 1740]],
	["mewlebichi",         82, [1680, 1720, 1760]],
	["mewdeosect",         84, [1920, 1680, 1840]],
	["kyodonquaza",        85, [2040, 2180, 2080]],
	["paldiatina",         86, [2120, 2360, 2020]],
	["zekyushiram",        88, [2280, 2540, 2280]],
]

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
	var res := { "bad_filter": 0, "flat": 0 }
	if node is CanvasItem:
		# PixelArtEnforcer uses smooth native text and nearest-neighbor pixel art.
		var text_only := node is Label or (node is Button and (node as Button).icon == null)
		var expected := CanvasItem.TEXTURE_FILTER_LINEAR if text_only else CanvasItem.TEXTURE_FILTER_NEAREST
		if (node as CanvasItem).texture_filter != expected:
			print("Unexpected filter at ", node.get_path())
			res["bad_filter"] = int(res["bad_filter"]) + 1
	if node is Control:
		var c := node as Control
		for k in ["panel", "normal", "hover", "pressed", "disabled", "focus"]:
			if c.has_theme_stylebox_override(k) and (c.get_theme_stylebox(k) is StyleBoxFlat):
				res["flat"] = int(res["flat"]) + 1
	for ch in node.get_children():
		var s := _audit_ui(ch)
		res["bad_filter"] = int(res["bad_filter"]) + int(s["bad_filter"])
		res["flat"] = int(res["flat"]) + int(s["flat"])
	return res


func _run_all() -> void:
	print("=== VERIFY 88: TRIPLE BOSS BALANCE, PER-HEAD HP & FIRST-CLEAR/REMATCH REWARDS ===")

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	_chk(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator passed with 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	# 2. Verify all 10 bosses initialize EXACT level & [left, center, right] head_max_hp from JSON
	var all_hp_exact := true
	for row in ORDERED_TEN_BOSSES:
		var bid := str(row[0])
		var exp_lv := int(row[1])
		var exp_hps: Array = row[2] as Array
		var ctrl := TripleFusionBossController.new()
		var ok := ctrl.configure_boss(bid, 0)
		var match_lv := ctrl.boss_level == exp_lv
		var match_hp := (
			ok
			and ctrl.heads.size() == 3
			and int(ctrl.heads[0].get("max_hp", 0)) == int(exp_hps[0])
			and int(ctrl.heads[1].get("max_hp", 0)) == int(exp_hps[1])
			and int(ctrl.heads[2].get("max_hp", 0)) == int(exp_hps[2])
			and ctrl.get_total_max_hp() == int(exp_hps[0]) + int(exp_hps[1]) + int(exp_hps[2])
		)
		if not (match_lv and match_hp):
			all_hp_exact = false
			printerr("  [DETAIL] %s mismatch: lv=%d (exp %d), hps=[%d,%d,%d] (exp %s)" % [
				bid, ctrl.boss_level, exp_lv,
				int(ctrl.heads[0].get("max_hp", 0)),
				int(ctrl.heads[1].get("max_hp", 0)),
				int(ctrl.heads[2].get("max_hp", 0)),
				str(exp_hps),
			])
		ctrl.free()
	_chk(all_hp_exact, "All 10 bosses load exact level (Lv.72-88) & [left, center, right] head_max_hp from triple_boss_balance.json")

	# 3. Verify BattleArena + BossHeadHUD exact HP initialization + First-Clear vs. Rematch branching on Zekyushiram (Lv.88)
	GameState.reset_for_new_game(false)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	var p1 := GameState.create_creature("pyrodon", 88, "adamant")
	p1["moves"] = ["flamethrower", "earthquake", "dragon_claw", "flare_blitz"]
	GameState.party = [p1]

	var boss_foe := GameState.create_creature("kyurem", 88, "modest")
	boss_foe["display_name"] = "Zekyushiram"
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_boss": true,
		"is_legendary": true,
		"is_triple_fusion_boss": true,
		"triple_boss_fusion_id": "zekyushiram",
		"enemy_species_id": "zekyushiram",
		"zone_id": "shrine_frosthearth_kyurem",
		"habitat_id": "cycad_trail",
		"arena_theme": "obsidian_sanctuary",
		"lighting_preset": "GLACIAL_TWILIGHT",
		"encounter": boss_foe,
		"skip_intro": true,
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	for _f in range(10):
		await get_tree().process_frame
	if is_instance_valid(arena.pb_engine):
		arena.pb_engine.battle_active = false

	var c := arena.triple_boss_controller
	var arena_hp_ok := (
		is_instance_valid(c)
		and c.boss_level == 88
		and arena.enemy_battler.level == 88
		and int(c.heads[0].get("max_hp", 0)) == 2280
		and int(c.heads[1].get("max_hp", 0)) == 2540
		and int(c.heads[2].get("max_hp", 0)) == 2280
		and arena.enemy_battler.max_hp == 7100
		and is_instance_valid(arena.boss_head_hud)
	)
	_chk(arena_hp_ok, "BattleArena + BossHeadHUD initialize Zekyushiram at Lv.88 with exact [2280, 2540, 2280] = 7100 HP")

	# 4. Trigger First-Clear victory via real 3-head defeat in BattleArena!
	var shards_before := GameState.relic_shards
	var bp_before := GameState.battle_points
	var mb_before := int(GameState.bag.get("master_ball", 0))
	var xl_before := int(GameState.bag.get("exp_candy_xl", 0))
	var gc_before := int(GameState.bag.get("gold_amber_bottle_cap", 0))
	_chk(not bool(GameState.defeated_triple_bosses.get("zekyushiram", false)), "Pre-victory: defeated_triple_bosses['zekyushiram'] == false")

	c.select_target_head(0)
	c.apply_damage_to_targeted_head(99999)
	c.select_target_head(1)
	c.apply_damage_to_targeted_head(99999)
	c.select_target_head(2)
	c.apply_damage_to_targeted_head(99999)
	for _f in range(6):
		await get_tree().process_frame

	var fc_ok := (
		bool(GameState.defeated_triple_bosses.get("zekyushiram", false))
		and GameState.is_triple_fusion_unlocked("zekyushiram")
		and GameState.is_triple_boss_plaque_mounted("plaque_triple_zekyushiram")
		and bool(GameState.get_flag("accord_seal_zekyushiram", false))
		and (GameState.relic_shards - shards_before) == 50
		and (GameState.battle_points - bp_before) == 130
		and (int(GameState.bag.get("master_ball", 0)) - mb_before) == 1
		and (int(GameState.bag.get("exp_candy_xl", 0)) - xl_before) == 5
		and (int(GameState.bag.get("gold_amber_bottle_cap", 0)) - gc_before) == 1
	)
	_chk(fc_ok, "First-Clear grants Accord Seal + Recipe + Plaque + 50 Relic Shards + 130 BP + Master Ball + 5x Exp. Candy XL + Gold Bottle Cap")

	var first_modal := arena._triple_boss_unlock_modal_layer as SuperbossRewardModal
	_chk(is_instance_valid(first_modal) and first_modal.layer > 96, "Claim prompt stays in front of the item notice layer")
	var first_audit := _audit_ui(first_modal) if is_instance_valid(first_modal) else { "bad_filter": 99, "flat": 99 }
	var has_seal_banner := is_instance_valid(first_modal) and first_modal.find_child("AccordSealUnlockedBanner", true, false) != null
	_chk(is_instance_valid(first_modal) and has_seal_banner and int(first_audit["bad_filter"]) == 0 and int(first_audit["flat"]) == 0,
		"First-Clear displays Carved-Bronze SuperbossRewardModal with AccordSealUnlockedBanner (nearest art, smooth text, 0 StyleBoxFlat)")

	get_viewport().get_texture().get_image().save_png(CAP_FIRST)

	# 5. Rematch Payout Branching (defeated_triple_bosses['zekyushiram'] == true)
	var shards_mid := GameState.relic_shards
	var bp_mid := GameState.battle_points
	var mb_mid := int(GameState.bag.get("master_ball", 0))
	var xl_mid := int(GameState.bag.get("exp_candy_xl", 0))
	var rc_mid := int(GameState.bag.get("rare_candy", 0))

	var rematch_res := GameState.mark_triple_boss_defeated("zekyushiram", false, true)
	var rm_panel := arena.show_triple_boss_unlock_modal(rematch_res)
	for _f in range(6):
		await get_tree().process_frame

	var rm_ok := (
		bool(rematch_res.get("ok", false))
		and not bool(rematch_res.get("first_clear", true))
		and str(rematch_res.get("reward_tier", "")) == "rematch"
		and (GameState.relic_shards - shards_mid) == 18
		and (GameState.battle_points - bp_mid) == 45
		and (int(GameState.bag.get("master_ball", 0)) - mb_mid) == 0
		and (int(GameState.bag.get("exp_candy_xl", 0)) - xl_mid) == 2
		and (int(GameState.bag.get("rare_candy", 0)) - rc_mid) == 1
	)
	_chk(rm_ok, "Rematch branches cleanly to rematch_rewards (+18 Relic Shards, +45 BP, 2x Exp. Candy XL, 1x Rare Candy; no duplicate Master Ball)")

	var rematch_modal := arena._triple_boss_unlock_modal_layer as SuperbossRewardModal
	var rm_audit := _audit_ui(rematch_modal) if is_instance_valid(rematch_modal) else { "bad_filter": 99, "flat": 99 }
	var has_rematch_card := is_instance_valid(rematch_modal) and rematch_modal.find_child("TripleBossRematchCard", true, false) != null and rematch_modal.find_child("AccordSealUnlockedBanner", true, false) == null
	_chk(is_instance_valid(rm_panel) and has_rematch_card and int(rm_audit["bad_filter"]) == 0 and int(rm_audit["flat"]) == 0,
		"Rematch displays compact Carved-Bronze SuperbossRewardModal farming summary (nearest art, smooth text, 0 StyleBoxFlat)")

	get_viewport().get_texture().get_image().save_png(CAP_REMATCH)

	# 6. Verify lowest-tier boss (fossil_triple_apex Lv.72) first-clear vs rematch branching + alias key resolution
	var f_sh0 := GameState.relic_shards
	var f_bp0 := GameState.battle_points
	var f_fc := GameState.mark_triple_boss_defeated("fossil_triple_apex", false, true)
	var f_sh1 := GameState.relic_shards
	var f_bp1 := GameState.battle_points
	var f_rm := GameState.mark_triple_boss_defeated("fossil_tricore_sovereign", false, true)
	var f_sh2 := GameState.relic_shards
	var f_bp2 := GameState.battle_points
	_chk(
		bool(f_fc.get("first_clear", false)) and (f_sh1 - f_sh0) == 15 and (f_bp1 - f_bp0) == 40
		and not bool(f_rm.get("first_clear", true)) and (f_sh2 - f_sh1) == 5 and (f_bp2 - f_bp1) == 15
		and GameState.is_triple_fusion_unlocked("fossil_triple_apex"),
		"fossil_triple_apex (Lv.72) <-> fossil_tricore_sovereign first-clear (+15 Shards/+40 BP) -> rematch (+5 Shards/+15 BP) branches cleanly"
	)

	arena.queue_free()
	await get_tree().process_frame
	print("=== VERIFY 88 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
