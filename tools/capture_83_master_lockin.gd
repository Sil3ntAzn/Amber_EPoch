extends Node

## Master Visual Lock-In & Verification Capture Harness (83a – 83e)
## Captures crisp live-rendered GPU frames (strict TEXTURE_FILTER_NEAREST, zero DOF blur):
##   83a_combat_juice_parry_prml.png      — Real-time combat juice: PRML Awakening aura + HUD badge,
##                                          3-ghost Dodge trail, golden Perfect Parry shield-flash,
##                                          and Gold Crit / Amber Super-Effective / Slate Resisted popups
##   83b_extinction_ossuary_memorial.png  — Obsidian Ossuary with crimson-bronze Extinction HUD badge
##                                          and open carved-bronze Memorial Plaques modal (3 fallen dinos)
##   83c_battle_tower_sudden_death.png    — Side-by-side: Live Battle Tower Floor 21 (SUPERBOSS_APEX)
##                                          Sudden Death (+50% DAMAGE banner, crimson pulsing clock,
##                                          volcanic hazard pulse) + Carved-Bronze BP/Relic Shard Streak Modal
##   83d_daily_3x3_grid_beveled.png       — Live Daily 3x3 Mesozoic Grid (notched basalt cells, bronze
##                                          rivets, amber selection frame, Era x Type/Trait intersections,
##                                          solved pixel sprites, streak counter, candidate drawer)
##   83e_trainer_settings_beveled.png     — Side-by-side: Live SettingsUI (frame_bronze_outer.png)
##                                          Audio Sliders tab + Gameplay/Controls tab over Basalt Haven

const OUT_DIR: String = "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"


func _ready() -> void:
	call_deferred("_run_captures")


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _grab_viewport_image() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	if img.get_width() != 1152 or img.get_height() != 720:
		img.resize(1152, 720, Image.INTERPOLATE_NEAREST)
	return img


func _stitch_side_by_side(img_left: Image, img_right: Image) -> Image:
	if img_left.get_format() != Image.FORMAT_RGBA8:
		img_left.convert(Image.FORMAT_RGBA8)
	if img_right.get_format() != Image.FORMAT_RGBA8:
		img_right.convert(Image.FORMAT_RGBA8)
	var w1 := img_left.get_width()
	var h1 := img_left.get_height()
	var w2 := img_right.get_width()
	var h2 := img_right.get_height()
	var divider_w := 6
	var out := Image.create(w1 + divider_w + w2, maxi(h1, h2), false, Image.FORMAT_RGBA8)
	out.fill(Color("#111216"))
	out.blit_rect(img_left, Rect2i(0, 0, w1, h1), Vector2i(0, 0))
	for y in range(out.get_height()):
		out.set_pixel(w1 + 0, y, Color("#1A120A"))
		out.set_pixel(w1 + 1, y, Color("#8C6239"))
		out.set_pixel(w1 + 2, y, Color("#F4A236"))
		out.set_pixel(w1 + 3, y, Color("#F4A236"))
		out.set_pixel(w1 + 4, y, Color("#8C6239"))
		out.set_pixel(w1 + 5, y, Color("#1A120A"))
	out.blit_rect(img_right, Rect2i(0, 0, w2, h2), Vector2i(w1 + divider_w, 0))
	return out


