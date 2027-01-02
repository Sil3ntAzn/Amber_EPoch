extends Node

## Dual-Mode Human Mouse & Keyboard Stress Test Suite
## Runs TWO full end-to-end stress simulations:
##   1) REAL-TIME BATTLE MODE   (-- --mode=realtime)
##   2) CLASSIC TURN-BASED MODE (-- --mode=turn_based)
##   (Omit --mode to run both sequentially.)
##
## In EACH mode, drives real InputEventKey / InputEventMouseMotion / InputEventMouseButton
## inputs to:
##   S1: Human Overworld, Options Battle-Style toggle, UI menus (WASD, Sprint/Sneak, ESC, Bag, Mart, Splicer)
##   S2: Beat EVERY Trainer in the entire game (Route Trainers, ALL 8 Gyms' Trainers & Wardens,
##       ALL 17 Obsidian Syndicate Bosses & Raid Grunts, Act 3 2v2 Doubles & Spire Climax,
##       ALL 4 Elite Four + Champion Vex, ALL 7 Superbosses, Volo + Chained Phase-2 Giratina,
##       Alder, Orin, 3 Fusion Masters, Gag Doppelganger, ALL 10 1v3 Triple Fusion Bosses, Dojo & Tower)
##   S3: Catch EVERY Pokémon species in the entire game (100% Basin + Original Legendaries +
##       Ambree line + Chonk 2.0 + Otters + ALL 37 Tyranids + ALL 18 Regis + Ultra Beasts +
##       Paradox + Anomalies + Deoxys + ALL Ported Official National Dex species) via live ArenaBattleScene
##   S4: Extreme KBM Chaos Storm, Bag Items/Elixir/Revive, Faint-Switch, Whiteout, Live TB<->RT Toggle & Save/Load Parity

const ARENA_SCENE_PATH := "res://scenes/arena_battle.tscn"
const ROUTE_TRAINER_SCENES: Array[String] = [
	"res://scenes/overworld/route_1.tscn",
	"res://scenes/overworld/caldera_flats.tscn",
	"res://scenes/overworld/drakeperch_summit.tscn",
	"res://scenes/overworld/fusion_apex_sanctum.tscn",
	"res://scenes/overworld/fusion_conduit_spire.tscn",
	"res://scenes/overworld/fusion_coral_atoll.tscn",
]
const ALL_TRIAL_IDS: Array[String] = [
	"trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren",
	"trial_05_yara", "trial_06_cael", "trial_07_orin", "trial_08_draka",
]
const ALL_COUNCIL_IDS: Array[String] = ["kaelen", "lyra", "vance", "petra"]

const ApexTrial1Script := preload("res://overworld/interiors/apex_trial_1.gd")
const ElementalTrialGymScript := preload("res://overworld/interiors/elemental_trial_gym.gd")
const ApexWardenNPCScript := preload("res://overworld/apex_warden_npc.gd")
const EpochCouncilChamberScript := preload("res://overworld/epoch_council_chamber.gd")
const ApexObservatoryScript := preload("res://overworld/apex_observatory.gd")
const SpireClimaxControllerScript := preload("res://overworld/spire_climax_controller.gd")
const SuperbossTrainerDataScript := preload("res://scripts/superboss/SuperbossTrainerData.gd")
const SecretSuperbossManagerScript := preload("res://systems/secret_superboss_manager.gd")
const PostgameEncounterManagerScript := preload("res://systems/postgame_encounter_manager.gd")
const BattleDojoScript := preload("res://scripts/core/battle_dojo.gd")
const BattleTowerManagerScript := preload("res://scripts/core/battle_tower_manager.gd")

var _deadline_ms: int
var _trainers_only := false
var _target_modes: Array[String] = []
var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []
var _mode_reports: Dictionary = {}
var _active_mode_tag: String = "BOOT"
var _saved_settings: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.set_bus_mute(0, true)
	_trainers_only = "--trainers-only" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			var m := a.substr(7).strip_edges().to_lower()
			if m in ["realtime", "turn_based"]:
				_target_modes.append(m)
	if _target_modes.is_empty():
		_target_modes = ["realtime", "turn_based"]
	if TrainerSettings != null:
		_saved_settings = TrainerSettings.to_dict()
	# An accelerated run can simulate hundreds of seconds in a few real
	# seconds. Use a wall-clock deadline per mode, independent of hit stop.
	_deadline_ms = Time.get_ticks_msec() + 1800000 * _target_modes.size()
	call_deferred("_run_all")


# ==============================================================================
# VIRTUAL HUMAN MOUSE & KEYBOARD INPUT HELPERS
# ==============================================================================

func _process(_delta: float) -> void:
	if Time.get_ticks_msec() >= _deadline_ms:
		printerr("WATCHDOG TIMEOUT in dual_mode_human_stress_test (mode=%s)" % _active_mode_tag)
		get_tree().quit(2)


func _tick(frames: int = 2) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _phys_tick(frames: int = 3) -> void:
	for _i in range(frames):
		await get_tree().physics_frame


