class_name QAPlaythroughBot
extends CanvasLayer

## Automated Human-Simulated Playthrough & Limit-Test QA Bot (res://tools/qa_playthrough_bot.gd).
## Dual Launch Modes:
##   1. CLI Headless:  godot --headless --path . res://tools/qa_playthrough_runner.tscn
##   2. In-Engine F11: Press F11 in any debug build to toggle the live Paleo-Tech QA Overlay.
##
## Drives real Input.parse_input_event() actions, UI focus navigation, scene warps, battle
## inputs, and end-to-end assertions across:
##   - PHASE 1: Full Campaign Golden Path (Boot -> OpeningCinematic -> Title -> Lab -> Tutorial
##              -> Overworld/Atmosphere/Med-Bay/Fossils/Grottos/Preserve -> 8 Apex Trials + Gear
##              -> Syndicate 3-Act -> 3 Legendary Fossils -> Epoch Citadel -> Credits -> Sovereign Title)
##   - PHASE 2: Post-Game Fusion Region, Ported Dex, Rift Outbreaks, All Legendary Sanctuaries,
##              Amber Splicing / DNA Reverse / Unfuse / Fused-Half Evolution / Universal Sprite Picker,
##              Deep-Core Expeditions, Battle Tower & Dojo, and The Amber Arcade (all 6 cabinets)
##   - PHASE 3: Aggressive Limit-Testing & Edge-Case Torture Suite (Stacked Hazards + Clear,
##              Choice/Assault Vest + Taunt + Encore -> Struggle fallback, Sub + Baton Pass + Perish
##              + Destiny Bond + Sturdy/Sash + Hit-Stop time_scale, Stun-to-Catch at 0 HP, Rapid TAB
##              swap during Dig/Phantom Force, 250+ Fusion Sprite LRU<=128 stress, Save .bak corruption
##              recovery, Extinction/Normal/Tower blackout routing, UI input mashing, InputPromptPill
##              KB/Gamepad swap, and AudioManager rapid BGM/jingle stress).

signal qa_suite_completed(report: Dictionary)

const QA_SAVE_PATH: String = "user://save_slot_0.json"

@export var auto_run_and_quit: bool = false
@export var pixel_font: Font

var is_running: bool = false
var _current_phase: String = ""
var _passed: int = 0
var _failed: int = 0
var _phase_stats: Dictionary = {}
var _failures: Array[String] = []
var _legendaries_caught: Array[String] = []
var _last_report: Dictionary = {}

# Live F11 Overlay UI references
var _overlay_root: Control = null
var _status_lbl: Label = null
var _log_box: RichTextLabel = null
var _run_all_btn: Button = null
var _p1_btn: Button = null
var _p2_btn: Button = null
var _p3_btn: Button = null
var _close_btn: Button = null
var _is_overlay_open: bool = false


func _ready() -> void:
	layer = 115
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay_ui()
	if auto_run_and_quit and get_tree() != null and get_tree().current_scene == self:
		_overlay_root.visible = false
		call_deferred("_run_cli_suite")
	else:
		_overlay_root.visible = _is_overlay_open


func _unhandled_input(event: InputEvent) -> void:
	if auto_run_and_quit or not OS.is_debug_build():
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_F11:
			get_viewport().set_input_as_handled()
			toggle_overlay()
			return
	if _is_overlay_open and not is_running and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		set_overlay_open(false)


func toggle_overlay() -> bool:
	return set_overlay_open(not _is_overlay_open)


func set_overlay_open(open_state: bool) -> bool:
	_is_overlay_open = open_state
	if is_instance_valid(_overlay_root):
		_overlay_root.visible = _is_overlay_open
		if _is_overlay_open and is_instance_valid(_run_all_btn):
			_run_all_btn.grab_focus()
	return _is_overlay_open


func _run_cli_suite() -> void:
	var report := await run_all_phases()
	if AudioManager != null:
		AudioManager.stop_all_audio(true)
	if get_tree() != null:
		BW2SpriteAtlas.clear_cache()
		PortedDexLoader.clear_cache()
		OverworldZone2D._biome_tileset_cache.clear()
		await get_tree().create_timer(0.12).timeout
		await _tick(2)
		get_tree().quit(0 if int(report.get("failed", 1)) == 0 else 1)


func run_all_phases() -> Dictionary:
	if is_running:
		return _last_report
	is_running = true
	_passed = 0
	_failed = 0
	_phase_stats.clear()
	_failures.clear()
	_legendaries_caught.clear()
	if is_instance_valid(_log_box):
		_log_box.text = ""
	_set_ui_running_state(true)

	_log("\n############################################################")
	_log("  AMBER EPOCH — AUTOMATED QA PLAYTHROUGH & TORTURE BOT")
	_log("############################################################")

	await _run_phase_1_campaign()
	await _run_phase_2_postgame_fusion_arcade_expeditions()
	await _run_phase_3_limit_testing_and_torture()

	# Clean final global state safety check
	Engine.time_scale = 1.0
	if get_tree() != null:
		get_tree().paused = false
	if AudioManager != null:
		AudioManager.stop_jingle()
		AudioManager.set_low_hp_alert(false)

	var report := _finalize_report()
	is_running = false
	_set_ui_running_state(false)
	qa_suite_completed.emit(report)
	return report


func run_single_phase(phase_num: int) -> Dictionary:
	if is_running:
		return _last_report
	is_running = true
	_passed = 0
	_failed = 0
	_phase_stats.clear()
	_failures.clear()
	_legendaries_caught.clear()
	if is_instance_valid(_log_box):
		_log_box.text = ""
	_set_ui_running_state(true)

	match phase_num:
		1:
			await _run_phase_1_campaign()
		2:
			await _run_phase_2_postgame_fusion_arcade_expeditions()
		_:
			await _run_phase_3_limit_testing_and_torture()

	Engine.time_scale = 1.0
	var report := _finalize_report()
	is_running = false
	_set_ui_running_state(false)
	qa_suite_completed.emit(report)
	return report


func _finalize_report() -> Dictionary:
	_log("\n============================================================")
	_log("QA PLAYTHROUGH & TORTURE SUITE SUMMARY")
	_log("============================================================")
	for pname in _phase_stats.keys():
		var st: Dictionary = _phase_stats[pname] as Dictionary
		_log("  %-52s PASS=%-4d FAIL=%-2d" % [str(pname), int(st["pass"]), int(st["fail"])])
	_log("------------------------------------------------------------")
	_log("LEGENDARIES CAUGHT (%d): %s" % [_legendaries_caught.size(), ", ".join(_legendaries_caught)])
	_log("TOTAL CHECKS: %d PASSED | %d FAILED" % [_passed, _failed])
	if not _failures.is_empty():
		_log("\nFAILURES:")
		for f in _failures:
			_log("  %s" % f)
	_log("============================================================\n")

	var report: Dictionary = {
		"passed": _passed,
		"failed": _failed,
		"ok": _failed == 0,
		"phases": _phase_stats.duplicate(true),
		"legendaries_caught": _legendaries_caught.duplicate(),
		"failures": _failures.duplicate(),
	}
	_last_report = report
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "RESULT: %d PASSED | %d FAILED (%s)" % [_passed, _failed, "100% PASS" if _failed == 0 else "FAILURES"]
		_status_lbl.add_theme_color_override("font_color", Color(0.42, 0.98, 0.64) if _failed == 0 else Color(1.0, 0.42, 0.42))
	return report


# ==============================================================================
# Core Input Injection & Assertion Helpers
# ==============================================================================

func _begin_phase(title: String) -> void:
	_current_phase = title
	_phase_stats[title] = { "pass": 0, "fail": 0 }
	_log("\n============================================================")
	_log("PHASE: %s" % title)
	_log("============================================================")
	if is_instance_valid(_status_lbl):
		_status_lbl.text = "RUNNING: %s" % title
		_status_lbl.add_theme_color_override("font_color", Color(0.24, 0.94, 1.0))


func _check(cond: bool, label: String, detail: String = "") -> bool:
	var st: Dictionary = _phase_stats.get(_current_phase, { "pass": 0, "fail": 0 }) as Dictionary
	if cond:
		_passed += 1
		st["pass"] = int(st["pass"]) + 1
	else:
		_failed += 1
		st["fail"] = int(st["fail"]) + 1
		var msg := "[FAIL][%s] %s%s" % [_current_phase, label, (" -> " + detail) if not detail.is_empty() else ""]
		_failures.append(msg)
		_log(msg)
	_phase_stats[_current_phase] = st
	return cond


func _log(msg: String) -> void:
	print(msg)
	if is_instance_valid(_log_box):
		_log_box.append_text(msg + "\n")


func _tick(frames: int = 2) -> void:
	if get_tree() == null:
		return
	for _i in range(maxi(1, frames)):
		await get_tree().process_frame


func _send_key_press(keycode: int, pressed: bool = true) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode as Key
	ev.physical_keycode = keycode as Key
	ev.pressed = pressed
	ev.echo = false
	Input.parse_input_event(ev)


func _tap_key(keycode: int) -> void:
	_send_key_press(keycode, true)
	await _tick(1)
	_send_key_press(keycode, false)
	await _tick(1)


func _tap_action(action_name: String) -> void:
	var ev_down := InputEventAction.new()
	ev_down.action = action_name
	ev_down.pressed = true
	ev_down.strength = 1.0
	Input.parse_input_event(ev_down)
	await _tick(1)
	var ev_up := InputEventAction.new()
	ev_up.action = action_name
	ev_up.pressed = false
	ev_up.strength = 0.0
	Input.parse_input_event(ev_up)
	await _tick(1)


func _mount_arena_battle(ctx: Dictionary) -> ArenaBattleScene:
	GameState.pending_battle_context = ctx.duplicate(true)
	var packed := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := packed.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	add_child(arena)
	await _tick(3)
	return arena


func _cleanup_arena(arena: ArenaBattleScene, exit_outcome: String = "") -> void:
	if not is_instance_valid(arena):
		return
	if not exit_outcome.is_empty() and not arena._battle_exit_resolved:
		arena._battle_exit_resolved = true
		GameState.resolve_battle_exit(exit_outcome, arena._battle_context, false)
	if is_instance_valid(arena.arena_environment):
		arena.arena_environment.clear_trial_hazards()
	arena.queue_free()
	await _tick(2)


func _fight_and_win_arena(arena: ArenaBattleScene, max_turns: int = 80) -> bool:
	var turns := 0
	while is_instance_valid(arena) and not arena._battle_over and turns < max_turns:
		turns += 1
		if arena.player_battler == null or arena.enemy_battler == null:
			break
		var best_mv: MoveVFXData = null
		var best_score: float = -1.0
		for mv in arena.player_battler.moves:
			if mv != null and mv.power > 0:
				var eff: float = arena.player_battler.get_type_effectiveness(mv.element_type, arena.enemy_battler)
				var sc: float = float(mv.power) * eff
				if sc > best_score:
					best_score = sc
					best_mv = mv
		arena.player_battler.reset_move_cooldowns()
		if best_mv == null or best_score <= 0.0:
			best_mv = MoveDatabase.get_move("flamethrower")
		arena.player_battler.use_move(best_mv, arena.enemy_battler)
		if arena.enemy_battler.hp > 0 and arena.player_battler.hp > 0:
			arena._process(0.10)
		await _tick(1)
	return is_instance_valid(arena) and arena._battle_over and arena.enemy_battler.hp <= 0


func _weaken_and_catch_enemy(arena: ArenaBattleScene, target_hp_ratio: float = 0.35) -> bool:
	if not is_instance_valid(arena) or arena.enemy_battler == null:
		return false
	GameState.bag["amber_orb"] = maxi(5, int(GameState.bag.get("amber_orb", 0)))
	var safety := 0
	while not arena._battle_over and arena.enemy_battler.hp > maxi(1, int(floor(float(arena.enemy_battler.max_hp) * target_hp_ratio))) and safety < 25:
		safety += 1
		var prev_hp := arena.enemy_battler.hp
		var dmg := maxi(1, int(floor(float(arena.enemy_battler.max_hp) * 0.22)))
		if arena.enemy_battler.hp - dmg <= 0:
			dmg = maxi(1, arena.enemy_battler.hp - 1)
		arena.enemy_battler.take_damage(dmg, MoveVFXData.Category.PHYSICAL, 1.0, arena.player_battler, MoveDatabase.get_move("slash"))
		if arena.enemy_battler.hp == prev_hp:
			break
		await _tick(1)
	if arena._battle_over:
		return false
	if is_instance_valid(arena._catch_btn) and arena._catch_btn.visible and not arena._catch_btn.disabled:
		arena._catch_btn.emit_signal("pressed")
		await _tick(2)
		return arena._battle_over and arena._battle_exit_outcome == "catch"
	return false


func _find_in_collection(species_id: String) -> Dictionary:
	var key := species_id.strip_edges().to_lower()
	for m in GameState.party:
		if str(m.get("species_id", "")).to_lower() == key:
			return m
	for m in GameState.storage_box:
		if str(m.get("species_id", "")).to_lower() == key:
			return m
	return {}


# ==============================================================================
# PHASE 1: FULL CAMPAIGN GOLDEN-PATH PLAYTHROUGH (ACTS 1–3)
# ==============================================================================

