extends Node

## GPU Visual Verification & State-Isolation Capture: Phase 2 Endgame & Side Modes (44a-44c)
## Saves to D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/:
##   - 44a_battle_dojo.png   (Battle Dojo Console + Live Dojo Sparring HUD side-by-side)
##   - 44b_battle_tower.png  (Battle Tower Sudden Death Floor 4 / Streak 3 live BattleHUD)
##   - 44c_catch_evolve.png  (Catch & Evolve Knockout Bracket + Live Semifinals bout side-by-side)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"
const BattleDojoConsoleScript := preload("res://ui/battle_dojo_console.gd")
const TournamentBracketPopupScript := preload("res://ui/tournament_bracket_popup.gd")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_captures")


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _stitch_side_by_side(img_l: Image, img_r: Image) -> Image:
	if img_l.get_format() != Image.FORMAT_RGBA8:
		img_l.convert(Image.FORMAT_RGBA8)
	if img_r.get_format() != Image.FORMAT_RGBA8:
		img_r.convert(Image.FORMAT_RGBA8)
	var w := img_l.get_width() + img_r.get_width() + 8
	var h := maxi(img_l.get_height(), img_r.get_height())
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color("#121016"))
	out.blit_rect(img_l, Rect2i(Vector2i.ZERO, img_l.get_size()), Vector2i(0, 0))
	out.blit_rect(img_r, Rect2i(Vector2i.ZERO, img_r.get_size()), Vector2i(img_l.get_width() + 8, 0))
	for py in range(h):
		for dx in range(3, 5):
			out.set_pixel(img_l.get_width() + dx, py, Color("#C89B4B"))
	return out


func _party_signature() -> String:
	var parts: Array[String] = []
	for m in GameState.party:
		parts.append("%s:%d:%d:%s" % [str(m.get("species_id", "")), int(m.get("level", 1)), int(m.get("hp", 0)), str(m.get("status", ""))])
	return "|".join(parts)


