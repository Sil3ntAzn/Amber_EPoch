extends Node

## GPU Visual Verification Capture: Rival Vex Route 1 Type-Advantaged Counter Starter Battle
## Saves: D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29h_rival_vex_counter_starter.png (1152x720)
## Verifies:
##  1. Player chooses Kindlony (Fire) -> Route1RivalVexEncounter dynamically sends out Finnyx (Water) at Lv. 7!
##  2. Classic red-and-white Poké Ball remaining-party indicators render cleanly under both Battle HUD HP bars
##  3. Natural Route 1 forest arena (show_spectators = false) with distinct player & Rival Vex trainer sprites

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/29h_rival_vex_counter_starter.png"


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check")
	call_deferred("_run_capture")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_capture() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(3)

	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(14.5, true)
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	# Player chose Kindlony (Fire) -> Rival Vex MUST dynamically send out Finnyx (Water)!
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	if TrainerSettings != null:
		TrainerSettings.set_active_player_style("scout_a", false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.select_starter("kindlony", false)
	var lead := GameState.create_starter_instance("kindlony", 7)
	GameState.party = [lead]

	var vex_enc := Route1RivalVexEncounter.new()
	var ctx := vex_enc.build_battle_context()
	vex_enc.free()
	GameState.pending_battle_context = ctx.duplicate(true)

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _wait_frames(38)

	var enemy_sp := arena.enemy_battler.species_id if is_instance_valid(arena.enemy_battler) else ""
	var player_sp := arena.player_battler.species_id if is_instance_valid(arena.player_battler) else ""
	print("[CAPTURE 29H] Player=%s vs Rival Vex=%s (ctx counter=%s)" % [player_sp, enemy_sp, str(ctx.get("vex_counter_starter", ""))])

	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE 29H] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])

	arena.queue_free()
	await _wait_frames(4)
	get_tree().quit(0)
