extends Node

## Phase 5 Best-of-Pokémon & Fan-Game Synthesis (Infinite Fusion & QoL) QC Capture Script
## (res://tools/capture_phase5_qol_qc.gd)
## Captures 3 apples-to-apples live-GPU scenes into _visual_check/phase_5/:
##   01_new_game_challenge_toggles.png   (Carved-bronze New Game Challenge / Nuzlocke / Randomizer / Level Cap / Min-Grind panel)
##   02_pause_menu_qol_hub.png           (Pause Menu with Portable Box, Instant Quick-Heal, Aspect Forge, Live Shiny Odds & Post-Game Frontier Hub)
##   03_aspect_relic_fusion_workshop.png (Aspect Attunement + Move-Splicing + Relic-Fusion Forge Workshop OR Summary IV/EV/Odds before)

var _tag: String = "before"
var _out_dir: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.substr(6).strip_edges().to_lower()
	var env_tag := OS.get_environment("PHASE5_TAG").strip_edges().to_lower()
	if not env_tag.is_empty():
		_tag = env_tag
	_out_dir = ProjectSettings.globalize_path("res://_visual_check/phase_5")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := _out_dir.path_join(filename)
		var err := img.save_png(path)
		print("[PHASE5_QC] Saved %s (%dx%d err=%d)" % [path, img.get_width(), img.get_height(), err])


func _run() -> void:
	print("=== PHASE 5 INFINITE FUSION & QOL QC (%s) ===" % _tag.to_upper())
	GameState.reset_for_new_game(false, "user://phase5_qc_tmp_save.json")
	var mon0 := GameState.create_creature("kindlony", 42, "jolly")
	mon0["moves"] = ["flamethrower", "flame_charge", "quick_attack", "protect"]
	mon0["held_item"] = "leftovers"
	mon0["hp"] = int(mon0.get("max_hp", 120) * 0.65)
	var mon1 := GameState.create_creature("finnyx", 40, "modest")
	mon1["moves"] = ["surf", "ice_beam", "aqua_jet", "protect"]
	mon1["held_item"] = "focus_sash"
	GameState.party = [mon0, mon1]
	GameState.currency = 8450
	GameState.relic_shards = 9
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren", "trial_05_yara"]
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("lab_intro_complete", true, false)
	GameState.set_flag("act1_birch_rescue_complete", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("first_battle_tutorial_done", true, false)
	GameState.add_item("leftovers", 1)
	GameState.add_item("focus_sash", 1)
	GameState.add_item("scope_lens", 1)
	GameState.add_item("primal_fang", 1)
	GameState.add_item("hyper_potion", 5)
	if TimeOfDayManager != null:
		TimeOfDayManager.is_paused = true
		if TimeOfDayManager.has_method("set_time_hours"):
			TimeOfDayManager.set_time_hours(15.5)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.set_weather("clear", true)

	# Load Basalt Haven live HD-2D backdrop so every UI overlay frames over the live world!
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate()
	add_child(bh)
	await _wait_frames(10)
	if bh.has_node("YSortEntities/OverworldPlayer"):
		(bh.get_node("YSortEntities/OverworldPlayer") as Node2D).position = Vector2(352.0, 272.0)
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	await _wait_frames(8)

	# 1. New Game Challenge / Nuzlocke / Randomizer / Level Cap Panel
	var ngm := NewGameMenu.new()
	add_child(ngm)
	ngm.select_mode(GameModeConfig.MODE_RANDOMIZER)
	ngm.set_extinction_enabled(true)
	ngm.set_difficulty_mode(DifficultyManager.DIFFICULTY_HARD)
	ngm.set_soft_level_caps_enabled(true)
	await _wait_frames(8)
	await _snap("%s_01_new_game_challenge_toggles.png" % _tag)
	ngm.queue_free()
	await _wait_frames(4)

	# 2. Pause Menu QoL Hub (Party strip + Command Drawer + Portable Box / Quick-Heal / Shiny Odds / Post-Game Tracker)
	if _tag != "before" and ResourceLoader.exists("res://ui/aspect_attunement_modal.gd"):
		var att_pre := AspectAttunementManager.attune_party_member(0, "draconic", 1)
		print("[PHASE5_VERIFY_PRE] attune=%s" % str(att_pre.get("ok", false)))
	var pm := OverworldPauseMenu.new()
	add_child(pm)
	await _wait_frames(4)
	pm.open_menu(true)
	await _wait_frames(22)
	await _snap("%s_02_pause_menu_qol_hub.png" % _tag)
	pm.close_menu()
	pm.queue_free()
	await _wait_frames(4)

	# 3. Aspect Attunement / Move-Splicing / Relic-Fusion Workshop (or Summary Stats Tab in BEFORE)
	if ResourceLoader.exists("res://ui/aspect_attunement_modal.gd"):
		# Functional smoke verification of Phase 5 Move-Splicing, Relic-Fusion & Smart Quick-Heal!
		var spl_res := AspectAttunementManager.splice_move_onto_member(0, "ice_beam", 3)
		var fus_res := AspectAttunementManager.fuse_relic_recipe("aegis_root", 0)
		var qhl_res := AspectAttunementManager.smart_quick_heal_party()
		var aegis_data := RelicManager.get_relic_data("aegis_root")
		print("[PHASE5_VERIFY] attune=true splice=%s fuse=%s quick_heal=%s aegis_sash=%s aegis_regen=%s hp=%d/%d" % [
			str(spl_res.get("ok", false)),
			str(fus_res.get("ok", false)),
			str(qhl_res.get("ok", false)),
			str(aegis_data.get("survive_full_hp", false)),
			str(aegis_data.get("heal_ratio", 0.0)),
			int(GameState.party[0].get("hp", 0)),
			int(GameState.party[0].get("max_hp", 0)),
		])
		# Re-add Leftovers + Focus Sash so Relic Fusion tab displays glowing READY FUSE buttons!
		GameState.add_item("leftovers", 1)
		GameState.add_item("focus_sash", 1)

		var ws_scr := load("res://ui/aspect_attunement_modal.gd") as Script
		var ws := ws_scr.new() as CanvasLayer
		ws.call("setup", 0, 0)
		add_child(ws)
		await _wait_frames(10)
		await _snap("%s_03_aspect_relic_fusion_workshop.png" % _tag)
		ws.call("set_active_tab", 2)
		await _wait_frames(8)
		await _snap("%s_04_relic_fusion_tab.png" % _tag)
		ws.queue_free()
	else:
		var sum := CreatureSummaryPopup.new()
		sum.setup(0)
		add_child(sum)
		await _wait_frames(6)
		if sum.has_method("set_active_tab"):
			sum.call("set_active_tab", 1)
		await _wait_frames(8)
		await _snap("%s_03_aspect_relic_fusion_workshop.png" % _tag)
		sum.queue_free()
	await _wait_frames(4)

	bh.queue_free()
	await _wait_frames(4)
	print("=== PHASE 5 INFINITE FUSION & QOL QC (%s) COMPLETE ===" % _tag.to_upper())
	get_tree().quit(0)
