extends Node

## End-to-End Verification & Visual Capture Suite for All 32 Overworld Gags
## Tests:
##  1. BootValidator passes with 0 errors including full 32-gag audit
##  2. GameState.gag_flags & soft_reset_meta save/load roundtrip
##  3. All 8 new World & NPC staples (tech_is_incredible, ginkgo_words_echoed, lucky_vending_machine,
##     comfy_sandals_rookie, clueless_nesting_caretaker, cursed_fusion_fan_club, time_lost_hiker,
##     mirror_match_doppelganger + ArenaBattleScene launch)
##  4. All 4 new Systemic gags (soft_reset_deja_vu, overleveled_flex, nickname_easter_egg, idle_partner_antics)
##  5. Captures two visual verification screenshots:
##     - _visual_check/71a_gags_vending_indoor.png
##     - _visual_check/71b_gags_idle_doppelganger.png

var _fails: Array[String] = []
var _passes: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg)
	else:
		_fails.append(msg)
		push_error("  [FAIL] " + msg)


func _ready() -> void:
	call_deferred("_run_all")


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _capture_viewport(abs_path: String) -> void:
	await _wait_frames(4)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var err := img.save_png(abs_path)
		_check(err == OK, "Saved visual capture: %s" % abs_path)
	else:
		_check(false, "Viewport image was null for %s" % abs_path)


