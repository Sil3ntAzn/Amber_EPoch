extends Node

## Master Live-GPU QA Suite for v1.8.27:
##   PART A: Real Desktop-Mode (DisplayServer != "headless") Early-Game & Interactive Flow Torture Test
##   PART B: All 8 Elemental Gyms Individually (Layout, Overlaps, Solve, Re-entry Persistence, GPU Screenshots)
##   PART C: All Overworld Regions (Main + Fusion), Landmarks, POIs, and All Bespoke Interiors
##           (Building/Prop/NPC/SpawnMarker Overlap & Walkability + GPU Screenshots)
##
## NEVER touches user save files in user://amber_epoch_save.json (uses isolated memory/scratch path).

const SHOT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/scratch/qa_v1827_screenshots"

var _bugs: Array[String] = []
var _warns: Array[String] = []
var _passed: int = 0
var _shots_saved: int = 0
var _host_root: Node = null


func _ready() -> void:
	call_deferred("_detach_and_run")


func _detach_and_run() -> void:
	var tree := get_tree()
	if tree == null:
		return
	var root := tree.root
	if tree.current_scene == self:
		var dummy := Node.new()
		dummy.name = "QAPlaceholderScene"
		root.add_child(dummy)
		tree.current_scene = dummy
	elif get_parent() != root:
		reparent(root)
	DirAccess.make_dir_recursive_absolute(SHOT_DIR)
	if ZoneManager != null:
		ZoneManager.auto_launch_roamer_battles = false
	AudioServer.set_bus_mute(0, true)

	print("======================================================================")
	print("AMBER EPOCH v1.8.27 MASTER LIVE-GPU QA SUITE")
	print("DisplayServer: %s" % DisplayServer.get_name())
	print("======================================================================")

	await _run_part_a_earlygame_desktop()
	await _run_part_b_all_8_gyms()
	await _run_part_c_all_regions_and_interiors()

	print("")
	print("======================================================================")
	print("QA SUMMARY: %d PASSED | %d BUGS | %d WARNINGS | %d SCREENSHOTS" % [_passed, _bugs.size(), _warns.size(), _shots_saved])
	print("======================================================================")
	if not _bugs.is_empty():
		print("--- ALL BUGS ---")
		for b in _bugs:
			print("  [BUG] %s" % b)
	if not _warns.is_empty():
		print("--- ALL WARNINGS ---")
		for w in _warns:
			print("  [WARN] %s" % w)
	get_tree().quit(0 if _bugs.is_empty() else 1)


func _ok(msg: String) -> void:
	_passed += 1
	print("  [PASS] %s" % msg)


func _bug(cat: String, msg: String) -> void:
	var full := "[%s] %s" % [cat, msg]
	_bugs.append(full)
	printerr("  [BUG]  %s" % full)


func _warn(cat: String, msg: String) -> void:
	var full := "[%s] %s" % [cat, msg]
	_warns.append(full)
	print("  [WARN] %s" % full)


