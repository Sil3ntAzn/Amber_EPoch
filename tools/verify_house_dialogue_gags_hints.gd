extends Node

## Master GPU & Automated Verification Suite for v1.3.5:
##  1. True 3D HD-2D Player House 1F & 2F (day & night lighting crossfade + single Sapshell)
##  2. Global Pokémon-Style Dialogue Movement Freeze (0.0px player motion during ANY dialogue/modal)
##  3. Global Pokémon-Style Spacebar / Cancel Rules (typewriter reveal -> debounce -> line-by-line; Esc never aborts)
##  4. All Gags, Static Encounters, 3D Mirrors (Shiny Ambree + Rotom Monitor), and Landmark/POI Triggers
##  5. Chonk 2.0 / Amber Flute & Spiritomb / Mission Hints in MissionManager & MissionLogUI

const OUT_DIR := "res://_visual_check"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _tick(frames: int = 4) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _wait_sec(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
	await _tick(2)


func _save_shot(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _tick(4)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
		var full_path := ProjectSettings.globalize_path("%s/%s" % [OUT_DIR, filename])
		img.save_png(full_path)
		print("[CAPTURE] Saved %s (%dx%d)" % [filename, img.get_width(), img.get_height()])


func _send_key(keycode: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	Input.parse_input_event(ev)
	await _tick(2)
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await _tick(2)


func _send_action(action_name: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action_name
	ev.pressed = true
	Input.parse_input_event(ev)
	await _tick(2)
	var ev_up := InputEventAction.new()
	ev_up.action = action_name
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await _tick(2)


func _measure_player_drift_under_input(player: OverworldPlayer, frames: int = 12) -> float:
	var start_pos := player.global_position
	Input.action_press("ui_right")
	if InputMap.has_action("move_right"):
		Input.action_press("move_right")
	for _f in range(frames):
		await get_tree().physics_frame
	Input.action_release("ui_right")
	if InputMap.has_action("move_right"):
		Input.action_release("move_right")
	await get_tree().physics_frame
	return player.global_position.distance_to(start_pos)


func _run_all() -> void:
	await _tick(3)
	print("=== AMBER EPOCH v1.3.5 VERIFICATION SUITE: HOUSE + DIALOGUE + GAGS + HINTS ===")

	GameState.reset_for_new_game(false)
	GameState.trainer_name = "Aurora"
	GameState.trainer_style = "scout_b"
	GameState.party.clear()
	GameState.party.append(GameState.create_creature("kindlony", 25))
	if TrainerSettings != null:
		# Ensure typewriter mode is active (not instant) for Spacebar reveal tests!
		TrainerSettings.instant_text_enabled = false
		TrainerSettings.set_text_speed("normal", false)
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)

	await _test_house_1f_and_2f_visuals()
	await _test_global_dialogue_freeze_and_spacebar()
	await _test_mission_catalog_hints_and_log_ui()
	await _test_route1_chonk_hints_and_3d_mirrors()
	await _test_amberlink_rotom_3d_mirror()
	await _test_landmarks_pois_and_paleodex_boatman()

	print("----------------------------------------------------------------------")
	print("v1.3.5 SUITE SUMMARY: %d PASSED | %d FAILED" % [_passed, _failed])
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	get_tree().quit(0 if _failed == 0 else 1)


func _test_house_1f_and_2f_visuals() -> void:
	print("--- [1/6] TRUE 3D HD-2D PLAYER HOUSE 1F & 2F VISUALS ---")
	# 1F Living Room & Kitchen
	var f1 := (load("res://scenes/interiors/player_house_f1_interior.tscn") as PackedScene).instantiate() as PlayerHouseF1Interior
	f1.auto_trigger_mom_intro = false
	f1.auto_save_on_mom_intro = false
	add_child(f1)
	await _tick(8)
	_check(f1.hd2d_stage != null and f1.hd2d_stage.camera.current, "1F mounts true 3D HD2DInteriorStage ('house_f1')")
	await _save_shot("v135_house_1f_hd2d.png")

	# Open Mom dialogue & capture once line 0 revealed
	f1.mom_npc.interact(f1.player)
	await _wait_sec(0.18)
	if f1.dialogue_box != null and f1.dialogue_box.is_typing():
		await _send_key(KEY_SPACE)
	await _save_shot("v135_house_1f_mom_dialogue.png")
	if f1.dialogue_box != null:
		f1.dialogue_box.close_dialogue()
	f1.queue_free()
	await _tick(4)

	# 2F Bedroom Day + Night crossfade
	var b2 := (load("res://scenes/interiors/player_bedroom_interior.tscn") as PackedScene).instantiate() as PlayerBedroomInterior
	add_child(b2)
	await _tick(8)
	_check(b2.hd2d_stage != null and b2.hd2d_stage.camera.current, "2F mounts true 3D HD2DInteriorStage ('bedroom')")
	await _save_shot("v135_house_2f_day_hd2d.png")

	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(20.5, true)
	b2._apply_time_of_day_lighting(false)
	await _tick(8)
	await _save_shot("v135_house_2f_night_hd2d.png")
	if TimeOfDayManager != null:
		TimeOfDayManager.set_world_time(10.0, true)
	b2.queue_free()
	await _tick(4)


func _test_global_dialogue_freeze_and_spacebar() -> void:
	print("--- [2/6] POKEMON DIALOGUE FREEZE & SPACEBAR / CANCEL RULES ---")
	var f1 := (load("res://scenes/interiors/player_house_f1_interior.tscn") as PackedScene).instantiate() as PlayerHouseF1Interior
	f1.auto_trigger_mom_intro = false
	f1.auto_save_on_mom_intro = false
	add_child(f1)
	await _tick(6)

	var p := f1.player
	p.global_position = Vector2(184.0, 146.0)
	p.set_movement_locked(false)
	await _tick(2)

	# A. Verify player CAN move freely when no dialogue is open
	var free_dist := await _measure_player_drift_under_input(p, 10)
	_check(free_dist >= 6.0, "Player walks freely when no dialogue is open", "moved=%.1fpx" % free_dist)
	p.global_position = Vector2(184.0, 146.0)
	await _tick(2)

	# B. Test HD2DDialogueBox: freeze + open debounce + Spacebar reveal + advance debounce + Esc non-abort + clean close
	var cb_fired := [false]
	var dlg := HD2DDialogueBox.instantiate_in(f1)
	dlg.open_dialogue(
		"PROF. VON VALENCIUS",
		PackedStringArray([
			"Line one is deliberately quite long so the typewriter is still revealing characters when Spacebar is pressed mid-sentence!",
			"Line two confirms that pressing Spacebar again advances cleanly to the second message without ever terminating early.",
			"Line three is the final line — pressing Spacebar after it reveals closes the box cleanly and restores movement!",
		]),
		func() -> void: cb_fired[0] = true,
		null,
		"valencius",
		null # Intentionally pass null to verify auto-locking active OverworldPlayer!
	)
	await _tick(2)

	# Verify player is 100% frozen during HD2DDialogueBox even though lock_player was omitted!
	var frozen_dist := await _measure_player_drift_under_input(p, 12)
	_check(
		frozen_dist == 0.0 and p.is_dialogue_or_modal_blocking(),
		"OverworldPlayer stays 100% frozen during HD2DDialogueBox (even with null lock_player)",
		"drift=%.2fpx" % frozen_dist
	)

	# Verify open debounce + Spacebar while typing reveals line 0 WITHOUT closing or advancing!
	await _wait_sec(0.16)
	var was_typing_0 := dlg.is_typing()
	await _send_key(KEY_SPACE)
	_check(
		was_typing_0 and dlg.is_dialogue_open() and not dlg.is_typing() and dlg.get_line_index() == 0,
		"Spacebar mid-typewriter ONLY finishes line 0 and stays open (never skips or closes mid-way!)",
		"was_typing=%s line_idx=%d open=%s" % [str(was_typing_0), dlg.get_line_index(), str(dlg.is_dialogue_open())]
	)

	# Immediate second Spacebar within 0.12s debounce MUST NOT skip line 0!
	await _send_key(KEY_SPACE)
	_check(
		dlg.is_dialogue_open() and dlg.get_line_index() == 0,
		"Immediate double-Spacebar within 0.12s post-reveal debounce does NOT skip line 0",
		"line_idx=%d" % dlg.get_line_index()
	)

	# Pressing Escape (ui_cancel) mid-dialogue MUST NOT abort or close dialogue!
	await _wait_sec(0.15)
	await _send_key(KEY_ESCAPE)
	_check(
		dlg.is_dialogue_open() and dlg.get_line_index() == 0,
		"Pressing ESC / ui_cancel mid-dialogue NEVER aborts or closes HD2DDialogueBox",
		"line_idx=%d open=%s" % [dlg.get_line_index(), str(dlg.is_dialogue_open())]
	)

	# After debounce expires, Spacebar advances cleanly to line 1!
	await _send_key(KEY_SPACE)
	_check(
		dlg.is_dialogue_open() and dlg.get_line_index() == 1,
		"Spacebar after debounce cleanly advances to line 1",
		"line_idx=%d open=%s" % [dlg.get_line_index(), str(dlg.is_dialogue_open())]
	)

	# Escape on line 1 ALSO does not close!
	await _wait_sec(0.16)
	await _send_key(KEY_ESCAPE)
	_check(
		dlg.is_dialogue_open() and dlg.get_line_index() == 1,
		"Pressing ESC on line 1 keeps dialogue open on line 1"
	)

	# Reveal line 1 -> advance to line 2 -> reveal line 2 -> close!
	if dlg.is_typing():
		await _send_key(KEY_SPACE)
		await _wait_sec(0.15)
	await _send_key(KEY_SPACE) # -> line 2
	_check(dlg.is_dialogue_open() and dlg.get_line_index() == 2, "Advances cleanly to final line 2")
	await _wait_sec(0.16)
	if dlg.is_typing():
		await _send_key(KEY_SPACE)
		await _wait_sec(0.15)
	await _send_key(KEY_SPACE) # -> close!
	await _tick(3)
	_check(
		not dlg.is_dialogue_open() and cb_fired[0] and not p.is_dialogue_or_modal_blocking(),
		"Final Spacebar closes HD2DDialogueBox cleanly, fires callback & unlocks player"
	)
	dlg.queue_free()

	# C. Test DynamicLoreNPC: player frozen + Esc does not abort + Spacebar reveals without closing
	var lore_npc := DynamicLoreNPC.new()
	lore_npc.npc_name = "TEST SCHOLAR"
	var test_lines := [
		"The first lore sentence has plenty of text so we can verify Spacebar only reveals it rather than closing.",
		"The second lore sentence proves multi-line DynamicLoreNPC never drops mid-conversation.",
	]
	lore_npc.dialogue_by_act = { 1: test_lines, 2: test_lines, 3: test_lines, 4: test_lines }
	lore_npc.flag_override_dialogue = {}
	f1.add_child(lore_npc)
	await _tick(2)
	lore_npc.interact(p)
	await _tick(2)
	var lore_drift := await _measure_player_drift_under_input(p, 10)
	_check(lore_drift == 0.0 and lore_npc.is_dialogue_open(), "Player 100% frozen during DynamicLoreNPC dialogue", "drift=%.2fpx" % lore_drift)
	await _wait_sec(0.16)
	await _send_key(KEY_ESCAPE)
	_check(lore_npc.is_dialogue_open() and lore_npc.get_current_line_index() == 0, "ESC never aborts DynamicLoreNPC mid-dialogue")
	await _send_key(KEY_SPACE) # finish line 0
	_check(lore_npc.is_dialogue_open() and lore_npc.get_current_line_index() == 0, "Spacebar finishes typing DynamicLoreNPC line 0 without closing")
	await _wait_sec(0.15)
	await _send_key(KEY_SPACE) # -> line 1
	_check(lore_npc.is_dialogue_open() and lore_npc.get_current_line_index() == 1, "Spacebar advances DynamicLoreNPC to line 1")
	await _wait_sec(0.16)
	if lore_npc.is_dialogue_typing():
		await _send_key(KEY_SPACE)
		await _wait_sec(0.15)
	await _send_key(KEY_SPACE) # close
	await _tick(2)
	_check(not lore_npc.is_dialogue_open(), "DynamicLoreNPC closes cleanly after final line")
	lore_npc.queue_free()

	# D. Test ClassicHomagePayloads.show_choice_modal freezes player!
	var modal := ClassicHomagePayloads.show_choice_modal(
		f1, "TEST CHOICE", "SUBTITLE", "Choose an option.", "YES", "NO", Callable(), Callable()
	)
	await _tick(2)
	var modal_drift := await _measure_player_drift_under_input(p, 10)
	_check(modal_drift == 0.0 and p.is_dialogue_or_modal_blocking(), "Player 100% frozen during ClassicHomagePayloads choice modal", "drift=%.2fpx" % modal_drift)
	if is_instance_valid(modal):
		modal.queue_free()
	await _tick(3)

	# E. Test AmberDialogueBox (scripts/view/dialogue_box.gd) registers & freezes player!
	var legacy_dlg := AmberDialogueBox.new()
	f1.add_child(legacy_dlg)
	await _tick(2)
	legacy_dlg.open_lines([
		{ "char_id": "valencius", "text": "First amber line for freeze verification." },
		{ "char_id": "valencius", "text": "Second amber line." },
	], false)
	await _tick(2)
	var amb_drift := await _measure_player_drift_under_input(p, 10)
	_check(amb_drift == 0.0 and legacy_dlg.is_open(), "Player 100% frozen during AmberDialogueBox", "drift=%.2fpx" % amb_drift)
	await _send_key(KEY_ESCAPE)
	_check(legacy_dlg.is_open(), "ESC never aborts AmberDialogueBox")
	legacy_dlg._close_dialogue()
	legacy_dlg.queue_free()
	await _tick(3)

	# Verify movement unlocked again after all dialogues closed!
	var restored_dist := await _measure_player_drift_under_input(p, 10)
	_check(restored_dist >= 6.0 and not p.is_dialogue_or_modal_blocking(), "Player movement restores cleanly after closing all dialogues", "moved=%.1fpx" % restored_dist)

	f1.queue_free()
	await _tick(4)


func _test_route1_chonk_hints_and_3d_mirrors() -> void:
	print("--- [3/6] ROUTE 1: CHONK 2.0 HINT, AMBER FLUTE MISSION & SHINY AMBREE 3D MIRROR ---")
	GameState.has_amber_flute = false
	GameState.sleeping_snorlax_resolved = false
	GameState.set_flag("chonk_2_0_caught", false, false)
	GameState.set_flag("shiny_ambree_caught", false, false)
	GameState.set_flag("quest_shiny_ambree_started", false, false)
	if MissionManager != null:
		MissionManager.reset_all_missions()

	var r1 := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate()
	add_child(r1)
	await _tick(10)

	var chonk := r1.find_child("ChonkRoadblock", true, false) as ChonkRoadblock
	var flute_shrine := r1.find_child("AmberFluteShrineRoute1", true, false) as OverworldHomageEvent2D
	var hint_sign := r1.find_child("Route1ChonkFluteHintSign", true, false)
	var ambree := r1.find_child("ShinyAmbreeRoute1", true, false) as ShinyAmbreeEncounter
	var stage := r1.get_node_or_null("HD2DOverworldStage") as HD2DOverworldStage
	var ambree_3d := stage.get_node_or_null("HD2DShinyAmbree_ShinyAmbreeRoute1") as Node3D if stage != null else null
	var p := r1.find_child("OverworldPlayer", true, false) as OverworldPlayer

	_check(
		chonk != null and flute_shrine != null and hint_sign != null and ambree != null,
		"Route 1 has ChonkRoadblock, AmberFluteShrineRoute1, Route1ChonkFluteHintSign & ShinyAmbreeRoute1"
	)
	# Activate The Gilded Kit quest flag and verify ShinyAmbreeRoute1 + its 3D mirror appear live!
	GameState.set_flag("quest_shiny_ambree_started", true, false)
	await _tick(4)
	_check(
		ambree_3d != null and ambree_3d.visible,
		"ShinyAmbreeRoute1 has a live visible 3D HD-2D mirror in HD2DOverworldStage"
	)

	# Frame Shiny Ambree 3D mirror and capture screenshot!
	if p != null and ambree != null:
		p.global_position = ambree.global_position + Vector2(0.0, 26.0)
		p.set_facing(Vector2.UP)
		await _tick(8)
		await _save_shot("v135_route1_shiny_ambree_3d.png")

	# Interact with ChonkRoadblock BEFORE picking up Amber Flute -> verify hint dialogue + mission_wake_chonk auto-tracked!
	if p != null and chonk != null:
		p.global_position = chonk.global_position + Vector2(-42.0, 12.0)
		p.set_facing(Vector2.RIGHT)
		await _tick(6)
		chonk.perform_scene_change = false
		var res: Dictionary = chonk.interact(p)
		var msg := str(res.get("message", ""))
		_check(
			bool(res.get("blocked_by_flute", false))
			and msg.to_upper().find("AMBER FLUTE") != -1
			and msg.to_lower().find("northwest") != -1,
			"Sleeping Chonk 2.0 gives clear Amber Flute + northwest clearing hint",
			msg
		)
		_check(
			MissionManager != null and MissionManager.is_mission_active(MissionManager.MISSION_WAKE_CHONK),
			"Interacting with Chonk 2.0 auto-activates mission_wake_chonk in MissionManager"
		)
		await _wait_sec(0.18)
		await _send_key(KEY_SPACE) # Reveal full line 0 crisply for screenshot!
		await _tick(3)
		await _save_shot("v135_chonk_hint_dialogue.png")
		# Dismiss any open HD2DDialogueBox cleanly
		for ch in chonk.get_children():
			if ch is HD2DDialogueBox:
				(ch as HD2DDialogueBox).close_dialogue()
		await _tick(3)

	# Pick up Amber Flute -> verify mission_wake_chonk advances to progress >= 1!
	if flute_shrine != null:
		var fl_res: Dictionary = flute_shrine.interact(p, "accept")
		_check(
			GameState.has_amber_flute and bool(fl_res.get("ok", false)) and str(fl_res.get("item", "")) == "amber_flute",
			"AmberFluteShrineRoute1 grants Amber Flute cleanly"
		)
		var prog: int = MissionManager.get_mission_progress(MissionManager.MISSION_WAKE_CHONK) if MissionManager != null else 0
		_check(
			prog >= 1,
			"Picking up Amber Flute advances mission_wake_chonk to Stage 1 (Return to Chonk 2.0!)",
			"progress=%d" % prog
		)
		for ch in flute_shrine.get_children():
			if ch is HD2DDialogueBox:
				(ch as HD2DDialogueBox).close_dialogue()
		if get_tree() != null and get_tree().root != null:
			for ch in get_tree().root.get_children():
				if ch is HD2DDialogueBox:
					(ch as HD2DDialogueBox).close_dialogue()
		await _tick(2)

	# Verify Static Chonk 2.0 50% shiny rate across 400 samples
	var chonk_shiny_hits := 0
	for _t in range(400):
		if bool(ClassicHomagePayloads.build_chonk_roadblock_payload().get("is_shiny", false)):
			chonk_shiny_hits += 1
	_check(
		absf(ChonkSpeciesDB.STATIC_SHINY_CHANCE - 0.50) < 0.0001 and chonk_shiny_hits >= 150 and chonk_shiny_hits <= 250,
		"Static Chonk 2.0 encounter rolls dedicated 50%% shiny chance",
		"%d/400 (%.1f%%)" % [chonk_shiny_hits, float(chonk_shiny_hits) * 0.25]
	)

	# Resolve Chonk 2.0 -> verify mission_wake_chonk auto-completes!
	GameState.resolve_homage_event_outcome("sleeping_snorlax", "caught")
	_check(
		MissionManager != null and MissionManager.is_mission_completed(MissionManager.MISSION_WAKE_CHONK),
		"Resolving Chonk 2.0 auto-completes mission_wake_chonk"
	)
	if MissionManager != null:
		MissionManager.dismiss_active_toast()

	r1.queue_free()
	await _tick(4)


func _test_amberlink_rotom_3d_mirror() -> void:
	print("--- [4/6] CENTRAL STATION: PRESERVATION SOCIETY ROTOM MONITOR 3D MIRROR ---")
	GameState.set_flag("rotom_outpost_caught", false, false)
	var hub := (load("res://scenes/overworld/amberlink_hub.tscn") as PackedScene).instantiate()
	add_child(hub)
	await _tick(10)

	var rotom := hub.find_child("TeamTalonRotomMonitor", true, false) as RotomMonitorEncounter
	var stage := hub.get_node_or_null("HD2DOverworldStage") as HD2DOverworldStage
	var rotom_3d := stage.get_node_or_null("HD2DRotomMonitor_TeamTalonRotomMonitor") as Node3D if stage != null else null
	var p := hub.find_child("OverworldPlayer", true, false) as OverworldPlayer

	_check(
		rotom != null and rotom_3d != null and rotom_3d.visible,
		"TeamTalonRotomMonitor has a live visible 3D HD-2D CRT mirror in AmberLink Hub"
	)
	if p != null and rotom != null:
		p.global_position = rotom.global_position + Vector2(0.0, 28.0)
		p.set_facing(Vector2.UP)
		await _tick(6)
		await _save_shot("v135_amberlink_rotom_3d.png")

	hub.queue_free()
	await _tick(4)


func _test_landmarks_pois_and_paleodex_boatman() -> void:
	print("--- [5/6] LANDMARK / POI TRIGGERS & PALEODEX BOATMAN PROGRESS ---")
	# 1. SparkcragSanctum (Ancient Ruin Volcarona + live hint bar)
	var sanctum := (load("res://scenes/landmarks/SparkcragSanctum.tscn") as PackedScene).instantiate() as SparkcragSanctum
	add_child(sanctum)
	await _tick(4)
	_check(sanctum.find_child("LandmarkActionHintBar", true, false) != null, "SparkcragSanctum displays live bottom action hint bar")
	var v_res: Dictionary = sanctum.interact_ruin_volcarona(false)
	_check(bool(v_res.get("ok", false)) and int(v_res.get("level", 0)) >= 35, "SparkcragSanctum Ancient Ruin Volcarona battle triggers cleanly")
	sanctum.queue_free()
	await _tick(3)

	# 2. ObsidianOssuary (Hallowed Cairn -> Odd Keystone hint + mission_spiritomb_cairn!)
	GameState.has_odd_keystone = false
	GameState.spiritomb_cairn_resolved = false
	var ossuary := (load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene).instantiate() as ObsidianOssuary
	add_child(ossuary)
	await _tick(4)
	_check(ossuary.find_child("LandmarkActionHintBar", true, false) != null, "ObsidianOssuary displays live bottom action hint bar")
	var c_res: Dictionary = ossuary.interact_hallowed_cairn("", false)
	_check(
		bool(c_res.get("needs_keystone", false))
		and MissionManager != null and MissionManager.is_mission_active(MissionManager.MISSION_SPIRITOMB_CAIRN),
		"ObsidianOssuary Hallowed Cairn gives Odd Keystone hint & activates mission_spiritomb_cairn"
	)
	ossuary.queue_free()
	await _tick(3)

	# 3. KindleMuseum (Wielder Volo + Curator hint)
	var museum := (load("res://scenes/pois/KindleMuseum.tscn") as PackedScene).instantiate() as KindleMuseum
	add_child(museum)
	await _tick(4)
	var volo_locked: Dictionary = museum.interact_volo("accept")
	_check(not bool(volo_locked.get("ok", true)) and str(volo_locked.get("reason", "")) == "volo_not_visible", "KindleMuseum Volo reports clear unlock requirement before Champion/Plate")
	museum.queue_free()
	await _tick(3)

	# 4. HearthstoneMessHall (1-Star Noticeboard Gag + Daily Guest CHALLENGE button!)
	var mess := (load("res://scenes/pois/HearthstoneMessHall.tscn") as PackedScene).instantiate() as HearthstoneMessHall
	add_child(mess)
	await _tick(4)
	mess.open_daily_mess_hall_menu()
	await _tick(2)
	var has_challenge_btn := mess.find_child("ChallengeGuestBtn_0", true, false) != null
	var gag_msg: String = mess.inspect_noticeboard()
	_check(
		has_challenge_btn and not gag_msg.is_empty() and mess.find_child("LandmarkActionHintBar", true, false) != null,
		"HearthstoneMessHall has clickable CHALLENGE buttons, live Noticeboard gag & bottom hint bar"
	)
	mess.queue_free()
	await _tick(3)

	# 5. Paleodex Boatman exact regional count
	var total_reg := GameState.get_regional_paleodex_total_count()
	var caught_reg := GameState.get_regional_paleodex_caught_count()
	_check(total_reg > 0 and caught_reg >= 0 and caught_reg <= total_reg, "GameState reports exact Regional Paleodex progress (%d / %d)" % [caught_reg, total_reg])


func _test_mission_catalog_hints_and_log_ui() -> void:
	print("--- [6/6] MISSION CATALOG HINTS & [J] MISSION LOG UI ---")
	var missing_hints: Array[String] = []
	for mid in MissionManager.MISSION_CATALOG.keys():
		var spec: Dictionary = MissionManager.MISSION_CATALOG[mid]
		if str(spec.get("hint", "")).strip_edges().is_empty():
			missing_hints.append(str(mid))
	_check(
		missing_hints.is_empty(),
		"100%% of missions in MissionManager.MISSION_CATALOG have actionable 'hint' text (%d missions)" % MissionManager.MISSION_CATALOG.size(),
		"missing=%s" % str(missing_hints)
	)

	# Activate mission_wake_chonk + a Guild mission and capture MissionLogUI screenshot!
	MissionManager.reset_all_missions()
	GameState.has_amber_flute = false
	GameState.sleeping_snorlax_resolved = false
	MissionManager.discover_chonk_hint_mission(false)
	MissionManager.accept_mission("basalt_harvest", false)

	var log_ui := MissionLogUI.new()
	add_child(log_ui)
	await _tick(6)

	var hint_labels: Array[Node] = []
	for nd in log_ui.find_children("MissionHintLabel", "Label", true, false):
		hint_labels.append(nd)
	_check(
		hint_labels.size() >= 2,
		"MissionLogUI renders visible MissionHintLabel entries on active mission cards",
		"hint_labels=%d" % hint_labels.size()
	)
	await _save_shot("v135_mission_log_hints.png")
	log_ui.queue_free()
	await _tick(3)
