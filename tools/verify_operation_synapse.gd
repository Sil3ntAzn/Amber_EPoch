extends Node

## End-to-End Automated & Visual Verification Suite for Operation Synapse
## (37 Tyranid Bio-Forms #081-#117, Branching Evolutions, Hive Fleet Behemoth Shiny Palettes,
##  5 Signature 3-Stage VFX Moves, 4-Act Post-Champion Quest, Basalt Chasm Chrono-Rift,
##  WorldMapUI Anomaly & Mythic Echo Markers, Paleodex Swarm Tab, and BattleArenaShowcase).

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s" % msg)


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _capture_png(out_path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null or vp.get_texture() == null:
		return
	var img := vp.get_texture().get_image()
	if img == null:
		return
	DirAccess.make_dir_recursive_absolute("res://_visual_check")
	img.save_png(out_path)
	print("[CAPTURE] Saved %s (%dx%d)" % [out_path, img.get_width(), img.get_height()])


func _run_all() -> void:
	print("=== VERIFY OPERATION SYNAPSE (COMPLETE POST-STORY EXPANSION) ===")

	# 1. JSON Schema Validation (5 files)
	var pd := JSON.parse_string(FileAccess.get_file_as_string("res://data/pokemon_data.json")) as Dictionary
	var sp := JSON.parse_string(FileAccess.get_file_as_string("res://data/shiny_palettes.json")) as Dictionary
	var vfx := JSON.parse_string(FileAccess.get_file_as_string("res://data/signature_vfx_registry.json")) as Dictionary
	var itm := JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) as Dictionary
	var qst := JSON.parse_string(FileAccess.get_file_as_string("res://data/quests/operation_synapse.json")) as Dictionary

	TyranidSpeciesDB.reload()
	OperationSynapseManager.reload()
	ShinyVisuals.reload_curated_palettes()
	MesozoicVFXManager.ensure_signature_registry_loaded()

	var all_tyranids := TyranidSpeciesDB.get_all_species_ids()
	var pals: Dictionary = sp.get("palettes", {}) as Dictionary
	var behemoth_ok := true
	var sprites_ok := true
	for sid in all_tyranids:
		if not pals.has(sid) or str((pals[sid] as Dictionary).get("theme", "")) != "Hive Fleet Behemoth":
			behemoth_ok = false
		var sdict := TyranidSpeciesDB.get_sprites(sid)
		if not ResourceLoader.exists(str(sdict["front_default"])) or not ResourceLoader.exists(str(sdict["front_shiny"])):
			sprites_ok = false

	_check(
		pd != null and pd.has("480") and all_tyranids.size() == 37
		and behemoth_ok and sprites_ok,
		"All 37 Tyranid bio-forms (#081-#117) registered in pokemon_data.json (+#480 preserved), Behemoth shiny palettes & 74 sprites verified"
	)

	var vfx_moves: Dictionary = vfx.get("moves", {}) as Dictionary
	var sig_ids := ["bone_sabre_cleave", "bio_plasma_scream", "psychic_overload", "harpoon_impale", "bio_titan_barrage"]
	var vfx_all_ok := true
	var mv_all_ok := true
	for mid in sig_ids:
		if not vfx_moves.has(mid) or MesozoicVFXManager.get_signature_vfx_entry(mid).is_empty():
			vfx_all_ok = false
		if MoveDatabase.get_move(mid) == null:
			mv_all_ok = false
	_check(vfx_all_ok and mv_all_ok, "All 5 flagship signature moves registered in MoveDatabase & signature_vfx_registry.json")

	var evo_items: Dictionary = itm.get("evolution_items", {}) as Dictionary
	var key_items: Dictionary = itm.get("key_items", {}) as Dictionary
	var items_ok := (
		evo_items.has("sky_stone") and evo_items.has("fire_stone") and evo_items.has("dusk_stone")
		and evo_items.has("synapse_shard") and evo_items.has("deep_core_stone")
		and evo_items.has("shadow_mantle") and evo_items.has("rift_biomass")
		and key_items.has("synapse_dampener") and key_items.has("hive_mind_master_emblem")
	)
	_check(
		items_ok and (qst.get("acts", []) as Array).size() == 4
		and (qst.get("synapse_anomaly_zones", []) as Array).size() == 7
		and (qst.get("mythic_rift_echoes", []) as Array).size() == 5,
		"items.json (6 evo items + rift_biomass + 2 key items) & operation_synapse.json (4 acts, 7 anomalies, 5 mythic echoes) valid"
	)

	# 2. Abilities & Branching Evolutions Verification
	var syn_ab := AbilityManager.get_ability_data("synapse_link")
	var sch_ab := AbilityManager.get_ability_data("swarm_schooling")
	_check(
		float(syn_ab.get("accuracy_mult", 1.0)) >= 1.19
		and bool(syn_ab.get("flinch_immune", false))
		and bool(syn_ab.get("confusion_immune", false))
		and float(sch_ab.get("schooling_atk_mult", 1.0)) > 1.2,
		"AbilityManager registers Synapse Link (accuracy/flinch/confusion) & Swarm Schooling"
	)

	GameState.reset_new_game(false)
	var evo_checks := true
	# Hormite + Sky Stone -> Gargoyl
	GameState.party = [GameState.create_creature("hormite", 18)]
	GameState.add_item("sky_stone", 2)
	var r1 := GameState.use_tyranid_evolution_item(0, "sky_stone", false)
	evo_checks = evo_checks and bool(r1.get("ok", false)) and str(GameState.party[0]["species_id"]) == "gargoyl"
	# Warriarch Lv.45 + Sky Stone -> Winged Hive Tyrant
	GameState.party = [GameState.create_creature("warriarch", 45)]
	var r2 := GameState.use_tyranid_evolution_item(0, "sky_stone", false)
	evo_checks = evo_checks and bool(r2.get("ok", false)) and str(GameState.party[0]["species_id"]) == "winged_hive_tyrant"
	# Genestealth + Night Lv.36 -> Lictoris -> Lv.50 + Shadow Mantle -> Deathleaper
	GameState.party = [GameState.create_creature("genestealth", 36)]
	var n_evo := TyranidSpeciesDB.get_level_evolution(GameState.party[0], true)
	evo_checks = evo_checks and str(n_evo.get("into", "")) == "lictoris"
	GameState.party = [GameState.create_creature("lictoris", 50)]
	GameState.add_item("shadow_mantle", 1)
	var r3 := GameState.use_tyranid_evolution_item(0, "shadow_mantle", false)
	evo_checks = evo_checks and bool(r3.get("ok", false)) and str(GameState.party[0]["species_id"]) == "deathleaper"
	# Genestealth + Dusk Stone -> Broodlord; + Synapse Shard -> Neurolictor
	GameState.party = [GameState.create_creature("genestealth", 30)]
	GameState.add_item("dusk_stone", 1)
	var r4 := GameState.use_tyranid_evolution_item(0, "dusk_stone", false)
	evo_checks = evo_checks and bool(r4.get("ok", false)) and str(GameState.party[0]["species_id"]) == "broodlord"
	GameState.party = [GameState.create_creature("genestealth", 30)]
	GameState.add_item("synapse_shard", 1)
	var r5 := GameState.use_tyranid_evolution_item(0, "synapse_shard", false)
	evo_checks = evo_checks and bool(r5.get("ok", false)) and str(GameState.party[0]["species_id"]) == "neurolictor"
	# Ravenite Lv.40 + Deep Core Stone -> Mawloc; Termite + Fire Stone -> Pyrovore
	GameState.party = [GameState.create_creature("ravenite", 40)]
	GameState.add_item("deep_core_stone", 1)
	var r6 := GameState.use_tyranid_evolution_item(0, "deep_core_stone", false)
	evo_checks = evo_checks and bool(r6.get("ok", false)) and str(GameState.party[0]["species_id"]) == "mawloc"
	GameState.party = [GameState.create_creature("termite", 25)]
	GameState.add_item("fire_stone", 1)
	var r7 := GameState.use_tyranid_evolution_item(0, "fire_stone", false)
	evo_checks = evo_checks and bool(r7.get("ok", false)) and str(GameState.party[0]["species_id"]) == "pyrovore"
	# Rift Biomass exchange at Prof. Von Valencius
	GameState.add_item("rift_biomass", 10)
	var ex_res := OperationSynapseManager.exchange_rift_biomass("synapse_shard")
	evo_checks = evo_checks and bool(ex_res.get("ok", false)) and int(GameState.bag.get("synapse_shard", 0)) >= 1
	_check(evo_checks, "All branching Tyranid evolutions (Sky/Fire/Dusk/Synapse/Deep Core/Shadow Mantle/Night) & Biomass Exchange pass")

	# 3. Full Act I -> Act IV Post-Champion Progression Walkthrough
	GameState.reset_new_game(false)
	GameState.party = [GameState.create_creature("kindlony", 85)]
	_check(not OperationSynapseManager.is_unlocked(), "Operation Synapse locked before champion_defeated")

	GameState.set_flag("champion_defeated", true, false)
	OperationSynapseManager.check_unlock_and_sync(false)
	_check(OperationSynapseManager.is_unlocked() and OperationSynapseManager.get_current_act() == 0, "Post-Champion flag unlocks Operation Synapse")

	# Act I briefing via upgraded HD2DDialogueBox
	var dlg := OperationSynapseManager.run_valencius_lab_briefing(self, null)
	await _tick(6)
	_check(dlg != null and dlg.is_dialogue_open() and dlg.visible, "Act I Prof. von Valencius / Rival Rory briefing opens upgraded HD2DDialogueBox")
	await _capture_png("res://_visual_check/synapse_act1_briefing.png")
	# Advance through all Act I briefing beats cleanly
	for _k in range(18):
		if is_instance_valid(dlg) and dlg.is_dialogue_open():
			dlg.advance_line()
			await _tick(2)
	await _tick(4)
	_check(OperationSynapseManager.get_current_act() == 1, "Completing Act I briefing sets quest_synapse_act = 1")

	GameState.is_prime_sovereign = true
	QuestManager.start_quest("msq_act1_sparkcrag_caverns")
	var marker := GameState.get_active_story_marker()
	_check(marker.get("title") == "OPERATION SYNAPSE" and str(marker.get("detail")).contains("0/10"), "Champion follows the survey even with an unfinished facility puzzle")
	GameState.set_flag(GameState.TRACKED_QUEST, OperationSynapseManager.QUEST_ID, false)
	var tracked := GameState.tracked_field_objective()
	_check(tracked.get("zones", []).size() == 7 and str(tracked.get("detail", "")).contains("0/10"), "Survey pin identifies the seven active anomaly zones")
	# Act II: Register 10 distinct Swarm bio-forms -> synthesize Synapse Dampener
	var sample_10 := ["hormite", "termite", "genestealth", "ravenite", "gargoyl", "warriarch", "lictoris", "zoanthrope", "biovore", "carnifex"]
	var preview := HabitatEncounterTables.roll_synapse_anomaly_encounter("cycad_trail")
	_check(not preview.is_empty() and OperationSynapseManager.get_registered_swarm_count() == 0, "Offscreen rolls do not fill the survey")
	var first_contact := {"mode": "wild", "encounter": preview}
	OperationSynapseManager.register_wild_contact(first_contact)
	_check(first_contact.get("expansion") == "operation_synapse" and OperationSynapseManager.get_current_act() == 2, "Contact advances the field survey and enables biomass drops")
	var lead := HabitatEncounterTables.roll_synapse_anomaly_encounter("cycad_trail", 4096, false, -1.0, true)
	_check(not lead.is_empty() and lead.species_id != preview.species_id and OperationSynapseManager.get_registered_swarm_count() == 1, "Visible survey lead offers an unseen local form without crediting it")
	for s in sample_10:
		# Keep the first sighting uncaught, even when the roll is a sample species.
		if s == preview.species_id:
			continue
		if OperationSynapseManager.get_registered_swarm_count() >= 10:
			break
		GameState.mark_species_caught(s, false, false)
	_check(OperationSynapseManager.get_registered_swarm_count() == 10 and OperationSynapseManager.can_synthesize_dampener(), "Registering 10 Swarm bio-forms enables Synapse Dampener synthesis")

	_check(HabitatEncounterTables.roll_synapse_anomaly_encounter("mossy_gorge", 4096, false, -1.0, true).is_empty(), "No reserved encounter after the survey target")
	# Test Chrono-Rift gate BEFORE Synapse Dampener -> blocked!
	var rift_ps := load("res://scenes/landmarks/BasaltChasmChronoRift.tscn") as PackedScene
	var rift := rift_ps.instantiate() as BasaltChasmChronoRift
	add_child(rift)
	await _tick(4)
	_check(not rift.try_enter_inner_chambers(), "BasaltChasmChronoRift blocks inner chambers before Synapse Dampener")
	if is_instance_valid(rift.dialogue_box) and rift.dialogue_box.is_dialogue_open():
		rift.dialogue_box.close_dialogue(false)

	# Synthesize Synapse Dampener -> Act III unlocked!
	_check(GameState.tracked_field_objective().get("zone_id", "") == "basalt_haven", "Completed survey sends player back to the lab")
	var damp_res := OperationSynapseManager.try_synthesize_synapse_dampener()
	_check(GameState.tracked_field_objective().get("zone_id", "") == "basalt_chasm_chrono_rift", "Dampener moves pin to the Rift")
	_check(bool(damp_res.get("ok", false)) and OperationSynapseManager.has_synapse_dampener() and OperationSynapseManager.get_current_act() == 3, "Act II synthesizes Synapse Dampener & unlocks Act III")

	# Act III: Enter Chrono-Rift & sever all 3 Synapse Spires -> unlock Rift Heart & #093 Swarmlord (Lv. 85)
	_check(rift.try_enter_inner_chambers(), "Synapse Dampener grants access to BasaltChasmChronoRift inner chambers")
	var haven := preload("res://scenes/overworld/basalt_haven.tscn").instantiate()
	var landing := haven.get_node_or_null("SpawnMarkers/" + rift.EXIT_SPAWN_ID) as Marker2D
	_check(landing != null and landing.position.distance_to(Vector2(108, 212)) < 64, "Leave the Rift near its entrance")
	haven.free()
	var venues := preload("res://scripts/hd2d/battle_venue.gd")
	_check(venues.choose({"return_scene_path": "res://scenes/landmarks/BasaltChasmChronoRift.tscn"}, "")[0] == "rift_heart" and venues.choose({"expansion": "operation_synapse"}, "caldera_flats")[0] == "caldera", "Survey encounters stay local and spire battles keep the Rift floor")
	await _capture_png("res://_visual_check/synapse_gauntlet.png")
	_check(not rift.trigger_swarmlord_boss().ok, "Rift Heart cannot be challenged early")
	if is_instance_valid(rift.dialogue_box):
		rift.dialogue_box.close_dialogue(false)
	for spire_id in ["synapse_spire_alpha", "synapse_spire_beta", "synapse_spire_gamma"]:
		for slot in 2:
			var target := rift.ysort_entities.get_node(spire_id) as Node2D
			rift.player.position = target.position + Vector2(0, 23)
			rift.player.set_facing(Vector2.UP)
			_check(rift.player.get_detected_interactable() == target, "Actual target " + spire_id)
			var sr := rift.interact_spire(spire_id)
			var ctx: Dictionary = sr.get("payload", {})
			var sid := str(ctx.get("species_id", ""))
			_check(ctx.get("synapse_spire_id") == spire_id and bool(ctx.get("can_catch", false)), "Catchable guardian: " + sid)
			_check(not OperationSynapseManager.get_severed_spires().has(spire_id), "Approaching a guardian cannot clear a spire")
			_check(OperationSynapseManager.resolve_guardian(spire_id, sid), "Guardian cleared: " + sid)
			_check(not OperationSynapseManager.resolve_guardian(spire_id, sid), "Duplicate outcome ignored")
			if slot == 0:
				var previous := rift.player.position
				GameState.snapshot_overworld_return_state(rift.scene_file_path, previous, Vector2.UP)
				rift.queue_free()
				await _tick(2)
				rift = rift_ps.instantiate() as BasaltChasmChronoRift
				add_child(rift)
				await _tick(3)
				_check(rift.player.position.distance_to(previous) < 2.0, "Guardian return position")
				_check(rift.dialogue_box != null and rift.dialogue_box.is_dialogue_open(), "Field report on return")
				if is_instance_valid(rift.dialogue_box):
					rift.dialogue_box.close_dialogue(false)
				_check(str(OperationSynapseManager.next_guardian(spire_id).species_id) != sid, "Second guardian retained")
		_check(not rift.interact_spire(spire_id).ok, "Cannot farm a severed spire")
	_check(str(GameState.tracked_field_objective().get("detail", "")).contains("Swarmlord"), "Third spire points to the Swarmlord")
	var boss_res := rift.trigger_swarmlord_boss()
	var payload: Dictionary = boss_res.get("payload", {}) as Dictionary
	_check(
		bool(boss_res.get("ok", false)) and str(payload.get("species_id", "")) == "swarmlord" and int(payload.get("level", 0)) == 85,
		"Rift Heart triggers #093 Swarmlord (Lv. 85) apex boss encounter"
	)
	rift.queue_free()
	await _tick(3)

	# Act IV: Resolve Swarmlord -> complete epilogue -> Hive Mind Master Emblem + 5 Mythic Rift Echoes
	OperationSynapseManager.resolve_swarmlord_encounter(true)
	_check(GameState.tracked_field_objective().get("zone_id", "") == "basalt_haven", "Swarmlord sends player back to the lab")
	var ep_res := OperationSynapseManager.complete_act4_epilogue()
	_check(GameState.tracked_field_objective().is_empty(), "Epilogue clears tracking without mandatory echo hunts")
	OperationSynapseManager.complete_act4_epilogue()
	_check(int(GameState.bag.get("hive_mind_master_emblem", 0)) == 1, "Epilogue grants exactly one emblem")
	_check(
		bool(ep_res.get("ok", false)) and OperationSynapseManager.has_hive_mind_master_emblem()
		and OperationSynapseManager.get_current_act() == 4
		and OperationSynapseManager.get_mythic_rift_echoes().size() == 5,
		"Act IV awards Synapse Medal and unlocks all 5 Mythic Rift Echo hunts (Lv. 88-95)"
	)

	# 4. WorldMapUI Integration (7 violet Synapse Anomalies + 5 gold Mythic Rift Echoes)
	var map_ps := load("res://ui/WorldMapUI.tscn") as PackedScene
	var wmap := map_ps.instantiate() as WorldMapUI
	add_child(wmap)
	await _tick(6)
	var anom_m := wmap.get_active_synapse_anomaly_markers()
	var echo_m := wmap.get_active_mythic_echo_markers()
	_check(
		anom_m.size() == 7 and echo_m.size() == 5
		and wmap.find_child("SynapseAnomaly_basalt_chasm", true, false) != null
		and wmap.find_child("MythicEcho_echo_old_one_eye", true, false) != null,
		"WorldMapUI displays all 7 pulsing violet Synapse Anomaly markers & 5 gold Mythic Rift Echo markers"
	)
	await _capture_png("res://_visual_check/synapse_worldmap_markers.png")
	wmap.queue_free()
	await _tick(3)

	# 5. Paleodex Swarm Expansion (X/37) Filter Tab
	var dex := PaleodexPopup.new()
	add_child(dex)
	await _tick(4)
	dex.set_era_filter("swarm")
	await _tick(6)
	var swarm_tab_btn := dex.find_child("DexEraTab_SWARM", true, false) as Button
	var swarm_cat := dex._get_active_catalog()
	_check(
		swarm_tab_btn != null and swarm_tab_btn.text == "SWARM (10/37)" and swarm_cat.size() == 37,
		"SWARM tab counts nine captures plus the Swarmlord, excluding the sighting, and lists all 37 bio-forms"
	)
	await _capture_png("res://_visual_check/synapse_paleodex_swarm.png")
	dex.queue_free()
	await _tick(3)

	# 6. BattleArenaShowcase.tscn Spot-Check: Leviathan Base vs Behemoth [S] Shiny + [V] Signature VFX
	GameState.set_flag("battle_tutorial_completed", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("first_battle_tutorial_seen", true, false)
	GameState.set_flag("pb_tutorial_done", true, false)
	var sc_ps := load("res://scenes/debug/BattleArenaShowcase.tscn") as PackedScene
	var sc := sc_ps.instantiate() as BattleArenaShowcase
	add_child(sc)
	await _tick(8)
	# Dismiss any tutorial overlay if one auto-opened on fresh save
	var tut_overlay := sc.find_child("BattleTutorialOverlay", true, false)
	if tut_overlay is CanvasLayer:
		(tut_overlay as CanvasLayer).visible = false
	elif tut_overlay is Control:
		(tut_overlay as Control).visible = false
	var cat_idx := sc._category_keys.find("SWARM EXPANSION (37)")
	_check(cat_idx >= 0, "BattleArenaShowcase includes 'SWARM EXPANSION (37)' category")
	if cat_idx >= 0:
		# Index 0: Swarmlord — Base Leviathan + Behemoth Shiny [S] + bone_sabre_cleave [V]
		sc.set_category_and_entry(cat_idx, 0)
		await _tick(6)
		sc.toggle_shiny()
		await _tick(6)
		var vfx_sw: Dictionary = await MesozoicVFXManager.play_signature_vfx_by_id("bone_sabre_cleave", Vector2(280, 140), Vector2(110, 155), sc.arena)
		await _capture_png("res://_visual_check/synapse_showcase_swarmlord_behemoth.png")
		# Index 1: Norn Emissary — psychic_overload
		sc.set_category_and_entry(cat_idx, 1)
		await _tick(4)
		var vfx_ne: Dictionary = await MesozoicVFXManager.play_signature_vfx_by_id("psychic_overload", Vector2(280, 140), Vector2(110, 155), sc.arena)
		# Index 2: Screamer-Killer — bio_plasma_scream
		sc.set_category_and_entry(cat_idx, 2)
		await _tick(4)
		var vfx_sk: Dictionary = await MesozoicVFXManager.play_signature_vfx_by_id("bio_plasma_scream", Vector2(280, 140), Vector2(110, 155), sc.arena)
		# Index 3: Harridan — bio_titan_barrage
		sc.set_category_and_entry(cat_idx, 3)
		await _tick(6)
		var vfx_hr: Dictionary = await MesozoicVFXManager.play_signature_vfx_by_id("bio_titan_barrage", Vector2(280, 140), Vector2(110, 155), sc.arena)
		await _capture_png("res://_visual_check/synapse_showcase_harridan.png")
		_check(
			bool(vfx_sw.get("ok", false)) and bool(vfx_ne.get("ok", false))
			and bool(vfx_sk.get("ok", false)) and bool(vfx_hr.get("ok", false)),
			"BattleArenaShowcase verified Leviathan/Behemoth [S] + 3-stage [V] VFX for Swarmlord, Norn Emissary, Screamer-Killer & Harridan"
		)
	sc.queue_free()

	print("=== OPERATION SYNAPSE SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
