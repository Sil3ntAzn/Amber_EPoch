extends Node

## Complete End-to-End Shiny System Verification & Visual Captures (98a & 98b):
##  1. BootValidator (0 errors, 0 missing shiny_sparkle_chime warnings, all 16 Original/Fossil Legendaries + 3 Starters)
##  2. 3-Tier Visuals in PixelIdleAnimator & ShinyVisuals (Tier 1 dedicated path, Tier 2 curated triad, Tier 3 [0.22, 0.78] + 0.15 sat)
##  3. 3-Tier Shiny Chime Loader (packaged shiny_sparkle_chime.wav, external user://custom_sfx/ override + reload, cached 22050Hz 16-bit PCM WAV procedural fallback)
##  4. BattleArena Gen 5 Shiny Sparkle Burst + Curated 3-Zone Palettes -> 98a_shiny_battle_sparkle.png
##  5. BattleArenaShowcase [S] SHINY: ON triggers play_shiny_entry_vfx() + play_shiny_chime_sfx(0.0)
##  6. Let's Go Overworld Shiny + OverworldShinyCue (VisibleOnScreenNotifier2D, -6.0 dB chime once, 3-star burst, 2.6-4.2s glint, screen_exited pause) -> 98b_shiny_overworld_spawn.png

const BATTLE_SCENE := "res://scenes/arena_battle.tscn"
const SHOWCASE_SCENE := "res://scenes/debug/BattleArenaShowcase.tscn"
const ROUTE1_SCENE := "res://scenes/overworld/route_1.tscn"
const OUT_98A := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/98a_shiny_battle_sparkle.png"
const OUT_98B := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/98b_shiny_overworld_spawn.png"

