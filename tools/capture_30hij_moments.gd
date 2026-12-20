extends Node

## Visual Verification Capture Tool for Canonical Poké Balls, Starter Showcase & Evolution Overhaul.
## Saves crisp HD-2D screenshots (1152x720) into _visual_check/:
##   - 30h_starter_showcase_overhaul.png   (StarterShowcaseUI in Lab — 0 HUD bleed, stone pedestal, Poké Ball tray)
##   - 30i_wild_catch_canonical_balls.png  (Wild catch — canonical balls, hidden target, stacked banner above bar)
##   - 30j_evolution_ceremony_overhaul.png (Evolution ceremony reveal — carved-basalt card, 2-row stats, reward badges)
##   - 30j_evolution_morph_silhouette.png  (Bonus check: pure-white + amber-rim silhouette morph pose)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

	# ------------------------------------------------------------------
	# 1. Capture 30h_starter_showcase_overhaul.png
	# ------------------------------------------------------------------
	GameState.set_flag(StoryFlags.STARTER_CHOSEN, false, false)
	var lab := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as ValenciusLabInterior
	add_child(lab)
	for _f in range(6):
		await get_tree().process_frame
	lab.open_starter_selection("kindlony", lab.player)
	for _f in range(10):
		await get_tree().process_frame
	var img_h := get_viewport().get_texture().get_image()
	img_h.save_png("%s/30h_starter_showcase_overhaul.png" % OUT_DIR)
	print("[CAPTURE] Saved 30h_starter_showcase_overhaul.png (%dx%d)" % [img_h.get_width(), img_h.get_height()])
	lab.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ------------------------------------------------------------------
	# 2. Capture 30i_wild_catch_canonical_balls.png
	# ------------------------------------------------------------------
	GameState.clear_weather()
	GameState.active_battle_overworld_weather = "clear"
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)
	GameState.party = [GameState.create_creature("kindlony", 12)]
	GameState.bag["amber_orb"] = 8
	GameState.bag["great_orb"] = 4
	GameState.bag["ultra_orb"] = 2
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
	for _f in range(8):
		await get_tree().process_frame
	if is_instance_valid(arena._toast_panel):
		arena._toast_panel.visible = false
	if is_instance_valid(arena.battle_hud):
		arena.battle_hud.toggle_orb_wheel(1)
		arena.battle_hud.set_capture_sequence_active(true)

	# Hide wild target via exact absorption hook so creature is 100% inside the ball
	arena._set_wild_target_absorbed_hidden(true)

	var target_screen := Vector2(262.0, 128.0)
	if is_instance_valid(arena.hd2d_stage) and is_instance_valid(arena.pb_engine):
		var ef_tgt := arena.pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(ef_tgt):
			target_screen = arena.hd2d_stage.project_fighter_screen_pos(ef_tgt.arena_pos_xz, 0.85)
			target_screen.x = clampf(target_screen.x, 120.0, 326.0)
			target_screen.y = clampf(target_screen.y, 74.0, 134.0)

	var seq := CaptureSequence.new()
	seq.configure("great_orb", "amberglow", true, 3, Vector2(74.0, 174.0), target_screen, false, false, false)
	seq._showcase_frozen = true
	arena.add_child(seq)
	await get_tree().process_frame
	seq.set_showcase_wobble_pose(target_screen, 0.24, "Great Ball shook 3 times... Gotcha! Amberglow was caught!")
	for _f in range(4):
		await get_tree().process_frame
	var img_i := get_viewport().get_texture().get_image()
	img_i.save_png("%s/30i_wild_catch_canonical_balls.png" % OUT_DIR)
	print("[CAPTURE] Saved 30i_wild_catch_canonical_balls.png (%dx%d)" % [img_i.get_width(), img_i.get_height()])
	arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ------------------------------------------------------------------
	# 3. Capture 30j_evolution_morph_silhouette.png & 30j_evolution_ceremony_overhaul.png
	# ------------------------------------------------------------------
	GameState.party = [GameState.create_creature("kindlony", 18)]
	var evo_plan := EvolutionManager.evaluate_party_evolution(0)
	var cut := EvolutionManager.launch_evolution_cutscene(self, evo_plan, null, false)
	await get_tree().process_frame
	cut.set_showcase_morph_state(0.62)
	for _f in range(3):
		await get_tree().process_frame
	var img_morph := get_viewport().get_texture().get_image()
	img_morph.save_png("%s/30j_evolution_morph_silhouette.png" % OUT_DIR)
	print("[CAPTURE] Saved 30j_evolution_morph_silhouette.png (%dx%d)" % [img_morph.get_width(), img_morph.get_height()])

	cut.set_showcase_reveal_state()
	for _f in range(4):
		await get_tree().process_frame
	var img_j := get_viewport().get_texture().get_image()
	img_j.save_png("%s/30j_evolution_ceremony_overhaul.png" % OUT_DIR)
	print("[CAPTURE] Saved 30j_evolution_ceremony_overhaul.png (%dx%d)" % [img_j.get_width(), img_j.get_height()])
	cut.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
