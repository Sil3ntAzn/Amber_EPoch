extends Node

## Verification & Stage 2 Peak Captures for Shadow Blast & Sacred Fire+ Bespoke 3-Stage Pixel VFX:
##   - BootValidator (0 errors)
##   - shadow_blast (Shadow Lugia XD001) -> 94b_shadow_blast_vfx.png + 0 leaked nodes after Stage 3
##   - sacred_fire_plus (Apex Shadow Ho-Oh) -> 94c_sacred_fire_plus_vfx.png + 0 leaked nodes after Stage 3

const OUT_94B_SHADOW_BLAST := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/94b_shadow_blast_vfx.png"
const OUT_94C_SACRED_FIRE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/94c_sacred_fire_plus_vfx.png"
const TMP_SAVE := "user://tmp_94bc_shadow_vfx_verify.json"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _build_shadow_match_arena(boss_id: String, boss_level: int) -> ArenaBattleScene:
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.main_story_act = 3
	GameState.set_flag("champion_defeated", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_side_story_step("echoes_of_the_accord", 4, false)
	GameState.mark_species_caught("mewtwo", false, false)
	GameState.add_relic_shards(30, false)
	GameState.buy_antiquarian_relic("suppressor_armor", -1, false)
	var mw := GameState.create_creature("mewtwo", 84)
	GameState.party = [mw]
	GameState.equip_held_item_from_bag(0, "suppressor_armor", false)

	var ctx: Dictionary = ChronoRiftManager.build_rift_battle_context(boss_id, "corrupted_rift")
	ctx["enemy_level"] = boss_level
	ctx["is_shadow"] = true
	GameState.pending_battle_context = ctx.duplicate(true)

	var ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	add_child(arena)
	return arena


func _run_all() -> void:
	print("=== VERIFY 94b/94c: SHADOW BLAST & SACRED FIRE+ 3-STAGE PIXEL VFX ===")

	# 1. BootValidator
	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_chk(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks_run", 0)))

	# 2. MoveDatabase & MesozoicVFXManager routing check
	var mv_sb := MoveDatabase.get_move("shadow_blast")
	var mv_sf := MoveDatabase.get_move("sacred_fire_plus")
	_chk(
		mv_sb != null and mv_sb.vfx_id == "sig_leg_shadow_blast" and MesozoicVFXManager.is_legendary_3stage_move("shadow_blast")
		and mv_sf != null and mv_sf.vfx_id == "sig_leg_sacred_fire_plus" and MesozoicVFXManager.is_legendary_3stage_move("sacred_fire_plus"),
		"Both shadow_blast & sacred_fire_plus route cleanly to bespoke 3-stage archetypes"
	)

	# 3. SHADOW BLAST (Shadow Lugia XD001) — Live BattleArena Stage 2 Peak Capture + Zero-Leak Audit
	var arena_sb := _build_shadow_match_arena("shadow_lugia", 86)
	await get_tree().process_frame
	if is_instance_valid(arena_sb.pb_engine):
		arena_sb.pb_engine.battle_active = false
	for _i in range(8):
		await get_tree().process_frame
	MesozoicVFXManager.clear_all_active_vfx(arena_sb)
	if is_instance_valid(arena_sb.player_battler):
		arena_sb.player_battler.combat_paused = true
	if is_instance_valid(arena_sb.enemy_battler):
		arena_sb.enemy_battler.combat_paused = true
	arena_sb._set_log("Shadow Lugia (XD001) unleashed SHADOW BLAST!")

	# Launch asynchronously without awaiting so we can verify HUD responsiveness & snap exact Stage 2 peak!
	var sb_state := { "done": false }
	var run_sb := func() -> void:
		await arena_sb.play_shadow_blast_vfx_for_side(false, 0.30)
		sb_state["done"] = true
	run_sb.call()

	# Stage 1 ends at 0.65s; snap Stage 2 peak at 0.77s (beam + 8-point star shockwave + dark tint at full intensity!)
	await get_tree().create_timer(0.77, true, false, true).timeout
	await get_tree().process_frame
	var hud_responsive_sb := is_instance_valid(arena_sb.battle_hud) and arena_sb.battle_hud.visible
	var sb_stage2_nodes := MesozoicVFXManager.get_active_vfx_node_count(arena_sb)
	var img_sb := get_viewport().get_texture().get_image()
	var saved_sb := (img_sb != null and img_sb.save_png(OUT_94B_SHADOW_BLAST) == OK)
	if saved_sb:
		print("[CAPTURE 94b] Saved %s (%dx%d)" % [OUT_94B_SHADOW_BLAST, img_sb.get_width(), img_sb.get_height()])

	# Wait for Stage 3 (1.20s) to complete cleanly and assert ZERO leaked VFX nodes
	var guard_sb := 0.0
	while not bool(sb_state["done"]) and guard_sb < 3.5:
		await get_tree().create_timer(0.05, true, false, true).timeout
		guard_sb += 0.05
	await get_tree().process_frame
	await get_tree().process_frame
	var sb_leaked := MesozoicVFXManager.get_active_vfx_node_count(arena_sb)
	var sb_tel := MesozoicVFXManager.last_shadow_vfx_telemetry.duplicate(true)
	_chk(
		saved_sb and hud_responsive_sb and sb_stage2_nodes > 0 and sb_leaked == 0
		and bool(sb_tel.get("parry_cue_fired", false)) and bool(sb_tel.get("stage1_done", false))
		and bool(sb_tel.get("stage2_done", false)) and bool(sb_tel.get("stage3_done", false)),
		"Shadow Blast 3-stage VFX verified (peak_nodes=%d, parry_cue=true, leaked=%d, capture 94b saved)" % [sb_stage2_nodes, sb_leaked]
	)
	arena_sb.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 4. SACRED FIRE+ (Apex Shadow Ho-Oh) — Live BattleArena Stage 2 Peak Capture + Zero-Leak Audit
	var arena_sf := _build_shadow_match_arena("shadow_ho_oh", 85)
	await get_tree().process_frame
	if is_instance_valid(arena_sf.pb_engine):
		arena_sf.pb_engine.battle_active = false
	for _j in range(8):
		await get_tree().process_frame
	MesozoicVFXManager.clear_all_active_vfx(arena_sf)
	if is_instance_valid(arena_sf.player_battler):
		arena_sf.player_battler.combat_paused = true
	if is_instance_valid(arena_sf.enemy_battler):
		arena_sf.enemy_battler.combat_paused = true
	arena_sf._set_log("Apex Shadow Ho-Oh erupted SACRED FIRE+!")

	var sf_state := { "done": false }
	var run_sf := func() -> void:
		await arena_sf.play_sacred_fire_plus_vfx_for_side(false, 0.30)
		sf_state["done"] = true
	run_sf.call()

	# Stage 1 ends at 0.75s; snap Stage 2 peak at 0.89s (upward flame pillar + 64px burn-wave shockwave!)
	await get_tree().create_timer(0.89, true, false, true).timeout
	await get_tree().process_frame
	var hud_responsive_sf := is_instance_valid(arena_sf.battle_hud) and arena_sf.battle_hud.visible
	var sf_stage2_nodes := MesozoicVFXManager.get_active_vfx_node_count(arena_sf)
	var img_sf := get_viewport().get_texture().get_image()
	var saved_sf := (img_sf != null and img_sf.save_png(OUT_94C_SACRED_FIRE) == OK)
	if saved_sf:
		print("[CAPTURE 94c] Saved %s (%dx%d)" % [OUT_94C_SACRED_FIRE, img_sf.get_width(), img_sf.get_height()])

	# Wait for Stage 3 (1.50s) to complete cleanly and assert ZERO leaked VFX nodes
	var guard_sf := 0.0
	while not bool(sf_state["done"]) and guard_sf < 4.0:
		await get_tree().create_timer(0.05, true, false, true).timeout
		guard_sf += 0.05
	await get_tree().process_frame
	await get_tree().process_frame
	var sf_leaked := MesozoicVFXManager.get_active_vfx_node_count(arena_sf)
	var sf_tel := MesozoicVFXManager.last_shadow_vfx_telemetry.duplicate(true)
	_chk(
		saved_sf and hud_responsive_sf and sf_stage2_nodes > 0 and sf_leaked == 0
		and bool(sf_tel.get("parry_cue_fired", false)) and bool(sf_tel.get("burn_wave_synced", false))
		and bool(sf_tel.get("stage1_done", false)) and bool(sf_tel.get("stage2_done", false)) and bool(sf_tel.get("stage3_done", false)),
		"Sacred Fire+ 3-stage VFX verified (peak_nodes=%d, parry_cue=true, burn_sync=true, leaked=%d, capture 94c saved)" % [sf_stage2_nodes, sf_leaked]
	)
	arena_sf.queue_free()
	await get_tree().process_frame

	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== VERIFY 94b/94c SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
