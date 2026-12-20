extends Node

## Visual Verification Capture:
##  - 10a_capture_and_paleodex_entry.png (Live HD-2D battle + Paleodex New Entry Card on first-time capture)
##  - 10b_evolution_and_levelup.png      (Warm Glowing Amber Nebula EvolutionScreen + Stat-Gain readout)

const OUT_10A: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/10a_capture_and_paleodex_entry.png"
const OUT_10B: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/10b_evolution_and_levelup.png"


func _ready() -> void:
	call_deferred("_run_captures")


func _tick(n: int = 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run_captures() -> void:
	if GameState != null:
		GameState.story_flags["battle_tutorial_complete"] = true
		GameState.story_flags["battle_tutorial_completed"] = true
		GameState.paleodex.erase("trilobug")
		GameState.bag["amber_orb"] = 10
		var p0 := GameState.create_creature("kindlony", 15)
		p0["exp"] = maxi(0, GameState.get_exp_for_next_level(15) - 5)
		GameState.party = [p0]
		GameState.party_changed.emit()
		GameState.current_habitat_id = "route_1"
		GameState.pending_battle_context = {
			"mode": "wild",
			"simulated": false,
			"habitat_id": "route_1",
			"species_id": "trilobug",
			"level": 9,
		}
	if TrainerSettings != null:
		TrainerSettings.battle_tutorial_prompts = false
	if WeatherManager != null:
		WeatherManager.set_weather("clear", true)

	# 10a: Live HD-2D Battle backdrop + PaleodexNewEntryUI registration card
	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	await _tick(12)

	var caught_sample := GameState.create_creature("trilobug", 9)
	var dex_ui := (load("res://ui/PaleodexNewEntryUI.tscn") as PackedScene).instantiate() as PaleodexNewEntryUI
	dex_ui.configure(caught_sample, "party", true)
	add_child(dex_ui)
	await _tick(8)
	await RenderingServer.frame_post_draw
	var img_a := get_viewport().get_texture().get_image()
	if img_a != null:
		img_a.save_png(OUT_10A)
		print("SAVED_10A: %s (%dx%d)" % [OUT_10A, img_a.get_width(), img_a.get_height()])
	dex_ui.queue_free()
	await _tick(3)

	# 10b: Warm Glowing Amber Nebula EvolutionScreen + Stat-Gain completion card
	var exp_res := GameState.award_party_exp(0, 140, false)
	var evo := (load("res://ui/EvolutionScreen.tscn") as PackedScene).instantiate() as EvolutionPopup
	evo.fast_mode = true
	evo.setup(0, "kindlony", "pyrodon", true, false)
	add_child(evo)
	await _tick(10)
	await RenderingServer.frame_post_draw
	var img_b := get_viewport().get_texture().get_image()
	if img_b != null:
		img_b.save_png(OUT_10B)
		print("SAVED_10B: %s (%dx%d) lv_gains=%s" % [OUT_10B, img_b.get_width(), img_b.get_height(), str(exp_res.get("stat_gains", {}))])
	evo.queue_free()
	arena.queue_free()
	get_tree().quit(0)