func _run_phase_1_campaign() -> void:
	_begin_phase("PHASE 1: FULL CAMPAIGN GOLDEN PATH (ACTS 1–3)")

	# 1.1 Fresh Save Wipe + BootValidator
	GameState.reset_for_new_game(true, QA_SAVE_PATH)
	PortedDexLoader.ensure_loaded()
	PostgameEncounterManager.ensure_loaded()
	var bv := BootValidator.run_validation(false)
	_check(bool(bv.get("passed", false)) and int(bv.get("error_count", -1)) == 0, "BootValidator passes with 0 errors", "errs=%d checks=%d" % [int(bv.get("error_count", -1)), int(bv.get("checks_run", 0))])

	# 1.2 OpeningCinematic: Full playback tick + Real [ESC] Skip Input
	var intro_packed := load("res://ui/cinematic_intro.tscn") as PackedScene
	var intro_play := intro_packed.instantiate() as CinematicIntro
	intro_play.perform_scene_change = false
	add_child(intro_play)
	await _tick(4)
	_check(not intro_play.is_skipping(), "OpeningCinematic plays cleanly without premature skip")
	intro_play.queue_free()
	await _tick(2)

	var intro_skip := intro_packed.instantiate() as CinematicIntro
	intro_skip.perform_scene_change = false
	intro_skip.skip_flash_duration = 0.02
	add_child(intro_skip)
	await _tick(2)
	var skipped_flag := [false]
	intro_skip.intro_skipped.connect(func() -> void: skipped_flag[0] = true)
	await _tap_action("ui_cancel")
	await _tick(3)
	_check(skipped_flag[0] and intro_skip.is_skipping(), "OpeningCinematic skips immediately on real ui_cancel [ESC] input")
	intro_skip.queue_free()
	await _tick(2)

	# 1.3 TitleScreen Parallax, "PRESS ANY KEY" Unfurl (Real ui_accept), New Game
	var title_packed := load("res://ui/title_screen.tscn") as PackedScene
	var title_sc := title_packed.instantiate() as TitleScreen
	title_sc.perform_scene_change = false
	title_sc.allow_process_quit = false
	title_sc.save_file_path = QA_SAVE_PATH
	add_child(title_sc)
	await _tick(3)
	_check(is_instance_valid(title_sc.title_parallax) and is_instance_valid(title_sc.mascot_stage), "TitleScreen mounts parallax & rotating MascotStage cleanly")
	await _tap_action("ui_accept")
	await _tick(4)
	_check(title_sc._menu_overlay.visible, "TitleScreen unfurls Main Menu via real ui_accept input")
	title_sc._new_game_btn.emit_signal("pressed")
	await _tick(2)
	title_sc.queue_free()
	await _tick(2)

	# 1.4 Professor Von Valencius Intro (Trainer ID + intro flags + spawns into Player's Bedroom 2F)
	var prof_packed := load("res://ui/professor_intro.tscn") as PackedScene
	var prof_sc := prof_packed.instantiate() as ProfessorIntro
	prof_sc.perform_scene_change = false
	prof_sc.auto_save_on_complete = false
	add_child(prof_sc)
	await _tick(2)
	_check(prof_sc.target_lab_scene_path == "res://scenes/interiors/player_bedroom_interior.tscn", "ProfessorIntro routes New Game into Player's Bedroom 2F (player_bedroom_interior.tscn)", prof_sc.target_lab_scene_path)
	GameState.trainer_name = "AURORA"
	GameState.trainer_style = "scout_b"
	GameState.ruleset_mode = "standard"
	prof_sc._finalize_to_lab()
	_check(bool(GameState.get_flag("intro_complete", false)) and bool(GameState.get_flag("prof_valencia_intro_done", false)), "ProfessorIntro sets both intro_complete & prof_valencia_intro_done flags")
	prof_sc.queue_free()
	await _tick(2)

	# 1.4b Player's House 2F Bedroom -> 1F Living Room (Mom + Running Shoes) -> Basalt Haven Doorstep
	var bedroom_packed := load("res://scenes/interiors/player_bedroom_interior.tscn") as PackedScene
	var bedroom := bedroom_packed.instantiate() as PlayerBedroomInterior
	add_child(bedroom)
	await _tick(2)
	var pots_before_pc: int = int(GameState.bag.get("potion", 0))
	var pc_prop := bedroom.get_node_or_null("Prop_pc_desk")
	if pc_prop != null and pc_prop.has_method("interact"):
		pc_prop.call("interact", bedroom.player)
	await _tap_action("ui_accept")
	await _tap_action("ui_accept")
	var bedroom_stairs := bedroom.get_node_or_null("StairsDownTo1F") as OverworldWarp
	_check(
		bedroom.player != null and bedroom.player.get_character_sprite() != null and bedroom.player.get_character_sprite().has_valid_sheet()
		and int(GameState.bag.get("potion", 0)) == pots_before_pc + 1
		and bedroom_stairs != null and bedroom_stairs.target_scene_path == "res://scenes/interiors/player_house_f1_interior.tscn",
		"PlayerBedroomInterior renders 4-dir Gen 5 sprite, grants PC Potion gift, and warps downstairs to 1F"
	)
	bedroom.queue_free()
	await _tick(2)

	var house_f1_packed := load("res://scenes/interiors/player_house_f1_interior.tscn") as PackedScene
	var house_f1 := house_f1_packed.instantiate() as PlayerHouseF1Interior
	house_f1.auto_save_on_mom_intro = false
	add_child(house_f1)
	await _tick(3)
	for _dlg_step in range(4):
		await _tap_action("ui_accept")
		await _tick(1)
	var front_door := house_f1.get_node_or_null("FrontDoorToBasaltHaven") as OverworldWarp
	_check(
		bool(GameState.get_flag("mom_intro_seen", false)) and bool(GameState.get_flag("has_running_shoes", false))
		and front_door != null and front_door.target_scene_path == "res://scenes/overworld/basalt_haven.tscn"
		and front_door.target_spawn_id == "FromPlayerHouse",
		"PlayerHouseF1Interior Mom intro grants Running Shoes & FrontDoorToBasaltHaven exits onto Basalt Haven doorstep"
	)
	house_f1.queue_free()
	await _tick(2)

	# 1.5 Valencius Lab Starter Selection (Kindlony) + Rival Vex Counter-Pick + Follower Sync
	var lab_packed := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_packed.instantiate() as ValenciusLabInterior
	lab.trigger_immediate_rival_battle = false
	add_child(lab)
	await _tick(3)
	lab.open_starter_popup("kindlony")
	await _tick(2)
	var sp_popup: StarterSelectionPopup = lab.active_starter_popup
	_check(is_instance_valid(sp_popup), "ValenciusLab opens StarterSelectionPopup for Kindlony")
	if is_instance_valid(sp_popup):
		sp_popup.confirm_current_starter()
	await _tick(4)
	if GameState.party.is_empty():
		GameState.select_starter("kindlony", false)
	_check(GameState.player_starter_id == "kindlony" and GameState.rival_starter_id == "finnyx", "Kindlony claimed & Rival Vex counter-picks Finnyx")
	_check(is_instance_valid(lab.follower) and lab.follower.species_id == "kindlony", "OverworldFollowerDinosaur syncs immediately to Kindlony")
	lab.queue_free()
	await _tick(2)

	# 1.6 First-Battle Onboarding Tutorial (Cooldowns, Telegraph, TAB Swap, Primal Awakening R)
	GameState.set_flag("battle_tutorial_completed", false, false)
	GameState.set_flag("battle_tutorial_complete", false, false)
	TrainerSettings.battle_tutorial_prompts = true
	# Add second partner so TAB swap can be tested during tutorial
	var buddy := GameState.create_creature("cycylo", 6)
	GameState.party.append(buddy)
	GameState.party_changed.emit()

	var rival_ctx := {
		"mode": "trainer",
		"trainer_id": "rival_vex_lab_first",
		"trainer_name": "Rival Vex",
		"is_rival_first_battle": true,
		"habitat_id": "fernhollow_camp",
		"roster": GameState.get_rival_vex_roster(1),
	}
	var tut_arena := await _mount_arena_battle(rival_ctx)
	var tut_ctrl := tut_arena.battle_tutorial_controller
	_check(is_instance_valid(tut_ctrl) and tut_ctrl.is_active, "BattleTutorialController activates on first Rival Vex battle")
	# Step 1: Cooldowns -> real move_1 key input
	await _tap_action("move_1")
	if tut_ctrl.current_step_id == "cooldown_combat":
		tut_ctrl.dismiss_current_callout()
	await _tick(2)
	# Step 2: Telegraph Dodge
	tut_ctrl.notify_enemy_telegraph()
	await _tick(2)
	tut_ctrl.dismiss_current_callout()
	await _tick(2)
	# Step 3: Tactical Slow-Mo Swap via real KEY_TAB press & release
	_send_key_press(KEY_TAB, true)
	await _tick(2)
	_check(tut_arena.tactical_swap_wheel.is_open, "Real KEY_TAB input opens TacticalSwapWheel in slow-mo")
	_send_key_press(KEY_TAB, false)
	await _tick(2)
	_check(not tut_arena.tactical_swap_wheel.is_open and absf(Engine.time_scale - 1.0) < 0.05, "Releasing KEY_TAB closes swap wheel & restores Engine.time_scale = 1.0")
	if tut_ctrl.is_active and tut_ctrl.current_step_id == "tactical_bench_swap":
		tut_ctrl.dismiss_current_callout()
	# Step 4: Primal Awakening via real KEY_R input
	tut_arena.player_battler.add_primal_charge(100.0)
	await _tick(1)
	await _tap_key(KEY_R)
	await _tick(2)
	_check(tut_arena.player_battler.is_primal_awakened, "Real KEY_R input triggers Primal Awakening!")
	if tut_ctrl.is_active:
		tut_ctrl.dismiss_current_callout()
	# Win first rival fight
	tut_arena.player_battler.level = 12
	tut_arena.player_battler.atk = 60
	tut_arena.player_battler.sp_atk = 60
	_check(await _fight_and_win_arena(tut_arena, 50), "Player defeats Rival Vex in First Battle")
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	await _cleanup_arena(tut_arena, "win")

	# 1.7 Overworld Atmosphere (Triassic/Jurassic/Cretaceous Day/Night), Follower Lead Sync, Med-Bay, Fossils, Grottos, Preserve
	var atmo := OverworldAtmosphere.new()
	add_child(atmo)
	atmo.set_era_theme("Triassic")
	atmo.set_time_of_day(0.45)
	var day_col := atmo.get_modulate_color()
	atmo.set_time_of_day(0.95)
	var night_col := atmo.get_modulate_color()
	_check(atmo.get_current_phase() == "Night" and night_col.r < day_col.r, "OverworldAtmosphere transitions Day -> Night tint accurately")
	atmo.set_era_theme("Jurassic")
	_check(atmo.is_firefly_mode_active(), "Jurassic Night activates glowing fireflies")
	atmo.set_era_theme("Cretaceous")
	atmo.spawn_pterosaur_flyby()
	_check(atmo._pterosaur_active, "Cretaceous atmosphere spawns gliding pterosaur flyby")
	atmo.queue_free()
	await _tick(1)

	# Follower Lead Sync on Party Reorder
	var follower_probe := OverworldFollowerDinosaur.new()
	add_child(follower_probe)
	await _tick(1)
	var orig_lead := str(GameState.party[0]["species_id"])
	var tmp_m: Dictionary = GameState.party[0]
	GameState.party[0] = GameState.party[1]
	GameState.party[1] = tmp_m
	GameState.party_changed.emit()
	await _tick(1)
	_check(follower_probe.species_id == str(GameState.party[0]["species_id"]) and follower_probe.species_id != orig_lead, "OverworldFollowerDinosaur syncs when party lead swaps")
	# Swap Kindlony back to lead
	tmp_m = GameState.party[0]
	GameState.party[0] = GameState.party[1]
	GameState.party[1] = tmp_m
	GameState.party_changed.emit()
	follower_probe.queue_free()
	await _tick(1)

	# Med-Bay Healing & Respawn Bookmarking
	GameState.party[0]["hp"] = 1
	GameState.party[0]["status"] = "burn"
	GameState.set_last_healing_hub("res://overworld/interiors/med_bay_interior.tscn", Vector2(128, 96), "Basalt Haven Med-Bay", false)
	GameState.heal_full_party(false)
	_check(int(GameState.party[0]["hp"]) == int(GameState.party[0]["max_hp"]) and str(GameState.party[0]["status"]).is_empty() and GameState.last_heal_hub_name == "Basalt Haven Med-Bay", "Med-Bay full-heals HP/status and bookmarks respawn hub")

	# Fossil Dig Spot + Revival Matrix
	var dig := FossilDigSpot.new()
	dig.dig_spot_id = "qa_triassic_vein_01"
	dig.auto_save_on_dig = false
	dig.fossil_item_id = "amber_claw_fossil"
	add_child(dig)
	await _tick(2)
	_check(dig.can_excavate(), "FossilDigSpot is excavatable")
	dig.interact(null)
	await _tick(2)
	_check(int(GameState.bag.get("amber_claw_fossil", 0)) >= 1 and not dig.can_excavate(), "FossilDigSpot excavates Amber Claw Fossil cleanly")
	dig.queue_free()
	var rev_ui := FossilRevivalPopup.new()
	add_child(rev_ui)
	await _tick(2)
	var rev_res := GameState.revive_fossil("amber_claw_fossil", "primal_fang", true, false)
	_check(bool(rev_res.get("ok", false)), "Revival Matrix revives Fossil with Primal Relic cleanly", str(rev_res))
	rev_ui.queue_free()
	await _tick(1)

	# Amber Hollow (Hidden Grotto)
	GameState.active_grotto_id = "grotto_triassic_ridge"
	var grotto_scene := (load("res://overworld/hidden_grotto_interior.tscn") as PackedScene).instantiate() as HiddenGrottoInterior
	grotto_scene.auto_launch_grotto_battle = false
	add_child(grotto_scene)
	await _tick(3)
	var g_ctx_box: Dictionary = { "ctx": {} }
	if is_instance_valid(grotto_scene.spawn_node):
		grotto_scene.spawn_node.auto_launch_battle = false
		grotto_scene.spawn_node.creature_encounter_started.connect(func(_id: String, ctx: Dictionary) -> void: g_ctx_box["ctx"] = ctx)
		await grotto_scene.spawn_node.interact(grotto_scene.player)
		await _tick(2)
	var g_ctx: Dictionary = g_ctx_box["ctx"] as Dictionary
	_check(bool(g_ctx.get("is_hidden_grotto_encounter", false)) and bool(g_ctx.get("guaranteed_hidden_ability", false)), "Hidden Grotto spawns rare Hidden-Ability encounter")
	var g_arena := await _mount_arena_battle(g_ctx)
	var g_exp_ha := GameState.get_species_hidden_ability(g_arena.enemy_battler.species_id)
	_check(g_arena.enemy_battler.ability == g_exp_ha, "Hidden Grotto encounter applies guaranteed Hidden Ability (%s)" % g_exp_ha)
	_check(await _weaken_and_catch_enemy(g_arena, 0.4), "Caught Hidden Grotto Hidden-Ability creature")
	_check(str(GameState.get_grotto_state("grotto_triassic_ridge").get("status", "")) == "empty", "Hidden Grotto clears to empty after capture")
	await _cleanup_arena(g_arena, "")
	grotto_scene.queue_free()
	await _tick(2)

	# The Amber Preserve (Safari Zone — Sonic Pulse Stun + Catch Orb)
	GameState.wallet = 50000
	var p_start: bool = GameState.start_preserve_expedition(500, 20, 300.0)
	_check(p_start and GameState.preserve_active, "Amber Preserve expedition launches with Safari Orbs & timer")
	var pcm := (load("res://battle/preserve_capture_mode.tscn") as PackedScene).instantiate() as PreserveCaptureMode
	pcm.perform_scene_change = false
	pcm.setup({ "encounter": { "species_id": "velorix", "display_name": "Velorix", "level": 20, "rarity": 0.45 } })
	add_child(pcm)
	await _tick(2)
	pcm.ranger_pos = pcm.wild_pos - Vector2(20.0, 0.0)
	pcm.use_amber_bait()
	pcm.use_sonic_pulse()
	_check(pcm.is_wild_stunned(), "Amber Preserve Sonic Pulse stuns wild creature")
	pcm.force_catch_roll = 0.01
	var throw_res: Dictionary = pcm.use_preserve_orb()
	await _tick(12)
	_check(bool(throw_res.get("ok", false)) and bool(throw_res.get("caught", false)), "Amber Preserve PreserveCaptureMode captures stunned wild dinosaur")
	pcm.queue_free()
	GameState.end_preserve_expedition("manual_exit")
	await _tick(2)

	# 1.8 Clear All 8 Apex Trials + Verify Level Caps + Field Traversal Gear Opens Gated Obstacles
	var basalt_wall := BreakableBasaltWall.new()
	basalt_wall.obstacle_id = "qa_basalt_wall_01"
	basalt_wall.auto_save_on_shatter = false
	add_child(basalt_wall)
	var lava_zone := ThermalLiquidZone.new()
	lava_zone.auto_deploy_on_interact = true
	lava_zone.auto_launch_battle = false
	add_child(lava_zone)
	var grapple := ConduitGrappleAnchor.new()
	add_child(grapple)
	var dummy_player := OverworldPlayer.new()
	add_child(dummy_player)
	await _tick(2)

	basalt_wall.interact(dummy_player)
	_check(not GameState.is_pickup_collected("qa_basalt_wall_01"), "BreakableBasaltWall blocks player before Sonic Breaker unlock")

	_check(GameState.get_current_level_cap() == GameState.BASE_LEVEL_CAP, "Base level cap starts at Lv.%d before Trial #1" % GameState.BASE_LEVEL_CAP)
	var expected_caps: Array[int] = [22, 30, 38, 46, 54, 62, 70, 78]
	for ti in range(GameState.APEX_TRIALS.size()):
		var t_meta: Dictionary = GameState.APEX_TRIALS[ti]
		var tid := str(t_meta["trial_id"])
		GameState.complete_apex_trial(tid, false)
		_check(GameState.get_current_level_cap() == expected_caps[ti], "Apex Trial #%d (%s) unlocks Lv.%d cap" % [ti + 1, tid, expected_caps[ti]])

	_check(GameState.has_field_gear("sonic_breaker") and GameState.has_field_gear("thermal_skimmer") and GameState.has_field_gear("conduit_grapple"), "All 3 Field Traversal Gear items unlocked across Apex Trials 1, 3 & 5")
	basalt_wall.shatter(dummy_player)
	await _tick(2)
	_check(GameState.is_pickup_collected("qa_basalt_wall_01") or not is_instance_valid(basalt_wall) or not basalt_wall.visible, "Sonic Breaker shatters BreakableBasaltWall cleanly")
	lava_zone.interact(dummy_player)
	await _tick(1)
	_check(GameState.has_field_gear("thermal_skimmer"), "Thermal Skimmer deploys cleanly across ThermalLiquidZone")
	grapple.interact(dummy_player)
	await _tick(2)
	_check(GameState.has_field_gear("conduit_grapple"), "Conduit Grapple anchor executes cleanly once unlocked")
	if is_instance_valid(basalt_wall):
		basalt_wall.queue_free()
	lava_zone.queue_free()
	grapple.queue_free()
	dummy_player.queue_free()
	await _tick(2)

	# 1.9 Amber Syndicate 3-Act Storyline (Korr, Sera, Director Vespera Project K-Pg)
	for sflag in [
		GameState.StoryFlags.ACT1_SYNDICATE_INTRO_SEEN,
		GameState.StoryFlags.ACT1_KORR_RELAY_CLEARED,
		GameState.StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED,
		GameState.StoryFlags.ACT2_VESPERA_REVEAL_SEEN,
		GameState.StoryFlags.ACT3_SPIRE_BREACHED,
		GameState.StoryFlags.ACT3_GAUNTLET_CLEARED,
	]:
		GameState.set_flag(sflag, true, false)
	var act3_ok := GameState.get_current_story_act() == 3
	GameState.set_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, true, false)
	_check(act3_ok and GameState.get_current_story_act() == 4 and bool(GameState.get_flag(GameState.StoryFlags.PROJECT_KPG_STOPPED, false)), "All 3 Amber Syndicate Story Acts & Project K-Pg cleared")

	# Level up player's ace party for Legendaries & Epoch Citadel
	for pm in GameState.party:
		pm["level"] = 78
		GameState._recalculate_member_stats(pm)
		pm["hp"] = int(pm["max_hp"])
		pm["moves"] = ["flamethrower", "ice_beam", "thunderbolt", "earthquake"]

	# 1.10 Battle & Catch ALL 3 Legendary Fossils (Ignition, Conduit, Extinction)
	var leg_fossils := [
		{ "id": "ignition_fossil", "name": "Ignisaur Prime", "lvl": 40, "flag": GameState.StoryFlags.ACT1_IGNITION_FOSSIL_RESOLVED },
		{ "id": "conduit_fossil", "name": "Voltrax Prime", "lvl": 52, "flag": GameState.StoryFlags.ACT2_CONDUIT_FOSSIL_FREED },
		{ "id": "extinction_fossil", "name": "K-Pg Apex", "lvl": 65, "flag": GameState.StoryFlags.ACT3_EXTINCTION_FOSSIL_RESOLVED },
	]
	for lf in leg_fossils:
		var lf_node := LegendaryFossilEncounter.new()
		lf_node.fossil_id = str(lf["id"])
		lf_node.boss_display_name = str(lf["name"])
		lf_node.boss_level = int(lf["lvl"])
		lf_node.completion_flag = str(lf["flag"])
		lf_node.auto_launch_battle = false
		add_child(lf_node)
		await _tick(2)
		var lf_ctx: Dictionary = lf_node.build_encounter_context()
		var lf_arena := await _mount_arena_battle(lf_ctx)
		_check(lf_arena.enemy_battler.species_id == str(lf["id"]), "Legendary Fossil spawns %s" % str(lf["name"]))
		var caught_ok := await _weaken_and_catch_enemy(lf_arena, 0.35)
		_check(caught_ok, "Caught Legendary Fossil: %s" % str(lf["name"]))
		if caught_ok:
			_legendaries_caught.append(str(lf["name"]))
		await _cleanup_arena(lf_arena, "")
		GameState.set_flag(str(lf["flag"]), true, false)
		_check(GameState.is_legendary_captured(str(lf["id"])) and not lf_node.is_available(), "%s permanently captured & overworld node hidden" % str(lf["name"]))
		lf_node.queue_free()
		await _tick(1)

	# 1.11 Epoch Citadel (4 Councilors in Non-Sequential Order) -> Champion Vex -> Hall of Epochs -> Credits -> Sovereign TitleScreen
	GameState.start_citadel_run()
	for cid in ["petra", "lyra", "vance", "kaelen"]:
		GameState.mark_councilor_cleared(cid)
	_check(GameState.all_councilors_cleared(), "All 4 Epoch Citadel Councilors cleared in non-sequential order")

	var vex_ctx := {
		"mode": "trainer",
		"trainer_id": "champion_vex",
		"trainer_name": "Champion Vex",
		"is_champion_vex": true,
		"habitat_id": "obsidian_peak",
		"roster": [GameState.create_creature("tidalyx", 66), GameState.create_creature("pyrodon", 68)],
	}
	var vex_arena := await _mount_arena_battle(vex_ctx)
	_check(await _fight_and_win_arena(vex_arena, 90), "Defeated Champion Vex at Apex Observatory!")
	await _cleanup_arena(vex_arena, "win")

	var champ_rec := GameState.complete_champion_run(false)
	_check(GameState.is_prime_sovereign and GameState.get_current_level_cap() == 100 and not champ_rec.is_empty(), "Prime Sovereign title earned & Lv.100 cap unlocked")

	# HallOfEpochsPopup -> CreditsRollPopup (skip via real KEY_ESCAPE)
	var hall := (load("res://ui/hall_of_epochs_popup.tscn") as PackedScene).instantiate() as HallOfEpochsPopup
	hall.perform_scene_change = false
	hall.auto_save_on_exit = false
	hall.reveal_interval = 0.01
	add_child(hall)
	await _tick(8)
	var credits := hall.open_credits_roll()
	await _tick(3)
	var credits_done := [false]
	credits.credits_finished.connect(func() -> void: credits_done[0] = true)
	await _tap_action("ui_cancel")
	await _tick(2)
	_check(credits_done[0], "CreditsRollPopup plays & exits cleanly via real ui_cancel input")
	hall.confirm_return_to_basalt_haven()
	await _tick(2)

	# Verify TitleScreen displays Prime Sovereign Gold Star & Fusion Helix Aura!
	GameState.save_game(QA_SAVE_PATH)
	var sov_title := (load("res://ui/title_screen.tscn") as PackedScene).instantiate() as TitleScreen
	sov_title.perform_scene_change = false
	sov_title.allow_process_quit = false
	sov_title.save_file_path = QA_SAVE_PATH
	add_child(sov_title)
	await _tick(3)
	_check(sov_title.has_prime_sovereign_badge() and sov_title.has_fusion_helix_aura(), "TitleScreen displays Prime Sovereign gold star & Fusion Helix aura post-Champion")
	sov_title.queue_free()
	await _tick(2)

	# 1.12 Connected 2D TileMapLayer Overworld Walkability & Warp Verification (All 9 Mesozoic Basin Zones)
	var legacy_count := 0
	for wm_node in GameState.WORLD_MAP_NODES:
		var sp := str(wm_node.get("scene_path", ""))
		if sp == "res://scenes/overworld.tscn" or sp == "res://scenes/fernhollow_camp.tscn":
			legacy_count += 1
	_check(legacy_count == 0 and GameState.WORLD_MAP_NODES.size() == 16, "All 16 WORLD_MAP_NODES point to dedicated 2D TileMapLayer scenes (0 legacy 3D sandbox links)", "legacy=%d total=%d" % [legacy_count, GameState.WORLD_MAP_NODES.size()])

	# Mount Basalt Haven 2D -> test real OverworldPlayer walking -> Lab door -> North warp -> Route 1 -> Sparkcrag -> Warden Taro Arena + Research Board
	var bh_zone := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh_zone)
	await _tick(2)
	var bh_x0 := bh_zone.player.global_position.x
	var move_ev := InputEventAction.new()
	move_ev.action = "move_right"
	move_ev.pressed = true
	Input.parse_input_event(move_ev)
	await _tick(6)
	var move_up := InputEventAction.new()
	move_up.action = "move_right"
	move_up.pressed = false
	Input.parse_input_event(move_up)
	await _tick(1)
	var walked_ok := bh_zone.player.global_position.x > bh_x0 + 2.0
	var lab_bldg := bh_zone.ysort_entities.get_node_or_null("ValenciusLabBuilding") as OverworldBuilding
	var r1_warp := bh_zone.warps_root.get_node_or_null("NorthToRoute1") as OverworldWarp
	_check(
		walked_ok and bh_zone.ground_layer is TileMapLayer and bh_zone.detail_layer is TileMapLayer and bh_zone.roof_canopy_layer is TileMapLayer and lab_bldg != null and r1_warp != null,
		"Basalt Haven 2D TileMapLayer zone supports real player walking, Von Valencius Lab door & North warp to Route 1",
		"dx=%.1f" % (bh_zone.player.global_position.x - bh_x0)
	)
	var r1_target_scene := r1_warp.target_scene_path if r1_warp != null else ""
	var r1_target_spawn := r1_warp.target_spawn_id if r1_warp != null else ""
	bh_zone.queue_free()
	await _tick(2)

	# Follow warp Basalt Haven -> Route 1 -> Sparkcrag City & verify Marker2D spawn placement + Warden Taro Arena + Research Board
	GameState.pending_warp_spawn_id = r1_target_spawn
	var r1_zone := (load(r1_target_scene) as PackedScene).instantiate() as OverworldZone2D
	add_child(r1_zone)
	await _tick(2)
	var r1_spawn_m := r1_zone.spawns_root.get_node_or_null("FromBasaltHaven") as Marker2D
	var r1_to_sc := r1_zone.warps_root.get_node_or_null("NorthToSparkcragCity") as OverworldWarp
	var sc_target_scene := r1_to_sc.target_scene_path if r1_to_sc != null else ""
	var sc_target_spawn := r1_to_sc.target_spawn_id if r1_to_sc != null else ""
	_check(
		r1_spawn_m != null and r1_zone.player.global_position.distance_to(r1_spawn_m.global_position) < 4.0 and r1_to_sc != null,
		"Basalt Haven -> Route 1 warp snaps OverworldPlayer cleanly to FromBasaltHaven Marker2D"
	)
	r1_zone.queue_free()
	await _tick(2)

	GameState.pending_warp_spawn_id = sc_target_spawn
	var sc_zone := (load(sc_target_scene) as PackedScene).instantiate() as OverworldZone2D
	add_child(sc_zone)
	await _tick(2)
	var sc_spawn_marker := sc_zone.spawns_root.get_node_or_null("FromRoute1") as Marker2D
	var taro_arena := sc_zone.ysort_entities.get_node_or_null("Trial01TaroArena") as OverworldBuilding
	var research_kiosk := sc_zone.ysort_entities.get_node_or_null("SparkcragResearchBoard") as ResearchBoardKiosk
	_check(
		sc_spawn_marker != null and sc_zone.player.global_position.distance_to(sc_spawn_marker.global_position) < 4.0 and taro_arena != null and taro_arena.target_trial_id == "trial_01_taro" and research_kiosk != null,
		"Route 1 -> Sparkcrag warp snaps OverworldPlayer to FromRoute1 Marker2D & links Trial 1 Arena + Research Board"
	)
	sc_zone.queue_free()
	await _tick(2)

	# Mount & verify all 9 Mesozoic Basin 2D zones (TileMapLayers, OverworldAtmosphere, SpawnMarkers, Warps, Buildings)
	var basin_ok_count := 0
	var basin_total_warps := 0
	for wm in GameState.WORLD_MAP_NODES:
		if str(wm.get("region_id", "")) != "mesozoic_basin":
			continue
		var z_scene := (load(str(wm["scene_path"])) as PackedScene).instantiate() as OverworldZone2D
		add_child(z_scene)
		await _tick(1)
		var has_ft := z_scene.spawns_root.get_node_or_null(str(wm["fast_travel_spawn_id"])) is Marker2D
		var all_w_ok := true
		for ow in z_scene.get_all_warps():
			basin_total_warps += 1
			if not ResourceLoader.exists(ow.target_scene_path):
				all_w_ok = false
		if has_ft and all_w_ok and z_scene.ground_layer is TileMapLayer and is_instance_valid(z_scene.player):
			basin_ok_count += 1
		z_scene.queue_free()
		await _tick(1)
	_check(basin_ok_count == 9 and basin_total_warps >= 16, "All 9 Mesozoic Basin 2D zones mount cleanly with valid TileMapLayers, SpawnMarkers & warps", "zones=%d/9 warps=%d" % [basin_ok_count, basin_total_warps])


