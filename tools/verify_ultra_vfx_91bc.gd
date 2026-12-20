extends Node

## End-to-End Verification & Visual Capture for 3-Stage Cosmic Pixel VFX:
##   1. BootValidator (0 errors)
##   2. ultra_rift_entry:
##      - Stage 1 (0.45s): target hidden, jagged diamond tear (#1B0B2E + #E040FB/#63E2FF 1px rim) + 3 contracting rings
##      - Stage 2 (0.18s): 2-frame #FFF6C4 flash, 0.06s hit-stop, 2px horiz micro-shake, reveal + scale pop + 2px RGB slice
##      - Stage 3 (1.20s): Rift collapse + 12 violet-gold cosmic dust motes (gravity (0,18)) -> 0 leaked VFX nodes!
##      - Capture -> _visual_check/91b_ultra_rift_entry_vfx.png
##   3. beast_boost_surge:
##      - Exact 5-stat color map (atk/#FF4D4D, def/#FFBE3B, spa/#E040FB, spd/#63E2FF, spe/#FFE14D)
##      - Stage 1 (0.25s): 1px hexagon outline snap (1.4 -> 1.0)
##      - Stage 2 (0.35s): 5x5 '^' chevrons + 4-pt cosmic stars (gravity (0,-120)) + carved-bronze "[BEAST BOOST — SPA +45%]" toast
##      - Stage 3: Persistent BeastBoostAura orbiting clamp(stacks, 1, 3) integer-quantized 5x5 stars
##      - Capture -> _visual_check/91c_beast_boost_surge_vfx.png
##      - Verify 0 leaked transient VFX nodes AND BeastBoostAura freed cleanly on switch-out & faint!

