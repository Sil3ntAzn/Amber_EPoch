extends Node

## Visual Verification Capture Tool for Phase 1: Starter Showcase, Capture, and Evolution.
## Saves 3 crisp HD-2D screenshots (1152x720) into _visual_check/:
##   - 26a_starter_showcase.png   (StarterShowcaseUI open in Professor's Lab)
##   - 26b_capture_sequence.png   (Capture Orb throw / 3-shake catch sequence in BattleArena)
##   - 26c_evolution_cutscene.png (EvolutionCutscene revealing Kindlony -> Pyrodon)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	# ------------------------------------------------------------------
	# 1. Capture 26a_starter_showcase.png (Lab + StarterShowcaseUI open!)
	# ------------------------------------------------------------------
	GameState.set_flag(StoryFlags.STARTER_CHOSEN, false, false)
	var lab := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as ValenciusLabInterior
	add_child(lab)
	for _f in range(6):
		await get_tree().process_frame
	lab.open_starter_selection("kindlony", lab.player)
	for _f in range(8):
		await get_tree().process_frame
	var img_a := get_viewport().get_texture().get_image()
	img_a.save_png("%s/26a_starter_showcase.png" % OUT_DIR)
	print("[CAPTURE] Saved 26a_starter_showcase.png (%dx%d)" % [img_a.get_width(), img_a.get_height()])
	lab.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ------------------------------------------------------------------
	# 2. Capture 26b_capture_sequence.png (BattleArena + 3-Shake CaptureSequence!)
	# ------------------------------------------------------------------
	GameState.clear_weather()
	GameState.active_battle_overworld_weather = "clear"
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	GameState.party = [GameState.create_creature("kindlony", 12)]
	GameState.bag["amber_orb"] = 8
	GameState.bag["great_orb"] = 4
	GameState.bag["quick_orb"] = 2
	GameState.bag["heavy_orb"] = 2
	var wild_enc := GameState.create_creature("amberglow", 10)
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "cycad_trail",
		"zone_id": "route_1",
		"encounter": wild_enc,
		"enemy_species_id": "amberglow",
		"enemy_level": 10,
	}
	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	add_child(arena)
	for _f in range(6):
		await get_tree().process_frame
	if is_instance_valid(arena._toast_panel):
		arena._toast_panel.visible = false
	if is_instance_valid(arena.battle_hud):
		arena.battle_hud.toggle_orb_wheel(1)

	# Mount CaptureSequence directly at dramatic 3rd-shake golden starburst moment!
	var seq := CaptureSequence.new()
	seq.configure("great_orb", "amberglow", true, 3, Vector2(74.0, 174.0), Vector2(262.0, 126.0), false, false, false)
	seq._showcase_frozen = true
	arena.add_child(seq)
	await get_tree().process_frame
	seq.set_showcase_wobble_pose(Vector2(262.0, 140.0), 0.28, "Great Orb shook 3 times... Gotcha! Amberglow was caught!")
	if is_instance_valid(arena.hd2d_stage) and not arena.hd2d_stage.enemy_fighters.is_empty():
		arena.hd2d_stage.enemy_fighters[0].visible = false
	for _f in range(3):
		await get_tree().process_frame
	var img_b := get_viewport().get_texture().get_image()
	img_b.save_png("%s/26b_capture_sequence.png" % OUT_DIR)
	print("[CAPTURE] Saved 26b_capture_sequence.png (%dx%d)" % [img_b.get_width(), img_b.get_height()])
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ------------------------------------------------------------------
	# 3. Capture 26c_evolution_cutscene.png (Kindlony -> Pyrodon reveal!)
	# ------------------------------------------------------------------
	GameState.party = [GameState.create_creature("kindlony", 18)]
	var evo_plan := EvolutionManager.evaluate_party_evolution(0)
	var cut := EvolutionManager.launch_evolution_cutscene(self, evo_plan, null, false)
	await get_tree().process_frame
	cut.set_showcase_reveal_state()
	for _f in range(4):
		await get_tree().process_frame
	var img_c := get_viewport().get_texture().get_image()
	img_c.save_png("%s/26c_evolution_cutscene.png" % OUT_DIR)
	print("[CAPTURE] Saved 26c_evolution_cutscene.png (%dx%d)" % [img_c.get_width(), img_c.get_height()])
	cut.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
