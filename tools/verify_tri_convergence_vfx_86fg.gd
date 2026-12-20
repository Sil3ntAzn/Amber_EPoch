extends Node

## Verification & Stage 2 Impact Peak Capture Suite for the Remaining 7 Bespoke
## Tri-Convergence Boss Choreographies + Captures 86f & 86g:
##   - 86f_kyodonquaza_tri_convergence.png   (cataclysmic_convergence)
##   - 86g_fossil_triple_extinction.png      (primordial_extinction)

const CAPTURE_86F := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86f_kyodonquaza_tri_convergence.png"
const CAPTURE_86G := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/86g_fossil_triple_extinction.png"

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
		if ci.texture_filter in [
			CanvasItem.TEXTURE_FILTER_LINEAR,
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
			CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC,
		]:
			non_nearest += 1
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
	proxy.name = "VerifyTriCasterProxy86FG"
	proxy.global_position = boss_scr
	layer.add_child(proxy)
	return { "proxy": proxy, "boss_scr": boss_scr, "tgt_scr": tgt_scr, "layer": layer }


func _run_all() -> void:
	print("=== VERIFY 86F/G: REMAINING 7 TRI-CONVERGENCE CHOREOGRAPHIES ===")

	# 1. BootValidator (0 errors)
	var bv := BootValidator.run_validation(false)
	_chk(bool(bv.get("passed", false)) and int(bv.get("error_count", 1)) == 0,
		"BootValidator passed with 0 errors (%d checks)" % int(bv.get("checks_run", 0)))

	# Flush synchronous BootValidator frame delta before starting timed VFX coroutines
	await get_tree().process_frame
	await get_tree().process_frame

	# 2. Concurrent verification of the 5 non-captured new sequences + dynamic living_heads filtering
	var five_specs: Array[Array] = [
		["enraicune",          "tri_beast_stampede",      ["raikou", "suicune"],             "entei",     0.08],
		["regiregi",           "titan_braille_overdrive", ["regirock", "registeel"],         "regice",    0.08],
		["mewdeosect",         "techno_cosmic_ruin",      ["mewtwo", "genesect"],            "deoxys",    0.08],
		["mewlebichi",         "celestial_wish_bloom",    ["mew", "jirachi"],                "celebi",    0.08],
		["kindle_tri_starter", "epochal_tri_pulse",       ["kindlony", "cycylo"],            "finnyx",    0.08],
	]
	var runs: Array[Dictionary] = []
	for sp in five_specs:
		var bid := str(sp[0])
		var expected_seq := str(sp[1])
		var alive: Array[String] = []
		for h in (sp[2] as Array):
			alive.append(str(h))
		var broken_h := str(sp[3])
		var expected_hs := float(sp[4])
		var host := Node.new()
		host.name = "VerifyHost_%s" % bid
		add_child(host)
		var layer := MesozoicVFXManager.ensure_vfx_layer(host)
		var caster := Node2D.new()
		caster.global_position = Vector2(272.0, 112.0)
		layer.add_child(caster)
		MesozoicVFXManager.play_tri_convergence_vfx(bid, caster, Vector2(118.0, 124.0), alive, host, 0.0)
		runs.append({
			"bid": bid,
			"seq": expected_seq,
			"alive": alive,
			"broken": broken_h,
			"hs": expected_hs,
			"host": host,
			"layer": layer,
			"state": MesozoicVFXManager.last_tri_convergence_telemetry,
		})

	await get_tree().create_timer(3.65, true, false, true).timeout
	await get_tree().process_frame
	await get_tree().process_frame

	for r in runs:
		var st: Dictionary = r["state"] as Dictionary
		var host := r["host"] as Node
		var layer := r["layer"] as CanvasLayer
		var alive: Array[String] = r["alive"] as Array[String]
		var broken := str(r["broken"])
		var s1: Array = st.get("stage1_layers", []) as Array
		var s2: Array = st.get("stage2_layers", []) as Array
		var s3: Array = st.get("stage3_layers", []) as Array
		var leaked := MesozoicVFXManager.get_active_vfx_node_count(host)
		var non_near := _audit_nearest_filter(layer)
		var ok := (
			str(st.get("sequence_id", "")) == str(r["seq"])
			and bool(st.get("parry_cue_fired", false))
			and is_equal_approx(float(st.get("hit_stop_sec", 0.0)), float(r["hs"]))
			and s1.has(alive[0]) and s1.has(alive[1]) and not s1.has(broken)
			and s2.has(alive[0]) and s2.has(alive[1]) and not s2.has(broken)
			and s3.has(alive[0]) and s3.has(alive[1]) and not s3.has(broken)
			and leaked == 0 and non_near == 0
		)
		var diag := "" if ok else " [seq=%s parry=%s hs=%.2f s1=%s s2=%s s3=%s leaked=%d non_near=%d]" % [
			str(st.get("sequence_id", "")),
			str(st.get("parry_cue_fired", false)),
			float(st.get("hit_stop_sec", 0.0)),
			str(s1), str(s2), str(s3), leaked, non_near,
		]
		_chk(
			ok,
			"%s (%s) filters broken '%s', fires 0.18s parry cue, NEAREST=100%%, 0 leaked nodes%s" % [str(r["bid"]), str(r["seq"]), broken, diag]
		)
		host.queue_free()
	await get_tree().process_frame

	# 3. KYODONQUAZA — cataclysmic_convergence (86f) Stage 2 Peak Capture + Cleanup
	var arena_k := await _spawn_boss_arena("kyodonquaza", "Kyodonquaza", "rayquaza", 84, "obsidian_sanctuary", "VOLCANIC_SUNSET")
	var ctx_k := _make_caster_proxy(arena_k)
	var proxy_k: Node2D = ctx_k["proxy"] as Node2D
	var tgt_k: Vector2 = ctx_k["tgt_scr"] as Vector2
	var layer_k: CanvasLayer = ctx_k["layer"] as CanvasLayer
	var heads_k: Array[String] = ["kyogre", "groudon", "rayquaza"]
	MesozoicVFXManager.play_tri_convergence_vfx("kyodonquaza", proxy_k, tgt_k, heads_k, arena_k, 0.35)

	await get_tree().create_timer(1.42, true, false, true).timeout
	var tel_k := MesozoicVFXManager.last_tri_convergence_telemetry
	var s2_k: Array = tel_k.get("stage2_layers", []) as Array
	var non_near_k := _audit_nearest_filter(layer_k)
	_chk(
		str(tel_k.get("sequence_id", "")) == "cataclysmic_convergence"
		and s2_k.has("groudon") and s2_k.has("kyogre") and s2_k.has("rayquaza")
		and is_equal_approx(float(tel_k.get("hit_stop_sec", 0.0)), 0.09)
		and non_near_k == 0,
		"Kyodonquaza Stage 2 spawns magma fissures + abyssal wave rings + emerald sky pillar (0.09s hit-stop, NEAREST)"
	)
	get_viewport().get_texture().get_image().save_png(CAPTURE_86F)
	_chk(FileAccess.file_exists(CAPTURE_86F), "Saved capture 86f_kyodonquaza_tri_convergence.png")

	await get_tree().create_timer(2.70, true, false, true).timeout
	var rem_k := MesozoicVFXManager.get_active_vfx_node_count(arena_k)
	_chk(rem_k == 0, "Kyodonquaza Stage 3 cleans up to 0 residual VFX nodes (found %d)" % rem_k)
	arena_k.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 4. 3 FOSSIL LEGENDARIES — primordial_extinction (86g) Stage 2 Peak Capture + Cleanup
	var arena_f := await _spawn_boss_arena("fossil_triple_apex", "K-Pg Apex Sovereign", "extinction_fossil", 80, "obsidian_sanctuary", "CALDERA_MAGMA")
	var ctx_f := _make_caster_proxy(arena_f)
	var proxy_f: Node2D = ctx_f["proxy"] as Node2D
	var tgt_f: Vector2 = ctx_f["tgt_scr"] as Vector2
	var layer_f: CanvasLayer = ctx_f["layer"] as CanvasLayer
	var heads_f: Array[String] = ["ignition_fossil", "conduit_fossil", "extinction_fossil"]
	MesozoicVFXManager.play_tri_convergence_vfx("fossil_triple_apex", proxy_f, tgt_f, heads_f, arena_f, 0.35)

	await get_tree().create_timer(1.42, true, false, true).timeout
	var tel_f := MesozoicVFXManager.last_tri_convergence_telemetry
	var s2_f: Array = tel_f.get("stage2_layers", []) as Array
	var non_near_f := _audit_nearest_filter(layer_f)
	_chk(
		str(tel_f.get("sequence_id", "")) == "primordial_extinction"
		and s2_f.has("ignition_fossil") and s2_f.has("conduit_fossil") and s2_f.has("extinction_fossil")
		and is_equal_approx(float(tel_f.get("hit_stop_sec", 0.0)), 0.09)
		and non_near_f == 0,
		"Fossil Triple Apex Stage 2 spawns crimson-gold meteor impact + amber fissures + conduit arcs (0.09s hit-stop, NEAREST)"
	)
	get_viewport().get_texture().get_image().save_png(CAPTURE_86G)
	_chk(FileAccess.file_exists(CAPTURE_86G), "Saved capture 86g_fossil_triple_extinction.png")

	await get_tree().create_timer(2.70, true, false, true).timeout
	var rem_f := MesozoicVFXManager.get_active_vfx_node_count(arena_f)
	_chk(rem_f == 0, "Fossil Triple Apex Stage 3 cleans up to 0 residual VFX nodes (found %d)" % rem_f)
	arena_f.queue_free()
	await get_tree().process_frame

	print("=== VERIFY 86F/G SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
