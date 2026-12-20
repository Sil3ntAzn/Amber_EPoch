extends Node

## End-to-End Verification & Visual Capture for Superboss Rewards, 8 Held Relics,
## Trophy Room Plaques, BasaltHavenOutpost Unlocks, and SuperbossRewardModal.
## Produces: D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\81c_superboss_reward_modal.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/81c_superboss_reward_modal.png"
var _passed: int = 0
var _failed: int = 0


func _chk(label: String, cond: bool, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s %s" % [label, detail])
		print("[FAIL] %s %s" % [label, detail])


func _count_stylebox_flat(root: Node) -> int:
	var count := 0
	if root == null:
		return 0
	if root is Control:
		var ctrl := root as Control
		for sb_name in ["panel", "normal", "hover", "focus", "pressed", "disabled"]:
			if ctrl.has_theme_stylebox_override(sb_name):
				var sb := ctrl.get_theme_stylebox(sb_name)
				if sb is StyleBoxFlat:
					count += 1
	for ch in root.get_children():
		count += _count_stylebox_flat(ch)
	return count


func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== SUPERBOSS REWARD & TROPHY PLAQUE VERIFICATION (81C) ===")

	# 1. BootValidator (0 errors)
	var rep: Dictionary = BootValidator.run_validation(false)
	_chk(
		"BootValidator passed (0 errors / %d checks)" % int(rep.get("checks_run", 0)),
		bool(rep.get("passed", false)) and int(rep.get("error_count", 1)) == 0,
		str(rep.get("errors", []))
	)

	# 2. Verify all 8 Signature Held Relics & Live Real-Time Combat Hooks
	RelicManager.reload_json_relics()
	var relic_cat := RelicManager.get_superboss_relic_catalog()
	_chk("Loaded all 8 Signature Held Relics from res://data/held_relics.json", relic_cat.size() == 8, "got=%d" % relic_cat.size())

	# Test live ArenaBattler hooks
	var atk_b := ArenaBattler.new()
	atk_b.name = "RelicTestAttacker"
	atk_b.level = 78
	atk_b.max_hp = 260
	atk_b.hp = 260
	atk_b.atk = 140
	atk_b.sp_atk = 140
	atk_b.def = 120
	atk_b.sp_def = 120
	atk_b.spd = 130
	atk_b.types = ["Dragon", "Ground"]
	atk_b.pb_ranked_rules_enabled = true
	add_child(atk_b)

	var def_b := ArenaBattler.new()
	def_b.name = "RelicTestDefender"
	def_b.level = 78
	def_b.max_hp = 260
	def_b.hp = 260
	def_b.def = 120
	def_b.sp_def = 120
	def_b.types = ["Fire"]
	def_b.pb_ranked_rules_enabled = true
	add_child(def_b)

	var mv_dragon := MoveVFXData.new()
	mv_dragon.move_id = "dragon_claw"
	mv_dragon.display_name = "Dragon Claw"
	mv_dragon.element_type = "Dragon"
	mv_dragon.category = MoveVFXData.Category.PHYSICAL
	mv_dragon.power = 80
	mv_dragon.cooldown = 4.0

	# 2A: kanto_badge_case real-time cooldown scaling (0.82x in PB Ranked mode!)
	atk_b.held_item = ""
	var base_cd := atk_b.start_move_cooldown(mv_dragon)
	atk_b.held_item = "kanto_badge_case"
	var badge_cd := atk_b.start_move_cooldown(mv_dragon)
	_chk(
		"kanto_badge_case scales PB Ranked real-time cooldown by 0.82x (%.2fs -> %.2fs)" % [base_cd, badge_cd],
		is_equal_approx(badge_cd, base_cd * 0.82),
		"base=%.3f badge=%.3f" % [base_cd, badge_cd]
	)

	# 2B: monarchs_band 1x Endure proc from non-full HP + Monarch Haste + does not double-proc
	def_b.held_item = "monarchs_band"
	def_b._monarch_endure_used = false
	def_b._monarch_haste_timer = 0.0
	def_b.hp = 150 # Not full HP (proves distinct from Focus Sash!)
	def_b.take_damage(999, MoveVFXData.Category.PHYSICAL, 1.0, atk_b, mv_dragon)
	var endured_once := (def_b.hp == 1 and def_b._monarch_endure_used and def_b._monarch_haste_timer > 5.0)
	_chk("monarchs_band triggers 1x Endure at 1 HP + 10s Monarch Haste", endured_once, "hp=%d used=%s haste=%.1f" % [def_b.hp, str(def_b._monarch_endure_used), def_b._monarch_haste_timer])
	def_b.hp = 50
	def_b.take_damage(999, MoveVFXData.Category.PHYSICAL, 1.0, atk_b, mv_dragon)
	_chk("monarchs_band does not trigger a second time in the same battle", def_b.hp == 0, "hp=%d" % def_b.hp)
	def_b.hp = 260
	def_b.state = ArenaBattler.State.IDLE

	# 2C: summit_crest (SE boost + low-HP crit), sinnoh_mythic_slate, meteorite_core, accord_prism, dragons_cape, grand_champions_seal
	atk_b.held_item = "summit_crest"
	atk_b.hp = 100 # <= 50% HP
	var sc_ctx := RelicManager.on_before_hit(atk_b, def_b, mv_dragon, { "effectiveness": 2.0 })
	_chk("summit_crest boosts SE dmg (1.265x) & +1 low-HP crit stage", is_equal_approx(float(sc_ctx["damage_mult"]), 1.10 * 1.15) and atk_b.get_crit_stage(mv_dragon) >= 1)

	atk_b.held_item = "sinnoh_mythic_slate"
	var sm_ctx := RelicManager.on_before_hit(atk_b, def_b, mv_dragon, { "effectiveness": 1.0 })
	_chk("sinnoh_mythic_slate boosts Dragon dmg (1.15x) & Primal Charge (1.15x)", is_equal_approx(float(sm_ctx["damage_mult"]), 1.15) and is_equal_approx(atk_b.get_primal_charge_multiplier(), 1.15))

	atk_b.held_item = ""
	def_b.held_item = "meteorite_core"
	var mc_ctx := RelicManager.on_before_hit(atk_b, def_b, mv_dragon, { "effectiveness": 1.0 })
	_chk("meteorite_core reduces incoming damage (0.84x)", is_equal_approx(float(mc_ctx["damage_mult"]), 0.84))

	atk_b.held_item = "accord_prism"
	def_b.held_item = ""
	var ap_ctx := RelicManager.on_before_hit(atk_b, def_b, mv_dragon, { "effectiveness": 1.0 })
	_chk("accord_prism boosts Dragon/Fusion dmg (1.16x) & Primal Charge (1.20x)", is_equal_approx(float(ap_ctx["damage_mult"]), 1.16) and is_equal_approx(atk_b.get_primal_charge_multiplier(), 1.20))

	atk_b.held_item = "dragons_cape"
	var dc_ctx := RelicManager.on_before_hit(atk_b, def_b, mv_dragon, { "effectiveness": 1.0 })
	_chk("dragons_cape boosts Dragon dmg (1.16x) & ignores Burn Atk drop", is_equal_approx(float(dc_ctx["damage_mult"]), 1.16) and RelicManager.ignores_burn_atk_drop(atk_b))

	atk_b.held_item = "grand_champions_seal"
	def_b.held_item = "grand_champions_seal"
	var gc_ctx := RelicManager.on_before_hit(atk_b, def_b, mv_dragon, { "effectiveness": 1.0 })
	var gc_cd := atk_b.start_move_cooldown(mv_dragon)
	_chk("grand_champions_seal scales dmg/DR/CD/Primal Charge", is_equal_approx(float(gc_ctx["damage_mult"]), 1.12 * 0.88) and is_equal_approx(gc_cd, base_cd * 0.88) and is_equal_approx(atk_b.get_primal_charge_multiplier(), 1.25))

	atk_b.queue_free()
	def_b.queue_free()
	await _wait_frames(2)

	# 3. First Clear Reward Flow via CynthiaVilla + SuperbossNPC Defeat Dialogue -> SuperbossRewardModal (capture 81c!)
	GameState.defeated_superbosses.clear()
	GameState.defeated_trainers.erase("superboss_cynthia")
	GameState.bag.erase("sinnoh_mythic_slate")
	GameState.bag.erase("master_orb")
	GameState.bag.erase("rare_fossil")
	GameState.bag.erase("grand_champions_seal")
	GameState.save_day_counter = 5
	var wallet_before := GameState.wallet

	var villa_ps := ResourceLoader.load("res://scenes/pois/CynthiaVilla.tscn") as PackedScene
	var villa: CynthiaVilla = villa_ps.instantiate() as CynthiaVilla
	villa.perform_scene_change = false
	add_child(villa)
	await _wait_frames(8)

	# Walk through Cynthia's defeat dialogue -> closing final line auto-opens SuperbossRewardModal!
	var npc := villa.cynthia_npc
	npc.play_defeat_dialogue(true)
	await _wait_frames(2)
	var guard_iters := 0
	while npc.is_dialogue_open() and guard_iters < 8:
		npc.advance_dialogue()
		await _wait_frames(2)
		guard_iters += 1
	await _wait_frames(8)

	var modal := npc.get_active_reward_modal()
	_chk("SuperbossRewardModal auto-opened after defeat dialogue closed", is_instance_valid(modal))
	var payout1 := npc.get_last_reward_payout()
	_chk("First Clear payout flagged is_first_clear = true", bool(payout1.get("is_first_clear", false)))
	_chk("Victory fanfare chime fired on modal open", is_instance_valid(modal) and modal.last_fanfare_cue == "victory_boss")
	_chk("Held Relic sinnoh_mythic_slate delivered to inventory", int(GameState.bag.get("sinnoh_mythic_slate", 0)) == 1)
	_chk("Bonus items master_orb x1 & rare_fossil x3 delivered", int(GameState.bag.get("master_orb", 0)) == 1 and int(GameState.bag.get("rare_fossil", 0)) == 3)
	_chk("First Clear currency +20,000 delivered", GameState.wallet == wallet_before + 20000, "delta=%d" % (GameState.wallet - wallet_before))
	var flat_modal := _count_stylebox_flat(modal)
	_chk("SuperbossRewardModal has ZERO StyleBoxFlat", flat_modal == 0, "flat=%d" % flat_modal)

	# Save crisp 81c capture while modal sits over Cynthia's sunlit Tideglass Villa!
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var save_err := img.save_png(OUT_PATH)
	_chk("Saved capture 81c_superboss_reward_modal.png (%dx%d)" % [img.get_width(), img.get_height()], save_err == OK and img.get_width() > 0)

	if is_instance_valid(modal):
		modal.claim_and_close()
	await _wait_frames(3)

	# 4. Persistence Round-Trip (GameState.defeated_superbosses)
	var saved_dict := GameState.to_save_dict()
	GameState.defeated_superbosses.clear()
	GameState.from_save_dict(saved_dict)
	_chk(
		"GameState.defeated_superbosses persists first_cleared & last_clear_day across save/load",
		GameState.is_superboss_first_cleared("cynthia") and GameState.get_superboss_last_clear_day("cynthia") == 5
	)

	# 5. Same-Day Repeat vs. Next-Day Daily Rematch Branching
	var cyn_data := SuperbossTrainerData.load_from_json("cynthia")
	var repeat_payout := GameState.record_superboss_victory(cyn_data, false)
	_chk(
		"Same-day repeat prevents double daily bonus (daily_already_claimed=true, relic not duplicated)",
		not bool(repeat_payout.get("is_first_clear", true)) and bool(repeat_payout.get("daily_already_claimed", false)) and int(GameState.bag.get("sinnoh_mythic_slate", 0)) == 1
	)

	GameState.save_day_counter = 6
	var wallet_day6 := GameState.wallet
	var rf_day6 := int(GameState.bag.get("rare_fossil", 0))
	var rematch_payout := GameState.record_superboss_victory(cyn_data, false)
	_chk(
		"Next-day Daily Rematch grants rematch_currency (+7,500) & rematch_bonus_items",
		not bool(rematch_payout.get("is_first_clear", true))
		and not bool(rematch_payout.get("daily_already_claimed", true))
		and GameState.wallet == wallet_day6 + 7500
		and int(GameState.bag.get("rare_fossil", 0)) == rf_day6 + 1
		and GameState.get_superboss_last_clear_day("cynthia") == 6
	)
	var rm_modal := npc.open_victory_reward_modal(rematch_payout)
	await _wait_frames(3)
	_chk("Daily Rematch modal builds cleanly with ZERO StyleBoxFlat", is_instance_valid(rm_modal) and _count_stylebox_flat(rm_modal) == 0)
	if is_instance_valid(rm_modal):
		rm_modal.claim_and_close()
	villa.queue_free()
	await _wait_frames(3)

	# 6. Trophy Room Plaque Activation & BasaltHavenOutpost Decor/Jukebox Activation
	var trophy := EpochMedalsPopup.new()
	add_child(trophy)
	await _wait_frames(4)
	trophy.select_tab("superboss_plaques")
	await _wait_frames(3)
	var mounted_plaques := trophy.get_mounted_superboss_plaque_ids()
	var cyn_plaque_node := trophy.find_child("SuperbossPlaque_plaque_superboss_cynthia", true, false)
	_chk("TrophyRoom mounts Cynthia's plaque automatically", mounted_plaques.has("plaque_superboss_cynthia") and cyn_plaque_node != null, str(mounted_plaques))
	trophy.queue_free()
	await _wait_frames(3)

	var outpost_ps := ResourceLoader.load("res://scenes/pois/BasaltHavenOutpost.tscn") as PackedScene
	var outpost: BasaltHavenOutpost = outpost_ps.instantiate() as BasaltHavenOutpost
	add_child(outpost)
	await _wait_frames(4)
	var sync_res := outpost.sync_milestone_unlocks()
	var sb_decor: Array = sync_res.get("superboss_decor", []) as Array
	var jb_tracks: Array = sync_res.get("jukebox_tracks", []) as Array
	var piano_mesh := outpost.find_child("SuperbossOutpostProp_outpost_cynthia_piano", true, false) as Node3D
	_chk(
		"BasaltHavenOutpost unlocks Cynthia's piano decor & jukebox track",
		sb_decor.has("outpost_cynthia_piano") and jb_tracks.has("cynthia_encounter") and is_instance_valid(piano_mesh) and piano_mesh.visible
	)
	outpost.queue_free()
	await _wait_frames(2)

	# 7. Clear remaining 6 Superbosses -> 8th Signature Relic (grand_champions_seal) + Grand Champion Plaque!
	var final_payout: Dictionary = {}
	for k in ["red", "ash", "steven", "n", "blue", "lance"]:
		var td := SuperbossTrainerData.load_from_json(k)
		final_payout = GameState.record_superboss_victory(td, false)
	_chk(
		"Clearing all 7 Superbosses unlocks 8th Relic (grand_champions_seal) & Grand Champion Plaque",
		bool(final_payout.get("grand_seal_unlocked", false))
		and int(GameState.bag.get("grand_champions_seal", 0)) == 1
		and GameState.is_superboss_plaque_mounted("plaque_grand_champion_seal")
	)

	print("=== SUMMARY: %d PASSED | %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
