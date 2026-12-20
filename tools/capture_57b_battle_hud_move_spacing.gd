extends Node

## Verification & visual capture harness for 57b_battle_hud_move_spacing.png:
## Verifies generous vertical breathing room between top badges/cooldown timers and move titles
## ("Quick Attack", "Flamethrower") and compact bottom type pills within the existing dock height.

const OUT_PNG: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/57b_battle_hud_move_spacing.png"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _tick(n: int = 5) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run() -> void:
	await _tick(4)
	var boot_res: Dictionary = BootValidator.run_validation(true)
	var boot_errs: int = int(boot_res.get("error_count", -1))
	var boot_checks: int = int(boot_res.get("checks_run", 0))
	print("BOOT_VALIDATOR_57B errors=%d checks=%d" % [boot_errs, boot_checks])

	# Seed Kindlony with Quick Attack, Flamethrower, Vine Whip, Ember vs Rival Vex's Finnyx (Water)
	GameState.party.clear()
	GameState.select_starter("kindlony", false)
	GameState.party[0]["level"] = 10
	GameState.party[0]["moves"] = ["quick_attack", "flamethrower", "vine_whip", "ember"]
	GameState._recalculate_member_stats(GameState.party[0])
	GameState.party[0]["hp"] = GameState.party[0]["max_hp"]
	GameState.party.append(GameState.create_starter_instance("cycylo", 9))

	GameState.current_overworld_weather = GameState.Weather.NONE
	GameState.active_weather = GameState.Weather.NONE
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)

	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "rival_vex_spacing_check",
		"trainer_name": "Rival Vex",
		"habitat_id": "cycad_trail",
		"field_effect": "grassy_arena",
		"weather": GameState.Weather.NONE,
		"party_roster": [GameState.create_starter_instance("finnyx", 8)],
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _tick(8)

	# Trigger active 3.9s cooldown on Quick Attack (slot 0) and 1.8s on Ember (slot 3) while
	# Flamethrower (slot 1) shows ½× RES and Vine Whip (slot 2) shows 2× SUPER!
	arena.player_battler._move_cooldowns["quick_attack"] = 3.92
	arena.player_battler._move_cooldown_max["quick_attack"] = 6.0
	arena.player_battler._move_cooldowns["ember"] = 1.84
	arena.player_battler._move_cooldown_max["ember"] = 4.0
	arena.battle_hud.refresh_type_effectiveness_badges()
	arena.battle_hud.refresh_move_buttons()
	await _tick(2)

	var hud := arena.battle_hud
	var spacing_ok := true
	for i in range(4):
		var btn := hud.get_move_button(i)
		var title_l := btn.get_node_or_null("MoveTitleLabel") as Control
		var key_b := btn.get_node_or_null("MoveKeyBadge") as Control
		var eff_p := btn.get_node_or_null("EffectivenessPill") as Control
		var cd_c := btn.get_node_or_null("CooldownCenterLabel") as Control
		var type_p := btn.get_node_or_null("MoveTypePill") as Control

		var top_end := key_b.offset_bottom if key_b != null else 0.0
		if eff_p != null and eff_p.visible:
			top_end = maxf(top_end, eff_p.offset_bottom)
		if cd_c != null and cd_c.visible:
			top_end = maxf(top_end, cd_c.offset_bottom)
		var title_top := title_l.offset_top if title_l != null else 0.0
		var gap_top := title_top - top_end
		var type_h := (type_p.offset_bottom - type_p.offset_top) if type_p != null else 99.0

		var slot_ok := (
			hud.is_move_badge_clear_of_title(i)
			and hud.is_move_label_fitting(i)
			and hud.has_move_card_icons(i)
			and gap_top >= 2.2
			and type_h <= 5.5
		)
		print("CHECK_SLOT_%d (%s): gap_top=%.1fpx (disp=%.1fpx) type_h=%.1fpx cd='%s' eff='%s' | %s" % [
			i, btn.text, gap_top, gap_top * 3.0, type_h,
			hud.get_move_cooldown_timer_text(i),
			hud.get_move_effectiveness_badge_text(i),
			"PASS" if slot_ok else "FAIL"
		])
		spacing_ok = spacing_ok and slot_ok

	var dock := hud.get_bottom_command_dock()
	var dock_h_ok := dock != null and dock.get_global_rect().size.y <= 30.5
	print("CHECK_DOCK_H: h=%.1f | %s" % [
		dock.get_global_rect().size.y if dock != null else -1.0,
		"PASS" if dock_h_ok else "FAIL"
	])

	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(OUT_PNG)
	print("CAPTURE_57B err=%d path=%s" % [err, OUT_PNG])

	arena.queue_free()
	await _tick(4)
	var all_ok := (boot_errs == 0 and err == OK and spacing_ok and dock_h_ok)
	print("ALL_57B_OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)
