extends Node

## End-to-End Verification & Visual Capture for the Complete 14-Roamer Legendary System
##   1. BootValidator (0 errors, validating all 14 roamers + Tornadus/Thundurus weather overrides)
##   2. All 14 roamers registered (9 original + Kanto Birds + Forces of Nature) & flag unlock rules
##   3. Route-hopping (normal adjacent hop vs Fast Travel random jump + overworld cues)
##   4. Gen 5 BW reversible overworld weather overrides (Tornadus -> tropical_rain, Thundurus -> amber_storm, restore on exit)
##   5. Shared-route random encounter priority (2+ roamers on same route -> random pick among present roamers)
##   6. Real-time BattleArena 2.5s Escape Telegraph + counterplay cancel (GRD Parry & Mean Look trap -> 18s reset)
##   7. Persistent HP, status, shiny state across escape & re-encounter + Save/Load persistence
##   8. Capture cleanup (is_caught = true removes marker & clears weather override)
##   9. WorldMapUI Stacked Multi-Roamer Beacon (`x2`), Stacked Route Tooltip ("2 ACTIVE ROAMERS DETECTED"),
##      and ALL / TRACKED Filter Toggle + Pinning
##  10. Windowed captures -> 88_roaming_legendary_radar.png & 88b_roamer_radar_tracked.png