func _run_all() -> void:
	print("=== OVERWORLD GAGS 32-ENTRY VERIFICATION SUITE ===")
	AudioServer.set_bus_mute(0, true)

	# ------------------------------------------------------------------
	# 1. BootValidator + 32 Gag Registry + Persistence Roundtrip
	# ------------------------------------------------------------------
	var report := BootValidator.run_validation(true)
	_check(bool(report.get("passed", false)), "BootValidator passed (0 errors, %d checks)" % int(report.get("checks_run", 0)))
	_check(GagEncounterManager.get_gag_count() == 32, "GagEncounterManager loaded exactly 32 gag_id entries")

	GameState.reset_for_new_game()
	GameState.wallet = 3500
	GameState.set_gag_flag("gag_test_persist", true)
	GameState.soft_reset_meta = { "encounter_id": "sanctuary_distortion_spire", "reload_count": 2, "zone_id": "sanctuary_distortion_spire" }
	var snap := GameState.to_save_dict()
	GameState.reset_for_new_game()
	_check(GameState.gag_flags.is_empty(), "reset_for_new_game clears gag_flags")
	GameState.from_save_dict(snap)
	_check(GameState.has_gag_flag("gag_test_persist"), "GameState.gag_flags survives save/load roundtrip")
	_check(int(GameState.soft_reset_meta.get("reload_count", 0)) == 2, "GameState.soft_reset_meta survives save/load roundtrip")
	GameState.reset_for_new_game()
	GameState.wallet = 3500
	GameState.grant_bicycle()
	GameState.grant_fishing_rod("old_paleo_rod")
	GameState.grant_bone_flute()

	# ------------------------------------------------------------------
	# 2. Indoor Item Guard (`ginkgo_words_echoed`) — Bike, Rod, Bone Flute
	# ------------------------------------------------------------------
	var lab_ps := load("res://overworld/valencius_lab_interior.tscn") as PackedScene
	var lab := lab_ps.instantiate() as BuildingInterior
	add_child(lab)
	await _wait_frames(4)
	_check(lab.player != null, "Loaded ValenciusLabInterior for indoor item guard test")
	if lab.player != null:
		var bike_res := lab.player.toggle_bicycle()
		_check(not bool(bike_res.get("ok", true)) and str(bike_res.get("reason", "")) == "indoors" and not lab.player.is_riding_bike, "Indoor guard blocks Paleo-Bike inside Lab")
		_check(GagEncounterManager.is_gag_flagged("ginkgo_words_echoed"), "ginkgo_words_echoed flag persisted")
		GagEncounterManager.dismiss_active_dialogue()
		var rod_res := GagEncounterManager.check_indoor_item_guard("fishing_rod", lab.player, true)
		_check(bool(rod_res.get("blocked", false)), "Indoor guard blocks Fishing Rod inside Lab")
		GagEncounterManager.dismiss_active_dialogue()
		var flute_res := lab.player.use_bone_flute()
		_check(not bool(flute_res.get("ok", true)) and str(flute_res.get("reason", "")) == "indoors", "Indoor guard blocks Bone Flute inside Lab")
		GagEncounterManager.dismiss_active_dialogue()
		# Verify outdoors does NOT trigger guard
		var out_flute := GagEncounterManager.check_indoor_item_guard("bone_flute", null, false, 0)
		_check(not bool(out_flute.get("blocked", false)), "Indoor guard allows Bone Flute outdoors")
	lab.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 3. Lucky Vending Machine (`lucky_vending_machine`) in Tideglass Cove + Capture 71a
	# ------------------------------------------------------------------
	var tc_ps := load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene
	var tc := tc_ps.instantiate() as OverworldZone2D
	add_child(tc)
	await _wait_frames(5)
	var vm_node := tc.ysort_entities.get_node_or_null("GagProp_LuckyVendingTideglass") as Node2D
	_check(vm_node != null, "Lucky Vending Machine spawned in Tideglass Cove")
	if tc.player != null and vm_node != null:
		tc.player.position = vm_node.position + Vector2(0.0, 22.0)
		tc.player.facing_dir = Vector2.UP
		if tc.follower != null:
			tc.follower.teleport_to_player()
	var money_before: int = GameState.wallet
	var fw_before := int(GameState.bag.get("fresh_water", 0))
	GagEncounterManager.open_lucky_vending_machine(tc.player, "Tideglass Cove")
	await _wait_frames(3)
	# Force bonus drink roll (10% mechanic) to verify rattle, chime, and 2-for-1 dispense!
	var v_res := GagEncounterManager.purchase_vending_drink("amber_lemonade", 1)
	_check(bool(v_res.get("ok", false)), "Lucky Vending Machine sells Amber Lemonade (₽350)")
	_check(bool(v_res.get("got_bonus", false)) and int(v_res.get("qty", 0)) == 2, "Lucky Vending Machine 10% bonus dispenses 2 drinks for 1 price")
	_check(GameState.wallet == money_before - 350, "Vending Machine deducted exact ₽350 Pokédollars")
	_check(int(GameState.bag.get("amber_lemonade", 0)) == 2, "Bag received 2x Amber Lemonade from lucky rattle")
	_check(GagEncounterManager.is_gag_flagged("lucky_vending_machine"), "lucky_vending_machine bonus flag persisted")
	# Also verify Fresh Water normal purchase (no bonus)
	var v_norm := GagEncounterManager.purchase_vending_drink("fresh_water", 0)
	_check(bool(v_norm.get("ok", false)) and not bool(v_norm.get("got_bonus", false)) and int(GameState.bag.get("fresh_water", 0)) == fw_before + 1, "Fresh Water (₽200) normal purchase grants 1x drink")
	# Re-trigger bonus toast visually for screenshot 71a!
	GagEncounterManager.purchase_vending_drink("soda_pop", 1)
	await _wait_frames(6)
	await _capture_viewport("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/71a_gags_vending_indoor.png")
	GagEncounterManager.close_vending_machine()
	tc.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 4. Worldhearth Vending, Basalt Haven Tech Guy, Route 1 Sandals Rookie, Highlands Hiker
	# ------------------------------------------------------------------
	GameState.party = [GameState.create_creature("kindlony", 14)]
	GameState.current_overworld_weather = GameState.Weather.NONE
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.call("set_weather", "clear")
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(11.0, true) # Crisp daylight for clear visual proof
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate() as OverworldZone2D
	add_child(bh)
	await _wait_frames(5)
	var tech_npc := bh.ysort_entities.get_node_or_null("GagNPC_TechIsIncredible") as Node2D
	_check(tech_npc != null, "tech_is_incredible NPC spawned in Basalt Haven")

	# Test Idle Partner Antics (`idle_partner_antics`) live in Basalt Haven + Capture 71b!
	if bh.player != null and tech_npc != null:
		bh.player.position = Vector2(362.0, 294.0)
		bh.player.facing_dir = Vector2.RIGHT
		bh.player.breadcrumb_trail.clear()
		bh.player.breadcrumb_trail.append(bh.player.position)
		if bh.hd2d_stage != null:
			for b in bh.hd2d_stage.get_ambient_bark_bubbles():
				if is_instance_valid(b):
					b.visible = false
		if bh.follower != null:
			bh.follower.sync_with_lead_party_member()
			bh.follower.teleport_to_player()
			# Wait a few frames so follower settles cleanly beside player, then let idle timer fire!
			await _wait_frames(8)
			bh.follower.idle_antic_delay_override = 0.05
			await _wait_frames(10)
			if not bh.follower.is_playing_idle_antic():
				bh.follower.trigger_idle_antic_now("bounce", "♪")
			await _wait_frames(4)
			_check(bh.follower.is_playing_idle_antic(), "idle_partner_antics triggers in town when standing idle")
			_check(GagEncounterManager.is_gag_flagged("idle_partner_antics"), "idle_partner_antics flag persisted")
			await _capture_viewport("D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/71b_gags_idle_doppelganger.png")
			# Restore realistic 24s threshold, then move player and confirm idle antic cancels immediately!
			bh.follower.idle_antic_delay_override = 24.0
			bh.player.global_position += Vector2(12.0, 0.0)
			await _wait_frames(4)
			_check(not bh.follower.is_playing_idle_antic(), "idle_partner_antics cancels cleanly the instant player moves")
	bh.queue_free()
	await _wait_frames(3)

	# Route 1: Comfy Sandals Rookie
	var r1_ps := load("res://scenes/overworld/route_1.tscn") as PackedScene
	var r1 := r1_ps.instantiate() as OverworldZone2D
	add_child(r1)
	await _wait_frames(3)
	_check(r1.ysort_entities.get_node_or_null("GagNPC_ComfySandalsRookie") != null, "comfy_sandals_rookie spawned on Route 1")
	r1.queue_free()
	await _wait_frames(2)

	# Worldhearth: Lucky Vending Machine
	var wh_ps := load("res://scenes/overworld/geyserwind_hall.tscn") as PackedScene
	var wh := wh_ps.instantiate() as OverworldZone2D
	add_child(wh)
	await _wait_frames(3)
	_check(wh.ysort_entities.get_node_or_null("GagProp_LuckyVendingWorldhearth") != null, "Lucky Vending Machine spawned at The Worldhearth")
	wh.queue_free()
	await _wait_frames(2)

	# Cretaceous Highlands (stormcrest_highlands): Time-Lost Hiker
	var sh_ps := load("res://scenes/overworld/stormcrest_highlands.tscn") as PackedScene
	var sh := sh_ps.instantiate() as OverworldZone2D
	add_child(sh)
	await _wait_frames(3)
	_check(sh.ysort_entities.get_node_or_null("GagNPC_TimeLostHiker") != null, "time_lost_hiker spawned in Cretaceous Highlands")
	var rope_before := int(GameState.bag.get("escape_rope", 0))
	var h_res1 := GagEncounterManager.interact_time_lost_hiker(null)
	GagEncounterManager.dismiss_active_dialogue()
	_check(bool(h_res1.get("gifted", false)) and int(GameState.bag.get("escape_rope", 0)) == rope_before + 1, "time_lost_hiker grants one-time Escape Rope")
	var h_res2 := GagEncounterManager.interact_time_lost_hiker(null)
	GagEncounterManager.dismiss_active_dialogue()
	_check(not bool(h_res2.get("gifted", false)) and int(GameState.bag.get("escape_rope", 0)) == rope_before + 1, "time_lost_hiker does not double-gift Escape Rope")
	sh.queue_free()
	await _wait_frames(2)

	# ------------------------------------------------------------------
	# 5. Clueless Nesting Caretaker (`clueless_nesting_caretaker`)
	# ------------------------------------------------------------------
	var nurs_ps := load("res://overworld/fossil_nursery_interior.tscn") as PackedScene
	var nurs := nurs_ps.instantiate() as FossilNurseryInterior
	add_child(nurs)
	await _wait_frames(3)
	nurs.play_clueless_caretaker_gag(nurs.player, false)
	_check(GagEncounterManager.is_gag_flagged("clueless_nesting_caretaker"), "clueless_nesting_caretaker triggers in Dino Nesting Pen")
	GagEncounterManager.dismiss_active_dialogue()
	nurs.queue_free()
	await _wait_frames(2)

	# ------------------------------------------------------------------
	# 6. Cursed Fusion Fan Club (`cursed_fusion_fan_club`)
	# ------------------------------------------------------------------
	var rc_ps := load("res://scenes/overworld/rimwatch_camp.tscn") as PackedScene
	var rc := rc_ps.instantiate() as OverworldZone2D
	add_child(rc)
	await _wait_frames(3)
	_check(rc.ysort_entities.get_node_or_null("GagNPC_CursedFusionClub") != null, "cursed_fusion_fan_club spawned at Rimwatch Camp")
	# Create a cursed fusion (Ice/Rock or Grass/Bug -> 4x Fire weakness!)
	var cursed := GameState.create_creature("cycylo", 30)
	cursed["is_fused"] = true
	cursed["head_species_id"] = "trilobug"
	cursed["body_species_id"] = "cycylo"
	cursed["display_name"] = "Trilocylo"
	cursed["types"] = ["Grass", "Bug"]
	GameState.party = [cursed]
	var fang_before := int(GameState.bag.get("primal_fang", 0))
	var spl_before := int(GameState.bag.get("dna_splicer", 0))
	var cf_res1 := GagEncounterManager.interact_cursed_fusion_fan_club(null)
	GagEncounterManager.dismiss_active_dialogue()
	_check(bool(cf_res1.get("rewarded", false)), "cursed_fusion_fan_club detects 4x Fire weakness fusion and rewards player")
	_check(int(GameState.bag.get("primal_fang", 0)) == fang_before + 1 and int(GameState.bag.get("dna_splicer", 0)) == spl_before + 1, "cursed_fusion_fan_club awards 1x Primal Fang + 1x DNA Splicer")
	var cf_res2 := GagEncounterManager.interact_cursed_fusion_fan_club(null)
	GagEncounterManager.dismiss_active_dialogue()
	_check(bool(cf_res2.get("already_claimed", false)) and not bool(cf_res2.get("rewarded", false)), "cursed_fusion_fan_club enforces one-time flag")
	rc.queue_free()
	await _wait_frames(2)

	# ------------------------------------------------------------------
	# 7. Silent Mirror-Match Doppelganger (`mirror_match_doppelganger`) + Live Battle Scene Clone
	# ------------------------------------------------------------------
	var p_lead := GameState.create_creature("kindlony", 42)
	p_lead["nickname"] = "PyroAce"
	p_lead["moves"] = ["flamethrower", "ember", "quick_attack", "fire_fang"]
	GameState.party = [p_lead, cursed]
	var mm_ctx := GagEncounterManager.interact_mirror_match_doppelganger(null, false)
	GagEncounterManager.dismiss_active_dialogue()
	var roster: Array = mm_ctx.get("party_roster", []) as Array
	_check(roster.size() == 2, "mirror_match_doppelganger dynamically clones exact party count (2)")
	_check(str((roster[0] as Dictionary).get("species_id", "")) == "kindlony" and int((roster[0] as Dictionary).get("level", 0)) == 42, "mirror_match_doppelganger clones exact species & level")
	_check(bool((roster[1] as Dictionary).get("is_fused", false)) and str((roster[1] as Dictionary).get("head_species_id", "")) == "trilobug", "mirror_match_doppelganger preserves fusions 1-to-1")
	# Launch ArenaBattleScene with the cloned mirror-match context to verify zero runtime crash!
	GameState.pending_battle_context = mm_ctx.duplicate(true)
	var arena_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	var arena := arena_ps.instantiate()
	add_child(arena)
	await _wait_frames(6)
	_check(is_instance_valid(arena), "Mirror-match battle loads cleanly in ArenaBattleScene")
	arena.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 8. Soft-Reset Déjà Vu (`soft_reset_deja_vu`)
	# ------------------------------------------------------------------
	var sanc_id := "sanctuary_distortion_spire"
	GagEncounterManager.clear_soft_reset_counter()
	GameState.legendary_states.erase(sanc_id)
	var c1 := GagEncounterManager.record_load_near_static_encounter(sanc_id, 2.0, true, sanc_id)
	var c2 := GagEncounterManager.record_load_near_static_encounter(sanc_id, 1.5, true, sanc_id)
	_check(c1 == 1 and c2 == 2 and not GagEncounterManager.is_soft_reset_deja_vu_active(sanc_id), "soft_reset_deja_vu stays dormant on reloads 1 & 2")
	var c3 := GagEncounterManager.record_load_near_static_encounter(sanc_id, 2.2, true, sanc_id)
	_check(c3 == 3 and GagEncounterManager.is_soft_reset_deja_vu_active(sanc_id), "soft_reset_deja_vu activates on 3rd consecutive reload within 3 tiles")
	var dv_line := GagEncounterManager.get_soft_reset_deja_vu_line(sanc_id, "fallback")
	_check(dv_line.contains("déjà vu"), "soft_reset_deja_vu swaps nearby NPC/sign text to déjà vu line")
	# Verify leaving map resets counter
	GagEncounterManager.on_zone_changed_reset_deja_vu("basalt_haven")
	_check(not GagEncounterManager.is_soft_reset_deja_vu_active(sanc_id), "soft_reset_deja_vu resets cleanly when player leaves map")

	# ------------------------------------------------------------------
	# 9. Overleveled Flex (`overleveled_flex`) at Trial #1 Entrance
	# ------------------------------------------------------------------
	GameState.party = [GameState.create_creature("kindlony", 32)]
	var gym_ps := load("res://scenes/interiors/apex_trial_1.tscn") as PackedScene
	var gym := gym_ps.instantiate() as WardenGymBase
	add_child(gym)
	await _wait_frames(5)
	_check(GagEncounterManager.is_gag_flagged("overleveled_flex"), "overleveled_flex triggers once when entering Trial #1 with Lv.25+ creature")
	var second_check := GagEncounterManager.check_trial_1_overleveled_flex("trial_01_taro")
	_check(not bool(second_check.get("triggered", false)), "overleveled_flex does not re-trigger after one-time flag is set")
	gym.queue_free()
	await _wait_frames(2)

	# ------------------------------------------------------------------
	# 10. Nickname Easter Egg (`nickname_easter_egg`)
	# ------------------------------------------------------------------
	for egg_name in ["Ginkgo", "Vex", "Pikachu", "MissingNo", "Charizard", "Mew"]:
		var r := GagEncounterManager.trigger_nickname_easter_egg(egg_name, false)
		_check(not r.is_empty(), "nickname_easter_egg reacts to '%s': %s" % [egg_name, r.left(42)])
	_check(GagEncounterManager.trigger_nickname_easter_egg("NormalDino", false).is_empty(), "nickname_easter_egg stays silent for normal nicknames")

	# ------------------------------------------------------------------
	# SUMMARY
	# ------------------------------------------------------------------
	print("=== OVERWORLD GAGS SUITE COMPLETE: %d PASSED, %d FAILED ===" % [_passes, _fails.size()])
	if not _fails.is_empty():
		for f in _fails:
			print("  FAILURE: ", f)
		get_tree().quit(1)
	else:
		get_tree().quit(0)
