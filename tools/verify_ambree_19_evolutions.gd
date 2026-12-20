extends Node

## Automated Verification Suite for Ambree + All 18 Type-Plate & Friendship Evolutions
## (res://tools/verify_ambree_19_evolutions.gd / .tscn)

var _passed: int = 0
var _failed: int = 0
var _captured_battle_payload: Dictionary = {}


func start_battle(payload: Dictionary) -> void:
	_captured_battle_payload = payload.duplicate(true)


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	print("=== AMBER EPOCH: AMBREE + 18 EVOLUTIONS VERIFICATION ===")

	# 1. Registry completeness (1 base + 18 evolutions = 19)
	var all_ids := AmbreeEvolutionDB.get_all_species_ids()
	_assert_ok(all_ids.size() == 19, "AmbreeEvolutionDB loaded all 19 species", "count=%d" % all_ids.size())

	var raw_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(AmbreeEvolutionDB.DATA_PATH)) as Dictionary
	var ev_map: Dictionary = raw_json.get("evolutions", {}) as Dictionary
	_assert_ok(ev_map.size() == 18, "data/ambree_evolutions.json defines all 18 evolutions")

	# 2. Verify sprites (96x96), Paleodex registration, shiny palettes & MoveDatabase learnsets for all 19
	var basin_cat := GameState.get_basin_paleodex_catalog()
	var basin_ids: Dictionary = {}
	for entry in basin_cat:
		basin_ids[str(entry.get("id", ""))] = true
	var shiny_root: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shiny_palettes.json")) as Dictionary
	var shiny_pals: Dictionary = shiny_root.get("palettes", {}) as Dictionary

	var all_sprites_ok := true
	var all_dex_ok := true
	var all_shiny_ok := true
	var all_moves_ok := true
	for sid in all_ids:
		var tex := BW2SpriteAtlas.get_species_texture(sid)
		if tex == null or tex.get_width() != 96 or tex.get_height() != 96:
			all_sprites_ok = false
			push_error("[Sprite] Invalid 96x96 sprite for %s" % sid)
		if not basin_ids.has(sid):
			all_dex_ok = false
			push_error("[Paleodex] Missing %s in basin catalog" % sid)
		if not shiny_pals.has(sid):
			all_shiny_ok = false
			push_error("[Shiny] Missing curated shiny palette for %s" % sid)
		for row in GameState.get_species_learnset(sid):
			var mv_id := str((row as Dictionary).get("move_id", ""))
			if MoveDatabase.get_move(mv_id) == null:
				all_moves_ok = false
				push_error("[Move] Unregistered move '%s' on %s" % [mv_id, sid])

	_assert_ok(all_sprites_ok, "All 19 Ambree-line species resolve crisp 96x96 Gen 5 sprites")
	_assert_ok(all_dex_ok, "All 19 Ambree-line species registered in Basin Paleodex")
	_assert_ok(all_shiny_ok, "All 19 Ambree-line species have curated 3-zone Shiny Palettes")
	_assert_ok(all_moves_ok, "100%% of learnset & signature moves exist in MoveDatabase")

	# 3. Verify all 17 Plate Evolutions (both direct non-consuming Plate resonance + held-plate check!)
	var all_plates_ok := true
	for plate_id in ev_map.keys():
		var trig := str(plate_id)
		if trig == "friendship":
			continue
		var spec: Dictionary = ev_map[trig] as Dictionary
		var want_sp := str(spec["species_id"])
		var want_move := str(spec["move"])
		var want_type := str(spec["type"]).capitalize()
		var want_stats: Dictionary = spec["stats"] as Dictionary

		GameState.reset_for_new_game(false)
		GameState.party.clear()
		var amb := GameState.create_creature("ambree", 25)
		amb["friendship"] = 70
		GameState.party.append(amb)
		GameState.bag[trig] = 1

		# 3a. Direct Plate resonance via EvolutionManager (non-consuming!)
		var plan := EvolutionManager.evaluate_party_evolution(0, trig)
		var commit := EvolutionManager.commit_evolution(plan, null, false)
		var evolved: Dictionary = GameState.party[0]
		var bs: Dictionary = evolved.get("base_stats", {}) as Dictionary
		var known_moves: Array = (evolved.get("moves", []) as Array) + (evolved.get("learned_moves", []) as Array)
		var ok_this := (
			bool(plan.get("can_evolve", false))
			and bool(commit.get("ok", false))
			and str(evolved.get("species_id", "")) == want_sp
			and (evolved.get("types", []) as Array).has(want_type)
			and known_moves.has(want_move)
			and int(GameState.bag.get(trig, 0)) == 1
			and int(bs.get("hp", 0)) == int(want_stats["hp"])
			and int(bs.get("atk", 0)) == int(want_stats["attack"])
			and int(bs.get("def", 0)) == int(want_stats["defense"])
			and int(bs.get("sp_atk", 0)) == int(want_stats["special_attack"])
			and int(bs.get("sp_def", 0)) == int(want_stats["special_defense"])
			and int(bs.get("spd", 0)) == int(want_stats["speed"])
		)
		if not ok_this:
			all_plates_ok = false
			push_error("[Plate] Failed plate %s -> %s (got sp=%s, moves=%s, bag=%d)" % [trig, want_sp, str(evolved.get("species_id", "")), str(known_moves), int(GameState.bag.get(trig, 0))])

	_assert_ok(all_plates_ok, "All 17 Arceus Plates evolve Ambree non-consumingly with exact stats, type & signature move")

	# 4. Verify Held-Plate Level-Up Evolution + Everstone Guard + GameState.use_plate_on_ambree
	GameState.reset_for_new_game(false)
	GameState.party.clear()
	var amb_hold := GameState.create_creature("ambree", 20)
	amb_hold["held_item"] = "draco_plate"
	GameState.party.append(amb_hold)
	_assert_ok(GameState.can_member_evolve_at_level(amb_hold, 21), "Ambree holding Draco Plate qualifies for level-up evolution")
	var evo_hold := GameState.evolve_party_member(0, false, false)
	var hold_known: Array = (GameState.party[0].get("moves", []) as Array) + (GameState.party[0].get("learned_moves", []) as Array)
	_assert_ok(
		bool(evo_hold.get("ok", false)) and str(evo_hold.get("new_species_id", "")) == "dracobreon" and hold_known.has("dragon_pulse"),
		"Held Draco Plate evolves Ambree -> Dracobreon learning Dragon Pulse"
	)

	# 5. Verify High Friendship Evolution -> Primebreon (219 blocked, 220 evolves, Everstone blocked)
	GameState.reset_for_new_game(false)
	GameState.party.clear()
	var amb_fr := GameState.create_creature("ambree", 10)
	amb_fr["friendship"] = 219
	GameState.party.append(amb_fr)
	_assert_ok(not GameState.can_member_evolve_at_level(amb_fr, 11), "Ambree at 219 friendship does not evolve yet")
	amb_fr["friendship"] = 220
	amb_fr["held_item"] = "everstone"
	_assert_ok(not GameState.can_member_evolve_at_level(amb_fr, 11), "Everstone prevents Ambree friendship evolution")
	amb_fr["held_item"] = ""
	_assert_ok(GameState.can_member_evolve_at_level(amb_fr, 11), "Ambree at 220 friendship qualifies for Primebreon")
	var evo_fr := GameState.evolve_party_member(0, false, false)
	_assert_ok(
		bool(evo_fr.get("ok", false))
		and str(evo_fr.get("new_species_id", "")) == "primebreon"
		and (GameState.party[0]["moves"] as Array).has("hyper_voice")
		and int((GameState.party[0]["base_stats"] as Dictionary).get("hp", 0)) == 110,
		"Friendship >= 220 evolves Ambree -> Primebreon (110 HP, auto-equips Hyper Voice when <4 moves)"
	)

	# 6. Verify Fusion Half-Evolution with Plate!
	GameState.reset_for_new_game(false)
	GameState.party.clear()
	var fused := GameState.create_creature("ambree", 30)
	fused["is_fused"] = true
	fused["head_species_id"] = "ambree"
	fused["body_species_id"] = "kindlony"
	fused["head_id"] = "ambree"
	fused["body_id"] = "kindlony"
	fused["species_id"] = "ambree_kindlony"
	GameState.party.append(fused)
	GameState.bag["zap_plate"] = 1
	var fuse_res := GameState.use_plate_on_ambree(0, "zap_plate", true, null, false)
	_assert_ok(
		bool(fuse_res.get("ok", false)) and str(GameState.party[0].get("head_species_id", "")) == "voltabreon" and int(GameState.bag.get("zap_plate", 0)) == 1,
		"Fusion half-evolution with Zap Plate evolves Ambree half -> Voltabreon cleanly"
	)

	# 7. Verify AmbreeEvolutionHandler static helpers (try_evolve_with_plate + try_evolve_friendship)
	GameState.reset_for_new_game(false)
	GameState.party.clear()
	var h_amb1 := GameState.create_creature("ambree", 25)
	GameState.party.append(h_amb1)
	var h_plate_ok := AmbreeEvolutionHandler.try_evolve_with_plate(0, "pixie_plate")
	var h_mon1: Dictionary = GameState.party[0]
	_assert_ok(
		h_plate_ok
		and str(h_mon1.get("species_id", "")) == "sylphbreon"
		and (h_mon1.get("types", []) as Array).has("Fairy")
		and (h_mon1.get("moves", []) as Array).has("moonblast")
		and (h_mon1.get("palette_triad", []) as Array).size() == 3
		and GameState.is_species_caught("sylphbreon"),
		"AmbreeEvolutionHandler.try_evolve_with_plate('pixie_plate') evolves -> Sylphbreon + Moonblast + palette_triad"
	)

	GameState.party.clear()
	var h_amb2 := GameState.create_creature("ambree", 25)
	h_amb2["friendship"] = 219
	GameState.party.append(h_amb2)
	_assert_ok(not AmbreeEvolutionHandler.try_evolve_friendship(0), "AmbreeEvolutionHandler.try_evolve_friendship rejects < 220")
	h_amb2["friendship"] = 225
	var h_fr_ok := AmbreeEvolutionHandler.try_evolve_friendship(0)
	_assert_ok(
		h_fr_ok and str(GameState.party[0].get("species_id", "")) == "primebreon" and (GameState.party[0].get("moves", []) as Array).has("hyper_voice"),
		"AmbreeEvolutionHandler.try_evolve_friendship(>=220) evolves -> Primebreon + Hyper Voice"
	)

	# 8. Verify ShinyAmbreeEncounter gating, live story_flag_changed unlock, 2.0x catch boost & Route 1 placement!
	GameState.reset_for_new_game(false)
	var enc := ShinyAmbreeEncounter.new()
	add_child(enc)
	await get_tree().process_frame
	_assert_ok(not enc.visible and not enc.monitoring, "ShinyAmbreeEncounter stays hidden until quest_shiny_ambree_started")

	GameState.set_flag("quest_shiny_ambree_started", true, false)
	_assert_ok(enc.visible and enc.monitoring and is_instance_valid(enc._sparkle_star), "Setting quest_shiny_ambree_started reveals ShinyAmbreeEncounter live")

	var was_star_vis := enc._sparkle_star.visible
	enc._process(0.23)
	_assert_ok(enc._sparkle_star.visible != was_star_vis, "0.22s stepped sparkle star toggles visibility cleanly")

	var sig_p: Dictionary = {}
	enc.shiny_ambree_started.connect(func(p: Dictionary) -> void: sig_p.merge(p, true))
	_captured_battle_payload.clear()
	await enc.interact()
	_assert_ok(
		str(_captured_battle_payload.get("species_id", "")) == "ambree"
		and int(_captured_battle_payload.get("level", 0)) == 7
		and str(_captured_battle_payload.get("ability", "")) == "adaptability"
		and bool(_captured_battle_payload.get("is_static", false))
		and bool(_captured_battle_payload.get("is_shiny", false))
		and is_equal_approx(float(_captured_battle_payload.get("catch_rate_multiplier", 0.0)), 2.0)
		and str(_captured_battle_payload.get("flag_on_capture", "")) == "shiny_ambree_caught"
		and str(sig_p.get("source", "")) == "side_quest_gilded_kit",
		"ShinyAmbreeEncounter emits & dispatches Lv.7 guaranteed-Shiny Ambree payload with 2.0x catch boost"
	)

	var c_base := CaptureSystem.estimate_catch_chance(24, 24, 0, "ambree", 7, "poke_ball", {}, false, false, false)
	var c_boost := CaptureSystem.estimate_catch_chance(24, 24, 0, "ambree", 7, "poke_ball", _captured_battle_payload, false, false, false)
	_assert_ok(float(c_boost["chance"]) > float(c_base["chance"]), "CaptureSystem honors catch_rate_multiplier=2.0", "%d%% -> %d%%" % [int(c_base["pct"]), int(c_boost["pct"])])

	GameState.set_flag("shiny_ambree_caught", true, false)
	_assert_ok(not enc.visible and not enc.monitoring, "Setting shiny_ambree_caught hides ShinyAmbreeEncounter permanently")
	enc.queue_free()

	var r1_ps := ResourceLoader.load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1 := r1_ps.instantiate()
	var r1_amb := r1.find_child("ShinyAmbreeRoute1", true, false) as ShinyAmbreeEncounter
	var r1_scout := r1.find_child("Route1GildedKitScout", true, false)
	_assert_ok(
		r1_amb != null and r1_amb.position == Vector2(248, 256) and r1_scout != null,
		"Route 1 hosts Scout Mira (quest starter) & ShinyAmbreeRoute1 at integer (248, 256)"
	)
	r1.free()

	print("============================================================")
	print("AMBREE 19-SPECIES VERIFICATION: %d PASSED / %d FAILED" % [_passed, _failed])
	print("============================================================")
	get_tree().quit(0 if _failed == 0 else 1)