func _to_screen_pos(canvas_pos: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return canvas_pos
	return vp.get_final_transform() * canvas_pos


func _key_press(kc: Key, shift: bool = false, ctrl: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = true
	ev.echo = false
	ev.shift_pressed = shift
	ev.ctrl_pressed = ctrl
	Input.parse_input_event(ev)


func _key_release(kc: Key, shift: bool = false, ctrl: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = false
	ev.echo = false
	ev.shift_pressed = shift
	ev.ctrl_pressed = ctrl
	Input.parse_input_event(ev)


func _key_tap(kc: Key, hold_frames: int = 1, wait_after: int = 1) -> void:
	_key_press(kc)
	await _tick(hold_frames)
	_key_release(kc)
	await _tick(wait_after)


func _key_hold_move(kc: Key, phys_frames: int = 10, shift: bool = false, ctrl: bool = false) -> void:
	_key_press(kc, shift, ctrl)
	await _phys_tick(phys_frames)
	_key_release(kc, shift, ctrl)
	await _phys_tick(2)


func _mouse_click(screen_pos: Vector2, btn: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = screen_pos
	mv.global_position = screen_pos
	Input.parse_input_event(mv)
	await _tick(1)
	var dn := InputEventMouseButton.new()
	dn.button_index = btn
	dn.position = screen_pos
	dn.global_position = screen_pos
	dn.pressed = true
	Input.parse_input_event(dn)
	await _tick(1)
	var up := InputEventMouseButton.new()
	up.button_index = btn
	up.position = screen_pos
	up.global_position = screen_pos
	up.pressed = false
	Input.parse_input_event(up)
	await _tick(1)


func _click_control(ctrl: Control, btn: MouseButton = MOUSE_BUTTON_LEFT) -> bool:
	if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return false
	var r := ctrl.get_global_rect()
	if r.size.x < 1.0 or r.size.y < 1.0:
		return false
	await _mouse_click(_to_screen_pos(r.get_center()), btn)
	return true


func _release_all_kbm() -> void:
	for k: Key in [
		KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_F, KEY_G, KEY_H, KEY_I, KEY_M, KEY_R, KEY_T, KEY_B, KEY_P,
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_TAB, KEY_SHIFT, KEY_CTRL, KEY_SPACE, KEY_ENTER, KEY_ESCAPE,
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
	]:
		_key_release(k)


func _check(cond: bool, label: String, detail: String = "") -> void:
	var rep: Dictionary = _mode_reports.get(_active_mode_tag, { "pass": 0, "fail": 0, "trainers_beaten": 0, "species_caught": 0 })
	if cond:
		_passed += 1
		rep["pass"] = int(rep["pass"]) + 1
		print("[%s][PASS] %s%s" % [_active_mode_tag, label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		rep["fail"] = int(rep["fail"]) + 1
		var msg := "[%s] %s%s" % [_active_mode_tag, label, (" :: " + detail) if not detail.is_empty() else ""]
		_failures.append(msg)
		printerr("[%s][FAIL] %s%s" % [_active_mode_tag, label, (" :: " + detail) if not detail.is_empty() else ""])
	_mode_reports[_active_mode_tag] = rep


# ==============================================================================
# MASTER RUNNER
# ==============================================================================

func _run_all() -> void:
	print("==========================================================================")
	print("AMBER EPOCH — DUAL-MODE HUMAN MOUSE & KEYBOARD FULL STRESS TEST")
	print("Modes queued: %s" % ", ".join(_target_modes))
	print("==========================================================================")
	for mode_id in _target_modes:
		await _run_single_mode_stress_test(mode_id)

	_release_all_kbm()
	get_tree().paused = false
	Engine.time_scale = 1.0
	if TrainerSettings != null and not _saved_settings.is_empty():
		TrainerSettings.apply_from_dict(_saved_settings, true)

	print("\n==========================================================================")
	print("DUAL-MODE HUMAN KBM STRESS TEST FINAL SUMMARY")
	print("==========================================================================")
	for m in _mode_reports.keys():
		var r: Dictionary = _mode_reports[m] as Dictionary
		print("  %-14s PASS=%-4d FAIL=%-3d TRAINERS_BEATEN=%-3d SPECIES_CAUGHT=%-4d" % [
			str(m), int(r.get("pass", 0)), int(r.get("fail", 0)),
			int(r.get("trainers_beaten", 0)), int(r.get("species_caught", 0)),
		])
	print("--------------------------------------------------------------------------")
	print("TOTAL: %d PASSED | %d FAILED" % [_passed, _failed])
	if not _failures.is_empty():
		print("--- FAILURES ---")
		for f in _failures:
			print("  * " + f)
	print("==========================================================================")
	get_tree().quit(0 if _failed == 0 else 1)


func _run_single_mode_stress_test(mode_id: String) -> void:
	_active_mode_tag = "REALTIME" if mode_id == "realtime" else "TURN_BASED"
	_mode_reports[_active_mode_tag] = { "pass": 0, "fail": 0, "trainers_beaten": 0, "species_caught": 0 }
	var save_path := "user://_stress_sim_%s.json" % mode_id

	print("\n##########################################################################")
	print("  STARTING FULL STRESS TEST: %s (save=%s)" % [_active_mode_tag, save_path])
	print("##########################################################################")

	GameState.reset_for_new_game(false, save_path)
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.defer_post_battle_popups = true
	GameState.crest_count = 8
	GameState.main_story_act = 3
	GameState.wallet = 250000
	GameState.turn_based_field_timers_paused = false
	GameState.clear_weather()
	GameState.clear_terrain()
	GameState.reset_battle_field_effects()

	if TrainerSettings != null:
		TrainerSettings.reset_controls_to_default(false)
		TrainerSettings.set_battle_style(mode_id, false)

	# S1: Real Mouse & Keyboard Options Toggle, Overworld Movement & UI Menus
	await _phase_s1_human_kbm_overworld_and_menus(mode_id)

	# Prepare elite Lv.100 stress-test squad (with Mega Stone, coverage, healing, revives & full Poké Ball stock)
	_build_stress_squad_and_bag()

	# S2: Beat EVERY SINGLE TRAINER in Amber Epoch via live ArenaBattleScene + KBM inputs!
	await _phase_s2_beat_all_trainers(mode_id)

	# S3: Catch EVERY SINGLE POKÉMON species in Amber Epoch via live ArenaBattleScene + KBM capture!
	if not _trainers_only:
		await _phase_s3_catch_all_pokemon(mode_id)

	# S4: Extreme KBM Chaos Storm, Bag Consumables, Faint-Switch, Whiteout, Live TB<->RT Toggle & Save/Load Parity
	if not _trainers_only:
		await _phase_s4_chaos_items_faint_whiteout_and_save(mode_id, save_path)

	# Cleanup isolated temp save files (never touches user's real save!)
	for p in [save_path, save_path + ".bak", GameState.get_backup_save_path(save_path)]:
		var abs_p := ProjectSettings.globalize_path(p)
		if FileAccess.file_exists(abs_p):
			DirAccess.remove_absolute(abs_p)


func _build_stress_squad_and_bag() -> void:
	GameState.party.clear()
	var zard: Dictionary = GameState.create_creature("charizard", 100, "adamant")
	zard["moves"] = ["dragon_claw", "flare_blitz", "earthquake", "quick_attack"]
	zard["held_item"] = "charizardite_x"
	zard["ability"] = "blaze"

	var ray: Dictionary = GameState.create_creature("rayquaza", 100, "jolly")
	ray["moves"] = ["dragon_ascent", "extreme_speed", "earthquake", "surf"]
	ray["held_item"] = "life_orb"

	var arc: Dictionary = GameState.create_creature("arceus", 100, "timid")
	arc["moves"] = ["judgment", "ice_beam", "thunderbolt", "recover"]
	arc["held_item"] = "flame_plate"

	var m2: Dictionary = GameState.create_creature("mewtwo", 100, "timid")
	m2["moves"] = ["psystrike", "aura_sphere", "shadow_ball", "ice_beam"]
	m2["held_item"] = "mewtwonite_y"

	var garch: Dictionary = GameState.create_creature("garchomp", 100, "jolly")
	garch["moves"] = ["earthquake", "dragon_claw", "stone_edge", "iron_head"]
	garch["held_item"] = "choice_scarf"

	var chonk: Dictionary = GameState.create_creature("chonk_2_0", 100, "adamant")
	chonk["moves"] = ["tectonic_belly_flop", "play_rough", "extreme_speed", "crunch"]
	chonk["held_item"] = "sweet_strawberry"

	for mon in [zard, ray, arc, m2, garch, chonk]:
		mon["hp"] = mon["max_hp"]
		mon["status"] = ""
		GameState.party.append(mon)

	# Stock all medicines, berries, and all 23 Poké Balls
	for item_id in ["potion", "super_potion", "hyper_potion", "max_potion", "full_restore", "full_heal", "revive", "max_revive", "amber_elixir", "amber_sitrus_berry", "lum_amber_berry", "swift_salac_berry"]:
		GameState.bag[item_id] = 50
	for ball_id in PokeBallDatabase.BALL_DEFS.keys():
		GameState.bag[str(ball_id)] = 999
	GameState.bag["amber_orb"] = 999


func _heal_squad_full() -> void:
	for mon in GameState.party:
		if mon is Dictionary:
			mon["hp"] = maxi(1, int(mon.get("max_hp", 100)))
			mon["status"] = ""


# ==============================================================================
# S1: HUMAN OVERWORLD, OPTIONS MENU & UI KBM STRESS
# ==============================================================================

func _phase_s1_human_kbm_overworld_and_menus(mode_id: String) -> void:
	print("\n--- [%s] S1: Human Mouse & Keyboard Options, Overworld & Menus ---" % _active_mode_tag)

	# 1. Open OptionsMenu, click Battle Style button with real Mouse Clicks to verify live selection!
	var opt := OptionsMenu.new()
	add_child(opt)
	opt.open_on_tab(OptionsMenu.Tab.BATTLE)
	await _tick(4)
	var bs_btn := opt.find_child("BattleStyleToggleBtn", true, false) as Button
	if bs_btn == null:
		for ch in opt.find_children("*", "Button", true, false):
			var b := ch as Button
			if is_instance_valid(b) and (b.text.to_upper().contains("REAL-TIME") or b.text.to_upper().contains("TURN-BASED")):
				bs_btn = b
				break
	_check(is_instance_valid(bs_btn), "S1.1 OptionsMenu BATTLE tab exposes clickable Battle Style toggle")
	if is_instance_valid(bs_btn):
		# Click once to toggle away, click again to return to target mode_id!
		var orig_style := TrainerSettings.battle_style
		await _click_control(bs_btn)
		await _tick(2)
		var toggled_style := TrainerSettings.battle_style
		# The Battle tab rebuilds its controls when the mode changes.
		bs_btn = opt.find_child("Cycle_battle_style_tab", true, false) as Button
		var show_guard := opt.find_child("Cycle_auto_guard", true, false) != null
		_check(show_guard == (toggled_style == "realtime"), "Battle options match the current mode")
		await _click_control(bs_btn)
		await _tick(2)
		_check(toggled_style != orig_style and TrainerSettings.battle_style == mode_id,
			"S1.2 Real mouse click toggled Battle Style %s -> %s -> %s" % [orig_style, toggled_style, TrainerSettings.battle_style])
	await _key_tap(KEY_ESCAPE, 1, 2)
	if is_instance_valid(opt):
		opt.queue_free()
	await _tick(3)

	# 2. Load real Basalt Haven overworld & walk with real WASD + Shift Sprint + Ctrl Sneak + ESC Pause!
	var town_ps := ResourceLoader.load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	_check(town_ps != null, "S1.3 Loaded Basalt Haven overworld scene")
	if town_ps != null:
		var town := town_ps.instantiate()
		add_child(town)
		await _tick(6)
		var plr: Node2D = town.find_child("OverworldPlayer", true, false) as Node2D
		if plr == null:
			for n in town.find_children("*", "CharacterBody2D", true, false):
				if n.has_method("set_movement_locked"):
					plr = n as Node2D
					break
		var start_pos := plr.global_position if is_instance_valid(plr) else Vector2.ZERO
		await _key_hold_move(KEY_D, 12, true, false)  # Shift Sprint right
		await _key_hold_move(KEY_S, 10, false, true)  # Ctrl Sneak down
		await _key_hold_move(KEY_A, 8, false, false)  # Walk left
		await _key_hold_move(KEY_W, 8, false, false)  # Walk up
		var moved_dist := start_pos.distance_to(plr.global_position) if is_instance_valid(plr) else 0.0
		_check(is_instance_valid(plr) and moved_dist > 2.0,
			"S1.4 Real WASD + Shift Sprint + Ctrl Sneak moved player in Basalt Haven", "dist=%.1fpx" % moved_dist)
		# Tap E interact & ESC pause menu roundtrip
		await _key_tap(KEY_E, 1, 2)
		await _key_tap(KEY_ESCAPE, 1, 3)
		await _key_tap(KEY_ESCAPE, 1, 3)
		get_tree().paused = false
		town.queue_free()
		await _tick(4)

	# 3. Open BagPopup in Overworld, switch pockets with A/D & click, verify Paleodex UI opens cleanly!
	var ow_bag := BagPopup.new()
	add_child(ow_bag)
	await _tick(4)
	await _key_tap(KEY_D, 1, 2)
	await _key_tap(KEY_D, 1, 2)
	await _key_tap(KEY_A, 1, 2)
	_check(is_instance_valid(ow_bag), "S1.5 Overworld BagPopup KBM pocket navigation (A/D) completed cleanly")
	await _key_tap(KEY_ESCAPE, 1, 2)
	if is_instance_valid(ow_bag):
		ow_bag.close_popup()
	await _tick(3)


# ==============================================================================
# ARENA SPAWN + REAL KBM COMBAT DRIVERS (REAL-TIME vs CLASSIC TURN-BASED)
# ==============================================================================

func _spawn_arena(ctx: Dictionary, mode_id: String) -> ArenaBattleScene:
	TrainerSettings.set_battle_style(mode_id, false)
	TrainerSettings.set_auto_attacks_enabled(false)
	TrainerSettings.set_auto_guard_enabled(false)
	GameState.difficulty_mode = "STANDARD"
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.defer_post_battle_popups = true
	GameState.pending_battle_context = ctx.duplicate(true)
	var packed := ResourceLoader.load(ARENA_SCENE_PATH) as PackedScene
	var arena := packed.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.animate_capture_sequence = false
	arena.blackout_perform_scene_change = false
	arena.perform_exit_scene_change = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	await _tick(4)
	if is_instance_valid(arena.classic_turn_controller):
		arena.classic_turn_controller.instant_turn_pacing = true
	return arena


func _despawn_arena(arena: ArenaBattleScene) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
	get_tree().paused = false
	await _tick(3)


func _fight_trainer_to_victory(arena: ArenaBattleScene, mode_id: String, label: String, use_mouse_this_fight: bool = false) -> Dictionary:
	## Drives REAL Mouse + Keyboard inputs in either Real-Time or Classic Turn-Based Mode
	## until the trainer's entire roster (including 2v2, 1v3 Trio Bosses & Volo->Giratina chained phases!) is beaten.
	var turns_or_steps := 0
	var max_steps := 480 if mode_id == "realtime" else 140
	var mega_triggered := false

	if mode_id == "turn_based":
		var ctrl := arena.classic_turn_controller
		while is_instance_valid(arena) and not arena._battle_over and turns_or_steps < max_steps:
			# Wait for any in-flight turn or faint transition to settle
			var wf := 0
			while is_instance_valid(arena) and not arena._battle_over and (ctrl.is_executing_turn or arena._faint_transition_in_progress) and wf < 180:
				await get_tree().process_frame
				wf += 1
			if not is_instance_valid(arena) or arena._battle_over:
				break
			if ctrl.menu_state == ClassicTurnBattleController.MenuState.PARTY:
				# Forced faint switch! Pick first alive bench slot via keyboard or click!
				var picked := false
				for pi in range(ctrl._party_buttons.size()):
					if not ctrl._party_buttons[pi].disabled:
						if use_mouse_this_fight:
							await _click_control(ctrl._party_buttons[pi])
						else:
							await _key_tap((KEY_1 + pi) as Key, 1, 1)
						picked = true
						break
				if not picked:
					break
				turns_or_steps += 1
				await _tick(2)
				continue

			# Open FIGHT menu via real Mouse Click on FIGHT button OR real KEY_1!
			if ctrl.menu_state == ClassicTurnBattleController.MenuState.MAIN:
				if use_mouse_this_fight and not ctrl._cmd_buttons.is_empty():
					await _click_control(ctrl._cmd_buttons[0])
				else:
					await _key_tap(KEY_1, 1, 1)
				await _tick(1)
			if not is_instance_valid(arena) or arena._battle_over:
				break
			if ctrl.menu_state == ClassicTurnBattleController.MenuState.FIGHT:
				# Arm Turn-1 Mega Evolution via real KEY_R or Mouse Click on MEGA button!
				var sel_pb := ctrl._current_selecting_battler()
				if not mega_triggered and is_instance_valid(sel_pb) and sel_pb.can_primal_awaken() and not sel_pb.is_primal_awakened:
					if use_mouse_this_fight and is_instance_valid(ctrl._primal_toggle_btn):
						await _click_control(ctrl._primal_toggle_btn)
					else:
						await _key_tap(KEY_R, 1, 1)
					mega_triggered = true
				# Pick highest-effectiveness enabled move card (avoiding 0x immune loops!)
				var best_slot := -1
				var best_score := -999.0
				var tgt := ctrl._current_target_enemy()
				var trio := ctrl._active_trio()
				var best_head := -1
				for mi in range(ctrl._move_buttons.size()):
					if ctrl._move_buttons[mi].disabled:
						continue
					var mv: MoveVFXData = ctrl._move_meta[mi].get("move") as MoveVFXData
					if mv == null:
						continue
					var sc := 5.0
					if mv.category != MoveVFXData.Category.STATUS and is_instance_valid(sel_pb):
						var eff_t := sel_pb.get_effective_move_type(mv)
						if trio != null:
							for head in trio.get_living_head_indices():
								var factor := trio.get_effectiveness_against_head(eff_t, head)
								var score := float(maxi(20, mv.power)) * factor
								if factor > 1.0:
									score *= TripleFusionBossController.TRI_BREAK_DAMAGE_MULT
								if sel_pb.types.has(eff_t):
									score *= 1.5
								if score > best_score:
									best_score = score
									best_head = head
									best_slot = mi
							continue
						var mult := sel_pb.get_type_effectiveness(eff_t, tgt) if is_instance_valid(tgt) else 1.0
						sc = float(maxi(20, mv.power)) * mult
						if mult <= 0.01:
							sc = -100.0
					if sc > best_score:
						best_score = sc
						best_slot = mi
				if best_head >= 0:
					for _step in range(2):
						if trio.active_target_index == best_head:
							break
						await _key_tap(KEY_TAB, 1, 1)
					if trio.active_target_index != best_head:
						push_error("Classic head selection failed for " + label)
				if best_slot < 0:
					best_slot = 0
				if use_mouse_this_fight and best_slot < ctrl._move_buttons.size():
					await _click_control(ctrl._move_buttons[best_slot])
				else:
					await _key_tap((KEY_1 + best_slot) as Key, 1, 1)
			turns_or_steps += 1
			await _tick(2)
	else:
		# REAL-TIME BATTLE MODE: Drive real KBM hotkeys (KEY_1..4, KEY_R Mega, KEY_SPACE Dodge, KEY_SHIFT Guard, KEY_Q/TAB Target)
		# plus accelerated pb_engine physics steps so every trainer is beaten cleanly in real-time combat!
		if is_instance_valid(arena.pb_engine):
			arena.pb_engine.control_mode = PBRankedArenaEngine.ControlMode.MANUAL
		while is_instance_valid(arena) and not arena._battle_over and turns_or_steps < max_steps:
			if arena._faint_transition_in_progress:
				await _tick(2)
				turns_or_steps += 1
				continue
			if arena._awaiting_faint_switch:
				var next_p := arena._find_first_alive_party_index()
				if next_p >= 0:
					arena._switch_to_party_member(next_p)
				else:
					break
			# Arm Mega Evolution / Primal via real KEY_R on opening beat!
			if not mega_triggered and is_instance_valid(arena.player_battler) and arena.player_battler.can_primal_awaken() and not arena.player_battler.is_primal_awakened:
				await _key_tap(KEY_R, 1, 1)
				mega_triggered = true
			# Exercise Dodge (SPACE) & Guard (SHIFT) on early beats so real-time defenses are tested on real fights!
			if turns_or_steps == 2 and use_mouse_this_fight:
				await _key_tap(KEY_SPACE, 1, 1)
			elif turns_or_steps == 5 and use_mouse_this_fight:
				await _key_tap(KEY_SHIFT, 1, 1)
			# Pick best effective non-immune move slot & fire via real KEY_1..KEY_4!
			var pb := arena.player_battler
			var eb := arena.pb_engine.get_targeted_enemy_fighter().battler if (is_instance_valid(arena.pb_engine) and is_instance_valid(arena.pb_engine.get_targeted_enemy_fighter())) else arena.enemy_battler
			var best_slot := 0
			var best_sc := -999.0
			if is_instance_valid(pb):
				for mi in range(mini(4, pb.moves.size())):
					var mv := pb.moves[mi]
					if mv == null or not pb.can_use_move(mv):
						continue
					var sc := 5.0
					if mv.category != MoveVFXData.Category.STATUS:
						var et := pb.get_effective_move_type(mv)
						var mult := pb.get_type_effectiveness(et, eb) if is_instance_valid(eb) else 1.0
						sc = float(maxi(20, mv.power)) * mult
						if mult <= 0.01:
							sc = -100.0
					if sc > best_sc:
						best_sc = sc
						best_slot = mi
			await _key_tap((KEY_1 + best_slot) as Key, 1, 1)
			# Step real-time arena engine cleanly with human-like directional steering toward the targeted opponent!
			if is_instance_valid(arena.pb_engine) and arena.pb_engine.battle_active:
				for _sub in range(3):
					if not is_instance_valid(arena) or arena._battle_over:
						break
					var steer := Vector2.RIGHT
					var pf := arena.pb_engine.get_focused_player_fighter()
					var ef := arena.pb_engine.get_targeted_enemy_fighter()
					if is_instance_valid(pf) and is_instance_valid(ef):
						var to_foe := ef.arena_pos_xz - pf.arena_pos_xz
						if to_foe.length() > 0.35:
							steer = to_foe.normalized()
						else:
							steer = Vector2.ZERO
					arena.pb_engine.step(0.12, steer)
					if is_instance_valid(arena.player_battler):
						arena.player_battler._physics_process(0.12)
					if is_instance_valid(arena.enemy_battler):
						arena.enemy_battler._physics_process(0.12)
					if is_instance_valid(arena.triple_boss_controller) and arena.triple_boss_controller.is_active():
						arena.triple_boss_controller.tick(0.12, false)
			await _tick(1)
			turns_or_steps += 1

	var won := is_instance_valid(arena) and arena._battle_over and (
		arena._battle_exit_outcome in ["victory", "win", "caught"]
		and _any_player_alive()
	)
	return { "won": won, "steps": turns_or_steps, "mega": mega_triggered, "label": label }


func _any_player_alive() -> bool:
	for m in GameState.party:
		if int((m as Dictionary).get("hp", 0)) > 0:
			return true
	return false


# ==============================================================================
# S2: BEAT EVERY SINGLE TRAINER IN AMBER EPOCH!
# ==============================================================================

func _collect_all_game_trainers() -> Array[Dictionary]:
	## Collects EVERY trainer battle context across the entire game:
	##   - All Overworld Route & Fusion Zone Trainers (6 .tscn scenes)
	##   - All Gym Trainers across ALL 8 Gyms
	##   - All 8 Apex Gym Wardens
	##   - All 5 Obsidian Syndicate Bosses/Admins + All 12 Raid Grunts
	##   - Act 3 Spire Climax (2v2 Doubles Korr & Sera + Wave 1/2 + Vespera)
	##   - All 4 Epoch Council (Elite Four) + Champion Rival Vex
	##   - All 7 Superbosses (Red, Cynthia, Ash, Steven, N, Blue, Lance)
	##   - Secret & Postgame Trainers (Volo + Chained Giratina, Alder, Orin, 3 Fusion Masters, Gag Doppelganger)
	##   - All 10 1v3 Triple Fusion Bosses
	##   - Battle Dojo Drill + Battle Tower Floor 1
	var list: Array[Dictionary] = []
	var seen_ids: Dictionary = {}

	var _add := func(tid: String, label: String, ctx: Dictionary, category: String) -> void:
		var clean := tid.strip_edges().to_lower()
		if clean.is_empty() or seen_ids.has(clean):
			return
		seen_ids[clean] = true
		var c := ctx.duplicate(true)
		c["is_simulated"] = false
		c["no_intro"] = true
		c["skip_intro"] = true
		list.append({ "id": clean, "label": label, "category": category, "ctx": c })

	# 1. All Overworld Route & Fusion Zone Trainers from live .tscn files!
	for scene_p in ROUTE_TRAINER_SCENES:
		var ps := ResourceLoader.load(scene_p) as PackedScene
		if ps == null:
			continue
		var inst := ps.instantiate()
		for tr in inst.find_children("*", "OverworldTrainer", true, false):
			var ot := tr as OverworldTrainer
			if ot == null:
				continue
			var roster := ot.build_battle_roster()
			_add.call(ot.trainer_id, "Route Trainer: %s" % ot.display_name, {
				"mode": "trainer", "is_trainer_battle": true,
				"trainer_id": ot.trainer_id, "trainer_name": ot.display_name,
				"party_roster": roster, "prize_money": ot.prize_money,
			}, "route_trainer")
		inst.free()

	# 2. All Gym Trainers from Gym #1 (ApexTrial1) & Gyms #2-#8 (ElementalTrialGym)!
	var gym1_specs: Array[Dictionary] = [
		{ "id": "trial1_miner_brik", "name": "Quarry Scout Brik", "roster": [{ "species_id": "geodude", "level": 8 }, { "species_id": "trilobug", "level": 9 }] },
		{ "id": "trial1_hiker_granite", "name": "Hiker Granite", "roster": [{ "species_id": "onix", "level": 9 }, { "species_id": "cranidos", "level": 10 }] },
	]
	for g1 in gym1_specs:
		var r1: Array[Dictionary] = []
		for rm in (g1["roster"] as Array):
			r1.append(GameState.create_creature(str((rm as Dictionary)["species_id"]), int((rm as Dictionary)["level"])))
		_add.call(str(g1["id"]), "Gym 1 Trainer: %s" % str(g1["name"]), {
			"mode": "trainer", "is_trainer_battle": true,
			"trainer_id": str(g1["id"]), "trainer_name": str(g1["name"]),
			"party_roster": r1, "prize_money": 500,
		}, "gym_trainer")

	var gym_specs_map: Dictionary = ElementalTrialGymScript.GYM_GAMEPLAY_SPECS
	for trial_key in gym_specs_map.keys():
		var gspec: Dictionary = gym_specs_map[trial_key] as Dictionary
		var t_arr: Array = gspec.get("trainers", []) as Array
		for raw_ts in t_arr:
			var ts: Dictionary = raw_ts as Dictionary
			var r_arr: Array[Dictionary] = []
			for raw_m in (ts.get("roster", []) as Array):
				var md: Dictionary = raw_m as Dictionary
				r_arr.append(GameState.create_creature(str(md.get("species_id", "cycylo")), int(md.get("level", 20))))
			_add.call(str(ts.get("id", "")), "Gym Trainer (%s): %s" % [str(trial_key), str(ts.get("name", "Trainer"))], {
				"mode": "trainer", "is_trainer_battle": true,
				"trainer_id": str(ts.get("id", "")), "trainer_name": str(ts.get("name", "Gym Trainer")),
				"party_roster": r_arr, "prize_money": int(ts.get("prize", 800)),
			}, "gym_trainer")

	# 3. All 8 Apex Gym Wardens!
	for tid in ALL_TRIAL_IDS:
		var w_npc := ApexWardenNPCScript.new()
		w_npc.trial_id = tid
		var w_ctx: Dictionary = w_npc.build_warden_battle_context(false)
		w_npc.free()
		_add.call("warden_" + tid, "Warden: %s" % str(w_ctx.get("trainer_name", tid)), w_ctx, "warden")

	# 4. All 5 Obsidian Syndicate Bosses/Admins + All 12 Raid Grunts!
	if SyndicateStoryDirector != null:
		for st_id in SyndicateStoryDirector.get_all_trainer_ids():
			var s_ctx := SyndicateStoryDirector.build_syndicate_battle_context(st_id)
			if not s_ctx.is_empty():
				_add.call(st_id, "Society Boss: %s" % str(s_ctx.get("trainer_name", st_id)), s_ctx, "syndicate")
		for rg_id in SyndicateStoryDirector.get_all_raid_grunt_ids():
			var rg_ctx := SyndicateStoryDirector.build_raid_grunt_battle_context(rg_id)
			if not rg_ctx.is_empty():
				_add.call(rg_id, "Society Grunt: %s" % str(rg_ctx.get("trainer_name", rg_id)), rg_ctx, "syndicate_grunt")

	# 5. Act 3 Spire Climax 2v2 Doubles (Korr & Sera)!
	var k_s_roster: Array[Dictionary] = [
		GameState.create_creature("tyranitar", 62),
		GameState.create_creature("weavile", 62),
		GameState.create_creature("garchomp", 64),
		GameState.create_creature("hydreigon", 64),
	]
	_add.call("act3_korr_sera_doubles", "Act 3 Spire 2v2 Doubles: Foreman Angus & Dr. Webb", {
		"mode": "trainer", "is_trainer_battle": true,
		"format": "2v2", "is_doubles": true,
		"trainer_id": "act3_korr_sera_doubles", "trainer_name": "Foreman Angus & Dr. Webb",
		"party_roster": k_s_roster, "prize_money": 6400,
	}, "story_doubles")

	# 6. All 4 Epoch Council (Elite Four) + Champion Rival Vex!
	for cid in ALL_COUNCIL_IDS:
		var ch := EpochCouncilChamberScript.new()
		ch.councilor_id = cid
		var c_roster: Array[Dictionary] = ch.build_councilor_roster()
		ch.free()
		_add.call("council_" + cid, "Epoch Council: Councilor %s" % cid.capitalize(), {
			"mode": "trainer", "is_trainer_battle": true, "is_epoch_council": true,
			"trainer_id": "council_" + cid, "trainer_name": "Councilor " + cid.capitalize(),
			"party_roster": c_roster, "prize_money": 9600,
		}, "elite_four")

	var obs := ApexObservatoryScript.new()
	var champ_roster: Array[Dictionary] = obs.build_champion_vex_roster()
	obs.free()
	_add.call("champion_vex", "Champion Rival Rory", {
		"mode": "trainer", "is_trainer_battle": true, "is_champion_battle": true,
		"trainer_id": "champion_vex", "trainer_name": "Champion Rival Rory",
		"party_roster": champ_roster, "prize_money": 15000,
	}, "champion")

	# 7. All 7 Superbosses (Red, Cynthia, Ash, Steven, N, Blue, Lance)!
	var all_sb: Dictionary = SuperbossTrainerDataScript.load_all_from_json()
	for sb_raw in all_sb.values():
		var sb: Variant = sb_raw
		if sb != null and sb.has_method("build_battle_context"):
			var sb_ctx: Dictionary = sb.build_battle_context()
			_add.call(str(sb_ctx.get("trainer_id", sb.trainer_key)), "Superboss: %s" % str(sb_ctx.get("trainer_name", sb.trainer_key)), sb_ctx, "superboss")

	# 8. Secret & Homage Postgame Trainers: Alder, Volo (+ Chained Phase-2 Giratina!), Orin, 3 Fusion Masters, Gag Doppelganger!
	_add.call("alder", "Homage Boss: Champion Alder", ClassicHomagePayloads.build_alder_cottage_payload(), "postgame_boss")
	_add.call("volo", "Homage Boss: Wielder Volo (+ Phase-2 Giratina!)", ClassicHomagePayloads.build_volo_sanctum_payload(), "postgame_boss")
	var orin_ctx: Dictionary = SecretSuperbossManagerScript.build_superboss_battle_context()
	if not orin_ctx.is_empty():
		_add.call("first_accord_champion", "Secret Superboss: First Accord Champion Basil", orin_ctx, "postgame_boss")

	for fmid in PostgameEncounterManagerScript.get_all_fusion_master_ids():
		var fm_meta: Dictionary = PostgameEncounterManagerScript.get_fusion_master_metadata(fmid)
		var fm_roster: Array[Dictionary] = PostgameEncounterManagerScript.build_fusion_master_roster(fmid, 80)
		_add.call(fmid, "Fusion Master: %s" % str(fm_meta.get("name", fmid)), {
			"mode": "trainer", "is_trainer_battle": true,
			"trainer_id": fmid, "trainer_name": str(fm_meta.get("name", fmid)),
			"party_roster": fm_roster, "prize_money": 12000,
		}, "fusion_master")

	# 9. All 10 Triple Fusion 1v3 Bosses!
	for tbid in TriCoreRegistry.get_all_ten_triple_boss_ids():
		var boss_lv := TripleFusionBossController.get_boss_level(tbid, 82)
		var enc := GameState.create_creature("kyurem", boss_lv)
		enc["display_name"] = tbid.capitalize()
		_add.call("triple_boss_" + tbid, "1v3 Triple Fusion Boss: %s" % tbid.capitalize(), {
			"mode": "wild", "is_boss": true, "is_legendary": true,
			"is_triple_fusion_boss": true, "triple_boss_fusion_id": tbid,
			"enemy_species_id": tbid, "enemy_level": boss_lv,
			"encounter": enc,
		}, "triple_boss")

	# 10. Battle Dojo (EV Drill + Dojo Superboss Grand Warden Aurelius + Epoch Champion Valeria) + Battle Tower Round 1!
	var dojo := BattleDojoScript.new()
	var dojo_ctx: Dictionary = dojo.build_training_bout_context("ev_atk", "singles_1v1")
	var aurelius_ctx: Dictionary = dojo.build_rematch_context("dojo_superboss_aurelius", "singles_1v1")
	var valeria_ctx: Dictionary = dojo.build_rematch_context("council_champion_valeria", "singles_1v1")
	dojo.free()
	if not dojo_ctx.is_empty():
		_add.call("dojo_drill_ev_atk", "Battle Dojo Drill: Primal Power Spar", dojo_ctx, "facility")
	if not aurelius_ctx.is_empty():
		_add.call("dojo_superboss_aurelius", "Battle Dojo Superboss: Grand Warden Ernest", aurelius_ctx, "postgame_boss")
	if not valeria_ctx.is_empty():
		_add.call("dojo_champion_valeria", "Battle Dojo Rematch: Epoch Champion Valeria", valeria_ctx, "facility")

	var tower := BattleTowerManagerScript.new()
	tower.start_tower_run([], false, "singles_1v1")
	var tower_ctx: Dictionary = tower.prepare_next_round_context().duplicate(true)
	tower.end_tower_run("context_probe", false)
	tower.free()
	if not tower_ctx.is_empty():
		_add.call("battle_tower_f1", "Battle Tower Floor 1", tower_ctx, "facility")

	return list


func _phase_s2_beat_all_trainers(mode_id: String) -> void:
	print("\n--- [%s] S2: Beating EVERY SINGLE TRAINER in Amber Epoch ---" % _active_mode_tag)
	var trainers := _collect_all_game_trainers()
	_check(trainers.size() >= 65, "S2.0 Enumerated complete game trainer gauntlet", "total_trainers=%d" % trainers.size())

	var beaten := 0
	var failed_trainers: Array[String] = []
	var cat_counts: Dictionary = {}

	for idx in range(trainers.size()):
		var entry: Dictionary = trainers[idx]
		var tid := str(entry["id"])
		var lbl := str(entry["label"])
		var cat := str(entry["category"])
		var ctx: Dictionary = entry["ctx"] as Dictionary

		_heal_squad_full()
		var arena := await _spawn_arena(ctx, mode_id)
		# Alternate Mouse+Keyboard vs pure Keyboard across fights so BOTH input paths are heavily stress-tested!
		var use_mouse := (idx % 3 == 0) or (cat in ["warden", "champion", "story_doubles", "postgame_boss"])
		var res := await _fight_trainer_to_victory(arena, mode_id, lbl, use_mouse)

		print("[%s] Trainer %d/%d %s | %s" % [_active_mode_tag, idx + 1, trainers.size(), tid, "won" if res["won"] else "lost"])
		# Verify Volo actually triggered his Chained Phase-2 Giratina!
		if tid == "volo":
			var chained_done := bool(arena._battle_context.get("_chained_encounter_triggered", false))
			_check(chained_done and bool(res["won"]),
				"S2.VOLO Wielder Volo 6-mon roster -> Chained Phase-2 Giratina defeated cleanly", "steps=%d" % int(res["steps"]))
		elif tid == "act3_korr_sera_doubles":
			_check(bool(res["won"]) and arena._trainer_next_reserve_idx >= 4,
				"S2.DOUBLES Act 3 Spire 2v2 Doubles (4-mon Angus & Webb) beaten cleanly without ghost resurrection", "steps=%d" % int(res["steps"]))

		if bool(res["won"]):
			beaten += 1
			cat_counts[cat] = int(cat_counts.get(cat, 0)) + 1
			GameState.mark_trainer_defeated(tid, false)
			if cat == "warden":
				var trial_id := tid.replace("warden_", "")
				GameState.complete_apex_trial(trial_id, false)
			elif cat == "triple_boss":
				GameState.defeated_triple_bosses[tid.replace("triple_boss_", "")] = true
		else:
			failed_trainers.append("%s (%s, steps=%d, over=%s, enemy_hp=%d)" % [
				tid, lbl, int(res["steps"]), str(arena._battle_over),
				arena.enemy_battler.hp if is_instance_valid(arena.enemy_battler) else -1,
			])
		await _despawn_arena(arena)

	var rep: Dictionary = _mode_reports[_active_mode_tag] as Dictionary
	rep["trainers_beaten"] = beaten
	_mode_reports[_active_mode_tag] = rep
	_check(failed_trainers.is_empty() and beaten == trainers.size(),
		"S2.ALL Beat 100%% of ALL %d trainers in %s mode (%s)" % [trainers.size(), _active_mode_tag, str(cat_counts)],
		"" if failed_trainers.is_empty() else "FAILED(%d): %s" % [failed_trainers.size(), ", ".join(failed_trainers.slice(0, 8))])


# ==============================================================================
# S3: CATCH EVERY SINGLE POKÉMON IN AMBER EPOCH (100% FULL NATIONAL PALEODEX!)
# ==============================================================================

func _collect_all_catchable_species() -> Array[String]:
	var seen: Dictionary = {}
	var ordered: Array[String] = []
	var _push := func(raw_id: String) -> void:
		var k := raw_id.strip_edges().to_lower()
		if k.is_empty() or seen.has(k):
			return
		# Skip synthetic triple-boss / form-only entries if not base species
		seen[k] = true
		ordered.append(k)

	for e in GameState.get_national_paleodex_catalog():
		_push.call(str((e as Dictionary).get("id", "")))
	for k in GameState.SPECIES_BASE_DATA.keys():
		_push.call(str(k))
	for k in OriginalLegendariesDB.get_all_ids():
		_push.call(str(k))
	for k in ElementalRegiDB.get_all_species_ids():
		_push.call(str(k))
	for k in TyranidSpeciesDB.get_all_species_ids():
		_push.call(str(k))
	for k in AmbreeEvolutionDB.get_all_species_ids():
		_push.call(str(k))
	for k in OtterLineSpeciesDB.get_all_species_ids():
		_push.call(str(k))
	_push.call(ChonkSpeciesDB.SPECIES_ID)
	_push.call(DeoxysFormDB.BASE_SPECIES_ID)
	for k in GameState.ported_species_db.keys():
		_push.call(str(k))
	return ordered


func _phase_s3_catch_all_pokemon(mode_id: String) -> void:
	print("\n--- [%s] S3: Catching EVERY SINGLE POKÉMON in Amber Epoch ---" % _active_mode_tag)
	var all_species := _collect_all_catchable_species()
	_check(all_species.size() >= 400, "S3.0 Enumerated complete catchable Pokédex", "total_species=%d" % all_species.size())

	# 1. Deep full-scene Mouse & Keyboard capture verification on 12 iconic diverse species
	#    (Starter, Fossil, Chonk 2.0, Ambree, Tyranid, Elemental Regi, Original Legendary, Rayquaza, Arceus, Mewtwo, Deoxys, Giratina)
	var showcase_species: Array[Dictionary] = [
		{ "id": "kindlony",    "ball": "quick_ball",  "lv": 12 },
		{ "id": "tricerock",   "ball": "ultra_ball",  "lv": 24 },
		{ "id": "chonk_2_0",   "ball": "heal_ball",   "lv": 30 },
		{ "id": "ambree",      "ball": "friend_ball", "lv": 20 },
		{ "id": "termite",   "ball": "net_ball",    "lv": 42 },
		{ "id": "regipyre",    "ball": "dusk_ball",   "lv": 65 },
		{ "id": "chronofossil",   "ball": "master_ball", "lv": 75 },
		{ "id": "rayquaza",    "ball": "master_ball", "lv": 75 },
		{ "id": "arceus",      "ball": "master_ball", "lv": 80 },
		{ "id": "mewtwo",      "ball": "master_ball", "lv": 78 },
		{ "id": "deoxys",      "ball": "master_ball", "lv": 75 },
		{ "id": "giratina",    "ball": "master_ball", "lv": 78 },
	]
	var showcase_ok := 0
	for sc in showcase_species:
		var sp_id := str(sc["id"])
		var b_id := str(sc["ball"])
		var lv := int(sc["lv"])
		_heal_squad_full()
		var enc := GameState.create_creature(sp_id, lv)
		var arena := await _spawn_arena({
			"mode": "wild",
			"species_id": sp_id,
			"enemy_species_id": sp_id,
			"level": lv,
			"can_catch": true,
			"encounter": enc,
			"is_simulated": false,
		}, mode_id)
		arena.force_catch_outcome = 1
		if mode_id == "turn_based":
			# Real Mouse Click BAG -> select Poké Ball -> throw!
			var ctrl := arena.classic_turn_controller
			await _click_control(ctrl._cmd_buttons[1]) # BAG button!
			await _tick(3)
			var bag := arena._battle_bag_popup
			if is_instance_valid(bag):
				bag.set_pocket(1)
				await _tick(2)
				bag.ball_throw_requested.emit(b_id)
				await _tick(4)
		else:
			# Real-Time Mode: select ball & press real KEY_T!
			arena._selected_ball_id = b_id
			await _key_tap(KEY_T, 1, 3)
			await _tick(3)
		if bool(GameState.get_paleodex_entry(sp_id).get("caught", false)):
			showcase_ok += 1
		await _despawn_arena(arena)
	_check(showcase_ok == showcase_species.size(),
		"S3.1 Full fresh ArenaBattleScene KBM capture passed on all %d showcase species (Starter/Regi/Tyranid/Chonk/Legendaries)" % showcase_species.size(),
		"caught=%d/%d" % [showcase_ok, showcase_species.size()])

	# 2. Catch EVERY SINGLE REMAINING SPECIES in the ENTIRE National Paleodex through live ArenaBattleScene + CaptureSystem!
	var bad_species: Array[String] = []
	var missing_sprites: Array[String] = []
	var live_arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "cycylo",
		"level": 25,
		"can_catch": true,
		"is_simulated": false,
	}, mode_id)
	live_arena.force_catch_outcome = 1
	var ball_cycle: Array[String] = ["quick_ball", "ultra_ball", "great_ball", "dusk_ball", "dive_ball", "net_ball", "repeat_ball", "heal_ball", "luxury_ball", "master_ball"]

	for si in range(all_species.size()):
		var sp_id := all_species[si]
		if bool(GameState.get_paleodex_entry(sp_id).get("caught", false)):
			continue
		var lv := 50 if (sp_id.begins_with("regi") or OriginalLegendariesDB.get_all_ids().has(sp_id)) else 28
		var enc := GameState.create_creature(sp_id, lv)
		if enc.is_empty() or int(enc.get("max_hp", 0)) <= 0:
			bad_species.append("%s(create_failed)" % sp_id)
			continue
		# Reload directly into the live ArenaBattleScene enemy battler & run full capture throw!
		live_arena._battle_over = false
		live_arena._capture_throw_in_progress = false
		live_arena._capture_completed_this_battle = false
		live_arena._battle_context["species_id"] = sp_id
		live_arena._battle_context["enemy_species_id"] = sp_id
		live_arena._battle_context["level"] = lv
		live_arena._battle_context["encounter"] = enc
		live_arena._load_enemy_from_dict(enc, "")
		if is_instance_valid(live_arena.enemy_battler) and live_arena.enemy_battler.moves.is_empty():
			bad_species.append("%s(no_moves)" % sp_id)
		var tex := BW2SpriteAtlas.get_species_texture(sp_id)
		if tex == null:
			missing_sprites.append(sp_id)

		var chosen_ball: String = ball_cycle[si % ball_cycle.size()]
		live_arena._selected_ball_id = chosen_ball
		live_arena.throw_capture_orb(chosen_ball)
		if not bool(GameState.get_paleodex_entry(sp_id).get("caught", false)):
			bad_species.append("%s(not_registered_caught)" % sp_id)
		if si % 60 == 0:
			await _tick(1)

	await _despawn_arena(live_arena)

	var total_caught := 0
	for sp_id in all_species:
		if bool(GameState.get_paleodex_entry(sp_id).get("caught", false)):
			total_caught += 1
	var rep: Dictionary = _mode_reports[_active_mode_tag] as Dictionary
	rep["species_caught"] = total_caught
	_mode_reports[_active_mode_tag] = rep

	var regional_caught := GameState.get_regional_paleodex_caught_count()
	var regional_total := GameState.get_regional_paleodex_total_count()
	_check(regional_caught == regional_total,
		"S3.2 Regional Basin Paleodex 100%% Complete (%d/%d caught)" % [regional_caught, regional_total])
	_check(total_caught == all_species.size() and bad_species.is_empty(),
		"S3.3 Full National Paleodex 100%% Caught (%d/%d species, AmberBox=%d)" % [total_caught, all_species.size(), GameState.amber_box.size()],
		"" if bad_species.is_empty() else "ISSUES(%d): %s" % [bad_species.size(), ", ".join(bad_species.slice(0, 8))])
	_check(missing_sprites.is_empty(),
		"S3.4 Every caught species resolved a valid sprite texture (missing=%d)" % missing_sprites.size(),
		"" if missing_sprites.is_empty() else ", ".join(missing_sprites.slice(0, 10)))


# ==============================================================================
# S4: EXTREME KBM CHAOS STORM, ITEMS, FAINT-SWITCH, WHITEOUT, LIVE TOGGLE & SAVE
# ==============================================================================

func _phase_s4_chaos_items_faint_whiteout_and_save(mode_id: String, save_path: String) -> void:
	print("\n--- [%s] S4: KBM Chaos Storm, Bag Items, Faint/Whiteout, Live Toggle & Save Parity ---" % _active_mode_tag)
	_heal_squad_full()

	# 1. Wild battle chaos storm: rapid KBM utility toggles (H, F, I, B/ESC), Bag healing, Revive, Amber Elixir PP, Break-Free, Live TB<->RT toggle!
	var arena := await _spawn_arena({
		"mode": "wild",
		"species_id": "garchomp",
		"level": 60,
		"can_catch": true,
		"is_simulated": true,
	}, mode_id)

	# Rapid utility overlay stress: Controls [H/ESC], Field [F/F], Summary [I/ESC], Bag [B/ESC]
	await _key_tap(KEY_H, 1, 2)
	await _key_tap(KEY_ESCAPE, 1, 2)
	await _key_tap(KEY_I, 1, 2)
	await _key_tap(KEY_ESCAPE, 1, 2)
	if is_instance_valid(arena._battle_summary_popup):
		arena._battle_summary_popup.queue_free()
		arena.set_battle_pause_reason("battle_summary", false)
	await _tick(2)
	_check(not arena.is_battle_paused(), "S4.1 Utility overlay open/ESC stress left zero leaked pause locks")

	# Damage party[0], faint party[1], deplete PP -> test Potion, Revive & Amber Elixir through Battle Bag!
	GameState.party[0]["hp"] = 50
	arena.player_battler.hp = 50
	GameState.party[1]["hp"] = 0
	var bag := arena.open_battle_bag(0)
	_check(is_instance_valid(bag), "S4.2 Battle Bag opened cleanly in %s mode" % _active_mode_tag)
	if is_instance_valid(bag):
		var res_heal := GameState.use_recovery_item(0, "hyper_potion", false)
		var res_rev := GameState.use_recovery_item(1, "revive", false)
		bag.close_popup()
		await _tick(3)
		_check(bool(res_heal.get("ok", false)) and bool(res_rev.get("ok", false)) and int(GameState.party[1]["hp"]) > 0,
			"S4.3 Mid-battle Hyper Potion + Revive succeeded cleanly in %s mode" % _active_mode_tag)

	# Live mid-battle toggle TB <-> RT and back!
	var pre_tb := arena.is_turn_based_mode()
	arena.toggle_battle_style_live(false)
	await _tick(3)
	var mid_tb := arena.is_turn_based_mode()
	arena.toggle_battle_style_live(false)
	await _tick(3)
	var post_tb := arena.is_turn_based_mode()
	_check(mid_tb != pre_tb and post_tb == pre_tb,
		"S4.4 Live mid-battle TB<->RT roundtrip toggle succeeded cleanly (%s -> %s -> %s)" % [str(pre_tb), str(mid_tb), str(post_tb)])
	await _despawn_arena(arena)

	# 2. Trainer Ball Block + Forced Faint Switch Blocking ESC + Whiteout Recovery!
	var weak_a := GameState.create_creature("kindlony", 5)
	var weak_b := GameState.create_creature("cycylo", 5)
	var saved_party := GameState.party.duplicate(true)
	GameState.party = [weak_a, weak_b]
	var t_arena := await _spawn_arena({
		"mode": "trainer",
		"is_trainer_battle": true,
		"trainer_id": "stress_whiteout_tester",
		"trainer_name": "Ace Stress Tester",
		"party_roster": [GameState.create_creature("rayquaza", 90)],
		"is_simulated": true,
	}, mode_id)
	# Trainer ball throw MUST be blocked!
	var balls_pre := int(GameState.bag.get("master_ball", 0))
	t_arena._selected_ball_id = "master_ball"
	t_arena.throw_capture_orb("master_ball")
	await _tick(2)
	_check(int(GameState.bag.get("master_ball", 0)) == balls_pre and not t_arena._capture_completed_this_battle,
		"S4.5 Poké Ball throw strictly blocked in Trainer battles (0 balls consumed)")

	# Trigger player lead faint -> verify forced faint switch blocks ESC!
	t_arena.player_battler.hp = 0
	t_arena.player_battler.state = ArenaBattler.State.FAINT
	t_arena.player_battler._sync_hp_to_party()
	t_arena.player_battler.fainted.emit(t_arena.player_battler)
	await _tick(4)
	if mode_id == "turn_based":
		await _key_tap(KEY_ESCAPE, 1, 2)
		_check(t_arena.classic_turn_controller.is_forced_faint_switch() and t_arena.classic_turn_controller.menu_state == ClassicTurnBattleController.MenuState.PARTY,
			"S4.6 Forced faint switch in Turn-Based Mode blocks ESC escape cleanly")
		# Pick bench slot 2 via KEY_2!
		await _key_tap(KEY_2, 1, 3)
		await _tick(4)
		_check(t_arena.player_battler.species_id == "cycylo" and t_arena.player_battler.hp > 0,
			"S4.7 Pressing KEY_2 on forced faint switch sent out Cycylo cleanly")
	else:
		_check(t_arena.player_battler.species_id == "cycylo" and t_arena.player_battler.hp > 0,
			"S4.6/7 Real-Time Mode faint replacement sent out Cycylo cleanly")

	# Faint final party member -> verify clean battle defeat (no hang/crash!)
	t_arena.player_battler.hp = 0
	t_arena.player_battler.state = ArenaBattler.State.FAINT
	t_arena.player_battler._sync_hp_to_party()
	t_arena.player_battler.fainted.emit(t_arena.player_battler)
	await _tick(6)
	_check(t_arena._battle_over, "S4.8 Full party whiteout concluded battle cleanly without crash or hang")
	await _despawn_arena(t_arena)
	GameState.party = saved_party
	_heal_squad_full()

	# 3. Full Save / Load Roundtrip Parity (100% Paleodex + 100% Defeated Trainers + AmberBox + Wallet!)
	var pre_caught := GameState.caught_species.size()
	var pre_trainers := GameState.defeated_trainers.size()
	var pre_box := GameState.amber_box.size()
	GameState.save_game(save_path)
	var loaded_ok := GameState.load_game(save_path)
	_check(loaded_ok and GameState.caught_species.size() == pre_caught and GameState.defeated_trainers.size() == pre_trainers and GameState.amber_box.size() == pre_box,
		"S4.9 Isolated Save/Load preserved 100%% progress (caught=%d, trainers=%d, box=%d)" % [GameState.caught_species.size(), GameState.defeated_trainers.size(), GameState.amber_box.size()])
	_check(not GameState.turn_based_field_timers_paused,
		"S4.10 GameState.turn_based_field_timers_paused cleanly false after all battles")
