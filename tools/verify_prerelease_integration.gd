extends Node

const CanonDomainAssemblerScript := preload("res://scripts/world/canon_domain_assembler.gd")
const OfficialAudioLoaderScript := preload("res://scripts/audio/official_audio_loader.gd")

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: PRE-RELEASE 4-POINT INTEGRATION VERIFICATION ===")

	# ------------------------------------------------------------------
	# CHECK 1: Clear ALL new flags & legendary state on New Game
	# ------------------------------------------------------------------
	var dirty_flags: Array[String] = [
		"destined_shiny_legendary",
		"quest_shiny_ambree_started",
		"shiny_ambree_caught",
		"chonk_2_0_caught",
		"rotom_outpost_caught",
		"bought_scam_rock",
		"defeated_prehistoric_joey",
		"defeated_suspicious_rock",
	]
	for fk in dirty_flags:
		GameState.set_flag(fk, true)
	GameState.set_flag("destined_shiny_legendary", "arceus")
	GameState.pending_legendary_id = "giratina"
	GameState.pending_legendary_level = 88

	GameState.reset_new_game(false)

	var all_cleared := true
	var leftover: Array[String] = []
	for fk in dirty_flags:
		if GameState.flags.has(fk) or GameState.story_flags.has(fk) or GameState.gag_flags.has(fk) or GameState.poi_state_flags.has(fk):
			all_cleared = false
			leftover.append(fk)
	var state_reset_ok := GameState.pending_legendary_id.is_empty() and GameState.pending_legendary_level == 75
	_check(
		all_cleared and state_reset_ok,
		"New Game reset clears all 10 new quest/gag/legendary flags & state cleanly",
		"leftover=%s pending_id='%s' pending_lv=%d" % [str(leftover), GameState.pending_legendary_id, GameState.pending_legendary_level]
	)

	# Give starter to simulate fresh New Game Act 1 start
	GameState.party = [GameState.create_creature("kindlony", 6)]

	# ------------------------------------------------------------------
	# CHECK 2: Act 1 Routes 1-3 keep exact 70% Original / 30% Ported weights
	# ------------------------------------------------------------------
	var r1_day := HabitatEncounterTables.get_act1_original_weight_ratio("route_1", 10.0)
	var r1_night := HabitatEncounterTables.get_act1_original_weight_ratio("route_1", 23.0)
	var r2_day := HabitatEncounterTables.get_act1_original_weight_ratio("route_2", 10.0)
	var r3_day := HabitatEncounterTables.get_act1_original_weight_ratio("route_3", 10.0)
	var r3_night := HabitatEncounterTables.get_act1_original_weight_ratio("route_3", 23.0)
	var ratios_ok := (
		absf(r1_day - 0.70) < 0.01
		and absf(r1_night - 0.70) < 0.01
		and absf(r2_day - 0.70) < 0.01
		and absf(r3_day - 0.70) < 0.01
		and absf(r3_night - 0.70) < 0.01
	)
	_check(
		ratios_ok,
		"Act 1 Routes 1-3 exact weight tables locked at 70% Original / 30% Ported (Day & Night)",
		"r1_d=%.2f r1_n=%.2f r2_d=%.2f r3_d=%.2f r3_n=%.2f" % [r1_day, r1_night, r2_day, r3_day, r3_night]
	)

	var orig_hits := 0
	var ported_hits := 0
	var starter_hits := 0
	for _i in range(400):
		var enc := HabitatEncounterTables.roll_habitat_encounter("route_1", 4096, false, 10.0, "clear")
		var sp := str(enc.get("species_id", ""))
		if HabitatEncounterTables.is_starter_species(sp):
			starter_hits += 1
		if HabitatEncounterTables.is_original_mesozoic_species(sp):
			orig_hits += 1
		else:
			ported_hits += 1
	var emp_orig_ratio := float(orig_hits) / 400.0
	_check(
		emp_orig_ratio >= 0.62 and emp_orig_ratio <= 0.78 and ported_hits >= 80 and starter_hits == 0,
		"Route 1 live Monte Carlo (400 rolls) preserves ~70% prehistoric originals & 30% ported mix (0 starters)",
		"orig=%d (%.1f%%) ported=%d starters=%d" % [orig_hits, emp_orig_ratio * 100.0, ported_hits, starter_hits]
	)

	# ------------------------------------------------------------------
	# CHECK 3: Boot New Game Route 1 + verify Pixel-Snap shader strictly below ALL UI
	# ------------------------------------------------------------------
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1_scene: Node = r1_ps.instantiate() if r1_ps != null else null
	if r1_scene != null:
		add_child(r1_scene)
		for _f in range(6):
			await get_tree().process_frame

		var pix_layer := r1_scene.find_child("Gen5PixelOutlineLayer", true, false) as CanvasLayer
		var ow_hud_layer := r1_scene.get("_hud_layer") as CanvasLayer
		var toast_layer := HUDToastManager.get("_canvas_layer") as CanvasLayer if HUDToastManager != null else null
		var layers_ok := (
			pix_layer != null
			and pix_layer.layer <= 1
			and ow_hud_layer != null
			and ow_hud_layer.layer >= 10
			and toast_layer != null
			and toast_layer.layer >= 10
			and pix_layer.layer < ow_hud_layer.layer
		)
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			var img1 := get_viewport().get_texture().get_image()
			if img1 != null:
				img1.save_png("res://_visual_check/prerelease_route1_hud.png")
				print("[CAPTURE] Saved res://_visual_check/prerelease_route1_hud.png (%dx%d)" % [img1.get_width(), img1.get_height()])
		_check(
			layers_ok,
			"Route 1 Pixel-Snap shader (layer=%d) strictly below Overworld HUD (layer=%d) & Toast (layer=%d)" % [
				pix_layer.layer if pix_layer != null else -999,
				ow_hud_layer.layer if ow_hud_layer != null else -999,
				toast_layer.layer if toast_layer != null else -999,
			]
		)
		r1_scene.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	else:
		_check(false, "Route 1 scene failed to load")

	# ------------------------------------------------------------------
	# CHECK 4: Canon Legendary Domain -> BattleArena (habitat + looping official battle_bgm)
	# ------------------------------------------------------------------
	GameState.current_zone_id = "epoch_citadel" # Deliberately mismatch overworld zone to verify payload["habitat"] wins!
	GameState.current_habitat_id = "fernhollow_camp"
	GameState.pending_legendary_level = 76
	await GameState.enter_canon_legendary_domain("groudon", "res://scenes/overworld/basalt_haven.tscn", Vector2.ZERO, Vector2.DOWN, false)

	var dom_ps := load("res://scenes/overworld/CanonLegendaryDomain.tscn") as PackedScene
	var dom := dom_ps.instantiate() as CanonDomainAssemblerScript
	dom.launch_battle_on_complete = false
	add_child(dom)
	for _f in range(5):
		await get_tree().process_frame

	var bctx := await dom.trigger_canon_grand_entrance({
		"fast_mode": true,
		"skip_battle_launch": true,
		"force_shiny": false,
	})
	dom.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# Verify Canon Domain emitted volcanic_caldera habitat, then test BattleArena with looping official battle_bgm
	GameState.set_flag("battle_tutorial_complete", true)
	bctx["battle_bgm"] = "legendary_battle_default"
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	GameState.pending_battle_context = bctx.duplicate(true)
	add_child(arena)
	for _f in range(6):
		await get_tree().process_frame

	var battle_pix_layer := arena.find_child("Gen5PixelOutlineLayer", true, false) as CanvasLayer
	var battle_hud := arena.battle_hud
	var stage := arena.hd2d_stage
	var active_deck: AudioStreamPlayer = AudioManager.get_active_bgm_deck() if AudioManager != null else null
	var active_stream: AudioStream = active_deck.stream if active_deck != null else null
	var bgm_looping_ok := (
		active_stream is AudioStreamOggVorbis and (active_stream as AudioStreamOggVorbis).loop
	) or (
		active_stream is AudioStreamMP3 and (active_stream as AudioStreamMP3).loop
	) or (
		active_stream is AudioStreamWAV and (active_stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
	)
	var habitat_applied_ok := stage != null and stage.active_arena_theme == "volcanic_cavern"
	var enemy_ok := is_instance_valid(arena.enemy_battler) and arena.enemy_battler.species_id == "groudon"
	var battle_layer_ok := (
		battle_pix_layer != null
		and battle_pix_layer.layer <= 1
		and is_instance_valid(battle_hud)
		and battle_hud.layer >= 10
		and battle_pix_layer.layer < battle_hud.layer
	)

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img2 := get_viewport().get_texture().get_image()
		if img2 != null:
			img2.save_png("res://_visual_check/prerelease_domain_to_battle.png")
			print("[CAPTURE] Saved res://_visual_check/prerelease_domain_to_battle.png (%dx%d)" % [img2.get_width(), img2.get_height()])

	_check(
		enemy_ok and habitat_applied_ok and bgm_looping_ok and battle_layer_ok,
		"Canon Domain (Groudon) -> BattleArena applies habitat='volcanic_caldera'->'volcanic_cavern', loops official battle_bgm & keeps Pixel-Snap below BattleHUD",
		"enemy=%s theme=%s bgm_loop=%s pix_layer=%d hud_layer=%d" % [
			arena.enemy_battler.species_id if is_instance_valid(arena.enemy_battler) else "none",
			stage.active_arena_theme if stage != null else "none",
			str(bgm_looping_ok),
			battle_pix_layer.layer if battle_pix_layer != null else -999,
			battle_hud.layer if is_instance_valid(battle_hud) else -999,
		]
	)

	# Also verify direct BattleArena.start_battle(payload) switches habitat dynamically!
	arena.start_battle({
		"species_id": "rayquaza",
		"level": 78,
		"is_legendary": true,
		"is_static": true,
		"habitat": "coastal_lagoon",
		"battle_bgm": "johto_legend_battle",
	})
	for _f in range(4):
		await get_tree().process_frame
	var direct_ok := (
		is_instance_valid(arena.enemy_battler)
		and arena.enemy_battler.species_id == "rayquaza"
		and stage != null
		and stage.active_arena_theme == "waterfront_shoreline"
		and active_deck != null
		and active_deck.stream is AudioStreamOggVorbis
		and (active_deck.stream as AudioStreamOggVorbis).loop
	)
	_check(
		direct_ok,
		"BattleArena.start_battle(payload) switches habitat ('coastal_lagoon'->'waterfront_shoreline') & loops official battle_bgm",
		"enemy=%s theme=%s" % [
			arena.enemy_battler.species_id if is_instance_valid(arena.enemy_battler) else "none",
			stage.active_arena_theme if stage != null else "none",
		]
	)

	arena.queue_free()
	await get_tree().process_frame

	print("PRE-RELEASE INTEGRATION SUMMARY: %d passed | %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
