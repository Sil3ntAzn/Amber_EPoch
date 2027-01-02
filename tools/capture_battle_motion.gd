extends Node

# Use an isolated user directory when running this integration scene.
var failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1
	return ok

func tick(frames := 3) -> void:
	for i in frames:
		await get_tree().process_frame

func tap(key: Key) -> void:
	for press in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = press
		Input.parse_input_event(event)
		await tick(2)

const OUT := "res://.godot/arenas107/"
const Venue = preload("res://scripts/hd2d/battle_venue.gd")

func capture(id: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	check(frame.save_png(OUT+id+".png")==OK,"capture "+id)

func battle(style: String) -> void:
	TrainerSettings.set_battle_style(style, false)
	TrainerSettings.set_difficulty_mode("STANDARD", false)
	TrainerSettings.set_auto_attacks_enabled(false, false)
	TrainerSettings.set_auto_guard_enabled(false, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.defer_post_battle_popups = true
	GameState.pending_battle_context = {"mode":"wild", "encounter":GameState.create_creature("cycylo", 44)}
	var a := load("res://scenes/arena_battle.tscn").instantiate() as ArenaBattleScene
	a.show_level_up_ui = false
	a.perform_exit_scene_change = false
	a.blackout_perform_scene_change = false
	a.enable_stun_to_catch = false
	add_child(a)
	await tick(8)
	if is_instance_valid(a.classic_turn_controller):
		a.classic_turn_controller.instant_turn_pacing = true

	for frame in 10:
		await tick(15)
		await capture("opening_"+style+"_"+str(frame))
	var stage := a.hd2d_stage
	var baseline := [stage.location_set,stage.active_arena_theme,stage.active_lighting_preset]
	check(is_instance_valid(stage) and stage.classic_turn_based_staging==(style=="turn_based"),style+" mode")
	check(not a.pb_engine.auto_attacks_enabled and not a.pb_engine.auto_guard_enabled,style+" manual")
	var scenes := [baseline,["","meadow_clearing","DAYLIGHT_MORNING"],["skyrail","storm_glass_deck","NIGHT_CITADEL"],["rift_heart","kpg_crater","NIGHT_ECLIPSE"],["caldera","volcanic_cavern","CAVERN_VOLCANIC"]]
	scenes.append_array(Venue.GYMS.slice(1))
	for seat in Venue.League.SEATS:
		var hall: Dictionary = Venue.League.SEATS[seat]
		scenes.append(["league_"+seat,hall.theme,hall.light])
	scenes.append_array([["society_hq","epoch_observatory","NIGHT_CITADEL"],["ultra_megalo","epoch_observatory","NIGHT_ECLIPSE"],["domain_lapras","waterfront_shoreline","DAYLIGHT_MORNING"],["domain_quetzalquaza","epoch_observatory","AFTERNOON_GOLDEN"]])
	var index := 0
	for view in scenes:
		stage.location_set = view[0]
		var crowd := index>=5 and index<18
		stage.set_arena_presentation(crowd, "stadium" if crowd else "natural")
		stage.apply_arena_theme(view[1],view[2])
		await tick(6)
		await capture("%s_%02d_%s"%[style,index,view[0] if view[0] else view[1]])
		index+=1
	var before := a.enemy_battler.hp
	var move_index := 0
	var power := -1
	for i in a.player_battler.moves.size():
		if a.player_battler.moves[i].power > power:
			power = a.player_battler.moves[i].power
			move_index = i
	for attempt in 12:
		if a._battle_over or a.enemy_battler.hp < before:break
		if style == "turn_based" and a.classic_turn_controller.menu_state == ClassicTurnBattleController.MenuState.MAIN:
			await tap(KEY_1)
		await tap((KEY_1 + move_index) as Key)
		for f in 7:
			await tick(5)
			if attempt<3:await capture("action_"+style+"_"+str(attempt*7+f))
	check(a.enemy_battler.hp < before, style + " damage %s -> %s" % [before, a.enemy_battler.hp])
	a.queue_free()
	get_tree().paused = false
	await tick(5)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	for style in ["realtime","turn_based"]:
		GameState.reset_for_new_game(false)
		GameState.add_caught_creature(GameState.create_creature("kindlony",60),false)
		GameState.add_caught_creature(GameState.create_creature("finnyx",55),false)
		await battle(style)
	print("FINISHED battle review failures=",failures)
	if failures == 0 and "towns" in OS.get_cmdline_user_args():
		get_tree().change_scene_to_file("res://tools/capture_dioramas.tscn")
	else:
		get_tree().quit(int(failures>0))
