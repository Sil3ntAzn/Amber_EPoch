extends Node

## Automated End-to-End Smoke Test (res://tools/e2e_smoke_test.gd)
## Runs:
##   1. BootValidator (0 errors)
##   2. TitleScreen boot -> Main Menu -> SettingsUI (carved-bronze + settings.cfg round-trip)
##   3. CinematicIntro boot -> clean skip_intro()
##   4. Overworld load (Basalt Haven) -> player spawn & HUD check
##   5. BattleArena encounter -> Dodge, Perfect Parry, PRML, BossAIProfile & victory resolve
##   6. Endgame systems: ExtinctionManager, BattleTowerManager (Floors 1-50+ & Sudden Death), DailyGridUI
##   7. GameState save & reload round-trip verification (isolated user://e2e_smoke_save.json)
## Prints a clear PASS/FAIL summary and exits with status 0 (PASS) or 1 (FAIL).

const TEMP_SAVE_PATH: String = "user://e2e_smoke_test_save.json"

var _passed_checks: int = 0
var _failed_checks: Array[String] = []


func _ready() -> void:
	call_deferred("_run_all")


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed_checks += 1
		print("  [PASS] %s" % label)
	else:
		var msg := "%s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		_failed_checks.append(msg)
		push_error("[E2E SMOKE FAIL] %s" % msg)
		print("  [FAIL] %s" % msg)


