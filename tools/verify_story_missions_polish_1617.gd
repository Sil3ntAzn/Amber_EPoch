extends Node

## v1.6.17 End-to-End Story, Missions, Side Stories, Landmarks & Audio Verification + Live GPU QC Suite.

const QC_OUT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _pass_count: int = 0
var _fail_count: int = 0
var _fails: Array[String] = []


func _chk(label: String, cond: bool, detail: String = "") -> void:
	if cond:
		_pass_count += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_fail_count += 1
		var msg := "[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		_fails.append(msg)
		push_error(msg)
		print(msg)


func _snap(filename: String, settle_sec: float = 0.35) -> void:
	if DisplayServer.get_name().to_lower() == "headless":
		return
	if settle_sec > 0.0:
		await get_tree().create_timer(settle_sec).timeout
	for _i in range(4):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(QC_OUT_DIR)
		var out_p := QC_OUT_DIR + "/" + filename
		var err := img.save_png(out_p)
		print("[QC SNAP] %s (err=%d, %dx%d)" % [out_p, err, img.get_width(), img.get_height()])


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== v1.6.17 STORY, MISSIONS, SIDE STORIES & POLISH VERIFICATION ===")
	await get_tree().process_frame

	# 1. BootValidator (0 errors)
	var bv_ok := BootValidator.run_all_checks()
	_chk("1. BootValidator passes with 0 errors", bv_ok)

	# 2. Audio paths in superboss_dialogues.json & triple_boss_intros.json + zero legacy lore leftovers
	var missing_audio: Array[String] = []
	var sb_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/superboss_dialogues.json"))
	if sb_parsed is Dictionary:
		for tid in (sb_parsed.get("trainers", {}) as Dictionary).keys():
			var td: Dictionary = sb_parsed["trainers"][tid]
			for ak in ["encounter_bgm_path", "battle_bgm_path"]:
				var ap := str(td.get(ak, "")).strip_edges()
				if not ap.is_empty() and not FileAccess.file_exists(ap):
					missing_audio.append("superboss.%s.%s=%s" % [tid, ak, ap])
	var tb_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/triple_boss_intros.json"))
	if tb_parsed is Dictionary:
		var def_p := str(tb_parsed.get("default_bgm_path", "")).strip_edges()
		if not def_p.is_empty() and not FileAccess.file_exists(def_p):
			missing_audio.append("triple.default=" + def_p)
		for bid in (tb_parsed.get("bosses", {}) as Dictionary).keys():
			var bd: Dictionary = tb_parsed["bosses"][bid]
			for ak in ["bgm_path", "overdrive_bgm_path"]:
				var ap := str(bd.get(ak, "")).strip_edges()
				if not ap.is_empty() and not FileAccess.file_exists(ap):
					missing_audio.append("triple.%s.%s=%s" % [bid, ak, ap])
	_chk("2a. All 34 superboss & triple-boss BGM paths exist on disk", missing_audio.is_empty(), "missing=%d" % missing_audio.size())

	var legacy_hits: Array[String] = []
	for lp in ["res://data/gyms_elite4_champion.json", "res://data/mesozoic_dex_151.json", "res://data/pangea_region_map.json", "res://overworld/living_towns_populator.gd", "res://data/world_progression.json"]:
		var txt := FileAccess.get_file_as_string(lp)
		# The director is Dr. March. Vesper survives only as the sprite key.
		if txt.contains("Dr. Vesper") or txt.contains("Rival Rowan") or txt.contains("master_amber_orb"):
			legacy_hits.append(lp)
	_chk("2b. Zero legacy Dr. Vesper / Rival Rowan / master_amber_orb leftovers", legacy_hits.is_empty(), str(legacy_hits))

	# 3. WorldProgression all 22 town quests (storage_box fusion fix, total_fusions_created, paleo bike, watering pail, master_ball)
	GameState.reset_for_new_game(false, "")
	var m1 := GameState.create_creature("kindlony", 18)
	var m2 := GameState.create_creature("finnyx", 18)
	var m3 := GameState.create_creature("cycylo", 18)
	GameState.party = [m1, m2, m3]
	var fuse_res := GameState.fuse_party_members(0, 1, "badass", 0, false)
	_chk("3a. GameState.fuse_party_members increments total_fusions_created", bool(fuse_res.get("ok", false)) and int(GameState.story_flags.get("total_fusions_created", 0)) >= 1, "count=%d" % int(GameState.story_flags.get("total_fusions_created", 0)))
	# Move fused creature to storage_box so WorldProgression iterates storage_box cleanly (was crashing on amber_box!)
	var fused_copy: Dictionary = (GameState.party[0] as Dictionary).duplicate(true)
	GameState.storage_box.append(fused_copy)
	GameState.set_flag("own_paleo_bike", true, false)
	GameState.set_flag("has_watering_pail", true, false)
	GameState.set_flag("act2_fuse_crucible_cleared", true, false)
	GameState.is_prime_sovereign = true
	var all_tq := WorldProgression.get_town_quests("")
	_chk("3b. All 22 WorldProgression town quests compute progress without crashing", all_tq.size() == 22, "count=%d" % all_tq.size())
	var q_by_id: Dictionary = {}
	for q in all_tq:
		q_by_id[str(q.get("id", ""))] = q
	_chk("3c. Fusion town quest (qb_bogstilt_01_first_fusion) ready from fused party/storage_box", bool((q_by_id.get("qb_bogstilt_01_first_fusion", {}) as Dictionary).get("is_ready", false)))
	_chk("3d. Paleo-Bike & Watering Pail & Champion town quests ready",
		bool((q_by_id.get("qb_ochre_02_sprocket_patrol", {}) as Dictionary).get("is_ready", false))
		and bool((q_by_id.get("qb_basalt_02_amber_sap_delivery", {}) as Dictionary).get("is_ready", false))
		and bool((q_by_id.get("qb_rimwatch_01_champion_prep", {}) as Dictionary).get("is_ready", false))
	)
	var mb_before := int(GameState.bag.get("master_ball", 0))
	var claim_ash := WorldProgression.claim_town_quest_reward("qb_ashcradle_02_crucible_alert")
	_chk("3e. qb_ashcradle_02_crucible_alert grants usable master_ball", bool(claim_ash.get("ok", false)) and int(GameState.bag.get("master_ball", 0)) == mb_before + 1, "master_ball=%d" % int(GameState.bag.get("master_ball", 0)))

	# 4. MissionManager unhinted Chonk/Spiritomb completions + Guild Milestone 3 claim
	var chonk_ok := MissionManager.complete_chonk_hint_mission(false)
	var spir_ok := MissionManager.complete_spiritomb_hint_mission(false)
	var bike_res := MissionManager.complete_paleo_bike_mission(false)
	_chk("4a. Unhinted Chonk 2.0 + Spiritomb + Paleo-Bike missions all complete & count toward Milestones",
		chonk_ok and spir_ok and bool(bike_res.get("ok", false)) and MissionManager.get_total_completed_count() >= 3,
		"completed=%d" % MissionManager.get_total_completed_count()
	)
	var claimable_ms := MissionManager.get_claimable_milestones()
	var ms3_res := MissionManager.claim_milestone(3, "primal_fang", false)
	_chk("4b. Guild Milestone 3 claimable & grants reward via GameState.add_item", not claimable_ms.is_empty() and bool(ms3_res.get("ok", false)), str(ms3_res.get("reward_summary", "")))

	# 5. ObsidianSyndicateHQ: msq_syndicate_hq_tower start -> Holo-Map progress -> NO premature flag -> Victory completes quest
	var hq_ps := load("res://scenes/interiors/ObsidianSyndicateHQ.tscn") as PackedScene
	var hq: ObsidianSyndicateHQ = hq_ps.instantiate() as ObsidianSyndicateHQ
	add_child(hq)
	for _i in range(4):
		await get_tree().process_frame
	_chk("5a. ObsidianSyndicateHQ starts msq_syndicate_hq_tower on entry", QuestManager.is_quest_active("msq_syndicate_hq_tower"))
	hq._on_interact_holo_map()
	await get_tree().process_frame
	var hq_qst := QuestManager.get_quest_state("msq_syndicate_hq_tower")
	_chk("5b. Holo-Map interaction updates msq_syndicate_hq_tower progress & displays dialogue", int(hq_qst.get("progress", 0)) >= 1 or int(hq_qst.get("objective_index", 0)) >= 1, str(hq_qst))
	await _snap("v1617_01_syndicate_hq_quest.png", 1.2)
	if hq.has_method("close_dialogue"):
		hq.call("close_dialogue")
	# Simulate executive dialogue callback WITHOUT actual battle win -> flag must stay false!
	var exec_ctx := hq.build_hq_executive_battle_context()
	_chk("5c. HQ Executive battle uses flag_on_victory (not premature pre-battle flag)", str(exec_ctx.get("flag_on_victory", "")) == "syndicate_hq_exec_cleared" and not bool(GameState.get_flag("syndicate_hq_exec_cleared", false)))
	# Now simulate actual battle victory setting flag_on_victory & returning to HQ
	GameState.set_flag("syndicate_hq_exec_cleared", true, false)
	hq._sync_hq_quest_progress()
	_chk("5d. Defeating HQ Executive completes msq_syndicate_hq_tower cleanly", QuestManager.is_quest_completed("msq_syndicate_hq_tower"))
	hq.queue_free()
	await get_tree().process_frame

	# 6. Live Landmark Stages: Fuse Crucible, Rimwatch Ascent, Circuit Amphitheater, Proving Pit Rental
	var fc_ps := load("res://scenes/landmarks/BasaltHaven_FuseCrucible.tscn") as PackedScene
	var fc: BasaltHavenFuseCrucible = fc_ps.instantiate() as BasaltHavenFuseCrucible
	add_child(fc)
	for _i in range(4):
		await get_tree().process_frame
	var s1 := fc.trigger_talon_raid_stage_1(false)
	var s2 := fc.trigger_fusion_anomaly_stage_2(false)
	await _snap("v1617_02_fuse_crucible_raid.png")
	var fc_done := fc.complete_crucible_raid()
	_chk("6a. Fuse Crucible Stage 1 -> Stage 2 -> Complete advances to msq_act1_sparkcrag_caverns",
		not s1.is_empty() and not s2.is_empty() and bool(fc_done.get("ok", false)) and QuestManager.is_quest_completed("msq_act1_fuse_crucible") and QuestManager.is_quest_active("msq_act1_sparkcrag_caverns")
	)
	fc.queue_free()
	await get_tree().process_frame

	var amp_ps := load("res://scenes/landmarks/CircuitAmphitheater.tscn") as PackedScene
	var amp: CircuitAmphitheater = amp_ps.instantiate() as CircuitAmphitheater
	add_child(amp)
	await get_tree().process_frame
	var c0 := amp.start_council_bout(0, false)
	var champ_ctx := amp.start_champion_climax(false)
	GameState.is_prime_sovereign = false
	GameState.set_flag("act3_apex_cup_champion", false, false)
	_chk("6b. The open-air final cannot award the League title",
		not c0.is_empty() and str(champ_ctx.get("flag_on_victory", "")) == "rimwatch_exhibition_won" and not champ_ctx.get("is_champion_battle", false))
	GameState.resolve_battle_exit("victory", champ_ctx, false)
	var champ_done := amp.complete_champion_climax()
	_chk("6c. Exhibition victory leaves the Citadel challenge open",
		champ_done.get("ok", false) and not GameState.is_prime_sovereign and not GameState.get_flag("act3_apex_cup_champion", false))
	amp.queue_free()
	await get_tree().process_frame

	var pp_ps := load("res://scenes/pois/ProvingPitRental.tscn") as PackedScene
	var pp: ProvingPitRental = pp_ps.instantiate() as ProvingPitRental
	add_child(pp)
	for _i in range(3):
		await get_tree().process_frame
	pp.open_rental_draft_ui()
	pp.toggle_draft_pick(0)
	pp.toggle_draft_pick(1)
	pp.toggle_draft_pick(2)
	await _snap("v1617_03_proving_pit_rental_draft.png")
	var lock_res := pp.confirm_draft_team(false)
	GameState.resolve_battle_exit("win", lock_res.battle_context, false)
	pp.resume_exchange(GameState.pending_rental_exchange)
	GameState.pending_rental_exchange = {}
	var swap_res := pp.execute_post_win_opponent_swap(0, 0)
	_chk("6c. Proving Pit Rental Draft select 3 -> lock squad -> post-win swap completes side_proving_pit_rental",
		bool(lock_res.get("ok", false)) and bool(swap_res.get("ok", false)) and QuestManager.is_quest_completed("side_proving_pit_rental")
	)
	pp.queue_free()
	await get_tree().process_frame

	# 7. Post-Game Side Stories End-to-End: THE FRACTURED SKY -> ECHOES OF THE ACCORD -> THE SUN-PLUME COVENANT -> OPERATION SYNAPSE
	GameState.rift_capacitor_shattered = true
	GameState.syndicate_story_step = 6
	GameState.set_flag("act3_caldera_cleared", true, false)
	GameState.ginkgo_postgame_radio_seen = false
	GameState.side_story_progress.clear()
	GameState.side_story_meta.clear()
	GameState.relic_shards = 0

	# 7a. Fractured Sky Radio (fast_mode = true!)
	_chk("7a. Post-Act 3 enables Prof. von Valencius field radio call", SideStoryManager.can_trigger_postgame_ginkgo_radio())
	var radio_res := await SideStoryManager.try_trigger_fractured_sky_radio(self, { "fast_mode": true, "line_hold_sec": 0.02 })
	_chk("7b. Fractured Sky field radio advances to Step 1 without hanging", bool(radio_res.get("ok", false)) and SideStoryManager.get_step(SideStoryManager.STORY_FRACTURED_SKY) == 1)

	# 7c. Worldhearth Observatory: 3 Ultra Rift breaches -> Vex Poipole pending -> Guzzlord -> Pending Climax Cutscene plays cleanly with single Relic Shard payout!
	var obs_ps := load("res://scenes/pois/WorldhearthObservatory.tscn") as PackedScene
	var obs: WorldhearthObservatory = obs_ps.instantiate() as WorldhearthObservatory
	obs.auto_trigger_roamer_cutscene = false
	obs.auto_trigger_fractured_sky = false
	add_child(obs)
	for _i in range(3):
		await get_tree().process_frame
	obs.play_fractured_sky_opening_cutscene(false, false)
	for ub_sp in ["nihilego", "buzzwole", "pheromosa"]:
		SideStoryManager.on_battle_concluded({ "enemy_species_id": ub_sp, "rift_source": "ultra_rift" }, "caught")
	var vex_pending := SideStoryManager.has_pending_vex_poipole_dialogue()
	var vex_lines := SideStoryManager.consume_pending_vex_poipole_dialogue()
	_chk("7c. 3 Ultra Rift breaches advance Fractured Sky to Step 2, gift Poipole & queue Rory dialogue",
		SideStoryManager.get_step(SideStoryManager.STORY_FRACTURED_SKY) == 2 and vex_pending and not vex_lines.is_empty() and not SideStoryManager.has_pending_vex_poipole_dialogue()
	)
	var guzz_start := obs.trigger_guzzlord_summit_encounter(false, false)
	var shards_pre_guzz := GameState.relic_shards
	SideStoryManager.on_battle_concluded(guzz_start.get("battle_context", {}), "caught")
	var shards_post_guzz := GameState.relic_shards
	_chk("7d. Guzzlord battle conclusion awards +15 Relic Shards and queues Observatory climax cutscene",
		SideStoryManager.has_pending_fractured_sky_climax() and shards_post_guzz == shards_pre_guzz + 15
	)
	var fs_climax := await obs.play_fractured_sky_climax_cutscene({ "fast_mode": true, "line_hold_sec": 0.02, "hold_beam_sec": 0.04 })
	_chk("7e. Observatory Climax cutscene plays on return after Guzzlord WITHOUT double-granting Relic Shards",
		bool(fs_climax.get("ok", false)) and not SideStoryManager.has_pending_fractured_sky_climax() and GameState.relic_shards == shards_post_guzz
	)
	var jirachi_res := obs.trigger_cosmic_legendary_encounter(false, true, false)
	_chk("7f. Observatory Jirachi cosmic encounter triggers cleanly with do_scene_change arg", not jirachi_res.is_empty())
	obs.queue_free()
	await get_tree().process_frame

	# 7g. Echoes of the Accord: Orin dispatch -> 3 calibrations -> Eternatus -> Pending Climax Cutscene + Corrupted Rift!
	GameState.grant_accord_fusion_seal("accord_seal_zekyushiram", false)
	var orin_disp := SideStoryManager.trigger_orin_museum_dispatch(false, false)
	_chk("7g. Archivist Basil Museum Dispatch starts Echoes of the Accord (Step 1)", bool(orin_disp.get("ok", false)) and SideStoryManager.get_step(SideStoryManager.STORY_ECHOES_ACCORD) == 1)

	var oss_ps := load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene
	var oss: ObsidianOssuary = oss_ps.instantiate() as ObsidianOssuary
	oss.auto_trigger_roamer_cutscene = false
	add_child(oss)
	for _i in range(3):
		await get_tree().process_frame
	for tid in ["tectonic_rift", "sky_storm_rift", "sylvan_guardian_rift"]:
		oss.run_orin_tier_calibration(tid, false)
	_chk("7h. 3 Basil calibrations unlock Cosmic & Crown Rift (Step 3)", SideStoryManager.is_rift_tier_unlocked("cosmic_crown_rift") and SideStoryManager.get_step(SideStoryManager.STORY_ECHOES_ACCORD) == 3)
	var shards_pre_et := GameState.relic_shards
	SideStoryManager.on_battle_concluded({ "enemy_species_id": "eternatus", "rift_source": "chrono_rift" }, "victory")
	var shards_post_et := GameState.relic_shards
	_chk("7i. Eternatus victory queues Ossuary climax cutscene & awards Relic Shards once",
		SideStoryManager.has_pending_echoes_accord_climax() and shards_post_et > shards_pre_et
	)
	var ea_climax := await oss.play_echoes_of_the_accord_climax_cutscene({ "fast_mode": true, "line_hold_sec": 0.02, "hold_beam_sec": 0.04, "pin_banner": true })
	await _snap("v1617_04_ossuary_echoes_climax.png")
	_chk("7j. Ossuary Climax cutscene plays on return after Eternatus, stabilizes archway, unlocks Corrupted Rift & avoids double shards",
		bool(ea_climax.get("ok", false)) and not SideStoryManager.has_pending_echoes_accord_climax() and SideStoryManager.is_rift_tier_unlocked("corrupted_rift") and SideStoryManager.is_accord_lore_tablet_unlocked() and GameState.relic_shards == shards_post_et
	)
	var gir_res := oss.trigger_static_phantom_encounter(false, false)
	_chk("7k. Ossuary static phantom Giratina triggers cleanly with do_scene_change arg", not gir_res.is_empty())
	oss.queue_free()
	await get_tree().process_frame

	# 7l. The Sun-Plume Covenant (Quetzalquaza) full arc: Step 0 -> 1 -> 2 -> 3 -> 4
	var sp1 := SideStoryManager.start_sun_plume_covenant(false, false)
	var sp2 := SideStoryManager.attune_sun_dial_obelisk(false, false)
	SideStoryManager.on_battle_concluded({ "enemy_species_id": "quetzalquaza", "is_shiny": true }, "caught")
	var sp4 := SideStoryManager.complete_sun_plume_covenant(false, false)
	_chk("7l. The Sun-Plume Covenant completes Step 0->4 with Trophy Plaque & MissionManager sync",
		bool(sp1.get("ok", false)) and bool(sp2.get("ok", false)) and bool(sp4.get("ok", false)) and SideStoryManager.get_step(SideStoryManager.STORY_SUN_PLUME) == 4 and MissionManager.is_mission_completed(MissionManager.MISSION_SUN_PLUME)
	)

	# 7m. Operation Synapse full arc: Act 1 -> 2 -> 3 -> 4
	# Exhibitions no longer unlock the postgame. Enter through the Hall of Epochs.
	GameState.complete_champion_run(false)
	OperationSynapseManager.check_unlock_and_sync(false)
	var syn1 := OperationSynapseManager.complete_act1_briefing()
	var swarm_ids := TyranidSpeciesDB.get_all_species_ids()
	for si in range(mini(10, swarm_ids.size())):
		GameState.mark_species_caught(str(swarm_ids[si]), false, false)
	var syn2 := OperationSynapseManager.try_synthesize_synapse_dampener()
	OperationSynapseManager.sever_synapse_spire("synapse_spire_alpha")
	OperationSynapseManager.sever_synapse_spire("synapse_spire_beta")
	OperationSynapseManager.sever_synapse_spire("synapse_spire_gamma")
	var syn4 := OperationSynapseManager.resolve_swarmlord_encounter(false)
	var syn_ep := OperationSynapseManager.complete_act4_epilogue()
	_chk("7m. Operation Synapse progresses Act 1 -> 2 -> 3 -> 4 + Epilogue cleanly",
		bool(syn1.get("ok", false)) and bool(syn2.get("ok", false)) and bool(syn4.get("ok", false)) and bool(syn_ep.get("ok", false)) and OperationSynapseManager.is_swarmlord_resolved()
	)

	print("=== SUMMARY: %d PASSED, %d FAILED ===" % [_pass_count, _fail_count])
	if _fail_count > 0:
		for f in _fails:
			print("  FAILURE: ", f)
	get_tree().quit(0 if _fail_count == 0 else 1)
