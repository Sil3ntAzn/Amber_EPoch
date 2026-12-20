extends Node

## Visual Verification Capture Tool for the Full 23 Canonical Poké Ball System.
## Saves crisp 1152x720 screenshot to:
##   D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\30k_special_pokeballs_showcase.png
##
## Showcases:
##   - Top-left Battle HUD party pips rendering distinct official caught_ball_id sprites
##     (Poké Ball, Dive Ball, Luxury Ball, Dusk Ball).
##   - Expanded 2-row Carved-Basalt Battle Orb Selector displaying 14 official PokeAPI ball sprites
##     (Poké, Great, Ultra, Master, Premier, Quick, Dusk / Timer, Net, Dive, Luxury, Dream, Beast, Love).
##   - Active Dusk Ball wild catch with actual official Dusk Ball sprite, purple shadow arc trail,
##     rising dark-purple & shadow-emerald Dusk wisps, wild target 100% absorbed inside the ball,
##     and narration banner cleanly stacked above the expanded selector.

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/30k_special_pokeballs_showcase.png"


func _ready() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

	GameState.clear_weather()
	GameState.active_battle_overworld_weather = "clear"
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	# Party caught in 4 distinct canonical balls so Battle HUD remaining-party pips show real sprites!
	var m1 := GameState.create_creature("kindlony", 14)
	m1["caught_ball_id"] = "poke_ball"
	var m2 := GameState.create_creature("finnyx", 13)
	m2["caught_ball_id"] = "dive_ball"
	var m3 := GameState.create_creature("cycylo", 13)
	m3["caught_ball_id"] = "luxury_ball"
	var m4 := GameState.create_creature("amberglow", 12)
	m4["caught_ball_id"] = "dusk_ball"
	GameState.party = [m1, m2, m3, m4]

	# Populate bag with 14 iconic balls across Core, Situational & Apricorn tiers!
	GameState.bag = {
		"poke_ball": 10,
		"great_ball": 6,
		"ultra_ball": 4,
		"master_ball": 1,
		"premier_ball": 3,
		"quick_ball": 5,
		"dusk_ball": 4,
		"timer_ball": 3,
		"net_ball": 3,
		"dive_ball": 3,
		"luxury_ball": 2,
		"dream_ball": 2,
		"beast_ball": 2,
		"love_ball": 2,
	}

	var wild_enc := GameState.create_creature("amberglow", 12)
	GameState.pending_battle_context = {
		"mode": "wild",
		"habitat_id": "amber_spine_pass",
		"zone_id": "amber_spine_pass",
		"is_cave": true,
		"encounter": wild_enc,
		"enemy_species_id": "amberglow",
		"enemy_level": 12,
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

	# Hide wild target cleanly inside the Dusk Ball!
	arena._set_wild_target_absorbed_hidden(true)

	var target_screen := Vector2(262.0, 118.0)
	if is_instance_valid(arena.hd2d_stage) and is_instance_valid(arena.pb_engine):
		var ef_tgt := arena.pb_engine.get_targeted_enemy_fighter()
		if is_instance_valid(ef_tgt):
			target_screen = arena.hd2d_stage.project_fighter_screen_pos(ef_tgt.arena_pos_xz, 0.85)
			target_screen.x = clampf(target_screen.x, 120.0, 326.0)
			target_screen.y = clampf(target_screen.y, 70.0, 122.0)

	var seq := CaptureSequence.new()
	seq.configure("dusk_ball", "amberglow", true, 3, Vector2(78.0, 152.0), target_screen, false, false, false)
	seq._showcase_frozen = true
	arena.add_child(seq)
	await get_tree().process_frame
	seq.set_showcase_wobble_pose(target_screen, 0.20, "Dusk Ball shook 3 times... Gotcha! Amberglow was caught!")
	for _f in range(4):
		await get_tree().process_frame

	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT_PATH)
	print("[CAPTURE] Saved 30k_special_pokeballs_showcase.png (%dx%d)" % [img.get_width(), img.get_height()])
	arena.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)
