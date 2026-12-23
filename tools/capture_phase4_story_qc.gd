extends Node

## Phase 4 Story Overhaul & Narrative Polish QC Capture Script
## (res://tools/capture_phase4_story_qc.gd)
## Captures 3 apples-to-apples live-GPU scenes into _visual_check/phase_4/:
##   01_dialogue_box_character_voice.png  (Unified bronze-and-navy HD2DDialogueBox with Rival Vex voice, role pill & pagination)
##   02_lore_tablet_environmental.png     (3D Carved Glowing Ancient Amber Lore Tablet stele + chronicle dialogue)
##   03_badge_reactive_npc.png            (Town NPC reacting dynamically to player's live Emblem count & story flags)

var _tag: String = "before"
var _out_dir: String = ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.substr(6).strip_edges().to_lower()
	var env_tag := OS.get_environment("PHASE4_TAG").strip_edges().to_lower()
	if not env_tag.is_empty():
		_tag = env_tag
	_out_dir = ProjectSettings.globalize_path("res://_visual_check/phase_4")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	call_deferred("_run")


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		var path := _out_dir.path_join(filename)
		var err := img.save_png(path)
		print("[PHASE4_QC] Saved %s (%dx%d err=%d)" % [path, img.get_width(), img.get_height(), err])


func _run() -> void:
	print("=== PHASE 4 STORY & NARRATIVE QC (%s) ===" % _tag.to_upper())
	GameState.reset_for_new_game(false, "user://phase4_qc_tmp_save.json")
	var mon0 := GameState.create_creature("kindlony", 36, "jolly")
	mon0["moves"] = ["flamethrower", "flame_charge", "quick_attack", "protect"]
	GameState.party = [mon0]
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("lab_intro_complete", true, false)
	GameState.set_flag("act1_birch_rescue_complete", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("first_battle_tutorial_done", true, false)
	if TimeOfDayManager != null:
		TimeOfDayManager.is_paused = true
		if TimeOfDayManager.has_method("set_time_hours"):
			TimeOfDayManager.set_time_hours(16.0)
	if WeatherManager != null and WeatherManager.has_method("set_weather"):
		WeatherManager.set_weather("clear", true)
	if TrainerSettings != null:
		TrainerSettings.set_text_speed("instant", false)

	# 1. Unified Bronze-and-Navy HD2DDialogueBox (res://ui/dialogue_box.tscn) — Rival Vex Character Voice
	var bh_ps := load("res://scenes/overworld/basalt_haven.tscn") as PackedScene
	var bh := bh_ps.instantiate()
	add_child(bh)
	await _wait_frames(10)
	if bh.has_node("YSortEntities/OverworldPlayer"):
		(bh.get_node("YSortEntities/OverworldPlayer") as Node2D).position = Vector2(352.0, 276.0)
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	await _wait_frames(8)

	var dlg := HD2DDialogueBox.instantiate_in(self)
	dlg.open_dialogue(
		"Rival Vex",
		PackedStringArray([
			"The Syndicate didn't just steal amber—Vespera tested stasis on my family's partner. Next time we clash, I won't hold back.",
			"Meet me past Ochrebasin. Let's see whose bond outlasts the Accord."
		]),
		Callable(),
		null,
		"vex"
	)
	await _wait_frames(10)
	await _snap("%s_01_dialogue_box_character_voice.png" % _tag)
	dlg.close_dialogue(false)
	dlg.queue_free()
	await _wait_frames(4)

	# 2. Environmental Storytelling — Ancient Amber Lore Tablet Stele in Basalt Haven Plaza!
	if bh.has_node("YSortEntities/OverworldPlayer"):
		(bh.get_node("YSortEntities/OverworldPlayer") as Node2D).position = Vector2(288.0, 256.0)
	await _wait_frames(8)
	var tablet_node := bh.get_node_or_null("YSortEntities/BasaltAccordLoreTablet")
	if tablet_node != null and tablet_node.has_method("interact"):
		tablet_node.call("interact")
		await _wait_frames(10)
	else:
		var tdlg := HD2DDialogueBox.instantiate_in(self)
		tdlg.open_dialogue(
			"BASALT HAVEN SIGN",
			PackedStringArray(["BASALT HAVEN — A Peaceful Starter Village Where Ancient Sparks Awaken."]),
			Callable()
		)
		await _wait_frames(10)
		await _snap("%s_02_lore_tablet_environmental.png" % _tag)
		tdlg.close_dialogue(false)
		tdlg.queue_free()
		tablet_node = null
	if tablet_node != null:
		await _snap("%s_02_lore_tablet_environmental.png" % _tag)
		if tablet_node.has_method("_close_dialogue"):
			tablet_node.call("_close_dialogue", false)
	bh.queue_free()
	await _wait_frames(5)

	# 3. Badge- & Story-Flag-Reactive Town NPC in Ochrebasin (4 Emblems + Act 2 Syndicate Logs!)
	GameState.cleared_apex_trials = ["trial_01_taro", "trial_02_mirei", "trial_03_garrick", "trial_04_soren"]
	GameState.set_flag("cleared_trial_01_taro", true, false)
	GameState.set_flag("syndicate_act2_ashcradle_cleared", true, false)
	var ob_ps := load("res://scenes/overworld/ochrebasin.tscn") as PackedScene
	var ob := ob_ps.instantiate()
	add_child(ob)
	await _wait_frames(10)
	if ob.has_node("YSortEntities/OverworldPlayer"):
		(ob.get_node("YSortEntities/OverworldPlayer") as Node2D).position = Vector2(396.0, 304.0)
	if HUDToastManager != null:
		HUDToastManager.dismiss_all()
	await _wait_frames(8)
	var guide_npc := ob.get_node_or_null("YSortEntities/OchrebasinQuarryGuide")
	if guide_npc != null and guide_npc.has_method("interact"):
		guide_npc.call("interact")
	await _wait_frames(10)
	await _snap("%s_03_badge_reactive_npc.png" % _tag)
	if guide_npc != null and guide_npc.has_method("_close_dialogue"):
		guide_npc.call("_close_dialogue", false)
	ob.queue_free()
	await _wait_frames(4)

	# 4. Continuity & Unique Portrait Verification (14 unique Warden + Syndicate portraits + Battle Dialogue Routing + Fernhollow Warden Mirei live box)
	var cast_keys := [
		"warden_taro", "warden_mirei", "warden_garrick", "warden_soren",
		"warden_yara", "warden_cael", "warden_orin", "warden_draka",
		"vespera", "director_kael", "admin_korr", "admin_sera", "admin_petra", "admin_voss",
	]
	var uniq_paths: Dictionary = {}
	var loaded_ok := 0
	for ck in cast_keys:
		var pp := BW2CharacterSprite.resolve_portrait_path(ck)
		var tex := BW2CharacterSprite.load_portrait(ck)
		if not pp.is_empty() and tex != null:
			loaded_ok += 1
			uniq_paths[pp] = ck
	var bdb := ArenaBattleScene.load_battle_dialogue_db()
	var encs: Dictionary = bdb.get("encounters", {}) as Dictionary
	var route_ok := 0
	var route_checks := [
		{ "trial_id": "trial_01_taro" },
		{ "trial_id": "trial_02_mirei" },
		{ "trial_id": "trial_03_garrick" },
		{ "trial_id": "trial_04_soren" },
		{ "trial_id": "trial_05_yara" },
		{ "trial_id": "trial_06_cael" },
		{ "trial_id": "trial_07_orin" },
		{ "trial_id": "trial_08_draka" },
		{ "trainer_id": "director_vespera" },
		{ "trainer_id": "rival_vex_sparkcrag" },
		{ "trainer_id": "rival_vex_champion" },
	]
	for rc in route_checks:
		var did := ArenaBattleScene.resolve_battle_dialogue_id(rc)
		if not did.is_empty() and encs.has(did):
			route_ok += 1
	print("[CONTINUITY_VERIFY] portraits_loaded=%d/14 unique_portraits=%d/14 battle_routes=%d/11" % [loaded_ok, uniq_paths.size(), route_ok])

	var fh_ps := load("res://scenes/overworld/fernhollow.tscn") as PackedScene
	if fh_ps != null:
		var fh := fh_ps.instantiate()
		add_child(fh)
		await _wait_frames(10)
		if fh.has_node("YSortEntities/OverworldPlayer"):
			(fh.get_node("YSortEntities/OverworldPlayer") as Node2D).position = Vector2(410.0, 198.0)
		if HUDToastManager != null:
			HUDToastManager.dismiss_all()
		await _wait_frames(6)
		var mirei := fh.get_node_or_null("YSortEntities/StoryNPC_WardenMireiFernhollow")
		if mirei != null and mirei.has_method("interact"):
			mirei.call("interact")
			await _wait_frames(10)
			await _snap("%s_04_warden_mirei_unique_portrait.png" % _tag)
			if mirei.has_method("_close_dialogue"):
				mirei.call("_close_dialogue", false)
		fh.queue_free()
		await _wait_frames(4)

	print("=== PHASE 4 STORY & NARRATIVE QC (%s) COMPLETE ===" % _tag.to_upper())
	get_tree().quit(0)
