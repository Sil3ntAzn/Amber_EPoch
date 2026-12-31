extends Node

## Automated & Live GPU Visual Verification Suite for v1.6.6:
## Classic Pokémon Visit-Only Map Discovery + Triggered-Only Quest Display across
## BOTH [M] Expedition Kindle Map (WorldMapPopup) & Pause-Menu 5-Isle Town Map (WorldMapUI).

const OUT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _passed: int = 0
var _failed: int = 0

func _ready() -> void:
	call_deferred("_run")

func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % msg)
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [msg, ("" if detail.is_empty() else " — " + detail)])

func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw

func _snap(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := OUT_DIR + "/" + filename
		img.save_png(path)
		print("[SNAP] %s (%dx%d)" % [path, img.get_width(), img.get_height()])

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	GameState.reset_for_new_game(false)

	# =========================================================================
	# PHASE 1: BRAND-NEW GAME (TURN 1 — BEFORE TALKING TO MOM OR LEAVING TOWN)
	# =========================================================================
	var turn1_marker := GameState.get_active_story_marker()
	var turn1_quests := GameState.get_triggered_map_quests_for_zone("basalt_haven")
	_check(turn1_marker.is_empty() and turn1_quests.is_empty(),
		"Turn 1 before talking to Mom shows ZERO quests on map",
		"marker=%s quests=%s" % [str(turn1_marker), str(turn1_quests)])

	var wmp := WorldMapPopup.new()
	wmp.perform_scene_change = false
	add_child(wmp)
	await _wait_frames(8)

	# Verify only Basalt Haven is revealed; attempting to select unvisited Ochre Basin is rejected
	var rev_cnt_1 := 0
	for n in wmp.get_visible_region_nodes():
		if wmp._is_zone_revealed(str(n.get("zone_id", ""))):
			rev_cnt_1 += 1
	wmp.select_zone("ochrebasin", false)
	wmp.select_zone("amberlink_hub", false)
	await _wait_frames(3)
	var obj_card_1 := wmp.find_child("StoryObjectiveCard", true, false) as Control
	_check(rev_cnt_1 == 1 and wmp.get_selected_zone_id() == "basalt_haven" and (obj_card_1 == null or not obj_card_1.visible),
		"WorldMapPopup Turn 1 reveals strictly 1 location (Basalt Haven), rejects unvisited selection & hides quest card",
		"rev=%d sel=%s obj_vis=%s" % [rev_cnt_1, wmp.get_selected_zone_id(), str(obj_card_1.visible if obj_card_1 else false)])
	await _snap("v166_01_kindle_map_turn1_fresh.png")
	wmp.queue_free()
	await _wait_frames(3)

	var wm := (load("res://ui/WorldMapUI.tscn") as PackedScene).instantiate() as WorldMapUI
	wm.perform_scene_change = false
	add_child(wm)
	await _wait_frames(8)
	var t1_towns := wm.layer_towns.get_child_count()
	var t1_routes := wm.layer_routes.get_child_count()
	var t1_legs := wm.layer_legendaries.get_child_count()
	var t1_roam := wm.layer_roamers.get_child_count()
	var t1_story_card := wm.find_child("InspectorStoryCard", true, false)
	var t1_tel_card := wm.find_child("InspectorTelemetryCard", true, false)
	_check(t1_towns == 1 and t1_routes == 0 and t1_legs == 0 and t1_roam == 0 and t1_story_card == null and t1_tel_card == null,
		"WorldMapUI Turn 1 shows strictly 1 pin (Basalt Haven), 0 routes/legendaries/roamers & 0 quest/telemetry spoilers",
		"towns=%d routes=%d legs=%d roam=%d story=%s tel=%s" % [t1_towns, t1_routes, t1_legs, t1_roam, str(t1_story_card != null), str(t1_tel_card != null)])
	await _snap("v166_02_world_map_ui_turn1_fresh.png")
	wm.queue_free()
	await _wait_frames(3)

	# =========================================================================
	# PHASE 2: TALK TO MOM + ENTER FERNHOLLOW & ROUTE 1 + TRIGGER CHONK MISSION
	# =========================================================================
	GameState.set_flag("mom_intro_seen", true, false)
	GameState.mark_zone_visited("fernhollow", true, false)
	GameState.mark_zone_visited("route_1", false, false)
	MissionManager.accept_mission(MissionManager.MISSION_WAKE_CHONK, false)

	var mom_marker := GameState.get_active_story_marker()
	_check(str(mom_marker.get("zone_id", "")) == "basalt_haven" and str(mom_marker.get("detail", "")).contains("Route 1"),
		"Mom sends the player north to find the Professor on Route 1", str(mom_marker))
	GameState.set_flag(StoryFlags.ACT1_PROF_ROUTE1_HELP_REQUESTED, true, false)
	_check(GameState.get_active_story_marker().detail.contains("lab"), "Professor sends player back to the lab for a partner")

	var wmp2 := WorldMapPopup.new()
	wmp2.perform_scene_change = false
	add_child(wmp2)
	wmp2.select_zone("basalt_haven", false)
	await _wait_frames(8)
	var rev_cnt_2 := 0
	for n in wmp2.get_visible_region_nodes():
		if wmp2._is_zone_revealed(str(n.get("zone_id", ""))):
			rev_cnt_2 += 1
	var obj_card_2 := wmp2.find_child("StoryObjectiveCard", true, false) as Control
	_check(rev_cnt_2 == 2 and obj_card_2 != null and obj_card_2.visible,
		"WorldMapPopup reveals strictly Basalt Haven + Fernhollow (2/14) & displays triggered quest card",
		"rev=%d obj_vis=%s" % [rev_cnt_2, str(obj_card_2.visible if obj_card_2 else false)])
	await _snap("v166_03_kindle_map_mid_triggered.png")
	wmp2.queue_free()
	await _wait_frames(3)

	var wm2 := (load("res://ui/WorldMapUI.tscn") as PackedScene).instantiate() as WorldMapUI
	wm2.perform_scene_change = false
	add_child(wm2)
	wm2.set_layer_visible("routes", true)
	wm2.select_node("route_1_triassic_basin", false)
	await _wait_frames(8)
	var p2_towns := wm2.layer_towns.get_child_count()
	var p2_routes := wm2.layer_routes.get_child_count()
	var p2_story := wm2.find_child("InspectorStoryCard", true, false)
	_check(p2_towns == 2 and p2_routes == 1 and wm2.selected_node_id == "route_1_triassic_basin" and p2_story != null,
		"WorldMapUI reveals Basalt Haven + Fernhollow (2 towns) + Route 1 (1 route) & shows accepted Chonk 2.0 mission",
		"towns=%d routes=%d sel=%s story=%s" % [p2_towns, p2_routes, wm2.selected_node_id, str(p2_story != null)])
	await _snap("v166_04_world_map_ui_route1_mission.png")
	wm2.queue_free()
	await _wait_frames(3)

	# =========================================================================
	# PHASE 3: OPERATION SYNAPSE BEFORE vs AFTER LAB BRIEFING WITH VON VALENCIUS
	# =========================================================================
	GameState.is_prime_sovereign = true
	GameState.set_flag("champion_defeated", true, false)
	OperationSynapseManager.check_unlock_and_sync(false)
	var syn_before_quests := QuestManager.is_quest_active(OperationSynapseManager.QUEST_ID)
	var wm3 := (load("res://ui/WorldMapUI.tscn") as PackedScene).instantiate() as WorldMapUI
	wm3.perform_scene_change = false
	add_child(wm3)
	await _wait_frames(5)
	var anom_before := wm3.get_active_synapse_anomaly_markers().size()
	var badges_before := wm3._get_story_and_homage_badges_for_node("basalt_haven")
	var has_syn_badge_before := false
	for b in badges_before:
		if str(b.get("text", "")).to_upper().contains("SYNAPSE"):
			has_syn_badge_before = true
	_check(not syn_before_quests and anom_before == 0 and not has_syn_badge_before,
		"Operation Synapse stays hidden on map BEFORE talking to Prof. von Valencius in his Lab",
		"active=%s anom=%d badge=%s" % [str(syn_before_quests), anom_before, str(has_syn_badge_before)])

	# Now talk to Prof. Von Valencius (complete Act 1 Lab briefing) -> markers & quest appear!
	OperationSynapseManager.complete_act1_briefing()
	wm3.refresh_map_markers()
	await _wait_frames(5)
	var anom_after := wm3.get_active_synapse_anomaly_markers().size()
	var badges_after := wm3._get_story_and_homage_badges_for_node("basalt_haven")
	var has_syn_badge_after := false
	for b in badges_after:
		if str(b.get("text", "")).to_upper().contains("SYNAPSE"):
			has_syn_badge_after = true
	_check(anom_after == 7 and has_syn_badge_after,
		"After talking to von Valencius (Lab Briefing), all 7 Synapse Anomalies & quest badge appear on map",
		"anom=%d badge=%s" % [anom_after, str(has_syn_badge_after)])
	wm3.queue_free()
	await _wait_frames(2)

	var registered := PaleodexNewEntryUI._resolve_species_dex_meta("microrapt", {"types": ["Grass", "Flying"]})
	var original := GameState.get_paleodex_catalog_entry("microrapt")
	_check(registered.dex_num == original.dex_no and registered.lore == original.blurb, "Local raptors show their regional number and field notes on capture")
	var wild_rain := {"encounter": {"overworld_weather": "tropical_rain"}, "weather": GameState.Weather.SUN}
	GameState.apply_wild_encounter_weather(wild_rain)
	_check(wild_rain.weather == GameState.Weather.NONE and wild_rain.get("overworld_weather") == "tropical_rain", "The encounter's rain supersedes the independent sunny roll")

	# Contract locations share a habitat, so use the encounter's actual map.
	MissionManager.accept_mission("route1_disruption")
	var wild := {"zone_id": "route_2", "habitat_id": "cycad_trail", "encounter": {"species_id": "microrapt"}}
	GameState.battle_completed_detail.emit("win", wild)
	_check(not MissionManager.is_mission_ready("route1_disruption"), "Route 2 shares the habitat but does not complete Route 1")
	wild["zone_id"] = "route_1"
	wild["is_trainer_battle"] = true
	GameState.battle_completed_detail.emit("win", wild)
	_check(not MissionManager.is_mission_ready("route1_disruption"), "Trainer teams don't count as wild raptors")
	wild["is_trainer_battle"] = false
	GameState.battle_completed_detail.emit("catch", wild)
	_check(MissionManager.is_mission_ready("route1_disruption"), "Catching a local Microrapt completes Route 1")
	MissionManager.accept_mission("ancient_infusion")
	GameState.fossil_revived.emit("amber_claw_fossil", {"held_item": ""}, "storage_box")
	_check(not MissionManager.is_mission_ready("ancient_infusion"), "An ordinary revival does not count as an infusion")
	GameState.fossil_revived.emit("amber_claw_fossil", {"held_item": "", "revival_relic": "chrono_capacitor"}, "storage_box")
	_check(MissionManager.is_mission_ready("ancient_infusion"), "Recognize a revival relic with an empty held slot")

	print("======================================================================")
	var legacy := GameState.to_save_dict()
	legacy.bag = {"amber_ball": 10, "poke_ball": 5}
	GameState.from_save_dict(legacy)
	GameState.from_save_dict(GameState.to_save_dict())
	_check(GameState.bag.get("poke_ball") == 15 and not GameState.bag.has("amber_ball"), "Convert old Crucible and Gilded rewards into usable Poké Balls exactly once")
	print("MAP FOG-OF-WAR & TRIGGERED-QUESTS VERIFICATION: %d passed | %d failed" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)
