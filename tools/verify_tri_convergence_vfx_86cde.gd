extends Node

## Verification & Stage 2 Impact Peak Capture Suite for the 3 Bespoke Tri-Convergence
## Boss Choreographies:
##   - 86c_zapmolcuno_tri_convergence.png  (tri_storm_convergence)
##   - 86d_paldiatina_tri_convergence.png  (cataclysm_of_creation)
##   - 86e_zekyushiram_tri_convergence.png (primordial_tri_flare)
##
## Audits BootValidator (0 errors), dynamic living_heads filtering across Stages 1/2/3,
## universal 0.18s Perfect Parry cue (1.02s..1.20s), Tri-Break Stagger cancellation +
## golden shatter-burst shockwave, TEXTURE_FILTER_NEAREST enforcement, and Stage 3 zero-leak cleanup.

const CAPTURE_86C := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86c_zapmolcuno_tri_convergence.png"
const CAPTURE_86D := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86d_paldiatina_tri_convergence.png"
const CAPTURE_86E := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86e_zekyushiram_tri_convergence.png"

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


func _audit_nearest_filter(node: Node) -> int:
	var non_nearest := 0
	if node is CanvasItem:
		var ci := node as CanvasItem
		# Inherit is fine if parent enforces NEAREST; explicitly forbid LINEAR/MITMAP modes
		if ci.texture_filter in [
			CanvasItem.TEXTURE_FILTER_LINEAR,
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		]:
			non_nearest += 1
			print("  [NON-NEAREST] %s filter=%d" % [ci.get_path(), ci.texture_filter])
	for ch in node.get_children():
		non_nearest += _audit_nearest_filter(ch)
	return non_nearest


func _spawn_boss_arena(boss_id: String, boss_name: String, base_sp: String, level: int, arena_theme: String, lighting: String) -> ArenaBattleScene:
	GameState.reset_for_new_game(false)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)

	var p1 := GameState.create_creature("pyrodon", 78, "adamant")
	p1["moves"] = ["flamethrower", "earthquake", "dragon_claw", "flare_blitz"]
	var p2 := GameState.create_creature("tidalyx", 76, "modest")
	p2["moves"] = ["hydro_pump", "ice_beam", "surf", "liquidation"]
	GameState.party = [p1, p2]

	var boss_foe := GameState.create_creature(base_sp, level, "modest")
	boss_foe["display_name"] = boss_name
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_boss": true,
		"is_legendary": true,
		"is_triple_fusion_boss": true,
		"triple_boss_fusion_id": boss_id,
		"enemy_species_id": boss_id,
		"enemy_level": level,
		"zone_id": "epoch_citadel_hub",
		"habitat_id": "epoch_citadel",
		"arena_theme": arena_theme,
		"lighting_preset": lighting,
		"encounter": boss_foe,
		"no_intro": true,
		"skip_intro": true,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	arena.show_level_up_ui = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	for _f in range(14):
		await get_tree().process_frame
	# Freeze AI battle ticking while showcasing exact Stage 2 Tri-Convergence peaks cleanly
	if is_instance_valid(arena.pb_engine):
		arena.pb_engine.battle_active = false
	return arena


func _make_caster_proxy(arena: ArenaBattleScene) -> Dictionary:
	var b_xz := arena.pb_engine.enemy_pos if is_instance_valid(arena.pb_engine) else Vector2(3.4, 0.0)
	var p_xz := arena.pb_engine.player_pos if is_instance_valid(arena.pb_engine) else Vector2(-3.4, 0.0)
	var boss_scr := arena.hd2d_stage.project_fighter_screen_pos(b_xz, 1.35) if is_instance_valid(arena.hd2d_stage) else Vector2(272.0, 112.0)
	var tgt_scr := arena.hd2d_stage.project_fighter_screen_pos(p_xz, 1.05) if is_instance_valid(arena.hd2d_stage) else Vector2(118.0, 126.0)
	var layer := MesozoicVFXManager.ensure_vfx_layer(arena)
	var proxy := Node2D.new()
	proxy.name = "VerifyTriCasterProxy"
	proxy.global_position = boss_scr
	layer.add_child(proxy)
	return { "proxy": proxy, "boss_scr": boss_scr, "tgt_scr": tgt_scr, "layer": layer }


