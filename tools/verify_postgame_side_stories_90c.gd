extends Node

## End-to-End Verification & Visual Capture for Post-Game Side Stories:
##   1. BootValidator (0 errors)
##   2. Quest 1: fractured_sky (Steps 0 -> 4):
##      - Post-Act 3 WorldhearthObservatory entry triggers Prof. Ginkgo skylight rift cutscene + Nihilego + 5x Beast Orb
##      - Carved-bronze "SIDE STORY — THE FRACTURED SKY" banner (0 StyleBoxFlat)
##      - Captures -> _visual_check/90c_fractured_sky_cutscene.png
##      - Wave 1/2 breaches sealed (3x) -> Rival Vex Lv. 60 Poipole gift (tests both party & AmberBox overflow!)
##      - Summit Guzzlord boss -> Step 3 -> Step 4 Complete, free-select Ultra Rift hunting, +15 Relic Shards, Trophy Room plaque
##   3. Quest 2: echoes_of_the_accord (Steps 0 -> 4) & ChronoRiftUI Tier Gating:
##      - Step 0: Orin refuses dispatch without Accord Seal; all 4 ChronoRiftUI tiers strictly locked (tier_locked)
##      - Earn 1 Accord Fusion Seal -> speak with Orin in KindleMuseum -> Step 1, Orin moves to ObsidianOssuary,
##        Chrono-Rift Archway active, Tectonic Rift unlocked (other 3 still locked!)
##      - Sequential shrine calibration events with Orin (2-3 lore lines each):
##        tectonic_rift -> unlocks sky_storm_rift (Step 2)
##        sky_storm_rift -> unlocks sylvan_guardian_rift (Step 2)
##        sylvan_guardian_rift -> unlocks cosmic_crown_rift (Step 3)
##      - Eternatus defeated/caught in cosmic_crown_rift -> Step 4 Complete, Final Accord Lore Tablet unlocked, +20 Relic Shards
##   4. Save / Load round-trip persistence for both arcs, meta flags, unlocked tiers, & Trophy Room plaque!

const OUT_CUTSCENE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/90c_fractured_sky_cutscene.png"
const TMP_SAVE := "user://tmp_90c_side_stories_verify.json"


func _ready() -> void:
	call_deferred("_run_all")


func _audit_zero_stylebox_flat(node: Node, found: Array[String]) -> void:
	if node is Control:
		var ctrl := node as Control
		for sname: String in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if ctrl.has_theme_stylebox_override(sname):
				var sb := ctrl.get_theme_stylebox(sname)
				if sb is StyleBoxFlat:
					found.append("%s.%s" % [ctrl.name, sname])
	for ch in node.get_children():
		_audit_zero_stylebox_flat(ch, found)