func _run_captures() -> void:
	var win := get_window()
	if win != null:
		win.size = Vector2i(1152, 720)
	await _wait_frames(4)

	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: int = int(bv.get("error_count", 1))
	print("[CAPTURE 44] BootValidator: %d errors (%d checks)" % [bv_errs, int(bv.get("checks_run", 0))])

	# Baseline trainer state
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.player_starter_id = "kindlony"
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_a"
	GameState.wallet = 4200
	GameState.battle_points = 85
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_mirei"]
	GameState.active_weather = GameState.Weather.NONE
	GameState.active_terrain = GameState.Terrain.NONE

	var p0 := GameState.create_creature("kindlony", 12, "adamant")
	p0["hp"] = int(p0["max_hp"])
	p0["status"] = ""
	var p1 := GameState.create_creature("finnyx", 11, "modest")
	p1["hp"] = int(p1["max_hp"]) - 4
	p1["status"] = ""
	var p2 := GameState.create_creature("cycylo", 10, "impish")
	p2["hp"] = int(p2["max_hp"])
	p2["status"] = ""
	GameState.party = [p0, p1, p2]
	var orig_sig := _party_signature()
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene

	# =========================================================================
	# 1. BATTLE DOJO (44a): Console (Move Splicing + Drills) & Live Dojo Bout + State Isolation
	# =========================================================================
	var dojo_console: CanvasLayer = BattleDojoConsoleScript.new() as CanvasLayer
	add_child(dojo_console)
	dojo_console.call("select_tab", 0, false) # EV / EXP Drills tab
	await _wait_frames(8)
	await RenderingServer.frame_post_draw
	var img_dojo_ui := get_viewport().get_texture().get_image()
	dojo_console.queue_free()
	await _wait_frames(3)

	var dojo_mgr := BattleDojo.new()
	add_child(dojo_mgr)
	var dojo_ctx := dojo_mgr.build_training_bout_context("ev_atk", "singles_1v1")
	dojo_mgr.queue_free()
	GameState.pending_battle_context = dojo_ctx
	var dojo_arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(dojo_arena)
	await _wait_frames(12)
	# Simulate damage & burn during Dojo training bout to prove zero vitals leak on exit!
	GameState.party[0]["hp"] = 5
	GameState.party[0]["status"] = "brn"
	GameState.active_weather = GameState.Weather.SUN
	var dojo_banner := dojo_arena.battle_hud.get_side_mode_banner_text()
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_dojo_battle := get_viewport().get_texture().get_image()
	dojo_arena.queue_free()
	await _wait_frames(4)
	var dojo_isolated := (_party_signature() == orig_sig) and (GameState.active_weather == GameState.Weather.NONE)
	var stitched_dojo := _stitch_side_by_side(img_dojo_ui, img_dojo_battle)
	stitched_dojo.save_png("%s/44a_battle_dojo.png" % OUT_DIR)
	print("[CAPTURE 44] Saved 44a_battle_dojo.png banner='%s' isolated=%s" % [dojo_banner, str(dojo_isolated)])

	# =========================================================================
	# 2. BATTLE TOWER SUDDEN DEATH (44b): Streak 3 / Floor 4 Live HUD + State Isolation
	# =========================================================================
	var btm := BattleTowerManager.new()
	add_child(btm)
	btm.start_sudden_death_run([], false, "singles_1v1")
	for _r in range(3):
		btm.prepare_next_round_context()
		btm.on_round_won(false)
	var tower_ctx := btm.prepare_next_round_context()
	GameState.pending_battle_context = tower_ctx
	var tower_arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(tower_arena)
	await _wait_frames(12)
	# Show active cooldown sweep on slot 0 and slight battle damage for live HUD clarity
	if is_instance_valid(tower_arena.player_battler) and not tower_arena.player_battler.moves.is_empty():
		var mv0 := tower_arena.player_battler.moves[0]
		tower_arena.player_battler.start_move_cooldown(mv0)
		tower_arena.battle_hud.refresh_move_buttons()
	var tower_banner := tower_arena.battle_hud.get_side_mode_banner_text()
	await _wait_frames(8)
	await RenderingServer.frame_post_draw
	var img_tower := get_viewport().get_texture().get_image()
	img_tower.save_png("%s/44b_battle_tower.png" % OUT_DIR)
	tower_arena.queue_free()
	await _wait_frames(3)
	btm.end_tower_run("qa_exit", false)
	var tower_isolated := (_party_signature() == orig_sig) and (not GameState.is_tower_run_active)
	print("[CAPTURE 44] Saved 44b_battle_tower.png banner='%s' isolated=%s" % [tower_banner, str(tower_isolated)])

	# =========================================================================
	# 3. CATCH & EVOLVE TOURNAMENT (44c): Semifinals Bracket + Live Bout + State Isolation
	# =========================================================================
	btm.start_catch_and_evolve_tournament("singles_1v1", false)
	# Advance past Quarterfinals -> Semifinals (lead evolves + opponent caught!)
	btm.advance_warden_tournament_round(true, false)
	var bracket_ui: CanvasLayer = TournamentBracketPopupScript.new() as CanvasLayer
	bracket_ui.set("tower_manager", btm)
	add_child(bracket_ui)
	await _wait_frames(8)
	await RenderingServer.frame_post_draw
	var img_bracket := get_viewport().get_texture().get_image()
	bracket_ui.queue_free()
	await _wait_frames(3)

	var ce_ctx := btm.prepare_warden_tournament_round()
	GameState.pending_battle_context = ce_ctx
	var ce_arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(ce_arena)
	await _wait_frames(12)
	var ce_banner := ce_arena.battle_hud.get_side_mode_banner_text()
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var img_ce_battle := get_viewport().get_texture().get_image()
	ce_arena.queue_free()
	await _wait_frames(3)
	btm.abort_warden_tournament(false)
	btm.queue_free()
	await _wait_frames(2)
	var ce_isolated := (_party_signature() == orig_sig) and (not GameState.is_tower_run_active)

	var stitched_ce := _stitch_side_by_side(img_bracket, img_ce_battle)
	stitched_ce.save_png("%s/44c_catch_evolve.png" % OUT_DIR)
	print("[CAPTURE 44] Saved 44c_catch_evolve.png banner='%s' isolated=%s" % [ce_banner, str(ce_isolated)])

	var all_ok := (bv_errs == 0) and dojo_isolated and tower_isolated and ce_isolated and (not dojo_banner.is_empty()) and (not tower_banner.is_empty()) and (not ce_banner.is_empty())
	print("[CAPTURE 44] ALL PHASE 2 CHECKS PASSED=%s" % str(all_ok))
	get_tree().quit(0 if all_ok else 1)