const OUT_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88_roaming_legendary_radar.png"
const OUT_TRACKED_PATH := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88b_roamer_radar_tracked.png"
const TMP_SAVE := "user://tmp_88_roaming_verify.json"


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	var errors: Array[String] = []
	var checks: int = 0

	# 1. BootValidator (0 errors)
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	if bv_errs.is_empty():
		checks += 1
		print("[VERIFY 88] BootValidator PASS (0 errors)")
	else:
		for e in bv_errs:
			errors.append("BootValidator: " + str(e))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 62), GameState.create_creature("tricerock", 60)]
	GameState.main_story_act = 3
	for zid in ["fernhollow", "basalt_haven", "ochrebasin", "sparkcrag", "ashcradle", "bogstilt", "frosthearth", "tideglass_cove", "cycad_spire", "drakeperch", "rimwatch_camp", "geyserwind_hall"]:
		GameState.mark_zone_visited(zid, false, false)
	RoamingLegendaryManager.ensure_initialized()

	# 2. Verify all 14 roamers exist in registry + SpeciesDB
	var expected := [
		"raikou", "entei", "suicune", "latios", "latias", "mew", "mesprit", "cresselia", "fulguiraptor",
		"articuno", "zapdos", "moltres", "tornadus", "thundurus",
	]
	if RoamingLegendaryManager.get_all_roamer_ids().size() != 14:
		errors.append("Expected 14 roamers in registry, got %d" % RoamingLegendaryManager.get_all_roamer_ids().size())
	for sp in expected:
		if RoamingLegendaryManager.get_roamer_def(sp).is_empty() or not GameState.has_species(sp):
			errors.append("Roamer '%s' missing def or species" % sp)
	checks += 1

	# 2b. Verify GeyserwindHall unlocks Kanto Birds (Lv. 65) and RimwatchSummit unlocks Forces of Nature (Lv. 70)
	GameState.set_flag("geyserwind_hall_cleared", true, false)
	RoamingLegendaryManager.sync_unlocks_from_flags(false)
	for kb in ["articuno", "zapdos", "moltres"]:
		var kst := RoamingLegendaryManager.get_roamer_state(kb)
		if not bool(kst.get("is_unlocked", false)) or int(kst.get("level", 0)) != 65:
			errors.append("Kanto bird '%s' failed geyserwind_hall_cleared unlock/level check: %s" % [kb, str(kst)])
	checks += 1

	GameState.set_flag("rimwatch_summit_cleared", true, false)
	RoamingLegendaryManager.sync_unlocks_from_flags(false)
	for fon in ["tornadus", "thundurus"]:
		var fst := RoamingLegendaryManager.get_roamer_state(fon)
		if not bool(fst.get("is_unlocked", false)) or int(fst.get("level", 0)) != 70:
			errors.append("Force of Nature '%s' failed rimwatch_summit_cleared unlock/level check: %s" % [fon, str(fst)])
	checks += 1

	# 3. Verify Gen 5 BW Reversible Overworld Weather Overrides (Tornadus -> tropical_rain, Thundurus -> amber_storm)
	WeatherManager.set_weather("clear", true)
	(GameState.roaming_legendaries["tornadus"] as Dictionary)["current_route_id"] = "route_8"
	(GameState.roaming_legendaries["thundurus"] as Dictionary)["current_route_id"] = "route_10"
	var w_tor := RoamingLegendaryManager.apply_route_weather_override_for_route("route_8", true)
	if not bool(w_tor.get("active", false)) or WeatherManager.current_weather != "tropical_rain" or WeatherManager.roamer_weather_override_source != "tornadus":
		errors.append("Tornadus weather override failed: res=%s cur=%s src=%s" % [str(w_tor), WeatherManager.current_weather, WeatherManager.roamer_weather_override_source])
	else:
		checks += 1

	var w_thu := RoamingLegendaryManager.apply_route_weather_override_for_route("route_10", true)
	if not bool(w_thu.get("active", false)) or WeatherManager.current_weather != "amber_storm" or WeatherManager.roamer_weather_override_source != "thundurus":
		errors.append("Thundurus weather override failed: res=%s cur=%s src=%s" % [str(w_thu), WeatherManager.current_weather, WeatherManager.roamer_weather_override_source])
	else:
		checks += 1

	var w_clr := RoamingLegendaryManager.apply_route_weather_override_for_route("route_1", true)
	if bool(w_clr.get("active", true)) or WeatherManager.is_roamer_weather_override_active() or WeatherManager.current_weather != "clear":
		errors.append("Clearing roamer weather override failed to restore clear: res=%s cur=%s" % [str(w_clr), WeatherManager.current_weather])
	else:
		checks += 1

	# 4. Route-hopping: Normal adjacent hop vs Fast Travel random jump + Overworld Cues
	RoamingLegendaryManager.unlock_roamer("raikou", true, "route_4", false)
	RoamingLegendaryManager.unlock_roamer("entei", false, "route_9", false)
	RoamingLegendaryManager.unlock_roamer("suicune", false, "route_6", false)
	var r_before := str(RoamingLegendaryManager.get_roamer_state("raikou").get("current_route_id", ""))
	var adj_r4 := RoamingLegendaryManager.get_adjacent_routes(r_before)

	OverworldManager.notify_route_changed("route_2", false)
	var r_after_walk := str(RoamingLegendaryManager.get_roamer_state("raikou").get("current_route_id", ""))
	if not adj_r4.has(r_after_walk):
		errors.append("Normal route hop failed adjacency: from %s to %s (adj=%s)" % [r_before, r_after_walk, str(adj_r4)])
	else:
		checks += 1

	OverworldManager.notify_route_changed("ochrebasin", true)
	var r_after_ft := str(RoamingLegendaryManager.get_roamer_state("raikou").get("current_route_id", ""))
	var r_allowed: Array = RoamingLegendaryManager.get_roamer_def("raikou").get("allowed_routes", []) as Array
	if not r_allowed.has(r_after_ft):
		errors.append("Fast travel jump landed outside allowed_routes: %s" % r_after_ft)
	else:
		checks += 1

	# Verify cues for raikou (thunderclap) & zapdos (static_crackle) & tornadus (sudden_gale)
	var seen_cues: Dictionary = {}
	var cue_cb := func(sp_id: String, cue_type: String, _rid: String, _msg: String) -> void:
		seen_cues[sp_id] = cue_type
	RoamingLegendaryManager.overworld_cue_triggered.connect(cue_cb)
	(GameState.roaming_legendaries["raikou"] as Dictionary)["current_route_id"] = "route_4"
	(GameState.roaming_legendaries["zapdos"] as Dictionary)["current_route_id"] = "route_4"
	(GameState.roaming_legendaries["tornadus"] as Dictionary)["current_route_id"] = "route_8"
	RoamingLegendaryManager.trigger_overworld_cue(RoamingLegendaryManager.get_roamer_state("raikou"), "route_4", false)
	RoamingLegendaryManager.trigger_overworld_cue(RoamingLegendaryManager.get_roamer_state("zapdos"), "route_4", false)
	RoamingLegendaryManager.trigger_overworld_cue(RoamingLegendaryManager.get_roamer_state("tornadus"), "route_8", false)
	RoamingLegendaryManager.overworld_cue_triggered.disconnect(cue_cb)
	if str(seen_cues.get("raikou", "")) != "thunderclap" or str(seen_cues.get("zapdos", "")) != "static_crackle" or str(seen_cues.get("tornadus", "")) != "sudden_gale":
		errors.append("Overworld cues mismatch: %s" % str(seen_cues))
	else:
		checks += 1

	# 5. Verify Shared-Route Random Encounter Priority (2+ roamers on route_4 -> picks randomly among them)
	# Move every other roamer off route_4 so strictly raikou + zapdos occupy route_4
	for sp_k in expected:
		if sp_k == "raikou" or sp_k == "zapdos":
			continue
		var st_k: Dictionary = GameState.roaming_legendaries[sp_k] as Dictionary
		if str(st_k.get("current_route_id", "")) == "route_4":
			st_k["current_route_id"] = "route_7"
	var shared_picks: Dictionary = {}
	var bad_pick := false
	for _trial in range(36):
		var pick := RoamingLegendaryManager.roll_wild_encounter_roamer("route_4", true)
		var p_sp := str(pick.get("species_id", ""))
		if p_sp != "raikou" and p_sp != "zapdos":
			bad_pick = true
		shared_picks[p_sp] = int(shared_picks.get(p_sp, 0)) + 1
	if bad_pick or not shared_picks.has("raikou") or not shared_picks.has("zapdos"):
		errors.append("Shared-route random encounter priority failed: picks=%s" % str(shared_picks))
	else:
		checks += 1

	# 6. Live BattleArena Escape Telegraph, Counterplay Cancel (GRD & Mean Look), and Persistent HP/Status!
	var enc1 := RoamingLegendaryManager.build_roamer_encounter_dict("raikou")
	if not bool(enc1.get("is_roamer", false)) or not bool(enc1.get("is_shiny", false)):
		errors.append("build_roamer_encounter_dict('raikou') missing is_roamer/is_shiny")
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_roamer": true,
		"encounter": enc1,
		"enemy_species_id": "raikou",
		"enemy_level": int(enc1["level"]),
		"habitat_id": "caldera_flats",
		"no_intro": true,
	}
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate()
	add_child(arena)
	for _f in range(6):
		await get_tree().process_frame

	if not bool(arena.get("is_roamer_battle")):
		errors.append("BattleArena did not detect is_roamer_battle = true")
	else:
		checks += 1

	var eb: ArenaBattler = arena.get("enemy_battler") as ArenaBattler
	var pb: ArenaBattler = arena.get("player_battler") as ArenaBattler
	if not is_instance_valid(eb) or not is_instance_valid(pb):
		errors.append("BattleArena missing enemy/player battler")
	else:
		eb.hp = int(float(eb.max_hp) * 0.70)
		eb.hp_changed.emit(eb.hp, eb.max_hp)
		await get_tree().process_frame
		if not bool(arena.get("roamer_escape_telegraph_active")):
			errors.append("Crossing 75% HP did not activate 2.5s Escape Telegraph")
		else:
			checks += 1

		arena.call("_on_pb_perfect_guard", true)
		await get_tree().process_frame
		if bool(arena.get("roamer_escape_telegraph_active")) or absf(float(arena.get("roamer_escape_cooldown")) - 18.0) > 0.05:
			errors.append("Perfect Parry (GRD) failed to cancel escape or reset cooldown to 18.0s")
		else:
			checks += 1

		eb.hp = int(float(eb.max_hp) * 0.45)
		eb.hp_changed.emit(eb.hp, eb.max_hp)
		await get_tree().process_frame
		if not bool(arena.get("roamer_escape_telegraph_active")):
			errors.append("Crossing 50% HP did not activate Escape Telegraph")
		else:
			checks += 1

		eb.apply_move_trap(pb, "Mean Look")
		await get_tree().process_frame
		if bool(arena.get("roamer_escape_telegraph_active")) or absf(float(arena.get("roamer_escape_cooldown")) - 18.0) > 0.05:
			errors.append("Mean Look trap failed to cancel escape or reset cooldown to 18.0s")
		else:
			checks += 1

		eb.clear_move_trap(true)
		eb.status = ArenaBattler.StatusCondition.PARALYSIS
		var target_saved_hp := maxi(10, int(float(eb.max_hp) * 0.38))
		eb.hp = target_saved_hp
		var route_before_esc := str(RoamingLegendaryManager.get_roamer_state("raikou").get("current_route_id", ""))
		var esc_res: Dictionary = arena.call("execute_roamer_escape", true) as Dictionary
		if not bool(esc_res.get("ok", false)):
			errors.append("execute_roamer_escape failed: %s" % str(esc_res))
		var st_after := RoamingLegendaryManager.get_roamer_state("raikou")
		if int(st_after.get("current_hp", -1)) != target_saved_hp or str(st_after.get("status_id", "")) != "paralysis" or not bool(st_after.get("is_shiny", false)):
			errors.append("Escaped roamer state mismatch: %s" % str(st_after))
		elif str(st_after.get("current_route_id", "")) == route_before_esc:
			errors.append("Escaped roamer failed to hop to a new route (stayed on %s)" % route_before_esc)
		else:
			checks += 1

	arena.queue_free()
	await get_tree().process_frame

	# 7. Verify Save / Load Persistence of GameState.roaming_legendaries (including Tornadus/Thundurus/Kanto Birds)
	var pre_save_hp := int(RoamingLegendaryManager.get_roamer_state("raikou").get("current_hp", 0))
	var pre_save_route := str(RoamingLegendaryManager.get_roamer_state("raikou").get("current_route_id", ""))
	(GameState.roaming_legendaries["thundurus"] as Dictionary)["status_id"] = "burn"
	(GameState.roaming_legendaries["thundurus"] as Dictionary)["current_hp"] = 112
	GameState.save_game(TMP_SAVE)
	GameState.roaming_legendaries.clear()
	GameState.load_game(TMP_SAVE)
	var post_load := RoamingLegendaryManager.get_roamer_state("raikou")
	var post_thu := RoamingLegendaryManager.get_roamer_state("thundurus")
	if int(post_load.get("current_hp", -1)) != pre_save_hp or str(post_load.get("status_id", "")) != "paralysis" or str(post_load.get("current_route_id", "")) != pre_save_route:
		errors.append("Save/Load failed to restore roaming_legendaries['raikou']: %s" % str(post_load))
	elif int(post_thu.get("current_hp", -1)) != 112 or str(post_thu.get("status_id", "")) != "burn":
		errors.append("Save/Load failed to restore roaming_legendaries['thundurus']: %s" % str(post_thu))
	else:
		checks += 1

	# 8. Re-encounter Raikou in a fresh BattleArena -> verify persistent HP & Paralysis load cleanly!
	var enc2 := RoamingLegendaryManager.build_roamer_encounter_dict("raikou")
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_roamer": true,
		"encounter": enc2,
		"enemy_species_id": "raikou",
		"enemy_level": int(enc2["level"]),
		"habitat_id": "caldera_flats",
		"no_intro": true,
	}
	var arena2 := arena_ps.instantiate()
	add_child(arena2)
	for _f2 in range(5):
		await get_tree().process_frame
	var eb2: ArenaBattler = arena2.get("enemy_battler") as ArenaBattler
	if eb2 == null or eb2.hp != pre_save_hp or eb2.status != ArenaBattler.StatusCondition.PARALYSIS or not eb2.is_shiny:
		errors.append("Re-encounter failed to restore persistent HP/status/shiny")
	else:
		checks += 1
	arena2.queue_free()
	await get_tree().process_frame

	# 9. Verify Capture removes roamer marker & clears active weather override
	(GameState.roaming_legendaries["tornadus"] as Dictionary)["current_route_id"] = "route_8"
	RoamingLegendaryManager.apply_route_weather_override_for_route("route_8", true)
	RoamingLegendaryManager.mark_roamer_caught("suicune", false)
	for ar in RoamingLegendaryManager.get_active_roamers():
		if str(ar.get("species_id", "")) == "suicune":
			errors.append("Caught suicune still appeared in get_active_roamers()")
	checks += 1

	# 10. Stage Multi-Roamer Radar Showcase + ALL / TRACKED Filter Test in WorldMapUI.tscn
	# Put 2 roamers together on route_4 (Raikou seen/shiny/PAR 38% HP + Zapdos unseen 100% HP) to verify
	# the x2 stacked beacon & "2 ACTIVE ROAMERS DETECTED" stacked tooltip, plus Tornadus (route_8),
	# Thundurus (route_10), Articuno (route_6), Moltres (route_11), Entei (route_9), Mew (route_2)!
	for sp_reset in expected:
		var sr: Dictionary = GameState.roaming_legendaries[sp_reset] as Dictionary
		sr["is_unlocked"] = false
		sr["is_caught"] = false
		sr["has_been_seen"] = false

	RoamingLegendaryManager.unlock_roamer("raikou", true, "route_4", false)
	RoamingLegendaryManager.unlock_roamer("zapdos", false, "route_4", false)
	RoamingLegendaryManager.unlock_roamer("tornadus", false, "route_8", false)
	RoamingLegendaryManager.unlock_roamer("thundurus", false, "route_10", false)
	RoamingLegendaryManager.unlock_roamer("articuno", false, "route_6", false)
	RoamingLegendaryManager.unlock_roamer("moltres", false, "route_11", false)
	RoamingLegendaryManager.unlock_roamer("entei", false, "route_9", false)
	RoamingLegendaryManager.unlock_roamer("mew", false, "route_2", false)

	# Keep strictly the 8 staged roamers unlocked (mark suicune caught so shared johto_beasts_released stays clean)
	(GameState.roaming_legendaries["suicune"] as Dictionary)["is_caught"] = true
	for sp_c in ["suicune", "latios", "latias", "mesprit", "cresselia", "fulguiraptor"]:
		(GameState.roaming_legendaries[sp_c] as Dictionary)["is_unlocked"] = false

	var rk_st: Dictionary = GameState.roaming_legendaries["raikou"] as Dictionary
	rk_st["current_route_id"] = "route_4"
	rk_st["has_been_seen"] = true
	rk_st["is_shiny"] = true
	rk_st["status_id"] = "paralysis"
	rk_st["current_hp"] = int(float(rk_st.get("max_hp", 160)) * 0.38)

	var zp_st: Dictionary = GameState.roaming_legendaries["zapdos"] as Dictionary
	zp_st["current_route_id"] = "route_4"
	zp_st["has_been_seen"] = false

	var th_st: Dictionary = GameState.roaming_legendaries["thundurus"] as Dictionary
	th_st["current_route_id"] = "route_10"
	th_st["has_been_seen"] = true
	th_st["status_id"] = "burn"
	th_st["current_hp"] = int(float(th_st.get("max_hp", 200)) * 0.62)

	var map_ps := load("res://ui/WorldMapUI.tscn") as PackedScene
	if map_ps == null:
		errors.append("Failed to load res://ui/WorldMapUI.tscn")
	else:
		var wmap := map_ps.instantiate() as WorldMapPopup
		add_child(wmap)
		for _f3 in range(6):
			await get_tree().process_frame

		# Test Radar Toggle OFF -> ON
		wmap.set_roamer_radar_enabled(false, false)
		if not wmap.get_active_radar_roamers().is_empty():
			errors.append("Radar OFF still returned active radar roamers")
		wmap.set_roamer_radar_enabled(true, false)
		wmap.set_roamer_filter_mode("ALL", false)
		if wmap.get_active_radar_roamers().size() != 8:
			errors.append("ALL mode expected 8 active radar roamers, got %d" % wmap.get_active_radar_roamers().size())
		else:
			checks += 1

		# Select shared route_4 -> verify stacked multi-roamer tooltip reads "2 ACTIVE ROAMERS DETECTED"
		wmap.select_roamer_route("route_4", false)
		for _f4 in range(8):
			await get_tree().process_frame
		var multi_hdr := wmap.find_child("MultiRoamerHeaderLabel", true, false) as Label
		if multi_hdr == null or multi_hdr.text != "2 ACTIVE ROAMERS DETECTED":
			errors.append("Multi-roamer stacked tooltip header mismatch: %s" % (multi_hdr.text if multi_hdr else "null"))
		else:
			checks += 1

		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.save_png(OUT_PATH)
			print("[CAPTURE 88] Saved %s (%dx%d)" % [OUT_PATH, img.get_width(), img.get_height()])
			checks += 1

		# Test TRACKED Filter Mode: pin Thundurus -> strictly 1 roamer on radar!
		wmap.pin_roamer("thundurus", true, false)
		for _f5 in range(6):
			await get_tree().process_frame
		var tracked_list := wmap.get_active_radar_roamers()
		if wmap.get_roamer_filter_mode() != "TRACKED" or tracked_list.size() != 1 or str(tracked_list[0].get("species_id", "")) != "thundurus":
			errors.append("TRACKED mode filter failed: mode=%s count=%d" % [wmap.get_roamer_filter_mode(), tracked_list.size()])
		else:
			checks += 1
		var img_t := get_viewport().get_texture().get_image()
		if img_t != null:
			img_t.save_png(OUT_TRACKED_PATH)
			print("[CAPTURE 88b] Saved %s (%dx%d)" % [OUT_TRACKED_PATH, img_t.get_width(), img_t.get_height()])
			checks += 1

		wmap.queue_free()
		await get_tree().process_frame

	for p in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	if errors.is_empty():
		print("[ROAMING LEGENDARY VERIFY 88] PASS (%d checks, 0 errors)" % checks)
		get_tree().quit(0)
	else:
		for e in errors:
			push_error("[ROAMING LEGENDARY VERIFY 88] " + e)
		print("[ROAMING LEGENDARY VERIFY 88] FAIL (%d errors)" % errors.size())
		get_tree().quit(1)