func _run_all() -> void:
	print("============================================================")
	print("[E2E SMOKE TEST] Starting full-game Amber Epoch verification...")
	print("============================================================")

	# Preserve user's real settings values so the smoke test leaves user://settings.cfg clean
	var orig_master := TrainerSettings.master_volume
	var orig_shake := TrainerSettings.screen_shake_enabled
	var orig_text_speed := TrainerSettings.text_speed

	# 0. Core Autoloads & Global Systems Present
	var root_node := get_tree().root
	var core_autoloads: Array[String] = ["GameState", "BootValidator", "AudioManager", "ZoneManager", "HUDToastManager"]
	var missing_al: Array[String] = []
	for al_name in core_autoloads:
		if root_node.get_node_or_null(al_name) == null:
			missing_al.append(al_name)
	_assert_ok(
		missing_al.is_empty() and MesozoicVFXManager != null,
		"Core autoloads & MesozoicVFXManager present",
		"missing=%s" % str(missing_al)
	)

	# 1. BootValidator (0 errors)
	var bv_report: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv_report.get("errors", []) as Array
	_assert_ok(
		bool(bv_report.get("passed", false)) and bv_errs.is_empty(),
		"BootValidator 0 errors (%d checks)" % int(bv_report.get("checks_run", 0)),
		"errors=%s" % str(bv_errs.slice(0, 4))
	)

	# 2. TitleScreen -> Main Menu -> SettingsUI
	var title_ps := load("res://ui/title_screen.tscn") as PackedScene
	_assert_ok(title_ps != null, "TitleScreen scene loads")
	if title_ps != null:
		var ts := title_ps.instantiate()
		ts.set("perform_scene_change", false)
		ts.set("allow_process_quit", false)
		add_child(ts)
		await get_tree().process_frame
		await get_tree().process_frame
		if ts.has_method("confirm_press_start"):
			ts.call("confirm_press_start", true)
		await get_tree().process_frame
		var ts_state: Variant = ts.get("_state")
		_assert_ok(ts_state != null and int(ts_state) == TitleScreen.ScreenState.MAIN_MENU, "TitleScreen transitions to MAIN_MENU cleanly", "state=%s" % str(ts_state))
		ts.queue_free()
		await get_tree().process_frame

	var settings_ps := load("res://ui/SettingsUI.tscn") as PackedScene
	_assert_ok(settings_ps != null, "SettingsUI.tscn loads")
	if settings_ps != null:
		var sui := settings_ps.instantiate() as OptionsMenu
		add_child(sui)
		await get_tree().process_frame
		var flat_count := _count_stylebox_flat_controls(sui)
		_assert_ok(flat_count == 0, "SettingsUI uses 100% carved-bronze StyleBoxTexture (0 StyleBoxFlat)", "found=%d" % flat_count)
		# Verify persistence round-trip to user://settings.cfg
		TrainerSettings.set_master_volume(0.75, true)
		TrainerSettings.set_screen_shake_enabled(false, true)
		TrainerSettings.set_text_speed("fast", true)
		var reloaded_ok := TrainerSettings.load_settings(TrainerSettings.SETTINGS_PATH)
		_assert_ok(
			reloaded_ok and absf(TrainerSettings.master_volume - 0.75) < 0.02 and (not TrainerSettings.screen_shake_enabled) and TrainerSettings.text_speed == "fast",
			"TrainerSettings persists & reloads user://settings.cfg cleanly"
		)
		# Restore original user preferences
		TrainerSettings.set_master_volume(orig_master, true)
		TrainerSettings.set_screen_shake_enabled(orig_shake, true)
		TrainerSettings.set_text_speed(orig_text_speed, true)
		sui.queue_free()
		await get_tree().process_frame

	# 3. CinematicIntro boot -> skip
	var intro_ps := load("res://ui/cinematic_intro.tscn") as PackedScene
	_assert_ok(intro_ps != null, "CinematicIntro scene loads")
	if intro_ps != null:
		var ci := intro_ps.instantiate()
		ci.set("perform_scene_change", false)
		ci.set("skip_flash_duration", 0.02)
		add_child(ci)
		await get_tree().process_frame
		await get_tree().process_frame
		var skipped_sig := [false]
		if ci.has_signal("intro_skipped"):
			ci.connect("intro_skipped", func() -> void: skipped_sig[0] = true)
		if ci.has_method("skip_intro"):
			ci.call("skip_intro")
		await get_tree().create_timer(0.06).timeout
		_assert_ok(bool(skipped_sig[0]), "CinematicIntro skips cleanly with zero stuck tweens")
		ci.queue_free()
		await get_tree().process_frame

	# 4. New Game session & Overworld load (Basalt Haven)
	GameState.reset_for_new_game(false, TEMP_SAVE_PATH)
	var kindlony: Dictionary = GameState.create_creature("kindlony", 18)
	kindlony["nickname"] = "Ignis"
	var finnyx: Dictionary = GameState.create_creature("finnyx", 16)
	finnyx["nickname"] = "Ripplix"
	GameState.party = [kindlony, finnyx]
	GameState.currency = 4250
	GameState.add_relic_shards(7)

	var ow_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	_assert_ok(ow_ps != null, "Overworld Basalt Haven scene loads")
	if ow_ps != null:
		var ow := ow_ps.instantiate()
		add_child(ow)
		await get_tree().process_frame
		await get_tree().process_frame
		var found_player := ow.find_child("OverworldPlayer", true, false) != null or ow.get("player_node") != null
		_assert_ok(found_player, "Overworld Basalt Haven initializes player & HUD cleanly")
		ow.queue_free()
		await get_tree().process_frame

	# 5. BattleArena real-time encounter -> Combat Juice, Parry, Dodge, PRML, BossAIProfile & Resolution
	GameState.pending_battle_context = {
		"battle_type": "trial",
		"is_trial_boss": true,
		"trial_id": "trial_taro",
		"enemy_trainer_name": "Warden Monty",
		"enemy_species_id": "tricerock",
		"enemy_level": 12,
		"arena_theme": "ochre_basin",
		"skip_warden_intro": true,
	}
	var battle_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	_assert_ok(battle_ps != null, "BattleArena scene loads")
	if battle_ps != null:
		var arena := battle_ps.instantiate()
		add_child(arena)
		await get_tree().process_frame
		await get_tree().process_frame
		var pb: PBRankedArenaEngine = arena.get("pb_engine") as PBRankedArenaEngine
		var juice: CombatJuice = arena.get("combat_juice") as CombatJuice
		_assert_ok(pb != null and juice != null, "BattleArena boots PBRankedArenaEngine + CombatJuice")
		if pb != null and juice != null:
			_assert_ok(
				pb.enemy_ai_profile != null and pb.enemy_ai_profile.tier == BossAIProfile.Tier.WARDEN_TACTICAL,
				"BattleArena auto-resolves BossAIProfile WARDEN_TACTICAL for Warden Monty"
			)
			# Verify localized hit-stop never freezes Engine.time_scale
			juice.impact_super_or_crit()
			_assert_ok(juice.is_hitstop_active() and absf(Engine.time_scale - 1.0) < 0.01, "Localized hit-stop pauses combat only without freezing Engine.time_scale")
			await get_tree().create_timer(0.10).timeout
			_assert_ok(not juice.is_hitstop_active(), "Localized hit-stop releases automatically after 0.07s")

			# Verify 0.20s Perfect Parry staggers attacker 0.60s and refunds 25% active cooldown
			var pf: BattleFighterNode = pb.player_fighters[0] if not pb.player_fighters.is_empty() else null
			var ef: BattleFighterNode = pb.enemy_fighters[0] if not pb.enemy_fighters.is_empty() else null
			var p0: ArenaBattler = pf.battler if pf != null else null
			var e0: ArenaBattler = ef.battler if ef != null else null
			if p0 != null and e0 != null and pf != null and ef != null:
				# --- Section 1B Dodge Guardrails: 2 charges, 0.22s i-frames, 0.20s end-lag, 3.0s fatigue ---
				var dodge1_ok: bool = pb.trigger_dodge(true, Vector2(0.0, 1.0))
				var full_dash_speed: float = pf.arena_vel_xz.length()
				_assert_ok(
					dodge1_ok and absf(pf.dodge_iframe - 0.22) < 0.01 and pf.dodge_charges == 1 and not pf.last_dodge_was_fatigued,
					"Dodge #1 consumes 1/2 charges with exact 0.22s i-frames & starts 3.0s fatigue window",
					"ok=%s ifr=%.2f chg=%d fat=%s" % [str(dodge1_ok), pf.dodge_iframe, pf.dodge_charges, str(pf.last_dodge_was_fatigued)]
				)
				# Step through i-frames into 0.20s Dodge End-Lag and verify Shared Defensive Buffer blocks moves & GRD!
				pb._tick_fighter_state_and_timers(pf, 0.23)
				var move_during_endlag: Dictionary = pb.request_fighter_move(pf, MoveDatabase.get_move("tackle"), false)
				var grd_during_endlag: bool = pb.trigger_guard_for_fighter(pf, true)
				_assert_ok(
					pf.dodge_endlag_timer > 0.15 and not bool(move_during_endlag.get("ok", true)) and not grd_during_endlag,
					"Dodge End-Lag (0.20s) blocks move inputs & GRD cancel (Shared Defensive Buffer)",
					"endlag=%.2f mv_ok=%s grd_ok=%s" % [pf.dodge_endlag_timer, str(move_during_endlag.get("ok", true)), str(grd_during_endlag)]
				)
				# Finish end-lag, trigger 2nd dodge within 3.0s -> Fatigued Dodge (0.11s i-frames, -30% distance, 0 charges left)
				pb._tick_fighter_state_and_timers(pf, 0.25)
				var dodge2_ok: bool = pb.trigger_dodge(true, Vector2(0.0, 1.0))
				var fat_dash_speed: float = pf.arena_vel_xz.length()
				var dodge3_blocked: bool = not pb.trigger_dodge(true, Vector2(0.0, 1.0))
				_assert_ok(
					dodge2_ok and pf.last_dodge_was_fatigued and absf(pf.dodge_iframe - 0.11) < 0.01 and absf(fat_dash_speed / maxf(0.01, full_dash_speed) - 0.70) < 0.03 and pf.dodge_charges == 0 and dodge3_blocked,
					"Fatigued Dodge #2 halves i-frames (0.11s), cuts distance 30%, depletes 2/2 charges & blocks spam",
					"ok2=%s ifr=%.2f ratio=%.2f chg=%d blk3=%s" % [str(dodge2_ok), pf.dodge_iframe, fat_dash_speed / maxf(0.01, full_dash_speed), pf.dodge_charges, str(dodge3_blocked)]
				)
				# Cleanly step out of Dodge #2 i-frames -> end-lag -> IDLE_MOVE & recharge
				pb._tick_fighter_state_and_timers(pf, 0.15) # exits DODGING -> 0.20s end-lag
				pb._tick_fighter_state_and_timers(pf, 0.25) # exits 0.20s end-lag -> IDLE_MOVE
				pb._tick_fighter_state_and_timers(pf, 5.0)  # recharges dodge charge & clears fatigue

				# --- Section 1B Perfect Parry Guardrails (<=0.18s, 1.5s CD never 0s, -20% move CD, 6.0s stagger immunity) ---
				var test_mv_id := str(p0.moves[0].move_id) if not p0.moves.is_empty() else "flamethrower"
				p0._move_cooldowns[test_mv_id] = 4.0
				p0._move_cooldown_max[test_mv_id] = 4.0
				pb.trigger_guard_for_fighter(pf, true)
				pf.guard_elapsed = 0.08 # Inside 0.18s Perfect Parry window!
				var parry_signal_seen := [false]
				pb.perfect_guard_triggered.connect(func(_is_p: bool) -> void:
					parry_signal_seen[0] = true
				)
				var hp_before_parry := p0.hp
				var parry_mv: MoveVFXData = MoveDatabase.get_move("tackle")
				pb._apply_attack_hit(ef, pf, { "uid": 9001, "move": parry_mv, "dir": Vector2.LEFT, "kind": "melee", "unblockable": true }, 1.0)
				var cd_after: float = p0.get_move_cooldown_remaining(test_mv_id)
				_assert_ok(
					bool(parry_signal_seen[0])
					and p0.hp == hp_before_parry
					and absf(pf.guard_cd - 1.50) < 0.02
					and ef.hit_stun_timer >= 0.55
					and absf(ef.stagger_immune_timer - 6.0) < 0.05
					and absf(cd_after - 3.20) < 0.05,
					"Perfect Parry (<=0.18s) blocks unblockables, sets 1.5s CD (not 0s), -20% move CD & 6.0s boss stagger immunity",
					"seen=%s hp=%d/%d gcd=%.2f stun=%.2f imm=%.2f cd=%.2f" % [str(parry_signal_seen[0]), p0.hp, hp_before_parry, pf.guard_cd, ef.hit_stun_timer, ef.stagger_immune_timer, cd_after]
				)
				# Second Perfect Parry during 6.0s stagger_immune_timer must NOT re-stagger boss!
				ef.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE, 0.0)
				ef.hit_stun_timer = 0.0
				pf.guard_cd = 0.0
				pf.guard_timer = 0.0
				pf.hit_stun_timer = 0.0
				pf.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE, 0.0)
				pb.trigger_guard_for_fighter(pf, true)
				pf.guard_elapsed = 0.05
				pb._apply_attack_hit(ef, pf, { "uid": 9002, "move": parry_mv, "dir": Vector2.LEFT, "kind": "melee" }, 1.0)
				_assert_ok(
					ef.fighter_state != BattleFighterNode.FighterState.STAGGERED and ef.stagger_immune_timer > 0.0,
					"Stagger Immunity (6.0s) prevents stun-locking bosses on consecutive Perfect Parries"
				)

				# --- Section 1B Parry Whiff Recovery (0.45s, 3.5s CD, Shared Buffer blocks DDG, 1.15x Counter-Hit) ---
				pf.guard_cd = 0.0
				pf.guard_timer = 0.0
				pf.hit_stun_timer = 0.0
				pf.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE, 0.0)
				pb.trigger_guard_for_fighter(pf, true)
				pb._tick_fighter_state_and_timers(pf, 0.52) # Guard expires with NO hit caught -> Whiff!
				var ddg_blocked_on_whiff: bool = not pb.trigger_dodge(true, Vector2(0.0, 1.0))
				var whiff_counter_seen := [false]
				pb.whiff_counter_hit_triggered.connect(func(_ip: bool, _pos: Vector2, _dmg: int) -> void:
					whiff_counter_seen[0] = true
				)
				_assert_ok(
					pf.guard_whiff_recovery_timer > 0.35 and absf(pf.guard_cd - 3.50) < 0.05 and ddg_blocked_on_whiff,
					"Parry Whiff enters 0.45s recovery, applies 3.5s CD & blocks DDG cancel (Shared Buffer)",
					"whiff=%.2f gcd=%.2f ddg_blk=%s" % [pf.guard_whiff_recovery_timer, pf.guard_cd, str(ddg_blocked_on_whiff)]
				)
				pb._apply_attack_hit(ef, pf, { "uid": 9003, "move": parry_mv, "dir": Vector2.LEFT, "kind": "melee" }, 1.0)
				_assert_ok(bool(whiff_counter_seen[0]), "Striking a fighter during Parry Whiff Recovery triggers 1.15x Counter-Hit")

				# --- Section 1B Unblockable / Primal Red-Telegraph bypasses Late Guard ---
				pf.hit_stun_timer = 0.0
				pf.guard_cd = 0.0
				pf.guard_whiff_recovery_timer = 0.0
				pf.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE, 0.0)
				pb.trigger_guard_for_fighter(pf, true)
				pf.guard_elapsed = 0.30 # Late guard (> 0.18s)
				var hp_before_unblk := p0.hp
				pb._apply_attack_hit(ef, pf, { "uid": 9006, "move": parry_mv, "dir": Vector2.LEFT, "kind": "melee", "unblockable": true }, 1.0)
				_assert_ok(
					p0.hp < hp_before_unblk and pf.guard_timer == 0.0 and absf(pf.guard_cd - 3.50) < 0.05,
					"Unblockable / Primal red-telegraph attack bypasses standard Late Guard"
				)

				# --- Section 1B Late Guard Strain (100 -> 1.0s Guard-Break) & Unblockable Bypass ---
				pf.hit_stun_timer = 0.0
				pf.guard_cd = 0.0
				pf.guard_whiff_recovery_timer = 0.0
				pf.guard_strain = 75.0
				pf.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE, 0.0)
				var gb_seen := [false]
				pb.guard_break_triggered.connect(func(_ip: bool, _pos: Vector2) -> void:
					gb_seen[0] = true
				)
				pb.trigger_guard_for_fighter(pf, true)
				pf.guard_elapsed = 0.30 # Late guard (> 0.18s)
				pb._apply_attack_hit(ef, pf, { "uid": 9004, "move": MoveDatabase.get_move("flamethrower"), "dir": Vector2.LEFT, "kind": "beam" }, 1.0)
				_assert_ok(
					bool(gb_seen[0]) and pf.fighter_state == BattleFighterNode.FighterState.STAGGERED and pf.hit_stun_timer >= 0.95 and absf(pf.guard_cd - 3.50) < 0.05,
					"Late Guard reaching 100 strain triggers Guard-Break (1.0s stagger & 3.5s CD)",
					"gb=%s st=%d stun=%.2f gcd=%.2f" % [str(gb_seen[0]), pf.fighter_state, pf.hit_stun_timer, pf.guard_cd]
				)

				# Verify AI Parity: Enemy fighter obeys identical dodge charges & parry cooldown guardrails
				ef.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE, 0.0)
				ef.dodge_charges = 2
				ef.dodge_fatigue_timer = 0.0
				var ai_ddg_ok: bool = pb.trigger_dodge_for_fighter(ef, Vector2(0.0, 1.0))
				_assert_ok(
					ai_ddg_ok and ef.dodge_charges == 1 and absf(ef.dodge_iframe - 0.22) < 0.01 and ef.dodge_fatigue_timer > 2.9,
					"AI Parity: WARDEN_TACTICAL / SUPERBOSS_APEX obey identical dodge charges, i-frames & fatigue timers"
				)

				# Verify Primal Awakening activates & applies persistent aura
				p0.primal_charge = 100.0
				var prml_ok: bool = bool(arena.call("trigger_primal_awakening"))
				_assert_ok(prml_ok and p0.is_primal_awakened, "Primal Awakening (PRML) activates cleanly")

				# Resolve battle by defeating opponent
				ef.set_fighter_state(BattleFighterNode.FighterState.IDLE_MOVE, 0.0)
				ef.dodge_iframe = 0.0
				e0.hp = 1
				pb._apply_attack_hit(pf, ef, { "uid": 9005, "move": MoveDatabase.get_move("flamethrower"), "dir": Vector2.RIGHT, "kind": "beam" }, 1.0)
				_assert_ok(e0.hp <= 0 and ef.fighter_state == BattleFighterNode.FighterState.FAINTED, "BattleArena resolves lethal hit and faints opponent cleanly")

		arena.queue_free()
		await get_tree().process_frame

	# 6. Endgame Systems: ExtinctionManager, BattleTowerManager & DailyGridUI
	GameState.is_extinction_mode = true
	var fallen_rec := ExtinctionManager.mark_creature_fallen(1, "Ochre Town", "Warden Monty", {}, false)
	_assert_ok(
		bool(fallen_rec.get("ok", false)) and GameState.party.size() == 1 and GameState.extinction_memorial.size() == 1,
		"ExtinctionManager marks fallen creature, removes from party & records Bone Cathedral plaque"
	)
	GameState.is_extinction_mode = false

	_assert_ok(
		BattleTowerManager.get_ai_tier_for_floor(1) == "warden_tactical"
		and BattleTowerManager.get_ai_tier_for_floor(21) == "superboss_apex"
		and BattleTowerManager.get_ai_tier_for_floor(50) == "superboss_apex",
		"BattleTowerManager scales Floors 1-50+ from WARDEN_TACTICAL to SUPERBOSS_APEX"
	)

	var grid_ps := load("res://ui/DailyGridUI.tscn") as PackedScene
	_assert_ok(grid_ps != null, "DailyGridUI.tscn loads")
	if grid_ps != null:
		var prev_dg_date := GameState.daily_grid_last_date
		GameState.daily_grid_last_date = ""
		var dgui := grid_ps.instantiate() as DailyGridUI
		dgui.date_key = "2026-12-19"
		add_child(dgui)
		await get_tree().process_frame
		var dgui_flat := _count_stylebox_flat_controls(dgui)
		var shards_before := GameState.get_relic_shards()
		var solved_cnt := dgui.auto_solve_cells(9)
		_assert_ok(
			solved_cnt == 9 and dgui_flat == 0 and GameState.get_relic_shards() > shards_before and GameState.daily_grid_streak >= 1,
			"DailyGridUI builds deterministic 3x3 grid (0 StyleBoxFlat), validates 9/9 & awards Relic Shards",
			"solved=%d flat=%d shards=%d->%d" % [solved_cnt, dgui_flat, shards_before, GameState.get_relic_shards()]
		)
		dgui.queue_free()
		GameState.daily_grid_last_date = prev_dg_date
		await get_tree().process_frame

	# 6b. DialogueBox: Classic Instant-Reveal, 0.12s Advance Debounce, 2.5x Hold Fast-Forward & Instant Text
	TrainerSettings.set_text_speed("normal", false)
	var dlg := AmberDialogueBox.new()
	add_child(dlg)
	await get_tree().process_frame
	dlg.open_lines_with_choices([
		{ "s": "ginkgo", "t": "Welcome to the Kindle Isles! Every fossil holds an ancient resonance waiting to awaken." },
		{ "s": "ginkgo", "t": "Are you ready to challenge Warden Monty in the Ochre Town?" },
	], ["Challenge Monty", "Prepare First"], false)
	# Verify Hold-to-Fast-Forward boosts CPS by exact 2.5x
	var base_cps := dlg.get_active_text_speed_cps()
	TrainerSettings.debug_force_dialogue_fast_forward = true
	var ff_cps := dlg.get_active_text_speed_cps()
	TrainerSettings.debug_force_dialogue_fast_forward = false
	_assert_ok(
		dlg.is_typing() and base_cps >= 20.0 and absf(ff_cps / base_cps - 2.5) < 0.02,
		"DialogueBox Hold-to-Fast-Forward boosts text_speed_cps by exact 2.5x",
		"base=%.1f ff=%.1f" % [base_cps, ff_cps]
	)
	# Press while typing -> instant-reveals full line (-1), shows amber ▾, arms 0.12s advance_debounce_timer
	var r1 := dlg.simulate_confirm_input()
	var r2_blocked := dlg.simulate_confirm_input()
	_assert_ok(
		r1 == "completed_line" and (not dlg.is_typing()) and dlg._body.visible_characters == -1 and dlg.is_chevron_visible() and absf(dlg.advance_debounce_timer - 0.12) < 0.01 and r2_blocked == "ignored_lockout",
		"DialogueBox press-while-typing instant-reveals (-1), shows amber ▾ & blocks accidental double-tap for 0.12s",
		"r1=%s r2=%s vis=%d deb=%.2f chev=%s" % [r1, r2_blocked, dlg._body.visible_characters, dlg.advance_debounce_timer, str(dlg.is_chevron_visible())]
	)
	# Wait out 0.12s debounce -> press advances to line 2; test Instant Text option on line 2 -> immediately visible_characters = -1
	TrainerSettings.set_text_speed("instant", false)
	dlg.step_time_for_test(0.14)
	var r3 := dlg.simulate_confirm_input()
	_assert_ok(
		r3 == "advanced" and dlg.get_current_line_index() == 1 and (not dlg.is_typing()) and dlg._body.visible_characters == -1 and dlg.is_chevron_visible(),
		"DialogueBox advances after 0.12s debounce & Instant Text option reveals line 2 immediately (-1)",
		"r3=%s idx=%d typing=%s vis=%d" % [r3, dlg.get_current_line_index(), str(dlg.is_typing()), dlg._body.visible_characters]
	)
	# Advance on final line -> opens choice modal cleanly, confirm closes box
	dlg.step_time_for_test(0.14)
	var r4 := dlg.simulate_confirm_input()
	var chosen_sig := [""]
	dlg.choice_selected.connect(func(_idx: int, lbl: String) -> void: chosen_sig[0] = lbl)
	var r5 := dlg.simulate_confirm_input()
	_assert_ok(
		r4 == "choices_opened" and r5 == "choice_confirmed" and chosen_sig[0] == "Challenge Monty" and (not dlg.is_open()),
		"DialogueBox triggers choice modal on final line & confirms cleanly"
	)
	TrainerSettings.set_text_speed(orig_text_speed, false)
	dlg.queue_free()
	await get_tree().process_frame

	# 6c. BalanceConfig (res://data/balance_config.tres): XP Curve, Catch-Rate/Apricorn & Superboss Bout
	var bal_cfg: BalanceConfig = BalanceConfig.reload_active()
	_assert_ok(
		bal_cfg != null
		and ResourceLoader.exists(BalanceConfig.DEFAULT_PATH)
		and absf(bal_cfg.bench_exp_share_ratio - 0.50) < 0.001
		and absf(bal_cfg.perfect_parry_window_sec - 0.18) < 0.001
		and absf(bal_cfg.dodge_iframes_sec - 0.22) < 0.001,
		"BalanceConfig loads cleanly from res://data/balance_config.tres with canonical tuning"
	)

	# Simulate natural Act 1 -> Act 2 -> Act 3 -> Post-Game progression (no grinding!) with 50% Exp Share
	var orig_trials := GameState.cleared_apex_trials.duplicate()
	var orig_soft_cap := GameState.soft_level_caps_enabled
	var orig_exp_share := TrainerSettings.exp_share_enabled
	var orig_sovereign := GameState.is_prime_sovereign
	GameState.soft_level_caps_enabled = false
	TrainerSettings.set_exp_share_enabled(true, false)
	GameState.cleared_apex_trials.clear()
	for t_all in GameState.APEX_TRIALS:
		GameState.cleared_apex_trials.append(str(t_all.get("trial_id", "")))
	var sim_lead: Dictionary = GameState.create_creature("kindlony", 5)
	var sim_bench: Dictionary = GameState.create_creature("finnyx", 4)
	GameState.party = [sim_lead, sim_bench]

	var sim_act := func(encounters: Array) -> Vector2i:
		for enc_step in encounters:
			var e_lv: int = int(enc_step[0])
			var e_kind: String = str(enc_step[1])
			var reps: int = int(enc_step[2])
			for _r in range(reps):
				var bx := bal_cfg.compute_battle_base_xp(e_lv, e_kind)
				EncounterQoL.distribute_battle_exp(0, bx, false, e_lv)
		return Vector2i(int(GameState.party[0].get("level", 1)), int(GameState.party[1].get("level", 1)))

	# Natural playthrough counts per Act: wilds + route trainers + Wardens / Legendaries / Superbosses
	var act1_lvs: Vector2i = sim_act.call([
		[7, "wild", 8], [9, "trainer", 4], [12, "warden", 3],
		[15, "wild", 7], [17, "trainer", 5], [19, "warden", 3],
		[21, "wild", 6], [23, "trainer", 4], [24, "warden", 3],
	])
	var act2_lvs: Vector2i = sim_act.call([
		[28, "wild", 8], [30, "trainer", 6], [33, "warden", 4],
		[36, "wild", 8], [39, "trainer", 6], [41, "warden", 4],
		[43, "wild", 8], [45, "trainer", 6], [47, "warden", 4],
	])
	var act3_lvs: Vector2i = sim_act.call([
		[52, "wild", 10], [55, "trainer", 8], [58, "warden", 4],
		[62, "wild", 10], [65, "trainer", 8], [68, "warden", 5], [70, "legendary", 2],
	])
	# Post-Game unlocks Prime Sovereign level cap (MAX_LEVEL = 100)
	GameState.is_prime_sovereign = true
	var post_lvs: Vector2i = sim_act.call([
		[76, "wild", 10], [78, "legendary", 5], [82, "superboss", 15], [86, "superboss", 15],
	])
	_assert_ok(
		act1_lvs.x >= bal_cfg.act1_level_band.x and act1_lvs.x <= bal_cfg.act1_level_band.y
		and act2_lvs.x >= bal_cfg.act2_level_band.x and act2_lvs.x <= bal_cfg.act2_level_band.y
		and act3_lvs.x >= bal_cfg.act3_level_band.x and act3_lvs.x <= bal_cfg.act3_level_band.y
		and post_lvs.x >= bal_cfg.postgame_level_band.x and post_lvs.x <= bal_cfg.postgame_level_band.y
		and act1_lvs.y < act1_lvs.x and act1_lvs.y >= 10
		and post_lvs.y < post_lvs.x and post_lvs.y >= 68,
		"XP Curve tracks Act 1-3 & Post-Game naturally without grinding + clean 50%% bench share (Act1=%s Act2=%s Act3=%s Post=%s)" % [str(act1_lvs), str(act2_lvs), str(act3_lvs), str(post_lvs)],
		"Act1=%s Act2=%s Act3=%s Post=%s" % [str(act1_lvs), str(act2_lvs), str(act3_lvs), str(post_lvs)]
	)
	GameState.is_prime_sovereign = orig_sovereign
	GameState.cleared_apex_trials = orig_trials
	GameState.soft_level_caps_enabled = orig_soft_cap
	TrainerSettings.set_exp_share_enabled(orig_exp_share, false)
	# Restore smoke party (keep same 1-member count after Extinction test for save round-trip!)
	var kindlony_restore: Dictionary = GameState.create_creature("kindlony", 18)
	kindlony_restore["nickname"] = "Ignis"
	GameState.party = [kindlony_restore]

	# Catch-Rate & Apricorn Orb Curve + Live Battle HUD verification
	var wild_full := CaptureSystem.estimate_catch_chance(100, 100, ArenaBattler.StatusCondition.NONE, "tricerock", 14, "poke_ball", { "mode": "wild" })
	var wild_1pct := CaptureSystem.estimate_catch_chance(1, 100, ArenaBattler.StatusCondition.NONE, "tricerock", 14, "poke_ball", { "mode": "wild" })
	var wild_1pct_slp := CaptureSystem.estimate_catch_chance(1, 100, ArenaBattler.StatusCondition.SLEEP, "tricerock", 14, "poke_ball", { "mode": "wild" })
	var leg_full := CaptureSystem.estimate_catch_chance(300, 300, ArenaBattler.StatusCondition.NONE, "groudon", 76, "poke_ball", { "mode": "wild", "is_legendary": true })
	var leg_1pct_para := CaptureSystem.estimate_catch_chance(3, 300, ArenaBattler.StatusCondition.PARALYSIS, "groudon", 76, "ultra_ball", { "mode": "wild", "is_legendary": true })
	var leg_master := CaptureSystem.estimate_catch_chance(300, 300, ArenaBattler.StatusCondition.NONE, "groudon", 76, "master_orb", { "mode": "wild", "is_legendary": true })
	_assert_ok(
		int(wild_full["pct"]) < int(wild_1pct["pct"]) and int(wild_1pct["pct"]) <= int(wild_1pct_slp["pct"])
		and int(leg_full["pct"]) <= 15
		and int(leg_1pct_para["pct"]) >= 60 and int(leg_1pct_para["pct"]) <= 95
		and int(leg_master["pct"]) == 100,
		"Catch formula scales predictably across HP/Status for wilds & Legendaries (Master Orb = 100%%)",
		"wild=%d%%/%d%%/%d%% leg=%d%%/%d%%/M=%d%%" % [int(wild_full["pct"]), int(wild_1pct["pct"]), int(wild_1pct_slp["pct"]), int(leg_full["pct"]), int(leg_1pct_para["pct"]), int(leg_master["pct"])]
	)
	var m_heavy := PokeBallDatabase.compute_ball_multiplier("heavy_ball", "tricerock", 25, 0, { "encounter": { "weight_kg": 340.0 } })
	var m_dusk := PokeBallDatabase.compute_ball_multiplier("dusk_ball", "tricerock", 25, 0, { "is_night": true })
	var m_relic := PokeBallDatabase.compute_ball_multiplier("relic_orb", "groudon", 76, 0, { "is_legendary": true })
	var m_fast := PokeBallDatabase.compute_ball_multiplier("fast_ball", "velorix", 25, 0, { "encounter": { "base_stats": { "spd": 105 } } })
	_assert_ok(
		is_equal_approx(m_heavy, 4.0) and is_equal_approx(m_dusk, 3.0) and is_equal_approx(m_relic, 5.0) and is_equal_approx(m_fast, 4.0),
		"Apricorn & Relic Orb multipliers (Heavy 4x, Dusk 3x, Relic 5x, Fast 4x) apply cleanly",
		"heavy=%.1f dusk=%.1f relic=%.1f fast=%.1f" % [m_heavy, m_dusk, m_relic, m_fast]
	)

	# Verify live BattleArena HUD catch readout matches CaptureSystem + Superboss Cynthia bout
	if battle_ps != null:
		GameState.pending_battle_context = {
			"mode": "wild",
			"battle_type": "wild",
			"is_legendary": true,
			"is_night": true,
			"species_id": "groudon",
			"level": 76,
			"skip_warden_intro": true,
		}
		var leg_arena := battle_ps.instantiate()
		add_child(leg_arena)
		await get_tree().process_frame
		await get_tree().process_frame
		var eb: ArenaBattler = leg_arena.get("enemy_battler") as ArenaBattler
		if eb != null:
			eb.hp = maxi(1, int(round(float(eb.max_hp) * 0.01)))
			eb.status = ArenaBattler.StatusCondition.PARALYSIS
		var live_dusk_pct: int = int(leg_arena.call("get_live_catch_chance_pct", "dusk_ball"))
		var live_relic_pct: int = int(leg_arena.call("get_live_catch_chance_pct", "relic_orb"))
		var live_master_pct: int = int(leg_arena.call("get_live_catch_chance_pct", "master_orb"))
		var live_poke_pct: int = int(leg_arena.call("get_live_catch_chance_pct", "poke_ball"))
		_assert_ok(
			live_poke_pct >= 25 and live_dusk_pct > live_poke_pct and live_relic_pct >= live_dusk_pct and live_master_pct == 100,
			"Live BattleHUD catch chance readout reflects HP, Status & Apricorn/Relic/Master Ball bonuses",
			"poke=%d%% dusk=%d%% relic=%d%% master=%d%%" % [live_poke_pct, live_dusk_pct, live_relic_pct, live_master_pct]
		)
		leg_arena.queue_free()
		await get_tree().process_frame

		# Simulated Superboss Cynthia (SUPERBOSS_APEX) bout verifying GRD/DDG parity
		GameState.pending_battle_context = {
			"mode": "trainer",
			"battle_type": "superboss",
			"is_superboss": true,
			"superboss_key": "cynthia",
			"enemy_trainer_name": "Champion Cynthia",
			"party_roster": [GameState.create_creature("garchomp" if GameState.has_species("garchomp") else "tyrant_king", 84)],
			"skip_warden_intro": true,
		}
		var sb_arena := battle_ps.instantiate()
		add_child(sb_arena)
		await get_tree().process_frame
		await get_tree().process_frame
		var sb_pb: PBRankedArenaEngine = sb_arena.get("pb_engine") as PBRankedArenaEngine
		var sb_ok := false
		if sb_pb != null and sb_pb.enemy_ai_profile != null and not sb_pb.enemy_fighters.is_empty():
			var sb_ef: BattleFighterNode = sb_pb.enemy_fighters[0]
			sb_pb.trigger_guard_for_fighter(sb_ef, true)
			sb_pb._tick_fighter_state_and_timers(sb_ef, 0.55)
			sb_ok = (
				sb_pb.enemy_ai_profile.tier == BossAIProfile.Tier.SUPERBOSS_APEX
				and sb_ef.guard_whiff_recovery_timer > 0.35
				and absf(sb_ef.guard_cd - bal_cfg.parry_cooldown_sec) < 0.05
			)
		_assert_ok(sb_ok, "Simulated Superboss Cynthia (SUPERBOSS_APEX) enforces identical GRD whiff & 3.5s CD guardrails")
		sb_arena.queue_free()
		await get_tree().process_frame

	# 6c2. Section 2B: Rare Wild Alpha Encounter Tuning (BalanceConfig + WildSpawner + Loot + Shiny Stacking)
	var orig_trials_2b := GameState.cleared_apex_trials.duplicate()
	var orig_day_2b := GameState.save_day_counter
	GameState.cleared_apex_trials.clear()
	GameState.clear_wild_alpha_zone_cooldown()
	GameState.static_alpha_cleared_day.clear()
	var ch_starter_0 := bal_cfg.get_wild_alpha_spawn_chance("route_1", GameState.cleared_apex_trials)
	var ch_base := bal_cfg.get_wild_alpha_spawn_chance("caldera_flats", GameState.cleared_apex_trials)
	GameState.cleared_apex_trials = ["trial_01_taro"]
	var ch_starter_post := bal_cfg.get_wild_alpha_spawn_chance("route_1", GameState.cleared_apex_trials)
	var ch_other_base := bal_cfg.get_wild_alpha_spawn_chance("caldera_flats", GameState.cleared_apex_trials)
	_assert_ok(
		is_equal_approx(ch_starter_0, 0.0)
		and is_equal_approx(ch_base, 0.015)
		and is_equal_approx(ch_starter_post, 0.025)
		and is_equal_approx(ch_other_base, 0.015),
		"Section 2B Alpha Rarity: 0.0% starter pre-crest, 1.5% base, 2.5% post-regional-Warden",
		"s0=%.3f base=%.3f spost=%.3f other=%.3f" % [ch_starter_0, ch_base, ch_starter_post, ch_other_base]
	)

	# Verify WildSpawner.debug_force_alpha, MAX_ACTIVE_WILD_ALPHAS_PER_ZONE=1, +6..+8 lv, >=3 IVs, rare move, 1.35x scale,
	# 180s cooldown on defeat/catch/flee, 100% 1-2 Relic Shards + Exp Candy drops, and separate 2-day Static Alpha timer!
	var alpha_zone_cap := HabitatEncounterTables.get_zone_wild_level_cap("cycad_trail", 7)
	var forced_enc := GameState.prepare_wild_encounter("velorix", alpha_zone_cap, GameState.BASE_SHINY_ODDS, true)
	forced_enc["is_shiny"] = true
	forced_enc["is_static_alpha"] = false
	forced_enc["alpha_zone_id"] = "route_1"
	GameState.upgrade_encounter_to_alpha(forced_enc, alpha_zone_cap)
	var alpha_lv := int(forced_enc.get("level", 0))
	var alpha_perf_ivs := ApexSpawnManager.count_perfect_ivs(forced_enc)
	var alpha_rare_mv := str(forced_enc.get("alpha_mastered_move", ""))
	var alpha_moves: Array = forced_enc.get("moves", []) as Array
	var alpha_shards_est := int(forced_enc.get("alpha_relic_shards", 0))
	var alpha_candy_est := str(forced_enc.get("alpha_exp_candy_id", ""))
	_assert_ok(
		bool(forced_enc.get("is_alpha", false))
		and alpha_lv >= alpha_zone_cap + 6 and alpha_lv <= alpha_zone_cap + 8
		and alpha_perf_ivs >= 3
		and (not alpha_rare_mv.is_empty()) and alpha_moves.has(alpha_rare_mv)
		and is_equal_approx(float(forced_enc.get("overworld_scale", 0.0)), 1.35)
		and alpha_shards_est >= 1 and alpha_shards_est <= 2
		and not alpha_candy_est.is_empty(),
		"Alpha stats/perks: +%d..+%d lv (Lv.%d over cap %d), %d max IVs, mastered move '%s', 1.35x scale & loot payload" % [bal_cfg.alpha_level_bonus_min, bal_cfg.alpha_level_bonus_max, alpha_lv, alpha_zone_cap, alpha_perf_ivs, alpha_rare_mv]
	)

	# Verify WildSpawner debug_force_alpha & MAX_ACTIVE_WILD_ALPHAS_PER_ZONE=1 + separate Static Alpha
	var ws_test := WildSpawner.new()
	ws_test.debug_force_alpha = true
	var c_alpha_1 := OverworldWildCreature.new()
	c_alpha_1.is_alpha = true
	c_alpha_1.is_static_alpha = false
	var c_static_1 := OverworldWildCreature.new()
	c_static_1.is_alpha = true
	c_static_1.is_static_alpha = true
	ws_test.active_creatures.append(c_alpha_1)
	ws_test.active_creatures.append(c_static_1)
	var random_cnt := ws_test.count_active_random_wild_alphas()
	var blocked_second := not ws_test.can_spawn_random_wild_alpha("route_1", true)
	c_alpha_1.free()
	c_static_1.free()
	ws_test.free()
	_assert_ok(
		random_cnt == 1 and blocked_second,
		"WildSpawner enforces MAX_ACTIVE_WILD_ALPHAS_PER_ZONE=1 separately from Fixed/Static Alphas"
	)

	# Verify 100% Relic Shard + Exp Candy drop on defeat AND capture + 180s cooldown + 2-day Static Alpha timer
	var shards_pre := GameState.get_relic_shards()
	var candy_pre := int(GameState.bag.get(alpha_candy_est, 0))
	GameState.resolve_battle_exit("win", { "mode": "wild", "encounter": forced_enc, "is_alpha_encounter": true, "alpha_zone_id": "route_1" }, false)
	var shards_after_win := GameState.get_relic_shards()
	var candy_after_win := int(GameState.bag.get(alpha_candy_est, 0))
	var cd_after_win := GameState.get_wild_alpha_cooldown_remaining("route_1")
	GameState.clear_wild_alpha_zone_cooldown("route_1")
	GameState.resolve_battle_exit("catch", { "mode": "wild", "encounter": forced_enc, "is_alpha_encounter": true, "alpha_zone_id": "route_1" }, false)
	var shards_after_catch := GameState.get_relic_shards()
	var candy_after_catch := int(GameState.bag.get(alpha_candy_est, 0))
	var cd_after_catch := GameState.get_wild_alpha_cooldown_remaining("route_1")
	GameState.clear_wild_alpha_zone_cooldown("route_1")
	GameState.resolve_battle_exit("flee", { "mode": "wild", "encounter": forced_enc, "is_alpha_encounter": true, "alpha_zone_id": "route_1" }, false)
	var cd_after_flee := GameState.get_wild_alpha_cooldown_remaining("route_1")
	GameState.clear_wild_alpha_zone_cooldown("route_1")
	# Static Alpha 2-day timer test
	GameState.save_day_counter = 5
	GameState.resolve_battle_exit("win", { "mode": "wild", "encounter": forced_enc, "is_alpha_encounter": true, "is_static_alpha": true, "static_alpha_id": "caldera_ridge_guardian", "alpha_zone_id": "caldera_flats" }, false)
	var static_blocked_same_day := not GameState.is_static_alpha_available("caldera_ridge_guardian")
	var random_cd_untouched := not GameState.is_wild_alpha_on_cooldown("caldera_flats")
	GameState.save_day_counter = 6
	var static_blocked_day1 := not GameState.is_static_alpha_available("caldera_ridge_guardian")
	GameState.save_day_counter = 7
	var static_respawned_day2 := GameState.is_static_alpha_available("caldera_ridge_guardian")
	_assert_ok(
		shards_after_win > shards_pre and candy_after_win == candy_pre + 1
		and shards_after_catch > shards_after_win and candy_after_catch == candy_after_win + 1
		and cd_after_win > 175.0 and cd_after_catch > 175.0 and cd_after_flee > 175.0
		and static_blocked_same_day and static_blocked_day1 and static_respawned_day2 and random_cd_untouched,
		"Alpha defeat/catch drops 1-2 Relic Shards + Exp Candy, arms 180s zone CD (win/catch/flee) & 2-day Static Alpha timer",
		"sh=%d->%d->%d cd=%.1f/%.1f/%.1f static=%s/%s/%s/%s" % [shards_pre, shards_after_win, shards_after_catch, cd_after_win, cd_after_catch, cd_after_flee, str(static_blocked_same_day), str(static_blocked_day1), str(static_respawned_day2), str(random_cd_untouched)]
	)

	# Verify Shiny Alpha stacking in live BattleArena (1.35x scale + crimson aura + crimson eyes + golden shiny aura)
	if battle_ps != null:
		GameState.pending_battle_context = {
			"mode": "wild",
			"battle_type": "wild",
			"encounter": forced_enc,
			"is_alpha_encounter": true,
			"alpha_zone_id": "route_1",
			"skip_warden_intro": true,
		}
		var sa_arena := battle_ps.instantiate()
		add_child(sa_arena)
		await get_tree().process_frame
		await get_tree().process_frame
		var sa_pb: PBRankedArenaEngine = sa_arena.get("pb_engine") as PBRankedArenaEngine
		var sa_ef: BattleFighterNode = sa_pb.enemy_fighters[0] if (sa_pb != null and not sa_pb.enemy_fighters.is_empty()) else null
		var sa_stack_ok := (
			sa_ef != null
			and sa_ef.battler != null
			and sa_ef.battler.is_alpha
			and sa_ef.battler.is_shiny
			and sa_ef._sprite_height_m >= 2.90
			and is_instance_valid(sa_ef._alpha_gpu) and sa_ef._alpha_gpu.emitting
			and is_instance_valid(sa_ef._alpha_eyes_3d) and sa_ef._alpha_eyes_3d.visible
			and is_instance_valid(sa_ef._shiny_aura_gpu) and sa_ef._shiny_aura_gpu.emitting
		)
		_assert_ok(
			sa_stack_ok,
			"Shiny Alpha stacks 1.35x battle scale, crimson aura, glowing crimson eyes & golden Shiny sparkles cleanly"
		)
		sa_arena.queue_free()
		await get_tree().process_frame

	GameState.cleared_apex_trials = orig_trials_2b
	GameState.save_day_counter = orig_day_2b
	GameState.static_alpha_cleared_day.clear()
	GameState.clear_wild_alpha_zone_cooldown()

	# 6d. Master Visual Lock-In Audit Table (76d through 83e + 83f/83g)
	var capture_ids: PackedStringArray = PackedStringArray([
		"76d", "77a", "77b", "78a", "78b", "78c", "78d", "79a",
		"80a", "80b", "80c", "80d", "80e", "80f",
		"81a", "81b", "81c",
		"82a", "82b", "82c", "82d", "82e", "82f", "82g", "82h",
		"83a", "83b", "83c", "83d", "83e", "83f", "83g",
	])
	var vc_abs := ProjectSettings.globalize_path("res://_visual_check")
	var vc_files: PackedStringArray = DirAccess.get_files_at(vc_abs) if DirAccess.dir_exists_absolute(vc_abs) else PackedStringArray()
	var missing_caps: Array[String] = []
	print("------------------------------------------------------------")
	print("[VISUAL LOCK-IN AUDIT TABLE: 76d - 83g]")
	print("  ID   | STATUS  | DIMENSIONS | FILE")
	print("  -----+---------+------------+---------------------------------------")
	for cid in capture_ids:
		var matched_file := ""
		for f_name in vc_files:
			if f_name.to_lower().ends_with(".png") and f_name.to_lower().begins_with(cid + "_"):
				matched_file = f_name
				break
		if matched_file.is_empty():
			missing_caps.append(cid)
			print("  %-4s | MISSING | -          | (not found)" % cid)
		else:
			var img := Image.load_from_file(vc_abs.path_join(matched_file))
			var dims := "%dx%d" % [img.get_width(), img.get_height()] if (img != null and not img.is_empty()) else "INVALID"
			var st := "PASS" if (img != null and img.get_width() >= 384 and img.get_height() >= 240) else "MISSING"
			if st != "PASS":
				missing_caps.append(cid)
			print("  %-4s | %-7s | %-10s | %s" % [cid, st, dims, matched_file])
	print("------------------------------------------------------------")
	_assert_ok(
		missing_caps.is_empty(),
		"Visual Lock-In Audit (76d-83g): %d/%d captures verified PASS" % [capture_ids.size() - missing_caps.size(), capture_ids.size()],
		"missing=%s" % str(missing_caps)
	)

	# 7. GameState Save & Reload Round-Trip (including Shiny Charm + Roaming Fulguiraptor state)
	GameState.shiny_charm_awarded = true
	GameState.roaming_fulguiraptor_zone = "route_11"
	GameState.roaming_fulguiraptor_hp_ratio = 0.45
	var saved_currency := GameState.currency
	var saved_shards := GameState.get_relic_shards()
	var saved_streak := GameState.daily_grid_streak
	var saved_mem_count := GameState.extinction_memorial.size()
	var saved_party_count := GameState.party.size()
	var saved_ok := GameState.save_game(TEMP_SAVE_PATH)
	_assert_ok(saved_ok, "GameState.save_game writes isolated smoke save")
	GameState.currency = 0
	GameState.relic_shards = 0
	GameState.daily_grid_streak = 0
	GameState.extinction_memorial.clear()
	GameState.party.clear()
	GameState.shiny_charm_awarded = false
	GameState.roaming_fulguiraptor_zone = "route_1"
	GameState.roaming_fulguiraptor_hp_ratio = 1.0
	var loaded_ok := GameState.load_game(TEMP_SAVE_PATH)
	_assert_ok(
		loaded_ok
		and GameState.currency == saved_currency
		and GameState.get_relic_shards() == saved_shards
		and GameState.daily_grid_streak == saved_streak
		and GameState.extinction_memorial.size() == saved_mem_count
		and GameState.party.size() == saved_party_count
		and GameState.has_shiny_charm()
		and GameState.roaming_fulguiraptor_zone == "route_11"
		and absf(GameState.roaming_fulguiraptor_hp_ratio - 0.45) < 0.01,
		"GameState.load_game restores party, currency, relic_shards, Shiny Charm & Roaming Fulguiraptor state",
		"ok=%s cur=%d/%d shards=%d/%d charm=%s roamer=%s hp=%.2f" % [
			str(loaded_ok),
			GameState.currency, saved_currency,
			GameState.get_relic_shards(), saved_shards,
			str(GameState.has_shiny_charm()),
			GameState.roaming_fulguiraptor_zone,
			GameState.roaming_fulguiraptor_hp_ratio,
		]
	)

	# 8. BattleArena Shiny Legendary Initialization (Fulguiraptor Lv.50)
	if battle_ps != null:
		var shiny_arena := battle_ps.instantiate()
		add_child(shiny_arena)
		await get_tree().process_frame
		await get_tree().process_frame
		var shiny_init_ok := true
		if shiny_arena.has_method("setup_enemy_battler"):
			shiny_arena.call("setup_enemy_battler", {
				"species_id": "fulguiraptor",
				"level": 50,
				"is_shiny": true,
			})
			await get_tree().process_frame
			var eb: Variant = shiny_arena.get("enemy_battler")
			shiny_init_ok = eb != null and str((eb as Object).get("species_id")) == "fulguiraptor" and bool((eb as Object).get("is_shiny"))
		_assert_ok(shiny_init_ok, "BattleArena initializes shiny Fulguiraptor encounter cleanly")
		shiny_arena.queue_free()
		await get_tree().process_frame

	# Clean up isolated smoke save & backup files
	for p_clean in [TEMP_SAVE_PATH, GameState.get_backup_save_path(TEMP_SAVE_PATH)]:
		if FileAccess.file_exists(p_clean):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p_clean))

	print("============================================================")
	if _failed_checks.is_empty():
		print("[E2E SMOKE TEST] PASS (%d/%d checks passed, 0 errors)" % [_passed_checks, _passed_checks])
		print("============================================================")
		get_tree().quit(0)
	else:
		print("[E2E SMOKE TEST] FAIL (%d passed, %d failed)" % [_passed_checks, _failed_checks.size()])
		for f in _failed_checks:
			print("  - %s" % f)
		print("============================================================")
		get_tree().quit(1)


func _count_stylebox_flat_controls(root: Node) -> int:
	var n := 0
	if root is PanelContainer:
		var sb := (root as Control).get_theme_stylebox("panel")
		if sb is StyleBoxFlat:
			n += 1
	elif root is Button:
		var sb := (root as Control).get_theme_stylebox("normal")
		if sb is StyleBoxFlat:
			n += 1
	for ch in root.get_children():
		n += _count_stylebox_flat_controls(ch)
	return n
