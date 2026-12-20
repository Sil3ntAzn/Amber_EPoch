extends Node

## End-to-End Verification & Visual Capture for 10 Ancient Paradox Pokémon,
## Real-Time Protosynthesis, Booster Energy, 3 Signature Moves, & Native Dungeon Spawns.
##   1. BootValidator (0 errors)
##   2. All 10 Ancient Paradox species (odd stats, is_ancient_paradox, protosynthesis)
##   3. Booster Energy: RelicAntiquarian 4-shard purchase + 10% wild drop roll
##   4. Protosynthesis:
##      - Booster Energy consumption on entry -> +30% ATK Surge on Roaring Moon (persists until switch-out!)
##      - Harsh Sunlight (Weather.SUN) auto-trigger -> +25% dash velocity & -20% move CD on Speed-highest Paradox
##      - Golden-amber solar-mote CPUParticles2D aura (TEXTURE_FILTER_NEAREST) & carved-bronze [PROTOSYNTHESIS — <STAT> SURGE] toast
##   5. 3 Paradox Beast Signature Moves:
##      - hydro_steam: 1.5x damage under Harsh Sunlight (instead of 0.5x!)
##      - burning_bulwark: 1.5s fiery guard dome; blocking melee inflicts Burn + refunds 25% move CD
##      - thunderclap: instant-cast priority strike dealing 1.4x damage & interrupting enemy mid-telegraph
##   6. WorldhearthDescent & RimwatchAscent wild tables (incl. 5% Roaring Moon alcove) + 3 Lv.74 Static Apexes
##      with GameState.caught_static_apexes save/load persistence
##   7. Live BattleArena capture -> _visual_check/91a_paradox_protosynthesis.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/91a_paradox_protosynthesis.png"
const TMP_SAVE := "user://tmp_91_paradox_verify.json"


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var errors: Array[String] = []
	var checks: int = 0

	# 1. BootValidator (0 errors)
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	if bv_errs.is_empty():
		checks += 1
		print("[VERIFY 91] BootValidator PASS (0 errors, %d checks)" % int(bv.get("checks_run", 0)))
	else:
		for e in bv_errs:
			errors.append("BootValidator: " + str(e))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.main_story_act = 3
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("champion_defeated", true)
	GameState.add_relic_shards(12, false)

	# 2. All 10 Ancient Paradox species registered & flagged
	var paradox_ids: Array[String] = [
		"great_tusk", "scream_tail", "brute_bonnet", "flutter_mane", "slither_wing",
		"sandy_shocks", "roaring_moon", "walking_wake", "gouging_fire", "raging_bolt",
	]
	var all_p_ok := true
	for sp in paradox_ids:
		if not GameState.has_species(sp) or not GameState.is_ancient_paradox(sp):
			errors.append("Ancient Paradox '%s' missing or not flagged" % sp)
			all_p_ok = false
	if all_p_ok:
		checks += 1
		print("[VERIFY 91] All 10 Ancient Paradox species registered OK")

	# 3. Booster Energy: RelicAntiquarian 4-shard purchase & 10% wild drop roll
	var aui_ps := load("res://ui/RelicAntiquarianUI.tscn") as PackedScene
	var aui := aui_ps.instantiate() as RelicAntiquarianUI
	add_child(aui)
	await get_tree().process_frame
	var sh_pre: int = GameState.get_relic_shards()
	var be_buy := aui.buy_booster_energy(1, false)
	if not bool(be_buy.get("ok", false)) or GameState.get_relic_shards() != sh_pre - 4 or int(GameState.bag.get("booster_energy", 0)) < 1:
		errors.append("RelicAntiquarianUI.buy_booster_energy failed: %s" % str(be_buy))
	else:
		checks += 1
	aui.queue_free()
	await get_tree().process_frame

	var drop_hit := GameState.roll_ancient_paradox_wild_drop("great_tusk", 0.05, false)
	var drop_miss := GameState.roll_ancient_paradox_wild_drop("great_tusk", 0.15, false)
	var drop_non := GameState.roll_ancient_paradox_wild_drop("kindlony", 0.01, false)
	if not bool(drop_hit.get("dropped", false)) or bool(drop_miss.get("dropped", false)) or bool(drop_non.get("dropped", false)):
		errors.append("Booster Energy 10%% drop roll check failed: hit=%s miss=%s non=%s" % [str(drop_hit), str(drop_miss), str(drop_non)])
	else:
		checks += 1
		print("[VERIFY 91] Booster Energy shop (4 shards) & 10%% Paradox drop PASS")

	# 4. WorldhearthDescent & RimwatchAscent wild tables + 3 Static Lv. 74 Apexes
	var desc_ps := load("res://scenes/landmarks/WorldhearthDescent.tscn") as PackedScene
	var desc := desc_ps.instantiate() as WorldhearthDescent
	add_child(desc)
	for _fd in range(3):
		await get_tree().process_frame

	var desc_pool := desc.get_paradox_wild_table()
	var rm_enc := desc.roll_paradox_wild_encounter(0.97)
	var gf_enc := desc.trigger_static_apex_encounter("gouging_fire", false)
	if desc_pool.size() != 4 or str(rm_enc.get("enemy_species_id", "")) != "roaring_moon" or not bool(rm_enc.get("is_rare_alcove", false)):
		errors.append("WorldhearthDescent Paradox wild table / 5%% Roaring Moon alcove check failed: %s" % str(rm_enc))
	elif str(gf_enc.get("enemy_species_id", "")) != "gouging_fire" or int(gf_enc.get("enemy_level", 0)) != 74 or not is_instance_valid(desc._gouging_fire_apex_sprite) or not desc._gouging_fire_apex_sprite.visible:
		errors.append("WorldhearthDescent static Lv.74 Gouging Fire failed: %s" % str(gf_enc))
	else:
		checks += 1
	desc.queue_free()
	await get_tree().process_frame

	var asc_ps := load("res://scenes/landmarks/RimwatchAscent.tscn") as PackedScene
	var asc := asc_ps.instantiate() as RimwatchAscent
	add_child(asc)
	for _fa in range(3):
		await get_tree().process_frame

	var asc_pool := asc.get_paradox_wild_table()
	var ww_enc := asc.trigger_static_apex_encounter("walking_wake", false)
	var rb_enc := asc.trigger_static_apex_encounter("raging_bolt", false)
	if asc_pool.size() != 3 or str(ww_enc.get("enemy_species_id", "")) != "walking_wake" or int(ww_enc.get("enemy_level", 0)) != 74 \
		or str(rb_enc.get("enemy_species_id", "")) != "raging_bolt" or int(rb_enc.get("enemy_level", 0)) != 74 \
		or not is_instance_valid(asc._walking_wake_apex_sprite) or not is_instance_valid(asc._raging_bolt_apex_sprite):
		errors.append("RimwatchAscent Paradox wild table / static Lv.74 Walking Wake & Raging Bolt failed")
	else:
		checks += 1
		print("[VERIFY 91] WorldhearthDescent & RimwatchAscent Paradox tables + 3 Static Lv.74 Apexes PASS")

	# Verify one-time caught_static_apexes hiding & save/load persistence
	GameState.mark_static_apex_caught("gouging_fire", false)
	GameState.mark_static_apex_caught("walking_wake", false)
	asc.refresh_static_apex_spawns()
	if asc._walking_wake_apex_sprite.visible or not asc._raging_bolt_apex_sprite.visible:
		errors.append("caught_static_apexes visibility toggle mismatch (wake=%s bolt=%s)" % [str(asc._walking_wake_apex_sprite.visible), str(asc._raging_bolt_apex_sprite.visible)])
	else:
		checks += 1
	asc.queue_free()
	await get_tree().process_frame

	# 5. Live BattleArena: Protosynthesis (Booster Energy + Sun), Speed Surge math, & 3 Signature Moves!
	var rmoon := GameState.create_creature("roaring_moon", 74)
	rmoon["ability"] = "protosynthesis"
	rmoon["ability_id"] = "protosynthesis"
	rmoon["held_item"] = "booster_energy"
	rmoon["moves"] = ["dragon_claw", "crunch", "earthquake", "iron_head"]

	var wwake := GameState.create_creature("walking_wake", 74)
	wwake["ability"] = "protosynthesis"
	wwake["ability_id"] = "protosynthesis"
	wwake["moves"] = ["hydro_steam", "dragon_pulse", "flamethrower", "sunny_day"]

	GameState.party = [rmoon, wwake]
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	GameState.active_battle_overworld_weather = "clear"

	var bctx := {
		"mode": "wild",
		"is_legendary": true,
		"is_static_apex": true,
		"is_ancient_paradox": true,
		"can_catch": true,
		"enemy_species_id": "walking_wake",
		"enemy_level": 74,
		"encounter": wwake.duplicate(true),
		"habitat_id": "basalt_caldera",
		"arena_theme": "basalt_caldera",
		"battle_bgm": "bgm_battle_legendary_primal",
		"no_intro": true,
	}
	GameState.pending_battle_context = bctx.duplicate(true)

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	for _fb in range(8):
		await get_tree().process_frame

	var pb: ArenaBattler = arena.player_battler
	var eb: ArenaBattler = arena.enemy_battler
	if not is_instance_valid(pb) or not is_instance_valid(eb):
		errors.append("BattleArena failed to spawn Paradox battlers")
	else:
		# 5a. Roaring Moon entered with Booster Energy in Clear weather -> MUST consume Booster Energy & activate ATK +30%!
		var atk_mult: float = pb.get_stat_stage_multiplier("atk")
		if not pb.protosynthesis_active or pb.protosynthesis_stat != "atk" or pb.protosynthesis_source != "booster_energy" \
			or not pb.get_held_item_id().is_empty() or absf(atk_mult - 1.30) > 0.01 \
			or not is_instance_valid(pb._protosynthesis_aura) or not pb._protosynthesis_aura.emitting:
			errors.append("Protosynthesis Booster Energy ATK surge failed: active=%s stat=%s src=%s item='%s' mult=%.2f" % [
				str(pb.protosynthesis_active), pb.protosynthesis_stat, pb.protosynthesis_source, pb.get_held_item_id(), atk_mult
			])
		else:
			checks += 1
			print("[VERIFY 91] Protosynthesis Booster Energy consumed -> Roaring Moon ATK +30%% & Solar Aura PASS")

		# 5b. Signature Move #1: Hydro Steam (1.5x in Harsh Sun instead of 0.5x!)
		var hs_mv := MoveDatabase.get_move("hydro_steam")
		var surf_mv := MoveDatabase.get_move("surf")
		GameState.set_weather(GameState.Weather.NONE, 0.0)
		GameState.active_battle_overworld_weather = "clear"
		var hs_clear: int = eb._calculate_move_damage(hs_mv, pb, false, 1.0)
		var sf_clear: int = eb._calculate_move_damage(surf_mv, pb, false, 1.0)
		GameState.set_weather(GameState.Weather.SUN, 18.0)
		await get_tree().process_frame
		# Wait: eb just gained Protosynthesis SPA +30% when SUN activated! Compare hydro_steam vs surf IN SUN directly!
		var hs_sun: int = eb._calculate_move_damage(hs_mv, pb, false, 1.0)
		var sf_sun: int = eb._calculate_move_damage(surf_mv, pb, false, 1.0)
		# Hydro Steam (BP 80 * 1.5 = 120 eff) vs Surf (BP 90 * 0.5 = 45 eff) -> hs_sun MUST be > 2.2x sf_sun!
		if hs_sun <= int(round(float(sf_sun) * 2.1)) or not eb.protosynthesis_active or eb.protosynthesis_stat != "sp_atk" or eb.protosynthesis_source != "sun":
			errors.append("Hydro Steam / Sun Protosynthesis failed: hs_sun=%d sf_sun=%d eb_proto=%s/%s/%s (clear hs=%d sf=%d)" % [
				hs_sun, sf_sun, str(eb.protosynthesis_active), eb.protosynthesis_stat, eb.protosynthesis_source, hs_clear, sf_clear
			])
		else:
			checks += 1
			print("[VERIFY 91] Hydro Steam in Sun (%d vs Surf %d) & Walking Wake Sun SPA +30%% PASS" % [hs_sun, sf_sun])

		# Capture 91a_paradox_protosynthesis.png while Harsh Sunlight + BOTH Roaring Moon & Walking Wake Protosynthesis Auras + Toasts shine!
		if is_instance_valid(arena.battle_hud):
			arena.battle_hud.show_ability_proc_toast(true, "PROTOSYNTHESIS — ATK SURGE", Color("#FFB838"), "")
			arena.battle_hud.show_ability_proc_toast(false, "PROTOSYNTHESIS — SPA SURGE", Color("#FFB838"), "")
		await get_tree().create_timer(0.24).timeout
		await get_tree().process_frame

		var img := get_viewport().get_texture().get_image()
		var err_s := img.save_png(OUT_PATH)
		if err_s != OK:
			errors.append("Failed to save 91a_paradox_protosynthesis.png: err=%d" % err_s)
		else:
			checks += 1
			print("[VERIFY 91] Captured -> %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

		# 5c. Protosynthesis SPE Surge (+25% dash velocity & -20% move CD!)
		var spe_tester := ArenaBattler.new()
		spe_tester.species_id = "scream_tail"
		spe_tester.ability = "protosynthesis"
		spe_tester.max_hp = 250
		spe_tester.hp = 250
		spe_tester.atk = 80
		spe_tester.def = 100
		spe_tester.sp_atk = 80
		spe_tester.sp_def = 105
		spe_tester.spd = 180 # Highest non-HP stat -> SPE Surge!
		add_child(spe_tester)
		var base_cd := spe_tester.get_effective_move_cooldown(5.0)
		var base_spd := spe_tester.get_effective_move_speed()
		var spe_res := AbilityManager.evaluate_protosynthesis(spe_tester)
		var boost_cd := spe_tester.get_effective_move_cooldown(5.0)
		var boost_spd := spe_tester.get_effective_move_speed()
		var dash_m := spe_tester.get_dash_velocity_multiplier()
		if not bool(spe_res.get("active", false)) or spe_tester.protosynthesis_stat != "spd" \
			or absf(dash_m - 1.25) > 0.01 or absf((boost_cd / base_cd) - 0.80) > 0.02 or absf((boost_spd / base_spd) - 1.25) > 0.02:
			errors.append("Protosynthesis SPE surge math failed: stat=%s dash=%.2f cd=%.2f->%.2f spd=%.2f->%.2f" % [
				spe_tester.protosynthesis_stat, dash_m, base_cd, boost_cd, base_spd, boost_spd
			])
		else:
			checks += 1
			print("[VERIFY 91] Protosynthesis SPE Surge (+25%% dash vel, -20%% CD: %.2fs->%.2fs) PASS" % [base_cd, boost_cd])
		# Verify switch-out clears Booster Energy Protosynthesis
		AbilityManager.on_switch_out(pb)
		if pb.protosynthesis_active:
			errors.append("Protosynthesis did not clear on switch-out!")
		else:
			checks += 1
		spe_tester.queue_free()

		# 5d. Signature Move #2: Burning Bulwark (1.5s fiery guard dome; melee block -> Burn + 25% move CD refund!)
		var bb_mv := MoveDatabase.get_move("burning_bulwark")
		var dclaw_mv := MoveDatabase.get_move("dragon_claw")
		pb.reset_protect_state()
		pb._move_cooldowns["earthquake"] = 4.0
		var bb_ok := pb.try_activate_protect(bb_mv)
		eb.status = ArenaBattler.StatusCondition.NONE
		var blocked := pb.try_block_with_protect(dclaw_mv, eb)
		var eq_cd_after: float = float(pb._move_cooldowns.get("earthquake", 4.0))
		if not bb_ok or not blocked or eb.status != ArenaBattler.StatusCondition.BURN or absf(eq_cd_after - 3.0) > 0.05:
			errors.append("Burning Bulwark failed: ok=%s blocked=%s attacker_status=%d cd_after=%.2f (expected 3.0)" % [
				str(bb_ok), str(blocked), eb.status, eq_cd_after
			])
		else:
			checks += 1
			print("[VERIFY 91] Burning Bulwark (1.5s dome, melee Burn + 25%% CD refund 4.0s->%.2fs) PASS" % eq_cd_after)

		# 5e. Signature Move #3: Thunderclap (instant-cast priority + 1.4x damage interrupting enemy mid-telegraph!)
		var tc_mv := MoveDatabase.get_move("thunderclap")
		eb._is_winding_up_attack = false
		var tc_normal: int = pb._calculate_move_damage(tc_mv, eb, false, 1.0)
		eb._is_winding_up_attack = true
		eb._windup_timer = 0.6
		var tc_interrupt: int = pb._calculate_move_damage(tc_mv, eb, false, 1.0)
		var ratio_tc: float = float(tc_interrupt) / maxf(1.0, float(tc_normal))
		if tc_mv.priority <= 0 or absf(ratio_tc - 1.40) > 0.06 or eb.is_winding_up_attack():
			errors.append("Thunderclap failed: prio=%d normal=%d interrupt=%d ratio=%.2f still_windup=%s" % [
				tc_mv.priority, tc_normal, tc_interrupt, ratio_tc, str(eb.is_winding_up_attack())
			])
		else:
			checks += 1
			print("[VERIFY 91] Thunderclap instant priority interrupt (%d -> %d = %.2fx) PASS" % [tc_normal, tc_interrupt, ratio_tc])

	arena.queue_free()
	await get_tree().process_frame

	# 6. Save/Load persistence of caught_static_apexes
	GameState.save_game(TMP_SAVE)
	GameState.reset_for_new_game(false, TMP_SAVE)
	var loaded := GameState.load_game(TMP_SAVE)
	if not loaded or not GameState.is_static_apex_caught("gouging_fire") or not GameState.is_static_apex_caught("walking_wake") or GameState.is_static_apex_caught("raging_bolt"):
		errors.append("caught_static_apexes Save/Load persistence failed")
	else:
		checks += 1
		print("[VERIFY 91] caught_static_apexes Save/Load persistence PASS")

	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("======================================================================")
	if errors.is_empty():
		print("[VERIFY 91] ALL CHECKS PASSED (%d/%d PASS, 0 errors)" % [checks, checks])
		get_tree().quit(0)
	else:
		print("[VERIFY 91] FAILED (%d errors, %d checks passed):" % [errors.size(), checks])
		for e in errors:
			print("  - " + e)
		get_tree().quit(1)
