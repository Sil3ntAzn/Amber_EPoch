extends Node

const OUT_PATH := "res://_visual_check/22_anomaly_variants_showcase.png"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.reset_for_new_game(false)
	GameState.trainer_style = "scout_a"
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.world_time_hours = 18.5
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(18.5, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	if TrainerSettings != null:
		TrainerSettings.set_start_in_manual(true, false)
		TrainerSettings.battle_tutorial_prompts = false

	var lead: Dictionary = GameState.create_creature("pyrodon", 72)
	lead["moves"] = ["ember", "quick_attack", "flame_charge", "protect"]
	var p2: Dictionary = GameState.create_creature("tidalyx", 70)
	var p3: Dictionary = GameState.create_creature("verdalo", 70)
	GameState.party = [lead, p2, p3]

	# Launch Act III / Post-Game Secret Vault Eclipse Anomaly Boss (1v1 capturable!)
	var ctx := WorldProgression.build_anomaly_battle_context("eclipse_ignisaur", "volcanic_cavern")
	ctx["lighting_preset"] = "TWILIGHT_DUSK"
	ctx["overworld_weather"] = "clear"
	GameState.pending_battle_context = ctx

	var packed := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := packed.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	get_tree().root.add_child(arena)

	# Let 3D Eclipse Aura GPUParticles3D emit & settle while Aura Reader Visor is at full opacity!
	for _i in range(36):
		await get_tree().process_frame
	if arena.pb_engine != null and arena.pb_engine.control_mode != PBRankedArenaEngine.ControlMode.MANUAL:
		arena.pb_engine.toggle_control_mode()
		for _j in range(4):
			await get_tree().process_frame

	# Ensure the Aura Reader alert visor is at peak clarity for the showcase frame
	var aura_st := arena.get_active_aura_reader_state()
	var e_rigs: Array[BattleFighterNode] = arena.hd2d_stage.get_fighter_rigs(false, 1) if arena.hd2d_stage != null else []
	var enemy_node: BattleFighterNode = e_rigs[0] if not e_rigs.is_empty() else null
	var has_aura: bool = enemy_node.has_active_anomaly_aura() if is_instance_valid(enemy_node) else false
	print("[22_ANOMALY] variant=%s aura_reader_active=%s alert='%s' aura_particles=%s boss_moves=%s" % [
		arena.enemy_battler.anomaly_variant,
		str(aura_st.get("active", false)),
		str(aura_st.get("text", "")),
		str(has_aura),
		str(arena.enemy_battler.moves),
	])

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var abs_out := ProjectSettings.globalize_path(OUT_PATH)
	img.save_png(abs_out)
	print("[22_ANOMALY] Saved %s (%dx%d)" % [abs_out, img.get_width(), img.get_height()])

	arena.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
