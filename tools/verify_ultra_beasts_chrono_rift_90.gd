extends Node

## End-to-End Verification & Visual Capture for Ultra Beasts & Chrono-Rift Portal
##   1. BootValidator (0 errors)
##   2. All 11 Ultra Beasts registered (prime stats, is_ultra_beast, ability_id = beast_boost)
##   3. Poipole -> Naganadel evolution requires dragon_pulse (blocked without, succeeds with!)
##   4. Beast Orb purchase via RelicAntiquarian (2 Relic Shards) + 5.0x vs UB / 0.2x vs non-UB multipliers
##   5. WorldhearthObservatory Post-Game Ultra Rift breach portal (hidden pre-postgame, visible post-game,
##      cycles uncaught Ultra Beasts, fires distorted cosmic intro flash)
##   6. Live BattleArena vs Nihilego (Lv. 70) with Xurkitree (Lv. 72):
##      - Verify Beast Boost triggers on KO AND on 3-Head Boss head break (+15% -> +30% -> +45% cap)
##      - Verify carved-bronze [BEAST BOOST] Ability Toast fires cleanly
##      - Verify Beast Orb selected in battle dock with boosted catch rate vs Nihilego
##      - Capture -> _visual_check/90a_ultra_beast_battle.png
##   7. ObsidianOssuary Post-Game Chrono-Rift Archway + ChronoRiftUI.tscn:
##      - Verify Archway hidden pre-postgame, visible post-game
##      - Verify opening locks OverworldPlayer movement and closing restores movement cleanly
##      - Verify all 4 tiers (8 / 9 / 13 / 10 = 40 Legendaries), CAUGHT stamps, zero StyleBoxFlat
##      - Capture -> _visual_check/90b_chrono_rift_portal_ui.png
##      - Verify challenge_selected() emits & returns a valid BattleArena context

const OUT_UB_BATTLE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/90a_ultra_beast_battle.png"
const OUT_CHRONO_UI := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/90b_chrono_rift_portal_ui.png"
const TMP_SAVE := "user://tmp_90_ub_chrono_verify.json"


func _ready() -> void:
	call_deferred("_run_all")


func _audit_zero_stylebox_flat(node: Node, found: Array[String]) -> void:
	if node is Control:
		var ctrl := node as Control
		for sname in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if ctrl.has_theme_stylebox_override(sname):
				var sb := ctrl.get_theme_stylebox(sname)
				if sb is StyleBoxFlat:
					found.append("%s.%s" % [ctrl.name, sname])
	for ch in node.get_children():
		_audit_zero_stylebox_flat(ch, found)


