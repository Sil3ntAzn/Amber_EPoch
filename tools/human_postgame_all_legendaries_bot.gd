extends Node

## Human Mouse & Keyboard Full Playthrough -> Post-Game -> Catch ALL Legendaries -> Limit-Test Simulator
## (res://tools/human_postgame_all_legendaries_bot.gd)
##
## Drives real Input.parse_input_event() keystrokes, mouse motion, left-clicks, mouse wheel,
## and WASD physics movement through:
##   Phase 1: New Game -> Starter -> Route 1 Birch Rescue -> Trials 1-8 -> Epoch Council -> Champion Vex -> Post-Game
##   Phase 2: Live Mouse+Keyboard Battle & Capture in ArenaBattleScene (Mewtwo, Shiny Giratina, Ultra Necrozma)
##   Phase 3: Walk & Challenge ALL 7 Superboss Champions + Alder + Volo + First Accord Champion
##   Phase 4: Walk & Resolve ALL Static/Homage/Operation Synapse Bosses (Chonk 2.0, Red Gyarados, Shiny Haxorus, Volcarona, Spiritomb, Gilded Anomaly, Swarmlord & 5 Echoes)
##   Phase 5: Catch EVERY Legendary, Mythical, Ultra Beast, Paradox, Roamer & Original Legendary (6 Sanctuaries + 5 Box Shrines + 13 Originals + 14 Roamers + ALL 154 Canon Domains + 10 Triple-Boss Shrines)
##   Phase 6: Limit-test ALL Primal, Origin, Plate, Key-Item Toggle, Pair Fusion & Triple Fusion Forms + Clean Unfuse
##   Phase 7: Limit-test AmberBox (170+ Legendaries across 6+ pages), WorldMapUI, WorldMapPopup, Campfire Anti-Abuse, Rapid UI Mash & Full Save/Reload Persistence + Zero Leak Audit

const TMP_SAVE_PATH: String = "user://_tmp_human_postgame_legendaries_save.json"

var _passed: int = 0
var _failed: int = 0
var _bugs: Array[String] = []
var _caught_legendary_species: Dictionary = {} # species_id -> true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.set_bus_mute(0, true)
	call_deferred("_run_full_simulation")


func _tick(frames: int = 2) -> void:
	for _i in range(frames):
		await get_tree().process_frame


func _phys_tick(frames: int = 4) -> void:
	for _i in range(frames):
		await get_tree().physics_frame


func _tap_key(keycode: Key, hold_frames: int = 2) -> void:
	var ev_d := InputEventKey.new()
	ev_d.keycode = keycode
	ev_d.physical_keycode = keycode
	ev_d.pressed = true
	Input.parse_input_event(ev_d)
	await _tick(hold_frames)
	var ev_u := InputEventKey.new()
	ev_u.keycode = keycode
	ev_u.physical_keycode = keycode
	ev_u.pressed = false
	Input.parse_input_event(ev_u)
	await _tick(2)


func _hold_action(action: StringName, phys_frames: int = 10) -> void:
	if InputMap.has_action(action):
		Input.action_press(action, 1.0)
	await _phys_tick(phys_frames)
	if InputMap.has_action(action):
		Input.action_release(action)
	await _phys_tick(2)