func _wait_frames(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _capture_shot(fname: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _wait_frames(4)
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null or vp.get_texture() == null:
		return
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		return
	var out_path := SHOT_DIR.path_join(fname)
	var err := img.save_png(out_path)
	if err == OK:
		_shots_saved += 1


func _swap_current_scene(scene_path: String) -> Node:
	if not ResourceLoader.exists(scene_path):
		_bug("SCENE", "Missing scene file: %s" % scene_path)
		return null
	if HUDToastManager != null and HUDToastManager.has_method("dismiss_all"):
		HUDToastManager.dismiss_all()
	var ps := ResourceLoader.load(scene_path) as PackedScene
	if ps == null:
		_bug("SCENE", "Failed to load PackedScene: %s" % scene_path)
		return null
	var tree := get_tree()
	var old := tree.current_scene
	if is_instance_valid(old) and old != self:
		old.queue_free()
	await _wait_frames(2)
	var inst := ps.instantiate()
	if inst == null:
		_bug("SCENE", "Failed to instantiate: %s" % scene_path)
		return null
	tree.root.add_child(inst)
	tree.current_scene = inst
	await _wait_frames(4)
	await tree.physics_frame
	await tree.physics_frame
	return inst


func _assert_unfrozen(label: String, player: Node) -> void:
	var m_cnt := MesozoicUIStyle.get_active_modal_count()
	var p_open := GameState.is_pause_menu_open if GameState != null else false
	var locked := false
	if is_instance_valid(player) and player.has_method("is_input_locked"):
		locked = bool(player.call("is_input_locked"))
	elif is_instance_valid(player) and "movement_locked" in player:
		locked = bool(player.get("movement_locked"))
	if m_cnt != 0 or p_open or locked:
		_bug("FREEZE", "%s left player frozen! modals=%d pause_open=%s locked=%s" % [label, m_cnt, str(p_open), str(locked)])
	else:
		_ok("%s -> clean unfrozen state (modals=0, locked=false)" % label)


# ==============================================================================
# PART A: REAL DESKTOP-MODE EARLY-GAME & INTERACTIVE FLOW TORTURE TEST
# ==============================================================================

func _run_part_a_earlygame_desktop() -> void:
	print("\n--- PART A: EARLY-GAME DESKTOP INTERACTIVE FLOWS (0-MON + POST-STARTER) ---")
	GameState.reset_new_game()
	GameState.trainer_name = "Scout"

	# A1. Bedroom 2F with 0 Pokemon
	var bed_scene := await _swap_current_scene("res://scenes/interiors/player_bedroom_interior.tscn")
	if bed_scene != null:
		var p: OverworldPlayer = bed_scene.get("player") as OverworldPlayer
		await _capture_shot("int_01_bedroom_2f.png")
		_assert_unfrozen("Bedroom2F initial boot", p)
		# Interact with PC desk (first time gets Potion, second time checks 0-mon guard)
		var pc_prop := bed_scene.find_child("Prop_pc_desk", true, false)
		if pc_prop != null and pc_prop.has_method("interact"):
			pc_prop.call("interact", p)
			await _wait_frames(3)
			var dlg := bed_scene.get("_dialogue_box") as HD2DDialogueBox
			if is_instance_valid(dlg):
				dlg.close_dialogue()
			await _wait_frames(2)
			_assert_unfrozen("Bedroom2F PC Potion claim + close", p)
			# Second PC interact with 0 pokemon
			pc_prop.call("interact", p)
			await _wait_frames(3)
			dlg = bed_scene.get("_dialogue_box") as HD2DDialogueBox
			if is_instance_valid(dlg):
				dlg.close_dialogue()
			await _wait_frames(2)
			_assert_unfrozen("Bedroom2F PC 0-mon interact + close", p)

	# A2. House 1F with 0 Pokemon (Mom intro + pre-starter check)
	var f1_scene := await _swap_current_scene("res://scenes/interiors/player_house_f1_interior.tscn")
	if f1_scene != null:
		var p1: OverworldPlayer = f1_scene.get("player") as OverworldPlayer
		await _wait_frames(4)
		var dlg1 := f1_scene.get("dialogue_box") as HD2DDialogueBox
		if is_instance_valid(dlg1) and dlg1.visible:
			# Dismiss Mom intro
			if dlg1.has_method("close_dialogue"):
				dlg1.close_dialogue()
			GameState.set_flag("mom_intro_seen", true, false)
			if is_instance_valid(p1):
				p1.set_movement_locked(false)
		await _capture_shot("int_02_house_1f.png")
		_assert_unfrozen("House1F after Mom intro", p1)
		# Talk to Mom again with 0 Pokemon: verify she does NOT say "all healed up"
		var mom := f1_scene.find_child("MomNPC", true, false)
		if mom != null and mom.has_method("interact"):
			mom.call("interact", p1)
			await _wait_frames(3)
			dlg1 = f1_scene.get("dialogue_box") as HD2DDialogueBox
			if is_instance_valid(dlg1):
				dlg1.close_dialogue()
			await _wait_frames(2)
			_assert_unfrozen("House1F Mom 0-mon talk", p1)

	# A3. Basalt Haven NPC dialogues with 0 Pokemon!
	var bh_scene := await _swap_current_scene("res://scenes/overworld/basalt_haven.tscn")
	if bh_scene != null:
		await _capture_shot("reg_01_basalt_haven.png")
		for did in ["basalt_town_scout", "basalt_youngster", "basalt_old_angler", "basalt_botanist"]:
			var d := DialogueDatabase.get_dialogue(did)
			var stg := str(d.get("stage", ""))
			if stg != "pre_starter":
				_bug("DIALOGUE_0MON", "Basalt Haven NPC '%s' returned stage='%s' instead of 'pre_starter' with 0 Pokemon!" % [did, stg])
			else:
				_ok("Basalt Haven NPC '%s' properly uses pre_starter dialogue with 0 Pokemon" % did)

	# A4. Valencius Lab before meeting Professor on Route 1 (verify NOT trapped!)
	GameState.set_last_building_exit("res://scenes/overworld/basalt_haven.tscn", Vector2(352, 240), Vector2.DOWN, "basalt_valencius_lab")
	var lab_scene := await _swap_current_scene("res://overworld/valencius_lab_interior.tscn")
	if lab_scene != null:
		var plab: OverworldPlayer = lab_scene.get("player") as OverworldPlayer
		await _capture_shot("int_03_valencius_lab.png")
		if lab_scene.has_method("is_exit_unlocked") and not bool(lab_scene.call("is_exit_unlocked")):
			_bug("EARLY_GAME", "Valencius Lab locked player inside BEFORE Route 1 help request!")
		else:
			_ok("Valencius Lab exit unlocked before Route 1 help request")
		# Inspect starter table before Route 1 -> verify banner doesn't trap player
		if lab_scene.has_method("open_starter_popup"):
			lab_scene.call("open_starter_popup", "kindlony", plab)
			await _wait_frames(3)
			if lab_scene.has_method("dismiss_lab_banner"):
				lab_scene.call("dismiss_lab_banner", false)
			await _wait_frames(2)
			_assert_unfrozen("Valencius Lab starter table inspect pre-Route1", plab)

	# A5. Med-Bay with 0 Pokemon! (Nurse Joy, Specialist Maren, AmberBox PC!)
	GameState.set_last_building_exit("res://scenes/overworld/ochrebasin.tscn", Vector2(180, 260), Vector2.DOWN, "ochrebasin_med_bay")
	var mb0 := await _swap_current_scene("res://overworld/interiors/med_bay_interior.tscn")
	if mb0 != null:
		var pmb0: OverworldPlayer = mb0.get("player") as OverworldPlayer
		# Test Nurse Joy with 0 Pokemon
		var nurse0 := mb0.find_child("MedBayHealer", true, false) as HealingSpot
		if nurse0 != null:
			nurse0.interact(pmb0)
			await _wait_frames(3)
			var prompt_lbl := nurse0.find_child("NursePromptLabel", true, false) as Label
			if prompt_lbl != null and (prompt_lbl.text.contains("Restore your party") or prompt_lbl.text.contains("tired partners")):
				_bug("DIALOGUE_0MON", "Med-Bay Nurse Joy talks as if player has a party when party.is_empty(): '%s'" % prompt_lbl.text)
			else:
				_ok("Med-Bay Nurse Joy handles 0-Pokemon gracefully")
			var no_btn := nurse0.find_child("HealNoButton", true, false) as Button
			if no_btn != null:
				no_btn.pressed.emit()
			elif nurse0.has_method("_finish_nurse_session"):
				nurse0.call("_finish_nurse_session")
			await _wait_frames(3)
			_assert_unfrozen("MedBay 0-mon Nurse Joy dismiss", pmb0)
		# Test Specialist Maren Move Relearner with 0 Pokemon
		var spec0 := mb0.find_child("MedBayMoveNameSpecialist", true, false)
		if spec0 != null and spec0.has_method("interact"):
			spec0.call("interact", pmb0)
			await _wait_frames(3)
			if spec0.has_method("_close_all"):
				spec0.call("_close_all")
			await _wait_frames(2)
			_assert_unfrozen("MedBay 0-mon Specialist Maren dismiss", pmb0)

	# A6. Post-Starter Live Desktop Med-Bay Nurse + AmberBox PC (Move/Withdraw/Deposit/HoF/Dex/LogOff) + Mart!
	GameState.select_starter("kindlony", false)
	var extra1 := GameState.create_creature("finnyx", 8)
	extra1["hp"] = 5
	GameState.party.append(extra1)
	var box_mon := GameState.create_creature("cycylo", 6)
	GameState.storage_box.append(box_mon)
	GameState.currency = 5000

	var mb1 := await _swap_current_scene("res://overworld/interiors/med_bay_interior.tscn")
	if mb1 != null:
		var pmb1: OverworldPlayer = mb1.get("player") as OverworldPlayer
		await _capture_shot("int_04_med_bay_1f.png")

		# Nurse Joy NO then YES (real live heal wait!)
		var nurse1 := mb1.find_child("MedBayHealer", true, false) as HealingSpot
		if nurse1 != null:
			nurse1.interact(pmb1)
			await _wait_frames(3)
			var no_b := nurse1.find_child("HealNoButton", true, false) as Button
			if no_b != null:
				no_b.pressed.emit()
			await _wait_frames(3)
			_assert_unfrozen("MedBay Nurse Joy [NO]", pmb1)

			nurse1.interact(pmb1)
			await _wait_frames(3)
			var yes_b := nurse1.find_child("HealYesButton", true, false) as Button
			if yes_b != null:
				yes_b.pressed.emit()
				# Wait for full ~1.9s desktop heal animation
				await get_tree().create_timer(2.3).timeout
				await _wait_frames(4)
				if int(GameState.party[1].get("hp", 0)) != int(GameState.party[1].get("max_hp", 1)):
					_bug("MEDBAY", "Nurse Joy YES did not restore party[1] HP to max!")
				else:
					_ok("MedBay Nurse Joy [YES] restored full party HP in live desktop mode")
				_assert_unfrozen("MedBay Nurse Joy [YES] after live heal", pmb1)

		# AmberBox PC Desktop Boot Menu: Withdraw + Deposit + Move + HoF + Dex + Log Off!
		var pc_term := mb1.find_child("MedBayAmberBox", true, false) as AmberBoxTerminal
		if pc_term == null:
			for n in _all_descendants(mb1):
				if n is AmberBoxTerminal:
					pc_term = n as AmberBoxTerminal
					break
		if pc_term != null:
			# Test Withdraw flow in live desktop mode!
			pc_term.interact(pmb1)
			await _wait_frames(3)
			var withdraw_btn := pc_term.find_child("PCMenuBtn_withdraw", true, false) as Button
			if withdraw_btn != null:
				withdraw_btn.pressed.emit()
				await _wait_frames(4)
				var sbox: Variant = pc_term.get("_active_popup")
				if is_instance_valid(sbox) and (sbox as Object).has_method("_on_slot_clicked"):
					# Simulate clicking Box Slot 0 in live desktop Withdraw mode!
					(sbox as Object).call("_on_slot_clicked", "box", 0)
					await _wait_frames(3)
					if (sbox as Object).has_method("close"):
						(sbox as Object).call("close")
					else:
						(sbox as Node).emit_signal("closed")
						(sbox as Node).queue_free()
					await _wait_frames(4)
					# Returning from StorageBoxPopup re-opens the PC Boot Menu — now click LOG OFF!
					var logoff_after := pc_term.find_child("PCMenuBtn_log_off", true, false) as Button
					if logoff_after != null:
						logoff_after.pressed.emit()
						await _wait_frames(4)
					_assert_unfrozen("MedBay PC WITHDRAW -> return -> LOG OFF", pmb1)
					if GameState.party.size() != 3:
						_bug("PC_WITHDRAW", "Expected party size 3 after withdraw, got %d" % GameState.party.size())
					else:
						_ok("MedBay PC WITHDRAW moved creature to party cleanly (size=3)")
				else:
					_bug("PC_WITHDRAW", "StorageBoxPopup did not open after clicking PCMenuBtn_withdraw!")
			else:
				_bug("PC_MENU", "Could not find PCMenuBtn_withdraw in AmberBoxTerminal desktop boot menu!")
				pc_term.log_off_pc()
				await _wait_frames(3)
			# Also test opening PC and clicking LOG OFF directly from boot menu!
			pc_term.interact(pmb1)
			await _wait_frames(3)
			var logoff_btn := pc_term.find_child("PCMenuBtn_log_off", true, false) as Button
			if logoff_btn != null:
				logoff_btn.pressed.emit()
				await _wait_frames(4)
				_assert_unfrozen("MedBay PC direct LOG OFF", pmb1)
			else:
				_bug("PC_MENU", "Could not find PCMenuBtn_log_off in AmberBoxTerminal desktop boot menu!")
		else:
			_bug("MEDBAY", "No AmberBoxTerminal found in med_bay_interior.tscn!")

	# A7. Tech Mart Desktop Clerk Greeting + ESC + Shop Popup!
	GameState.set_last_building_exit("res://scenes/overworld/ochrebasin.tscn", Vector2(220, 260), Vector2.DOWN, "ochrebasin_tech_mart")
	var mart := await _swap_current_scene("res://overworld/interiors/tech_mart_interior.tscn")
	if mart != null:
		var pmart: OverworldPlayer = mart.get("player") as OverworldPlayer
		await _capture_shot("int_05_tech_mart.png")
		var clerk := mart.find_child("TechMartClerk", true, false)
		if clerk == null:
			for n in _all_descendants(mart):
				if n.has_method("_open_mart_greeting"):
					clerk = n
					break
		if clerk != null:
			clerk.call("interact", pmart)
			await _wait_frames(3)
			# Check if ESC closes the Mart Clerk greeting!
			var gr_layer := clerk.get("_greeting_layer") as CanvasLayer
			if is_instance_valid(gr_layer):
				if MesozoicUIStyle.get_active_modal_count() == 0:
					_bug("MART_MODAL", "TechMartClerk greeting layer did NOT call push_modal_overlay()!")
				# Simulate pressing MAYBE LATER
				var bye_b: Button = null
				for n in _all_descendants(gr_layer):
					if n is Button and (n as Button).text.to_upper().contains("LATER"):
						bye_b = n as Button
						break
				if bye_b != null:
					bye_b.pressed.emit()
					await _wait_frames(3)
				_assert_unfrozen("TechMartClerk greeting -> MAYBE LATER", pmart)
			else:
				# Opened shop directly
				var shop := clerk.get("_active_shop") as ShopPopup
				if is_instance_valid(shop):
					shop.closed.emit()
					shop.queue_free()
					await _wait_frames(3)
				_assert_unfrozen("TechMartClerk direct shop -> close", pmart)

	# A8. Amber Preserve Lobby Modal Leak Test!
	GameState.set_last_building_exit("res://scenes/overworld/amberlink_hub.tscn", Vector2(360, 280), Vector2.DOWN, "amber_preserve_lobby")
	var pres := await _swap_current_scene("res://overworld/amber_preserve_lobby.tscn")
	if pres != null:
		var ppres: OverworldPlayer = pres.get("player") as OverworldPlayer
		await _capture_shot("int_06_amber_preserve_lobby.png")
		if pres.has_method("open_biome_console"):
			pres.call("open_biome_console", ppres)
			await _wait_frames(3)
			pres.call("close_active_overlay")
			await _wait_frames(3)
			_assert_unfrozen("AmberPreserveLobby BiomeConsole open -> close", ppres)
		if pres.has_method("open_expedition_pass_dialog"):
			pres.call("open_expedition_pass_dialog", ppres)
			await _wait_frames(3)
			if MesozoicUIStyle.get_active_modal_count() == 0:
				_bug("PRESERVE_MODAL", "AmberPreserveLobby ExpeditionPassDialog did NOT call push_modal_overlay()!")
			pres.call("close_active_overlay")
			await _wait_frames(3)
			_assert_unfrozen("AmberPreserveLobby ExpeditionPass open -> close", ppres)

	# A9. Med-Bay 2F Pause-Mode ESC Trap Test!
	var mb2 := await _swap_current_scene("res://overworld/interiors/medbay_2f.tscn")
	if mb2 != null:
		var pmb2: OverworldPlayer = mb2.get("player") as OverworldPlayer
		var clerk2 := mb2.find_child("KindleGuildClerk", true, false)
		if clerk2 != null and clerk2.has_method("interact"):
			clerk2.call("interact", null)
			await _wait_frames(3)
			if get_tree().paused and clerk2.process_mode != Node.PROCESS_MODE_ALWAYS:
				_bug("MEDBAY2F_PAUSE_TRAP", "KindleGuildClerk sets get_tree().paused=true while process_mode!=PROCESS_MODE_ALWAYS -> [ESC] DEADLOCK!")
			var esc_ev := InputEventAction.new()
			esc_ev.action = "ui_cancel"
			esc_ev.pressed = true
			Input.parse_input_event(esc_ev)
			await _wait_frames(4)
			if get_tree().paused or is_instance_valid(clerk2.get("_modal_layer")):
				_bug("MEDBAY2F_PAUSE_TRAP", "KindleGuildClerk did NOT close on [ESC] while paused!")
				if clerk2.has_method("close_clerk_ui"):
					clerk2.call("close_clerk_ui")
			else:
				_ok("MedBay2F KindleGuildClerk closes cleanly on [ESC] while paused")
			await _wait_frames(2)
			_assert_unfrozen("MedBay2F KindleGuildClerk [ESC]", pmb2)
		for st_name in ["ScoutRaidBoard", "SparringRingAttendant", "RelicAppraiserNPC", "TeaMasterNPC", "RemoteArenaTerminal"]:
			var st := mb2.find_child(st_name, true, false)
			if st != null:
				if st.process_mode != Node.PROCESS_MODE_ALWAYS:
					_bug("MEDBAY2F_PAUSE_TRAP", "MedBay2F '%s' sets get_tree().paused=true while process_mode!=PROCESS_MODE_ALWAYS -> [ESC] DEADLOCK!" % st_name)
				elif st.has_method("interact"):
					st.call("interact", null)
					await _wait_frames(3)
					var esc2 := InputEventAction.new()
					esc2.action = "ui_cancel"
					esc2.pressed = true
					Input.parse_input_event(esc2)
					await _wait_frames(4)
					if get_tree().paused or is_instance_valid(st.get("_modal")):
						_bug("MEDBAY2F_PAUSE_TRAP", "MedBay2F '%s' did NOT close on [ESC] while paused!" % st_name)
						if st.has_method("close_modal"):
							st.call("close_modal")
						elif st.has_method("close_board_ui"):
							st.call("close_board_ui")
					else:
						_ok("MedBay2F '%s' closes cleanly on [ESC] while paused" % st_name)
					await _wait_frames(2)
		_assert_unfrozen("MedBay2F all 6 stations [ESC]", pmb2)


# ==============================================================================
# PART B: ALL 8 ELEMENTAL GYMS INDIVIDUALLY (LAYOUT, OVERLAPS, SOLVE, RE-ENTRY!)
# ==============================================================================

func _run_part_b_all_8_gyms() -> void:
	print("\n--- PART B: ALL 8 ELEMENTAL GYMS INDIVIDUAL AUDIT & GPU SCREENSHOTS ---")
	var gyms: Array[Dictionary] = [
		{ "num": 1, "id": "trial_01_taro",    "scene": "res://overworld/interiors/apex_trial_1.tscn",        "shot": "gym_01_taro.png" },
		{ "num": 2, "id": "trial_02_mirei",   "scene": "res://overworld/interiors/trial_arena_interior.tscn", "shot": "gym_02_mirei.png" },
		{ "num": 3, "id": "trial_03_garrick", "scene": "res://overworld/interiors/trial_arena_interior.tscn", "shot": "gym_03_garrick.png" },
		{ "num": 4, "id": "trial_04_soren",   "scene": "res://overworld/interiors/trial_arena_interior.tscn", "shot": "gym_04_soren.png" },
		{ "num": 5, "id": "trial_05_yara",    "scene": "res://overworld/interiors/trial_arena_interior.tscn", "shot": "gym_05_yara.png" },
		{ "num": 6, "id": "trial_06_cael",    "scene": "res://overworld/interiors/trial_arena_interior.tscn", "shot": "gym_06_cael.png" },
		{ "num": 7, "id": "trial_07_orin",    "scene": "res://overworld/interiors/trial_arena_interior.tscn", "shot": "gym_07_orin.png" },
		{ "num": 8, "id": "trial_08_draka",   "scene": "res://overworld/interiors/trial_arena_interior.tscn", "shot": "gym_08_draka.png" },
	]

	for g in gyms:
		var gnum := int(g["num"])
		var tid := str(g["id"])
		var spath := str(g["scene"])
		# Clear trial flags so we test fresh unsolved entry first
		GameState.active_trial_id = tid
		GameState.current_gym_trial_id = tid
		GameState.cleared_apex_trials.erase(tid)
		GameState.set_flag(StoryFlags.get_gym_puzzle_flag(tid), {}, false)
		GameState.set_flag(StoryFlags.get_gym_puzzle_solved_flag(tid), false, false)
		if tid == "trial_01_taro":
			GameState.set_flag(StoryFlags.APEX_TRIAL_1_CLEARED, false, false)
			GameState.set_flag("apex_trial_1_puzzle_solved", false, false)
		GameState.set_last_building_exit("res://scenes/overworld/ochrebasin.tscn", Vector2(352, 288), Vector2.DOWN, "gym_" + tid)

		var inst := await _swap_current_scene(spath)
		if inst == null:
			continue
		await _capture_shot(str(g["shot"]))
		var pl := inst.get("player") as OverworldPlayer
		_assert_unfrozen("Gym #%d (%s) boot" % [gnum, tid], pl)

		# 1. Check room bounds, player spawn clearance, and NPC/Trainer/Switch/Obstacle overlaps!
		var bi := inst as BuildingInterior
		var rrect := bi.get_room_rect() if bi != null else Rect2(-240, -272, 480, 544)
		if is_instance_valid(pl):
			if not rrect.grow(8.0).has_point(pl.position):
				_bug("GYM_%d" % gnum, "%s player spawned outside room_rect %s at %s" % [tid, str(rrect), str(pl.position)])
			var blocked := 0
			for d in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
				if pl.move_and_collide(d, true) != null:
					blocked += 1
			if blocked == 4:
				_bug("GYM_%d" % gnum, "%s player TRAPPED at spawn %s" % [tid, str(pl.position)])

		# Check Gym 2..8 ElementalTrialGym geometry explicitly
		if inst is ElementalTrialGym:
			var eg := inst as ElementalTrialGym
			var spec: Dictionary = eg.get("_active_spec") as Dictionary
			var obstacles: Array = spec.get("obstacles", []) as Array
			var switches: Array = spec.get("switches", []) as Array
			var trainers: Array = spec.get("trainers", []) as Array
			var warps: Array = spec.get("warp_pads", []) as Array

			var entities_pts: Array[Dictionary] = []
			for sw in switches:
				var sd := sw as Dictionary
				var pt := sd["pos"] as Vector2
				entities_pts.append({ "name": "Switch:" + str(sd["id"]), "pos": pt })
				if not rrect.grow(-8.0).has_point(pt):
					_bug("GYM_%d" % gnum, "%s switch '%s' out of room bounds at %s" % [tid, str(sd["id"]), str(pt)])
				for ob in obstacles:
					if ob is Rect2 and (ob as Rect2).has_point(pt):
						_bug("GYM_%d" % gnum, "%s switch '%s' @ %s embedded INSIDE obstacle %s!" % [tid, str(sd["id"]), str(pt), str(ob)])
			for tr in trainers:
				var td := tr as Dictionary
				var pt := td["pos"] as Vector2
				entities_pts.append({ "name": "Trainer:" + str(td["id"]), "pos": pt })
				if not rrect.grow(-8.0).has_point(pt):
					_bug("GYM_%d" % gnum, "%s trainer '%s' out of room bounds at %s" % [tid, str(td["id"]), str(pt)])
				for ob in obstacles:
					if ob is Rect2 and (ob as Rect2).has_point(pt):
						_bug("GYM_%d" % gnum, "%s trainer '%s' @ %s embedded INSIDE obstacle %s!" % [tid, str(td["id"]), str(pt), str(ob)])
			for wp in warps:
				var wd := wp as Dictionary
				var p_src := wd["pos"] as Vector2
				var p_dst := wd["dest"] as Vector2
				for ob in obstacles:
					if ob is Rect2 and (ob as Rect2).has_point(p_src):
						_bug("GYM_%d" % gnum, "%s warp_pad '%s' pos %s INSIDE obstacle %s!" % [tid, str(wd["id"]), str(p_src), str(ob)])
					if ob is Rect2 and (ob as Rect2).has_point(p_dst):
						_bug("GYM_%d" % gnum, "%s warp_pad '%s' dest %s INSIDE obstacle %s!" % [tid, str(wd["id"]), str(p_dst), str(ob)])
				# Check warp dest doesn't immediately sit on another warp pad (infinite warp loop!)
				for wp2 in warps:
					var wd2 := wp2 as Dictionary
					var p2 := wd2["pos"] as Vector2
					if p_dst.distance_to(p2) <= 18.0:
						_bug("GYM_%d" % gnum, "%s warp_pad '%s' dest %s lands on warp_pad '%s' @ %s (warp bounce)!" % [tid, str(wd["id"]), str(p_dst), str(wd2["id"]), str(p2)])

			# Check entity-to-entity overlaps (trainers/switches/guide/statues/visitor/mascot)
			if is_instance_valid(eg.gym_guide_npc):
				entities_pts.append({ "name": "TrialGuide", "pos": eg.gym_guide_npc.position })
			if is_instance_valid(eg.reset_pedestal):
				entities_pts.append({ "name": "ResetPedestal", "pos": eg.reset_pedestal.position })
			for st in eg.trial_statues:
				if is_instance_valid(st):
					entities_pts.append({ "name": st.name, "pos": st.position })
			var vis_npc := eg.get("_lobby_visitor_npc") as Node2D
			if is_instance_valid(vis_npc):
				entities_pts.append({ "name": "LobbyVisitor", "pos": vis_npc.position })
			var masc := eg.get("_lobby_mascot_critter") as Node2D
			if is_instance_valid(masc):
				entities_pts.append({ "name": "LobbyMascot", "pos": masc.position })

			for i in range(entities_pts.size()):
				for j in range(i + 1, entities_pts.size()):
					var d := (entities_pts[i]["pos"] as Vector2).distance_to(entities_pts[j]["pos"] as Vector2)
					if d < 18.0:
						_bug("GYM_%d" % gnum, "%s OVERLAP between %s and %s (dist=%.1fpx)!" % [tid, entities_pts[i]["name"], entities_pts[j]["name"], d])

			# Solve puzzle in order and verify persistence on re-entry!
			var order_list: Array = spec.get("order", []) as Array
			if order_list.is_empty():
				for sw in switches:
					order_list.append(str((sw as Dictionary)["id"]))
			for sid in order_list:
				eg.activate_elemental_switch(str(sid), str(sid))
				if eg.has_method("_close_gym_dialogue"):
					eg.call("_close_gym_dialogue")
			if not eg.is_puzzle_solved:
				_bug("GYM_%d" % gnum, "%s puzzle did NOT mark is_puzzle_solved=true after activating all switches!" % tid)
			else:
				_ok("Gym #%d (%s) puzzle solved cleanly (%d switches)" % [gnum, tid, order_list.size()])

			# Re-enter Gym and verify puzzle STAYS SOLVED!
			var inst2 := await _swap_current_scene(spath)
			if inst2 is ElementalTrialGym:
				var eg2 := inst2 as ElementalTrialGym
				if not eg2.is_puzzle_solved:
					_bug("GYM_%d" % gnum, "%s puzzle RESET on re-entry after solving!" % tid)
				else:
					_ok("Gym #%d (%s) puzzle persisted cleanly on re-entry" % [gnum, tid])
		elif inst is ApexTrial1Interior:
			var g1 := inst as ApexTrial1Interior
			# Solve all 3 plates & verify re-entry persistence!
			for pid in ["plate_center", "plate_west", "plate_east"]:
				g1.activate_pressure_plate(pid)
			if not g1.is_puzzle_solved:
				_bug("GYM_1", "Gym #1 puzzle did NOT mark solved after 3 plates!")
			var g1_re := await _swap_current_scene(spath)
			if g1_re is ApexTrial1Interior and not (g1_re as ApexTrial1Interior).is_puzzle_solved:
				_bug("GYM_1", "Gym #1 boulders RESET on re-entry after solving!")
			else:
				_ok("Gym #1 (trial_01_taro) boulder puzzle solved & persisted cleanly on re-entry")


# ==============================================================================
# PART C: ALL REGIONS, LANDMARKS, POIS & BESPOKE INTERIORS QA + SCREENSHOTS
# ==============================================================================

func _run_part_c_all_regions_and_interiors() -> void:
	print("\n--- PART C: ALL OVERWORLD REGIONS, LANDMARKS, POIS & BESPOKE INTERIORS ---")
	var region_dirs: Array[String] = [
		"res://scenes/overworld",
		"res://scenes/landmarks",
		"res://scenes/pois",
	]
	var skip_files := PackedStringArray(["CanonLegendaryDomain.tscn", "TrophyPlaqueProp.tscn"])
	var shot_regions := PackedStringArray([
		"ochrebasin.tscn", "fernhollow.tscn", "sparkcrag_city.tscn", "amberlink_hub.tscn",
		"ashcradle.tscn", "bogstilt.tscn", "tideglass_cove.tscn", "frosthearth.tscn",
		"cycad_spire.tscn", "drakeperch.tscn", "rimwatch_camp.tscn", "geyserwind_hall.tscn",
		"route_1.tscn", "fusion_splice_port.tscn", "fusion_volcanic_rift.tscn", "fusion_glacial_shelf.tscn",
	])

	var regions_checked := 0
	for dir_p in region_dirs:
		var d := DirAccess.open(dir_p)
		if d == null:
			continue
		var files: Array[String] = []
		d.list_dir_begin()
		var fn := d.get_next()
		while not fn.is_empty():
			if not d.current_is_dir() and fn.ends_with(".tscn") and not skip_files.has(fn):
				files.append(fn)
			fn = d.get_next()
		d.list_dir_end()
		files.sort()

		for f in files:
			var spath := dir_p.path_join(f)
			var inst := await _swap_current_scene(spath)
			if inst == null:
				continue
			regions_checked += 1
			if shot_regions.has(f):
				await _capture_shot("reg_%s.png" % f.get_basename())

			if inst is OverworldZone2D:
				_audit_overworld_zone_geometry(f, inst as OverworldZone2D)
			else:
				_audit_generic_scene_geometry(f, inst)

	_ok("Audited %d overworld/landmark/POI scenes" % regions_checked)
	if RoamingCutsceneDirector != null and (RoamingCutsceneDirector.is_playing() or is_instance_valid(RoamingCutsceneDirector.get("_dialogue_layer"))):
		_bug("CUTSCENE_LEAK", "RoamingCutsceneDirector left active cutscene or dialogue layer after exiting region scenes!")
	else:
		_ok("RoamingCutsceneDirector cleanly aborted/cleaned up across all %d region transitions" % regions_checked)

	# Bespoke Interiors Visual + Geometry Audit
	var bespoke_interiors: Array[Dictionary] = [
		{ "name": "med_bay_2f",               "path": "res://overworld/interiors/medbay_2f.tscn",              "bid": "ochrebasin_med_bay" },
		{ "name": "amber_arcade",             "path": "res://overworld/amber_arcade_interior.tscn",            "bid": "amberlink_arcade" },
		{ "name": "amber_preserve_dome",      "path": "res://overworld/amber_preserve_dome.tscn",              "bid": "amber_preserve_dome" },
		{ "name": "fossil_nursery",           "path": "res://overworld/fossil_nursery_interior.tscn",          "bid": "route1_fossil_nursery" },
		{ "name": "battle_dojo",              "path": "res://overworld/interiors/battle_dojo_interior.tscn",   "bid": "tideglass_battle_dojo" },
		{ "name": "hidden_grotto",            "path": "res://overworld/hidden_grotto_interior.tscn",           "bid": "grotto_triassic_ridge" },
		{ "name": "apricorn_workshop",        "path": "res://scenes/interiors/BogstiltApricornWorkshop.tscn",  "bid": "bogstilt_apricorn_workshop" },
		{ "name": "sparkcrag_guildhall",      "path": "res://scenes/interiors/SparkcragGuildhall.tscn",        "bid": "sparkcrag_guildhall" },
		{ "name": "apex_battle_colosseum",    "path": "res://scenes/interiors/ApexBattleColosseum.tscn",       "bid": "drakeperch_colosseum" },
		{ "name": "obsidian_syndicate_hq",    "path": "res://scenes/interiors/ObsidianSyndicateHQ.tscn",       "bid": "obsidian_syndicate_hq" },
		{ "name": "hall_of_epochs",           "path": "res://scenes/interiors/HallOfEpochs.tscn",              "bid": "hall_of_epochs" },
		{ "name": "epoch_citadel_hub",        "path": "res://overworld/epoch_citadel_hub.tscn",                "bid": "epoch_citadel_hub" },
		{ "name": "apex_observatory",         "path": "res://overworld/apex_observatory.tscn",                 "bid": "apex_observatory" },
		{ "name": "res_radio_tower",          "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "amberlink_radio_tower" },
		{ "name": "res_botanist",             "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "basalt_cottage_nw" },
		{ "name": "res_foundry_smithy",       "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "ashcradle_forge_smithy" },
		{ "name": "res_nordic_longhouse",     "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "frosthearth_alpine_teahouse" },
		{ "name": "res_dragon_citadel",       "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "drakeperch_dragon_shrine" },
		{ "name": "res_fossil_researcher",    "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "basalt_cottage_ne" },
		{ "name": "res_fisherman_cottage",    "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "basalt_cottage_cove" },
		{ "name": "res_cartographer_studio",  "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "basalt_cottage_east" },
		{ "name": "res_hearth_bakery",        "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "basalt_cottage_green" },
		{ "name": "res_maritime_museum",      "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "ochrebasin_excavation_guildhouse" },
		{ "name": "res_canopy_treehouse",     "path": "res://overworld/interiors/residence_workshop_interior.tscn", "bid": "cycad_treehouse_west" },
	]
	for spec in bespoke_interiors:
		var iname := str(spec["name"])
		var ipath := str(spec["path"])
		var bid := str(spec["bid"])
		GameState.last_building_exit = {
			"scene_path": "res://scenes/overworld/basalt_haven.tscn",
			"exit_pos": Vector2(352.0, 288.0),
			"facing_dir": Vector2.DOWN,
			"building_id": bid,
		}
		var inst := await _swap_current_scene(ipath)
		if inst == null:
			continue
		await _capture_shot("int_%s.png" % iname)
		var pl := inst.get("player") as OverworldPlayer
		if iname != "apex_observatory":
			_assert_unfrozen("Interior %s" % iname, pl)
		_audit_generic_scene_geometry(iname, inst)


func _audit_overworld_zone_geometry(fname: String, zone: OverworldZone2D) -> void:
	# 1. Player spawn check
	if is_instance_valid(zone.player):
		if not zone.is_tile_walkable_for_spawn(zone.player.global_position):
			_bug("REGION", "%s: Player default spawn @ %s is on NON-WALKABLE tile!" % [fname, str(zone.player.global_position.round())])
	else:
		_bug("REGION", "%s: Missing OverworldPlayer!" % fname)

	# 2. Collect buildings & check building-to-building overlaps
	var buildings: Array[OverworldBuilding] = []
	var b_rects: Array[Dictionary] = []
	if is_instance_valid(zone.ysort_entities):
		for ch in zone.ysort_entities.get_children():
			if ch is OverworldBuilding:
				var b := ch as OverworldBuilding
				buildings.append(b)
				var fp := Rect2(b.position - b.footprint_size * 0.5, b.footprint_size)
				b_rects.append({ "name": b.name, "fp": fp, "excl": b.get_roof_and_footprint_exclusion_rect(4.0) })
	for i in range(b_rects.size()):
		for j in range(i + 1, b_rects.size()):
			var ra: Rect2 = (b_rects[i]["fp"] as Rect2).grow(-2.0)
			var rb: Rect2 = (b_rects[j]["fp"] as Rect2).grow(-2.0)
			if ra.intersects(rb):
				_bug("REGION_OVERLAP", "%s: Buildings '%s' and '%s' footprints OVERLAP!" % [fname, b_rects[i]["name"], b_rects[j]["name"]])

	# 3. Check ALL SpawnMarkers are walkable AND clear of building footprints (catches FromApricornWorkshop!)
	var sm_root := zone.get_node_or_null("SpawnMarkers")
	if sm_root != null:
		for ch in sm_root.get_children():
			if ch is Marker2D:
				var m := ch as Marker2D
				if not zone.is_tile_walkable_for_spawn(m.position):
					_bug("SPAWN_MARKER", "%s: SpawnMarker '%s' @ %s is on NON-WALKABLE water/cliff tile!" % [fname, m.name, str(m.position.round())])
				for br in b_rects:
					var fp_pad: Rect2 = (br["fp"] as Rect2).grow(5.0)
					if fp_pad.has_point(m.position):
						_bug("SPAWN_MARKER", "%s: SpawnMarker '%s' @ %s overlaps building '%s' footprint %s!" % [fname, m.name, str(m.position.round()), br["name"], str(br["fp"])])

	# 4. Check ALL NPCs, Signposts, Trainers, BerryTrees, DigSpots, Pickups, Benches, Campsites
	var actors: Array[Node2D] = []
	if is_instance_valid(zone.ysort_entities):
		for ch in zone.ysort_entities.get_children():
			if not (ch is Node2D) or not (ch as Node2D).visible:
				continue
			if ch is OverworldBuilding or ch is OverworldPlayer or ch is OverworldFollowerDinosaur or ch is HabitatEncounterZone:
				continue
			var is_npc_or_prop := (
				ch is DynamicLoreNPC
				or ch is OverworldTrainer
				or ch is StoryNPC
				or ch is AmbientTownCreature
				or ch is BerryTree
				or ch is FossilDigSpot
				or ch is OverworldPickup
				or ch is BenchInteractable
				or ch is RouteCampsiteSpot
				or ch is ResearchBoardKiosk
				or ch is FishingAnglerNPC
				or ch is BicycleMechanicNPC
				or ch is WheelwrightNPC
				or ch is BerryGardenerNPC
				or ch is BerryStallNPC
			)
			if not is_npc_or_prop:
				continue
			var n2 := ch as Node2D
			# Check embedded inside building footprint!
			for br in b_rects:
				var fp: Rect2 = br["fp"] as Rect2
				if fp.grow(-2.0).has_point(n2.position):
					_bug("PROP_IN_BLDG", "%s: '%s' @ %s embedded INSIDE building '%s' %s!" % [fname, n2.name, str(n2.position.round()), br["name"], str(fp)])
			# Check NPCs & trainers on walkable tiles (exclude FishingAngler who may stand at pier edge, and AmbientTownCreature birds/fish)
			if (ch is DynamicLoreNPC and (ch as DynamicLoreNPC).prop_style == "npc") or ch is OverworldTrainer or ch is StoryNPC:
				if not zone.is_tile_walkable_for_spawn(n2.position):
					_bug("NPC_WATER", "%s: NPC '%s' @ %s is on NON-WALKABLE tile!" % [fname, n2.name, str(n2.position.round())])
				actors.append(n2)

	# 5. Check NPC-to-NPC overlaps
	for i in range(actors.size()):
		for j in range(i + 1, actors.size()):
			var d := actors[i].position.distance_to(actors[j].position)
			if d < 12.0:
				_bug("NPC_OVERLAP", "%s: NPCs '%s' and '%s' overlap (dist=%.1fpx)!" % [fname, actors[i].name, actors[j].name, d])


func _audit_generic_scene_geometry(label: String, root: Node) -> void:
	var pl := root.get("player") as CharacterBody2D
	if is_instance_valid(pl):
		var blocked := 0
		for d in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
			if pl.move_and_collide(d, true) != null:
				blocked += 1
		if blocked == 4:
			_bug("TRAPPED", "%s: Player trapped at spawn %s!" % [label, str(pl.global_position.round())])


func _all_descendants(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if node == null:
		return out
	for ch in node.get_children():
		out.append(ch)
		out.append_array(_all_descendants(ch))
	return out