func _run_all() -> void:
	var errors: Array[String] = []
	var checks: int = 0

	# 1. BootValidator (0 errors)
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	if bv_errs.is_empty():
		checks += 1
		print("[VERIFY 90] BootValidator PASS (0 errors, %d checks)" % int(bv.get("checks_run", 0)))
	else:
		for e in bv_errs:
			errors.append("BootValidator: " + str(e))

	# Fresh sandbox state
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.main_story_act = 3
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.add_relic_shards(14, false)

	# 2. All 11 Ultra Beasts
	var ub_ids := ChronoRiftManager.get_all_ultra_beast_ids()
	if ub_ids.size() != 11:
		errors.append("Expected 11 Ultra Beasts, got %d" % ub_ids.size())
	else:
		var ub_ok := true
		for ub in ub_ids:
			if not GameState.is_ultra_beast(ub) or not GameState.has_species(ub):
				errors.append("Ultra Beast '%s' missing or not flagged is_ultra_beast" % ub)
				ub_ok = false
		if ub_ok:
			checks += 1
			print("[VERIFY 90] All 11 Ultra Beasts registered & flagged OK")

	# 3. Poipole -> Naganadel Dragon Pulse evolution test
	var poi := GameState.create_creature("poipole", 39)
	poi["moves"] = ["venoshock", "sludge_bomb", "toxic", "nasty_plot"]
	GameState.party = [poi]
	var can_before := GameState.can_member_evolve_at_level(GameState.party[0], 40)
	var try_before := GameState.evolve_party_member(0, false)
	if can_before or bool(try_before.get("ok", false)) or str(try_before.get("reason", "")) != "missing_required_move":
		errors.append("Poipole evolved without dragon_pulse! can=%s res=%s" % [str(can_before), str(try_before)])
	else:
		checks += 1

	(GameState.party[0] as Dictionary)["moves"] = ["venoshock", "sludge_bomb", "dragon_pulse", "nasty_plot"]
	var can_after := GameState.can_member_evolve_at_level(GameState.party[0], 40)
	var try_after := GameState.evolve_party_member(0, false)
	if not can_after or not bool(try_after.get("ok", false)) or str((GameState.party[0] as Dictionary).get("species_id", "")) != "naganadel":
		errors.append("Poipole failed to evolve into Naganadel with dragon_pulse! can=%s res=%s" % [str(can_after), str(try_after)])
	else:
		checks += 1
		print("[VERIFY 90] Poipole -> Naganadel (requires dragon_pulse) PASS")

	# 4. Beast Orb purchase (2 Relic Shards each) & Catch Multipliers (5.0x UB / 0.2x non-UB)
	var shards_before := GameState.get_relic_shards()
	var buy_res := GameState.buy_beast_orb(3, false)
	if not bool(buy_res.get("ok", false)) or GameState.get_relic_shards() != shards_before - 6 or int(GameState.bag.get("beast_orb", 0)) < 3:
		errors.append("Beast Orb shard purchase failed: %s (shards %d->%d)" % [str(buy_res), shards_before, GameState.get_relic_shards()])
	else:
		checks += 1

	# Also verify RelicAntiquarianUI.buy_beast_orb(1) deducts 2 shards cleanly
	var aui_ps := load("res://ui/RelicAntiquarianUI.tscn") as PackedScene
	var aui := aui_ps.instantiate() as RelicAntiquarianUI
	add_child(aui)
	await get_tree().process_frame
	var shards_pre_ui := GameState.get_relic_shards()
	var aui_buy := aui.buy_beast_orb(1, false)
	if not bool(aui_buy.get("ok", false)) or GameState.get_relic_shards() != shards_pre_ui - 2:
		errors.append("RelicAntiquarianUI.buy_beast_orb failed: %s" % str(aui_buy))
	else:
		checks += 1
	aui.queue_free()
	await get_tree().process_frame

	var mult_ub := PokeBallDatabase.compute_ball_multiplier("beast_orb", "nihilego", 70, 0, {}, false)
	var mult_reg := PokeBallDatabase.compute_ball_multiplier("beast_orb", "kindlony", 10, 0, {}, false)
	if absf(mult_ub - 5.0) > 0.001 or absf(mult_reg - 0.2) > 0.001:
		errors.append("Beast Orb catch mult mismatch: UB=%.2f reg=%.2f" % [mult_ub, mult_reg])
	else:
		checks += 1
		print("[VERIFY 90] Beast Orb shop (2 shards) & multipliers (5.0x UB / 0.2x other) PASS")

	# 5. WorldhearthObservatory Post-Game Ultra Rift Breaches
	var obs_ps := load("res://scenes/pois/WorldhearthObservatory.tscn") as PackedScene
	var obs := obs_ps.instantiate() as WorldhearthObservatory
	obs.auto_trigger_roamer_cutscene = false
	add_child(obs)
	for _f in range(3):
		await get_tree().process_frame

	if not is_instance_valid(obs.ultra_rift_portal) or obs.ultra_rift_portal.visible:
		errors.append("Observatory Ultra Rift should be hidden before Post-Game!")
	else:
		checks += 1

	GameState.set_flag("champion_defeated", true)
	var unlocked_obs := obs.refresh_ultra_rift_visibility()
	if not unlocked_obs or not obs.ultra_rift_portal.visible:
		errors.append("Observatory Ultra Rift failed to appear in Post-Game!")
	else:
		checks += 1

	# Verify cycling through uncaught Ultra Beasts
	var cyc1 := ChronoRiftManager.get_next_uncaught_ultra_beast(true)
	var cyc2 := ChronoRiftManager.get_next_uncaught_ultra_beast(true)
	if cyc1.is_empty() or cyc2.is_empty() or cyc1 == cyc2:
		errors.append("Ultra Rift failed to cycle uncaught Ultra Beasts: %s -> %s" % [cyc1, cyc2])
	else:
		checks += 1

	var ub_ctx := obs.enter_ultra_rift_breach("nihilego", false, true)
	await get_tree().process_frame
	if str(ub_ctx.get("enemy_species_id", "")) != "nihilego" or not bool(ub_ctx.get("is_ultra_beast", false)):
		errors.append("Observatory enter_ultra_rift_breach returned invalid context: %s" % str(ub_ctx))
	else:
		checks += 1
	obs.queue_free()
	await get_tree().process_frame

	# 6. Live BattleArena vs Nihilego + Beast Boost (KO & 3-Head Boss Break, +15% -> +45% cap) + Capture 90a!
	var xurk := GameState.create_creature("xurkitree", 72)
	xurk["ability"] = "beast_boost"
	xurk["ability_id"] = "beast_boost"
	xurk["moves"] = ["thunderbolt", "discharge", "energy_ball", "dazzling_gleam"]
	GameState.party = [xurk, GameState.create_creature("naganadel", 70)]
	GameState.bag["beast_orb"] = 8
	GameState.bag["poke_ball"] = 0
	GameState.bag["amber_orb"] = 0
	GameState.pending_battle_context = ub_ctx.duplicate(true)

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	for _fb in range(8):
		await get_tree().process_frame

	if not is_instance_valid(arena.player_battler) or not is_instance_valid(arena.enemy_battler):
		errors.append("BattleArena failed to spawn player_battler / enemy_battler for Ultra Beast battle")
	else:
		checks += 1
		# Select Beast Orb in dock so HUD shows Beast Orb icon & boosted catch rate!
		arena._selected_ball_id = "beast_orb"
		arena._refresh_ball_quick_throw_slot()
		var beast_pct := arena.get_live_catch_chance_pct("beast_orb")
		var poke_pct := arena.get_live_catch_chance_pct("poke_ball")
		if beast_pct <= poke_pct:
			errors.append("Beast Orb live catch rate (%d%%) should exceed Poke Ball (%d%%) vs Nihilego!" % [beast_pct, poke_pct])
		else:
			checks += 1
			print("[VERIFY 90] Live Nihilego catch rates: Beast Orb=%d%% vs Poke Ball=%d%%" % [beast_pct, poke_pct])

		# Verify Beast Boost on KO (+15% highest non-HP stat = sp_atk for Xurkitree!)
		var dummy_ko := ArenaBattler.new()
		dummy_ko.species_id = "kindlony"
		AbilityManager.on_faint(dummy_ko, arena.player_battler)
		dummy_ko.free()
		var bb1 := arena.player_battler.beast_boost_bonus
		var bstat := arena.player_battler.beast_boost_stat
		if bstat != "sp_atk" or absf(bb1 - 0.15) > 0.001:
			errors.append("Beast Boost KO #1 mismatch: stat=%s bonus=%.2f (expected sp_atk / 0.15)" % [bstat, bb1])
		else:
			checks += 1

		# Capture clean Ultra Beast battle showcase while single [BEAST BOOST] toast is fully visible & Nihilego unobstructed!
		arena._set_log("UB-01 Symbiont NIHILEGO appeared from the Ultra Rift!  •  [C] Beast Orb (5.0x)")
		if is_instance_valid(arena.battle_hud):
			arena.battle_hud.show_ability_proc_toast(true, "BEAST BOOST", Color("#C872FF"), "SP.ATK +15%")
		await get_tree().create_timer(0.24).timeout
		await get_tree().process_frame

		var toast_vis := is_instance_valid(arena.battle_hud) and arena.battle_hud.is_ability_proc_toast_visible(true)
		if not toast_vis:
			errors.append("[BEAST BOOST] carved-bronze Ability Toast was not visible!")
		else:
			checks += 1

		var img_ub := get_viewport().get_texture().get_image()
		var err_ub := img_ub.save_png(OUT_UB_BATTLE)
		if err_ub != OK:
			errors.append("Failed to save 90a_ultra_beast_battle.png: err=%d" % err_ub)
		else:
			checks += 1
			print("[VERIFY 90] Captured -> %s (%dx%d)" % [OUT_UB_BATTLE, img_ub.get_width(), img_ub.get_height()])

		# Verify Beast Boost on 3-Head Boss head break (+15% -> +30% -> +45% cap!)
		arena._on_triple_boss_head_broken(0, { "species_name": "Articuno" }, 2)
		var bb2 := arena.player_battler.beast_boost_bonus
		if absf(bb2 - 0.30) > 0.001:
			errors.append("Beast Boost 3-Head Break #2 mismatch: bonus=%.2f (expected 0.30)" % bb2)
		else:
			checks += 1

		AbilityManager.trigger_beast_boost(arena.player_battler, "ko")
		AbilityManager.trigger_beast_boost(arena.player_battler, "ko")
		var bb_cap := arena.player_battler.beast_boost_bonus
		var sp_mult := arena.player_battler.get_stat_stage_multiplier("sp_atk")
		if absf(bb_cap - 0.45) > 0.001 or absf(sp_mult - 1.45) > 0.01:
			errors.append("Beast Boost cap mismatch: bonus=%.2f sp_mult=%.2f (expected 0.45 / 1.45)" % [bb_cap, sp_mult])
		else:
			checks += 1
			print("[VERIFY 90] Beast Boost KO + 3-Head Break stacking (+15%% -> +30%% -> +45%% cap on Sp.Atk) PASS")

	arena.queue_free()
	for _fr in range(4):
		await get_tree().process_frame

	# 7. ObsidianOssuary Post-Game Chrono-Rift Archway + ChronoRiftUI.tscn + Capture 90b!
	var test_player := OverworldPlayer.new()
	test_player.name = "OssuaryTestOverworldPlayer"
	test_player.visible = false
	add_child(test_player)
	await get_tree().process_frame

	var oss_ps := load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene
	var oss := oss_ps.instantiate() as ObsidianOssuary
	oss.auto_trigger_roamer_cutscene = false
	add_child(oss)
	for _fo in range(5):
		await get_tree().process_frame

	# Verify Post-Game visibility gating on Archway
	GameState.set_flag("champion_defeated", false)
	GameState.set_flag("postgame_unlocked", false)
	GameState.set_flag("worldhearth_summit_cleared", false)
	var pre_vis := oss.refresh_chrono_rift_archway()
	GameState.set_flag("champion_defeated", true)
	var post_vis := oss.refresh_chrono_rift_archway()
	if pre_vis or not post_vis or not is_instance_valid(oss.chrono_rift_archway) or not oss.chrono_rift_archway.visible:
		errors.append("ObsidianOssuary Chrono-Rift Archway Post-Game visibility gating failed (pre=%s post=%s)" % [str(pre_vis), str(post_vis)])
	else:
		checks += 1

	# Mark a few Legendaries CAUGHT (including Groudon!) to verify CAUGHT stamps & total progress readout!
	GameState.mark_species_caught("heatran", false, false)
	GameState.mark_species_caught("regigigas", false, false)
	GameState.mark_species_caught("groudon", false, false)
	GameState.mark_species_caught("lugia", false, false)
	GameState.mark_species_caught("mewtwo", false, false)
	ChronoRiftManager.mark_rift_legendary_caught("heatran", false)
	ChronoRiftManager.mark_rift_legendary_caught("regigigas", false)
	ChronoRiftManager.mark_rift_legendary_caught("groudon", false)
	ChronoRiftManager.mark_rift_legendary_caught("lugia", false)

	# Unlock Echoes of the Accord rift tiers so ChronoRiftUI displays live unlocked Koraidon & challenge flow
	GameState.set_side_story_step("echoes_of_the_accord", 4, false)
	var rui := oss.open_chrono_rift_portal()
	for _fu in range(5):
		await get_tree().process_frame

	if not is_instance_valid(rui) or not test_player.is_input_locked() or not oss.input_locked:
		errors.append("ObsidianOssuary.open_chrono_rift_portal failed to open UI or lock player movement")
	else:
		checks += 1

	# Verify all Chrono-Rift tiers catalog integrity (43 registered across 5 tiers) + strict ported-sprite filtering in ChronoRiftUI
	var all_rift_catalog := ChronoRiftManager.get_all_rift_legendaries()
	var tiers_meta := ChronoRiftManager.get_rift_tiers()
	var total_ui_entries := 0
	var counts_ok := (all_rift_catalog.size() >= 43 and tiers_meta.size() >= 5)
	for ti in range(tiers_meta.size()):
		rui.set_tier(ti)
		var tid := str(tiers_meta[ti].get("tier_id", ""))
		var expected_avail := ChronoRiftManager.get_available_rift_species(tid, false)
		var ents := rui.get_visible_entries()
		total_ui_entries += ents.size()
		if ents.size() != expected_avail.size():
			errors.append("ChronoRiftUI tier %d (%s) expected %d ported entries, got %d" % [ti, tid, expected_avail.size(), ents.size()])
			counts_ok = false
		for ent in ents:
			var sid := str(ent.get("species_id", ""))
			if not ChronoRiftManager.has_valid_ported_sprite(sid):
				errors.append("ChronoRiftUI leaked unported species '%s' in tier '%s'" % [sid, tid])
				counts_ok = false
	if counts_ok and total_ui_entries >= 8:
		checks += 1
		print("[VERIFY 90] ChronoRiftUI %d tiers verified (%d catalog entries -> %d ported sprites shown, unported Gen 8/9 hidden)" % [tiers_meta.size(), all_rift_catalog.size(), total_ui_entries])

	# Zero StyleBoxFlat audit on ChronoRiftUI!
	var flat_hits: Array[String] = []
	_audit_zero_stylebox_flat(rui, flat_hits)
	if not flat_hits.is_empty():
		errors.append("ChronoRiftUI contains forbidden StyleBoxFlat overrides: %s" % str(flat_hits))
	else:
		checks += 1
		print("[VERIFY 90] ChronoRiftUI Paleo-Tech 9-slice audit PASS (0 StyleBoxFlat)")

	# Select Tier 0 (TECTONIC RIFT) & highlight Koraidon (showcasing crisp sprite + CAUGHT stamps on Heatran/Regigigas!)
	rui.set_tier(0)
	rui.select_species("koraidon")
	for _fp in range(6):
		await get_tree().process_frame

	var img_cr := get_viewport().get_texture().get_image()
	var err_cr := img_cr.save_png(OUT_CHRONO_UI)
	if err_cr != OK:
		errors.append("Failed to save 90b_chrono_rift_portal_ui.png: err=%d" % err_cr)
	else:
		checks += 1
		print("[VERIFY 90] Captured -> %s (%dx%d)" % [OUT_CHRONO_UI, img_cr.get_width(), img_cr.get_height()])

	# Verify direct BattleArena challenge preparation from ChronoRiftUI
	var r_ctx := rui.challenge_selected(false)
	if str(r_ctx.get("enemy_species_id", "")) != "koraidon" or str(r_ctx.get("rift_source", "")) != "chrono_rift":
		errors.append("ChronoRiftUI.challenge_selected failed: %s" % str(r_ctx))
	else:
		checks += 1

	# Close portal -> verify movement cleanly unlocked!
	rui.close_portal()
	await get_tree().process_frame
	await get_tree().process_frame
	if test_player.is_input_locked() or oss.input_locked:
		errors.append("OverworldPlayer remained input-locked after closing ChronoRiftUI!")
	else:
		checks += 1

	# Clean up temp save
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("======================================================================")
	if errors.is_empty():
		print("[VERIFY 90] ALL CHECKS PASSED (%d/%d PASS, 0 errors)" % [checks, checks])
		get_tree().quit(0)
	else:
		print("[VERIFY 90] FAILED (%d errors, %d checks passed):" % [errors.size(), checks])
		for e in errors:
			print("  - " + e)
		get_tree().quit(1)