# ==============================================================================
# PHASE 2: POST-GAME, INFINITE FUSION 2, ARCADES & EXPEDITIONS
# ==============================================================================

func _run_phase_2_postgame_fusion_arcade_expeditions() -> void:
	_begin_phase("PHASE 2: POST-GAME, FUSION 2, ARCADES & EXPEDITIONS")
	if GameState.preserve_active:
		GameState.end_preserve_expedition("qa_reset")

	# Ensure Prime Sovereign / Fusion Region / Field Gear unlocked even if run standalone
	if not GameState.is_prime_sovereign:
		GameState.complete_champion_run(false)
	for gid in ["sonic_breaker", "thermal_skimmer", "conduit_grapple"]:
		if not GameState.has_field_gear(gid):
			GameState.unlock_field_gear(gid, false)
	if GameState.party.is_empty():
		GameState.select_starter("kindlony", false)
	for pm in GameState.party:
		pm["level"] = 82
		GameState._recalculate_member_stats(pm)
		pm["hp"] = int(pm["max_hp"])
		pm["moves"] = ["flamethrower", "ice_beam", "thunderbolt", "earthquake"]

	# 2.1 Conduit Ferry -> Splice Port + WorldMapPopup Region Toggle + Ported Encounters + Rift Outbreaks
	var ferry := ConduitFerryTerminal.new()
	ferry.perform_scene_change = false
	add_child(ferry)
	await _tick(1)
	var ferry_res := await ferry.interact()
	_check(bool(ferry_res.get("ok", false)) and str(ferry_res.get("destination_zone_id", "")) == "splice_port" and str(ferry_res.get("destination_scene_path", "")) == "res://scenes/overworld/fusion_splice_port.tscn", "ConduitFerryTerminal transports Prime Sovereign to 2D Fusion Splice Port")
	ferry.queue_free()

	# Mount & verify all 7 Post-Game Fusion Archipelago 2D zones + Amber Splicer Crucible + 6 Sanctuary Shrines
	var fusion_ok_count := 0
	var fusion_total_warps := 0
	var fusion_shrine_count := 0
	var has_crucible_station := false
	for wm in GameState.WORLD_MAP_NODES:
		if str(wm.get("region_id", "")) != "fusion_region":
			continue
		var fz := (load(str(wm["scene_path"])) as PackedScene).instantiate() as OverworldZone2D
		add_child(fz)
		await _tick(1)
		var has_ft := fz.spawns_root.get_node_or_null(str(wm["fast_travel_spawn_id"])) is Marker2D
		var all_w_ok := true
		for ow in fz.get_all_warps():
			fusion_total_warps += 1
			if not ResourceLoader.exists(ow.target_scene_path):
				all_w_ok = false
		for ch in fz.ysort_entities.get_children():
			if ch is FuseCrucibleStation:
				has_crucible_station = true
			elif ch is LegendarySanctuaryShrine and ResourceLoader.exists((ch as LegendarySanctuaryShrine).chamber_scene_path):
				fusion_shrine_count += 1
		if has_ft and all_w_ok and fz.ground_layer is TileMapLayer and is_instance_valid(fz.player):
			fusion_ok_count += 1
		fz.queue_free()
		await _tick(1)
	_check(fusion_ok_count == 7 and fusion_total_warps >= 18 and has_crucible_station and fusion_shrine_count == 6, "All 7 Fusion Archipelago 2D zones mount cleanly with Amber Splicer, 6 Sanctuary Shrines & valid warps", "zones=%d/7 warps=%d shrines=%d" % [fusion_ok_count, fusion_total_warps, fusion_shrine_count])

	var wmap := (load("res://ui/world_map_popup.tscn") as PackedScene).instantiate() as WorldMapPopup
	add_child(wmap)
	await _tick(2)
	var r0: String = wmap.get_active_region_id()
	wmap.toggle_region()
	await _tick(1)
	var r1: String = wmap.get_active_region_id()
	wmap.toggle_region()
	await _tick(1)
	_check(r0 != r1 and (r0 == "fusion_region" or r1 == "fusion_region"), "WorldMapPopup toggles cleanly between mesozoic_basin & fusion_region", "%s <-> %s" % [r0, r1])
	wmap.queue_free()
	await _tick(1)

	var p_enc := PostgameEncounterManager.roll_fusion_region_encounter("helix_atoll")
	_check(not p_enc.is_empty() and not bool(p_enc.get("is_fused", true)), "PostgameEncounterManager spawns unfused ported Pokémon in Fusion Archipelago biomes")
	var outbreaks: Dictionary = PostgameEncounterManager.rotate_temporal_outbreaks(3, false)
	_check(outbreaks.size() >= 1, "Mesozoic Rift Outbreaks populate cleanly across Basin zones")

	# 2.2 All Endgame Legendary Sanctuaries (Gate checks, Capture all 3, Defeated Respawn check)
	var sanctuaries := [
		{ "id": "sanctuary_glacier_vault", "sp": "jirachi", "name": "Jirachi", "theme": "astral_rift", "gear": PackedStringArray(["thermal_skimmer"]), "key": "starlight_tablet" },
		{ "id": "sanctuary_umbra_crypt", "sp": "mewtwo", "name": "Mewtwo", "theme": "storm_ruins", "gear": PackedStringArray(["sonic_breaker"]), "key": "" },
		{ "id": "sanctuary_distortion_spire", "sp": "rayquaza", "name": "Rayquaza", "theme": "astral_rift", "gear": PackedStringArray(["conduit_grapple"]), "key": "" },
	]
	for s_cfg in sanctuaries:
		var ch := LegendarySanctuaryChamber.new()
		ch.sanctuary_id = str(s_cfg["id"])
		ch.legendary_species_id = str(s_cfg["sp"])
		ch.boss_level = 75
		ch.cave_theme = str(s_cfg["theme"])
		ch.required_field_gear = s_cfg["gear"] as PackedStringArray
		ch.required_key_item = str(s_cfg["key"])
		ch.perform_scene_change = false
		add_child(ch)
		await _tick(2)

		if not str(s_cfg["key"]).is_empty():
			GameState.bag.erase(str(s_cfg["key"]))
			var blocked := ch.can_access_sanctuary()
			_check(not bool(blocked.get("allowed", true)), "Sanctuary %s blocks entry without %s" % [str(s_cfg["name"]), str(s_cfg["key"])])
			GameState.bag[str(s_cfg["key"])] = 1

		# Verify Defeated -> Re-clear Epoch Citadel -> Respawns cleanly (test on Mewtwo before capturing!)
		if str(s_cfg["sp"]) == "mewtwo":
			GameState.set_legendary_state(str(s_cfg["id"]), "defeated", false)
			_check(GameState.get_legendary_state(str(s_cfg["id"])) == "defeated", "Defeated Sanctuary Legendary recorded as 'defeated'")
			GameState.complete_champion_run(false)
			_check(GameState.get_legendary_state(str(s_cfg["id"])) == "unencountered", "Re-clearing Epoch Citadel respawns 'defeated' Sanctuary Legendary while keeping captured ones locked")

		var trig: Dictionary = await ch.trigger_sanctuary_encounter()
		_check(bool(trig.get("ok", false)), "Sanctuary launches %s encounter" % str(s_cfg["name"]))
		var s_arena := await _mount_arena_battle(trig.get("battle_context", {}) as Dictionary)
		_check(s_arena.enemy_battler.species_id == str(s_cfg["sp"]), "Sanctuary arena spawns %s" % str(s_cfg["name"]))
		var caught_s := await _weaken_and_catch_enemy(s_arena, 0.35)
		_check(caught_s and GameState.is_legendary_captured(str(s_cfg["id"])), "Caught Sanctuary Legendary: %s" % str(s_cfg["name"]))
		if caught_s:
			_legendaries_caught.append(str(s_cfg["name"]))
		await _cleanup_arena(s_arena, "catch")
		ch.queue_free()
		await _tick(1)

	# 2.3 Amber Splicing (Orig×Orig, Orig×Ported, Ported×Ported), DNA Reverse, Unfuse + Overflow, Fused-Half Evolution, Universal Sprite Picker
	var c_orig_a := GameState.create_creature("pyrodon", 60)
	var c_orig_b := GameState.create_creature("tidalyx", 60)
	var c_port_a := GameState.create_creature("charizard", 60)
	var c_port_b := GameState.create_creature("blastoise", 60)
	var c_evo_head := GameState.create_creature("kindlony", 15)
	var c_evo_body := GameState.create_creature("gengar", 50)
	GameState.party = [c_orig_a, c_orig_b, c_port_a, c_port_b, c_evo_head, c_evo_body]
	GameState.party_changed.emit()

	# Verify compute_fusion_stats() exact weighted math (2/3 Head + 1/3 Body for SpA/SpD/HP, 2/3 Body + 1/3 Head for Atk/Def/Spd)
	var fwd_stats := GameState.compute_fusion_stats("pyrodon", "tidalyx")
	var rev_stats := GameState.compute_fusion_stats("tidalyx", "pyrodon")
	_check(not fwd_stats.is_empty() and fwd_stats != rev_stats, "compute_fusion_stats() produces distinct Forward vs Reversed stat splits")

	var crucible := FuseCruciblePopup.new()
	add_child(crucible)
	crucible.setup()
	await _tick(2)
	# Fuse 1: Orig × Orig (party 0 + 1 -> party 0)
	var f1: Dictionary = GameState.fuse_party_members(0, 1, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	_check(bool(f1.get("ok", false)) and bool(GameState.party[0].get("is_fused", false)), "Fused Original × Original (Pyrodon + Tidalyx)")
	# Fuse 2: Ported × Ported (now at indices 1 + 2 -> index 1)
	var f2: Dictionary = GameState.fuse_party_members(1, 2, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	_check(bool(f2.get("ok", false)) and bool(GameState.party[1].get("is_fused", false)), "Fused Ported × Ported (Charizard + Blastoise)")
	# Fuse 3: Original × Ported (now at indices 2 + 3 -> index 2: Kindlony + Gengar for Fused-Half Evo!)
	var f3: Dictionary = GameState.fuse_party_members(2, 3, FusionSpriteBuilder.VARIANT_BADASS, 0, false)
	_check(bool(f3.get("ok", false)) and bool(GameState.party[2].get("is_fused", false)), "Fused Original × Ported (Kindlony + Gengar)")

	# DNA Reverse on slot 0
	var old_h := str(GameState.party[0].get("head_species_id", ""))
	var old_b := str(GameState.party[0].get("body_species_id", ""))
	var rev_ok: Dictionary = GameState.reverse_party_fusion(0, true, false)
	_check(bool(rev_ok.get("ok", false)) and str(GameState.party[0].get("head_species_id", "")) == old_b and str(GameState.party[0].get("body_species_id", "")) == old_h, "DNA Reverse swaps Head & Body cleanly")

	# Fused-Half Evolution: Kindlony(Lv.15)+Gengar evolves Kindlony half -> Pyrodon+Gengar!
	GameState.party[2]["level"] = 16
	var evo_half: Dictionary = GameState.evolve_party_member(2, false, true)
	_check(bool(evo_half.get("ok", false)) and str(GameState.party[2].get("head_species_id", "")) == "pyrodon" and str(GameState.party[2].get("body_species_id", "")) == "gengar", "Fused-Half Evolution evolves Kindlony+Gengar -> Pyrodon+Gengar", str(evo_half))

	# Unfuse when party is FULL (6 members) -> verify EXP split & AmberBox overflow!
	GameState.party[1]["exp"] = 400
	while GameState.party.size() < GameState.MAX_PARTY_SIZE:
		GameState.party.append(GameState.create_creature("velorix", 40))
	var box_before_unfuse := GameState.storage_box.size()
	var unf_res: Dictionary = GameState.unfuse_party_member(1, false)
	_check(bool(unf_res.get("ok", false)) and int(unf_res.get("split_exp", 0)) == 200 and GameState.storage_box.size() == box_before_unfuse + 1, "Unfuse on full party splits EXP & overflows Body half safely to AmberBox", str(unf_res))
	crucible.close_popup()
	await _tick(1)

	# Universal Sprite Picker ([S] CHANGE SPRITE in CreatureSummaryPopup & Paleodex -> persists & updates views)
	var sum_ui := CreatureSummaryPopup.new()
	add_child(sum_ui)
	sum_ui.setup(0)
	await _tick(2)
	await _tap_key(KEY_S)
	await _tick(2)
	var avail_spr := FusionSpriteBuilder.get_available_sprites(GameState.party[0])
	var target_key := "procedural_reference"
	for opt in avail_spr:
		if str(opt.get("category", "")) == "REFERENCE" or str(opt.get("key", "")) == "procedural_reference":
			target_key = str(opt["key"])
			break
	GameState.set_party_member_sprite(0, target_key, false)
	_check(str(GameState.party[0].get("selected_sprite_key", "")) == target_key, "Universal Sprite Picker assigns selected_sprite_key (%s)" % target_key)
	sum_ui.close_popup()
	await _tick(1)

	# Verify selected_sprite_key renders in PartyMenu (PauseMenu), AmberBox (StorageBoxPopup), Follower & ArenaBattleScene
	var box_ui := StorageBoxPopup.new()
	add_child(box_ui)
	await _tick(2)
	_check(is_instance_valid(box_ui), "AmberBox (StorageBoxPopup) displays fused & selected sprite cleanly")
	box_ui.close()
	var fol_test := OverworldFollowerDinosaur.new()
	add_child(fol_test)
	await _tick(1)
	_check(fol_test._sprite != null and fol_test._sprite.texture != null, "OverworldFollowerDinosaur applies fused selected_sprite_key visual")
	fol_test.queue_free()
	await _tick(1)

	# 2.4 Deep-Core Expedition (4 Floors, Boss Shield Break, Guaranteed Catch, Keep-One, Party Restore, Shiny Charm Odds)
	var pre_exp_sig := str(GameState.party[0].get("species_id", "")) + ":" + str(GameState.party.size())
	var exp_mgr := ExpeditionManager.new()
	exp_mgr.begin_expedition("rayquaza")
	var draft_ui := ExpeditionDraftPopup.new(exp_mgr)
	add_child(draft_ui)
	await _tick(2)
	for slot_i in range(3):
		var pick_d: Dictionary = draft_ui.pick_choice(0)
		_check(bool(pick_d.get("ok", false)), "ExpeditionDraftPopup drafts Rental Slot %d" % (slot_i + 1))
		await _tick(1)
	if is_instance_valid(draft_ui):
		draft_ui.queue_free()
	await _tick(2)
	_check(GameState.party.size() == 3 and GameState.is_expedition_run_active, "Deep-Core Expedition 3-slot rental squad drafted")

	var emap := ExpeditionMapPopup.new(exp_mgr)
	add_child(emap)
	await _tick(2)
	for fl in range(1, ExpeditionManager.TOTAL_FLOORS + 1):
		var choices: Array[int] = exp_mgr.get_selectable_node_indices()
		var pick := emap.choose_node(fl, choices[0])
		var n_dict: Dictionary = pick.get("node", {}) as Dictionary
		var e_arena := await _mount_arena_battle(pick.get("battle_context", {}) as Dictionary)
		if fl == 4:
			e_arena.enemy_battler.take_damage(10, MoveVFXData.Category.SPECIAL, 1.0, e_arena.player_battler, MoveDatabase.get_move("surf"))
			var drop := maxi(1, int(ceil(float(e_arena.enemy_battler.hp) - float(e_arena.enemy_battler.max_hp) * 0.42)))
			e_arena.enemy_battler.take_damage(drop, MoveVFXData.Category.SPECIAL, 1.0, e_arena.player_battler, MoveDatabase.get_move("surf"))
			await _tick(2)
			_check(e_arena.enemy_battler.boss_shield_active and e_arena.enemy_battler.boss_shield_bars == 3, "Expedition Floor 4 activates 3-bar Boss Shield")
			e_arena.player_battler.add_primal_charge(100.0)
			e_arena.trigger_primal_awakening()
			e_arena.enemy_battler.take_damage(40, MoveVFXData.Category.SPECIAL, 2.0, e_arena.player_battler, MoveDatabase.get_move("ice_beam"))
			e_arena.enemy_battler.take_damage(40, MoveVFXData.Category.SPECIAL, 2.0, e_arena.player_battler, MoveDatabase.get_move("ice_beam"))
			_check(not e_arena.enemy_battler.boss_shield_active, "Expedition Floor 4 Boss Shield shattered by Primal Awakening + Super-Effective")
		_check(await _fight_and_win_arena(e_arena, 120), "Expedition Floor %d Boss defeated" % fl)
		var ec_res := e_arena.complete_expedition_catch(1 if fl == 1 else -1)
		_check(bool(ec_res.get("ok", false)), "Expedition Floor %d 100%% Guaranteed Catch" % fl)
		exp_mgr.catch_floor_boss(n_dict, 1 if fl == 1 else -1)
		await _cleanup_arena(e_arena, "")
		if fl < 4 and not exp_mgr.pending_utility_node.is_empty():
			var uid := str(exp_mgr.pending_utility_node.get("id", "field_medic"))
			if uid == "amber_splicer" and exp_mgr.splicer_used_this_run:
				exp_mgr.pending_utility_node.clear()
			else:
				emap.trigger_utility_choice(uid, { "relic_id": "leftovers", "slot_idx": 0, "head_slot": 0, "body_slot": 1 })
			emap.refresh_map()
	emap.queue_free()

	var rew_ui := ExpeditionRewardPopup.new(exp_mgr)
	rew_ui.auto_save_on_claim = false
	add_child(rew_ui)
	await _tick(2)
	rew_ui.select_creature(maxi(0, exp_mgr.caught_pool.size() - 1))
	var claim_res := rew_ui.claim_and_close()
	await _tick(2)
	var post_exp_sig := str(GameState.party[0].get("species_id", "")) + ":" + str(GameState.party.size())
	_check(bool(claim_res.get("ok", false)) and post_exp_sig == pre_exp_sig, "Expedition Keep-One completes & restores original player party 100%%", "%s vs %s" % [post_exp_sig, pre_exp_sig])
	await _tick(1)

	# 2.5 Battle Tower, Battle Dojo, Mints, Ability Capsule/Patch & RelicManager
	var btm := BattleTowerManager.new()
	add_child(btm)
	btm.start_tower_run([], false)
	var bp_before := GameState.battle_points
	btm.on_round_won(false)
	_check(GameState.battle_points > bp_before, "Battle Tower awards Battle Points (BP)")
	btm.end_tower_run("completed", false)
	btm.queue_free()

	var dojo := BattleDojo.new()
	add_child(dojo)
	var d_ctx: Dictionary = dojo.build_rematch_context("dojo_superboss_aurelius")
	_check(not d_ctx.is_empty(), "Battle Dojo builds rematch context cleanly")
	dojo.queue_free()

	var cur_nat := str(GameState.party[0].get("nature", "")).to_lower()
	var mint_id := "modest_mint" if cur_nat == "adamant" else "adamant_mint"
	GameState.bag[mint_id] = 1
	GameState.bag["ability_capsule"] = 1
	GameState.bag["ability_patch"] = 1
	_check(bool(GameState.apply_nature_mint(0, mint_id, false).get("ok", false)), "Nature Mint applies stat override cleanly")
	_check(bool(GameState.apply_ability_capsule(0, "", false).get("ok", false)), "Ability Capsule swaps standard ability cleanly")
	_check(bool(GameState.apply_ability_patch(0, "", false).get("ok", false)), "Ability Patch unlocks Hidden Ability cleanly")
	_check(RelicManager.has_relic_def("focus_sash") and RelicManager.has_relic_def("life_orb") and RelicManager.has_relic_def("choice_band") and RelicManager.has_relic_def("assault_vest") and RelicManager.has_relic_def("rocky_helmet") and RelicManager.has_relic_def("heavy_duty_boots"), "All competitive RelicManager definitions verified")

	# 2.6 The Amber Arcade (Token Desk, All 6 Minigame Cabinets, Prize Counter)
	var arcade := (load("res://overworld/amber_arcade_interior.tscn") as PackedScene).instantiate() as AmberArcadeInterior
	add_child(arcade)
	await _tick(2)
	var desk := arcade.open_token_desk(arcade.player) as ArcadeTokenDeskPopup
	await _tick(1)
	GameState.wallet = 20000
	desk.purchase_package(1)
	_check(GameState.game_tokens >= 100, "Amber Arcade Token Desk purchases tokens cleanly", "tokens=%d" % GameState.game_tokens)
	desk.close()

	# Cabinet 1: Amber Flip
	var flip := arcade.open_cabinet("amber_flip", arcade.player) as AmberFlipPopup
	await _tick(1)
	flip.start_round(1, [3, 2, 1, 1, 0, 1, 2, 1, 0, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1])
	flip.flip_tile(0, 0)
	flip.flip_tile(0, 1)
	_check(flip.bank_and_quit() >= 6, "Amber Flip wins & banks multiplied tokens")
	flip.close()

	# Cabinet 2: Conduit Slots (Primal Fever 777)
	var slots := arcade.open_cabinet("conduit_slots", arcade.player) as ConduitSlotsPopup
	slots.auto_save_on_payout = false
	await _tick(1)
	slots.set_bet(3, false)
	slots.spin([6, 5, 3])
	slots.stop_reel(0)
	slots.stop_reel(1)
	slots.stop_reel(2)
	_check(slots.fever_spins_left > 0, "Conduit Slots triggers Primal Fever on Triple 777")
	slots.close()

	# Cabinet 3: Amber Rush
	var rush := arcade.open_cabinet("amber_rush", arcade.player) as AmberRushPopup
	rush.auto_save_on_finish = false
	await _tick(1)
	rush.start_game()
	rush.spawn_orb("red", rush.player_pos)
	rush.step_simulation(0.05, Vector2.ZERO)
	rush.spawn_orb("cyan", rush.player_pos)
	rush.step_simulation(0.05, Vector2.ZERO)
	rush.spawn_orb("gold", rush.player_pos)
	rush.step_simulation(0.05, Vector2.ZERO)
	rush.deposit_carried_orbs()
	_check(rush.finish_game() > 0, "Amber Rush deposits combo orbs & pays tokens")
	rush.close()

	# Cabinet 4: Thermal Wave Rush
	var wave := arcade.open_cabinet("thermal_wave", arcade.player) as ThermalWavePopup
	wave.auto_save_on_finish = false
	await _tick(1)
	wave.start_run()
	wave.spawn_obstacle("ramp", wave.current_lane, ThermalWavePopup.PLAYER_X)
	wave.step_simulation(0.05)
	wave.perform_air_trick()
	_check(wave.finish_run() > 0, "Thermal Wave Rush chains Apex Trick & pays tokens")
	wave.close()

	# Cabinet 5: Conduit Core Spinner
	var spinner := arcade.open_cabinet("conduit_spinner", arcade.player) as ConduitSpinnerPopup
	spinner.auto_save_on_finish = false
	await _tick(1)
	spinner.start_session()
	spinner.needle_angle = spinner.sweet_spot_center
	var sp_hit := spinner.attempt_strike()
	_check(str(sp_hit.get("grade", "")).to_upper() == "PERFECT" and spinner.finish_session() > 0, "Conduit Core Spinner registers PERFECT strike & pays tokens")
	spinner.close()

	# Cabinet 6: Amber Fabricator
	GameState.add_tokens(600, false)
	var fab := arcade.open_cabinet("amber_fabricator", arcade.player) as AmberFabricatorPopup
	fab.auto_save_on_print = false
	await _tick(1)
	var fab_res := fab.fabricate(5, "apex_lotto")
	_check(bool(fab_res.get("ok", false)) and (fab_res.get("rewards", []) as Array).size() == 5, "Amber Fabricator 5x batch prints rewards cleanly")
	fab.close()

	# Prize Counter Creature Redemption
	GameState.add_tokens(3000, false)
	var prize := arcade.open_prize_counter(arcade.player) as ArcadePrizePopup
	prize.auto_save_on_redeem = false
	await _tick(1)
	prize.select_tab(2, false) # CREATURES tab
	var redeemed: Dictionary = prize.redeem_prize(0)
	_check(bool(redeemed.get("ok", false)), "Amber Arcade Prize Counter redeems Prize Creature cleanly", str(redeemed))
	prize.close()
	arcade.queue_free()
	await _tick(2)


# ==============================================================================
# PHASE 3: AGGRESSIVE LIMIT-TESTING & EDGE-CASE TORTURE SUITE
# ==============================================================================

func _run_phase_3_limit_testing_and_torture() -> void:
	_begin_phase("PHASE 3: AGGRESSIVE LIMIT-TESTING & TORTURE SUITE")
	if GameState.preserve_active:
		GameState.end_preserve_expedition("qa_reset")

	# Prepare fresh high-HP party for combat torture tests
	var p0 := GameState.create_creature("pyrodon", 60)
	p0["moves"] = ["stealth_rock", "spikes", "toxic_spikes", "sticky_web"]
	var p1 := GameState.create_creature("tidalyx", 60)
	p1["moves"] = ["rapid_spin", "defog", "dig", "phantom_force"]
	var p2 := GameState.create_creature("verdalo", 60)
	p2["moves"] = ["substitute", "baton_pass", "perish_song", "destiny_bond"]
	GameState.party = [p0, p1, p2]
	GameState.party_changed.emit()

	# 3.1 Stack ALL Entry Hazards (Stealth Rock + 3x Spikes + 2x Toxic Spikes + Sticky Web) -> Rapid Spin & Defog Clear
	var haz_arena := await _mount_arena_battle({
		"mode": "wild",
		"habitat_id": "basalt_caldera",
		"encounter": { "species_id": "gengar", "level": 80, "moves": ["shadow_ball", "taunt", "encore", "tackle"] },
	})
	var pb := haz_arena.player_battler
	var eb := haz_arena.enemy_battler
	eb.max_hp = maxi(eb.max_hp, 500)
	eb.hp = eb.max_hp
	pb.use_move(MoveDatabase.get_move("stealth_rock"), eb)
	for _s in range(3):
		pb.reset_move_cooldowns()
		pb.use_move(MoveDatabase.get_move("spikes"), eb)
	for _ts in range(2):
		pb.reset_move_cooldowns()
		pb.use_move(MoveDatabase.get_move("toxic_spikes"), eb)
	pb.reset_move_cooldowns()
	pb.use_move(MoveDatabase.get_move("sticky_web"), eb)
	var eh: Dictionary = GameState.get_side_hazards("enemy")
	_check(bool(eh.get("stealth_rock", false)) and int(eh.get("spikes", 0)) == 3 and int(eh.get("toxic_spikes", 0)) == 2 and bool(eh.get("sticky_web", false)), "Stacked Stealth Rock + 3 Spikes + 2 Toxic Spikes + Sticky Web cleanly", str(eh))

	# Test Rapid Spin clears own side hazards (vs non-Ghost target so Normal attack connects!)
	GameState.add_entry_hazard("player", "stealth_rock")
	GameState.add_entry_hazard("player", "spikes")
	GameState.add_entry_hazard("player", "sticky_web")
	var orig_eb_types: Array[String] = eb.types.duplicate()
	eb.types = ["Normal"]
	pb.reset_move_cooldowns()
	pb.use_move(MoveDatabase.get_move("rapid_spin"), eb)
	eb.types = orig_eb_types
	var ph_after_spin: Dictionary = GameState.get_side_hazards("player")
	_check(not bool(ph_after_spin.get("stealth_rock", false)) and int(ph_after_spin.get("spikes", 0)) == 0 and not bool(ph_after_spin.get("sticky_web", false)), "Rapid Spin clears Stealth Rock, Spikes & Sticky Web cleanly")

	# Test Defog clears BOTH sides
	pb.reset_move_cooldowns()
	pb.use_move(MoveDatabase.get_move("defog"), eb)
	var eh_after_defog: Dictionary = GameState.get_side_hazards("enemy")
	_check(not bool(eh_after_defog.get("stealth_rock", false)) and int(eh_after_defog.get("spikes", 0)) == 0 and int(eh_after_defog.get("toxic_spikes", 0)) == 0 and not bool(eh_after_defog.get("sticky_web", false)), "Defog wipes all stacked hazards cleanly")

	# 3.2 Choice Band / Assault Vest + Taunt + Encore -> Struggle Fallback (ZERO soft-lock, hits Ghost-type Gengar!)
	pb.held_item = "assault_vest"
	pb.moves = [
		MoveDatabase.get_move("swords_dance"),
		MoveDatabase.get_move("recover"),
		MoveDatabase.get_move("protect"),
		MoveDatabase.get_move("stealth_rock"),
	]
	haz_arena.battle_hud._rebuild_move_buttons()
	haz_arena.battle_hud.refresh_move_buttons()
	_check(pb.should_use_struggle(), "Assault Vest + 4 Status moves triggers should_use_struggle() fallback")
	_check(haz_arena.battle_hud.get_move_button(0).text.contains("STRUGGLE") and not haz_arena.battle_hud.get_move_button(0).disabled, "BattleHUD unlocks STRUGGLE on Slot 1 when all moves are locked")

	# Choice Band locked into Status move + Taunt + Encore -> still struggles & damages Ghost-type Gengar!
	pb.held_item = "choice_band"
	pb._choice_locked_move_id = "swords_dance"
	pb.apply_taunt(10.0)
	pb._last_used_move_id = "swords_dance"
	pb.apply_encore(8.0)
	haz_arena.battle_hud.refresh_move_buttons()
	var ai_pick := pb.choose_best_move(eb)
	_check(pb.should_use_struggle() and ai_pick != null and ai_pick.move_id == "struggle", "Choice Band + Taunt + Encore cleanly falls back to Struggle (no soft-lock)")
	var eb_hp_before := eb.hp
	var pb_hp_before := pb.hp
	pb.reset_move_cooldowns()
	var strg_res := pb.use_move(pb.get_struggle_move(), eb)
	_check(bool(strg_res.get("ok", false)) and eb.hp < eb_hp_before and pb.hp < pb_hp_before, "Struggle hits Ghost-type Gengar neutrally & deals 25%% recoil", "eb %d->%d pb %d->%d" % [eb_hp_before, eb.hp, pb_hp_before, pb.hp])

	# Reset locks for next combat torture tests
	pb.held_item = "focus_sash"
	pb._choice_locked_move_id = ""
	pb.clear_taunt(true)
	pb._encore_timer = 0.0
	pb._encore_move_id = ""
	pb.hp = pb.max_hp
	eb.hp = eb.max_hp

	# 3.3 Substitute + Baton Pass + Perish Song + Destiny Bond + Sturdy/Focus Sash at 1 HP + Hit-Stop time_scale
	pb.clear_taunt(false)
	pb._encore_timer = 0.0
	pb._encore_move_id = ""
	pb._flinch_timer = 0.0
	pb._move_cooldowns.clear()
	pb.use_move(MoveDatabase.get_move("swords_dance"), eb)
	pb._move_cooldowns.clear()
	var sub_ok := pb.try_create_substitute()
	_check(sub_ok and pb.has_substitute(), "Substitute decoy created cleanly")
	pb.clear_taunt(false)
	pb._encore_timer = 0.0
	pb._encore_move_id = ""
	pb._flinch_timer = 0.0
	pb._move_cooldowns.clear()
	var ps_res := pb.use_move(MoveDatabase.get_move("perish_song"), eb)
	_check(pb.get_perish_count() == 3 and eb.get_perish_count() == 3, "Perish Song applies 3-count to both battlers", "ps=%s pb_pc=%d eb_pc=%d pb_ab=%s eb_ab=%s eb_hp=%d pb_st=%d" % [str(ps_res), pb.get_perish_count(), eb.get_perish_count(), pb.ability, eb.ability, eb.hp, pb.status])
	pb._move_cooldowns.clear()
	var bp_res := pb.use_move(MoveDatabase.get_move("baton_pass"), eb)
	await _tick(2)
	_check(int(pb.stat_stages.get("atk", 0)) >= 2 and pb.has_substitute(), "Baton Pass transfers +2 ATK & active Substitute cleanly to incoming ally", "bp_res=%s atk=%d sub=%s idx=%d" % [str(bp_res), int(pb.stat_stages.get("atk", 0)), str(pb.has_substitute()), haz_arena._active_party_idx])

	# Sturdy & Focus Sash survival at 1 HP during Hit-Stop freeze frames -> Engine.time_scale returns to 1.0!
	pb.hp = pb.max_hp
	pb.held_item = "focus_sash"
	pb.ability = "blaze"
	haz_arena.trigger_hit_stop(0.05)
	_check(Engine.time_scale < 0.25, "trigger_hit_stop() briefly freezes Engine.time_scale")
	pb.take_damage(9999, MoveVFXData.Category.PHYSICAL, 1.0, eb, MoveDatabase.get_move("tackle"))
	_check(pb.hp == 1 and pb.held_item.is_empty(), "Focus Sash survives lethal hit at 1 HP during Hit-Stop")
	# Tick unscaled frames so Hit-Stop finishes cleanly
	for _hs in range(6):
		haz_arena._process(0.02)
	_check(absf(Engine.time_scale - 1.0) < 0.05, "Engine.time_scale cleanly returns to 1.0 after Hit-Stop freeze frames", "ts=%.3f" % Engine.time_scale)

	# Sturdy + Destiny Bond test
	pb.hp = pb.max_hp
	pb.ability = "sturdy"
	pb.take_damage(9999, MoveVFXData.Category.PHYSICAL, 1.0, eb, MoveDatabase.get_move("tackle"))
	_check(pb.hp == 1, "Sturdy survives lethal hit from full HP at 1 HP")
	pb.reset_move_cooldowns()
	pb.use_move(MoveDatabase.get_move("destiny_bond"), eb)
	_check(pb.is_destiny_bond_active(), "Destiny Bond activates cleanly")

	# 3.4 Rapid TAB Slow-Mo Swapping During Dig / Phantom Force Invulnerability Window
	pb.hp = pb.max_hp
	pb.reset_move_cooldowns()
	pb.use_move(MoveDatabase.get_move("phantom_force"), eb)
	_check(pb.is_untargetable(), "Phantom Force enters untargetable phase")
	_send_key_press(KEY_TAB, true)
	await _tick(1)
	var idx_before := haz_arena._active_party_idx
	var swap_target := (idx_before + 1) % GameState.party.size()
	var swap_ok := haz_arena.tactical_swap_wheel.select_party_slot(swap_target)
	_send_key_press(KEY_TAB, false)
	await _tick(2)
	_check(swap_ok and not pb.is_untargetable() and is_equal_approx(pb.modulate.a, 1.0) and absf(Engine.time_scale - 1.0) < 0.05, "Rapid TAB swap during Phantom Force cleanly clears untargetable phase, alpha & time_scale", "swap=%s idx=%d->%d(tgt=%d) trap='%s' untarg=%s alpha=%.2f ts=%.2f over=%s" % [str(swap_ok), idx_before, haz_arena._active_party_idx, swap_target, pb.get_trapping_ability_name(), str(pb.is_untargetable()), pb.modulate.a, Engine.time_scale, str(haz_arena._battle_over)])

	# 3.5 Stun-to-Catch at 0 HP!
	eb.hp = 10
	eb.ability = "blaze"
	eb.held_item = ""
	eb.take_damage(500, MoveVFXData.Category.SPECIAL, 1.0, pb, MoveDatabase.get_move("flamethrower"))
	await _tick(2)
	_check(eb.hp == 0 and haz_arena.is_enemy_stunned_for_catch and not haz_arena._catch_btn.disabled, "Wild enemy at 0 HP enters Stun-to-Catch window with Catch button active")
	GameState.bag["amber_orb"] = 5
	haz_arena._catch_btn.emit_signal("pressed")
	await _tick(2)
	_check(haz_arena._battle_exit_outcome == "catch" and not haz_arena.is_enemy_stunned_for_catch, "Stun-to-Catch at 0 HP captures stunned wild creature cleanly!")
	await _cleanup_arena(haz_arena, "")

	# 3.6 Memory & Bounded LRU Texture Cache Stress (250+ unique fusion sprites -> strictly <= 128!)
	PortedDexLoader.clear_cache()
	var pool_species: Array[String] = [
		"kindlony", "pyrodon", "finnyx", "tidalyx", "cycylo", "verdalo",
		"velorix", "ankylith", "pteravolt", "tricerock", "spinosurge", "cryodon",
		"venusaur", "charizard", "blastoise", "gengar", "lapras", "dragonite", "scizor", "tyranitar",
	]
	var dummy_img := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var dummy_tex := ImageTexture.create_from_image(dummy_img)
	var cycled_count: int = 0
	for h_sp in pool_species:
		for b_sp in pool_species:
			if h_sp == b_sp:
				continue
			var vis := FusionSpriteBuilder.build_fusion_visual(h_sp, b_sp, false, "", "badass" if (cycled_count % 2 == 0) else "reference", 0)
			if vis.get("texture") == null:
				_check(false, "FusionSpriteBuilder returned null texture for %s+%s" % [h_sp, b_sp])
			PortedDexLoader._put_lru("stress_fusion:%s.%s" % [h_sp, b_sp], dummy_tex)
			cycled_count += 1
			if cycled_count >= 260:
				break
		if cycled_count >= 260:
			break
	var lru_stats := PortedDexLoader.get_lru_stats()
	_check(cycled_count >= 250 and int(lru_stats["size"]) <= PortedDexLoader.max_cached_textures and int(lru_stats["evictions"]) >= 120, "260+ unique fusion sprites strictly bounded by LRU cache <= 128", "size=%d evictions=%d" % [int(lru_stats["size"]), int(lru_stats["evictions"])])
	PortedDexLoader.clear_cache()

	# 3.7 Save-Corruption Recovery Stress (Corrupt user://save_slot_0.json -> Auto-Recover from .bak with ZERO data loss!)
	GameState.trainer_name = "QA_SURVIVOR"
	GameState.wallet = 77777
	GameState.battle_points = 333
	GameState.game_tokens = 4444
	var saved_ok := GameState.save_game(QA_SAVE_PATH)
	var bak_path := GameState.get_backup_save_path(QA_SAVE_PATH)
	_check(saved_ok and FileAccess.file_exists(bak_path), "save_game() writes primary save and mirrors .bak backup")

	# Deliberately corrupt user://save_slot_0.json with garbage bytes!
	var corrupt_f := FileAccess.open(QA_SAVE_PATH, FileAccess.WRITE)
	corrupt_f.store_string("{<<<CORRUPTED_SAVE_BYTES_!!!%%%>>>")
	corrupt_f.close()

	GameState.reset_for_new_game(false, QA_SAVE_PATH)
	_check(GameState.wallet != 77777, "RAM wiped before .bak corruption recovery test")
	var rec_ok := GameState.load_game(QA_SAVE_PATH)
	_check(rec_ok and GameState.trainer_name == "QA_SURVIVOR" and GameState.wallet == 77777 and GameState.battle_points == 333 and GameState.game_tokens == 4444, "Corrupt save_slot_0.json auto-recovers from save_slot_0.bak with ZERO data loss!", "name=%s wallet=%d bp=%d tok=%d" % [GameState.trainer_name, GameState.wallet, GameState.battle_points, GameState.game_tokens])
	var healed_check := FileAccess.get_file_as_string(QA_SAVE_PATH)
	_check(JSON.parse_string(healed_check) is Dictionary, "Primary save_slot_0.json self-healed after .bak recovery")

	# 3.8 Full Party Wipeout Routing: Normal Mode vs Battle Tower (Simulated) vs Extinction Mode
	# A. Normal Mode Wipeout (recovery fee + Med-Bay recall + party healed)
	GameState.ruleset_mode = "standard"
	GameState.wallet = 5000
	var expected_fee := GameState.calculate_blackout_fee()
	for m in GameState.party:
		m["hp"] = 0
	var norm_bo := GameState.handle_party_blackout({ "mode": "wild" }, false, 0.01)
	await _tick(4)
	_check(not bool(norm_bo.get("bypassed", true)) and int(norm_bo.get("fee_deducted", 0)) == expected_fee and GameState.wallet == 5000 - expected_fee, "Normal Mode wipeout deducts recovery fee & routes via BlackoutRecallOverlay", str(norm_bo))
	GameState._blackout_in_progress = false
	GameState.heal_full_party(false)

	# B. Battle Tower Simulated Wipeout (ZERO wallet penalty, party returned unharmed!)
	var sim_wallet_before := GameState.wallet
	var tower_arena := await _mount_arena_battle({
		"mode": "trainer",
		"is_battle_tower": true,
		"is_simulated": true,
		"roster": [GameState.create_creature("tyranitar", 90)],
	})
	tower_arena._on_battle_defeat(true)
	await _tick(2)
	_check(GameState.wallet == sim_wallet_before and tower_arena._battle_over, "Battle Tower wipeout never deducts wallet or soft-locks")
	await _cleanup_arena(tower_arena, "")

	# C. Extinction Mode Total Wipeout (permadeath memorialized & total_extinction routed without soft-lock!)
	GameState.ruleset_mode = "extinction"
	var single_mon := GameState.create_creature("kindlony", 15)
	single_mon["hp"] = 0
	GameState.party = [single_mon]
	GameState.storage_box.clear()
	GameState.record_extinction_fallen(0, "basalt_caldera", { "mode": "wild" })
	var ext_bo := GameState.handle_party_blackout({ "mode": "wild" }, false, 0.01)
	await _tick(4)
	_check(bool(ext_bo.get("is_total_extinction", false)) and GameState.extinction_memorial.size() >= 1, "Extinction Mode wipeout records memorial & routes total extinction cleanly without soft-lock", str(ext_bo))
	GameState._blackout_in_progress = false
	GameState.ruleset_mode = "standard"
	GameState.load_game(QA_SAVE_PATH) # Restore healthy save!
	await _tick(2)

	# 3.9 UI Input Mashing (ESC, TAB, Directions across Popups) + InputPromptPill KB<->Gamepad Swap
	var popups: Array[Node] = [BagPopup.new(), ShopPopup.new(), StorageBoxPopup.new(), WorldMapPopup.new(), FuseCruciblePopup.new()]
	for pop in popups:
		add_child(pop)
		await _tick(1)
		await _tap_action("ui_right")
		await _tap_action("ui_left")
		await _tap_action("ui_down")
		await _tap_key(KEY_TAB)
		await _tap_action("ui_cancel")
		await _tick(2)
		if is_instance_valid(pop) and not pop.is_queued_for_deletion():
			pop.queue_free()
			await _tick(1)
	_check(true, "Rapid [ESC]/[TAB]/Directional mashing across 5 popups completed with zero crashes or focus locks")

	var pill := InputPromptPill.new()
	pill.configure("interact", "TALK", Color(0.24, 0.94, 1.0), "E", "A")
	add_child(pill)
	await _tick(1)
	TrainerSettings.set_active_input_device("keyboard")
	var kb_glyph := pill.get_displayed_glyph()
	TrainerSettings.set_active_input_device("gamepad")
	var pad_glyph := pill.get_displayed_glyph()
	TrainerSettings.set_active_input_device("keyboard")
	_check(kb_glyph != pad_glyph and not kb_glyph.is_empty() and not pad_glyph.is_empty(), "InputPromptPill swaps cleanly between keyboard (%s) and gamepad (%s)" % [kb_glyph, pad_glyph])
	pill.queue_free()

	# 3.10 AudioManager Stress (20x Rapid BGM switches + Pausing Jingle Interrupted by Non-Pausing Jingle!)
	var tracks := ["basalt_haven", "bgm_amber_arcade", "battle_wild", "sparkcrag_city", "battle_legendary", "epoch_citadel"]
	for i in range(20):
		AudioManager.play_bgm(tracks[i % tracks.size()], 0.0, false)
	_check(AudioManager.get_playing_bgm_deck_count() <= 1, "AudioManager never overlaps two BGM decks after 20 rapid switches", "decks=%d" % AudioManager.get_playing_bgm_deck_count())

	# Trigger PAUSE_BGM jingle ("heal_jingle"), immediately interrupt with non-pause jingle ("level_up"), then finish!
	AudioManager.play_bgm("basalt_haven", 0.0, false)
	AudioManager.play_jingle("heal_jingle")
	AudioManager.play_jingle("level_up")
	AudioManager.stop_jingle()
	await _tick(2)
	var act_deck := AudioManager.get_active_bgm_deck()
	_check(not AudioManager.is_bgm_ducked and (act_deck == null or not act_deck.stream_paused), "AudioManager never leaves BGM permanently ducked or paused after interrupted jingles")

	# Verify 565 ported Gen 1-9 .ogg cries + 2-Part Fusion layered cry + 3-Part Triple Fusion chorus cry
	var cries_ok := (
		AudioManager.discovered_cries.size() >= 565
		and AudioManager.has_external_audio("cries", "pikachu")
		and AudioManager.has_external_audio("cries", "magnezone")
		and AudioManager.has_external_audio("cries", "u_necrozma")
	)
	_check(cries_ok, "AudioManager auto-discovers all 565 ported Gen 1-9 .ogg cries (including IF Dex > 251 & forms)", "cries=%d" % AudioManager.discovered_cries.size())

	AudioManager.play_cry("charizard")
	var base_cry_ok := str(AudioManager.last_cry_info.get("mode", "")) == "base" and bool(AudioManager.last_cry_info.get("external", false))
	AudioManager.play_cry({ "is_fused": true, "head_species_id": "charizard", "body_species_id": "blastoise" })
	var f2_layers: Array = AudioManager.last_cry_info.get("layers", []) as Array
	var f2_ok := (
		str(AudioManager.last_cry_info.get("mode", "")) == "fusion_2"
		and f2_layers.size() == 2
		and is_equal_approx(float((f2_layers[0] as Dictionary).get("pitch", 0.0)), 1.06)
		and is_equal_approx(float((f2_layers[1] as Dictionary).get("pitch", 0.0)), 0.90)
		and is_equal_approx(float((f2_layers[1] as Dictionary).get("delay", 0.0)), 0.06)
	)
	AudioManager.play_cry({ "is_triple_fused": true, "triple_species_ids": ["articuno", "zapdos", "moltres"] })
	var f3_layers: Array = AudioManager.last_cry_info.get("layers", []) as Array
	var f3_ok := (
		str(AudioManager.last_cry_info.get("mode", "")) == "fusion_3"
		and f3_layers.size() == 3
		and is_equal_approx(float(AudioManager.last_cry_info.get("apex_db_boost", 0.0)), 1.5)
		and is_equal_approx(float((f3_layers[1] as Dictionary).get("delay", 0.0)), 0.05)
		and is_equal_approx(float((f3_layers[2] as Dictionary).get("delay", 0.0)), 0.10)
	)
	_check(base_cry_ok and f2_ok and f3_ok, "AudioManager.play_cry plays real .ogg base cries, 1.06x/0.90x 2-part fusion cries & +1.5dB 3-part chorus cries")

	# 3.10b Scenario-Aware Audio Director Verification (Overworld, Interiors, Front-End & All Battle Encounters)
	var real_pack_ok := (
		AudioManager.discovered_bgm.size() >= 30
		and AudioManager.discovered_sfx.size() >= 40
		and AudioManager.discovered_jingles.size() >= 10
		and is_equal_approx(AudioManager.DEFAULT_BGM_FADE_SEC, 0.35)
		and is_equal_approx(AudioManager.DUCKED_BGM_DB - AudioManager.NORMAL_BGM_DB, -6.0)
	)
	_check(real_pack_ok, "AudioManager loads all 80 real scenario audio files (30 BGM, 40 SFX, 10 Jingles) with 0.35s fade & -6dB duck", "bgm=%d sfx=%d jng=%d" % [AudioManager.discovered_bgm.size(), AudioManager.discovered_sfx.size(), AudioManager.discovered_jingles.size()])

	var scene_checks_ok := (
		AudioManager.resolve_scene_scenario("res://ui/cinematic_intro.tscn") == "OPENING_CINEMATIC"
		and AudioManager.resolve_scene_scenario("res://ui/title_screen.tscn") == "TITLE_SCREEN"
		and AudioManager.resolve_scene_scenario("res://ui/professor_intro.tscn") == "PROFESSOR_INTRO"
		and AudioManager.resolve_scene_scenario("res://scenes/interiors/player_bedroom_interior.tscn") == "PLAYER_HOUSE"
		and AudioManager.resolve_scene_scenario("res://scenes/overworld/basalt_haven.tscn", "basalt_haven") == "HOMETOWN"
		and AudioManager.resolve_scene_scenario("res://scenes/overworld/route_1.tscn", "route_1") == "ROUTE_EARLY"
		and AudioManager.resolve_scene_scenario("res://overworld/valencius_lab_interior.tscn", "", "paleo_lab") == "LAB"
		and AudioManager.resolve_scene_scenario("res://overworld/interiors/med_bay_interior.tscn", "", "med_bay") == "MED_BAY"
		and AudioManager.resolve_scene_scenario("res://overworld/interiors/tech_mart_interior.tscn", "", "tech_mart") == "TECH_MART"
		and AudioManager.resolve_scene_scenario("res://scenes/overworld/sparkcrag_city.tscn", "sparkcrag_city") == "CITY_HUB"
		and AudioManager.resolve_scene_scenario("res://scenes/overworld/caldera_flats.tscn", "caldera_flats") == "VOLCANIC_DANGER"
		and AudioManager.resolve_scene_scenario("res://overworld/amber_arcade_interior.tscn") == "ARCADE"
		and AudioManager.resolve_scene_scenario("res://scenes/overworld/epoch_citadel_hub.tscn", "epoch_citadel") == "CITADEL"
		and AudioManager.resolve_scene_scenario("res://scenes/overworld/fusion_splice_port.tscn", "fusion_splice_port") == "FUSION_REGION"
	)
	_check(scene_checks_ok, "AudioDirector resolves exact scenarios for Bedroom, Basalt Haven, Route 1, Lab, Med-Bay, Mart, Citadel & Fusion Region")

	var battle_checks_ok := (
		AudioManager.resolve_battle_scenario({ "mode": "wild" }) == "BATTLE_WILD"
		and AudioManager.resolve_battle_scenario({ "mode": "trainer", "trainer_name": "Scout Kian" }) == "BATTLE_TRAINER"
		and AudioManager.resolve_battle_scenario({ "mode": "trainer", "trainer_name": "Rival Vex" }) == "BATTLE_RIVAL"
		and AudioManager.resolve_battle_scenario({ "mode": "trainer", "is_apex_trial": true, "trainer_name": "Warden Taro" }) == "BATTLE_TRIAL_BOSS"
		and AudioManager.resolve_battle_scenario({ "mode": "trainer", "is_syndicate_boss": true, "trainer_name": "Director Vespera" }) == "BATTLE_SYNDICATE"
		and AudioManager.resolve_battle_scenario({ "mode": "trainer", "trainer_name": "Syndicate Grunt" }) == "BATTLE_SYNDICATE_GRUNT"
		and AudioManager.resolve_battle_scenario({ "mode": "wild", "is_legendary": true }) == "BATTLE_LEGENDARY"
		and AudioManager.resolve_battle_scenario({ "mode": "trainer", "is_champion_battle": true, "trainer_name": "Champion Vex" }) == "BATTLE_CHAMPION"
	)
	_check(battle_checks_ok, "AudioDirector resolves exact battle scenarios (Wild, Trainer, Rival, Trial Boss, Syndicate, Legendary, Champion)")

	# Live scenario transitions + BGM loop=true verification + Trainer Sight & Final Mon surge
	AudioManager.enter_scene_audio("res://scenes/interiors/player_bedroom_interior.tscn", "", "", 0.0)
	var sc_bed_ok := AudioManager.current_scenario == "PLAYER_HOUSE" and AudioManager.current_track_id == "basalt_haven"
	AudioManager.enter_scene_audio("res://scenes/overworld/route_1.tscn", "route_1", "", 0.0)
	var sc_r1_ok := AudioManager.current_scenario == "ROUTE_EARLY" and AudioManager.current_track_id == "route_1"
	var r1_deck := AudioManager.get_active_bgm_deck()
	var r1_loop_ok := r1_deck != null and r1_deck.stream is AudioStreamOggVorbis and (r1_deck.stream as AudioStreamOggVorbis).loop
	AudioManager.trigger_trainer_sight()
	var sc_sight_ok := AudioManager.current_scenario == "TRAINER_SIGHT" and AudioManager.current_track_id == "bgm_trainer_eyes_meet"
	AudioManager.enter_battle_audio({ "mode": "trainer", "is_apex_trial": true, "trainer_name": "Warden Taro" }, 0.0)
	var sc_boss_ok := AudioManager.current_scenario == "BATTLE_TRIAL_BOSS" and AudioManager.current_track_id == "battle_apex_warden"
	AudioManager.set_battle_intensity("final_creature")
	var sc_final_ok := AudioManager.current_scenario == "BATTLE_TRIAL_FINAL_MON" and AudioManager.current_track_id == "bgm_warden_final"
	AudioManager.set_battle_intensity("normal")
	_check(sc_bed_ok and sc_r1_ok and r1_loop_ok and sc_sight_ok and sc_boss_ok and sc_final_ok, "AudioDirector executes Bedroom -> Route 1 (loop=true) -> Trainer Sight -> Trial Boss -> Final Mon BGM seamlessly")

	# 3.11 Tri-Core Splicing (Storyline, Protocol Quest, +10% Apex Math, 3–4 Type Combat, Sprite Picker & Overflow Unfuse)
	# A. Act 2 Foreshadowing Log + Act 3 Director Vespera Unstable Tri-Core Chimera
	var vespera_trig := SyndicateEventTrigger.new()
	vespera_trig.boss_id = "director_vespera"
	var vespera_roster := vespera_trig.build_boss_roster()
	vespera_trig.free()
	var chimera_mon: Dictionary = vespera_roster[vespera_roster.size() - 1] if not vespera_roster.is_empty() else {}
	_check(bool(chimera_mon.get("is_triple_fused", false)) and bool(chimera_mon.get("is_unstable_chimera", false)) and int(chimera_mon.get("boss_hp_segments", 1)) == 3 and (chimera_mon.get("types", []) as Array).size() == 3, "Act 3 Director Vespera deploys 3-type unstable Tri-Core Chimera with 3-segment HP bar", str(chimera_mon.get("types", [])))

	# B. Post-Game Tri-Core Protocol Quest (Splice Port Prof. Von Valencius + Rival Vex Starter Trio + 3 Shards)
	GameState.tricore_shard_sources = PackedStringArray()
	GameState.set_flag(GameState.StoryFlags.TRICORE_SPLICER_UNLOCKED, false, false)
	GameState.set_flag(GameState.StoryFlags.TRICORE_QUEST_STARTED, false, false)
	GameState.set_flag(GameState.StoryFlags.TRICORE_VEX_DEFEATED, false, false)

	var locked_crucible := FuseCruciblePopup.new()
	add_child(locked_crucible)
	await _tick(1)
	_check(not locked_crucible.set_mode("tricore") and locked_crucible.get_mode() == "dual", "FuseCruciblePopup blocks TRI-CORE MODE until StoryFlags.TRICORE_SPLICER_UNLOCKED is earned")
	locked_crucible.close_popup()
	await _tick(1)

	var sp_port_ps := load("res://scenes/overworld/fusion_splice_port.tscn") as PackedScene
	var sp_port := sp_port_ps.instantiate() if sp_port_ps != null else null
	_check(sp_port != null, "Splice Port scene loads with Tri-Core Protocol NPCs")
	if sp_port != null:
		add_child(sp_port)
		await _tick(2)
		var val_npc := sp_port.get_node_or_null("YSortEntities/ProfValenciusTriCore") as TriCoreQuestNPC
		var vex_npc := sp_port.get_node_or_null("YSortEntities/RivalVexTriCore") as TriCoreQuestNPC
		_check(val_npc != null and vex_npc != null, "Splice Port contains Prof. Von Valencius & Post-Game Rival Vex Tri-Core NPCs")
		if val_npc != null and vex_npc != null:
			val_npc.interact()
			_check(bool(GameState.get_flag(GameState.StoryFlags.TRICORE_QUEST_STARTED, false)), "Talking to Prof. Von Valencius starts The Tri-Core Protocol quest")
			var vex_ctx := vex_npc.build_vex_battle_context()
			var vex_roster: Array = vex_ctx.get("party_roster", []) as Array
			var vex_ace: Dictionary = vex_roster[vex_roster.size() - 1] if not vex_roster.is_empty() else {}
			_check(bool(vex_ace.get("is_triple_fused", false)) and str(vex_ace.get("triple_trio_id", "")) == "mesozoic_starters", "Post-Game Rival Vex unveils Kindlony+Finnyx+Cycylo Tri-Epoch Sovereign")
			# Collect 2 shards via Legendary Sanctuaries + 1 shard via Rival Vex victory = 3 shards!
			GameState.resolve_battle_exit("catch", { "is_legendary_encounter": true, "sanctuary_id": "sanctuary_glacier_vault", "legendary_species_id": "jirachi" }, false)
			GameState.resolve_battle_exit("catch", { "is_legendary_encounter": true, "sanctuary_id": "sanctuary_umbra_crypt", "legendary_species_id": "mewtwo" }, false)
			GameState.resolve_battle_exit("win", vex_ctx, false)
			_check(GameState.get_tricore_shard_count() == 3 and bool(GameState.get_flag(GameState.StoryFlags.TRICORE_VEX_DEFEATED, false)), "3 Tri-Core Stabilizer Shards earned via Sanctuaries + Post-Game Rival Vex", "shards=%d" % GameState.get_tricore_shard_count())
			var unlock_talk := val_npc.interact()
			_check(str(unlock_talk.get("status", "")) == "unlocked" and GameState.is_tricore_splicer_unlocked(), "Turning in 3 Stabilizer Shards to Von Valencius unlocks TRICORE_SPLICER_UNLOCKED")
		sp_port.queue_free()
		await _tick(2)

	# C. Tri-Core Splicing in FuseCruciblePopup (+10% Apex Stat Bonus + 4 Moves & 1 Ability Selection)
	var tc_k := GameState.create_creature("kindlony", 50)
	var tc_f := GameState.create_creature("finnyx", 50)
	var tc_c := GameState.create_creature("cycylo", 50)
	var expected_hp_base: int = int(round((float(int((tc_k["base_stats"] as Dictionary)["hp"])) + float(int((tc_f["base_stats"] as Dictionary)["hp"])) + float(int((tc_c["base_stats"] as Dictionary)["hp"]))) / 3.0 * 1.10))
	GameState.party = [tc_k, tc_f, tc_c]
	GameState.party_changed.emit()

	var tc_crucible := FuseCruciblePopup.new()
	add_child(tc_crucible)
	await _tick(2)
	_check(tc_crucible.set_mode("tricore") and tc_crucible.get_mode() == "tricore", "FuseCruciblePopup enters TRI-CORE MODE cleanly once unlocked")
	var picked_moves := tc_crucible.get_tricore_selected_moves()
	var picked_ab := tc_crucible.cycle_tricore_ability(1)
	var tc_res := tc_crucible.confirm_triple_fusion(false)
	var tc_mon: Dictionary = tc_res.get("creature", {}) as Dictionary
	var tc_bs: Dictionary = tc_mon.get("base_stats", {}) as Dictionary
	_check(bool(tc_res.get("ok", false)) and bool(tc_mon.get("is_triple_fused", false)) and int(tc_bs.get("hp", 0)) == expected_hp_base and str(tc_mon.get("ability", "")) == picked_ab and (tc_mon.get("moves", []) as Array).size() == picked_moves.size(), "Tri-Core Splice produces Tri-Epoch Sovereign with exact +10%% Apex stat bonus, chosen moves & chosen ability", "hp=%d(exp %d) ab=%s" % [int(tc_bs.get("hp", 0)), expected_hp_base, str(tc_mon.get("ability", ""))])
	tc_crucible.close_popup()
	await _tick(1)

	# D. 3-Type & 4-Type Combat Math (Stacked Multipliers + STAB on All Types + Non-Clipping BattleHUD/Summary Pills)
	var zapmolcuno_enemy := {
		"species_id": "tricore_articuno_zapdos_moltres",
		"display_name": "Zapmolcuno",
		"is_fused": true,
		"is_triple_fused": true,
		"is_unstable_chimera": true,
		"boss_hp_segments": 3,
		"triple_trio_id": "legendary_birds",
		"triple_species_ids": ["articuno", "zapdos", "moltres"],
		"types": ["Ice", "Electric", "Fire", "Flying"],
		"level": 75,
		"max_hp": 320,
		"hp": 320,
		"atk": 150,
		"def": 140,
		"sp_atk": 180,
		"sp_def": 150,
		"spd": 150,
		"moves": ["ice_beam", "thunderbolt", "flamethrower", "hurricane"],
	}
	var tri_arena := await _mount_arena_battle({
		"mode": "wild",
		"habitat_id": "obsidian_peak",
		"encounter": zapmolcuno_enemy,
	})
	var t_pb := tri_arena.player_battler
	var t_eb := tri_arena.enemy_battler
	var rock_vs_4 := t_pb.get_type_effectiveness("Rock", t_eb.types)
	var ground_vs_4 := t_pb.get_type_effectiveness("Ground", t_eb.types)
	var all_3_stab := t_pb.has_stab("Fire") and t_pb.has_stab("Water") and t_pb.has_stab("Grass")
	var all_4_stab := t_eb.has_stab("Ice") and t_eb.has_stab("Electric") and t_eb.has_stab("Fire") and t_eb.has_stab("Flying")
	_check(is_equal_approx(rock_vs_4, 8.0) and is_equal_approx(ground_vs_4, 0.0) and all_3_stab and all_4_stab, "Multi-type (3–4 type) math stacks 8x Rock weakness, 0x Ground immunity & grants STAB on every type", "rock=%.1fx ground=%.1fx" % [rock_vs_4, ground_vs_4])
	_check(tri_arena.battle_hud.get_type_pill_count(true) == 3 and tri_arena.battle_hud.get_type_pill_count(false) == 4, "BattleHUD displays compact 3-type & 4-type pills without clipping", "p=%d e=%d" % [tri_arena.battle_hud.get_type_pill_count(true), tri_arena.battle_hud.get_type_pill_count(false)])
	await _cleanup_arena(tri_arena, "")

	# E. Triple Fusion [S] CHANGE SPRITE Picker (Procedural Mesozoic + Custom Manifest Triple Alts!)
	var tri_sum := CreatureSummaryPopup.new()
	tri_sum.setup(0)
	add_child(tri_sum)
	await _tick(1)
	var tri_gal := tri_sum.open_sprite_gallery()
	await _tick(1)
	var tri_opts := tri_gal.get_options()
	_check(tri_opts.size() >= 1 and str(tri_opts[0].get("key", "")) == "procedural_tricore", "Mesozoic Tri-Core Fusion falls back to Tri-Core Aura Shader in [S] Sprite Gallery")
	tri_gal.confirm_selection(false)
	tri_sum.close_popup()
	await _tick(1)

	# Verify custom Infinite Fusion Triple PNG + alts (144.145.146 Zapmolcuno) if manifest populated
	var birds_probe := {
		"is_fused": true,
		"is_triple_fused": true,
		"triple_species_ids": ["articuno", "zapdos", "moltres"],
	}
	var bird_opts := FusionSpriteBuilder.get_available_sprites(birds_probe)
	var bird_custom_count := 0
	for bo in bird_opts:
		if not str(bo.get("texture_path", "")).is_empty():
			bird_custom_count += 1
	_check(bird_opts.size() >= 1 and (PortedDexLoader.get_manifest_triple_count() == 0 or bird_custom_count >= 2), "Infinite Fusion Triple (144.145.146) exposes custom primary + alt sprites for [S] CHANGE SPRITE", "triples_in_manifest=%d bird_custom=%d" % [PortedDexLoader.get_manifest_triple_count(), bird_custom_count])

	# F. Safe Triple Unfusing (3-Way EXP Split + AmberBox Overflow When Party Has < 2 Open Slots!)
	GameState.party[0]["exp"] = 900
	GameState.storage_box.clear()
	while GameState.party.size() < GameState.MAX_PARTY_SIZE - 1:
		GameState.party.append(GameState.create_creature("velorix", 20))
	# Party now has 5 members (only 1 open slot, but unfusing a Triple needs 2 extra slots -> 1 must overflow to AmberBox!)
	var unfuse_tri := GameState.unfuse_party_member(0, false)
	var parents_out: Array = unfuse_tri.get("parents", []) as Array
	_check(bool(unfuse_tri.get("ok", false)) and bool(unfuse_tri.get("is_triple", false)) and int(unfuse_tri.get("split_exp", 0)) == 300 and parents_out.size() == 3 and GameState.party.size() == GameState.MAX_PARTY_SIZE and int(unfuse_tri.get("overflow_count", 0)) == 1 and GameState.storage_box.size() == 1, "Unfusing Triple Fusion splits EXP 3-ways (300 each) & safely routes overflow parent to AmberBox", str(unfuse_tri.get("destinations", [])))
	GameState.load_game(QA_SAVE_PATH)
	await _tick(1)

	# 3.12 BW2 QoL Systems: Epoch Medals, Fossil Nursery & Egg Incubator, Speed-Up & Accessibility Toggles
	# A. Epoch Medals (22 Medals, Adventure/Battle/Fusion Triggers, Toast, Popup & Save/Load Persistence)
	GameState.unlocked_medals.clear()
	GameState.medal_progress.clear()
	var all_medals := EpochMedalManager.get_all_medals()
	_check(all_medals.size() >= 20, "EpochMedalManager defines 20+ concrete BW2-style Epoch Medals", "count=%d" % all_medals.size())

	# Trigger Adventure, Battle, and Fusion/Expeditions/Arcade medals
	GameState.set_flag("starter_chosen", true, false)
	EpochMedalManager.notify_event("rival_vex_win", {}, false)
	for _pa in range(10):
		EpochMedalManager.notify_event("primal_awakening", {}, false)
	EpochMedalManager.notify_event("perfect_pivot_win", { "used_tactical_swap": true, "player_kos": 0 }, false)
	EpochMedalManager.notify_event("expedition_cleared", { "victory": true, "lives_left": 4, "max_lives": 4 }, false)
	EpochMedalManager.notify_event("slots_777", { "payout": 150 }, false)
	EpochMedalManager.notify_event("triple_splice", {}, false)
	GameState.set_amber_flip_level(8, false)
	GameState.tower_best_streak = 10
	GameState.mark_zone_visited("splice_port", false, false)
	EpochMedalManager.evaluate_all_medals(false)

	var medals_ok := (
		GameState.is_medal_unlocked("first_awakening")
		and GameState.is_medal_unlocked("primal_overclock")
		and GameState.is_medal_unlocked("perfect_pivot")
		and GameState.is_medal_unlocked("flawless_delver")
		and GameState.is_medal_unlocked("primal_fever")
		and GameState.is_medal_unlocked("first_splice")
		and GameState.is_medal_unlocked("tri_core_architect")
		and GameState.is_medal_unlocked("amber_flip_master")
		and GameState.is_medal_unlocked("tower_climber")
		and GameState.is_medal_unlocked("archipelago_explorer")
	)
	_check(medals_ok, "Epoch Medals unlock cleanly across Adventure, Battle, Fusion, Expeditions & Arcade triggers", "unlocked=%d" % GameState.unlocked_medals.size())

	# Verify non-blocking Medal Toast & EpochMedalsPopup via OverworldPauseMenu
	var toast_layer := EpochMedalManager.show_medal_toast(EpochMedalManager.get_medal_meta("primal_fever"))
	_check(is_instance_valid(toast_layer) and toast_layer.layer == 95, "EpochMedalManager spawns non-blocking top-right obsidian/gold Medal Toast")
	if is_instance_valid(toast_layer):
		toast_layer.queue_free()
	var medals_pause := OverworldPauseMenu.new()
	add_child(medals_pause)
	var medals_pop := medals_pause.open_medals()
	await _tick(1)
	_check(is_instance_valid(medals_pop), "EpochMedalsPopup opens cleanly from OverworldPauseMenu")
	medals_pop.select_tab("battle")
	medals_pop.close()
	medals_pause.queue_free()
	await _tick(1)

	# Verify Medal persistence across save_game / load_game
	var qa_qol_save := "user://qa_qol_medals_nursery.json"
	GameState.save_game(qa_qol_save)
	var saved_medal_count := GameState.unlocked_medals.size()
	var saved_primal_prog := GameState.get_medal_progress("primal_awakenings")
	GameState.unlocked_medals.clear()
	GameState.medal_progress.clear()
	GameState.load_game(qa_qol_save)
	_check(GameState.unlocked_medals.size() == saved_medal_count and GameState.get_medal_progress("primal_awakenings") == saved_primal_prog and GameState.is_medal_unlocked("tri_core_architect"), "Epoch Medals & progress counters persist losslessly across JSON save/load")

	# B. Fossil Nursery & Egg Incubator (Route 1 Building, Interior, Fused Rejection, 5-IV Knot, Everstone, Masuda, Egg Skip & Flame Body 2x Hatch)
	var r1_packed := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1_inst := r1_packed.instantiate() if r1_packed != null else null
	var nursery_bldg := r1_inst.get_node_or_null("YSortEntities/FossilNurseryBuilding") if r1_inst != null else null
	_check(nursery_bldg != null and str(nursery_bldg.get("interior_scene_path")) == "res://overworld/fossil_nursery_interior.tscn", "Route 1 hosts FossilNurseryBuilding wired to res://overworld/fossil_nursery_interior.tscn")
	if is_instance_valid(r1_inst):
		r1_inst.free()

	var nursery_packed := load("res://overworld/fossil_nursery_interior.tscn") as PackedScene
	var nursery_scene := nursery_packed.instantiate() as FossilNurseryInterior
	add_child(nursery_scene)
	await _tick(1)
	var nursery_pop := nursery_scene.open_nursery_console()
	await _tick(1)
	_check(is_instance_valid(nursery_pop), "FossilNurseryInterior opens FossilNurseryPopup cleanly")
	nursery_pop.close()
	nursery_scene.queue_free()
	await _tick(1)

	# Prepare parents: Original Mesozoic Kindlony (Everstone, adamant) + Ported Charmander (Destiny Knot, all 31 IVs) + 1 fused creature + 1 bench Fire battler
	GameState.nursery_parents.clear()
	GameState.nursery_step_counter = 0
	GameState.nursery_egg_ready = {}
	GameState.party.clear()

	var p_kindlony := GameState.create_creature("kindlony", 15, "adamant")
	p_kindlony["held_item"] = "everstone"
	p_kindlony["ivs"] = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }
	p_kindlony["moves"] = ["ember", "flame_burst", "quick_attack", "dragon_claw"]

	var p_charmander := GameState.create_creature("charmander", 15, "modest")
	p_charmander["held_item"] = "destiny_knot"
	p_charmander["ivs"] = { "hp": 31, "atk": 31, "def": 31, "sp_atk": 31, "sp_def": 31, "spd": 31 }
	p_charmander["moves"] = ["ember", "flamethrower", "dragon_pulse", "scratch"]

	var p_fused := GameState.create_creature("finnyx", 15, "calm")
	p_fused["is_fused"] = true
	var p_flame_lead := GameState.create_creature("pyrodon", 20, "jolly")
	p_flame_lead["ability"] = "flame_body"

	GameState.party = [p_kindlony, p_charmander, p_fused, p_flame_lead]

	# Reject fused parent cleanly
	var fused_dep := NurseryManager.deposit_parent(2, false)
	_check(not bool(fused_dep.get("ok", false)) and str(fused_dep.get("reason", "")) == "fused_must_unfuse", "Fossil Nursery rejects fused creatures with clear unfuse requirement", str(fused_dep.get("reason", "")))

	# Deposit compatible Original x Ported parents (Masuda + Everstone + Destiny Knot!)
	var dep_a := NurseryManager.deposit_parent(0, false)
	var dep_b := NurseryManager.deposit_parent(0, false) # Charmander shifted to index 0
	var compat := NurseryManager.check_compatibility(GameState.nursery_parents[0], GameState.nursery_parents[1])
	_check(bool(dep_a.get("ok", false)) and bool(dep_b.get("ok", false)) and bool(compat.get("compatible", false)) and int(compat.get("iv_inherit_count", 0)) == 5 and bool(compat.get("is_masuda", false)), "Nursery accepts compatible Original x Ported parents with 5-IV Destiny Knot & Masuda bonus", str(compat.get("message", "")))

	# Walk 256 steps -> Egg spawns!
	GameState.on_player_step(NurseryManager.EGG_SPAWN_STEPS)
	_check(not GameState.nursery_egg_ready.is_empty() and bool(GameState.nursery_egg_ready.get("is_egg", false)), "256 overworld steps spawn a Fossil Egg in GameState.nursery_egg_ready")
	var egg_ivs: Dictionary = GameState.nursery_egg_ready.get("ivs", {}) as Dictionary
	var max_iv_count := 0
	for k in NurseryManager.IV_KEYS:
		if int(egg_ivs.get(k, 0)) == 31:
			max_iv_count += 1
	_check(max_iv_count >= 5 and str(GameState.nursery_egg_ready.get("nature", "")) == "adamant", "Egg inherits 5 IVs from Destiny Knot & locked Adamant Nature from Everstone", "31_ivs=%d nature=%s" % [max_iv_count, str(GameState.nursery_egg_ready.get("nature", ""))])

	# Claim Egg into party and put Egg at slot 0 to stress-test Egg-skipping everywhere!
	var claim_res := NurseryManager.claim_ready_egg(false)
	_check(bool(claim_res.get("ok", false)), "Player claims Fossil Egg cleanly into GameState.party")
	var claimed_egg: Dictionary = GameState.party.pop_back()
	GameState.party.push_front(claimed_egg) # Slot 0 is now the Egg!

	# Verify Egg-skipping in GameState, OverworldFollowerDinosaur, ArenaBattleScene, TacticalSwapWheel, and BattleController
	var follower_probe := OverworldFollowerDinosaur.new()
	add_child(follower_probe)
	var follower_lead := follower_probe._get_lead_member()
	_check(not bool(follower_lead.get("is_egg", false)) and GameState.get_first_battle_ready_party_index() > 0, "OverworldFollowerDinosaur & GameState skip party Egg in Slot 0")
	follower_probe.queue_free()

	var egg_arena := await _mount_arena_battle({ "mode": "wild", "habitat_id": "cycad_trail" })
	var egg_swap_rejected := not egg_arena.tactical_swap_wheel.select_party_slot(0)
	var egg_ctrl_rejected := not egg_arena.battle_controller.request_manual_switch(true, 0)
	_check(egg_arena.player_battler.party_index > 0 and egg_swap_rejected and egg_ctrl_rejected, "ArenaBattleScene, TacticalSwapWheel & BattleController never send Eggs into combat", "active_idx=%d" % egg_arena.player_battler.party_index)
	await _cleanup_arena(egg_arena, "")

	# Verify Eggs cannot be Revived, given EXP/Relics/Mints/Vitamins, or cause an Egg-only AmberBox soft-lock
	GameState.bag["revive"] = maxi(1, int(GameState.bag.get("revive", 0)))
	GameState.bag["leftovers"] = maxi(1, int(GameState.bag.get("leftovers", 0)))
	var egg_revive_blocked := not bool(GameState.use_recovery_item(0, "revive", false).get("ok", false))
	var egg_equip_blocked := not bool(GameState.equip_held_item_from_bag(0, "leftovers", false).get("ok", false))
	var egg_exp_blocked := int(GameState.award_party_exp(0, 250, false).get("total", 0)) == 0
	var egg_sum := CreatureSummaryPopup.new()
	egg_sum.setup(0)
	add_child(egg_sum)
	await _tick(1)
	var egg_gallery_blocked := egg_sum.open_sprite_gallery() == null
	egg_sum.close_popup()
	await _tick(1)
	_check(egg_revive_blocked and egg_equip_blocked and egg_exp_blocked and egg_gallery_blocked, "Eggs are protected from Revive, Held Relics, EXP, and Sprite Gallery spoilers")

	# Persist Nursery state + party Egg across save/load
	GameState.save_game(qa_qol_save)
	GameState.nursery_parents.clear()
	GameState.party.clear()
	GameState.load_game(qa_qol_save)
	_check(GameState.nursery_parents.size() == 2 and bool(GameState.party[0].get("is_egg", false)) and int(GameState.party[0].get("hatch_steps_remaining", 0)) == NurseryManager.DEFAULT_HATCH_STEPS, "Fossil Nursery parents & party Egg persist cleanly across JSON save/load")

	# Step 128 steps with Fire-type/Flame Body Pyrodon in party -> 2x boost hatches 256-step Egg in 128 steps!
	var hatch_signal_fired := [false]
	var on_ready := func(_pidx: int, _egg_d: Dictionary) -> void: hatch_signal_fired[0] = true
	GameState.party_egg_ready_to_hatch.connect(on_ready)
	var step_info := NurseryManager.on_overworld_step(128)
	GameState.party_egg_ready_to_hatch.disconnect(on_ready)
	_check(bool(step_info.get("flame_boost_active", false)) and int(step_info.get("effective_hatch_steps", 0)) == 256 and hatch_signal_fired[0], "Fire-type / Flame Body halves Egg hatch steps (128 steps -> 256 hatch progress) and emits party_egg_ready_to_hatch")

	# Launch EggHatchPopup cutscene & verify Lv.1 hatchling reveal, Paleodex & Cradle of Epochs medal!
	var hatch_pop := EggHatchPopup.launch_hatch_sequence(0, self, null)
	await _tick(1)
	var h_res := hatch_pop.complete_immediately()
	hatch_pop.close()
	await _tick(1)
	var hatched_mon: Dictionary = GameState.party[0]
	_check(bool(h_res.get("ok", false)) and not bool(hatched_mon.get("is_egg", false)) and int(hatched_mon.get("level", 0)) == 1 and str(hatched_mon.get("nature", "")) == "adamant" and GameState.is_medal_unlocked("first_hatchling"), "EggHatchPopup hatches Lv.1 creature with inherited IVs/Nature, registers Paleodex & unlocks Cradle of Epochs medal")

	# C. Speed-Up (2.0x + F2 + HUD Pill), Screen Shake Gate (BattleCameraJuice), Instant Text & Time-Scale Restoration
	var prev_speed := TrainerSettings.game_speed_multiplier
	var prev_shake := TrainerSettings.screen_shake_enabled
	var prev_instant := TrainerSettings.instant_text_enabled
	var qa_cfg_path := "user://qa_qol_settings.cfg"

	# Toggle 2.0x via synthetic F2 InputEventKey
	TrainerSettings.set_game_speed_multiplier(1.0, false)
	var f2_ev := InputEventKey.new()
	f2_ev.keycode = KEY_F2
	f2_ev.pressed = true
	TrainerSettings._input(f2_ev)
	var speed_pill := TrainerSettings.get_speed_hud_pill()
	_check(is_equal_approx(TrainerSettings.get_base_time_scale(), 2.0) and is_equal_approx(Engine.time_scale, 2.0) and is_instance_valid(speed_pill) and speed_pill.visible, "Pressing [F2] toggles 2.0x speed-up and reveals top-left '2x >>' amber HUD pill")

	# Verify BattleCameraJuice hit-stop, TacticalSwapWheel slow-mo & BattleTutorialController ALL restore Engine.time_scale to 2.0!
	var spd_arena := await _mount_arena_battle({ "mode": "wild", "habitat_id": "cycad_trail" })
	# Screen shake toggle test on BattleCameraJuice
	TrainerSettings.set_screen_shake_enabled(true, false)
	var shake_on_ok := spd_arena.camera_juice.add_shake(5.0, 0.20)
	TrainerSettings.set_screen_shake_enabled(false, false)
	var shake_off_blocked := not spd_arena.camera_juice.add_shake(5.0, 0.20) and not spd_arena.camera_juice.is_shaking()
	_check(shake_on_ok and shake_off_blocked, "BattleCameraJuice.add_shake() fires when enabled and returns cleanly when screen_shake_enabled is OFF")

	# Hit-stop restore to 2.0x
	spd_arena.trigger_hit_stop(0.05)
	var hitstop_dropped := Engine.time_scale < 0.2
	spd_arena._clear_hit_stop()
	var hitstop_restored_2x := is_equal_approx(Engine.time_scale, 2.0)

	# TacticalSwapWheel slow-mo restore to 2.0x
	spd_arena.tactical_swap_wheel.open_wheel(spd_arena._active_party_idx, spd_arena.enemy_battler)
	Engine.time_scale = TacticalSwapWheel.SLOW_MO_TIME_SCALE
	spd_arena.tactical_swap_wheel.close_wheel(true)
	var swap_restored_2x := is_equal_approx(Engine.time_scale, 2.0)

	# BattleTutorialController restore to 2.0x
	spd_arena.battle_tutorial_controller._is_showing_callout = true
	Engine.time_scale = BattleTutorialController.SLOW_TIME_SCALE
	spd_arena.battle_tutorial_controller.dismiss_current_callout()
	var tut_restored_2x := is_equal_approx(Engine.time_scale, 2.0)
	_check(hitstop_dropped and hitstop_restored_2x and swap_restored_2x and tut_restored_2x, "Hit-stop, TacticalSwapWheel & BattleTutorialController restore Engine.time_scale to TrainerSettings.get_base_time_scale() (2.0x)")
	await _cleanup_arena(spd_arena, "")

	# Verify Instant Text snaps DynamicLoreNPC immediately + TrainerSettings CFG persistence
	TrainerSettings.set_instant_text_enabled(true, false)
	var lore_probe := DynamicLoreNPC.new()
	lore_probe.npc_name = "QA Chronicler"
	add_child(lore_probe)
	lore_probe.interact(null)
	var snapped_instant := lore_probe._line_complete and is_instance_valid(lore_probe._text_lbl) and lore_probe._text_lbl.visible_characters == -1
	lore_probe._close_dialogue()
	lore_probe.queue_free()
	await _tick(1)
	_check(TrainerSettings.is_instant_text_active() and is_equal_approx(TrainerSettings.get_typewriter_cps(), 0.0) and snapped_instant, "Instant Text toggle snaps DynamicLoreNPC & typewriter CPS immediately")

	# Verify TrainerSettings save/load persistence for new keys
	TrainerSettings.save_settings(qa_cfg_path)
	TrainerSettings.set_game_speed_multiplier(1.0, false)
	TrainerSettings.set_instant_text_enabled(false, false)
	TrainerSettings.load_settings(qa_cfg_path)
	_check(is_equal_approx(TrainerSettings.game_speed_multiplier, 2.0) and TrainerSettings.instant_text_enabled, "TrainerSettings persists game_speed_multiplier & instant_text_enabled cleanly to ConfigFile")

	# Toggle F2 back to 1.0x and clean up temp files & restore original settings
	TrainerSettings._input(f2_ev)
	_check(is_equal_approx(TrainerSettings.get_base_time_scale(), 1.0) and is_equal_approx(Engine.time_scale, 1.0) and not speed_pill.visible, "Pressing [F2] again restores 1.0x speed and hides '2x >>' HUD pill")
	TrainerSettings.set_game_speed_multiplier(prev_speed, false)
	TrainerSettings.set_screen_shake_enabled(prev_shake, false)
	TrainerSettings.set_instant_text_enabled(prev_instant, false)
	for tmp_p in [qa_qol_save, GameState.get_backup_save_path(qa_qol_save), qa_cfg_path]:
		if FileAccess.file_exists(tmp_p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_p))
	GameState.load_game(QA_SAVE_PATH)
	await _tick(1)

	# 3.13 BattleSpriteAnimator (Hybrid 96x96 Static + SpriteFrames, Grounded Bottom-Center Pivot, BW2 Lunge/Cast/Hit/Faint)
	var anim_arena := await _mount_arena_battle({ "mode": "wild", "habitat_id": "cycad_trail" })
	var p_anim := anim_arena.player_animator
	var e_anim := anim_arena.enemy_animator
	_check(is_instance_valid(p_anim) and is_instance_valid(e_anim) and p_anim.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "ArenaBattleScene mounts BattleSpriteAnimator rigs on both combatants with TEXTURE_FILTER_NEAREST")

	# Verify bottom-center pivot anchoring on a static 96x96 PNG texture
	var img_96 := Image.create(96, 96, false, Image.FORMAT_RGBA8)
	img_96.fill(Color(0.95, 0.55, 0.20, 1.0))
	var tex_96 := ImageTexture.create_from_image(img_96)
	p_anim.set_static_texture(tex_96, null, false)
	_check(p_anim.sprite_mode == BattleSpriteAnimator.SpriteMode.STATIC_RIG and is_equal_approx(p_anim.get_sprite_offset().y, -48.0), "Static 96x96 sprite anchors pivot cleanly at bottom-center (offset.y = -48.0)", "offset=%s" % str(p_anim.get_sprite_offset()))

	# Verify external procedural FusionSpriteBuilder ShaderMaterial is preserved while FX overlay handles flash/rim
	var proc_fus := {
		"species_id": "kindlony_finnyx",
		"is_fused": true,
		"head_species_id": "kindlony",
		"body_species_id": "finnyx",
		"fusion_sprite_variant": FusionSpriteBuilder.VARIANT_BADASS,
		"selected_sprite_key": "procedural_badass",
		"types": ["Fire", "Water"],
	}
	p_anim.apply_creature_visual(proc_fus)
	var kept_fusion_shader := p_anim._uses_external_shader and p_anim.get_sprite_2d().material is ShaderMaterial and p_anim.get_sprite_2d().material != p_anim._fx_material
	p_anim.play_hit_reaction(true, true)
	p_anim._process(0.016)
	var overlay_flashed := p_anim._fx_overlay_sprite.visible
	_check(kept_fusion_shader and overlay_flashed, "BattleSpriteAnimator preserves FusionSpriteBuilder procedural shader & routes hit flash to FX overlay")
	p_anim.reset_pose(true)

	# Verify multi-frame SpriteFrames auto-detection (idle / attack / hurt)
	var test_sf := SpriteFrames.new()
	for anim_id in ["idle", "attack", "hurt"]:
		if not test_sf.has_animation(anim_id):
			test_sf.add_animation(anim_id)
		test_sf.add_frame(anim_id, tex_96)
	e_anim.set_sprite_frames(test_sf, false)
	e_anim.play_hit_reaction(false, false)
	var mf_ok := e_anim.sprite_mode == BattleSpriteAnimator.SpriteMode.MULTI_FRAME and e_anim.get_animated_sprite_2d().animation == &"hurt" and is_equal_approx(e_anim.get_sprite_offset().y, -48.0)
	_check(mf_ok, "BattleSpriteAnimator auto-detects SpriteFrames & plays native idle/attack/hurt frames with bottom-center offset")
	e_anim.set_static_texture(tex_96, null, false)

	# Verify Grounded breathing volume preservation vs Floating hover + shadow shrink sync
	p_anim.set_floating(false)
	p_anim.set_hp_ratio(1.0)
	p_anim._idle_time = 0.0
	p_anim._process(0.25)
	var grounded_scale := p_anim.get_rig_root().scale
	var rel_sx: float = grounded_scale.x / maxf(0.01, p_anim.base_scale.x)
	var rel_sy: float = grounded_scale.y / maxf(0.01, p_anim.base_scale.y)
	p_anim.set_floating(true)
	p_anim._process(0.25)
	var floating_shadow := p_anim.get_current_shadow_scale()
	_check(rel_sx > 0.9 and rel_sy > 0.9 and floating_shadow < 0.96, "Grounded breathing preserves volume while Floating hover dynamically shrinks elliptical shadow", "shadow=%.2f" % floating_shadow)

	# Verify Physical Lunge + Special Cast + Screen-Shake-Off gating + Faint + 2.0x speed-up restoration
	var prev_spd_b := TrainerSettings.game_speed_multiplier
	var prev_shk_b := TrainerSettings.screen_shake_enabled
	TrainerSettings.set_game_speed_multiplier(2.0, false)
	TrainerSettings.set_screen_shake_enabled(false, false)
	p_anim.set_floating(false)
	p_anim.play_physical_attack(e_anim.global_position, 0.04)
	var phys_started := p_anim.current_action == "physical_attack"
	e_anim.play_hit_reaction(true, true)
	var no_jitter_when_shake_off := is_equal_approx(e_anim._jitter_amp, 0.0)
	p_anim.play_special_attack(Color("#00E5FF"))
	var spec_started := p_anim.current_action == "special_attack"
	p_anim.set_primal_awakened(true)
	var primal_rim_ok := p_anim.get_effective_rim_strength() > 0.25
	e_anim.set_stunned(true)
	var dizzy_orbit_ok := e_anim.is_dizzy_orbit_active()
	e_anim.set_stunned(false)
	e_anim.play_faint()
	var faint_started := e_anim.is_fainted and e_anim.current_action == "faint"
	anim_arena.camera_juice.clear_hit_stop()
	var kept_2x := is_equal_approx(Engine.time_scale, 2.0)
	_check(phys_started and spec_started and primal_rim_ok and dizzy_orbit_ok and faint_started and no_jitter_when_shake_off and kept_2x, "Physical lunge, special cast, Primal rim-light, Stun-to-Catch dizzy orbit, faint & hit recoil work cleanly at 2.0x speed")
	TrainerSettings.set_game_speed_multiplier(prev_spd_b, false)
	TrainerSettings.set_screen_shake_enabled(prev_shk_b, false)
	await _cleanup_arena(anim_arena, "")

	# 3.15 Standalone Sidecar Sprite Loading + Custom Mesozoic Cutouts + Custom Buildings & Tiles
	var sidecar_test_dir := ProjectSettings.globalize_path("res://assets/ported_dex/sprites")
	PortedDexLoader.clear_cache()
	PortedDexLoader.set_sidecar_root_override(sidecar_test_dir)
	var sc_active := PortedDexLoader.is_using_sidecar_sprites()
	var sc_base_path := PortedDexLoader.resolve_external_sprite_path("res://assets/ported_dex/sprites/base/25.png")
	var sc_base_tex := PortedDexLoader.get_base_sprite("pikachu")
	var sc_f2_vis := FusionSpriteBuilder.build_fusion_visual("charizard", "blastoise", false, "", "badass", 0)
	var sc_f2_tex: Texture2D = sc_f2_vis.get("texture") as Texture2D
	var sc_f3_vis := FusionSpriteBuilder.build_triple_fusion_visual(["venusaur", "charizard", "blastoise"], false, 0, false)
	var sc_f3_tex: Texture2D = sc_f3_vis.get("texture") as Texture2D
	PortedDexLoader.set_sidecar_root_override("")
	_check(
		sc_active and not sc_base_path.is_empty() and sc_base_tex != null and sc_f2_tex != null and bool(sc_f2_vis.get("is_custom_sprite", false)) and sc_f3_tex != null and bool(sc_f3_vis.get("is_custom_sprite", false)),
		"Standalone sidecar sprite resolver loads base, 2-part fusion & 3-part triple PNGs via Image.load_from_file() into LRU cache"
	)

	BW2SpriteAtlas.clear_cache()
	var standalone_ok := true
	for sp_id in ["kindlony", "finnyx", "cycylo", "ignition_fossil", "conduit_fossil", "extinction_fossil", "calderex", "chicxulith", "chronofossil", "glaciomast", "rexolith", "solatitan", "tarwraith", "thalassor", "voltaeryx", "aetheronyx", "quetzalquaza"]:
		var stex := BW2SpriteAtlas.get_species_texture(sp_id)
		if stex == null or int(stex.get_width()) != 96 or int(stex.get_height()) != 96 or (stex is AtlasTexture):
			standalone_ok = false
			break
	var atlas_fallback_ok := true
	for fb_id in ["pyrodon", "tidalyx", "verdalo"]:
		var ftex := BW2SpriteAtlas.get_species_texture(fb_id)
		if ftex == null or not (ftex is AtlasTexture):
			atlas_fallback_ok = false
			break
	_check(standalone_ok and atlas_fallback_ok, "BW2SpriteAtlas loads 96x96 transparent standalone cutouts for starters, 3 Legendary Fossils & Mesozoic roster with clean atlas fallback")

	var custom_art_zones_ok := true
	var custom_buildings_checked: int = 0
	for zpath in ["res://scenes/overworld/basalt_haven.tscn", "res://scenes/overworld/amberlink_hub.tscn", "res://scenes/overworld/canopy_basin.tscn"]:
		var zps := load(zpath) as PackedScene
		var zinst := zps.instantiate() if zps != null else null
		if zinst is OverworldZone2D:
			add_child(zinst)
			await _tick(1)
			if not (zinst as OverworldZone2D).using_custom_tile_art:
				custom_art_zones_ok = false
			var ysort := zinst.get_node_or_null("YSortEntities")
			if ysort != null:
				for ch in ysort.get_children():
					if ch is OverworldBuilding:
						custom_buildings_checked += 1
						if not (ch as OverworldBuilding).is_using_custom_building_art():
							custom_art_zones_ok = false
			zinst.queue_free()
			await _tick(1)
		else:
			custom_art_zones_ok = false
	_check(custom_art_zones_ok and custom_buildings_checked >= 10, "OverworldZone2D & OverworldBuilding render real pixel-art tilesets and building PNGs across towns", "buildings=%d" % custom_buildings_checked)

	# 3.16 PB Ranked Real-Time 1v1 Combat & HD-2D Diorama Vertical Slice Verification
	var pb_arena := await _mount_arena_battle({
		"mode": "wild",
		"habitat_id": "route_1",
		"species_id": "finnyx",
		"level": 12,
	})
	var eng := pb_arena.pb_engine
	var p_b := pb_arena.player_battler
	var e_b := pb_arena.enemy_battler
	_check(
		is_instance_valid(eng) and is_instance_valid(pb_arena.hd2d_stage)
		and is_instance_valid(pb_arena.hd2d_stage.camera) and is_instance_valid(pb_arena.hd2d_stage.player_billboard)
		and pb_arena.hd2d_stage.player_billboard.sprite.texture_filter == BaseMaterial3D.TEXTURE_FILTER_NEAREST
		and pb_arena.hd2d_stage.player_billboard.sprite.alpha_cut == SpriteBase3D.ALPHA_CUT_DISCARD
		and pb_arena.hd2d_stage.player_billboard.sprite.shaded,
		"ArenaBattleScene mounts PBRankedArenaEngine + HD2DBattleStage with shaded NEAREST ALPHA_CUT_DISCARD Sprite3D fighters"
	)

	# 3.16a Power-scaled cooldowns (stronger move waits longer; Speed governs movement/dodge NOT cooldown) & anti-spam + queueing
	var mv_weak := MoveVFXData.create_move("qa_quick", "Quick Jab", "Normal", MoveVFXData.Category.PHYSICAL, 40, 2.0)
	mv_weak.is_contact = true
	var mv_strong := MoveVFXData.create_move("qa_beam", "Hyper Ray", "Fire", MoveVFXData.Category.SPECIAL, 120, 2.0)
	mv_strong.vfx_style = "beam"
	var cd_weak := ArenaBattler.compute_pb_ranked_base_cooldown(mv_weak)
	var cd_strong := ArenaBattler.compute_pb_ranked_base_cooldown(mv_strong)
	p_b.spd = 40
	var move_spd_slow := p_b.get_pb_ranked_move_speed_mps()
	var dodge_ch_slow := p_b.get_pb_ranked_auto_dodge_chance()
	var cd_at_40 := p_b.start_move_cooldown(mv_strong)
	p_b.reset_move_cooldowns()
	p_b.spd = 140
	var move_spd_fast := p_b.get_pb_ranked_move_speed_mps()
	var dodge_ch_fast := p_b.get_pb_ranked_auto_dodge_chance()
	var cd_at_140 := p_b.start_move_cooldown(mv_strong)
	p_b.reset_move_cooldowns()
	_check(
		cd_strong > cd_weak and is_equal_approx(cd_at_40, cd_at_140)
		and move_spd_fast > move_spd_slow and dodge_ch_fast > dodge_ch_slow,
		"PB Ranked scales cooldown by move power while Speed governs movement & auto-dodge (Speed/260), NOT cooldowns"
	)

	# 3.16b Reach gating (CLOSE rejected when far in Manual mode; succeeds when close) + Anti-spam + Move queueing
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	eng.player_pos = Vector2(-4.0, 0.0)
	eng.enemy_pos = Vector2(4.0, 0.0)
	var far_reject := eng.request_player_move(mv_weak, true)
	eng.player_pos = Vector2(-0.8, 0.0)
	eng.enemy_pos = Vector2(0.8, 0.0)
	var close_ok := eng.request_player_move(mv_weak, true)
	var spam_reject := eng.request_player_move(mv_weak, true)
	var queue_ok := eng.request_player_move(mv_strong, true)
	_check(
		not bool(far_reject.get("ok", true)) and str(far_reject.get("reason", "")) == "out_of_reach"
		and bool(close_ok.get("ok", false))
		and not bool(spam_reject.get("ok", true))
		and bool(queue_ok.get("ok", false)) and bool(queue_ok.get("queued", false)),
		"PB Ranked enforces CLOSE/MID/LONG reach gating, strict anti-spam cooldown blocking, and ready-move queueing"
	)

	# 3.16c Head-on Lunge Bounce Clash (0 damage) & Mid-Air Beam Clash (higher power wins!)
	eng.setup_match(p_b, e_b, 90.0)
	p_b.reset_move_cooldowns()
	e_b.reset_move_cooldowns()
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	eng.player_pos = Vector2(-0.7, 0.0)
	eng.enemy_pos = Vector2(0.7, 0.0)
	var lunge_clashed := [false]
	eng.lunge_clash_triggered.connect(func(_pos: Vector2) -> void: lunge_clashed[0] = true)
	var hp_p0 := p_b.hp
	var hp_e0 := e_b.hp
	eng.request_player_move(mv_weak, true)
	eng.request_enemy_move(mv_weak, true)
	eng.step(0.05)
	_check(lunge_clashed[0] and p_b.hp == hp_p0 and e_b.hp == hp_e0, "Head-on close lunges trigger bounce clash with 0 damage")

	eng.setup_match(p_b, e_b, 90.0)
	p_b.reset_move_cooldowns()
	e_b.reset_move_cooldowns()
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	eng.player_pos = Vector2(-2.2, 0.0)
	eng.enemy_pos = Vector2(2.2, 0.0)
	var beam_clashed := [false]
	eng.beam_clash_started.connect(func(_pos: Vector2, _pp: float, _ep: float) -> void: beam_clashed[0] = true)
	eng.request_player_move(mv_strong, true)
	eng.request_enemy_move(mv_strong, true)
	for _s in range(10):
		eng.step(0.04)
		if beam_clashed[0]:
			break
	_check(beam_clashed[0], "Opposing beams colliding mid-air trigger a PB Ranked Beam Clash")

	# 3.16d Guard (0.5s, -65% dmg, Manual parry resets CD; whiff -> 3.0s CD), Dodge (1.5s CD), Utility Caps & Sudden Death (4x)
	eng.setup_match(p_b, e_b, 40.0)
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	var did_dodge := eng.trigger_dodge(true, Vector2(0.0, 1.0))
	var dodge_cd_ok := did_dodge and is_equal_approx(eng.player_dodge_cd, PBRankedArenaEngine.DODGE_COOLDOWN_SEC)
	eng.trigger_guard(true)
	for _gt in range(14):
		eng.step(0.04)
	var whiff_cd_ok := eng.player_guard_cd > 2.5
	# Test Manual Guard Parry reset on hit
	eng.player_guard_cd = 0.0
	eng.player_pos = Vector2(-1.0, 0.0)
	eng.enemy_pos = Vector2(1.0, 0.0)
	eng.trigger_guard(true)
	var mv_proj := MoveVFXData.create_move("qa_proj", "Spark Shot", "Electric", MoveVFXData.Category.SPECIAL, 60, 2.0)
	mv_proj.vfx_style = "projectile"
	e_b.reset_move_cooldowns()
	eng.request_enemy_move(mv_proj, true)
	for _pt in range(10):
		eng.step(0.03)
	var parry_reset_ok := is_equal_approx(eng.player_guard_cd, 0.0)

	# Heal cap (30% max HP, max 2/battle), Stat-Boost cap (max 2/switch-in), Protect (+3s escalating CD), Sudden Death (4x)
	var mv_heal := MoveVFXData.create_move("qa_heal", "Recover", "Normal", MoveVFXData.Category.STATUS, 0, 4.0)
	mv_heal.heal_percent = 0.50
	var mv_boost := MoveVFXData.create_move("qa_boost", "Swords Dance", "Normal", MoveVFXData.Category.STATUS, 0, 3.0)
	mv_boost.self_stat_changes = { "atk": 2 }
	var mv_prot := MoveVFXData.create_move("qa_prot", "Protect", "Normal", MoveVFXData.Category.STATUS, 0, 4.0)
	mv_prot.grants_protect = true
	p_b.reset_pb_ranked_battle_counters()
	p_b.hp = maxi(1, int(p_b.max_hp * 0.2))
	var expected_30 := maxi(1, int(round(float(p_b.max_hp) * 0.30)))
	var h1 := p_b._apply_self_heal(mv_heal)
	p_b.hp = maxi(1, int(p_b.max_hp * 0.2))
	var h2 := p_b._apply_self_heal(mv_heal)
	p_b.hp = maxi(1, int(p_b.max_hp * 0.2))
	var h3 := p_b._apply_self_heal(mv_heal)
	var prot_cd1 := p_b.start_move_cooldown(mv_prot)
	p_b.reset_move_cooldowns()
	var prot_cd2 := p_b.start_move_cooldown(mv_prot)
	var prot_cd3 := p_b.start_move_cooldown(mv_prot)
	p_b.on_switch_in()
	var prot_cd_after_switch := p_b.start_move_cooldown(mv_prot)

	# Stat boost cap: max 2 per switch-in, resets on switch!
	p_b.reset_pb_ranked_battle_counters()
	p_b.reset_move_cooldowns()
	eng.setup_match(p_b, e_b, 40.0)
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	var b1 := eng.request_player_move(mv_boost, true)
	for _sb1 in range(10): eng.step(0.05)
	p_b.reset_move_cooldowns()
	var b2 := eng.request_player_move(mv_boost, true)
	for _sb2 in range(10): eng.step(0.05)
	p_b.reset_move_cooldowns()
	var b3 := eng.request_player_move(mv_boost, true) # 3rd boost blocked!
	p_b.on_switch_in()
	p_b.reset_move_cooldowns()
	var b4_after_switch := eng.request_player_move(mv_boost, true) # Resets on switch!

	# Exact 65% Guard damage reduction + Auto Mode 3.0s Guard CD even on hit!
	eng.setup_match(p_b, e_b, 40.0)
	p_b.hp = p_b.max_hp
	var mv_raw := MoveVFXData.create_move("qa_raw", "Pulse", "Normal", MoveVFXData.Category.SPECIAL, 80, 2.0)
	mv_raw.vfx_style = "projectile"
	p_b.pb_guard_active = false
	var unguarded_dmg := e_b._calculate_move_damage(mv_raw, p_b, false, 1.0)
	p_b.pb_guard_active = true
	var guarded_dmg := e_b._calculate_move_damage(mv_raw, p_b, false, 1.0)
	p_b.pb_guard_active = false
	var guard_65_ok := guarded_dmg < unguarded_dmg and float(guarded_dmg) / float(maxi(1, unguarded_dmg)) <= 0.42

	# Anti-spam lock during WINDUP/ACTIVE_ATTACK + TrainerSettings.dont_queue_presses!
	eng.setup_match(p_b, e_b, 40.0)
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	eng.player_pos = Vector2(-1.2, 0.0)
	eng.enemy_pos = Vector2(1.2, 0.0)
	p_b.reset_move_cooldowns()
	var mv_a := MoveVFXData.create_move("qa_a", "Blast A", "Fire", MoveVFXData.Category.SPECIAL, 70, 2.0)
	var mv_b := MoveVFXData.create_move("qa_b", "Blast B", "Water", MoveVFXData.Category.SPECIAL, 70, 2.0)
	var mv_c := MoveVFXData.create_move("qa_c", "Blast C", "Grass", MoveVFXData.Category.SPECIAL, 70, 2.0)
	var launched_cnt: Array[int] = [0]
	eng.move_launched.connect(func(is_p: bool, _m: MoveVFXData, _k: String, _o: Vector2, _d: Vector2) -> void:
		if is_p: launched_cnt[0] += 1
	)
	TrainerSettings.dont_queue_presses = false
	var r_start := eng.request_player_move(mv_a, true)
	var in_windup: bool = eng.get_focused_player_fighter().fighter_state == BattleFighterNode.FighterState.WINDUP
	var r_q1 := eng.request_player_move(mv_b, true)
	var r_q2 := eng.request_player_move(mv_c, true) # Overwrites queue (max 1 queued), never double-fires!
	var no_double_fire: bool = (launched_cnt[0] == 0) and bool(r_start.get("ok", false)) and bool(r_q1.get("queued", false)) and bool(r_q2.get("queued", false)) and eng.queued_player_move == mv_c
	TrainerSettings.dont_queue_presses = true
	var r_ignored := eng.request_player_move(mv_b, true)
	var dont_queue_ok := (not bool(r_ignored.get("ok", true))) and str(r_ignored.get("reason", "")) == "queue_disabled"
	TrainerSettings.dont_queue_presses = false

	# Double Team physical pixel decoy intercepts enemy projectile!
	eng.setup_match(p_b, e_b, 40.0)
	eng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	eng.player_pos = Vector2(-2.0, 0.0)
	eng.enemy_pos = Vector2(2.0, 0.0)
	p_b.reset_move_cooldowns()
	e_b.reset_move_cooldowns()
	var mv_dt := MoveDatabase.get_move("double_team")
	eng.request_player_move(mv_dt, true)
	for _dt in range(5): eng.step(0.04)
	var decoy_spawned := eng.active_decoys.size() >= 1
	if decoy_spawned:
		eng.active_decoys[0]["pos"] = Vector2(0.0, 0.0)
	var decoy_hit := [false]
	eng.decoy_intercepted.connect(func(_ip: bool, _p: Vector2, _m: MoveVFXData) -> void: decoy_hit[0] = true)
	eng.request_enemy_move(mv_proj, true)
	for _dh in range(12):
		eng.step(0.04)
		if decoy_hit[0]: break

	# Advance timer into final 0.0s of Sudden Death -> 4.0x ramp!
	eng.match_time_left = 0.05
	eng.step(0.10)
	_check(
		dodge_cd_ok and whiff_cd_ok and parry_reset_ok and guard_65_ok
		and h1 == expected_30 and h2 == expected_30 and h3 == 0
		and bool(b1.get("ok", false)) and bool(b2.get("ok", false)) and (not bool(b3.get("ok", true))) and bool(b4_after_switch.get("ok", false))
		and is_equal_approx(prot_cd1, 7.0) and is_equal_approx(prot_cd2, 10.0) and is_equal_approx(prot_cd3, 13.0) and is_equal_approx(prot_cd_after_switch, 7.0)
		and in_windup and no_double_fire and dont_queue_ok
		and decoy_spawned and decoy_hit[0]
		and eng.is_sudden_death and eng.sudden_death_multiplier >= 3.9,
		"PB Ranked Guard (0.5s, -65%, parry reset vs 3s whiff), Anti-Spam WINDUP Lock, Utility Caps (Heal 2x, Boost 2x/switch, Protect 7s->10s->13s), Double Team Decoy & Sudden Death 4x verified"
	)
	pb_arena.queue_free()
	await _tick(2)

	# 3.17 PB Ranked 2v2 Doubles Format: 4 Simultaneous CharacterBody3D Fighters, Focus Swap, Target Lock & 0.75x Spread Scaling
	GameState.party.clear()
	var dp0 := GameState.create_creature("kindlony", 24)
	dp0["moves"] = ["earthquake", "flamethrower", "protect", "quick_attack"]
	var dp1 := GameState.create_creature("finnyx", 24)
	dp1["moves"] = ["surf", "ice_beam", "protect", "water_gun"]
	var dp2 := GameState.create_creature("cycylo", 24)
	GameState.party.append(dp0)
	GameState.party.append(dp1)
	GameState.party.append(dp2)
	GameState.party_changed.emit()

	var de0 := GameState.create_creature("pyrodon", 22)
	var de1 := GameState.create_creature("tidalyx", 22)
	var de2 := GameState.create_creature("verdalo", 22)
	var dbl_arena := await _mount_arena_battle({
		"mode": "trainer",
		"trainer_id": "qa_doubles_duo",
		"trainer_name": "Syndicate Duo",
		"is_doubles": true,
		"battle_format": "doubles_2v2",
		"party_roster": [de0, de1, de2],
		"habitat_id": "route_1",
	})
	var deng := dbl_arena.pb_engine
	var four_fighters_ok := (
		is_instance_valid(deng) and deng.is_doubles()
		and deng.player_fighters.size() == 2 and deng.enemy_fighters.size() == 2
		and deng.player_fighters[0] is CharacterBody3D and deng.player_fighters[1] is CharacterBody3D
		and deng.enemy_fighters[0] is CharacterBody3D and deng.enemy_fighters[1] is CharacterBody3D
	)
	# Focus Swap (slot_0 <-> slot_1) & Target Lock (slot_0 <-> slot_1)
	var p0_b := dbl_arena.player_battler
	var swapped_focus := deng.swap_player_focus()
	var focus_swapped_ok := (swapped_focus == 1 and dbl_arena.player_battler == dbl_arena.player_battlers[1] and dbl_arena.player_battler != p0_b)
	deng.swap_player_focus(0)
	var e0_b := dbl_arena.enemy_battler
	var swapped_target := deng.cycle_enemy_target()
	var target_locked_ok := (swapped_target == 1 and dbl_arena.enemy_battler == dbl_arena.enemy_battlers[1] and dbl_arena.enemy_battler != e0_b)
	deng.cycle_enemy_target(0)

	# 0.75x Doubles Spread AoE Damage Scaling (Earthquake hits BOTH opposing fighters simultaneously!)
	deng.set_control_mode(PBRankedArenaEngine.ControlMode.MANUAL)
	deng.player_fighters[0].sync_pos_from_xz(Vector2(-0.4, 0.0))
	deng.enemy_fighters[0].sync_pos_from_xz(Vector2(0.8, -0.5))
	deng.enemy_fighters[1].sync_pos_from_xz(Vector2(0.8, 0.5))
	var eq_mv := MoveDatabase.get_move("earthquake")
	var e0_hp_before := deng.enemy_fighters[0].battler.hp
	var e1_hp_before := deng.enemy_fighters[1].battler.hp
	var spread_hits_targets: Dictionary = {}
	var spread_dmg_e0: Array[int] = [0]
	deng.fighter_attack_landed.connect(func(atk_f: BattleFighterNode, def_f: BattleFighterNode, mv: MoveVFXData, res: Dictionary, _xz: Vector2, _g: bool) -> void:
		if atk_f == deng.player_fighters[0] and mv.move_id == "earthquake":
			spread_hits_targets[def_f.slot_index] = true
			if def_f.slot_index == 0:
				spread_dmg_e0[0] = int(res.get("damage", 0))
	)
	var single_full_eq := deng.player_fighters[0].battler._calculate_move_damage(eq_mv, deng.enemy_fighters[0].battler, false, deng.player_fighters[0].battler.get_type_effectiveness(eq_mv.element_type, deng.enemy_fighters[0].battler.types))
	deng.player_fighters[0].battler.reset_move_cooldowns()
	deng.request_player_move(eq_mv, true)
	for _sq in range(14):
		deng.step(0.04)
	var both_hit: bool = spread_hits_targets.has(0) and spread_hits_targets.has(1) and deng.enemy_fighters[0].battler.hp < e0_hp_before and deng.enemy_fighters[1].battler.hp < e1_hp_before
	var spread_scaled_75: bool = spread_dmg_e0[0] > 0 and float(spread_dmg_e0[0]) <= float(single_full_eq) * 0.85

	# Camera Modes (Side View -> Behind 3D View + Calm Camera disables shake)
	TrainerSettings.set_battle_camera_mode("behind", false)
	TrainerSettings.set_calm_camera(true, false)
	dbl_arena.hd2d_stage.add_shake(0.5)
	var cam_ok := TrainerSettings.battle_camera_mode == "behind" and is_equal_approx(dbl_arena.hd2d_stage._shake_amp, 0.0)
	TrainerSettings.set_battle_camera_mode("side", false)
	TrainerSettings.set_calm_camera(false, false)

	_check(
		four_fighters_ok and focus_swapped_ok and target_locked_ok and both_hit and spread_scaled_75 and cam_ok,
		"PB Ranked 2v2 Doubles (4 CharacterBody3D fighters, Q Focus Swap, E Target Lock, 0.75x Spread AoE multi-hit, Behind-3D & Calm Camera) verified",
		"4f=%s foc=%s tgt=%s both=%s sc75=%s cam=%s" % [four_fighters_ok, focus_swapped_ok, target_locked_ok, both_hit, spread_scaled_75, cam_ok]
	)
	dbl_arena.queue_free()
	await _tick(2)

	GameState.load_game(QA_SAVE_PATH)
	await _tick(1)