const REQUIRED_19: Array[String] = [
	"kindlony", "finnyx", "cycylo",
	"ignition_fossil", "conduit_fossil", "extinction_fossil",
	"pyrotitan", "zephyrodon", "kretaclaw", "glaciopleur", "fulguiraptor",
	"mireloth", "sylvasaur", "bronzolith", "aetherwing", "ochregeist",
	"ambrix", "chicxulux", "accordia",
]

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _save_screenshot(path: String) -> bool:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return false
	var err := img.save_png(path)
	if err == OK:
		print("[CAPTURE 98ab] Saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
		return true
	return false


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	print("=== VERIFY 98ab: COMPLETE END-TO-END SHINY SYSTEM ===")

	# 1. BootValidator (0 errors & official shiny_sparkle_chime present)
	var bv_ok := BootValidator.run_all_checks()
	var bv_rep := BootValidator.run_validation(false)
	var bv_warns: Array = bv_rep.get("warnings", []) as Array
	var has_chime_warn := false
	for w in bv_warns:
		if str(w).contains("shiny_sparkle_chime"):
			has_chime_warn = true
	_assert_ok(
		bv_ok and (bv_rep.get("errors", []) as Array).is_empty() and not has_chime_warn,
		"BootValidator passed (0 errors, official shiny_sparkle_chime.wav detected, %d checks)" % int(bv_rep.get("checks_run", 0)),
		"errors=%s chime_warn=%s" % [str(bv_rep.get("errors", [])), str(has_chime_warn)]
	)

	# 2. Verify all 19 curated triads (3 Starters + 3 Fossils + 13 Originals)
	var missing_19: Array[String] = []
	for sid in REQUIRED_19:
		var pal := ShinyVisuals.get_curated_palette(sid)
		if pal.is_empty() or not pal.has("shadow") or not pal.has("midtone") or not pal.has("highlight"):
			missing_19.append(sid)
	_assert_ok(missing_19.is_empty(), "All 16 Original/Fossil Legendaries + 3 Starters resolve to 3-color triads", str(missing_19))

	# 3. Verify 3-Tier Visuals in PixelIdleAnimator (Tier 2 Curated + Tier 3 [0.22, 0.78] + 0.15 sat)
	var dummy_sp := Sprite2D.new()
	dummy_sp.texture = SpriteRegistry.get_battle_sprite("fulguiraptor")
	var pia := PixelIdleAnimator.new()
	pia.sprite = dummy_sp
	add_child(dummy_sp)
	add_child(pia)
	pia.setup_for_creature(["Electric", "Dark"], false, 0, true, "fulguiraptor")
	var mat := dummy_sp.material as ShaderMaterial
	var t2_ok := pia.last_shiny_tier == 2 and mat != null and bool(mat.get_shader_parameter("use_curated_palette"))
	pia.set_shiny(true, "magikarp")
	var t3_hue := float(mat.get_shader_parameter("shiny_hue_shift")) if mat != null else -1.0
	var t3_sat := float(mat.get_shader_parameter("shiny_sat_boost")) if mat != null else -1.0
	var t3_ok := pia.last_shiny_tier == 3 and mat != null and (not bool(mat.get_shader_parameter("use_curated_palette"))) \
		and t3_hue >= 0.22 and t3_hue <= 0.78 and is_equal_approx(t3_sat, 0.15)
	_assert_ok(
		t2_ok and t3_ok,
		"PixelIdleAnimator Tier 2 curated (fulguiraptor) & Tier 3 deterministic hue=%.3f in [0.22,0.78] + sat=%.2f" % [t3_hue, t3_sat]
	)
	pia.queue_free()
	dummy_sp.queue_free()

	# 4. Verify 3-Tier Shiny Chime Loader (Packaged -> External Runtime Override -> Procedural WAV Cache)
	var user_custom_dir := ProjectSettings.globalize_path("user://custom_sfx")
	var tmp_ext_wav := user_custom_dir.path_join("shiny_sparkle_chime.wav")
	if FileAccess.file_exists(tmp_ext_wav):
		DirAccess.remove_absolute(tmp_ext_wav)

	MesozoicVFXManager.reload_shiny_chime_sfx()
	var pkg_p := MesozoicVFXManager.play_shiny_chime_sfx(0.0, self)
	var pkg_tel := MesozoicVFXManager.last_shiny_chime_telemetry.duplicate(true)
	_assert_ok(
		is_instance_valid(pkg_p)
		and str(pkg_tel.get("source", "")) == "packaged_asset"
		and str(pkg_tel.get("path", "")).contains("shiny_sparkle_chime.wav")
		and is_equal_approx(float(pkg_tel.get("volume_db", -99.0)), 0.0),
		"Packaged shiny_sparkle_chime.wav loads cleanly on %s bus at 0.0 dB" % str(pkg_tel.get("bus", "?")),
		str(pkg_tel)
	)

	# External override test in user://custom_sfx/
	DirAccess.make_dir_recursive_absolute(user_custom_dir)
	var src_wav_bytes := FileAccess.get_file_as_bytes("res://assets/audio/sfx/shiny_sparkle_chime.wav")
	var wf := FileAccess.open(tmp_ext_wav, FileAccess.WRITE)
	if wf != null:
		wf.store_buffer(src_wav_bytes)
		wf.close()
	MesozoicVFXManager.reload_shiny_chime_sfx()
	var ext_p := MesozoicVFXManager.play_shiny_chime_sfx(-6.0, self)
	var ext_tel := MesozoicVFXManager.last_shiny_chime_telemetry.duplicate(true)
	_assert_ok(
		is_instance_valid(ext_p)
		and str(ext_tel.get("source", "")) == "external_override"
		and is_equal_approx(float(ext_tel.get("volume_db", 0.0)), -6.0),
		"External runtime override user://custom_sfx/shiny_sparkle_chime.wav hot-loads via reload_shiny_chime_sfx() at -6.0 dB",
		str(ext_tel)
	)
	if FileAccess.file_exists(tmp_ext_wav):
		DirAccess.remove_absolute(tmp_ext_wav)
	MesozoicVFXManager.reload_shiny_chime_sfx()

	# Cached procedural fallback WAV check
	var proc1 := MesozoicVFXManager.build_procedural_shiny_chime_wav()
	var proc2 := MesozoicVFXManager.build_procedural_shiny_chime_wav()
	_assert_ok(
		proc1 != null and proc1 == proc2
		and proc1.mix_rate == 22050
		and proc1.format == AudioStreamWAV.FORMAT_16_BITS
		and proc1.loop_mode == AudioStreamWAV.LOOP_DISABLED
		and proc1.data.size() > 10000,
		"Procedural crystalline chime WAV synthesized & cached (22050Hz 16-bit PCM, %d bytes)" % (proc1.data.size() if proc1 != null else 0)
	)

	# 5. BattleArena Capture 98a: Blue-Flame Obsidian Kindlony vs Plasma Crimson Fulguiraptor mid-sparkle!
	GameState.reset_for_new_game(false, "user://tmp_verify_98ab.json")
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	var p_mon := GameState.create_creature("kindlony", 72)
	p_mon["is_shiny"] = true
	GameState.party = [p_mon]

	var e_mon := GameState.create_creature("fulguiraptor", 76)
	e_mon["is_shiny"] = true
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"is_shiny": true,
		"can_catch": true,
		"enemy_species_id": "fulguiraptor",
		"enemy_level": 76,
		"enemy_creature": e_mon,
		"encounter": e_mon,
		"arena_theme": "storm_glass_deck",
		"battle_bgm": "bgm_battle_legendary_sky",
	}

	var battle_ps := load(BATTLE_SCENE) as PackedScene
	var arena := battle_ps.instantiate()
	add_child(arena)
	for _i in range(8):
		await get_tree().process_frame
	if arena.has_method("set_debug_showcase_mode"):
		arena.set_debug_showcase_mode(true)

	var ef: BattleFighterNode = arena.pb_engine.enemy_fighters[0] if is_instance_valid(arena.pb_engine) and not arena.pb_engine.enemy_fighters.is_empty() else null
	var cap_98a := { "ok": false }
	MesozoicVFXManager.play_shiny_chime_sfx(0.0, arena)
	await MesozoicVFXManager.play_shiny_entry_vfx(ef, arena, 0.28, func() -> void:
		await get_tree().process_frame
		cap_98a["ok"] = await _save_screenshot(OUT_98A)
	)
	_assert_ok(bool(cap_98a["ok"]), "Captured 98a_shiny_battle_sparkle.png with dual-ring sparkle burst & curated palettes")
	arena.queue_free()
	await get_tree().process_frame

	# 6. BattleArenaShowcase [S] SHINY: ON verification
	var sc_ps := load(SHOWCASE_SCENE) as PackedScene
	var sc := sc_ps.instantiate()
	add_child(sc)
	for _k in range(6):
		await get_tree().process_frame
	MesozoicVFXManager.last_shiny_vfx_telemetry = {}
	MesozoicVFXManager.last_shiny_chime_telemetry = {}
	sc.toggle_shiny()
	await get_tree().process_frame
	await get_tree().process_frame
	_assert_ok(
		int(MesozoicVFXManager.last_shiny_vfx_telemetry.get("ring1_count", 0)) == 8
		and not MesozoicVFXManager.last_shiny_chime_telemetry.is_empty(),
		"BattleArenaShowcase [S] SHINY: ON fires play_shiny_entry_vfx() & play_shiny_chime_sfx(0.0)"
	)
	sc.queue_free()
	await get_tree().process_frame

	# 7. Let's Go Overworld Shiny + OverworldShinyCue + Capture 98b!
	var r1_ps := load(ROUTE1_SCENE) as PackedScene
	var r1 := r1_ps.instantiate() as OverworldZone2D
	add_child(r1)
	for _r in range(10):
		await get_tree().process_frame

	var p_pos := Vector2(180.0, 140.0)
	if is_instance_valid(r1.player):
		p_pos = r1.player.position
		r1.player.set_movement_locked(true)

	# Spawn a visibly shiny curated Velorix right beside the player in front of the camera!
	var shiny_spawn_pos := p_pos + Vector2(28.0, -14.0)
	var sd := {
		"species_id": "velorix",
		"level": 12,
		"is_shiny": true,
	}
	var ow_c: OverworldWildCreature = r1.wild_spawner.spawn_from_spawn_data(sd, shiny_spawn_pos)
	for _w in range(8):
		await get_tree().process_frame

	var cue_ok := is_instance_valid(ow_c) and is_instance_valid(ow_c.shiny_cue) and is_instance_valid(ow_c.shiny_cue.notifier)
	_assert_ok(cue_ok, "OverworldWildCreature attaches OverworldShinyCue + VisibleOnScreenNotifier2D automatically")

	if cue_ok:
		# Ensure screen_entered burst triggers once at -6.0 dB
		MesozoicVFXManager.last_shiny_chime_telemetry = {}
		ow_c.shiny_cue.chime_played = false
		ow_c.shiny_cue._on_screen_entered()
		await get_tree().process_frame
		var ow_chime_ok := ow_c.shiny_cue.chime_played \
			and is_equal_approx(float(MesozoicVFXManager.last_shiny_chime_telemetry.get("volume_db", 0.0)), -6.0)
		_assert_ok(ow_chime_ok, "OverworldShinyCue fires soft -6.0 dB chime once on screen_entered")

		# Trigger peak 3-star nearest-neighbor pixel burst over the 3D HD-2D shiny creature & capture 98b!
		ow_c.shiny_cue.trigger_on_screen_burst(0.45)
		await get_tree().create_timer(0.22).timeout
		await get_tree().process_frame
		var stars_ok := ow_c.shiny_cue.active_burst_stars.size() == 3
		var cap_98b_ok := await _save_screenshot(OUT_98B)
		_assert_ok(stars_ok and cap_98b_ok, "OverworldShinyCue rendered 3-star nearest-neighbor pixel burst & captured 98b_shiny_overworld_spawn.png")

		# Verify screen_exited pauses glint timer cleanly
		ow_c.shiny_cue._on_screen_exited()
		_assert_ok(
			not ow_c.shiny_cue.is_on_screen and ow_c.shiny_cue._glint_timer.is_stopped(),
			"OverworldShinyCue pauses ambient glint timer cleanly on screen_exited"
		)

	r1.queue_free()
	await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("VERIFY 98ab COMPLETE — %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
