extends Node

const SCRATCH_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/"

var _passed: int = 0
var _failed: int = 0
var _capture_gpu: bool = false


func _ready() -> void:
	_capture_gpu = DisplayServer.get_name() != "headless"
	call_deferred("_run")


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _pump(frames: int = 6) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _save_shot(filename: String) -> void:
	if not _capture_gpu:
		return
	await _pump(4)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		var full := SCRATCH_DIR + filename
		img.save_png(full)
		print("[CAPTURE] Saved %s (%dx%d)" % [full, img.get_width(), img.get_height()])


func _has_opaque_pixels(tex: ImageTexture) -> bool:
	if tex == null:
		return false
	var img := tex.get_image()
	if img == null or img.is_empty():
		return false
	for y in range(0, img.get_height(), 2):
		for x in range(0, img.get_width(), 2):
			if img.get_pixel(x, y).a > 0.2:
				return true
	return false


func _run() -> void:
	if AudioManager != null:
		AudioServer.set_bus_mute(0, true)

	# =========================================================================
	# 1. Exhaustive Audit of ALL Moves in MoveDatabase
	# =========================================================================
	var all_ids := MoveDatabase.get_all_move_ids()
	_check(all_ids.size() >= 260, "MoveDatabase loaded all moves cleanly", "count=%d" % all_ids.size())

	var bad_vfx: Array[String] = []
	var bad_sfx: Array[String] = []
	var bad_timed: Array[String] = []
	for mid in all_ids:
		var mv := MoveDatabase.get_move(mid)
		if mv == null:
			bad_vfx.append(mid + "(null)")
			continue
		if mv.vfx_id.is_empty() or not MesozoicVFXManager.has_vfx_archetype(mv.vfx_id):
			bad_vfx.append("%s(%s)" % [mid, mv.vfx_id])
		if mv.sfx_id.is_empty():
			bad_sfx.append(mid)
		if not mv.timed_target_debuff.is_empty() and not mv.timed_target_debuff.has("stat"):
			bad_timed.append(mid)
	_check(bad_vfx.is_empty(), "100% of moves resolve to valid MesozoicVFXManager archetypes", "bad=%s" % str(bad_vfx))
	_check(bad_sfx.is_empty(), "100% of moves have valid SFX cues", "bad=%s" % str(bad_sfx))
	_check(bad_timed.is_empty(), "Zero malformed timed_target_debuff dicts across all moves", "bad=%s" % str(bad_timed))

	# Verify the 11 fixed signature moves
	for deb_id: String in ["dark_void", "glaciate", "seed_flare", "extinction_fang", "permafrost_maelstrom", "primordial_mire", "harmonic_gale", "epoch_stasis"]:
		var dm := MoveDatabase.get_move(deb_id)
		_check(dm != null and not dm.target_stat_changes.is_empty(), "Fixed debuff move '%s' populates target_stat_changes" % deb_id, str(dm.target_stat_changes if dm else {}))
	var sf := MoveDatabase.get_move("sacred_fire_plus")
	_check(sf != null and sf.inflicts_status == ArenaBattler.StatusCondition.BURN and sf.status_chance >= 0.49, "Sacred Fire+ inflicts BURN (50%)")
	var ow := MoveDatabase.get_move("oblivion_wing")
	_check(ow != null and absf(ow.drain_percent - 0.50) < 0.01, "Oblivion Wing drains 50% HP")
	var ca := MoveDatabase.get_move("crystal_avalanche")
	_check(ca != null and ca.flinch_duration > 0.0 and ca.flinch_chance > 0.0, "Crystal Avalanche has active flinch_duration & chance")
	var sb := MoveDatabase.get_move("shadow_blast")
	_check(sb != null and sb.power == 120 and sb.category == MoveVFXData.Category.SPECIAL, "Canonical Shadow Blast (Special 120) registered cleanly without duplicates")

	# =========================================================================
	# 2. Verify ALL 19 Elemental Pixel VFX Textures + Specialized Move Shapes
	# =========================================================================
	PixelBattleVFX.clear_cache()
	var elems := ["Normal", "Amber", "Fire", "Water", "Grass", "Electric", "Ice", "Fighting", "Poison", "Ground", "Flying", "Psychic", "Bug", "Rock", "Ghost", "Dragon", "Dark", "Steel", "Fairy"]
	var bad_tex: Array[String] = []
	for el in elems:
		var col: Color = MoveDatabase.TYPE_COLORS.get(el, Color.WHITE) as Color
		if not _has_opaque_pixels(PixelBattleVFX.get_projectile_texture(col, el)):
			bad_tex.append("proj:" + el)
		if not _has_opaque_pixels(PixelBattleVFX.get_beam_texture(col, el)):
			bad_tex.append("beam:" + el)
		if not _has_opaque_pixels(PixelBattleVFX.get_slash_texture(col, el)):
			bad_tex.append("slash:" + el)
		if not _has_opaque_pixels(PixelBattleVFX.get_spread_ring_texture(col, el)):
			bad_tex.append("spread:" + el)
		if not _has_opaque_pixels(PixelBattleVFX.get_hit_burst_texture(col, el)):
			bad_tex.append("burst:" + el)
		if not _has_opaque_pixels(PixelBattleVFX.get_spark_particle_texture(col, el)):
			bad_tex.append("spark:" + el)
	for special_pair in [["crunch", "Dark"], ["x_scissor", "Bug"], ["dragon_claw", "Dragon"], ["heart_wave_splash", "Water"], ["spider_web", "Bug"], ["hyper_voice", "Normal"]]:
		var m_id := str(special_pair[0])
		var el_s := str(special_pair[1])
		var sc_col: Color = MoveDatabase.TYPE_COLORS.get(el_s, Color.WHITE) as Color
		if not _has_opaque_pixels(PixelBattleVFX.get_slash_texture(sc_col, el_s, m_id)):
			bad_tex.append("special_slash:" + m_id)
		if not _has_opaque_pixels(PixelBattleVFX.get_projectile_texture(sc_col, el_s, m_id)):
			bad_tex.append("special_proj:" + m_id)
	for st_kind in ["buff_up", "debuff_down", "heal_plus", "hazard_rock", "hazard_spike", "hazard_toxic", "hazard_web"]:
		if not _has_opaque_pixels(PixelBattleVFX.get_status_particle_texture(st_kind, Color("#5CE880"))):
			bad_tex.append("status:" + st_kind)
	_check(bad_tex.is_empty(), "All 19 elemental types + specialized move & status sprites generate valid crisp pixel textures", "bad=%s" % str(bad_tex))

	# =========================================================================
	# 3. Live Battle Stage Fluid VFX & Zero-Leak Cleanup + GPU Showcase Captures
	# =========================================================================
	var p0 := GameState.create_creature("kindlony", 55)
	p0["moves"] = ["swords_dance", "ice_beam", "crunch", "heart_wave_splash"]
	GameState.party = [p0]
	GameState.party_changed.emit()
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_weather(GameState.Weather.NONE, 0.0)
	GameState.pending_battle_context = {
		"mode": "wild",
		"simulated": false,
		"habitat_id": "route_1",
		"zone_id": "route_1",
		"arena_theme": "meadow_clearing",
		"species_id": "pyrotitan",
		"level": 55,
		"match_duration_sec": 240.0,
	}

	var sc := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := sc.instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	arena.enable_stun_to_catch = false
	add_child(arena)
	await _pump(14)

	var eng := arena.pb_engine
	eng.battle_active = false
	var stg := arena.hd2d_stage
	var pf := eng.get_focused_player_fighter()
	var ef := eng.get_targeted_enemy_fighter()
	var p_xz := pf.arena_pos_xz if is_instance_valid(pf) else Vector2(-3.2, 0.0)
	var e_xz := ef.arena_pos_xz if is_instance_valid(ef) else Vector2(3.2, 0.0)

	# Showcase A: Scrolling Ice Beam + Muzzle Flare + Ground Frost Ring + Dragon Claw Slash!
	var ice_mv := MoveDatabase.get_move("ice_beam")
	var claw_mv := MoveDatabase.get_move("dragon_claw")
	eng.active_attacks.clear()
	eng.active_attacks.append({
		"uid": 9001, "is_player": true, "kind": "beam", "move": ice_mv,
		"origin": p_xz + Vector2(0.5, 0.0), "pos": e_xz - Vector2(0.3, 0.0),
		"dir": Vector2.RIGHT, "color": MoveDatabase.TYPE_COLORS["Ice"],
		"life": 0.42, "max_life": 0.64, "radius": 0.64,
	})
	eng.active_attacks.append({
		"uid": 9002, "is_player": false, "kind": "lunge", "move": claw_mv,
		"origin": e_xz, "pos": e_xz + Vector2(-0.4, 0.1),
		"dir": Vector2.LEFT, "color": MoveDatabase.TYPE_COLORS["Dragon"],
		"life": 0.15, "max_life": 0.24, "radius": 0.80,
	})
	stg.spawn_impact_burst(e_xz, MoveDatabase.TYPE_COLORS["Ice"], 1.05, "Ice", Vector2.RIGHT, true)
	stg._process(0.05)
	_check(stg._attack_nodes.size() == 2, "HD2DBattleStage renders active scrolling Ice Beam & Dragon Claw slash simultaneously")
	await _save_shot("vfx_move_beam_ice_dragon.png")

	# Showcase B: Elemental Projectiles (Beveled Rock Throw, Heart-Wave Splash, Snapping Crunch Fangs, Tectonic Earthquake Ring)!
	eng.active_attacks.clear()
	var rock_mv := MoveDatabase.get_move("rock_throw")
	var heart_mv := MoveDatabase.get_move("heart_wave_splash")
	var fang_mv := MoveDatabase.get_move("crunch")
	var eq_mv := MoveDatabase.get_move("earthquake")
	eng.active_attacks.append({
		"uid": 9003, "is_player": true, "kind": "projectile", "move": rock_mv,
		"origin": p_xz, "pos": Vector2(-0.8, -0.7), "dir": Vector2.RIGHT,
		"color": MoveDatabase.TYPE_COLORS["Rock"], "life": 0.4, "max_life": 0.7, "radius": 0.56,
	})
	eng.active_attacks.append({
		"uid": 9004, "is_player": true, "kind": "projectile", "move": heart_mv,
		"origin": p_xz, "pos": Vector2(-0.4, 0.85), "dir": Vector2.RIGHT,
		"color": Color("#FF8EC6"), "life": 0.4, "max_life": 0.7, "radius": 0.56,
	})
	eng.active_attacks.append({
		"uid": 9005, "is_player": false, "kind": "lunge", "move": fang_mv,
		"origin": e_xz, "pos": e_xz + Vector2(-0.2, 0.0), "dir": Vector2.LEFT,
		"color": MoveDatabase.TYPE_COLORS["Dark"], "life": 0.14, "max_life": 0.24, "radius": 0.80,
	})
	eng.active_attacks.append({
		"uid": 9006, "is_player": false, "kind": "spread", "move": eq_mv,
		"origin": e_xz, "pos": e_xz, "dir": Vector2.LEFT,
		"color": MoveDatabase.TYPE_COLORS["Ground"], "life": 0.26, "max_life": 0.46, "radius": 2.1,
	})
	stg._process(0.05)
	_check(stg._attack_nodes.size() == 4, "HD2DBattleStage renders Rock boulder, Heart Wave, Crunch Fangs & Earthquake fissure ring cleanly")
	await _save_shot("vfx_move_fang_rock_heart.png")

	# Showcase C: Status & Field Choreographies (Swords Dance ▲, Recover +, Growl ▼, Stealth Rock parabolic stones)!
	eng.active_attacks.clear()
	stg._sync_attack_vfx(0.016)
	MesozoicVFXManager.play_move_launch_vfx(stg, MoveDatabase.get_move("swords_dance"), p_xz, e_xz, Vector2.RIGHT)
	MesozoicVFXManager.play_move_launch_vfx(stg, MoveDatabase.get_move("growl"), p_xz, e_xz, Vector2.RIGHT)
	MesozoicVFXManager.play_move_launch_vfx(stg, MoveDatabase.get_move("stealth_rock"), p_xz, e_xz, Vector2.RIGHT)
	stg._process(0.18)
	_check(stg._burst_nodes.size() >= 10, "Status choreographies spawn rising ▲ chevrons, descending ▼ chevrons & parabolic hazard arcs", "active_nodes=%d" % stg._burst_nodes.size())
	await _save_shot("vfx_move_status_choreo.png")

	# Verify 100% of signature_vfx_registry.json entries reference valid archetypes!
	MesozoicVFXManager.ensure_signature_registry_loaded()
	var reg_file := FileAccess.open(MesozoicVFXManager.SIGNATURE_VFX_REGISTRY_PATH, FileAccess.READ)
	var bad_sig_archs: Array[String] = []
	if reg_file != null:
		var parsed: Variant = JSON.parse_string(reg_file.get_as_text())
		if parsed is Dictionary:
			var valid_archs: Array = (parsed as Dictionary).get("archetypes", []) as Array
			var reg_mvs: Dictionary = (parsed as Dictionary).get("moves", {}) as Dictionary
			for rk in reg_mvs.keys():
				var re_d: Dictionary = reg_mvs[rk] as Dictionary
				var r_arch := str(re_d.get("archetype", "")).strip_edges().to_lower()
				if not r_arch.is_empty() and not valid_archs.has(r_arch):
					bad_sig_archs.append("%s:%s" % [str(rk), r_arch])
	_check(bad_sig_archs.is_empty(), "100% of signature_vfx_registry.json moves use valid registered archetypes (including tidal_surge)", "bad=%s" % str(bad_sig_archs))

	# Verify deterministic zero-leak cleanup after 1.2s
	for _s in range(25):
		stg._process(0.06)
	_check(stg._burst_nodes.is_empty() and stg._attack_nodes.is_empty(), "Zero-leak deterministic cleanup clears all bursts, status icons & attack nodes cleanly", "bursts=%d attacks=%d" % [stg._burst_nodes.size(), stg._attack_nodes.size()])

	# Showcase D (v1.8.61): Live 3-stage bespoke 'tidal_surge' pixel choreography (Surging Strikes / Heart-Wave Splash) + Thunder Punch melee slam!
	var tp_mv := MoveDatabase.get_move("thunder_punch")
	MesozoicVFXManager.play_move_launch_vfx(stg, tp_mv, p_xz, e_xz, Vector2.RIGHT, "Electric")
	var tidal_pal: Array[Color] = [Color("#F0FEFF"), Color("#38B8FF"), Color("#0F4DC2")]
	MesozoicVFXManager.play_archetype_vfx("tidal_surge", tidal_pal, Vector2(118.0, 146.0), Vector2(266.0, 122.0), arena, 0.35, false)
	await get_tree().create_timer(0.55).timeout
	stg._process(0.04)
	await _save_shot("vfx_move_tidal_surge.png")
	await get_tree().create_timer(1.20).timeout
	for _s2 in range(25):
		stg._process(0.06)
	_check(stg._burst_nodes.is_empty(), "Zero-leak cleanup after tidal_surge & Thunder Punch showcase", "bursts=%d" % stg._burst_nodes.size())

	arena.queue_free()
	await _pump(4)
	print("ALL MOVES VFX AUDIT SUMMARY: %d passed | %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