func _run_captures() -> void:
	print("[CAPTURE 83] Starting Master Visual Lock-In Captures (83a - 83e)...")
	var orig_ext := GameState.is_extinction_mode
	var orig_shards := GameState.relic_shards
	var orig_bp := GameState.battle_points

	# Ensure deterministic crisp party for captures
	var p1: Dictionary = GameState.create_creature("pyrodon", 48)
	p1["nickname"] = "Pyrodon"
	p1["display_name"] = "Pyrodon"
	var p2: Dictionary = GameState.create_creature("spinosurge", 46)
	p2["nickname"] = "Spinosurge"
	p2["display_name"] = "Spinosurge"
	var p3: Dictionary = GameState.create_creature("tricerock", 45)
	p3["nickname"] = "Basaltrike"
	p3["display_name"] = "Basaltrike"
	GameState.party = [p1, p2, p3]
	GameState.currency = 14800
	GameState.battle_points = 145
	GameState.relic_shards = 18
	GameState.daily_grid_streak = 4
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)

	# =========================================================================
	# 83a: Combat Juice — PRML Awakening, 3-Ghost Dodge, Perfect Parry & Popups
	# =========================================================================
	GameState.is_extinction_mode = false
	var taro_ace: Dictionary = GameState.create_creature("tricerock", 46)
	taro_ace["display_name"] = "Basaltrike"
	GameState.pending_battle_context = {
		"battle_type": "trial",
		"is_trial_boss": true,
		"trial_id": "trial_01_taro",
		"trainer_name": "Warden Taro",
		"enemy_creature": taro_ace,
		"enemy_party": [taro_ace],
		"enemy_species_id": "tricerock",
		"enemy_level": 46,
		"arena_theme": "ochre_basin",
		"skip_warden_intro": true,
	}
	var battle_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	await _wait_frames(12)

	var pb: PBRankedArenaEngine = arena.get("pb_engine") as PBRankedArenaEngine
	var stage: HD2DBattleStage = arena.get("hd2d_stage") as HD2DBattleStage
	var hud: BattleHUD = arena.get("battle_hud") as BattleHUD
	if pb != null and not pb.player_fighters.is_empty() and not pb.enemy_fighters.is_empty():
		var pf: BattleFighterNode = pb.player_fighters[0]
		var ef: BattleFighterNode = pb.enemy_fighters[0]
		pf.arena_pos_xz = Vector2(-2.1, 0.2)
		ef.arena_pos_xz = Vector2(2.1, -0.1)
		if pf.battler != null:
			pf.battler.primal_charge = 100.0
			arena.call("trigger_primal_awakening")
		if hud != null:
			hud.set_primal_awakened_badge(true, true)
		if stage != null:
			stage.spawn_dodge_afterimage_trail(pf, Vector2(1.0, 0.25), Color("#4CF2FF"), 3)
			stage.spawn_parry_shield_flash(pf.arena_pos_xz, Color("#FFE266"))
			stage.spawn_primal_shockwave(pf.arena_pos_xz, Color("#FFB836"))
		arena.call("_on_pb_perfect_guard", true)
		var toast_a := arena.get("_toast_panel") as Control
		if toast_a != null:
			toast_a.visible = false
		# Trigger color-coded nearest-neighbor floating damage popups right after battle init
		arena.call("_spawn_floating_popup", pf.arena_pos_xz + Vector2(0.0, -0.35), "PERFECT PARRY! -25% CD", Color("#FFE875"), 8, 2.55, "effectiveness")
		arena.call("_spawn_floating_popup", ef.arena_pos_xz + Vector2(-0.30, -0.25), "-248! CRIT", Color("#FFD838"), 10, 2.55, "damage")
		arena.call("_spawn_floating_popup", ef.arena_pos_xz + Vector2(0.50, 0.25), "-164 SUPER!", Color("#FF6428"), 9, 1.55, "damage")
		arena.call("_spawn_floating_popup", pf.arena_pos_xz + Vector2(-0.80, 0.35), "-28 RESIST", Color("#8E9AB0"), 8, 1.45, "damage")
		var hud_cv := arena.get("_hud_plates_canvas") as Control
		if hud_cv != null:
			hud_cv.queue_redraw()
	await _wait_frames(3)
	var img_83a := await _grab_viewport_image()
	img_83a.save_png(OUT_DIR + "83a_combat_juice_parry_prml.png")
	print("[CAPTURE 83] Saved 83a_combat_juice_parry_prml.png (%dx%d)" % [img_83a.get_width(), img_83a.get_height()])
	arena.queue_free()
	await _wait_frames(4)

	# =========================================================================
	# 83b: Extinction Mode & Obsidian Ossuary Memorial Plaques
	# =========================================================================
	GameState.is_extinction_mode = true
	GameState.extinction_memorial.clear()
	var f1: Dictionary = GameState.create_creature("kindlony", 24)
	f1["display_name"] = "Ignis"
	var f2: Dictionary = GameState.create_creature("finnyx", 31)
	f2["display_name"] = "Ripplix"
	var f3: Dictionary = GameState.create_creature("cycylo", 42)
	f3["display_name"] = "Canopy"
	GameState.party = [p1, f1, f2, f3]
	ExtinctionManager.mark_creature_fallen(3, "The Worldhearth", "Champion Cynthia", {}, false)
	ExtinctionManager.mark_creature_fallen(2, "Sparkcrag Caverns", "Warden Mirei", {}, false)
	ExtinctionManager.mark_creature_fallen(1, "Ochre Basin", "Warden Taro", {}, false)
	GameState.party = [p1, p2, p3]

	var ossuary_ps := load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene
	var ossuary := ossuary_ps.instantiate()
	add_child(ossuary)
	await _wait_frames(6)
	if ossuary.has_method("open_memorial_plaque_modal"):
		ossuary.call("open_memorial_plaque_modal")
	await _wait_frames(5)
	var img_83b := await _grab_viewport_image()
	img_83b.save_png(OUT_DIR + "83b_extinction_ossuary_memorial.png")
	print("[CAPTURE 83] Saved 83b_extinction_ossuary_memorial.png (%dx%d)" % [img_83b.get_width(), img_83b.get_height()])
	ossuary.queue_free()
	await _wait_frames(4)

	# =========================================================================
	# 83c: Battle Tower Floor 21 Sudden Death + Carved-Bronze Streak Modal
	# =========================================================================
	GameState.is_extinction_mode = false
	var tycoon_ace: Dictionary = GameState.create_creature("rexolith", 50)
	tycoon_ace["display_name"] = "Rexolith"
	GameState.pending_battle_context = {
		"battle_type": "battle_tower",
		"is_battle_tower": true,
		"is_tower_boss": true,
		"tower_round": 21,
		"ai_tier": "superboss_apex",
		"trainer_name": "Tower Tycoon Vance",
		"enemy_creature": tycoon_ace,
		"enemy_party": [tycoon_ace],
		"enemy_species_id": "rexolith",
		"enemy_level": 50,
		"arena_theme": "volcanic_caldera",
		"skip_warden_intro": true,
	}
	var tower_arena := battle_ps.instantiate()
	add_child(tower_arena)
	await _wait_frames(10)
	var t_pb: PBRankedArenaEngine = tower_arena.get("pb_engine") as PBRankedArenaEngine
	if t_pb != null:
		t_pb.force_sudden_death_state(28.0)
		tower_arena.call("_on_pb_sudden_death_started")
		var toast_p := tower_arena.get("_toast_panel") as Control
		if toast_p != null:
			toast_p.visible = false
		if not t_pb.enemy_fighters.is_empty():
			var tef: BattleFighterNode = t_pb.enemy_fighters[0]
			tower_arena.call("_on_pb_sudden_death_hazard_pulse", tef.arena_pos_xz, 44, "fire")
	await _wait_frames(3)
	var img_83c_left := await _grab_viewport_image()

	# Overlay the carved-bronze BattleTowerStreakModal for the right-hand panel
	var streak_ps := load("res://ui/BattleTowerStreakModal.tscn") as PackedScene
	var streak_modal := streak_ps.instantiate() as BattleTowerStreakModal
	add_child(streak_modal)
	streak_modal.show_streak_reward({
		"floor": 21,
		"streak": 21,
		"best_streak": 21,
		"bp_awarded": 35,
		"relic_shards_awarded": 5,
		"total_bp": 180,
		"total_relic_shards": 23,
		"ai_tier_label": "SUPERBOSS_APEX",
		"mode_label": "SUDDEN DEATH",
		"was_boss": true,
	})
	await _wait_frames(5)
	var img_83c_right := await _grab_viewport_image()
	var img_83c := _stitch_side_by_side(img_83c_left, img_83c_right)
	img_83c.save_png(OUT_DIR + "83c_battle_tower_sudden_death.png")
	print("[CAPTURE 83] Saved 83c_battle_tower_sudden_death.png (%dx%d)" % [img_83c.get_width(), img_83c.get_height()])
	streak_modal.queue_free()
	tower_arena.queue_free()
	await _wait_frames(4)

	# =========================================================================
	# 83d: Daily 3x3 Mesozoic Grid (Over Crisp Basalt Haven Backdrop)
	# =========================================================================
	var ow_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var ow := ow_ps.instantiate()
	add_child(ow)
	await _wait_frames(6)

	var grid_ps := load("res://ui/DailyGridUI.tscn") as PackedScene
	var dgui := grid_ps.instantiate() as DailyGridUI
	dgui.date_key = "2026-12-19"
	add_child(dgui)
	await _wait_frames(4)
	dgui.auto_solve_cells(6)
	await _wait_frames(4)
	var img_83d := await _grab_viewport_image()
	img_83d.save_png(OUT_DIR + "83d_daily_3x3_grid_beveled.png")
	print("[CAPTURE 83] Saved 83d_daily_3x3_grid_beveled.png (%dx%d)" % [img_83d.get_width(), img_83d.get_height()])
	dgui.queue_free()
	await _wait_frames(3)

	# =========================================================================
	# 83e: Trainer Settings Carved-Bronze 9-Slice Overhaul (Audio + Controls)
	# =========================================================================
	var settings_ps := load("res://ui/SettingsUI.tscn") as PackedScene
	var sui := settings_ps.instantiate() as OptionsMenu
	add_child(sui)
	sui.open_on_tab(OptionsMenu.Tab.AUDIO)
	await _wait_frames(5)
	var img_83e_left := await _grab_viewport_image()

	sui.open_on_tab(OptionsMenu.Tab.DISPLAY_CONTROLS)
	await _wait_frames(5)
	# Scroll slightly down to showcase the combat keybind remapping rows (1-4, R, Shift, G, Tab, M)
	var sc := sui.get("_scroll_container") as ScrollContainer
	if sc != null:
		sc.scroll_vertical = 290
	await _wait_frames(4)
	var img_83e_right := await _grab_viewport_image()

	var img_83e := _stitch_side_by_side(img_83e_left, img_83e_right)
	img_83e.save_png(OUT_DIR + "83e_trainer_settings_beveled.png")
	print("[CAPTURE 83] Saved 83e_trainer_settings_beveled.png (%dx%d)" % [img_83e.get_width(), img_83e.get_height()])
	sui.queue_free()
	ow.queue_free()

	GameState.is_extinction_mode = orig_ext
	GameState.relic_shards = orig_shards
	GameState.battle_points = orig_bp

	print("[CAPTURE 83] ALL 5 MASTER VISUAL LOCK-IN CAPTURES SAVED SUCCESSFULLY!")
	get_tree().quit(0)
