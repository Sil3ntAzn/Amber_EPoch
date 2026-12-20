extends Node

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _tick(n: int = 5) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run() -> void:
	await _tick(4)
	# Seed party, Pokéballs, and suppress first-battle tutorial for clean wild HUD capture
	GameState.party.clear()
	GameState.select_starter("kindlony", false)
	GameState.party[0]["level"] = 10
	GameState.party[0]["moves"] = ["ember", "vine_whip", "quick_attack", "mud_shot"]
	GameState._recalculate_member_stats(GameState.party[0])
	GameState.party[0]["hp"] = GameState.party[0]["max_hp"]

	var ally2 := GameState.create_starter_instance("finnyx", 9)
	GameState.party.append(ally2)
	var ally3 := GameState.create_starter_instance("cycylo", 9)
	GameState.party.append(ally3)

	GameState.bag["poke_ball"] = 6
	GameState.bag["great_ball"] = 4
	GameState.bag["ultra_ball"] = 2
	GameState.bag["quick_ball"] = 3
	GameState.bag["master_ball"] = 1
	GameState.bag["potion"] = 5
	GameState.current_overworld_weather = GameState.Weather.NONE
	GameState.active_weather = GameState.Weather.NONE
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)

	# 1. Wild Battle vs Wild Microrapt (Grass/Flying):
	#    Ember (Fire) = 2x SUPER, Vine Whip (Grass) = 0.25x RES,
	#    Quick Attack (Normal) = 1x (clean), Mud Shot (Ground) = 0x IMMUNE!
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"weather": GameState.Weather.NONE,
		"species_id": "microrapt",
		"level": 8,
	}

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _tick(8)

	# Set Wild Microrapt to ~76% HP so Poké Ball (~49% amber), Great Ball (~74% green), Ultra Ball (~98% green) clearly differentiate
	arena.enemy_battler.types = ["Grass", "Flying"]
	arena.enemy_battler.hp = maxi(1, int(round(float(arena.enemy_battler.max_hp) * 0.76)))
	arena.enemy_battler.hp_changed.emit(arena.enemy_battler.hp, arena.enemy_battler.max_hp)
	arena.battle_hud.refresh_type_effectiveness_badges()
	arena._refresh_ball_quick_throw_slot()
	await _tick(6)

	var all_ok := true

	# Check move effectiveness badges (4 slots: Ember=2x SUPER, Vine Whip=0.25x RES, Quick Attack="", Mud Shot=0x IMMUNE)
	var b0 := arena.battle_hud.get_move_effectiveness_badge_text(0)
	var b1 := arena.battle_hud.get_move_effectiveness_badge_text(1)
	var b2 := arena.battle_hud.get_move_effectiveness_badge_text(2)
	var b3 := arena.battle_hud.get_move_effectiveness_badge_text(3)
	var eff_ok := b0.contains("2x SUPER") and b1.contains("0.25x RES") and b2 == "" and b3.contains("0x IMMUNE")
	print("CHECK_EFF_BADGES: [0]=%s [1]=%s [2]=%s [3]=%s | %s" % [b0, b1, b2, b3, "PASS" if eff_ok else "FAIL"])
	all_ok = all_ok and eff_ok

	# Check [C] Ball Quick-Throw slot + live catch chance % + [V] cycling
	var pct_poke := arena.get_live_catch_chance_pct("poke_ball")
	var pct_great := arena.get_live_catch_chance_pct("great_ball")
	var pct_ultra := arena.get_live_catch_chance_pct("ultra_ball")
	var pct_master := arena.get_live_catch_chance_pct("master_ball")
	var cycled := arena.cycle_selected_ball(1)
	await _tick(4)
	var cycled_ok := (not cycled.is_empty()) and (pct_poke >= 35 and pct_poke < pct_great) and (pct_great < pct_ultra) and (pct_master == 100)
	var btn_has_pct := is_instance_valid(arena._catch_btn) and arena._catch_btn.visible and arena._catch_btn.text.ends_with("%")
	print("CHECK_BALL_QUICK_THROW: poke=%d%% great=%d%% ultra=%d%% master=%d%% selected=%s btn_text=%s | %s" % [
		pct_poke, pct_great, pct_ultra, pct_master, arena.get_selected_ball_id(),
		arena._catch_btn.text if is_instance_valid(arena._catch_btn) else "null",
		"PASS" if (cycled_ok and btn_has_pct) else "FAIL"
	])
	all_ok = all_ok and cycled_ok and btn_has_pct

	# Cycle back to Great Ball (or Poké Ball) and capture 46a_wild_battle_catch_hud.png!
	var img_a := get_viewport().get_texture().get_image()
	if img_a != null:
		img_a.save_png(OUT_DIR + "46a_wild_battle_catch_hud.png")
		print("SAVED: ", OUT_DIR + "46a_wild_battle_catch_hud.png")

	# 2. Paused Creature Summary ([I]) verification + capture 46b_battle_paused_summary.png
	var sum_popup := arena.open_battle_summary(0)
	await _tick(6)
	var sum_paused := get_tree().paused
	var sum_mode_ok := is_instance_valid(sum_popup) and sum_popup.process_mode == Node.PROCESS_MODE_WHEN_PAUSED
	var top_badge_vis := is_instance_valid(arena._top_paused_badge) and arena._top_paused_badge.visible
	var t_before := arena.pb_engine.match_time_left
	await _tick(10)
	var t_after := arena.pb_engine.match_time_left
	var sum_frozen := is_equal_approx(t_before, t_after)
	var sum_ok := sum_paused and sum_mode_ok and top_badge_vis and sum_frozen
	print("CHECK_PAUSED_SUMMARY: paused=%s when_paused_mode=%s top_badge=%s timer_frozen=%s | %s" % [
		str(sum_paused), str(sum_mode_ok), str(top_badge_vis), str(sum_frozen), "PASS" if sum_ok else "FAIL"
	])
	all_ok = all_ok and sum_ok

	var img_b := get_viewport().get_texture().get_image()
	if img_b != null:
		img_b.save_png(OUT_DIR + "46b_battle_paused_summary.png")
		print("SAVED: ", OUT_DIR + "46b_battle_paused_summary.png")

	sum_popup.close_popup()
	await _tick(4)
	var unpaused_after_sum := not get_tree().paused
	print("CHECK_UNPAUSE_SUMMARY: unpaused=%s | %s" % [str(unpaused_after_sum), "PASS" if unpaused_after_sum else "FAIL"])
	all_ok = all_ok and unpaused_after_sum

	# 3. Paused Battle Bag ([B] -> BALLS pocket with live CATCH % and ZERO "Orb" text!)
	var bag_popup := arena.open_battle_bag(1)
	await _tick(6)
	var bag_paused := get_tree().paused
	var bag_mode_ok := is_instance_valid(bag_popup) and bag_popup.process_mode == Node.PROCESS_MODE_WHEN_PAUSED
	var bag_terminology_ok := (BagPopup.POCKETS[1] == "BALLS") and (str(BagPopup.POCKET_META[1]["title"]) == "POKÉBALLS")
	var bag_t0 := arena.pb_engine.match_time_left
	await _tick(8)
	var bag_t1 := arena.pb_engine.match_time_left
	var bag_frozen := is_equal_approx(bag_t0, bag_t1)
	var bag_ok := bag_paused and bag_mode_ok and bag_terminology_ok and bag_frozen
	print("CHECK_PAUSED_BAG_BALLS: paused=%s when_paused_mode=%s balls_label=%s timer_frozen=%s | %s" % [
		str(bag_paused), str(bag_mode_ok), str(bag_terminology_ok), str(bag_frozen), "PASS" if bag_ok else "FAIL"
	])
	all_ok = all_ok and bag_ok

	var img_c := get_viewport().get_texture().get_image()
	if img_c != null:
		img_c.save_png(OUT_DIR + "46c_battle_paused_bag_balls.png")
		print("SAVED: ", OUT_DIR + "46c_battle_paused_bag_balls.png")

	bag_popup.close_popup()
	await _tick(4)
	var unpaused_after_bag := not get_tree().paused
	all_ok = all_ok and unpaused_after_bag

	arena.queue_free()
	await _tick(4)

	# 4. Trainer 2v2 battle check: Ball button hidden & Q target switch updates effectiveness badges live!
	var e1 := GameState.create_starter_instance("cycylo", 8)
	var e2 := GameState.create_starter_instance("finnyx", 8)
	GameState.pending_battle_context = {
		"mode": "trainer",
		"trainer_id": "qa_2v2_eff_check",
		"trainer_name": "Scout Twins",
		"is_doubles": true,
		"battle_format": "doubles_2v2",
		"habitat_id": "cycad_trail",
		"party_roster": [e1, e2],
	}
	var arena2 := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena2)
	await _tick(8)
	var trainer_hides_ball := is_instance_valid(arena2._catch_btn) and not arena2._catch_btn.visible
	var t0_ember := arena2.battle_hud.get_move_effectiveness_badge_text(0) # Ember vs Cycylo (Grass) -> 2x SUPER
	arena2.pb_engine.cycle_enemy_target()
	await _tick(3)
	var t1_ember := arena2.battle_hud.get_move_effectiveness_badge_text(0) # Ember vs Finnyx (Water) -> 0.5x RES
	var target_switch_ok := t0_ember.contains("2x SUPER") and t1_ember.contains("0.5x RES")
	print("CHECK_TRAINER_2V2: ball_hidden=%s target0=%s target1=%s | %s" % [
		str(trainer_hides_ball), t0_ember, t1_ember, "PASS" if (trainer_hides_ball and target_switch_ok) else "FAIL"
	])
	all_ok = all_ok and trainer_hides_ball and target_switch_ok

	arena2.queue_free()
	await _tick(4)
	var clean_exit := not get_tree().paused
	all_ok = all_ok and clean_exit

	print("ALL_BATTLE_USABILITY_UPGRADES_OK=", all_ok)
	get_tree().quit(0 if all_ok else 1)