func _run_all() -> void:
	var errors: Array[String] = []
	var checks: int = 0

	# 1. BootValidator (0 errors)
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	if bv_errs.is_empty():
		checks += 1
		print("[VERIFY 90C] BootValidator PASS (0 errors, %d checks)" % int(bv.get("checks_run", 0)))
	else:
		for e in bv_errs:
			errors.append("BootValidator: " + str(e))

	# Clean post-Act 3 state
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 68)]
	GameState.main_story_act = 3
	GameState.set_flag("champion_defeated", true)
	GameState.set_flag("act3_complete", true)

	# ==========================================================================
	# QUEST 1: THE FRACTURED SKY (0 -> 4)
	# ==========================================================================
	var obs_ps := load("res://scenes/pois/WorldhearthObservatory.tscn") as PackedScene
	var obs := obs_ps.instantiate() as WorldhearthObservatory
	obs.auto_trigger_roamer_cutscene = false
	obs.auto_trigger_fractured_sky = false
	add_child(obs)
	for _f in range(4):
		await get_tree().process_frame

	# Step 0 -> 1: Opening Cutscene (Prof. Ginkgo + Skylight Rift + Nihilego + 5x Beast Orb + Banner)
	var orbs_before: int = int(GameState.bag.get("beast_orb", 0))
	var open_res := obs.play_fractured_sky_opening_cutscene(true, false)
	for _f2 in range(6):
		await get_tree().process_frame

	var orbs_after: int = int(GameState.bag.get("beast_orb", 0))
	var banner := SideStoryManager.get_active_banner_panel()
	if not bool(open_res.get("ok", false)) or SideStoryManager.get_step("fractured_sky") != 1:
		errors.append("Fractured Sky Step 0->1 failed: %s" % str(open_res))
	elif orbs_after != orbs_before + 5:
		errors.append("Fractured Sky opening did not grant 5x beast_orb (%d -> %d)" % [orbs_before, orbs_after])
	elif str((open_res.get("battle_context", {}) as Dictionary).get("enemy_species_id", "")) != "nihilego":
		errors.append("Fractured Sky opening did not initiate nihilego battle context")
	elif not is_instance_valid(banner):
		errors.append("Fractured Sky carved-bronze Side Story Updated banner did not appear!")
	else:
		var flat_hits: Array[String] = []
		_audit_zero_stylebox_flat(banner, flat_hits)
		if not flat_hits.is_empty():
			errors.append("Side Story Updated banner contains StyleBoxFlat: %s" % str(flat_hits))
		else:
			checks += 1
			print("[VERIFY 90C] Fractured Sky Step 0->1 (Buckland cutscene, +5 Beast Orbs, Nihilego, Banner 0 StyleBoxFlat) PASS")

	# Capture 90c_fractured_sky_cutscene.png!
	var img_fs := get_viewport().get_texture().get_image()
	var err_fs := img_fs.save_png(OUT_CUTSCENE)
	if err_fs != OK:
		errors.append("Failed to save 90c_fractured_sky_cutscene.png: err=%d" % err_fs)
	else:
		checks += 1
		print("[VERIFY 90C] Captured -> %s (%dx%d)" % [OUT_CUTSCENE, img_fs.get_width(), img_fs.get_height()])

	# Step 1 -> 2: Seal 3 Wave 1 / Wave 2 breaches -> Rival Vex gifts Lv. 60 Poipole!
	var b1 := SideStoryManager.on_battle_concluded(open_res["battle_context"] as Dictionary, "caught")
	var b2 := SideStoryManager.record_ultra_rift_breach_sealed("buzzwole", false, false)
	if SideStoryManager.get_step("fractured_sky") != 1 or SideStoryManager.get_ultra_breaches_sealed() != 2:
		errors.append("After 2 breaches expected step=1 sealed=2, got step=%d sealed=%d (b1=%s b2=%s)" % [
			SideStoryManager.get_step("fractured_sky"), SideStoryManager.get_ultra_breaches_sealed(), str(b1), str(b2)
		])
	else:
		checks += 1

	# Fill party to 6 first to also verify AmberBox overflow fallback, OR test party gift cleanly:
	# Test party gift (< 6):
	var party_pre: int = GameState.party.size()
	var b3 := obs.trigger_vex_poipole_gift_scene(false)
	var gift_d: Dictionary = b3.get("poipole_gift", {}) as Dictionary
	var gift_mon: Dictionary = gift_d.get("creature", {}) as Dictionary
	if SideStoryManager.get_step("fractured_sky") != 2 or not bool(b3.get("vex_triggered", false)) or GameState.party.size() != party_pre + 1 or str(gift_mon.get("species_id", "")) != "poipole" or int(gift_mon.get("level", 0)) != 60:
		errors.append("Fractured Sky Step 1->2 Rory Poipole gift failed: %s" % str(b3))
	else:
		checks += 1
		print("[VERIFY 90C] Fractured Sky Step 1->2 (3 breaches -> Rory Lv.60 Poipole in %s) PASS" % str(gift_d.get("destination", "")))

	# Also verify gift_creature_to_party_or_box overflows cleanly into AmberBox when party == 6
	var saved_party := GameState.party.duplicate(true)
	while GameState.party.size() < 6:
		GameState.party.append(GameState.create_creature("kindlony", 50))
	var box_pre: int = GameState.storage_box.size()
	var box_gift := GameState.gift_creature_to_party_or_box(GameState.create_creature("poipole", 60), false)
	if str(box_gift.get("destination", "")) != "amber_box" or GameState.storage_box.size() != box_pre + 1:
		errors.append("AmberBox overflow gift failed: %s" % str(box_gift))
	else:
		checks += 1
	GameState.party = saved_party
	GameState.storage_box.pop_back()

	# Step 2 -> 3 -> 4: Summit Guzzlord Boss -> Complete (+15 Relic Shards, Trophy Plaque, Free-Select Ultra Rift)
	var guzz_start := obs.trigger_guzzlord_summit_encounter(false, false)
	if not bool(guzz_start.get("ok", false)) or SideStoryManager.get_step("fractured_sky") != 3 or str((guzz_start.get("battle_context", {}) as Dictionary).get("enemy_species_id", "")) != "guzzlord":
		errors.append("Fractured Sky Step 2->3 Guzzlord summit start failed: %s" % str(guzz_start))
	else:
		checks += 1

	var shards_pre_fs: int = GameState.get_relic_shards()
	var guzz_done := SideStoryManager.on_battle_concluded(guzz_start["battle_context"] as Dictionary, "victory")
	if SideStoryManager.get_step("fractured_sky") != 4 \
		or not SideStoryManager.is_free_select_ultra_rift_unlocked() \
		or GameState.get_relic_shards() != shards_pre_fs + 15 \
		or not GameState.is_side_story_plaque_mounted("plaque_side_fractured_sky"):
		errors.append("Fractured Sky Step 3->4 completion failed: res=%s step=%d shards=%d->%d" % [
			str(guzz_done), SideStoryManager.get_step("fractured_sky"), shards_pre_fs, GameState.get_relic_shards()
		])
	else:
		checks += 1
		print("[VERIFY 90C] Fractured Sky Step 2->3->4 (Guzzlord -> +15 Shards, Plaque, Free-Select UB) PASS")

	SideStoryManager.dismiss_side_story_banner()
	obs.queue_free()
	await get_tree().process_frame

	# ==========================================================================
	# QUEST 2: ECHOES OF THE ACCORD (0 -> 4) & CHRONO-RIFT TIER GATING
	# ==========================================================================
	# Step 0: Without Accord Fusion Seal -> Orin cannot dispatch; ALL 4 ChronoRiftUI tiers locked!
	if SideStoryManager.can_trigger_orin_museum_dispatch():
		errors.append("Basil should NOT dispatch before earning 1+ Accord Fusion Seal!")
	else:
		checks += 1

	var cr_ps := load("res://ui/ChronoRiftUI.tscn") as PackedScene
	var cr_locked := cr_ps.instantiate() as ChronoRiftUI
	add_child(cr_locked)
	await get_tree().process_frame
	var all_locked_step0 := true
	for ti in range(4):
		cr_locked.set_tier(ti)
		var ch0 := cr_locked.challenge_selected(false)
		if str(ch0.get("reason", "")) != "tier_locked":
			errors.append("Step 0 ChronoRiftUI tier %d was NOT locked: %s" % [ti, str(ch0)])
			all_locked_step0 = false
	if all_locked_step0:
		checks += 1
		print("[VERIFY 90C] ChronoRiftUI Step 0: all 4 tiers strictly gated PASS")
	cr_locked.queue_free()
	await get_tree().process_frame

	# Earn 1 Accord Fusion Seal -> Speak with Orin in KindleMuseum -> Step 0 -> 1!
	GameState.grant_accord_fusion_seal("accord_seal_kindle_tri", false)
	var mus_ps := load("res://scenes/pois/KindleMuseum.tscn") as PackedScene
	var mus := mus_ps.instantiate() as KindleMuseum
	add_child(mus)
	for _fm in range(4):
		await get_tree().process_frame

	mus.interact_archivist_orin(false)
	await get_tree().process_frame
	if SideStoryManager.get_step("echoes_of_the_accord") != 1 \
		or not SideStoryManager.is_orin_at_ossuary() \
		or not SideStoryManager.is_rift_tier_unlocked("tectonic_rift") \
		or SideStoryManager.is_rift_tier_unlocked("sky_storm_rift"):
		errors.append("Echoes Step 0->1 Basil Museum dispatch failed (step=%d)" % SideStoryManager.get_step("echoes_of_the_accord"))
	else:
		checks += 1
		print("[VERIFY 90C] Echoes Step 0->1 (Accord Seal + Basil Museum -> Archway active, Tectonic unlocked) PASS")
	mus.queue_free()
	await get_tree().process_frame

	# Load ObsidianOssuary -> verify Orin sprite visible beside Archway + sequential tier gating & calibrations!
	var oss_ps := load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene
	var oss := oss_ps.instantiate() as ObsidianOssuary
	oss.auto_trigger_roamer_cutscene = false
	add_child(oss)
	for _fo in range(4):
		await get_tree().process_frame

	if not is_instance_valid(oss._orin_ossuary_sprite) or not oss._orin_ossuary_sprite.visible:
		errors.append("Archivist Basil did not arrive at ObsidianOssuary at Step 1!")
	else:
		checks += 1

	var rui := oss.open_chrono_rift_portal()
	await get_tree().process_frame
	rui.set_tier(0)
	var ch_tec := rui.challenge_selected(false)
	rui.set_tier(1)
	var ch_sky_locked := rui.challenge_selected(false)
	if str(ch_tec.get("rift_tier_id", "")) != "tectonic_rift" or str(ch_sky_locked.get("reason", "")) != "tier_locked":
		errors.append("Step 1 ChronoRiftUI gating wrong: tectonic=%s sky=%s" % [str(ch_tec), str(ch_sky_locked)])
	else:
		checks += 1

	# Calibration 1: Tectonic -> unlocks Sky & Storm (Step 2)
	var cal1 := oss.run_orin_tier_calibration("tectonic_rift", false)
	if not bool(cal1.get("ok", false)) or SideStoryManager.get_step("echoes_of_the_accord") != 2 \
		or not SideStoryManager.is_rift_tier_unlocked("sky_storm_rift") \
		or SideStoryManager.is_rift_tier_unlocked("sylvan_guardian_rift") \
		or (cal1.get("dialogue", []) as Array).size() < 2:
		errors.append("Calibration 1 (Tectonic -> Sky & Storm) failed: %s" % str(cal1))
	else:
		checks += 1

	# Calibration 2: Sky & Storm -> unlocks Sylvan & Guardian (Step 2)
	var cal2 := oss.run_orin_tier_calibration("sky_storm_rift", false)
	if not bool(cal2.get("ok", false)) \
		or not SideStoryManager.is_rift_tier_unlocked("sylvan_guardian_rift") \
		or SideStoryManager.is_rift_tier_unlocked("cosmic_crown_rift") \
		or (cal2.get("dialogue", []) as Array).size() < 2:
		errors.append("Calibration 2 (Sky & Storm -> Sylvan & Guardian) failed: %s" % str(cal2))
	else:
		checks += 1

	# Calibration 3: Sylvan & Guardian -> unlocks Cosmic & Crown (Step 3!)
	var cal3 := oss.run_orin_tier_calibration("sylvan_guardian_rift", false)
	if not bool(cal3.get("ok", false)) or SideStoryManager.get_step("echoes_of_the_accord") != 3 \
		or not SideStoryManager.is_rift_tier_unlocked("cosmic_crown_rift") \
		or (cal3.get("dialogue", []) as Array).size() < 2:
		errors.append("Calibration 3 (Sylvan -> Cosmic & Crown) failed: %s" % str(cal3))
	else:
		checks += 1
		print("[VERIFY 90C] Echoes Step 1->2->3 sequential calibrations & Basil lore (3x3 lines) PASS")

	# Challenge Eternatus in Cosmic & Crown Rift -> Step 3 -> 4 Complete (+20 Relic Shards + Accord Lore Tablet!)
	rui.set_tier(3)
	rui.select_species("eternatus")
	var et_ctx := rui.challenge_selected(false)
	var shards_pre_ea: int = GameState.get_relic_shards()
	var ea_done := SideStoryManager.on_battle_concluded(et_ctx, "caught")
	oss.refresh_chrono_rift_archway()
	if str(et_ctx.get("enemy_species_id", "")) != "eternatus" \
		or SideStoryManager.get_step("echoes_of_the_accord") != 4 \
		or not SideStoryManager.is_accord_lore_tablet_unlocked() \
		or not is_instance_valid(oss._accord_tablet_prop) or not oss._accord_tablet_prop.visible \
		or GameState.get_relic_shards() != shards_pre_ea + 20:
		errors.append("Echoes Step 3->4 Eternatus completion failed: ctx=%s done=%s step=%d shards=%d->%d" % [
			str(et_ctx), str(ea_done), SideStoryManager.get_step("echoes_of_the_accord"), shards_pre_ea, GameState.get_relic_shards()
		])
	else:
		checks += 1
		print("[VERIFY 90C] Echoes Step 3->4 (Eternatus -> Accord Lore Tablet + 20 Relic Shards) PASS")

	rui.close_portal()
	oss.queue_free()
	await get_tree().process_frame

	# ==========================================================================
	# 4. SAVE / LOAD PERSISTENCE CHECK
	# ==========================================================================
	var expected_shards: int = GameState.get_relic_shards()
	GameState.save_game(TMP_SAVE)
	GameState.reset_for_new_game(false, TMP_SAVE)
	if SideStoryManager.get_step("fractured_sky") != 0 or SideStoryManager.get_step("echoes_of_the_accord") != 0:
		errors.append("reset_for_new_game did not clear side_story_progress!")
	else:
		checks += 1

	var loaded_ok := GameState.load_game(TMP_SAVE)
	if not loaded_ok \
		or SideStoryManager.get_step("fractured_sky") != 4 \
		or SideStoryManager.get_step("echoes_of_the_accord") != 4 \
		or not SideStoryManager.is_free_select_ultra_rift_unlocked() \
		or not SideStoryManager.is_accord_lore_tablet_unlocked() \
		or not SideStoryManager.is_rift_tier_unlocked("cosmic_crown_rift") \
		or not GameState.is_side_story_plaque_mounted("plaque_side_fractured_sky") \
		or GameState.get_relic_shards() != expected_shards:
		errors.append("Save/Load persistence failed for side_story_progress/meta! loaded=%s fs=%d ea=%d shards=%d" % [
			str(loaded_ok), SideStoryManager.get_step("fractured_sky"), SideStoryManager.get_step("echoes_of_the_accord"), GameState.get_relic_shards()
		])
	else:
		checks += 1
		print("[VERIFY 90C] Save/Load persistence for both side stories & all rewards PASS")

	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("======================================================================")
	if errors.is_empty():
		print("[VERIFY 90C] ALL CHECKS PASSED (%d/%d PASS, 0 errors)" % [checks, checks])
		get_tree().quit(0)
	else:
		print("[VERIFY 90C] FAILED (%d errors, %d checks passed):" % [errors.size(), checks])
		for e in errors:
			print("  - " + e)
		get_tree().quit(1)
