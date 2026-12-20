extends Node

## End-to-End Verification for the Prehistoric Amber Otter Line:
##   #052 Ottebble -> Lv.22 -> #053 Lutrickle -> Lv.42 -> #054 Enhydrug (Heart-Wave Splash)

var _passed: int = 0
var _failed: int = 0


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _tick(frames: int = 3) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	print("=== VERIFY PREHISTORIC AMBER OTTER LINE (#052 OTTEBBLE -> #053 LUTRICKLE -> #054 ENHYDRUG) ===")
	OtterLineSpeciesDB.reload()
	GameState.reset_new_game(false)

	# 1. Exact Species Data & Stats Check
	var expected := {
		"ottebble": { "dex_id": 52, "types": ["Water"], "hp": 55, "atk": 45, "def": 50, "sp_atk": 40, "sp_def": 55, "spd": 60, "abs": ["cute_charm", "pickup"], "ha": "water_veil" },
		"lutrickle": { "dex_id": 53, "types": ["Water", "Fairy"], "hp": 85, "atk": 65, "def": 70, "sp_atk": 60, "sp_def": 75, "spd": 55, "abs": ["cute_charm", "natural_cure"], "ha": "water_veil" },
		"enhydrug": { "dex_id": 54, "types": ["Water", "Fairy"], "hp": 135, "atk": 95, "def": 100, "sp_atk": 85, "sp_def": 105, "spd": 45, "abs": ["fluffy", "friend_guard"], "ha": "thick_fat" },
	}
	for sid in ["ottebble", "lutrickle", "enhydrug"]:
		var exp: Dictionary = expected[sid] as Dictionary
		var d: Dictionary = GameState.get_species_data(sid)
		var bs: Dictionary = d.get("base_stats", {}) as Dictionary
		var std_abs := GameState.get_species_standard_abilities(sid)
		var ha := GameState.get_species_hidden_ability(sid)
		var stats_ok := (
			int(bs.get("hp", 0)) == int(exp["hp"])
			and int(bs.get("atk", 0)) == int(exp["atk"])
			and int(bs.get("def", 0)) == int(exp["def"])
			and int(bs.get("sp_atk", 0)) == int(exp["sp_atk"])
			and int(bs.get("sp_def", 0)) == int(exp["sp_def"])
			and int(bs.get("spd", 0)) == int(exp["spd"])
		)
		var tex := BW2SpriteAtlas.get_species_texture(sid)
		var sh_path := ShinyVisuals.get_shiny_sprite_path(sid)
		var sh_tex := ShinyVisuals.load_dedicated_shiny_texture(sid)
		var cry := AudioManager.play_cry(sid)
		_check(
			GameState.has_species(sid) and int(d.get("dex_id", 0)) == int(exp["dex_id"])
			and (d.get("types", []) as Array) == (exp["types"] as Array)
			and stats_ok and std_abs == (exp["abs"] as Array) and ha == str(exp["ha"]),
			"Species #%03d %s data, types, base stats & abilities exact" % [int(exp["dex_id"]), sid.capitalize()],
			"types=%s abs=%s ha=%s" % [str(d.get("types", [])), str(std_abs), ha]
		)
		_check(
			tex != null and sh_tex != null and not sh_path.is_empty() and cry != null,
			"Species %s base sprite (%s), shiny sprite (%s) & cry ready" % [
				sid.capitalize(),
				str(tex.get_size()) if tex != null else "null",
				str(sh_tex.get_size()) if sh_tex != null else "null",
			]
		)

	# 2. Evolution Chain: Ottebble (Lv.22) -> Lutrickle (Lv.42) -> Enhydrug + Signature Move
	GameState.party.clear()
	var ot := GameState.create_creature("ottebble", 21)
	GameState.party.append(ot)
	var cant_21 := not GameState.can_member_evolve_at_level(GameState.party[0], 21)
	var can_22 := GameState.can_member_evolve_at_level(GameState.party[0], 22)
	GameState.party[0]["level"] = 22
	var evo1 := GameState.evolve_party_member(0, false)
	var evolved_lut := bool(evo1.get("ok", false)) and str(GameState.party[0].get("species_id", "")) == "lutrickle"
	var cant_41 := not GameState.can_member_evolve_at_level(GameState.party[0], 41)
	var can_42 := GameState.can_member_evolve_at_level(GameState.party[0], 42)
	GameState.party[0]["level"] = 42
	var evo2 := GameState.evolve_party_member(0, false)
	var evolved_enh := bool(evo2.get("ok", false)) and str(GameState.party[0].get("species_id", "")) == "enhydrug"
	var enh_moves: Array = GameState.party[0].get("moves", []) as Array
	var enh_learned: Array = GameState.party[0].get("learned_moves", []) as Array
	var wild_enh := GameState.create_creature("enhydrug", 45)
	var wild_enh_moves: Array = wild_enh.get("moves", []) as Array
	var knows_sig := (enh_moves.has("heart_wave_splash") or enh_learned.has("heart_wave_splash")) and wild_enh_moves.has("heart_wave_splash")
	_check(
		cant_21 and can_22 and evolved_lut and cant_41 and can_42 and evolved_enh and knows_sig,
		"Full evolution chain Ottebble (Lv.22) -> Lutrickle (Lv.42) -> Enhydrug unlocks Heart-Wave Splash",
		"evo1=%s evo2=%s learned=%s wild_moves=%s" % [str(evolved_lut), str(evolved_enh), str(enh_learned), str(wild_enh_moves)]
	)

	# 3. Signature Move Heart-Wave Splash & VFX Registry
	var hws := MoveDatabase.get_move("heart_wave_splash")
	_check(
		hws != null and hws.display_name == "Heart-Wave Splash" and hws.element_type == "Water" and hws.power == 95 and absf(hws.drain_percent - 0.25) < 0.01,
		"MoveDatabase registers Heart-Wave Splash (Water, 95 Power, 25% drain)"
	)

	# 4. Abilities: Fluffy, Friend Guard, Water Veil, Cute Charm, Pickup, Natural Cure, Thick Fat
	var all_ab_ok := true
	for ab_id in ["cute_charm", "pickup", "water_veil", "natural_cure", "fluffy", "friend_guard", "thick_fat"]:
		if not AbilityManager.has_ability_def(ab_id):
			all_ab_ok = false
	_check(all_ab_ok, "AbilityManager registers all 7 otter-line abilities")

	# Live Battle Ability Math (Fluffy contact -50% / Fire 2x, Friend Guard -25%, Water Veil Burn immunity)
	GameState.pending_battle_context = { "mode": "wild", "habitat_id": "amber_marsh", "species_id": "enhydrug", "level": 45 }
	var arena := (load("res://scenes/arena_battle.tscn") as PackedScene).instantiate() as ArenaBattleScene
	arena.blackout_perform_scene_change = false
	arena.animate_capture_sequence = false
	add_child(arena)
	await _tick(8)
	var pb := arena.player_battler
	var eb := arena.enemy_battler
	eb.ability = "fluffy"
	var contact_mv := MoveDatabase.get_move("tackle")
	var fire_mv := MoveDatabase.get_move("flamethrower")
	var fluffy_contact: float = float(AbilityManager.on_before_hit(pb, eb, contact_mv, {}).get("damage_mult", 1.0))
	var fluffy_fire: float = float(AbilityManager.on_before_hit(pb, eb, fire_mv, {}).get("damage_mult", 1.0))
	eb.ability = "friend_guard"
	var fg_mult: float = float(AbilityManager.on_before_hit(pb, eb, contact_mv, {}).get("damage_mult", 1.0))
	eb.ability = "water_veil"
	eb.status = ArenaBattler.StatusCondition.NONE
	var wv_blocked_burn := not eb.try_apply_status(ArenaBattler.StatusCondition.BURN)
	_check(
		absf(fluffy_contact - 0.5) < 0.01 and absf(fluffy_fire - 2.0) < 0.01 and absf(fg_mult - 0.75) < 0.01 and wv_blocked_burn,
		"Live battle ability mechanics verified: Fluffy (0.5x contact / 2x Fire), Friend Guard (0.75x), Water Veil (burn immune)",
		"fluffy=%.2f/%.2f fg=%.2f wv=%s" % [fluffy_contact, fluffy_fire, fg_mult, str(wv_blocked_burn)]
	)
	arena.queue_free()
	await _tick(4)

	# 5. Paleodex Integration & Live GPU Showcase Capture
	for sid in ["ottebble", "lutrickle", "enhydrug"]:
		GameState.mark_species_caught(sid, true, false)
	var basin := GameState.get_basin_paleodex_catalog()
	var found_ot := 0
	for row in basin:
		if str(row.get("id", "")) in ["ottebble", "lutrickle", "enhydrug"]:
			found_ot += 1
	_check(found_ot == 3, "All 3 otter-line species registered in Kindle Isles Basin Paleodex (%d/3)" % found_ot)

	if DisplayServer.get_name() != "headless":
		if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
			HUDToastManager.call("dismiss_all")
		var dex := PaleodexPopup.new()
		add_child(dex)
		await _tick(6)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_visual_check/otter_line"))
		for sid in ["ottebble", "lutrickle", "enhydrug"]:
			dex._select_species(sid, false)
			await _tick(6)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			if img != null:
				img.save_png(ProjectSettings.globalize_path("res://_visual_check/otter_line/paleodex_%s.png" % sid))
		dex.queue_free()
		await _tick(3)

	print("=== OTTER LINE VERIFICATION SUMMARY: %d PASSED | %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
