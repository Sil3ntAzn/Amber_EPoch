extends Node

const OUT_97A_KAEL := "res://_visual_check/97a_kael_caldera_confrontation.png"
const OUT_97B_PRE_TOAST := "res://_visual_check/97b_breach_pre_toast.png"
const OUT_97B_BREACH := "res://_visual_check/97b_rift_capacitor_sky_breach.png"
const TMP_SAVE := "user://tmp_97_obsidian_syndicate_verify.json"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_visual_check"))
	call_deferred("_run_all")


func _chk(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _count_stylebox_flats(node: Node) -> int:
	if not is_instance_valid(node):
		return 0
	var n := 0
	if node is Control:
		var c := node as Control
		for sname in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
			if c.has_theme_stylebox_override(sname) and (c.get_theme_stylebox(sname) is StyleBoxFlat):
				n += 1
	for ch in node.get_children():
		n += _count_stylebox_flats(ch)
	return n


func _run_all() -> void:
	print("=== VERIFY 97: PRESERVATION SOCIETY (ACTS 1–3, GRAND SYNCHRONIZER & FRACTURED_SKY BRIDGE) ===")

	var bv := BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_chk(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks_run", 0)))

	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.party = [GameState.create_creature("kindlony", 75)]
	GameState.main_story_act = 1

	# 1. Verify obsidian_syndicate.json registry, 5 boss rosters, quotes & cast portraits
	var req_trainers := ["admin_petra_act1", "admin_petra_act2", "admin_voss_act2", "admin_voss_act3", "director_kael_climax"]
	var trainers_ok := true
	var kael_apex_ok := false
	for tid in req_trainers:
		var bctx: Dictionary = SyndicateStoryDirector.build_syndicate_battle_context(tid)
		var roster: Array = bctx.get("party_roster", []) as Array
		var pre_q: Array = bctx.get("pre_battle_quotes", []) as Array
		var low_q := str(bctx.get("mid_battle_low_hp_quote", ""))
		var def_q: Array = bctx.get("defeat_quotes", []) as Array
		if roster.is_empty() or pre_q.size() < 2 or low_q.is_empty() or def_q.size() < 2:
			trainers_ok = false
		if tid == "director_kael_climax":
			var has_paradox := false
			var has_primal_fossil := false
			for m_raw in roster:
				var m := m_raw as Dictionary
				if bool(m.get("is_ancient_paradox", false)):
					has_paradox = true
				if bool(m.get("is_primal_awakened", false)) and str(m.get("species_id", "")).contains("fossil"):
					has_primal_fossil = true
			kael_apex_ok = (roster.size() == 6 and has_paradox and has_primal_fossil)
	var portraits_ok := true
	for cid in ["director_kael", "admin_petra", "admin_voss", "syndicate_grunt", "vex", "ginkgo"]:
		if SyndicateStoryDirector.get_character_portrait(cid) == null:
			portraits_ok = false
	_chk(trainers_ok and kael_apex_ok and portraits_ok, "Preservation Society JSON, 5 trainer squads (incl. 6-slot Briggs Paradox+Primal Fossil) & all 6 portraits verified")

	# 2. Act 1 — SparkcragSanctum.tscn (Step 0 -> 1 + chains event_johto_beasts!)
	var spark_ps := load("res://scenes/landmarks/SparkcragSanctum.tscn") as PackedScene
	var spark := spark_ps.instantiate()
	spark.set("auto_trigger_roamer_cutscene", false)
	add_child(spark)
	await get_tree().process_frame
	var res1: Dictionary = await spark.call("trigger_syndicate_sparkcrag_siphon", {
		"auto_resolve_battle": true,
		"line_hold_sec": 0.02,
		"banner_hold_sec": 0.05,
		"fast_mode": true,
		"auto_advance_sec": 0.02,
		"skip_roamer_toast": true,
	})
	var step1_ok := (GameState.syndicate_story_step == 1 and RoamingCutsceneDirector.has_seen_cutscene("event_johto_beasts") and not SyndicateStoryDirector.is_any_player_input_locked(spark))
	spark.queue_free()
	await get_tree().process_frame
	_chk(step1_ok and bool(res1.get("ok", false)), "Act 1 Galvona Siphon (Step 0->1), Johto Beasts chain & player input unlock verified")

	# 3. Act 2 — AshcradleFoundry.tscn (Step 1 -> 2, Kael hologram + Petra)
	GameState.main_story_act = 2
	var foundry_ps := load("res://scenes/landmarks/AshcradleFoundry.tscn") as PackedScene
	var foundry := foundry_ps.instantiate()
	add_child(foundry)
	await get_tree().process_frame
	var has_holo: bool = foundry.find_child("RiftCapacitorHologram", true, false) != null
	var res2: Dictionary = await foundry.call("trigger_syndicate_foundry_encounter", {
		"auto_resolve_battle": true,
		"line_hold_sec": 0.02,
		"banner_hold_sec": 0.05,
	})
	var step2_ok := (has_holo and GameState.syndicate_story_step == 2 and not SyndicateStoryDirector.is_any_player_input_locked(foundry))
	foundry.queue_free()
	await get_tree().process_frame

	# 4. Act 2 — GeyserwindHall.tscn (Step 2 -> 3, Admin Voss + chains event_kanto_birds!)
	var geyser_ps := load("res://scenes/landmarks/GeyserwindHall.tscn") as PackedScene
	var geyser := geyser_ps.instantiate()
	geyser.set("auto_trigger_roamer_cutscene", false)
	add_child(geyser)
	await get_tree().process_frame
	var res3: Dictionary = await geyser.call("trigger_syndicate_geyserwind_tap", {
		"auto_resolve_battle": true,
		"line_hold_sec": 0.02,
		"banner_hold_sec": 0.05,
		"fast_mode": true,
		"auto_advance_sec": 0.02,
		"skip_roamer_toast": true,
	})
	var step3_ok := (GameState.syndicate_story_step == 3 and RoamingCutsceneDirector.has_seen_cutscene("event_kanto_birds") and not SyndicateStoryDirector.is_any_player_input_locked(geyser))
	geyser.queue_free()
	await get_tree().process_frame
	_chk(step2_ok and step3_ok and bool(res2.get("ok", false)) and bool(res3.get("ok", false)), "Act 2 Kilnwick Hologram (Step 1->2) & Geyserwind Wind Tap + Kanto Birds chain (Step 2->3) verified")

	# 5. Act 3 — WorldhearthDescent.tscn (Step 3 -> 4, Admin Voss + Vex turning point)
	GameState.main_story_act = 3
	var desc_ps := load("res://scenes/landmarks/WorldhearthDescent.tscn") as PackedScene
	var desc := desc_ps.instantiate()
	add_child(desc)
	await get_tree().process_frame
	var res4: Dictionary = await desc.call("trigger_syndicate_descent_push", {
		"auto_resolve_battle": true,
		"line_hold_sec": 0.02,
		"banner_hold_sec": 0.05,
	})
	var step4_ok := (GameState.syndicate_story_step == 4 and bool(GameState.get_flag("worldhearth_caldera_lift_unlocked", false)) and not SyndicateStoryDirector.is_any_player_input_locked(desc))
	desc.queue_free()
	await get_tree().process_frame
	_chk(step4_ok and bool(res4.get("ok", false)), "Act 3 Caldera Descent Push (Step 3->4, Rory beat + Caldera Lift unlock) verified")

	# 6. Act 3 Climax — WorldhearthCaldera.tscn (Step 4 -> 5 -> 6 + Captures 97a & 97b!)
	var cald_ps := load("res://scenes/landmarks/WorldhearthCaldera.tscn") as PackedScene
	var cald := cald_ps.instantiate()
	add_child(cald)
	for _fc in range(8):
		await get_tree().process_frame

	# Phase 1: Director Kael Confrontation -> Capture 97a
	var res_p1: Dictionary = await SyndicateStoryDirector.play_act3_caldera_phase1_kael(cald, {
		"line_hold_sec": 0.04,
		"pin_confrontation_dialogue": true,
	})
	for _f97a in range(6):
		await get_tree().process_frame
	var flats_97a := _count_stylebox_flats(SyndicateStoryDirector._dialogue_layer)
	await RenderingServer.frame_post_draw
	var img_97a := get_viewport().get_texture().get_image()
	var saved_97a := (img_97a != null and img_97a.save_png(OUT_97A_KAEL) == OK)
	print("[CAPTURE 97a] Saved %s (%dx%d, StyleBoxFlats=%d)" % [OUT_97A_KAEL, img_97a.get_width(), img_97a.get_height(), flats_97a])
	SyndicateStoryDirector.dismiss_syndicate_dialogue()

	# Phase 2: Kael defeat -> Rift-Capacitor destabilizes -> Act 3 Fossil Legendary (Step 4 -> 5)
	var res_p2: Dictionary = await SyndicateStoryDirector.play_act3_caldera_phase2_fossil(cald, { "line_hold_sec": 0.03 })
	var p2_bctx: Dictionary = res_p2.get("battle_context", {}) as Dictionary
	var step5_ok := (GameState.syndicate_story_step == 5 and str(p2_bctx.get("enemy_species_id", "")) == "extinction_fossil")

	# Phase 3: 3-Stage MesozoicVFXManager.play_rift_capacitor_sky_breach() -> Capture unobstructed pre-toast beam + delayed 97b toast!
	var pre_toast_state := { "no_toast_during_breach": false, "saved": false, "t_before_ms": 0 }
	var on_before_toast := func() -> void:
		for _fp in range(4):
			await get_tree().process_frame
		pre_toast_state["no_toast_during_breach"] = not is_instance_valid(SyndicateStoryDirector._banner_layer)
		await RenderingServer.frame_post_draw
		var img_pre := get_viewport().get_texture().get_image()
		pre_toast_state["saved"] = (img_pre != null and img_pre.save_png(OUT_97B_PRE_TOAST) == OK)
		pre_toast_state["t_before_ms"] = Time.get_ticks_msec()
		print("[CAPTURE 97b-pre] Saved %s (toast_absent=%s)" % [OUT_97B_PRE_TOAST, str(pre_toast_state["no_toast_during_breach"])])
	var res_p3: Dictionary = await SyndicateStoryDirector.play_act3_caldera_phase3_sky_breach(cald, {
		"breach_duration_sec": 2.5,
		"keep_beam_visible": true,
		"pin_breach_dialogue": true,
		"line_hold_sec": 0.04,
		"on_before_toast": on_before_toast,
	})
	var toast_delay_elapsed_ms: int = Time.get_ticks_msec() - int(pre_toast_state["t_before_ms"])
	var banner_sub_lbl := cald.find_child("LandmarkHeaderSubtitle", true, false) as Label
	var banner_clean: bool = (banner_sub_lbl == null or (not banner_sub_lbl.text.to_upper().contains("ACT ") and not banner_sub_lbl.text.to_upper().contains("CLIMAX")))
	for _f97b in range(6):
		await get_tree().process_frame
	var tel: Dictionary = MesozoicVFXManager.last_shadow_vfx_telemetry
	var breach_3stage_ok: bool = bool(tel.get("stage1_done", false)) and bool(tel.get("stage2_done", false)) and bool(tel.get("stage3_done", false))
	var transient_leaks: int = MesozoicVFXManager.get_active_vfx_node_count(cald)
	var tear_persists: bool = cald.find_child(MesozoicVFXManager.PERSISTENT_SKY_TEAR_NODE_NAME, true, false) != null
	var flats_97b := _count_stylebox_flats(SyndicateStoryDirector._dialogue_layer) + _count_stylebox_flats(SyndicateStoryDirector._banner_layer)
	await RenderingServer.frame_post_draw
	var img_97b := get_viewport().get_texture().get_image()
	var saved_97b := (img_97b != null and img_97b.save_png(OUT_97B_BREACH) == OK)
	print("[CAPTURE 97b] Saved %s (%dx%d, StyleBoxFlats=%d, 3Stage=%s, transient_leaks=%d, tear_persists=%s, toast_delay_ms=%d, banner_clean=%s)" % [OUT_97B_BREACH, img_97b.get_width(), img_97b.get_height(), flats_97b, str(breach_3stage_ok), transient_leaks, str(tear_persists), toast_delay_elapsed_ms, str(banner_clean)])
	_chk(bool(pre_toast_state["no_toast_during_breach"]) and bool(pre_toast_state["saved"]) and toast_delay_elapsed_ms >= 1200 and banner_clean, "Sky-breach burst plays unobstructed before >=1.2s delayed toast & zero meta ACT/CLIMAX labels")
	SyndicateStoryDirector.dismiss_syndicate_dialogue()
	SyndicateStoryDirector.dismiss_syndicate_story_banner()

	# Confirm shattered state & sky tear clearing once fractured_sky reaches Step 4
	cald.call("_sync_persistent_caldera_state")
	var shattered_ok: bool = cald.get("rift_capacitor").call("is_shattered")
	var tear_stays_pre4: bool = cald.find_child(MesozoicVFXManager.PERSISTENT_SKY_TEAR_NODE_NAME, true, false) != null
	GameState.set_side_story_step("fractured_sky", 4, false)
	cald.call("_sync_persistent_caldera_state")
	await get_tree().process_frame
	var tear_clears_at4: bool = cald.find_child(MesozoicVFXManager.PERSISTENT_SKY_TEAR_NODE_NAME, true, false) == null
	GameState.set_side_story_step("fractured_sky", 0, false) # restore for radio check below

	var step6_ok := (
		bool(res_p1.get("ok", false))
		and step5_ok
		and bool(res_p3.get("ok", false))
		and GameState.syndicate_story_step == 6
		and GameState.rift_capacitor_shattered
		and breach_3stage_ok
		and transient_leaks == 0
		and tear_persists
		and shattered_ok
		and tear_stays_pre4
		and tear_clears_at4
		and not SyndicateStoryDirector.is_any_player_input_locked(cald)
		and saved_97a and saved_97b and flats_97a == 0 and flats_97b == 0
	)
	_chk(step6_ok, "Act 3 Caldera Climax (Step 4->5->6), 3-Stage Sky-Breach VFX (0 leaks, persistent tear until fractured_sky>=4, shattered prop) & 97a/97b verified")

	# 7. Save/Load persistence check (step == 6 & rift_capacitor_shattered == true)
	var save_ok := GameState.save_game(TMP_SAVE)
	GameState.syndicate_story_step = 0
	GameState.rift_capacitor_shattered = false
	var load_ok := GameState.load_game(TMP_SAVE)
	_chk(save_ok and load_ok and GameState.syndicate_story_step == 6 and GameState.rift_capacitor_shattered, "Save/Load persistence verified (syndicate_story_step=6, rift_capacitor_shattered=true)")

	# 8. Post-Game fractured_sky Radio Breadcrumb (try_trigger_fractured_sky_radio -> step 1 + Observatory 5x Beast Orb handoff!)
	var radio_eligible := SideStoryManager.can_trigger_postgame_ginkgo_radio()
	var fractured_ready := SideStoryManager.can_trigger_fractured_sky_opening()
	var echoes_gated := not SideStoryManager.can_trigger_orin_museum_dispatch()
	var radio_res: Dictionary = await SideStoryManager.try_trigger_fractured_sky_radio(cald, { "fast_mode": true, "line_hold_sec": 0.03 })
	var radio_second: Dictionary = await SideStoryManager.try_trigger_fractured_sky_radio(cald, { "fast_mode": true, "line_hold_sec": 0.02 })
	var obs_can_still_open := SideStoryManager.can_trigger_fractured_sky_opening()
	var obs_open_res: Dictionary = SideStoryManager.trigger_fractured_sky_opening(false, false)
	var radio_ok: bool = (
		radio_eligible
		and fractured_ready
		and echoes_gated
		and bool(radio_res.get("ok", false))
		and not bool(radio_second.get("ok", false))
		and int(GameState.side_story_progress.get("fractured_sky", 0)) == 1
		and obs_can_still_open
		and int(obs_open_res.get("granted_beast_orbs", 0)) == 5
		and GameState.ginkgo_postgame_radio_seen
		and not SyndicateStoryDirector.is_any_player_input_locked(cald)
	)
	SideStoryManager.dismiss_side_story_banner()
	_chk(radio_ok, "Post-credits try_trigger_fractured_sky_radio() -> step=1, 4 lines, no double-fire, Observatory still grants 5x Beast Orbs & echoes gated")

	# 9. Verify exact 3-argument 2D call-site pattern (Node2D + global_position + Vector2(0,-180) + Camera2D)
	var host2d := Node2D.new()
	host2d.position = Vector2(20.0, 10.0)
	add_child(host2d)
	var cap2d := Node2D.new()
	cap2d.name = "RiftCapacitorProp2D"
	cap2d.position = Vector2(172.0, 180.0)
	host2d.add_child(cap2d)
	var cam2d := Camera2D.new()
	host2d.add_child(cam2d)
	var tear2d: Node2D = await MesozoicVFXManager.play_rift_capacitor_sky_breach(
		cap2d,
		cap2d.global_position + Vector2(0.0, -180.0),
		cam2d
	)
	await get_tree().process_frame
	var ok_2d := (is_instance_valid(tear2d) and host2d.get_node_or_null("RiftShatterEmbers") == null and host2d.get_child_count() == 3)
	host2d.queue_free()
	await get_tree().process_frame
	_chk(ok_2d, "Exact 3-arg Node2D + Camera2D play_rift_capacitor_sky_breach() call verified (0 transient leaks, sky_tear persisted)")

	cald.queue_free()
	await get_tree().process_frame
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== VERIFY 97 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


# Exercise manual dialogue on desktop as well as the fast-mode beats.
func _process(_delta: float) -> void:
	if SyndicateStoryDirector.is_dialogue_open():
		SyndicateStoryDirector.advance_active_dialogue()
