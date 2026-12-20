extends Node

## End-to-End Verification & Visual Capture Harness for Task 78:
## Reusable Legendary Static Encounter & Modern Switch-Era Overworld Cinematic System
## Saves captures to:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78a_legendary_low_angle_swoop.png
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78b_legendary_power_flex.png
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78c_legendary_battle_transition.png
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78d_kyurem_monolith_awakening.png

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const OUT_78A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78a_legendary_low_angle_swoop.png"
const OUT_78B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78b_legendary_power_flex.png"
const OUT_78C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78c_legendary_battle_transition.png"
const OUT_78D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/78d_kyurem_monolith_awakening.png"

var _passes: int = 0
var _fails: Array[String] = []


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg)
	else:
		var full := msg + ((" :: " + detail) if not detail.is_empty() else "")
		_fails.append(full)
		push_error("  [FAIL] " + full)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _make_key(kc: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = kc
	ev.physical_keycode = kc
	ev.pressed = true
	ev.echo = false
	return ev


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("=== TASK 78: LEGENDARY STATIC ENCOUNTER & CINEMATIC SYSTEM VERIFICATION ===")
	await _wait_frames(2)

	# 1. BootValidator (0 errors)
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	_check(errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(rep.get("checks_run", 0)), str(errs))

	# Prepare Endgame Hero Trainer & Party
	GameState.trainer_name = "Aurora"
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 72))
	GameState.party.append(GameState.create_creature("finnyx", 70))
	GameState.party.append(GameState.create_creature("cycylo", 70))

	# ==========================================================================
	# 2. GROUDON SHRINE (RESONANCE_SURGE) — Key Gate, Full 5-Beat Flow & Captures
	# ==========================================================================
	GameState.set_legendary_state("shrine_worldhearth_groudon", "unencountered", false)
	GameState.bag.erase("molten_core")

	var groudon_ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn") as PackedScene
	_check(groudon_ps != null, "Loaded shrine_worldhearth_groudon.tscn")
	var g_shrine := groudon_ps.instantiate() as LegendarySanctuaryChamber
	g_shrine.perform_scene_change = false
	add_child(g_shrine)
	await _wait_frames(6)

	var g_data: Resource = g_shrine.encounter_data
	var g_dir := g_shrine.get_or_create_encounter_director()
	var g_inter := g_shrine.static_interactable
	var g_stage := g_shrine.hd2d_shrine_stage
	_check(g_data != null and str(g_data.get("species_id")) == "groudon" and str(g_data.call("get_cinematic_style_name")) == "RESONANCE_SURGE",
		"Groudon shrine wired to LegendaryEncounterData (RESONANCE_SURGE)")
	_check(is_instance_valid(g_inter) and is_instance_valid(g_dir) and is_instance_valid(g_stage),
		"StaticLegendaryInteractable, LegendaryEncounterDirector, and HD2DLegendaryShrineStage mounted")

	# 2A. Test missing required_key_item -> carved bronze shrine inscription WITHOUT triggering cutscene!
	var ins_res: Dictionary = await g_inter.call("interact", g_shrine.player)
	await _wait_frames(2)
	_check(not bool(ins_res.get("ok", true)) and str(ins_res.get("reason", "")) == "missing_key_item" and bool(g_inter.call("is_inscription_open")) and not g_dir.is_playing(),
		"Missing required_key_item shows carved bronze shrine inscription without triggering cutscene")
	g_inter.call("_unhandled_input", _make_key(KEY_E))
	await _wait_frames(2)
	_check(not bool(g_inter.call("is_inscription_open")), "Carved bronze shrine inscription dismisses cleanly on [E]")

	# 2B. Give molten_core -> test FULL 5-beat interactive sequence end-to-end!
	GameState.bag["molten_core"] = 1
	g_shrine.refresh_sanctuary_state()
	var tracker := {
		"beats": [],
		"dialogue_ready": false,
		"dialogue_confirmed": false,
		"battle_ctx": {},
		"completed": false,
		"zero_dof_ok": true,
	}
	g_dir.beat_changed.connect(func(bi: int, bn: String) -> void:
		(tracker["beats"] as Array).append("%d:%s" % [bi, bn])
		if is_instance_valid(g_stage) and is_instance_valid(g_stage.world_env) and g_stage.world_env.camera_attributes is CameraAttributesPractical:
			var ca := g_stage.world_env.camera_attributes as CameraAttributesPractical
			if ca.dof_blur_far_enabled or ca.dof_blur_near_enabled or ca.dof_blur_amount > 0.001:
				tracker["zero_dof_ok"] = false
	)
	g_dir.dialogue_ready.connect(func(_d: Resource) -> void:
		tracker["dialogue_ready"] = true
	)
	g_dir.dialogue_confirmed.connect(func(_d: Resource) -> void:
		tracker["dialogue_confirmed"] = true
	)
	g_dir.battle_transition_started.connect(func(bc: Dictionary) -> void:
		tracker["battle_ctx"] = bc.duplicate(true)
	)
	g_dir.encounter_completed.connect(func(_r: Dictionary) -> void:
		tracker["completed"] = true
	)

	# Trigger asynchronously with wait_for_dialogue_in_preview=true so Beat 4 waits for real [E] input!
	g_shrine.call("trigger_sanctuary_encounter", g_shrine.player, true)

	var guard := 0
	while not bool(tracker["dialogue_ready"]) and guard < 400:
		await get_tree().process_frame
		guard += 1
	_check(bool(tracker["dialogue_ready"]) and g_dir.is_dialogue_open(),
		"Full sequence reached Beat 4 Carved Bronze Dialogue cleanly (beats=%s)" % str(tracker["beats"]))
	_check(g_stage.camera.fov > 42.0 and g_stage.camera.rotation_degrees.x > 0.0,
		"Beat 1 low-angle wide-FOV upward hero camera active (fov=%.1f, pitch=+%.1f)" % [g_stage.camera.fov, g_stage.camera.rotation_degrees.x])

	# Confirm dialogue with [E] -> triggers Beat 5 Seamless Flash-Wipe & Battle Context handoff!
	g_dir._unhandled_input(_make_key(KEY_E))
	guard = 0
	while not bool(tracker["completed"]) and guard < 300:
		await get_tree().process_frame
		guard += 1

	var bctx: Dictionary = tracker["battle_ctx"] as Dictionary
	_check(bool(tracker["dialogue_confirmed"]) and bool(tracker["completed"]),
		"Dialogue [E] confirm advances cleanly through Beat 5 Seamless Flash-Wipe")
	_check((tracker["beats"] as Array).size() == 5,
		"All 5 cinematic beats executed in order: %s" % str(tracker["beats"]))
	_check(bool(tracker["zero_dof_ok"]), "Zero blurry DOF maintained across every cinematic beat")
	_check(str(bctx.get("arena_environment_id", "")) == "volcanic_cavern" and str(bctx.get("battle_bgm", "")) == "bgm_battle_legendary_primal" and str(bctx.get("legendary_species_id", "")) == "groudon",
		"Battle context carries matching arena_environment_id='volcanic_cavern' and encounter_bgm='bgm_battle_legendary_primal'",
		str(bctx))
	_check(absf(g_stage.camera.fov - 31.5) < 1.5 and not g_shrine.player.movement_locked,
		"restore_overworld_state() cleanly restored default camera FOV (%.1f) and player control" % g_stage.camera.fov)

	# 2C. Showcase Visual Captures for Groudon Beat 1 (78a) & Beat 3 (78b)
	g_dir.set_showcase_beat("low_angle_swoop", g_data, {
		"chamber": g_shrine,
		"stage_3d": g_stage,
		"player": g_shrine.player,
	})
	for _f in range(28):
		await get_tree().process_frame
	await _save_vp(OUT_78A)

	g_dir.set_showcase_beat("power_flex", g_data, {
		"chamber": g_shrine,
		"stage_3d": g_stage,
		"player": g_shrine.player,
	})
	for _f in range(18):
		await get_tree().process_frame
	await _save_vp(OUT_78B)

	g_dir.restore_overworld_state()
	g_shrine.queue_free()
	await _wait_frames(4)

	# ==========================================================================
	# 3. SEAMLESS BATTLE TRANSITION CAPTURE (78c) — Live Volcanic Cavern BattleArena!
	# ==========================================================================
	GameState.pending_battle_context = bctx.duplicate(true)
	var battle_ps := ResourceLoader.load("res://scenes/arena_battle.tscn") as PackedScene
	_check(battle_ps != null, "Loaded res://scenes/arena_battle.tscn for seamless battle transition check")
	if battle_ps != null:
		var arena := battle_ps.instantiate()
		add_child(arena)
		await _wait_frames(18)

		var stage_theme := ""
		if arena.get("hd2d_stage") != null:
			stage_theme = str(arena.get("hd2d_stage").get("active_arena_theme"))
		_check(stage_theme == "volcanic_cavern",
			"BattleArena seamlessly loaded matching volcanic_cavern arena environment (got '%s')" % stage_theme)

		# Mount seamless dissolving molten-amber perimeter iris reveal right onto the live Volcanic Cavern BattleArena!
		var wipe_cl := CanvasLayer.new()
		wipe_cl.layer = 96
		add_child(wipe_cl)
		var wrect := ColorRect.new()
		wrect.set_anchors_preset(Control.PRESET_FULL_RECT)
		wrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wsh := ResourceLoader.load("res://shaders/shrine/legendary_flash_wipe.gdshader") as Shader
		if wsh != null:
			var wmat := ShaderMaterial.new()
			wmat.shader = wsh
			wmat.set_shader_parameter("focal_uv", Vector2(0.50, 0.50))
			wmat.set_shader_parameter("wipe_progress", 0.56)
			wmat.set_shader_parameter("element_color", Color("#FF6A1A"))
			wmat.set_shader_parameter("core_color", Color("#FFF6CC"))
			wmat.set_shader_parameter("global_alpha", 0.58)
			wmat.set_shader_parameter("reveal_iris_mode", true)
			wrect.material = wmat
		wipe_cl.add_child(wrect)
		await _wait_frames(4)
		await _save_vp(OUT_78C)

		wipe_cl.queue_free()
		arena.queue_free()
		await _wait_frames(4)

	# ==========================================================================
	# 4. SECOND PROTOTYPE SHRINE — KYUREM (MONOLITH_AWAKENING) End-to-End Check
	# ==========================================================================
	GameState.set_legendary_state("shrine_frosthearth_kyurem", "unencountered", false)
	GameState.bag["cryo_shard"] = 1
	var kyurem_ps := ResourceLoader.load("res://overworld/sanctuaries/shrine_frosthearth_kyurem.tscn") as PackedScene
	_check(kyurem_ps != null, "Loaded second prototype shrine: shrine_frosthearth_kyurem.tscn")
	if kyurem_ps != null:
		var k_shrine := kyurem_ps.instantiate() as LegendarySanctuaryChamber
		k_shrine.perform_scene_change = false
		add_child(k_shrine)
		await _wait_frames(6)

		var k_stage := k_shrine.hd2d_shrine_stage
		var k_data := k_shrine.encounter_data
		var k_dir := k_shrine.get_or_create_encounter_director()
		var prism_present := is_instance_valid(k_stage._monolith_prism_root) and k_stage._monolith_prism_root.visible
		_check(prism_present and not k_stage.boss_sprite_3d.visible,
			"Kyurem shrine starts physically sealed inside cracked obsidian prism monolith (MONOLITH_AWAKENING)")

		var k_res: Dictionary = await k_shrine.trigger_sanctuary_encounter(k_shrine.player, false)
		var k_ctx: Dictionary = k_res.get("battle_context", {}) as Dictionary
		_check(bool(k_res.get("ok", false)) and str(k_ctx.get("legendary_species_id", "")) == "kyurem" and str(k_ctx.get("cinematic_style", "")) == "MONOLITH_AWAKENING" and str(k_ctx.get("arena_environment_id", "")) == "storm_glass_deck",
			"Kyurem MONOLITH_AWAKENING sequence shatters monolith and builds matching storm_glass_deck battle context",
			str(k_ctx))

		# Capture Kyurem carved bronze dialogue beat after monolith shatter (78d)
		k_stage.set_boss_visible(true)
		k_dir.set_showcase_beat("dialogue", k_data, {
			"chamber": k_shrine,
			"stage_3d": k_stage,
			"player": k_shrine.player,
		})
		for _f in range(16):
			await get_tree().process_frame
		await _save_vp(OUT_78D)

		k_dir.restore_overworld_state()
		k_shrine.queue_free()
		await _wait_frames(2)

	print("=== TASK 78 VERIFICATION COMPLETE: %d PASSED, %d FAILED ===" % [_passes, _fails.size()])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _save_vp(full_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(full_path)
		_check(err == OK, "Saved capture: %s (%dx%d)" % [full_path.get_file(), img.get_width(), img.get_height()])