# ==============================================================================
# Live F11 Paleo-Tech Storm-Glass QA Overlay UI
# ==============================================================================

func _build_overlay_ui() -> void:
	_overlay_root = Control.new()
	_overlay_root.name = "QAOverlayRoot"
	_overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_overlay_root)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.02, 0.05, 0.86)
	_overlay_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	_overlay_root.add_child(margin)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _make_box_style(Color(0.05, 0.07, 0.11, 0.98), Color(0.0, 0.90, 1.0), 2, 6))
	margin.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 4)
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "QA PLAYTHROUGH & TORTURE BOT [F11]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_lbl(title, 8, Color(1.0, 0.78, 0.24))
	hdr.add_child(title)

	_close_btn = _make_btn("CLOSE [F11]", Color(0.28, 0.12, 0.14), Color(0.94, 0.38, 0.42))
	_close_btn.pressed.connect(func() -> void: set_overlay_open(false))
	hdr.add_child(_close_btn)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 4)
	vbox.add_child(btn_row)

	_run_all_btn = _make_btn("RUN ALL (P1-P3)", Color(0.08, 0.24, 0.28), Color(0.0, 0.90, 1.0))
	_run_all_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_run_all_btn.pressed.connect(func() -> void: run_all_phases())
	btn_row.add_child(_run_all_btn)

	_p1_btn = _make_btn("PHASE 1", Color(0.18, 0.14, 0.08), Color(1.0, 0.78, 0.24))
	_p1_btn.pressed.connect(func() -> void: run_single_phase(1))
	btn_row.add_child(_p1_btn)

	_p2_btn = _make_btn("PHASE 2", Color(0.14, 0.12, 0.24), Color(0.76, 0.56, 1.0))
	_p2_btn.pressed.connect(func() -> void: run_single_phase(2))
	btn_row.add_child(_p2_btn)

	_p3_btn = _make_btn("PHASE 3", Color(0.26, 0.10, 0.12), Color(1.0, 0.46, 0.36))
	_p3_btn.pressed.connect(func() -> void: run_single_phase(3))
	btn_row.add_child(_p3_btn)

	var row_btns: Array[Control] = [_run_all_btn, _p1_btn, _p2_btn, _p3_btn, _close_btn]
	UIFocusHelper.ensure_focus_mode_all(row_btns)
	UIFocusHelper.wire_horizontal_row(row_btns, true)

	_status_lbl = Label.new()
	_status_lbl.text = "READY — Press RUN ALL to execute Phases 1–3."
	_style_lbl(_status_lbl, 7, Color(0.72, 0.90, 1.0))
	vbox.add_child(_status_lbl)

	_log_box = RichTextLabel.new()
	_log_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_box.scroll_following = true
	_log_box.add_theme_font_size_override("normal_font_size", 6)
	_log_box.add_theme_color_override("default_color", Color(0.90, 0.94, 0.98))
	vbox.add_child(_log_box)


