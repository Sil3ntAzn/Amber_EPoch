extends Node

## Verification & Visual Capture for:
##  1. True 3-Headed Apex Fossil Triad Fusion Kaiju (modular torso + 3 articulated heads,
##     per-head KO shatter/crack/dim/droop, living-head rage flare, exact [Q] LOCK on locked head)
##  2. 1v3 Battle HUD Fixes (FIFO Toast Queue with zero banner overlap, multi-hit effectiveness
##     dedup + >=22px vertical stagger, widened CLEAR weather pill + centered medallion clearance,
##     inset move card badges, and Carved-Basalt/Bronze 1v3 Triad Plate & Action Dock)

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/33b_apex_triad_1v3_battle_fixed.png"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	# 1. BootValidator health check (0 errors required)
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: int = int(bv.get("error_count", 1))
	print("[CAPTURE33] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

	GameState.clear_weather()
	GameState.story_flags["battle_tutorial_complete"] = true
	GameState.story_flags["battle_tutorial_completed"] = true
	GameState.active_battle_overworld_weather = "clear"
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var lead := GameState.create_creature("pyrodon", 40)
	lead["caught_ball_id"] = "poke_ball"
	lead["moves"] = ["flamethrower", "flame_charge", "quick_attack", "solar_beam"]
	var bench1 := GameState.create_creature("finnyx", 38)
	bench1["caught_ball_id"] = "dive_ball"
	var bench2 := GameState.create_creature("cycylo", 38)
	bench2["caught_ball_id"] = "friend_ball"
	GameState.party = [lead, bench1, bench2]
	GameState.party_changed.emit()

	GameState.pending_battle_context = {
		"mode": "boss",
		"is_story_trio_boss": true,
		"battle_format": BattleConfig.BattleFormat.STORY_TRIO_BOSS_1V3,
		"trio_boss_title": "APEX FOSSIL TRIAD",
		"triple_species_ids": ["ignition_fossil", "conduit_fossil", "extinction_fossil"],
		"level": 40,
		"habitat_id": "epoch_citadel",
		"arena_theme": "epoch_observatory",
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	for _i in range(10):
		await get_tree().process_frame

	# Clear any initial encounter toast so FIFO queue test starts crisp
	arena.enqueue_battle_toast("")
	await get_tree().process_frame

	# Shatter LEFT HEAD (slot 0) so it cracks, dims & droops while CENTER CORE & RIGHT HEAD flare brighter!
	arena.enemy_battlers[0].take_damage(9999)
	if arena.enemy_battlers.size() > 1:
		arena.enemy_battlers[1].hp = int(round(float(arena.enemy_battlers[1].max_hp) * 0.72))
	if arena.enemy_battlers.size() > 2:
		arena.enemy_battlers[2].hp = int(round(float(arena.enemy_battlers[2].max_hp) * 0.88))

	# Lock [Q] targeting reticle onto CENTER CORE (slot 1)
	if is_instance_valid(arena.pb_engine):
		arena.pb_engine.targeted_enemy_slot = 1

	# Set player HP / Primal Charge / Move Cooldown so every HUD badge is live & visible
	if is_instance_valid(arena.player_battler):
		arena.player_battler.primal_charge = 64.0
		arena.player_battler.primal_charge_changed.emit(64.0, false)
		arena.player_battler.hp = int(round(float(arena.player_battler.max_hp) * 0.86))
		arena._player_hp_trail = float(arena.player_battler.max_hp) * 0.96
		arena.player_battler._move_cooldowns["flamethrower"] = 2.4
		arena.player_battler._move_cooldown_max["flamethrower"] = 4.5

	# Let head droop & shatter state settle cleanly over ~0.45s real time (works identically at any FPS!)
	await get_tree().create_timer(0.45).timeout
	arena._ko_stamps.clear()
	if is_instance_valid(arena.pb_engine) and not arena.pb_engine.enemy_fighters.is_empty():
		arena.pb_engine.enemy_fighters[0].hp_trail = 0.0
	if is_instance_valid(arena.player_battler):
		arena.player_battler._move_cooldowns["flamethrower"] = 2.4
		arena.player_battler._move_cooldown_max["flamethrower"] = 4.5
		arena._player_hp_trail = float(arena.player_battler.max_hp) * 0.96

	# Clear any combat log toast emitted during settle, then fire TWO simultaneous banners to prove FIFO queue!
	arena.enqueue_battle_toast("")
	arena.sync_interactive_field_visuals(FieldEffectManager.FIELD_BURNING, "FIELD IGNITED! CYCAD FOREST -> BURNING FIELD!")
	arena.enqueue_battle_toast("LEFT HEAD shattered!")

	# Refresh HUD & badges
	arena._refresh_pb_control_buttons()
	arena.battle_hud.refresh_type_effectiveness_badges()
	arena.battle_hud.refresh_move_buttons()

	# Spawn simultaneous multi-hit damage numbers + effectiveness callouts (plus duplicate within 0.25s to verify dedup!)
	arena._floating_popups.clear()
	arena._recent_eff_callouts.clear()
	var c_head_wp := arena.hd2d_stage.get_trio_head_world_pos(1)
	var r_head_wp := arena.hd2d_stage.get_trio_head_world_pos(2)
	arena._spawn_floating_popup(Vector2(c_head_wp.x, c_head_wp.z), "45!", Color(1.0, 0.88, 0.22), 13, 2.85, "crit_damage")
	arena._spawn_floating_popup(Vector2(r_head_wp.x, r_head_wp.z), "13", Color(1.0, 0.98, 0.94), 11, 2.75, "damage")
	arena._spawn_floating_popup(Vector2(c_head_wp.x, c_head_wp.z), "SUPER EFFECTIVE!", Color(1.0, 0.80, 0.22), 6, 4.15, "effectiveness")
	arena._spawn_floating_popup(Vector2(c_head_wp.x, c_head_wp.z), "SUPER EFFECTIVE!", Color(1.0, 0.80, 0.22), 6, 4.15, "effectiveness") # duplicate -> must dedup!
	arena._spawn_floating_popup(Vector2(r_head_wp.x, r_head_wp.z), "NOT VERY EFFECTIVE", Color(0.68, 0.78, 0.92), 5, 4.10, "effectiveness")

	# Keep live HUD clean for screenshot capture
	if is_instance_valid(arena._hud_plates_canvas):
		arena._hud_plates_canvas.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame

	# --- Automated Verification Assertions ---
	var h0 := arena.hd2d_stage.get_trio_head_state_snapshot(0) # shattered LEFT HEAD
	var h1 := arena.hd2d_stage.get_trio_head_state_snapshot(1) # living CENTER CORE
	var h2 := arena.hd2d_stage.get_trio_head_state_snapshot(2) # living RIGHT HEAD
	var med_rect := arena.battle_hud.get_center_medallion_rect()
	var w_rect := arena.battle_hud.get_active_weather_pill_rect()
	var toast_rect := arena.get_toast_global_rect()
	var vis_toasts := arena.get_visible_battle_toast_count()
	var q_toasts := arena.get_toast_queue_size()
	var pops := arena.get_floating_popups_snapshot()

	var eff_pops: Array[Dictionary] = []
	for p in pops:
		if str(p.get("style", "")) == "effectiveness":
			eff_pops.append(p)
	var eff_sep_y := 0.0
	if eff_pops.size() == 2:
		eff_sep_y = absf((eff_pops[0]["pos"] as Vector2).y - (eff_pops[1]["pos"] as Vector2).y)

	var all_badges_ok := true
	for mi in range(4):
		if not arena.battle_hud.is_move_badge_clear_of_title(mi):
			all_badges_ok = false

	var checks := {
		"boot_validator_zero_errors": bv_errs == 0,
		"unified_rig_active": arena.hd2d_stage.is_unified_trio_boss_active(),
		"left_head_drooped_dimmed_cracked": (
			float(h0.get("droop_t", 0.0)) >= 0.85
			and float(h0.get("modulate_lum", 1.0)) < 0.48
			and float(h0.get("glow_energy", 1.0)) <= 0.01
			and arena.pb_engine.enemy_fighters[0].trio_part_shattered
			and arena.pb_engine.enemy_fighters[0].trio_crack_overlay.visible
		),
		"living_heads_flaring_brighter": (
			float(h1.get("modulate_lum", 0.0)) > 1.05
			and float(h2.get("modulate_lum", 0.0)) > 1.05
			and float(h1.get("glow_energy", 0.0)) > 1.8
		),
		"fifo_single_toast_and_queued": vis_toasts == 1 and q_toasts >= 1,
		"toast_clears_boss_hp_and_util": toast_rect.position.y >= 44.0 and toast_rect.end.x <= 332.0,
		"medallion_clears_player_and_boss_plates": med_rect.position.x >= 157.0 and med_rect.end.x <= 227.0,
		"weather_pill_widened_unclipped": w_rect.size.x >= 48.0,
		"eff_dedup_and_stagger_ge_22px_display": eff_pops.size() == 2 and (eff_sep_y * 3.0) >= 22.0,
		"move_card_badges_inset_clean": all_badges_ok,
	}

	var failed: Array[String] = []
	for k in checks.keys():
		if not bool(checks[k]):
			failed.append(k)

	print("[CAPTURE33] Checks: %s" % JSON.stringify(checks))
	print("[CAPTURE33] Metrics: med_rect=%s w_rect=%s toast_rect=%s eff_sep_display_px=%.1f h0_lum=%.2f h1_lum=%.2f" % [
		str(med_rect), str(w_rect), str(toast_rect), eff_sep_y * 3.0, float(h0.get("modulate_lum", -1.0)), float(h1.get("modulate_lum", -1.0))
	])

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE33] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	arena.queue_free()
	await get_tree().process_frame
	if failed.is_empty():
		print("[CAPTURE33] ALL CHECKS PASSED!")
		get_tree().quit(0)
	else:
		push_error("[CAPTURE33] FAILED CHECKS: %s" % ", ".join(failed))
		get_tree().quit(1)