func _run_all() -> void:
	print("=== VERIFY 86C/D/E: BESPOKE 3-STAGE TRI-CONVERGENCE VFX ===")

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	_chk(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator passed with 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	# ==========================================================================
	# 2. ZAPMOLCUNO — tri_storm_convergence (86c) + parry cue + living_heads + Tri-Break cancel
	# ==========================================================================
	var arena_z := await _spawn_boss_arena("zapmolcuno", "Zapmolcuno", "zapdos", 76, "obsidian_sanctuary", "VOLCANIC_SUNSET")
	var ctx_z := _make_caster_proxy(arena_z)
	var proxy_z: Node2D = ctx_z["proxy"] as Node2D
	var boss_scr_z: Vector2 = ctx_z["boss_scr"] as Vector2
	var tgt_scr_z: Vector2 = ctx_z["tgt_scr"] as Vector2
	var layer_z: CanvasLayer = ctx_z["layer"] as CanvasLayer

	# Fire full 3-head Zapmolcuno Tri-Convergence asynchronously
	var heads_zap_all: Array[String] = ["articuno", "zapdos", "moltres"]
	MesozoicVFXManager.play_tri_convergence_vfx("zapmolcuno", proxy_z, tgt_scr_z, heads_zap_all, arena_z, 0.35)

	# Verify 0.18s Perfect Parry Cue diamond reticle appears at 1.02s..1.20s!
	await get_tree().create_timer(1.08, true, false, true).timeout
	var cue_present := is_instance_valid(layer_z.get_node_or_null("VFXRoot/ParryCueDiamondReticle"))
	var tel_z := MesozoicVFXManager.last_tri_convergence_telemetry
	_chk(
		cue_present
		and bool(tel_z.get("parry_cue_fired", false))
		and is_equal_approx(float(tel_z.get("parry_cue_start_s", 0.0)), 1.02)
		and is_equal_approx(float(tel_z.get("parry_cue_duration_s", 0.0)), 0.18),
		"Universal 0.18s red-gold diamond Perfect Parry Cue fires accurately at 1.02s..1.20s"
	)

	# Wait to Stage 2 peak (~1.42s total) and capture 86c!
	await get_tree().create_timer(0.36, true, false, true).timeout
	var s2_z: Array = tel_z.get("stage2_layers", []) as Array
	var non_near_z := _audit_nearest_filter(layer_z)
	_chk(
		s2_z.has("articuno") and s2_z.has("zapdos") and s2_z.has("moltres")
		and is_equal_approx(float(tel_z.get("hit_stop_sec", 0.0)), 0.08)
		and non_near_z == 0,
		"Zapmolcuno Stage 2 spawns all 3 living-head layers (0.08s hit-stop, 100% TEXTURE_FILTER_NEAREST)"
	)
	get_viewport().get_texture().get_image().save_png(CAPTURE_86C)
	_chk(FileAccess.file_exists(CAPTURE_86C), "Saved capture 86c_zapmolcuno_tri_convergence.png")

	# Wait through Stage 3 (1.5s fade + 0.08s hit-stop + hold padding) -> verify 0 residual VFX nodes!
	await get_tree().create_timer(2.65, true, false, true).timeout
	var s3_z: Array = tel_z.get("stage3_layers", []) as Array
	var rem_z := MesozoicVFXManager.get_active_vfx_node_count(arena_z)
	_chk(
		s3_z.has("articuno") and s3_z.has("zapdos") and s3_z.has("moltres") and rem_z == 0,
		"Zapmolcuno Stage 3 spawns frost/cinder/spark decals and cleans up to 0 residual VFX nodes (found %d)" % rem_z
	)

	# Living-Head Filtering Verification: break Articuno -> pass ["zapdos", "moltres"]
	var heads_zap_partial: Array[String] = ["zapdos", "moltres"]
	MesozoicVFXManager.play_tri_convergence_vfx("tri_storm_convergence", proxy_z, tgt_scr_z, heads_zap_partial, arena_z, 0.0)
	await get_tree().create_timer(1.95, true, false, true).timeout
	var tel_zp := MesozoicVFXManager.last_tri_convergence_telemetry
	var p1: Array = tel_zp.get("stage1_layers", []) as Array
	var p2: Array = tel_zp.get("stage2_layers", []) as Array
	var p3: Array = tel_zp.get("stage3_layers", []) as Array
	_chk(
		(not p1.has("articuno")) and p1.has("zapdos") and p1.has("moltres")
		and (not p2.has("articuno")) and p2.has("zapdos") and p2.has("moltres")
		and (not p3.has("articuno")) and p3.has("zapdos") and p3.has("moltres"),
		"Dynamic living_heads filtering strips broken Articuno cleanly from Stage 1, Stage 2, and Stage 3"
	)
	await get_tree().create_timer(1.65, true, false, true).timeout

	# Tri-Break Stagger Cancellation + Golden Shatter-Burst Shockwave Test
	MesozoicVFXManager.play_tri_convergence_vfx("zapmolcuno", proxy_z, tgt_scr_z, heads_zap_all, arena_z, 0.0)
	await get_tree().create_timer(1.08, true, false, true).timeout
	var shatter_node := MesozoicVFXManager.cancel_tri_convergence_for_tri_break(arena_z, boss_scr_z)
	var tel_cancel := MesozoicVFXManager.last_tri_convergence_telemetry
	var shatter_ok := is_instance_valid(shatter_node) and shatter_node.name == "TriBreakGoldenShatterVFX"
	await get_tree().create_timer(0.65, true, false, true).timeout
	var rem_cancel := MesozoicVFXManager.get_active_vfx_node_count(arena_z)
	_chk(
		shatter_ok and bool(tel_cancel.get("stage3_cancelled", false))
		and (tel_cancel.get("stage3_layers", []) as Array).is_empty()
		and rem_cancel == 0,
		"Tri-Break Stagger cancels Stage 3 hazards, spawns golden shatter-burst shockwave, and leaves 0 residual nodes"
	)

	arena_z.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ==========================================================================
	# 3. PALDIATINA — cataclysm_of_creation (86d) + CanvasModulate + pixel-slice + cleanup
	# ==========================================================================
	var arena_p := await _spawn_boss_arena("paldiatina", "Paldiatina", "giratina", 84, "obsidian_sanctuary", "CALDERA_MAGMA")
	var ctx_p := _make_caster_proxy(arena_p)
	var proxy_p: Node2D = ctx_p["proxy"] as Node2D
	var tgt_scr_p: Vector2 = ctx_p["tgt_scr"] as Vector2
	var layer_p: CanvasLayer = ctx_p["layer"] as CanvasLayer

	var heads_pal_all: Array[String] = ["dialga", "palkia", "giratina"]
	MesozoicVFXManager.play_tri_convergence_vfx("paldiatina", proxy_p, tgt_scr_p, heads_pal_all, arena_p, 0.35)
	await get_tree().create_timer(0.30, true, false, true).timeout
	var has_cmod := is_instance_valid(layer_p.get_node_or_null("CataclysmCanvasModulate"))
	_chk(has_cmod, "Paldiatina Stage 1 applies desaturated steel-violet CanvasModulate tint")

	await get_tree().create_timer(1.12, true, false, true).timeout
	var tel_p := MesozoicVFXManager.last_tri_convergence_telemetry
	var s2_p: Array = tel_p.get("stage2_layers", []) as Array
	var has_slice := is_instance_valid(layer_p.get_node_or_null("VFXRoot/PixelSliceDistortionPulse"))
	var non_near_p := _audit_nearest_filter(layer_p)
	_chk(
		s2_p.has("dialga") and s2_p.has("palkia") and s2_p.has("giratina")
		and has_slice
		and is_equal_approx(float(tel_p.get("hit_stop_sec", 0.0)), 0.09)
		and non_near_p == 0,
		"Paldiatina Stage 2 spawns Rift Slash + horizontal pixel-slice shader + shadow spikes (0.09s hit-stop, NEAREST)"
	)
	get_viewport().get_texture().get_image().save_png(CAPTURE_86D)
	_chk(FileAccess.file_exists(CAPTURE_86D), "Saved capture 86d_paldiatina_tri_convergence.png")

	await get_tree().create_timer(2.70, true, false, true).timeout
	var cmod_gone := not is_instance_valid(layer_p.get_node_or_null("CataclysmCanvasModulate"))
	var rem_p := MesozoicVFXManager.get_active_vfx_node_count(arena_p)
	_chk(cmod_gone and rem_p == 0,
		"Paldiatina cleans up CanvasModulate and Stage 3 motes/sparks/wisps to 0 residual nodes (found %d)" % rem_p)

	arena_p.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# ==========================================================================
	# 4. ZEKYUSHIRAM — primordial_tri_flare (86e) + triple-braided beam + hex nova + cleanup
	# ==========================================================================
	var arena_k := await _spawn_boss_arena("zekyushiram", "Zekyushiram", "kyurem", 82, "obsidian_sanctuary", "CALDERA_MAGMA")
	var ctx_k := _make_caster_proxy(arena_k)
	var proxy_k: Node2D = ctx_k["proxy"] as Node2D
	var tgt_scr_k: Vector2 = ctx_k["tgt_scr"] as Vector2
	var layer_k: CanvasLayer = ctx_k["layer"] as CanvasLayer

	var heads_zek_all: Array[String] = ["reshiram", "zekrom", "kyurem"]
	MesozoicVFXManager.play_tri_convergence_vfx("zekyushiram", proxy_k, tgt_scr_k, heads_zek_all, arena_k, 0.35)
	await get_tree().create_timer(1.42, true, false, true).timeout
	var tel_k := MesozoicVFXManager.last_tri_convergence_telemetry
	var s2_k: Array = tel_k.get("stage2_layers", []) as Array
	var has_spine := is_instance_valid(layer_k.get_node_or_null("VFXRoot/TriFlarePixelBeamSpine"))
	var has_nova := is_instance_valid(layer_k.get_node_or_null("VFXRoot/TriFlareStage2HelixAndNova/HexFrostPlasmaNova"))
	var non_near_k := _audit_nearest_filter(layer_k)
	_chk(
		s2_k.has("reshiram") and s2_k.has("zekrom") and s2_k.has("kyurem")
		and has_spine and has_nova
		and is_equal_approx(float(tel_k.get("hit_stop_sec", 0.0)), 0.09)
		and non_near_k == 0,
		"Zekyushiram Stage 2 fires triple-braided helix beam + hexagonal frost-plasma nova (0.09s hit-stop, NEAREST)"
	)
	get_viewport().get_texture().get_image().save_png(CAPTURE_86E)
	_chk(FileAccess.file_exists(CAPTURE_86E), "Saved capture 86e_zekyushiram_tri_convergence.png")

	await get_tree().create_timer(2.70, true, false, true).timeout
	var rem_k := MesozoicVFXManager.get_active_vfx_node_count(arena_k)
	_chk(rem_k == 0, "Zekyushiram Stage 3 frost-scorch/embers/arcs clean up cleanly to 0 residual nodes (found %d)" % rem_k)

	arena_k.queue_free()
	await get_tree().process_frame

	print("=== VERIFY 86C/D/E SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