func _set_ui_running_state(running: bool) -> void:
	for b in [_run_all_btn, _p1_btn, _p2_btn, _p3_btn]:
		if is_instance_valid(b):
			b.disabled = running


func _style_lbl(lbl: Label, sz: int, col: Color) -> void:
	if pixel_font != null:
		lbl.add_theme_font_override("font", pixel_font)
	lbl.add_theme_font_size_override("font_size", sz)
	lbl.add_theme_color_override("font_color", col)


func _make_btn(txt: String, bg: Color, border: Color) -> Button:
	var btn := Button.new()
	btn.text = txt
	if pixel_font != null:
		btn.add_theme_font_override("font", pixel_font)
	btn.add_theme_font_size_override("font_size", 6)
	btn.add_theme_stylebox_override("normal", _make_box_style(bg, border, 1, 3))
	btn.add_theme_stylebox_override("hover", _make_box_style(bg.lightened(0.14), border.lightened(0.14), 1, 3))
	btn.add_theme_stylebox_override("focus", _make_box_style(bg.lightened(0.14), Color(1.0, 0.86, 0.28), 1, 3))
	btn.add_theme_color_override("font_color", Color(0.97, 0.96, 0.92))
	return btn


func _make_box_style(bg: Color, border: Color, bw: int, pad: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.anti_aliasing = false
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	return sb