const OUT_RIFT := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/91b_ultra_rift_entry_vfx.png"
const OUT_BOOST := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/91c_beast_boost_surge_vfx.png"
const TMP_SAVE := "user://tmp_91bc_vfx_verify.json"


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var errors: Array[String] = []
	var checks: int = 0

	# 1. BootValidator (0 errors)
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	if bv_errs.is_empty():
		checks += 1
		print("[VERIFY 91BC] BootValidator PASS (0 errors, %d checks)" % int(bv.get("checks_run", 0)))
	else:
		for e in bv_errs:
			errors.append("BootValidator: " + str(e))

	# 2. Verify all 5 stat-color mappings exactly match spec
	var exp_cols := {
		"atk": Color("#FF4D4D"),
		"def": Color("#FFBE3B"),
		"spa": Color("#E040FB"),
		"spd": Color("#63E2FF"),
		"spe": Color("#FFE14D"),
	}
	var cols_ok := true
	for k: String in exp_cols.keys():
		if MesozoicVFXManager.get_beast_boost_stat_color(k) != (exp_cols[k] as Color):
			errors.append("Stat color mismatch for '%s'" % k)
			cols_ok = false
	if cols_ok:
		checks += 1

	# Set up live BattleArena: Xurkitree (Lv.72) vs Nihilego (Lv.70)
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.main_story_act = 3
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	var xurk := GameState.create_creature("xurkitree", 72)
	xurk["ability"] = "beast_boost"
	xurk["ability_id"] = "beast_boost"
	xurk["moves"] = ["thunderbolt", "discharge", "energy_ball", "dazzling_gleam"]
	GameState.party = [xurk, GameState.create_creature("naganadel", 70)]
	GameState.bag["beast_orb"] = 6
	GameState.bag["poke_ball"] = 0
	GameState.bag["amber_orb"] = 0

	var ub_ctx := ChronoRiftManager.build_ultra_beast_battle_context("nihilego", 70)
	ub_ctx["skip_ultra_rift_entry_vfx"] = true
	GameState.pending_battle_context = ub_ctx.duplicate(true)

	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	for _f in range(8):
		await get_tree().process_frame

	# Pause automated AI move firing during the VFX showcase so captures are crisp and uncluttered
	if is_instance_valid(arena.pb_engine):
		arena.pb_engine.battle_active = false
	# Ensure Beast Orb is selected in dock for thematic clarity
	arena._selected_ball_id = "beast_orb"
	arena._refresh_ball_quick_throw_slot()

	# 3. Trigger ultra_rift_entry asynchronously & verify Stage 1 hides BOTH 2D sprite & 3D fighter -> capture peak wormhole -> Stage 3 zero-leak!
	var enemy_3d := arena.pb_engine.get_targeted_enemy_fighter() if is_instance_valid(arena.pb_engine) else null
	var rift_state := { "done": false }
	arena.ultra_rift_entry_finished.connect(func() -> void: rift_state["done"] = true, CONNECT_ONE_SHOT)
	arena.trigger_ultra_rift_entry_vfx()
	await get_tree().process_frame
	var s1_hidden_ok := (not is_instance_valid(arena._enemy_sprite) or not arena._enemy_sprite.visible)
	if is_instance_valid(enemy_3d) and enemy_3d.visible:
		s1_hidden_ok = false
	if not s1_hidden_ok:
		errors.append("ultra_rift_entry Stage 1 did not hide enemy sprite/3D fighter!")
	else:
		checks += 1

	# Capture 91b right at peak Stage 1 (0.24s) showing jagged diamond tear + 3 contracting pixel rings cleanly over Nihilego's empty rift!
	await get_tree().create_timer(0.24, true, false, true).timeout
	await get_tree().process_frame
	var img_rift := get_viewport().get_texture().get_image()
	var err_r := img_rift.save_png(OUT_RIFT)
	if err_r != OK:
		errors.append("Failed to save 91b_ultra_rift_entry_vfx.png: err=%d" % err_r)
	else:
		checks += 1
		print("[VERIFY 91BC] Captured -> %s (%dx%d)" % [OUT_RIFT, img_rift.get_width(), img_rift.get_height()])

	# Wait cleanly until ultra_rift_entry_finished emits (with 4.0s safety timeout), then assert 0 leaked VFX nodes!
	var wait_elapsed := 0.0
	while not bool(rift_state["done"]) and wait_elapsed < 4.0:
		await get_tree().create_timer(0.05, true, false, true).timeout
		wait_elapsed += 0.05
	await get_tree().process_frame
	await get_tree().process_frame

	var leaked_after_rift := MesozoicVFXManager.get_active_vfx_node_count(arena)
	var enemy_restored := (not is_instance_valid(arena._enemy_sprite) or arena._enemy_sprite.visible) and (not is_instance_valid(enemy_3d) or (enemy_3d.visible and not enemy_3d.vfx_vanished))
	if not bool(rift_state["done"]) or leaked_after_rift != 0 or not enemy_restored:
		errors.append("ultra_rift_entry cleanup failed: done=%s leaked=%d restored=%s" % [str(rift_state["done"]), leaked_after_rift, str(enemy_restored)])
	else:
		checks += 1
		print("[VERIFY 91BC] ultra_rift_entry 3-stage complete & zero-leak cleanup PASS")

	# 4. Trigger beast_boost_surge (3 stacks SPA -> #E040FB) & capture 91c mid-Stage 2 (chevrons + stars + visible orbiting aura + carved-bronze toast)!
	arena.trigger_beast_boost_surge_vfx(true, "spa", 3)
	# Wait 0.36s -> Stage 1 hex just locked in (0.25s) & Stage 2 upward 5x5 chevrons + cosmic stars + BeastBoostAura + toast are live!
	await get_tree().create_timer(0.36, true, false, true).timeout
	await get_tree().process_frame

	var aura := arena.player_battler.get_node_or_null("BeastBoostAura") as BeastBoostAura
	var aura_stars: Array[Sprite2D] = aura.get_star_sprites() if is_instance_valid(aura) else []
	if not is_instance_valid(aura) or aura.stack_count != 3 or aura_stars.size() != 3:
		errors.append("BeastBoostAura missing or wrong stack star count: %s (stars=%d)" % [str(aura), aura_stars.size()])
	else:
		var int_snapped := true
		for sp in aura_stars:
			if is_instance_valid(sp):
				var p := sp.position
				if p != p.round():
					int_snapped = false
		if not int_snapped:
			errors.append("BeastBoostAura stars are not quantized to integer pixel positions!")
		else:
			checks += 1

	var img_bb := get_viewport().get_texture().get_image()
	var err_b := img_bb.save_png(OUT_BOOST)
	if err_b != OK:
		errors.append("Failed to save 91c_beast_boost_surge_vfx.png: err=%d" % err_b)
	else:
		checks += 1
		print("[VERIFY 91BC] Captured -> %s (%dx%d)" % [OUT_BOOST, img_bb.get_width(), img_bb.get_height()])

	# Wait for Stage 2 transient particles to expire -> verify 0 leaked VFX nodes!
	await get_tree().create_timer(0.65, true, false, true).timeout
	await get_tree().process_frame
	await get_tree().process_frame
	var leaked_after_bb := MesozoicVFXManager.get_active_vfx_node_count(arena)
	if leaked_after_bb != 0:
		errors.append("beast_boost_surge leaked %d VFX node(s)" % leaked_after_bb)
	else:
		checks += 1

	# Verify BeastBoostAura persists until switch-out, then frees cleanly!
	if not is_instance_valid(arena.player_battler.get_node_or_null("BeastBoostAura")):
		errors.append("BeastBoostAura vanished prematurely before switch-out!")
	else:
		AbilityManager.on_switch_out(arena.player_battler)
		await get_tree().process_frame
		if arena.player_battler.get_node_or_null("BeastBoostAura") != null:
			errors.append("BeastBoostAura leaked after AbilityManager.on_switch_out!")
		else:
			checks += 1
			print("[VERIFY 91BC] beast_boost_surge + BeastBoostAura switch-out cleanup PASS")

	# Also verify faint clears BeastBoostAura cleanly!
	var aura2 := BeastBoostAura.new()
	arena.player_battler.add_child(aura2)
	aura2.configure(Color("#FF4D4D"), 2)
	arena.player_battler._handle_faint(arena.enemy_battler)
	await get_tree().process_frame
	if arena.player_battler.get_node_or_null("BeastBoostAura") != null:
		errors.append("BeastBoostAura leaked after battler faint!")
	else:
		checks += 1

	arena.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("======================================================================")
	if errors.is_empty():
		print("[VERIFY 91BC] ALL CHECKS PASSED (%d/%d PASS, 0 errors)" % [checks, checks])
		get_tree().quit(0)
	else:
		print("[VERIFY 91BC] FAILED (%d errors, %d checks passed):" % [errors.size(), checks])
		for e in errors:
			print("  - " + e)
		get_tree().quit(1)
