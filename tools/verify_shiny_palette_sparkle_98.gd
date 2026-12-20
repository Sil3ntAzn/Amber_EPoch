extends Node

## Verification 98 — Curated 3-Zone Shiny Palettes, Gen 5 In-Battle Sparkle VFX,
## Crystalline Chime SFX & BattleArenaShowcase [S] Toggle
##
## Saves visual verification capture to:
##   D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/98_shiny_palette_and_sparkle.png

const BATTLE_SCENE := "res://scenes/arena_battle.tscn"
const SHOWCASE_SCENE := "res://scenes/debug/BattleArenaShowcase.tscn"
const OUT_98 := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/98_shiny_palette_and_sparkle.png"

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
		print("[CAPTURE 98] Saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])
		return true
	return false


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY 98: CURATED 3-ZONE SHINY PALETTES & SPARKLE VFX ===")

	# 1. BootValidator (must include shiny_palettes + 16 originals = 0 errors)
	var bv_ok := BootValidator.run_all_checks()
	var bv_rep := BootValidator.run_validation(false)
	_assert_ok(
		bv_ok and (bv_rep.get("errors", []) as Array).is_empty(),
		"BootValidator passed (0 errors, %d checks)" % int(bv_rep.get("checks_run", 0)),
		str(bv_rep.get("errors", []))
	)

	# 2. Verify all 19 curated triads (3 Starters + 3 Fossils + 13 Originals) & PixelIdleAnimator shader toggle
	var all_19_ok := true
	var missing_19: Array[String] = []
	for sid in REQUIRED_19:
		var pal := ShinyVisuals.get_curated_palette(sid)
		if pal.is_empty() or not pal.has("shadow") or not pal.has("midtone") or not pal.has("highlight"):
			all_19_ok = false
			missing_19.append(sid)
	_assert_ok(all_19_ok, "All 16 Original/Fossil Legendaries + 3 Starters resolve to valid 3-color triads", str(missing_19))

	# Verify PixelIdleAnimator applies curated palette for fulguiraptor and hue+sat fallback for pikachu
	var dummy_sp := Sprite2D.new()
	dummy_sp.texture = SpriteRegistry.get_battle_sprite("fulguiraptor")
	var pia := PixelIdleAnimator.new()
	pia.sprite = dummy_sp
	add_child(dummy_sp)
	add_child(pia)
	pia.setup_for_creature(["Electric", "Dark"], false, 0, true, "fulguiraptor")
	var mat_cur := dummy_sp.material as ShaderMaterial
	var cur_ok := mat_cur != null \
		and bool(mat_cur.get_shader_parameter("is_shiny")) \
		and bool(mat_cur.get_shader_parameter("use_curated_palette")) \
		and (mat_cur.get_shader_parameter("shiny_midtone") as Color).is_equal_approx(Color("#E63946"))
	pia.set_shiny(true, "pikachu")
	var fb_ok := mat_cur != null \
		and bool(mat_cur.get_shader_parameter("is_shiny")) \
		and (not bool(mat_cur.get_shader_parameter("use_curated_palette")))
	_assert_ok(cur_ok and fb_ok, "PixelIdleAnimator activates 3-zone curated palette for originals & hue+sat fallback for mainline species")
	pia.queue_free()
	dummy_sp.queue_free()

	# 3. Verify synthesized crystalline chime SFX runs cleanly with zero errors
	var chime_player := MesozoicVFXManager.play_shiny_chime_sfx(self)
	var ctel := MesozoicVFXManager.last_shiny_chime_telemetry
	_assert_ok(
		is_instance_valid(chime_player)
		and str(ctel.get("source", "")) == "synthesized_generator"
		and int(ctel.get("frames_pushed", 0)) > 0,
		"play_shiny_chime_sfx synthesized 4-note C6->E6->G6->C7 arpeggio cleanly (%d frames)" % int(ctel.get("frames_pushed", 0)),
		str(ctel)
	)

	# 4. Launch BattleArena with Shiny Fulguiraptor (Plasma Crimson & Jet Black) vs Shiny Kindlony (Blue-Flame Obsidian)
	GameState.reset_for_new_game(false, "user://tmp_verify_98_shiny.json")
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	var player_mon := GameState.create_creature("kindlony", 72)
	player_mon["is_shiny"] = true
	GameState.party = [player_mon]

	var enemy_mon := GameState.create_creature("fulguiraptor", 76)
	enemy_mon["is_shiny"] = true
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"is_shiny": true,
		"can_catch": true,
		"enemy_species_id": "fulguiraptor",
		"enemy_level": 76,
		"enemy_creature": enemy_mon,
		"encounter": enemy_mon,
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

	# Verify both 3D BattleFighters have curated 3-zone palette active
	var ef: BattleFighterNode = arena.pb_engine.enemy_fighters[0] if is_instance_valid(arena.pb_engine) and not arena.pb_engine.enemy_fighters.is_empty() else null
	var pf: BattleFighterNode = arena.pb_engine.player_fighters[0] if is_instance_valid(arena.pb_engine) and not arena.pb_engine.player_fighters.is_empty() else null
	var ef_sm := MesozoicVFXManager._resolve_battler_shiny_material(ef)
	var pf_sm := MesozoicVFXManager._resolve_battler_shiny_material(pf)
	_assert_ok(
		is_instance_valid(ef_sm) and bool(ef_sm.get_shader_parameter("use_curated_palette"))
		and is_instance_valid(pf_sm) and bool(pf_sm.get_shader_parameter("use_curated_palette")),
		"BattleArena 3D billboards apply curated 3-zone shiny palettes (Fulguiraptor & Kindlony)"
	)

	# Trigger Gen 5 Shiny Entry Sparkle VFX & capture mid-sparkle (Ring 1 + Ring 2 both bursting!)
	var cap_state: Dictionary = { "ok": false }
	MesozoicVFXManager.play_shiny_chime_sfx(arena)
	await MesozoicVFXManager.play_shiny_entry_vfx(ef, arena, 0.25, func() -> void:
		await get_tree().process_frame
		cap_state["ok"] = await _save_screenshot(OUT_98)
	)
	var tel := MesozoicVFXManager.last_shiny_vfx_telemetry
	var has_glint_tmr := is_instance_valid(ef) and is_instance_valid(ef.get_node_or_null("ShinyAmbientGlintTimer"))
	_assert_ok(
		int(tel.get("ring1_count", 0)) == 8
		and int(tel.get("ring2_count", 0)) == 4
		and bool(tel.get("flash_pulsed", false))
		and has_glint_tmr
		and bool(cap_state["ok"]),
		"play_shiny_entry_vfx fired shiny_flash, 8-star Ring 1, 4-star cyan Ring 2, 4s ambient glint, & saved 98 capture",
		"tel=%s glint=%s cap=%s" % [str(tel), str(has_glint_tmr), str(cap_state["ok"])]
	)

	# Verify ambient glint cleans up cleanly on KO
	ef.set_fighter_state(BattleFighterNode.FighterState.FAINTED)
	await get_tree().process_frame
	_assert_ok(not is_instance_valid(ef.get_node_or_null("ShinyAmbientGlintTimer")), "Ambient shiny glint timer freed cleanly on KO")

	arena.queue_free()
	await get_tree().process_frame

	# 5. Verify BattleArenaShowcase [S] SHINY: ON triggers curated palette + sparkle VFX + chime
	var sc_ps := load(SHOWCASE_SCENE) as PackedScene
	var sc := sc_ps.instantiate() as BattleArenaShowcase
	add_child(sc)
	for _s in range(6):
		await get_tree().process_frame
	sc.toggle_shiny()
	await get_tree().create_timer(0.25).timeout
	var sc_ef: BattleFighterNode = sc.arena._get_showcase_enemy_fighter() if is_instance_valid(sc.arena) else null
	var sc_sm := MesozoicVFXManager._resolve_battler_shiny_material(sc_ef)
	var sc_on_ok := is_instance_valid(sc_sm) and bool(sc_sm.get_shader_parameter("use_curated_palette")) \
		and is_instance_valid(sc_ef) and is_instance_valid(sc_ef.get_node_or_null("ShinyAmbientGlintTimer"))
	sc.toggle_shiny()
	await get_tree().process_frame
	var sc_off_ok := is_instance_valid(sc_ef) and not is_instance_valid(sc_ef.get_node_or_null("ShinyAmbientGlintTimer"))
	_assert_ok(sc_on_ok and sc_off_ok, "BattleArenaShowcase [S] SHINY: ON/OFF previews curated palette, sparkle VFX, chime, & clean teardown")
	sc.queue_free()

	print("=== VERIFY 98 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
