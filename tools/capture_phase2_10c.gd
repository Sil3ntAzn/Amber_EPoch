extends Node

## Visual Verification Capture: 10c_apex_trial_1_warden_taro.png
## Captures Warden Taro's Apex Trial #1 Boss Battle in the official HD-2D Stadium
## with pixel-art NPC cheering crowd (show_spectators = true) and Ace Pyrodon Primal Awakening!

const OUT_10C: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/10c_apex_trial_1_warden_taro.png"


func _ready() -> void:
	call_deferred("_run_capture")


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	if GameState != null:
		GameState.story_flags["battle_tutorial_complete"] = true
		GameState.story_flags["battle_tutorial_completed"] = true
		var p0 := GameState.create_creature("kindlony", 15)
		p0["moves"] = ["ember", "quick_attack", "flame_charge", "protect"]
		GameState.party = [p0, GameState.create_creature("finnyx", 14)]
		GameState.party_changed.emit()
		GameState.current_habitat_id = "sparkcrag_city"
		GameState.pending_battle_context = {
			"mode": "trainer",
			"trainer_id": "warden_trial_01_taro",
			"trainer_name": "Warden Taro",
			"is_apex_trial": true,
			"trial_id": "trial_01_taro",
			"party_roster": [
				{ "species_id": "pyrodon", "level": 15, "held_item": "sitrus_berry", "is_boss_ace": true },
			],
			"prize_money": 1200,
			"hazard_preset_id": "caldera_vents",
			"habitat_id": "sparkcrag_city",
		}
	if TrainerSettings != null:
		TrainerSettings.battle_tutorial_prompts = false
		TrainerSettings.start_in_manual = true
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)
	await _tick(14)

	arena.pb_engine.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	arena.pb_engine.player_pos = Vector2(-3.2, 0.4)
	arena.pb_engine.enemy_pos = Vector2(3.2, -0.4)
	arena.trigger_enemy_boss_primal_awakening()
	await _tick(16)

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_10C)
		print("SAVED_10C: %s (%dx%d) spectators=%s primal=%s" % [
			OUT_10C, img.get_width(), img.get_height(),
			str(arena.hd2d_stage.show_spectators),
			str(arena.enemy_battler.is_primal_awakened)
		])
	arena.queue_free()
	get_tree().quit(0)
