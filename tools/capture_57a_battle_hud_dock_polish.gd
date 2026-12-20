extends Node

## Verification & visual capture harness for 57a_battle_hud_dock_polish.png:
## Verifies zero-overlap top-center banner stacking (GRASSY ARENA [F] + TROPICAL RAIN + encounter toast)
## and upgraded 4-zone carved-basalt 9-slice bottom battle dock in a live weather battle.

const OUT_PNG: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/57a_battle_hud_dock_polish.png"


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
	print("BOOT_VALIDATOR_57A errors=%d checks=%d" % [boot_errs, boot_checks])

	# Seed 3-creature party: Kindlony Lv.10 (Ember, Vine Whip, Quick Attack, Mud Shot) + Finnyx Lv.9 + Cycylo Lv.9
	GameState.party.clear()
	GameState.select_starter("kindlony", false)
	GameState.party[0]["level"] = 10
	GameState.party[0]["moves"] = ["ember", "vine_whip", "quick_attack", "mud_shot"]
	GameState._recalculate_member_stats(GameState.party[0])
	GameState.party[0]["hp"] = GameState.party[0]["max_hp"]

	GameState.party.append(GameState.create_starter_instance("finnyx", 9))
	GameState.party.append(GameState.create_starter_instance("cycylo", 9))

	GameState.bag["poke_ball"] = 6
	GameState.bag["great_ball"] = 4
	GameState.bag["ultra_ball"] = 2
	GameState.bag["quick_ball"] = 3
	GameState.bag["potion"] = 5
	GameState.bag["amber_nectar"] = 0
	GameState.current_overworld_weather = GameState.Weather.NONE
	GameState.active_weather = GameState.Weather.NONE
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)

	# Live TROPICAL RAIN wild battle vs Wild Microrapt (Lv.8, Grass/Flying) on GRASSY ARENA [F]
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"field_effect": "grassy_arena",
		"overworld_weather": "tropical_rain",
		"weather": GameState.Weather.NONE,
		"species_id": "microrapt",
		"level": 8,
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _tick(8)

	# Configure Wild Microrapt (~76% HP -> Great Ball ~73% green) and select Great Ball (x4)
	arena.enemy_battler.types = ["Grass", "Flying"]
	arena.enemy_battler.hp = maxi(1, int(round(float(arena.enemy_battler.max_hp) * 0.76)))
	arena.enemy_battler.hp_changed.emit(arena.enemy_battler.hp, arena.enemy_battler.max_hp)
	arena.player_battler.primal_charge = 100.0
	arena.player_battler.primal_charge_changed.emit(100.0, false)
	arena.cycle_selected_ball(1) # Great Ball (x4)
	arena.battle_hud.refresh_type_effectiveness_badges()
	arena._refresh_pb_control_buttons()
	arena._refresh_ball_quick_throw_slot()

	# Ensure all 3 top-center banners are simultaneously live for exact stack-spacing verification:
	#   1. GRASSY ARENA [F]
	#   2. TROPICAL RAIN: Water +20% / Fire -15% / Electric 100% Acc!
	#   3. Wild Microrapt (Lv.8) appeared!
	arena._show_battle_weather_banner("tropical_rain")
	arena.enqueue_battle_toast("Wild Microrapt (Lv.8) appeared!", Color("#1A1B20"), Color("#8C6239"), Color("#F5EFE6"), 4.0)
	await _tick(8)

	var hud := arena.battle_hud
	var stack_vb := hud.get_top_banner_stack()
	var field_btn := hud.find_child("FieldEffectBadge", true, false) as Control
	var weather_b := hud.find_child("BattleWeatherBanner", true, false) as Control
	var toast_p := hud.find_child("BattleEventToast", true, false) as Control

	var r_field := field_btn.get_global_rect() if field_btn != null else Rect2()
	var r_weather := weather_b.get_global_rect() if weather_b != null else Rect2()
	var r_toast := toast_p.get_global_rect() if toast_p != null else Rect2()

	var all_top_vis := (
		field_btn != null and field_btn.visible
		and weather_b != null and weather_b.visible
		and toast_p != null and toast_p.visible
		and stack_vb != null
		and arena.get_node_or_null("BattleWeatherBannerLayer") != null
	)
	var gap_1 := r_weather.position.y - r_field.end.y
	var gap_2 := r_toast.position.y - r_weather.end.y
	var top_no_overlap := all_top_vis and (r_field.position.y >= 32.0 and r_field.position.y <= 39.0) and (gap_1 >= 1.5) and (gap_2 >= 1.5)
	print("CHECK_TOP_STACK: vis=%s field=%s weather=%s toast=%s gaps=(%.1f, %.1f) | %s" % [
		str(all_top_vis), str(r_field), str(r_weather), str(r_toast), gap_1, gap_2,
		"PASS" if top_no_overlap else "FAIL"
	])

	var dock := hud.get_bottom_command_dock()
	var dock_rect := dock.get_global_rect() if dock != null else Rect2()
	var dock_sb := dock.get_theme_stylebox("panel") if dock != null else null
	var div1 := hud.find_child("BenchDivider", true, false) as Control
	var div2 := hud.find_child("DockDivider", true, false) as Control
	var div3 := hud.find_child("CatchZoneDivider", true, false) as Control
	var dock_ok := (
		dock != null and dock.visible
		and dock_sb is StyleBoxTexture
		and dock_rect.position.x >= -0.5 and dock_rect.end.x <= 384.5
		and dock_rect.end.y <= 240.5
		and div1 != null and div1.visible
		and div2 != null and div2.visible
		and div3 != null and div3.visible
	)
	print("CHECK_BOTTOM_DOCK: rect=%s 9slice=%s divs=(%s,%s,%s) | %s" % [
		str(dock_rect), str(dock_sb is StyleBoxTexture),
		str(div1 != null and div1.visible),
		str(div2 != null and div2.visible),
		str(div3 != null and div3.visible),
		"PASS" if dock_ok else "FAIL"
	])

	var moves_ok := true
	for i in range(4):
		var clr := hud.is_move_badge_clear_of_title(i)
		var fit := hud.is_move_label_fitting(i)
		var ico := hud.has_move_card_icons(i)
		var eff_t := hud.get_move_effectiveness_badge_text(i)
		print("CHECK_MOVE_%d: clear=%s fit=%s icons=%s eff='%s'" % [i, str(clr), str(fit), str(ico), eff_t])
		moves_ok = moves_ok and clr and fit and ico

	var badges_ok := (
		arena.find_child("PrimalKeyBadge", true, false) != null
		and arena.find_child("DodgeKeyBadge", true, false) != null
		and arena.find_child("GuardKeyBadge", true, false) != null
		and arena.find_child("AutoModeKeyBadge", true, false) != null
		and arena.find_child("OrbKeyBadge", true, false) != null
	)
	print("CHECK_TACTICAL_BADGES: %s | ball_btn='%s' qty='%s'" % [
		"PASS" if badges_ok else "FAIL",
		arena._catch_btn.text if is_instance_valid(arena._catch_btn) else "null",
		arena._catch_qty_lbl.text if is_instance_valid(arena._catch_qty_lbl) else "null"
	])

	await RenderingServer.frame_post_draw
	var err := get_viewport().get_texture().get_image().save_png(OUT_PNG)
	print("CAPTURE_57A err=%d path=%s" % [err, OUT_PNG])

	arena.queue_free()
	await _tick(4)
	var all_ok := (boot_errs == 0 and err == OK and top_no_overlap and dock_ok and moves_ok and badges_ok)
	print("ALL_57A_OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)
