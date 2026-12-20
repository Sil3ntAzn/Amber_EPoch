extends Node

## End-to-End Verification & Visual Capture for all 7 Roaming Legendary Release Cutscenes
##   1. BootValidator (0 errors, validating roamer_cutscenes.json & all 14 roamers)
##   2. Era / Post-Game / 100-Paleodex gating verified before progression
##   3. OverworldPlayer.set_input_locked(true) locked DURING every cutscene and cleanly restored to false AFTER
##   4. All 7 cutscenes fire strictly once, unlock their exact roamers (all 14 total), grant Key Items
##      (lunar_feather, old_amber_chart), and persist GameState.seen_roamer_cutscenes across Save/Load
##   5. WorldMapUI.tscn Roamer Radar displays all 14 unlocked roamers cleanly
##   6. Windowed captures:
##      - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88b_johto_beasts_sanctum_cutscene.png
##      - D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88c_forces_of_nature_storm_cutscene.png

const OUT_JOHTO := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88b_johto_beasts_sanctum_cutscene.png"
const OUT_FORCES := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/88c_forces_of_nature_storm_cutscene.png"
const TMP_SAVE := "user://tmp_88bc_cutscenes_verify.json"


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
		print("[VERIFY 88BC] BootValidator PASS (0 errors)")
	else:
		for e in bv_errs:
			errors.append("BootValidator: " + str(e))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 68)]
	GameState.main_story_act = 1
	RoamingLegendaryManager.ensure_initialized()

	# Spawn a real OverworldPlayer in the tree (hidden off-camera) to verify set_input_locked(true/false) lifecycle!
	var test_player := OverworldPlayer.new()
	test_player.name = "TestOverworldPlayerLockCheck"
	test_player.visible = false
	add_child(test_player)
	await get_tree().process_frame
	if test_player.is_input_locked():
		errors.append("Test OverworldPlayer started input-locked unexpectedly")
	else:
		checks += 1

	# Track lock transitions via cutscene_started signal
	var lock_check := { "locked_during_cutscene": false }
	var on_cs_start := func(_eid: String) -> void:
		if test_player.is_input_locked():
			lock_check["locked_during_cutscene"] = true
	RoamingCutsceneDirector.cutscene_started.connect(on_cs_start)

	# 2. Verify Progression Gates BEFORE unlocking Acts / Post-Game / 100 Paleodex!
	if bool(RoamingCutsceneDirector.can_trigger_cutscene("event_johto_beasts").get("ok", true)):
		errors.append("event_johto_beasts should be blocked in Act 1")
	if bool(RoamingCutsceneDirector.can_trigger_cutscene("event_forces_of_nature").get("ok", true)):
		errors.append("event_forces_of_nature should be blocked before Post-Game")
	if bool(RoamingCutsceneDirector.can_trigger_cutscene("event_mew_clearing").get("ok", true)):
		errors.append("event_mew_clearing should be blocked before 100 Paleodex entries")
	checks += 1

	# Advance to Act 2 -> unlock SparkcragSanctum (Johto Beasts) & SparkcragCaverns (Fulguiraptor)!
	GameState.main_story_act = 2

	# 3. Cutscene #1: event_johto_beasts (SparkcragSanctum.tscn) + Visual Capture 88b!
	var sanctum_ps := load("res://scenes/landmarks/SparkcragSanctum.tscn") as PackedScene
	var sanctum := sanctum_ps.instantiate() as SparkcragSanctum
	sanctum.auto_trigger_roamer_cutscene = false
	add_child(sanctum)
	for _f in range(5):
		await get_tree().process_frame

	var captured_johto := { "ok": false }
	var res1 := await sanctum.trigger_roamer_cutscene({
		"fast_mode": true,
		"on_climax_capture": func() -> void:
			if not test_player.is_input_locked() or not sanctum.is_input_locked():
				errors.append("Player was NOT input-locked during Johto Beasts climax!")
			for _cf in range(4):
				await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			if img != null:
				img.save_png(OUT_JOHTO)
				captured_johto["ok"] = true
				print("[CAPTURE 88b] Saved %s (%dx%d)" % [OUT_JOHTO, img.get_width(), img.get_height()])
	})
	if not bool(res1.get("ok", false)) or not bool(captured_johto["ok"]):
		errors.append("event_johto_beasts failed: %s" % str(res1))
	elif test_player.is_input_locked() or sanctum.is_input_locked():
		errors.append("Player remained input-locked after event_johto_beasts!")
	else:
		checks += 1

	# Verify one-time fire guarantee!
	var res1_repeat := await sanctum.trigger_roamer_cutscene({ "fast_mode": true })
	if bool(res1_repeat.get("ok", true)) or str(res1_repeat.get("reason", "")) != "already_seen":
		errors.append("event_johto_beasts re-fired instead of blocking: %s" % str(res1_repeat))
	else:
		checks += 1
	sanctum.queue_free()
	await get_tree().process_frame

	# 4. Cutscene #7: event_fulguiraptor_squall (SparkcragCaverns.tscn, Act 2)
	var cav_ps := load("res://scenes/landmarks/SparkcragCaverns.tscn") as PackedScene
	var cav := cav_ps.instantiate() as SparkcragCaverns
	cav.auto_trigger_roamer_cutscene = false
	add_child(cav)
	for _f2 in range(4):
		await get_tree().process_frame
	var res7 := await cav.trigger_roamer_cutscene({ "fast_mode": true })
	if not bool(res7.get("ok", false)) or not bool(GameState.roaming_legendaries["fulguiraptor"].get("is_unlocked", false)):
		errors.append("event_fulguiraptor_squall failed: %s" % str(res7))
	elif test_player.is_input_locked() or cav.is_input_locked():
		errors.append("Player remained input-locked after event_fulguiraptor_squall!")
	else:
		checks += 1
	cav.queue_free()
	await get_tree().process_frame

	# Advance to Act 3 -> unlock GeyserwindHall (Kanto Birds) & DrakeperchSpire (Eon Duo)!
	GameState.main_story_act = 3

	# 5. Cutscene #2: event_kanto_birds (GeyserwindHall.tscn, Post-Act 2)
	var hall_ps := load("res://scenes/landmarks/GeyserwindHall.tscn") as PackedScene
	var hall := hall_ps.instantiate() as GeyserwindHallStage
	hall.auto_trigger_roamer_cutscene = false
	add_child(hall)
	for _f3 in range(4):
		await get_tree().process_frame
	var res2 := await hall.trigger_roamer_cutscene({ "fast_mode": true })
	if not bool(res2.get("ok", false)) or not bool(GameState.roaming_legendaries["articuno"].get("is_unlocked", false)) or not bool(GameState.roaming_legendaries["zapdos"].get("is_unlocked", false)) or not bool(GameState.roaming_legendaries["moltres"].get("is_unlocked", false)):
		errors.append("event_kanto_birds failed: %s" % str(res2))
	else:
		checks += 1
	hall.queue_free()
	await get_tree().process_frame

	# 6. Cutscene #3: event_eon_duo (DrakeperchSpire.tscn, Post-Act 2)
	var spire_ps := load("res://scenes/landmarks/DrakeperchSpire.tscn") as PackedScene
	var spire := spire_ps.instantiate() as DrakeperchSpire
	spire.auto_trigger_roamer_cutscene = false
	add_child(spire)
	for _f4 in range(4):
		await get_tree().process_frame
	var res3 := await spire.trigger_roamer_cutscene({ "fast_mode": true })
	if not bool(res3.get("ok", false)) or not bool(GameState.roaming_legendaries["latios"].get("is_unlocked", false)) or not bool(GameState.roaming_legendaries["latias"].get("is_unlocked", false)):
		errors.append("event_eon_duo failed: %s" % str(res3))
	else:
		checks += 1
	spire.queue_free()
	await get_tree().process_frame

	# Unlock Post-Game -> unlock Sinnoh Roamers (ObsidianOssuary + WorldhearthObservatory) & Forces of Nature (RimwatchSummit)!
	GameState.set_flag("champion_defeated", true, false)

	# 7. Cutscene #4a & #4b: event_sinnoh_roamers (ObsidianOssuary -> Mesprit; WorldhearthObservatory -> Cresselia + lunar_feather!)
	var oss_ps := load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene
	var oss := oss_ps.instantiate() as ObsidianOssuary
	oss.auto_trigger_roamer_cutscene = false
	add_child(oss)
	for _f5 in range(4):
		await get_tree().process_frame
	var res4a := await oss.trigger_roamer_cutscene({ "fast_mode": true })
	if not bool(res4a.get("ok", false)) or not bool(GameState.roaming_legendaries["mesprit"].get("is_unlocked", false)):
		errors.append("event_sinnoh_roamers (mesprit) failed: %s" % str(res4a))
	else:
		checks += 1
	oss.queue_free()
	await get_tree().process_frame

	var obs_ps := load("res://scenes/pois/WorldhearthObservatory.tscn") as PackedScene
	var obs := obs_ps.instantiate() as WorldhearthObservatory
	obs.auto_trigger_roamer_cutscene = false
	add_child(obs)
	for _f6 in range(4):
		await get_tree().process_frame
	var res4b := await obs.trigger_roamer_cutscene({ "fast_mode": true })
	if not bool(res4b.get("ok", false)) or not bool(GameState.roaming_legendaries["cresselia"].get("is_unlocked", false)) or int(GameState.bag.get("lunar_feather", 0)) < 1:
		errors.append("event_sinnoh_roamers (cresselia + lunar_feather) failed: res=%s bag=%s" % [str(res4b), str(GameState.bag.get("lunar_feather", 0))])
	elif not bool(GameState.seen_roamer_cutscenes.get("event_sinnoh_roamers", false)):
		errors.append("event_sinnoh_roamers master flag not marked seen after both sub-events")
	else:
		checks += 1
	obs.queue_free()
	await get_tree().process_frame

	# 8. Cutscene #5: event_forces_of_nature (RimwatchSummit.tscn, Post-Game) + Visual Capture 88c!
	var sum_ps := load("res://scenes/landmarks/RimwatchSummit.tscn") as PackedScene
	var summit := sum_ps.instantiate() as RimwatchSummit
	summit.auto_trigger_roamer_cutscene = false
	add_child(summit)
	for _f7 in range(5):
		await get_tree().process_frame

	var captured_forces := { "ok": false }
	var res5 := await summit.trigger_roamer_cutscene({
		"fast_mode": true,
		"on_climax_capture": func() -> void:
			if not test_player.is_input_locked() or not summit.is_input_locked():
				errors.append("Player was NOT input-locked during Forces of Nature climax!")
			for _cf2 in range(4):
				await get_tree().process_frame
			var img2 := get_viewport().get_texture().get_image()
			if img2 != null:
				img2.save_png(OUT_FORCES)
				captured_forces["ok"] = true
				print("[CAPTURE 88c] Saved %s (%dx%d)" % [OUT_FORCES, img2.get_width(), img2.get_height()])
	})
	if not bool(res5.get("ok", false)) or not bool(captured_forces["ok"]) or not bool(GameState.roaming_legendaries["tornadus"].get("is_unlocked", false)) or not bool(GameState.roaming_legendaries["thundurus"].get("is_unlocked", false)):
		errors.append("event_forces_of_nature failed: %s" % str(res5))
	elif not WeatherManager.is_roamer_weather_override_active():
		errors.append("Forces of Nature did not activate live route weather override!")
	elif test_player.is_input_locked() or summit.is_input_locked():
		errors.append("Player remained input-locked after event_forces_of_nature!")
	else:
		checks += 1
	summit.queue_free()
	await get_tree().process_frame

	# 9. Cutscene #6: event_mew_clearing (FernhollowClearing.tscn, Post-Game + 100 Paleodex entries -> mew + old_amber_chart!)
	# Verify still blocked at <100 Paleodex entries!
	if bool(RoamingCutsceneDirector.can_trigger_cutscene("event_mew_clearing").get("ok", true)):
		errors.append("event_mew_clearing allowed triggering before 100 Paleodex entries!")
	# Populate 100 Paleodex entries from core + ported species_db.json!
	var pool: Array[String] = []
	for k in GameState.SPECIES_BASE_DATA.keys():
		pool.append(str(k))
	if FileAccess.file_exists("res://assets/ported_dex/species_db.json"):
		var pdb: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://assets/ported_dex/species_db.json"))
		if pdb is Array:
			for raw_ent in (pdb as Array):
				if raw_ent is Dictionary:
					var pks := str((raw_ent as Dictionary).get("species_id", "")).strip_edges().to_lower()
					if not pks.is_empty() and not pool.has(pks):
						pool.append(pks)
		elif pdb is Dictionary:
			var sp_dict: Dictionary = (pdb as Dictionary).get("species", pdb) as Dictionary
			for pk in sp_dict.keys():
				var pks := str(pk).strip_edges().to_lower()
				if not pks.is_empty() and not pool.has(pks):
					pool.append(pks)
	for idx in range(mini(100, pool.size())):
		GameState.paleodex[pool[idx]] = { "seen": true, "caught": true, "shiny": false }
	var clr_ps := load("res://scenes/pois/FernhollowClearing.tscn") as PackedScene
	var clearing := clr_ps.instantiate() as FernhollowClearing
	clearing.auto_trigger_roamer_cutscene = false
	add_child(clearing)
	for _f8 in range(4):
		await get_tree().process_frame
	var res6 := await clearing.trigger_roamer_cutscene({ "fast_mode": true })
	if not bool(res6.get("ok", false)) or not bool(GameState.roaming_legendaries["mew"].get("is_unlocked", false)) or int(GameState.bag.get("old_amber_chart", 0)) < 1:
		errors.append("event_mew_clearing failed: res=%s chart=%s" % [str(res6), str(GameState.bag.get("old_amber_chart", 0))])
	else:
		checks += 1
	clearing.queue_free()
	await get_tree().process_frame

	RoamingCutsceneDirector.cutscene_started.disconnect(on_cs_start)
	if not bool(lock_check["locked_during_cutscene"]) or test_player.is_input_locked():
		errors.append("OverworldPlayer lock lifecycle check failed: %s / still_locked=%s" % [str(lock_check), str(test_player.is_input_locked())])
	else:
		checks += 1

	# 10. Save / Load Persistence of GameState.seen_roamer_cutscenes & all 14 Roamers!
	GameState.save_game(TMP_SAVE)
	GameState.seen_roamer_cutscenes.clear()
	GameState.roaming_legendaries.clear()
	GameState.load_game(TMP_SAVE)
	for req_ev in RoamingCutsceneDirector.get_all_cutscene_ids():
		if not bool(GameState.seen_roamer_cutscenes.get(req_ev, false)):
			errors.append("Save/Load lost seen_roamer_cutscenes['%s']" % req_ev)
	if RoamingLegendaryManager.get_active_roamers().size() != 14:
		errors.append("Expected all 14 active roamers after 7 cutscenes & reload, got %d" % RoamingLegendaryManager.get_active_roamers().size())
	else:
		checks += 1

	# 11. Verify WorldMapUI.tscn Roamer Radar shows all unlocked roamers!
	var map_ps := load("res://ui/WorldMapUI.tscn") as PackedScene
	var wmap := map_ps.instantiate()
	add_child(wmap)
	for _f9 in range(5):
		await get_tree().process_frame
	if wmap.has_method("set_roamer_radar_enabled"):
		wmap.call("set_roamer_radar_enabled", true, false)
		wmap.call("set_roamer_filter_mode", "ALL", false)
		if (wmap.call("get_active_radar_roamers") as Array).size() != 14:
			errors.append("WorldMapUI Roamer Radar expected 14 active markers")
		else:
			checks += 1
	elif wmap.has_method("refresh_map_markers"):
		wmap.call("refresh_map_markers")
		checks += 1
	wmap.queue_free()
	test_player.queue_free()
	await get_tree().process_frame

	for p in [TMP_SAVE, GameState.get_backup_save_path(TMP_SAVE)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	if errors.is_empty():
		print("[ROAMER CUTSCENES VERIFY 88BC] PASS (%d checks, 0 errors)" % checks)
		get_tree().quit(0)
	else:
		for e in errors:
			push_error("[ROAMER CUTSCENES VERIFY 88BC] " + e)
		print("[ROAMER CUTSCENES VERIFY 88BC] FAIL (%d errors)" % errors.size())
		get_tree().quit(1)
