extends Node2D

const EXPECTED_15: Array[String] = [
	"meteor_dash", "aura_pillar", "cosmic_beam", "thunderclap", "aeroblast",
	"burning_bulwark", "hydro_steam", "crystal_avalanche", "blade_cleave",
	"prism_starburst", "shadow_blast", "sacred_fire_plus",
	"roar_of_time_primal", "dynamax_cannon", "ultra_breach",
]

var _passed: int = 0
var _failed: int = 0


func _assert(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== VERIFY 106: 15 DATA-DRIVEN 3-STAGE SIGNATURE VFX ENTRIES ===")

	# 1. BootValidator
	_assert(BootValidator.run_all_checks(), "BootValidator.run_all_checks() passed with 0 errors")

	# 2. Verify all 15 entries resolve cleanly with archetype, used_by, 3-color palette, stages (charge/travel/impact), sfx_id
	MesozoicVFXManager.reload_signature_registry()
	var missing_or_bad: Array[String] = []
	for key in EXPECTED_15:
		var e: Dictionary = MesozoicVFXManager.get_signature_vfx_entry(key)
		var st: Dictionary = e.get("stages", {}) as Dictionary if e.get("stages") is Dictionary else {}
		var ok := not e.is_empty() \
			and not str(e.get("archetype", "")).is_empty() \
			and (e.get("used_by", []) as Array).size() >= 1 \
			and (e.get("palette", []) as Array).size() == 3 \
			and not str(e.get("sfx_id", "")).is_empty() \
			and st.has("charge") and st.has("travel") and st.has("impact")
		if not ok:
			missing_or_bad.append(key)
	_assert(
		missing_or_bad.is_empty(),
		"All 15 signature VFX entries have valid archetype, used_by, 3-color palette, charge/travel/impact stages & sfx_id",
		str(missing_or_bad)
	)

	# 3. Verify species_signatures reverse lookup for new species aliases
	var sp_checks := {
		"fossil_apex_triassic": "meteor_dash",
		"fossil_apex_jurassic": "aura_pillar",
		"fossil_apex_cretaceous": "cosmic_beam",
		"pyrotyrannus": "burning_bulwark",
		"thalassodon": "hydro_steam",
		"cryopleurodon": "crystal_avalanche",
		"ferroceratops": "blade_cleave",
		"aetheropteryx": "prism_starburst",
		"apex_shadow_ho_oh": "sacred_fire_plus",
		"guzzlord": "ultra_breach",
	}
	var bad_sp: Array[String] = []
	for sp_id in sp_checks.keys():
		if MesozoicVFXManager.get_species_signature_move(sp_id) != str(sp_checks[sp_id]):
			bad_sp.append("%s->%s" % [sp_id, MesozoicVFXManager.get_species_signature_move(sp_id)])
	_assert(bad_sp.is_empty(), "All new species_signatures resolve to their exact signature VFX move", str(bad_sp))

	# 4. Execute play_signature_vfx_by_id across representative archetypes (meteor_dash, crystal_avalanche, dynamax_cannon, ultra_breach)
	for test_k in ["meteor_dash", "crystal_avalanche", "dynamax_cannon", "ultra_breach", "roar_of_time_primal"]:
		var tel: Dictionary = await MesozoicVFXManager.play_signature_vfx_by_id(
			test_k, Vector2(110.0, 140.0), Vector2(270.0, 118.0), self, 0.0
		)
		_assert(
			bool(tel.get("ok", false))
			and str(tel.get("key", "")) == test_k
			and int(tel.get("palette_count", 0)) == 3
			and not str(tel.get("charge_vfx", "")).is_empty()
			and not str(tel.get("travel_vfx", "")).is_empty()
			and not str(tel.get("impact_vfx", "")).is_empty(),
			"play_signature_vfx_by_id('%s') executed all 3 stages cleanly (arch=%s, sfx=%s, shake=%dpx)" % [
				test_k, str(tel.get("archetype", "")), str(tel.get("sfx_id", "")), int(tel.get("shake_px", 0))
			]
		)

	# 5. Execute play_signature_move_vfx(move_id, attacker, target, camera) directly with real Node2D & Camera2D
	var att := Node2D.new()
	att.position = Vector2(110.0, 140.0)
	var tgt := Node2D.new()
	tgt.position = Vector2(270.0, 118.0)
	var cam := Camera2D.new()
	cam.offset = Vector2(2.0, -3.0)
	add_child(att)
	add_child(tgt)
	add_child(cam)
	await get_tree().process_frame

	await MesozoicVFXManager.play_signature_move_vfx("thunderclap", att, tgt, cam)
	await get_tree().create_timer(0.08).timeout
	var mtel: Dictionary = MesozoicVFXManager.last_signature_move_vfx_telemetry
	_assert(
		bool(mtel.get("ok", false))
		and str(mtel.get("move_id", "")) == "thunderclap"
		and bool(mtel.get("charge_flashed", false))
		and bool(mtel.get("target_flashed", false))
		and int(mtel.get("charge_burst_count", 0)) == 6
		and int(mtel.get("impact_burst_count", 0)) == 10
		and bool(mtel.get("camera_shook", false))
		and int(mtel.get("shake_px", 0)) == 5
		and cam.offset.is_equal_approx(Vector2(2.0, -3.0)),
		"play_signature_move_vfx('thunderclap', att, tgt, cam) completed Charge->Travel->Impact + pixel shake & restored camera offset",
		"tel=%s cam_off=%s" % [str(mtel), str(cam.offset)]
	)
	att.queue_free()
	tgt.queue_free()
	cam.queue_free()

	# 6. Live HD-2D ArenaBattleScene invocation: await MesozoicVFXManager.play_signature_move_vfx(move_id, enemy_battler, player_battler, battle_camera)
	GameState.reset_for_new_game()
	if GameState.party.is_empty():
		GameState.party.append(GameState.create_creature("kindlony", 50))
	GameState.pending_battle_context = {
		"mode": "wild",
		"spawn_data": { "species_id": "fulguiraptor", "level": 60, "is_shiny": true },
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await get_tree().process_frame
	await get_tree().process_frame
	MesozoicVFXManager.last_signature_move_vfx_telemetry = {}
	await MesozoicVFXManager.play_signature_move_vfx("dynamax_cannon", arena.enemy_battler, arena.player_battler, arena.battle_camera)
	var atel: Dictionary = MesozoicVFXManager.last_signature_move_vfx_telemetry
	_assert(
		bool(atel.get("ok", false))
		and str(atel.get("move_id", "")) == "dynamax_cannon"
		and str(atel.get("archetype", "")) == "cosmic_beam"
		and bool(atel.get("charge_flashed", false))
		and bool(atel.get("target_flashed", false))
		and bool(atel.get("camera_shook", false))
		and int(atel.get("shake_px", 0)) == 7,
		"Live HD-2D ArenaBattleScene play_signature_move_vfx('dynamax_cannon', enemy_battler, player_battler, battle_camera) succeeded",
		str(atel)
	)
	arena.queue_free()
	await get_tree().process_frame

	# 7. BattleArenaShowcase [V] Preview VFX with EXTRA_SIGNATURE_MOVES (Ultra Beasts & Primal Dialga)
	var sc_ps := load("res://scenes/debug/BattleArenaShowcase.tscn") as PackedScene
	var sc := sc_ps.instantiate() as BattleArenaShowcase
	add_child(sc)
	for _f in range(6):
		await get_tree().process_frame

	# Switch to Ultra Beasts (index 2, entry 0 = nihilego -> ultra_breach)
	sc.set_category_and_entry(2, 0)
	await get_tree().process_frame
	MesozoicVFXManager.last_signature_move_vfx_telemetry = {}
	await sc._preview_current_signature_vfx()
	var ub_tel := MesozoicVFXManager.last_signature_move_vfx_telemetry
	_assert(
		bool(ub_tel.get("ok", false))
		and str(ub_tel.get("move_id", "")) == "ultra_breach"
		and not sc._is_playing_vfx
		and sc._status_label.text == "[V] Preview VFX: ultra_breach",
		"BattleArenaShowcase [V] on Nihilego triggers ultra_breach & restores hint cleanly",
		"tel=%s status=%s" % [str(ub_tel), sc._status_label.text]
	)

	# Switch to Shadow Anomalies (index 4, entry 2 = primal_dialga -> roar_of_time_primal)
	sc.set_category_and_entry(4, 2)
	await get_tree().process_frame
	MesozoicVFXManager.last_signature_move_vfx_telemetry = {}
	await sc._preview_current_signature_vfx()
	var pd_tel := MesozoicVFXManager.last_signature_move_vfx_telemetry
	_assert(
		bool(pd_tel.get("ok", false))
		and str(pd_tel.get("move_id", "")) == "roar_of_time_primal"
		and not sc._is_playing_vfx
		and sc._status_label.text == "[V] Preview VFX: roar_of_time_primal",
		"BattleArenaShowcase [V] on Primal Dialga triggers roar_of_time_primal & restores hint cleanly",
		"tel=%s status=%s" % [str(pd_tel), sc._status_label.text]
	)
	# 8. BattleArenaShowcase [H] / [Shift+H] 8-Habitat Cycling + Live HD-2D Stage Theme Swap
	var expected_themes: Array[String] = [
		"volcanic_cavern", "jurassic_canopy", "waterfront_shoreline",
		"kpg_crater", "storm_glass_deck", "triassic_stadium",
		"epoch_observatory", "meadow_clearing",
	]
	var all_habs_ok := true
	var bad_habs: Array[String] = []
	for hi in range(expected_themes.size()):
		sc._cycle_arena_habitat(1)
		await get_tree().process_frame
		var cur_theme: String = sc.arena.hd2d_stage.active_arena_theme if is_instance_valid(sc.arena.hd2d_stage) else ""
		var cur_env_hab: String = sc.arena.arena_environment.active_habitat_id if is_instance_valid(sc.arena.arena_environment) else ""
		var exp_hab: String = BattleArenaShowcase.HABITAT_IDS[sc._habitat_idx]
		if cur_theme != expected_themes[hi] or cur_env_hab != exp_hab:
			all_habs_ok = false
			bad_habs.append("%s(got theme=%s env=%s)" % [exp_hab, cur_theme, cur_env_hab])
	_assert(
		all_habs_ok and sc._habitat_idx == 0,
		"BattleArenaShowcase [H] cycles all 8 habitats cleanly with live HD-2D diorama & ArenaEnvironment updates",
		str(bad_habs)
	)

	# Backward wraparound with Shift+H (0 -> 7 = chrono_ossuary -> epoch_observatory)
	sc._cycle_arena_habitat(-1)
	await get_tree().process_frame
	_assert(
		sc._habitat_idx == 7
		and sc.arena.hd2d_stage.active_arena_theme == "epoch_observatory"
		and sc._status_label.text == "[H] Habitat (8/8): Chrono Ossuary",
		"BattleArenaShowcase [Shift+H] wraps backward cleanly to (8/8): Chrono Ossuary",
		"idx=%d theme=%s text=%s" % [sc._habitat_idx, sc.arena.hd2d_stage.active_arena_theme, sc._status_label.text]
	)
	sc.queue_free()
	await get_tree().process_frame

	print("----------------------------------------------------------------------")
	print("VERIFY 106 COMPLETE — %d PASSED, %d FAILED" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