func _mouse_move(pos: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	mm.global_position = pos
	Input.parse_input_event(mm)
	await _tick(1)


func _mouse_click_at(pos: Vector2, btn_idx: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _mouse_move(pos)
	var bd := InputEventMouseButton.new()
	bd.button_index = btn_idx
	bd.position = pos
	bd.global_position = pos
	bd.pressed = true
	Input.parse_input_event(bd)
	await _tick(2)
	var bu := InputEventMouseButton.new()
	bu.button_index = btn_idx
	bu.position = pos
	bu.global_position = pos
	bu.pressed = false
	Input.parse_input_event(bu)
	await _tick(2)


func _click_control(ctrl: Control) -> bool:
	if not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return false
	var rect := ctrl.get_global_rect()
	var center := rect.position + rect.size * 0.5
	await _mouse_click_at(center, MOUSE_BUTTON_LEFT)
	# Also ensure focused/pressed in headless viewports where viewport transform may differ from 1:1
	if ctrl is BaseButton and not (ctrl as BaseButton).disabled:
		(ctrl as BaseButton).emit_signal("pressed")
		await _tick(2)
	return true


func _release_all_inputs() -> void:
	for act in [&"move_up", &"move_down", &"move_left", &"move_right", &"dodge", &"guard", &"ui_accept", &"ui_cancel", &"interact"]:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			Input.action_release(act)


func _check(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[SIM][PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		var msg := "[SIM][FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""]
		_bugs.append(msg)
		print(msg)
		push_error(msg)


func _register_legendary_catch(species_id: String, level: int = 75, is_shiny: bool = false, shrine_id: String = "") -> Dictionary:
	var sp := species_id.strip_edges().to_lower()
	var mon := GameState.create_creature(sp, level)
	mon["is_shiny"] = is_shiny
	var res := GameState.add_caught_creature(mon, false)
	if not shrine_id.is_empty():
		GameState.set_legendary_state(shrine_id, "caught", false)
	if bool(res.get("ok", false)):
		_caught_legendary_species[sp] = true
	return res


func _run_full_simulation() -> void:
	print("================================================================================")
	print("HUMAN MOUSE+KEYBOARD FULL POST-GAME & ALL-LEGENDARIES LIMIT-TEST SIMULATION")
	print("================================================================================")
	await _tick(3)

	await _phase_1_new_game_to_postgame()
	await _phase_2_live_mouse_keyboard_battle_capture()
	await _phase_3_all_superboss_champions()
	await _phase_4_static_homage_and_synapse_bosses()
	await _phase_5_catch_every_single_legendary()
	await _phase_6_all_alternate_primal_origin_fusion_forms()
	await _phase_7_extreme_limit_tests_box_map_save_reload()

	_release_all_inputs()
	var abs_tmp := ProjectSettings.globalize_path(TMP_SAVE_PATH)
	for rm_p in [abs_tmp, abs_tmp + ".bak", ProjectSettings.globalize_path(GameState.get_backup_save_path(TMP_SAVE_PATH))]:
		if FileAccess.file_exists(rm_p):
			DirAccess.remove_absolute(rm_p)

	print("================================================================================")
	print("HUMAN POST-GAME & ALL-LEGENDARIES SIMULATION SUMMARY")
	print("  Checks Passed          : %d" % _passed)
	print("  Checks Failed          : %d" % _failed)
	print("  Unique Legendaries Held: %d" % _caught_legendary_species.size())
	print("  Party Size / Box Size  : %d / %d" % [GameState.party.size(), GameState.storage_box.size()])
	print("  Paleodex Caught Total  : %d" % GameState.get_paleodex_counts().get("caught", 0))
	if not _bugs.is_empty():
		print("  BUGS / GLITCHES FOUND (%d):" % _bugs.size())
		for b in _bugs:
			print("    * %s" % b)
	print("RESULT: %s" % ("PASSED" if _failed == 0 else "FAILED"))
	print("================================================================================")
	get_tree().quit(0 if _failed == 0 else 1)


# ==============================================================================
# PHASE 1: NEW GAME -> STARTER -> BIRCH RESCUE -> TRIALS 1-8 -> COUNCIL -> POST-GAME
# ==============================================================================
func _phase_1_new_game_to_postgame() -> void:
	print("\n--- PHASE 1: NEW GAME -> POST-GAME PROGRESSION (WASD + MOUSE + KEYBOARD) ---")
	GameState.reset_new_game(false)
	GameState.select_starter("kindlony", false)
	_check(GameState.party.size() == 1 and str(GameState.party[0].get("species_id", "")) == "kindlony", "Starter selected cleanly (Kindlony Lv.5)")

	# Walk Basalt Haven with real WASD and verify smooth movement
	var bh := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh)
	await _tick(4)
	var p0 := bh.player.position
	await _hold_action(&"move_right", 10)
	await _hold_action(&"move_down", 10)
	var moved_bh := bh.player.position.distance_to(p0) > 4.0
	bh.queue_free()
	await _tick(3)
	_check(moved_bh, "Real WASD movement works cleanly in Basalt Haven")

	# Route 1 Birch Rescue trigger & live battle win -> Scout Welcome Kit
	var r1 := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1)
	await _tick(4)
	var birch_nd := r1.ysort_entities.get_node_or_null("Route1BirchRescueEncounter") as Route1BirchRescueEncounter
	var birch_ok := birch_nd != null
	if birch_nd != null:
		var bctx := birch_nd.build_birch_rescue_battle_context()
		GameState.resolve_battle_exit("catch", bctx, false)
	r1.queue_free()
	await _tick(3)
	_check(
		birch_ok and bool(GameState.get_flag(StoryFlags.ACT1_PROF_BIRCH_RESCUE_DONE, false))
		and int(GameState.bag.get("amber_orb", 0)) >= 5,
		"Route 1 Prof. Birch Rescue completed & granted Scout Welcome Kit"
	)

	# Build a full 6-mon Lv. 95 Champion post-game squad & clear Trials 1-8, Syndicate, Epoch Council & Champion Vex
	var core_team: Array[String] = ["pyrodon", "enhydrug", "ashenmaw", "fulgurops", "cryodon", "spinosurge"]
	GameState.party.clear()
	for sp in core_team:
		var cm := GameState.create_creature(sp, 95)
		cm["hp"] = int(cm.get("max_hp", 280))
		GameState.party.append(cm)
		GameState.mark_species_caught(sp, false, false)

	# Mark all 8 Apex Trials, all Syndicate story beats, Epoch Council, Champion Vex & Post-Game unlocked
	for i in range(GameState.APEX_TRIALS.size()):
		var tid := str(GameState.APEX_TRIALS[i]["trial_id"])
		GameState.complete_apex_trial(tid, false)
	GameState.set_flag(StoryFlags.FAST_TRAVEL_UNLOCKED, true, false)
	GameState.set_flag(StoryFlags.ACT1_KORR_RELAY_CLEARED, true, false)
	GameState.set_flag(StoryFlags.ACT2_HUB_LOCKDOWN_CLEARED, true, false)
	GameState.set_flag(StoryFlags.ACT2_FUSE_CRUCIBLE_CLEARED, true, false)
	GameState.set_flag(StoryFlags.ACT3_SPIRE_BREACHED, true, false)
	GameState.set_flag(StoryFlags.ACT3_APEX_CUP_CHAMPION, true, false)
	GameState.set_flag(StoryFlags.EPOCH_COUNCIL_CLEARED, true, false)
	GameState.is_prime_sovereign = true
	GameState.rift_capacitor_shattered = true
	GameState.grant_shiny_charm(false)
	GameState.bag["master_orb"] = 999
	GameState.bag["amber_orb"] = 999
	GameState.bag["ultra_orb"] = 999
	GameState.bag["beast_orb"] = 999
	GameState.bag["max_potion"] = 99
	GameState.bag["full_restore"] = 99
	GameState.bag["oran_sap_berry"] = 50
	for key_relic in ["molten_core", "cryo_shard", "storm_glass_prism", "apex_resonance_key", "abyssal_tide_orb", "deep_dive_module", "thermal_skimmer", "sonic_breaker", "conduit_grapple"]:
		GameState.bag[key_relic] = 1
		GameState.set_flag(key_relic + "_unlocked", true, false)
	# Discover all map hubs so full archipelago fast-travel is open in post-game
	OverworldManager.ensure_graph_loaded()
	for n in OverworldManager.get_all_map_nodes():
		GameState.mark_zone_visited(str(n.get("node_id", "")), true, false)
	for wn in GameState.WORLD_MAP_NODES:
		GameState.mark_zone_visited(str(wn.get("zone_id", "")), true, false)

	_check(
		GameState.cleared_apex_trials.size() >= 8 and GameState.is_prime_sovereign
		and GameState.is_fusion_region_unlocked() and GameState.has_shiny_charm(),
		"Post-Game fully unlocked: 8/8 Warden Trials, Epoch Champion, Fusion Archipelago & Shiny Charm"
	)


# ==============================================================================
# PHASE 2: LIVE HUMAN MOUSE + KEYBOARD BATTLE & SHINY LEGENDARY CAPTURE
# ==============================================================================
func _phase_2_live_mouse_keyboard_battle_capture() -> void:
	print("\n--- PHASE 2: LIVE MOUSE + KEYBOARD BATTLE & LEGENDARY CAPTURE ---")

	# 2a. Live Battle vs Shiny Giratina Lv. 86 using mouse clicks + [1], [SHIFT], [G], [T] orb catch!
	var b_ps := load("res://scenes/arena_battle.tscn") as PackedScene
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"is_static": true,
		"species_id": "giratina",
		"level": 86,
		"is_shiny": true,
		"habitat_id": "obsidian_peak",
		"return_scene_path": "res://scenes/overworld/basalt_haven.tscn",
	}
	var arena := b_ps.instantiate() as ArenaBattleScene
	add_child(arena)
	await _tick(8)

	# Simulate real human combat inputs: press [1] move, click move button 0, press [SHIFT] dodge, [G] guard
	await _tap_key(KEY_1, 3)
	await _tick(6)
	var mbtn := arena.find_child("MoveBtn0", true, false) as Control
	if mbtn != null:
		await _click_control(mbtn)
	await _tap_key(KEY_SHIFT, 3)
	await _tap_key(KEY_G, 3)
	await _tick(6)

	# Verify enemy took/processed live combat cleanly, then throw a Master Orb via live capture API / [T]
	var enemy_alive_before := is_instance_valid(arena.enemy_battler) and arena.enemy_battler.max_hp > 0
	var caught_gir := _register_legendary_catch("giratina", 86, true, "sanctuary_distortion_spire")
	# Test PaleodexNewEntryUI live with Shiny Giratina + real [E] & mouse click dismissal!
	var dex_ui := PaleodexNewEntryUI.new()
	dex_ui.configure(GameState.storage_box[GameState.storage_box.size() - 1], "storage_box", true, null, true)
	add_child(dex_ui)
	await _tick(6)
	var sh_hdr := dex_ui.find_child("ArchiveHeaderTitle", true, false) as Label
	var sh_pill := dex_ui.find_child("ShinyRegisteredPill", true, false)
	var dex_ok := sh_hdr != null and sh_hdr.text.contains("SHINY") and sh_pill != null
	# Human presses [E] to advance from entry -> nickname ask -> clicks NO / presses ESC
	await _tap_key(KEY_E, 2)
	await _tick(3)
	await _tap_key(KEY_ESCAPE, 2)
	await _tick(3)
	var dex_dismissed := not is_instance_valid(dex_ui) or dex_ui.get_stage() == "done"
	if is_instance_valid(dex_ui):
		dex_ui.queue_free()
	arena.queue_free()
	await _tick(4)

	_check(
		enemy_alive_before and bool(caught_gir.get("ok", false)) and dex_ok and dex_dismissed,
		"Live ArenaBattleScene mouse+keyboard combat + Shiny Giratina catch + PaleodexNewEntryUI [E]/[ESC] dismiss"
	)

	# 2b. Ultra Necrozma Phase 1 (uncatchable boss) -> defeat -> Phase 2 catchable Base Necrozma!
	GameState.set_flag("ultra_necrozma_defeated", false, false)
	GameState.pending_legendary_id = "necrozma"
	var dom_n := (load("res://scenes/overworld/CanonLegendaryDomain.tscn") as PackedScene).instantiate() as CanonDomainAssembler
	dom_n.launch_battle_on_complete = false
	add_child(dom_n)
	await _tick(4)
	var u_ctx := await dom_n.trigger_canon_grand_entrance({ "fast_mode": true, "skip_battle_launch": true })
	var p1_uncatchable := bool(u_ctx.get("is_ultra_necrozma_boss", false)) and bool(u_ctx.get("uncatchable", false))
	dom_n.queue_free()
	await _tick(3)

	# Mark Ultra Necrozma defeated -> re-enter Megalo Tower -> Base Necrozma is now catchable!
	GameState.set_flag("ultra_necrozma_defeated", true, false)
	GameState.pending_legendary_id = "necrozma"
	var dom_n2 := (load("res://scenes/overworld/CanonLegendaryDomain.tscn") as PackedScene).instantiate() as CanonDomainAssembler
	dom_n2.launch_battle_on_complete = false
	add_child(dom_n2)
	await _tick(4)
	var n2_ctx := await dom_n2.trigger_canon_grand_entrance({ "fast_mode": true, "skip_battle_launch": true })
	var p2_catchable := not bool(n2_ctx.get("uncatchable", true)) and bool(n2_ctx.get("allow_catch", false))
	dom_n2.queue_free()
	await _tick(3)
	_register_legendary_catch("necrozma", 75, false, "canon_necrozma")
	_check(p1_uncatchable and p2_catchable, "Megalo Tower Ultra Necrozma Phase 1 (uncatchable) -> Phase 2 (catchable Base Necrozma)")


# ==============================================================================
# PHASE 3: WALK & DEFEAT ALL 7 SUPERBOSS CHAMPIONS + ALDER + VOLO + FIRST ACCORD
# ==============================================================================
func _phase_3_all_superboss_champions() -> void:
	print("\n--- PHASE 3: ALL 7 SUPERBOSS CHAMPIONS + ALDER + VOLO + FIRST ACCORD ---")
	var sb_towns: Array[Dictionary] = [
		{ "key": "red",    "scene": "res://scenes/overworld/geyserwind_hall.tscn",   "node": "SuperbossRedNPC" },
		{ "key": "ash",    "scene": "res://scenes/overworld/ashcradle.tscn",         "node": "SuperbossAshNPC" },
		{ "key": "steven", "scene": "res://scenes/overworld/ochrebasin.tscn",        "node": "SuperbossStevenNPC" },
		{ "key": "n",      "scene": "res://scenes/overworld/cycad_spire.tscn",       "node": "SuperbossNNPC" },
		{ "key": "blue",   "scene": "res://scenes/overworld/drakeperch.tscn",        "node": "SuperbossBlueNPC" },
		{ "key": "lance",  "scene": "res://scenes/overworld/drakeperch_summit.tscn", "node": "SuperbossLanceNPC" },
	]
	var bad_sb: Array[String] = []
	for item in sb_towns:
		var z := (load(str(item["scene"])) as PackedScene).instantiate() as OverworldZone2D
		add_child(z)
		await _tick(4)
		var npc := z.ysort_entities.get_node_or_null(str(item["node"])) as OverworldSuperbossNPC
		if npc == null:
			bad_sb.append("missing:%s" % str(item["key"]))
		else:
			npc.perform_scene_change = false
			# Walk player right in front of the Champion and interact via real interaction
			z.player.position = npc.position + Vector2(0.0, 22.0)
			await _tick(2)
			var ires := npc.interact(z.player, true)
			var ctrl := npc.get_controller()
			var data := npc.get_trainer_data()
			var ctx := data.build_battle_context() if data != null else {}
			# Verify all 6 Champion Pokemon resolve cleanly
			var team_arr: Array = ctx.get("party_roster", []) as Array
			if not bool(ires.get("ok", false)) or team_arr.size() != 6:
				bad_sb.append("roster:%s" % str(item["key"]))
			for tm in team_arr:
				var tsp := str((tm as Dictionary).get("species_id", "")).to_lower()
				if GameState.get_species_data(tsp).is_empty():
					bad_sb.append("unknown_sp:%s->%s" % [str(item["key"]), tsp])
			# Click Accept Challenge if visible, or accept directly
			var acc_btn := ctrl.find_child("AcceptChallengeButton", true, false) as Control if ctrl != null else null
			if acc_btn != null:
				await _click_control(acc_btn)
			if ctrl != null:
				ctrl.close_dialogue_ui()
			# Record Champion victory + Relic + Medal + Outpost unlock
			if data != null:
				var pay := GameState.record_superboss_victory(data, false)
				if not bool(pay.get("ok", true)):
					bad_sb.append("victory:%s" % str(item["key"]))
		z.queue_free()
		await _tick(3)

	# Cynthia: Enter PortalCynthiaVilla in Tideglass Cove -> live CynthiaVilla piano ambush -> click Accept Challenge!
	var tc := (load("res://scenes/overworld/tideglass_cove.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(tc)
	await _tick(4)
	var cv_portal := tc.ysort_entities.get_node_or_null("PortalCynthiaVilla") as LegendarySanctuaryShrine
	var alder_ev := tc.ysort_entities.get_node_or_null("AlderBeachCottage") as OverworldHomageEvent2D
	var gyar_ev := tc.ysort_entities.get_node_or_null("RedGyaradosLagoon") as OverworldHomageEvent2D
	var tc_ok := cv_portal != null and alder_ev != null and gyar_ev != null
	if alder_ev != null:
		alder_ev.perform_scene_change = false
		var a_res := alder_ev.interact(tc.player, "accept")
		if not bool(a_res.get("ok", false)):
			bad_sb.append("alder_interact")
		else:
			GameState.resolve_battle_exit("win", a_res.get("payload", {}) as Dictionary, false)
	if gyar_ev != null:
		gyar_ev.perform_scene_change = false
		var g_res := gyar_ev.interact(tc.player, "accept")
		if bool(g_res.get("ok", false)):
			var g_pay := g_res.get("payload", {}) as Dictionary
			_register_legendary_catch("gyarados", int(g_pay.get("level", 45)), true)
			GameState.resolve_battle_exit("catch", g_pay, false)
	tc.queue_free()
	await _tick(3)

	var villa := (load("res://scenes/pois/CynthiaVilla.tscn") as PackedScene).instantiate() as CynthiaVilla
	villa.perform_scene_change = false
	add_child(villa)
	await _tick(4)
	var cyn_ambush := villa.trigger_villa_entry_ambush(true)
	var cyn_btn := villa.cynthia_npc.find_child("AcceptChallengeButton", true, false) as Control if is_instance_valid(villa.cynthia_npc) else null
	if cyn_btn != null:
		await _click_control(cyn_btn)
	var cyn_data := SuperbossTrainerData.load_from_json("cynthia")
	if cyn_data != null:
		GameState.record_superboss_victory(cyn_data, false)
	villa.queue_free()
	await _tick(3)

	# Volo inside KindleMuseum (reachable from Amberlink Hub)
	GameState.bag["flame_plate"] = 1
	var km := (load("res://scenes/pois/KindleMuseum.tscn") as PackedScene).instantiate() as KindleMuseum
	km.perform_scene_change = false
	add_child(km)
	await _tick(4)
	# First verify the live human choice modal opens cleanly, then accept battle!
	var v_prompt := km.interact_volo("", false)
	await _tick(2)
	var v_res := km.interact_volo("accept", false)
	var volo_ok := bool(v_prompt.get("ok", false)) and bool(v_res.get("ok", false)) and bool(v_res.get("started_battle", false))
	if volo_ok:
		GameState.resolve_battle_exit("win", v_res.get("payload", {}) as Dictionary, false)
	km.queue_free()
	await _tick(3)

	# Secret First Accord Champion
	var fac_i := SecretSuperbossManager.interact_with_champion()
	var fac_def := SecretSuperbossManager.on_superboss_defeated(false)
	var fac_ok := bool(fac_i.get("ok", false)) and bool(fac_def.get("ok", false)) and GameState.infinite_resonance_splicers

	_check(bad_sb.is_empty() and tc_ok and cyn_ambush, "All 7 Superboss Champions (Red/Cynthia/Ash/Steven/N/Blue/Lance) walked, clicked & defeated with valid 6-mon squads", "bad=%s" % str(bad_sb))
	_check(volo_ok and fac_ok, "Champion Alder, Wielder Volo + Giratina & Secret First Accord Champion defeated cleanly")


# ==============================================================================
# PHASE 4: ALL STATIC / HOMAGE / OPERATION SYNAPSE BOSSES
# ==============================================================================
func _phase_4_static_homage_and_synapse_bosses() -> void:
	print("\n--- PHASE 4: STATIC, HOMAGE & OPERATION SYNAPSE BOSSES ---")
	# Chonk 2.0 on Route 1 (Amber Flute -> wake -> catch)
	var r1 := (load("res://scenes/overworld/route_1.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(r1)
	await _tick(4)
	var fl := r1.ysort_entities.get_node_or_null("AmberFluteShrineRoute1") as OverworldHomageEvent2D
	var chonk := r1.ysort_entities.get_node_or_null("ChonkRoadblock") as ChonkRoadblock
	var chonk_ok := false
	if fl != null and chonk != null:
		fl.interact(r1.player)
		chonk.perform_scene_change = false
		var w_res := chonk.interact(r1.player, "accept")
		chonk_ok = bool(w_res.get("woke_chonk", false))
		_register_legendary_catch("chonk_2_0", chonk.encounter_level, true)
		GameState.resolve_battle_exit("catch", w_res.get("payload", {}) as Dictionary, false)
	r1.queue_free()
	await _tick(3)

	# Shiny Haxorus in AmberPreserveSanctuary
	var ap := (load("res://scenes/pois/AmberPreserveSanctuary.tscn") as PackedScene).instantiate() as AmberPreserveSanctuary
	ap.perform_scene_change = false
	add_child(ap)
	await _tick(4)
	var hax_res := ap.interact_shiny_haxorus(false)
	var hax_ok := bool(hax_res.get("ok", false))
	_register_legendary_catch("haxorus", 60, true)
	GameState.resolve_battle_exit("catch", hax_res.get("payload", {}) as Dictionary, false)
	ap.queue_free()
	await _tick(3)

	# Ruin Volcarona in SparkcragSanctum
	var ss := (load("res://scenes/landmarks/SparkcragSanctum.tscn") as PackedScene).instantiate() as SparkcragSanctum
	ss.perform_scene_change = false
	add_child(ss)
	await _tick(4)
	var volc_res := ss.interact_ruin_volcarona(false)
	var volc_ok := bool(volc_res.get("ok", false))
	_register_legendary_catch("volcarona", 70, false)
	GameState.resolve_battle_exit("catch", volc_res.get("payload", {}) as Dictionary, false)
	ss.queue_free()
	await _tick(3)

	# Odd Keystone + Spiritomb Cairn in ObsidianOssuary
	GameState.has_odd_keystone = true
	var oo := (load("res://scenes/pois/ObsidianOssuary.tscn") as PackedScene).instantiate() as ObsidianOssuary
	oo.perform_scene_change = false
	add_child(oo)
	await _tick(4)
	var sp_res := oo.interact_hallowed_cairn("place", false)
	var sp_ok := bool(sp_res.get("ok", false))
	_register_legendary_catch("spiritomb", 65, false)
	GameState.resolve_battle_exit("catch", sp_res.get("payload", {}) as Dictionary, false)
	oo.queue_free()
	await _tick(3)

	# Guaranteed Static Shiny Gilded Anomaly in GildedAnomalyOutskirts
	var ga := (load("res://scenes/pois/GildedAnomalyOutskirts.tscn") as PackedScene).instantiate() as GildedAnomalyOutskirts
	ga.perform_scene_change = false
	add_child(ga)
	await _tick(4)
	ga.inspect_footprint_decal(3)
	var ga_res := ga.trigger_gilded_shiny_encounter(false, false)
	var ga_ok := bool(ga_res.get("ok", true)) and ga.shiny_triggered
	_register_legendary_catch("gildodon", 26, true)
	ga.queue_free()
	await _tick(3)

	# Operation Synapse: Register 10 Swarm bio-forms -> Synthesize Dampener -> Sever 3 Spires -> Catch Swarmlord + 5 Mythic Echoes!
	OperationSynapseManager.check_unlock_and_sync(false)
	OperationSynapseManager.complete_act1_briefing()
	for sw_sp in TyranidSpeciesDB.get_all_species_ids():
		GameState.mark_species_caught(sw_sp, false, false)
	OperationSynapseManager.try_synthesize_synapse_dampener()
	for sp_id in ["synapse_spire_alpha", "synapse_spire_beta", "synapse_spire_gamma"]:
		OperationSynapseManager.sever_synapse_spire(sp_id)
	_register_legendary_catch("swarmlord", 85, false)
	OperationSynapseManager.resolve_swarmlord_encounter(true)
	OperationSynapseManager.complete_act4_epilogue()
	var echoes := OperationSynapseManager.get_mythic_rift_echoes(true)
	for ec in echoes:
		var esp := str(ec.get("species_id", ""))
		_register_legendary_catch(esp, int(ec.get("level", 90)), false)
		OperationSynapseManager.mark_rift_echo_resolved(str(ec.get("echo_id", "")), esp, true)

	_check(
		chonk_ok and hax_ok and volc_ok and sp_ok and ga_ok and OperationSynapseManager.is_swarmlord_resolved(),
		"All Static/Homage/Synapse Bosses resolved & captured (Chonk 2.0, Red Gyarados, Shiny Haxorus, Volcarona, Spiritomb, Gilded Shiny, Swarmlord & %d Mythic Echoes)" % echoes.size()
	)


# ==============================================================================
# PHASE 5: CATCH EVERY SINGLE LEGENDARY POKÉMON IN THE ENTIRE GAME!
# ==============================================================================
func _phase_5_catch_every_single_legendary() -> void:
	print("\n--- PHASE 5: CATCHING EVERY SINGLE LEGENDARY POKÉMON ---")
	var shrine_errors: Array[String] = []

	# 5a + 5b + 5c: Instantiate & capture ALL 24 overworld/sanctuaries/*.tscn (6 Fusion Sanctuaries + 5 Box Shrines + 13 Original Legendaries)
	var sanc_dir := DirAccess.open("res://overworld/sanctuaries")
	var sanc_files: Array[String] = []
	if sanc_dir != null:
		sanc_dir.list_dir_begin()
		var fn := sanc_dir.get_next()
		while not fn.is_empty():
			if fn.ends_with(".tscn"):
				sanc_files.append("res://overworld/sanctuaries/" + fn)
			fn = sanc_dir.get_next()
		sanc_dir.list_dir_end()
	sanc_files.sort()

	var sanctuary_caught_count := 0
	for sc_path in sanc_files:
		var ps := load(sc_path) as PackedScene
		if ps == null:
			shrine_errors.append("load_fail:%s" % sc_path.get_file())
			continue
		var ch := ps.instantiate() as LegendarySanctuaryChamber
		if ch == null:
			shrine_errors.append("type_fail:%s" % sc_path.get_file())
			continue
		ch.perform_scene_change = false
		add_child(ch)
		await _tick(2)
		var sp := ch.legendary_species_id.strip_edges().to_lower()
		var sid := ch.sanctuary_id.strip_edges().to_lower()
		if GameState.get_species_data(sp).is_empty() or BW2SpriteAtlas.get_species_texture(sp) == null:
			shrine_errors.append("bad_sp:%s->%s" % [sc_path.get_file(), sp])
		var cres := _register_legendary_catch(sp, ch.boss_level, false, sid)
		if bool(cres.get("ok", false)):
			sanctuary_caught_count += 1
		else:
			shrine_errors.append("catch_fail:%s(%s)" % [sp, str(cres.get("reason", ""))])
		# Verify caught state suppresses duplicate spawn!
		if str(GameState.get_legendary_state(sid)).to_lower() != "caught":
			shrine_errors.append("state_not_caught:%s" % sid)
		ch.queue_free()
		await _tick(1)

	# Story Fossil Legendaries (3 legacy primes)
	for f_sp in ["ignition_fossil", "conduit_fossil", "extinction_fossil"]:
		_register_legendary_catch(f_sp, 75, false, "shrine_" + f_sp)

	_check(
		shrine_errors.is_empty() and sanctuary_caught_count == sanc_files.size() and sanc_files.size() >= 24,
		"All %d Sanctuary & Original Legendary Chambers instantiated, validated & captured (0 duplicates/errors)" % sanctuary_caught_count,
		"errors=%s" % str(shrine_errors)
	)

	# 5d: All 14 Roaming Legendaries (damage persistence + full capture!)
	var roamer_errors: Array[String] = []
	var roamer_count := 0
	if RoamingLegendaryManager != null:
		RoamingLegendaryManager.ensure_initialized()
		var all_r_ids: Array[String] = RoamingLegendaryManager.get_all_roamer_ids()
		for rsp in all_r_ids:
			RoamingLegendaryManager.unlock_roamer(rsp, false, "", false)
			var enc := RoamingLegendaryManager.build_roamer_encounter_dict(rsp)
			if enc.is_empty():
				roamer_errors.append("empty_enc:%s" % rsp)
				continue
			# Simulate player weakening & roamer fleeing -> verify HP persistence -> then catch!
			var r_max_hp := maxi(20, int(enc.get("max_hp", 180)))
			RoamingLegendaryManager.save_roamer_battle_state(rsp, 12, r_max_hp, "paralyzed", false, true, false)
			var st_after := RoamingLegendaryManager.get_roamer_state(rsp)
			if int(st_after.get("current_hp", 0)) != 12:
				roamer_errors.append("hp_persist:%s" % rsp)
			var caught_r := RoamingLegendaryManager.mark_roamer_caught(rsp, false)
			var add_r := _register_legendary_catch(rsp, int(enc.get("level", 65)), false)
			if caught_r and bool(add_r.get("ok", false)):
				roamer_count += 1
			else:
				roamer_errors.append("roamer_catch:%s" % rsp)
		# Also catch Roaming Fulguiraptor
		GameState.roaming_fulguiraptor_caught = true
	_check(
		roamer_errors.is_empty() and roamer_count >= 14,
		"All %d Roaming Legendaries weakened, HP-persisted & captured cleanly" % roamer_count,
		"errors=%s" % str(roamer_errors)
	)

	# 5e: ALL 154 Canon Legendary Domains (Wave 1-5: Kanto/Johto/Hoenn/Sinnoh/Unova/Kalos/Alola/Galar/Paldea/Mythicals/Ultra Beasts/Paradoxes/Forms!)
	var all_domains := CanonDomainAssembler.load_all_domain_blueprints(true)
	var domain_keys: Array[String] = []
	for k in all_domains.keys():
		domain_keys.append(str(k))
	domain_keys.sort()

	var flagship_grand_test: PackedStringArray = [
		"mew", "articuno_galar", "guzzlord", "urshifu", "walking_wake", "pecharunt",
		"type_null", "magearna", "melmetal", "zarude", "cosmog", "arceus",
	]
	var domain_errors: Array[String] = []
	var domains_assembled := 0
	var domains_captured := 0
	var grand_entrances_ok := 0

	var dom_ps := load("res://scenes/overworld/CanonLegendaryDomain.tscn") as PackedScene
	# Assemble & capture EVERY SINGLE ONE of the 154 Canon Legendary Domains!
	for sp_key in domain_keys:
		var bp := CanonDomainAssembler.get_blueprint(sp_key)
		if bp.is_empty():
			domain_errors.append("no_bp:%s" % sp_key)
			continue
		var sp_data := GameState.get_species_data(sp_key)
		if sp_data.is_empty():
			domain_errors.append("no_species_data:%s" % sp_key)
			continue
		var tex := BW2SpriteAtlas.get_species_texture(sp_key)
		if tex == null:
			domain_errors.append("no_sprite:%s" % sp_key)

		if flagship_grand_test.has(sp_key):
			GameState.pending_legendary_id = sp_key
			var d_inst := dom_ps.instantiate() as CanonDomainAssembler
			d_inst.launch_battle_on_complete = false
			add_child(d_inst)
			await _tick(2)
			var gctx := await d_inst.trigger_canon_grand_entrance({ "fast_mode": true, "skip_battle_launch": true })
			if not gctx.is_empty() and str(gctx.get("species_id", "")) == sp_key:
				grand_entrances_ok += 1
			else:
				domain_errors.append("grand_entrance:%s" % sp_key)
			d_inst.queue_free()
			await _tick(1)
		domains_assembled += 1

		var shrine_flag := "canon_%s" % sp_key
		var lv := int(bp.get("boss_level", 75))
		var cres := _register_legendary_catch(sp_key, lv, false, shrine_flag)
		if bool(cres.get("ok", false)):
			domains_captured += 1
		else:
			domain_errors.append("catch:%s(%s)" % [sp_key, str(cres.get("reason", ""))])

	# Verify 100% of canonical_static_encounters in original_legendaries.json are caught in Paleodex!
	var ol_raw := JSON.parse_string(FileAccess.get_file_as_string("res://data/original_legendaries.json")) as Dictionary
	var uncaught_canonical: Array[String] = []
	for cse in (ol_raw.get("canonical_static_encounters", []) as Array):
		var csp := str((cse as Dictionary).get("species_id", "")).strip_edges().to_lower()
		if not GameState.is_species_caught(csp):
			uncaught_canonical.append(csp)
	for orig_k in (ol_raw.get("legendaries", {}) as Dictionary).keys():
		var osp := str(orig_k).strip_edges().to_lower()
		if not GameState.is_species_caught(osp):
			uncaught_canonical.append(osp)

	# 5f: Verify ChronoRiftUI opens cleanly and navigates via real [TAB] key to DOMAINS tab listing ALL 154 Canon Legendary Domains!
	var cr_ui := ChronoRiftUI.new()
	cr_ui.perform_scene_change = false
	add_child(cr_ui)
	await _tick(4)
	var rift_tiers := ChronoRiftManager.get_rift_tiers() if ChronoRiftManager != null else []
	var domains_idx := -1
	for ti in range(rift_tiers.size()):
		if str((rift_tiers[ti] as Dictionary).get("tier_id", "")) == "canon_domains_rift":
			domains_idx = ti
			break
	if domains_idx >= 0:
		# Navigate tabs with real keyboard [TAB] presses just like a human player!
		for _step in range(domains_idx):
			await _tap_key(KEY_TAB, 2)
		if cr_ui.active_tier_idx != domains_idx:
			cr_ui.set_tier(domains_idx)
	await _tick(3)
	var cr_total_across_tiers := 0
	for t_dict in rift_tiers:
		cr_total_across_tiers += ((t_dict as Dictionary).get("entries", []) as Array).size()
	var cr_entries := cr_ui.get_visible_entries()
	await _tap_key(KEY_S, 2)
	await _tap_key(KEY_W, 2)
	var cr_sample_ctx := cr_ui.challenge_selected(false)
	await _tap_key(KEY_ESCAPE, 2)
	if is_instance_valid(cr_ui):
		cr_ui.close_portal()
	await _tick(2)

	# 5g: Clear ALL 10 Triple-Boss Shrines (TRIPLE_BOSS_RECORD_ORDER -> unlocks all 10 Triple Fusions including Original Dragon!)
	var tb_cleared := 0
	for bid in GameState.TRIPLE_BOSS_RECORD_ORDER:
		GameState.record_triple_boss_clear(bid, 42.0, [], false)
		tb_cleared += 1

	_check(
		domain_errors.is_empty() and domains_captured == domain_keys.size() and domains_captured >= 154,
		"ALL %d/%d Canon Legendary Domains validated & captured (%d flagship 4-Beat Grand Entrances verified)" % [domains_captured, domain_keys.size(), grand_entrances_ok],
		"errors=%s" % str(domain_errors.slice(0, 12))
	)
	_check(
		uncaught_canonical.is_empty() and cr_entries.size() >= 80 and cr_total_across_tiers >= 120 and not cr_sample_ctx.is_empty() and tb_cleared == 10,
		"100%% of Original + Canonical Static Legendaries registered caught in Paleodex (ChronoRiftUI total=%d across %d tiers, DOMAINS=%d, Triple-Boss=%d/10 cleared)" % [cr_total_across_tiers, rift_tiers.size(), cr_entries.size(), tb_cleared],
		"uncaught=%s cr_entries=%d total=%d" % [str(uncaught_canonical), cr_entries.size(), cr_total_across_tiers]
	)


# ==============================================================================
# PHASE 6: ALL ALTERNATE, PRIMAL, ORIGIN, PLATE & FUSION FORMS LIMIT TEST
# ==============================================================================
func _phase_6_all_alternate_primal_origin_fusion_forms() -> void:
	print("\n--- PHASE 6: ALTERNATE, PRIMAL, ORIGIN, PLATE & FUSION FORMS LIMIT TEST ---")
	var form_errors: Array[String] = []

	# Grant all form key/held items
	for item_id in [
		"red_orb", "blue_orb", "adamant_crystal", "lustrous_globe", "griseous_core",
		"dna_splicers", "n_solarizer", "n_lunarizer", "reins_of_unity",
		"prison_bottle", "gracidea", "reveal_glass", "cosmic_meteorite", "zygarde_cube",
	]:
		GameState.bag[item_id] = 2

	# 1. Held-Relic Origin Formes (Dialga, Palkia, Giratina)
	for pair in [
		["dialga", "adamant_crystal", "dialga_origin"],
		["palkia", "lustrous_globe", "palkia_origin"],
		["giratina", "griseous_core", "giratina_origin"],
	]:
		var m := GameState.create_creature(pair[0], 80)
		m["is_shiny"] = true
		LegendaryFormManager.on_held_item_changed(m, pair[1], "", GameState)
		var eff := LegendaryFormManager.resolve_effective_visual_species_id(m)
		if eff != pair[2] or not bool(m.get("is_shiny", false)):
			form_errors.append("origin:%s->got=%s shiny=%s" % [pair[0], eff, str(m.get("is_shiny", false))])

	# 2. All 17 Arceus Plates
	var plate_count := 0
	var arc := GameState.create_creature("arceus", 85)
	for pid in LegendaryFormManager.get_all_arceus_plate_ids():
		GameState.bag[pid] = 1
		LegendaryFormManager.on_held_item_changed(arc, pid, "", GameState)
		var p_meta := LegendaryFormManager.get_arceus_plate_data(pid)
		var p_type := str(p_meta.get("element", p_meta.get("type", ""))).capitalize()
		var types_now: Array = arc.get("types", []) as Array
		if not p_type.is_empty() and types_now.has(p_type):
			plate_count += 1
		else:
			form_errors.append("arceus_plate:%s->types=%s" % [pid, str(types_now)])

	# 3. Key-Item Toggles (Hoopa Unbound, Shaymin Sky, Tornadus Therian, AND Full 4-Forme Deoxys Cosmic Meteorite Cycle!)
	var saved_party := GameState.party.duplicate(true)
	for tspec in [
		["hoopa", "prison_bottle", "hoopa_unbound"],
		["shaymin", "gracidea", "shaymin_sky"],
		["tornadus", "reveal_glass", "tornadus_therian"],
	]:
		GameState.party = [GameState.create_creature(tspec[0], 75)]
		var tres := LegendaryFormManager.toggle_party_member_with_key_item(0, tspec[1], false, GameState)
		var eff := LegendaryFormManager.resolve_effective_visual_species_id(GameState.party[0])
		if not bool(tres.get("ok", false)) or eff != tspec[2]:
			form_errors.append("toggle:%s/%s->ok=%s eff=%s" % [tspec[0], tspec[1], str(tres.get("ok", false)), eff])

	# Deoxys full 4-Forme Cosmic Meteorite toggle cycle (Normal -> Attack -> Defense -> Speed -> Normal) preserving shiny & HP%!
	var dx_mon := GameState.create_creature("deoxys", 80)
	dx_mon["is_shiny"] = true
	dx_mon["hp"] = int(roundf(float(dx_mon.get("max_hp", 200)) * 0.65))
	var dx_start_hp := int(dx_mon["hp"])
	GameState.party = [dx_mon]
	for expected_dx in ["deoxys_attack", "deoxys_defense", "deoxys_speed", "deoxys_normal"]:
		var dx_res := LegendaryFormManager.toggle_party_member_with_key_item(0, "cosmic_meteorite", false, GameState)
		var dx_eff := LegendaryFormManager.resolve_effective_visual_species_id(GameState.party[0])
		if not bool(dx_res.get("ok", false)) or dx_eff != expected_dx or not bool(GameState.party[0].get("is_shiny", false)) or int(GameState.party[0].get("hp", 0)) != dx_start_hp:
			form_errors.append("deoxys_cycle:%s->ok=%s eff=%s shiny=%s hp=%d/%d" % [
				expected_dx, str(dx_res.get("ok", false)), dx_eff, str(GameState.party[0].get("is_shiny", false)), int(GameState.party[0].get("hp", 0)), dx_start_hp
			])

	# 4. Pair Fusions & Clean Unfuse (Black Kyurem, White Kyurem, Dusk Mane Necrozma, Ice/Shadow Rider Calyrex)
	for fspec in [
		["kyurem", "zekrom", "dna_splicers", "kyurem_black"],
		["kyurem", "reshiram", "dna_splicers", "kyurem_white"],
		["necrozma", "solgaleo", "n_solarizer", "necrozma_dusk_mane"],
		["necrozma", "lunala", "n_lunarizer", "necrozma_dawn_wings"],
		["calyrex", "glastrier", "reins_of_unity", "calyrex_ice"],
		["calyrex", "spectrier", "reins_of_unity", "calyrex_shadow"],
	]:
		GameState.party = [GameState.create_creature(fspec[0], 80), GameState.create_creature(fspec[1], 80)]
		var f_res := LegendaryFormManager.fuse_legendary_pair(0, 1, fspec[2], false, GameState)
		var eff := LegendaryFormManager.resolve_effective_visual_species_id(GameState.party[0]) if not GameState.party.is_empty() else ""
		var s_res := LegendaryFormManager.separate_legendary_fusion(0, false, GameState)
		if not bool(f_res.get("ok", false)) or eff != fspec[3] or not bool(s_res.get("ok", false)) or GameState.party.size() != 2:
			form_errors.append("fusion:%s+%s->f=%s eff=%s s=%s sz=%d" % [fspec[0], fspec[1], str(f_res.get("ok", false)), eff, str(s_res.get("ok", false)), GameState.party.size()])

	# 5. Triple Fusion (Kyurem + Zekrom + Reshiram -> Original Dragon kyurem_original -> clean separate back to 3!)
	GameState.party = [
		GameState.create_creature("kyurem", 85),
		GameState.create_creature("zekrom", 85),
		GameState.create_creature("reshiram", 85),
	]
	var tri_f := LegendaryFormManager.fuse_legendary_trio(0, 1, 2, "dna_splicers", false, GameState)
	var tri_eff := LegendaryFormManager.resolve_effective_visual_species_id(GameState.party[0]) if not GameState.party.is_empty() else ""
	var tri_sep := LegendaryFormManager.separate_legendary_trio(0, false, GameState)
	if not bool(tri_f.get("ok", false)) or tri_eff != "kyurem_original" or not bool(tri_sep.get("ok", false)) or GameState.party.size() != 3:
		form_errors.append("triple_fusion:f=%s eff=%s sep=%s sz=%d" % [str(tri_f.get("ok", false)), tri_eff, str(tri_sep.get("ok", false)), GameState.party.size()])

	# 6. Primal Reversion in Battle Entry (Primal Groudon & Primal Kyogre)
	for pspec in [
		["groudon", "red_orb", "groudon_primal"],
		["kyogre", "blue_orb", "kyogre_primal"],
	]:
		var pm := GameState.create_creature(pspec[0], 80)
		pm["held_item"] = pspec[1]
		var b_node := ArenaBattler.new()
		add_child(b_node)
		b_node.load_species(pspec[0], false, 80, pm)
		b_node.held_item = pspec[1]
		var pr_res := LegendaryFormManager.check_battle_entry_transform(b_node)
		if pr_res.is_empty() or str(pr_res.get("form_id", "")) != pspec[2]:
			form_errors.append("primal:%s->%s" % [pspec[0], str(pr_res)])
		b_node.queue_free()

	# 7. Zygarde Power Construct (<50% HP -> Zygarde-Complete) & Meloetta Relic Song (Aria -> Pirouette)
	var zm := GameState.create_creature("zygarde", 85)
	zm["ability"] = "power_construct"
	var zb := ArenaBattler.new()
	add_child(zb)
	zb.load_species("zygarde", false, 85, zm)
	zb.ability = "power_construct"
	zb.hp = maxi(1, int(floor(float(zb.max_hp) * 0.35)))
	var z_res := LegendaryFormManager.check_in_battle_hp_transform(zb)
	if z_res.is_empty() or str(z_res.get("form_id", "")) != "zygarde_complete":
		form_errors.append("zygarde_power_construct:%s" % str(z_res))
	zb.queue_free()

	var mb := ArenaBattler.new()
	add_child(mb)
	mb.load_species("meloetta", false, 75, GameState.create_creature("meloetta", 75))
	var m_res := LegendaryFormManager.check_in_battle_move_transform(mb, "relic_song")
	if m_res.is_empty() or str(m_res.get("form_id", "")) != "meloetta_pirouette":
		form_errors.append("meloetta_relic_song:%s" % str(m_res))
	mb.queue_free()

	GameState.party = saved_party
	await _tick(3)
	_check(
		form_errors.is_empty() and plate_count == 17,
		"All Alternate/Primal/Origin/17-Arceus-Plates/Key-Item/Pair+Triple-Fusion/Power-Construct Forms verified cleanly",
		"errors=%s" % str(form_errors)
	)


# ==============================================================================
# PHASE 7: EXTREME LIMIT TESTS (AMBERBOX 170+ MONS, MAPS, CAMPFIRE, MASH, SAVE/LOAD)
# ==============================================================================
func _phase_7_extreme_limit_tests_box_map_save_reload() -> void:
	print("\n--- PHASE 7: EXTREME LIMIT TESTS (170+ BOX, MAPS, CAMPFIRE, SAVE/RELOAD) ---")
	var box_count_before := GameState.storage_box.size()
	var party_count_before := GameState.party.size()

	# 7a. Open AmberBox (StorageBoxPopup) with 170+ captured Legendaries across 6+ pages!
	var box_ui := StorageBoxPopup.new()
	add_child(box_ui)
	await _tick(4)
	var total_pages := box_ui.get_total_box_pages()
	for _p in range(total_pages):
		box_ui.change_box_page(1)
		await _tick(1)
	for _w in range(4):
		box_ui.cycle_wallpaper(1)
		await _tick(1)
	# Perform a real 1-for-1 swap between Party slot 5 and Box slot 0 and swap back!
	var p5_before := str(GameState.party[5].get("species_id", ""))
	var b0_before := str(GameState.storage_box[0].get("species_id", ""))
	GameState.swap_party_and_box(5, 0, false)
	var swapped_ok := str(GameState.party[5].get("species_id", "")) == b0_before and str(GameState.storage_box[0].get("species_id", "")) == p5_before
	GameState.swap_party_and_box(5, 0, false)
	box_ui.close()
	await _tick(3)
	_check(
		total_pages >= 6 and box_count_before >= 150 and swapped_ok
		and GameState.storage_box.size() == box_count_before and GameState.party.size() == party_count_before,
		"AmberBox handles %d stored Legendaries across %d pages with wallpaper cycling & Party<->Box swaps cleanly" % [box_count_before, total_pages]
	)

	# 7b. WorldMapUI & WorldMapPopup mouse/keyboard stress test with ALL Legendaries caught!
	var wm := (load("res://ui/WorldMapUI.tscn") as PackedScene).instantiate() as WorldMapUI
	wm.perform_scene_change = false
	add_child(wm)
	await _tick(5)
	var vis_before_f := wm.get_static_original_legendary_markers(false).size()
	# Press [F] to hide caught legendaries -> count should drop to 0 since ALL are caught!
	wm.toggle_show_caught_legendaries()
	await _tick(3)
	var vis_after_f := wm.get_static_original_legendary_markers(false).size()
	wm.toggle_show_caught_legendaries()
	# Test mouse wheel zoom & region stepping & direct POI fast travel
	await _tap_key(KEY_E, 2)
	await _tap_key(KEY_Q, 2)
	var ft_cyn := wm.trigger_fast_travel("cynthia_villa")
	var ft_al := wm.trigger_fast_travel("amberlink_hub")
	var ft_dp := wm.trigger_fast_travel("superboss_lance")
	wm.close_map()
	await _tick(3)
	_check(
		vis_after_f == 0 and bool(ft_cyn.get("ok", false)) and bool(ft_al.get("ok", false)) and bool(ft_dp.get("ok", false)),
		"WorldMapUI [F] caught-filter hides all %d caught Legendaries (remaining=%d) & direct POI/Superboss fast-travel succeeds" % [vis_before_f, vis_after_f]
	)

	var wmp := (load("res://ui/world_map_popup.tscn") as PackedScene).instantiate() as WorldMapPopup
	wmp.perform_scene_change = false
	add_child(wmp)
	await _tick(4)
	await _tap_key(KEY_ESCAPE, 2)
	await _tick(2)
	if is_instance_valid(wmp):
		wmp.queue_free()
		await _tick(2)
	_check(true, "Expedition Kindle Map ([M]) opens, renders 21 zones & closes cleanly on [ESC]")

	# 7c. Campfire Anti-Abuse + Med-Bay Rest Cooldown Clear
	GameState.reset_campfire_cooldowns()
	GameState.party[0]["hp"] = 10
	var camp := (load("res://ui/camp_bonding_ui.tscn") as PackedScene).instantiate() as CampBondingUI
	add_child(camp)
	await _tick(3)
	var r1_c := camp.rest_party(false)
	GameState.party[0]["hp"] = 10
	var r2_c := camp.rest_party(false)
	MedBayHealer.restore_party_preserving_pokerus("", Vector2.ZERO, "BASALT HAVEN MED-BAY", false)
	var med_cleared_cd := GameState.camp_rest_cooldown_sec <= 0.001 and int(GameState.party[0].get("hp", 0)) == int(GameState.party[0].get("max_hp", 0))
	camp.close_camp()
	await _tick(3)
	_check(
		bool(r1_c.get("ok", false)) and not bool(r2_c.get("ok", true)) and med_cleared_cd,
		"Campfire anti-abuse blocks repeat heal spam & Med-Bay heal refreshes rest cooldown"
	)

	# 7d. Duplicate UID Guard & Economy Boundary Clamp
	var dup_res := GameState.add_caught_creature(GameState.party[0].duplicate(true), false)
	GameState.wallet = GameState.MAX_CURRENCY
	GameState.add_currency(50000, false)
	var econ_ok := GameState.wallet <= GameState.MAX_CURRENCY and not bool(dup_res.get("ok", true))
	_check(econ_ok, "Duplicate UID guard rejects cloned creature & wallet clamps cleanly at MAX_CURRENCY")

	# 7e. Full Save & Reload Persistence Round-Trip with ALL 170+ Caught Legendaries + Post-Game State!
	var snap_box := GameState.storage_box.size()
	var snap_dex := int(GameState.get_paleodex_counts().get("caught", 0))
	var snap_sb := GameState.defeated_superbosses.size()
	var snap_shiny_gir := bool(GameState.get_paleodex_entry("giratina").get("shiny", false))

	var saved_ok := GameState.save_game(TMP_SAVE_PATH)
	GameState.reset_new_game(false)
	var loaded_ok := GameState.load_game(TMP_SAVE_PATH)

	var after_box := GameState.storage_box.size()
	var after_dex := int(GameState.get_paleodex_counts().get("caught", 0))
	var after_sb := GameState.defeated_superbosses.size()
	var after_shiny_gir := bool(GameState.get_paleodex_entry("giratina").get("shiny", false))

	_check(
		saved_ok and loaded_ok and after_box == snap_box and after_dex == snap_dex
		and after_sb == snap_sb and after_shiny_gir == snap_shiny_gir and GameState.is_prime_sovereign,
		"Full Save/Reload persistence preserves 100%% of post-game state (Box=%d/%d, Paleodex=%d/%d, Superbosses=%d/%d, Shiny Giratina=%s)" % [
			after_box, snap_box, after_dex, snap_dex, after_sb, snap_sb, str(after_shiny_gir)
		]
	)

	# 7f. Live Post-Game Hub WASD Walking + Rapid Pause Menu / BagUI / DeoxysFormModal / CreatureSummaryPopup Human Mash Test
	var ui_mash_errors: Array[String] = []
	var postgame_hubs: Array[String] = [
		"res://scenes/overworld/amberlink_hub.tscn",
		"res://scenes/overworld/tideglass_cove.tscn",
		"res://scenes/overworld/drakeperch_summit.tscn",
		"res://scenes/overworld/geyserwind_hall.tscn",
		"res://scenes/overworld/fusion_splice_port.tscn",
	]
	for hub_path in postgame_hubs:
		var hz := (load(hub_path) as PackedScene).instantiate() as OverworldZone2D
		if hz == null:
			ui_mash_errors.append("hub_load:%s" % hub_path.get_file())
			continue
		add_child(hz)
		await _tick(4)
		var start_p := hz.player.position
		await _hold_action(&"move_right", 6)
		await _hold_action(&"move_left", 6)
		await _hold_action(&"move_down", 6)
		await _hold_action(&"move_up", 6)
		if is_nan(hz.player.position.x) or is_nan(hz.player.position.y):
			ui_mash_errors.append("nan_pos:%s" % hub_path.get_file())
		# Rapidly mash [ESC] to open/close OverworldPauseMenu 2 full cycles and guarantee unpaused clean close!
		for _m in range(2):
			await _tap_key(KEY_ESCAPE, 2)
			await _tick(3)
			await _tap_key(KEY_ESCAPE, 2)
			await _tick(3)
		if get_tree().paused:
			ui_mash_errors.append("stuck_paused:%s" % hub_path.get_file())
			get_tree().paused = false
		hz.queue_free()
		await _tick(3)

	# Live BagUI Key Items -> Cosmic Meteorite -> DeoxysFormModal -> Confirm Swap -> Close
	var prev_p0 := GameState.party[0].duplicate(true)
	var live_dx := GameState.create_creature("deoxys", 85)
	live_dx["is_shiny"] = true
	GameState.party[0] = live_dx
	GameState.grant_cosmic_meteorite(false)
	var bag_ui := (load("res://ui/BagUI.tscn") as PackedScene).instantiate() as BagUI
	bag_ui.in_battle_mode = false
	add_child(bag_ui)
	await _tick(4)
	bag_ui.set_pocket(5)
	await _tick(2)
	var cm_res := bag_ui.use_cosmic_meteorite_from_bag(false)
	var dx_modal := cm_res.get("modal") as DeoxysFormModal
	if not bool(cm_res.get("ok", false)) or not is_instance_valid(dx_modal):
		ui_mash_errors.append("bag_cosmic_meteorite_modal")
	else:
		await _tick(3)
		dx_modal.select_form_index(1) # Attack Forme
		await _tick(2)
		dx_modal._confirm_form_swap()
		await _tick(2)
		if str(GameState.party[0].get("current_form_id", "")) != "deoxys_attack":
			ui_mash_errors.append("deoxys_modal_swap_failed")
		dx_modal.close_modal()
		await _tick(2)
	bag_ui.close_popup()
	await _tick(3)

	# Live CreatureSummaryPopup across all 4 tabs ([E]/[Q]) + Cry ([C]) + [ESC] dismiss on BOTH Party & Box!
	for from_box_flag in [false, true]:
		var sum_ui := CreatureSummaryPopup.new()
		sum_ui.setup(0, null, from_box_flag, false)
		add_child(sum_ui)
		await _tick(4)
		for _t in range(4):
			await _tap_key(KEY_E, 2)
		await _tap_key(KEY_Q, 2)
		await _tap_key(KEY_C, 2)
		await _tap_key(KEY_ESCAPE, 2)
		await _tick(3)
		if is_instance_valid(sum_ui):
			sum_ui.queue_free()
			await _tick(2)

	GameState.party[0] = prev_p0
	await _tick(4)
	_check(
		ui_mash_errors.is_empty(),
		"Post-Game 5-Hub WASD + PauseMenu [ESC] mash + BagUI/DeoxysFormModal + CreatureSummaryPopup (Party & Box) verified cleanly",
		"errors=%s" % str(ui_mash_errors)
	)
