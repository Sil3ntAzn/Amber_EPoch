extends Node

const OUT_DIR := "res://_visual_check"


func _ready() -> void:
	call_deferred("_run")


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var abs_p := ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
	img.save_png(abs_p)
	print("[CAPTURE_29] Saved ", abs_p, " (", img.get_width(), "x", img.get_height(), ")")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var battle_sc := load("res://scenes/arena_battle.tscn") as PackedScene

	# ------------------------------------------------------------------
	# 1. 29a_1v3_unified_triad_boss.png
	#    Unified Apex Fossil Triad Colossal Chimera + [Q] LOCK reticle on Center Core
	#    + Shattered/Cracked Left Head (0% HP) + Unclipped Flamethrower on 2.5s cooldown
	#    + Grounded Carved Basalt Stone Braziers (zero bare grass flames!)
	# ------------------------------------------------------------------
	var lead_a: Dictionary = GameState.create_creature("pyrodon", 45)
	lead_a["moves"] = ["flamethrower", "flame_charge", "quick_attack", "dragon_pulse"]
	var bench_a: Dictionary = GameState.create_creature("finnyx", 38)
	GameState.party = [lead_a, bench_a]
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
	var a_trio := battle_sc.instantiate() as ArenaBattleScene
	a_trio.blackout_perform_scene_change = false
	add_child(a_trio)
	await _tick(14)

	# Shatter Left Head (slot 0) to showcase cracked/dimmed head on unified body,
	# lock Center Core (slot 1), and put Flamethrower on a live 2.5s cooldown!
	a_trio.enemy_battlers[0].take_damage(9999)
	a_trio.enemy_battlers[1].take_damage(int(round(a_trio.enemy_battlers[1].max_hp * 0.28)))
	a_trio.enemy_battlers[2].take_damage(int(round(a_trio.enemy_battlers[2].max_hp * 0.14)))
	await get_tree().create_timer(1.35).timeout
	a_trio.pb_engine.targeted_enemy_slot = 1
	a_trio.player_battler._move_cooldowns["flamethrower"] = 2.5
	a_trio.player_battler._move_cooldown_max["flamethrower"] = 4.5
	a_trio.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	a_trio.battle_hud.set_moves_collapsed(false, true)
	a_trio.battle_hud.refresh_type_effectiveness_badges()
	a_trio.battle_hud.refresh_move_buttons()
	if is_instance_valid(a_trio._hud_plates_canvas):
		a_trio._hud_plates_canvas.queue_redraw()
	await _tick(14)
	await _save_shot("29a_1v3_unified_triad_boss.png")

	a_trio.queue_free()
	await _tick(4)

	# ------------------------------------------------------------------
	# 2. 29b_2v2_hud_dual_types.png
	#    2v2 Outdoor Battle with TRILOBUG displaying BOTH BUG + ROCK,
	#    unclipped Flame Charge & Quick Attack with non-overlapping 2x/0.5x badges,
	#    softened outdoor cobble floor, and zero bare grass flames!
	# ------------------------------------------------------------------
	var lead_b: Dictionary = GameState.create_creature("kindlony", 16)
	lead_b["moves"] = ["ember", "flame_charge", "quick_attack", "flamethrower"]
	var partner_b: Dictionary = GameState.create_creature("finnyx", 15)
	partner_b["moves"] = ["water_gun", "aqua_jet", "quick_attack", "protect"]
	var bench_b: Dictionary = GameState.create_creature("cycylo", 14)
	GameState.party = [lead_b, partner_b, bench_b]
	GameState.party_changed.emit()

	GameState.pending_battle_context = {
		"mode": "trainer",
		"battle_format": BattleConfig.BattleFormat.DOUBLES_2V2,
		"trainer_id": "route1_scout_duo",
		"trainer_name": "Scout Twins",
		"zone_id": "route_1",
		"habitat": "forest",
		"arena_theme": "meadow_clearing",
		"lighting_preset": "DAYLIGHT_MORNING",
		"show_spectators": false,
		"arena_mode": "natural",
		"party_roster": [GameState.create_creature("trilobug", 14), GameState.create_creature("tricerock", 14)],
	}
	var a_2v2 := battle_sc.instantiate() as ArenaBattleScene
	a_2v2.blackout_perform_scene_change = false
	add_child(a_2v2)
	await _tick(16)

	a_2v2.pb_engine.focused_player_slot = 0
	a_2v2.pb_engine.targeted_enemy_slot = 0
	a_2v2.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	a_2v2.battle_hud.set_moves_collapsed(false, true)
	a_2v2.player_battler._move_cooldowns["flamethrower"] = 3.2
	a_2v2.player_battler._move_cooldown_max["flamethrower"] = 5.0
	a_2v2.battle_hud.refresh_type_effectiveness_badges()
	a_2v2.battle_hud.refresh_move_buttons()
	if is_instance_valid(a_2v2._hud_plates_canvas):
		a_2v2._hud_plates_canvas.queue_redraw()
	await _tick(12)
	await _save_shot("29b_2v2_hud_dual_types.png")

	a_2v2.queue_free()
	await _tick(2)
	get_tree().quit(0)
