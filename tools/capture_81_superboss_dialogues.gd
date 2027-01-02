extends Node

## End-to-End Verification & Visual Capture Harness for Superboss Dialogues & Themes
## Produces:
##  - D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\81a_cynthia_villa_dialogue.png
##  - D:\Amber Epoch\amber_epoch_bw2_godot\_visual_check\81b_superboss_ace_toast.png

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check"
var _passed: int = 0
var _failed: int = 0


func _chk(label: String, cond: bool, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s %s" % [label, detail])
		print("[FAIL] %s %s" % [label, detail])


func _count_stylebox_flat(root: Node) -> int:
	var count := 0
	if root == null:
		return 0
	if root is Control:
		var ctrl := root as Control
		for sb_name in ["panel", "normal", "hover", "focus", "pressed", "disabled"]:
			if ctrl.has_theme_stylebox_override(sb_name):
				var sb := ctrl.get_theme_stylebox(sb_name)
				if sb is StyleBoxFlat:
					count += 1
	for ch in root.get_children():
		count += _count_stylebox_flat(ch)
	return count


func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _tap(code: Key) -> void:
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.pressed = down
		get_viewport().push_input(key, true)


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var out_path := "%s/%s" % [OUT_DIR, filename]
	var err := img.save_png(out_path)
	_chk("Saved capture %s (%dx%d)" % [filename, img.get_width(), img.get_height()], err == OK and img.get_width() > 0)


func _ready() -> void:
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== SUPERBOSS DIALOGUES & THEMES VERIFICATION (81) ===")

	# 1. BootValidator (must be 0 errors)
	var rep: Dictionary = BootValidator.run_validation(false)
	_chk(
		"BootValidator passed (0 errors / %d checks)" % int(rep.get("checks_run", 0)),
		bool(rep.get("passed", false)) and int(rep.get("error_count", 1)) == 0,
		str(rep.get("errors", []))
	)

	# 2. All 7 Superboss trainers loaded from res://data/superboss_dialogues.json
	SuperbossTrainerData.clear_cache()
	var all_sb := SuperbossTrainerData.load_all_from_json()
	_chk("Loaded all 7 superboss trainers from JSON", all_sb.size() == 7, "got=%d" % all_sb.size())
	var red_d: SuperbossTrainerData = all_sb.get("red") as SuperbossTrainerData
	var cyn_d: SuperbossTrainerData = all_sb.get("cynthia") as SuperbossTrainerData
	var n_d: SuperbossTrainerData = all_sb.get("n") as SuperbossTrainerData
	_chk("Red cadence = 18.0 cps & wind mute enabled", red_d != null and is_equal_approx(red_d.text_speed_cps, 18.0) and red_d.mute_bgm_to_wind_on_interact)
	_chk("N fast cadence = 65.0 cps", n_d != null and is_equal_approx(n_d.text_speed_cps, 65.0))
	_chk("Cynthia ambush on enter + choice labels", cyn_d != null and cyn_d.is_ambush_on_enter and cyn_d.choice_accept_label == "Accept Challenge" and cyn_d.choice_decline_label == "Back away slowly...")
	for key in SuperbossTrainerData.CANONICAL_TRAINER_KEYS:
		var td: SuperbossTrainerData = all_sb.get(key) as SuperbossTrainerData
		if td != null:
			var ctx := td.build_battle_context()
			_chk("Recognized habitat for " + key, GameState.HABITAT_ENCOUNTERS.has(ctx.habitat_id)
				and SuperbossTrainerData.COURT_HABITATS.has(td.arena_environment_id))
		var ok_row := (
			td != null
			and not td.dialogue_encounter.is_empty()
			and not td.dialogue_ace_toast.is_empty()
			and not td.dialogue_defeat.is_empty()
			and not td.dialogue_rematch.is_empty()
			and ResourceLoader.exists(td.battle_bgm_path, "AudioStream")
			and ResourceLoader.load(td.battle_bgm_path) is AudioStream
			and td.get_portrait_texture() != null
		)
		_chk("Trainer '%s' dialogues, portrait & BGM path valid" % key, ok_row)

	# 3. Test Red's silent wind ambience + slow "..." typewriter + Champion battle snap
	AudioManager.play_bgm("basalt_haven", 0.0, false)
	var red_npc := SuperbossNPC.new()
	red_npc.trainer_key = "red"
	red_npc.spawn_overworld_sprite = false
	red_npc.perform_scene_change = false
	add_child(red_npc)
	await _wait_frames(2)
	red_npc.interact(false)
	await get_tree().create_timer(0.45).timeout
	_chk("Red interact mutes BGM to mountain wind ambience", AudioManager.current_ambient_id == "amb_mountain_wind", "amb=%s" % AudioManager.current_ambient_id)
	_chk("Red typewriter emitted pitched dialogue bleeps", red_npc.get_bleeps_emitted() > 0, "bleeps=%d" % red_npc.get_bleeps_emitted())
	var red_ctx := red_npc.choose_accept()
	await _wait_frames(3)
	_chk("Red confirm stops wind ambience & requests his battle theme", AudioManager.current_ambient_id == "" and AudioManager.last_requested_bgm_path == red_d.battle_bgm_path, "path=%s amb=%s" % [AudioManager.last_requested_bgm_path, AudioManager.current_ambient_id])
	_chk("Red battle context carries is_superboss & ace toast", bool(red_ctx.get("is_superboss", false)) and str(red_ctx.get("dialogue_ace_toast", "")) == "...!")
	red_npc.queue_free()
	await _wait_frames(2)

	# 4. Test Cynthia's Tideglass Seaside Villa Ambush & capture 81a_cynthia_villa_dialogue.png
	if GameState != null:
		GameState.defeated_trainers.erase("superboss_cynthia")
	var villa_ps := ResourceLoader.load("res://scenes/pois/CynthiaVilla.tscn") as PackedScene
	_chk("Loaded CynthiaVilla.tscn", villa_ps != null)
	var villa: CynthiaVilla = villa_ps.instantiate() as CynthiaVilla
	villa.perform_scene_change = false
	add_child(villa)
	await _wait_frames(8)

	var ambush_ok := villa.trigger_villa_entry_ambush(true)
	await _wait_frames(8)
	_chk("Cynthia villa entry ambush fired immediately", ambush_ok)
	_chk("Cynthia encounter theme requested on entry", AudioManager.last_requested_bgm_path == cyn_d.encounter_bgm_path, "got=%s" % AudioManager.last_requested_bgm_path)
	_chk("Cynthia carved-bronze choice box visible", villa.cynthia_npc.is_choice_box_visible())
	var flat_cnt_villa := _count_stylebox_flat(villa.cynthia_npc.get_dialogue_ui_layer())
	_chk("Cynthia dialogue & choice box have ZERO StyleBoxFlat", flat_cnt_villa == 0, "flat=%d" % flat_cnt_villa)
	var dof_ok := true
	if is_instance_valid(villa.camera) and villa.camera.attributes is CameraAttributesPractical:
		var cap := villa.camera.attributes as CameraAttributesPractical
		dof_ok = (not cap.dof_blur_far_enabled) and (not cap.dof_blur_near_enabled) and cap.dof_blur_amount <= 0.001
	_chk("CynthiaVilla enforces ZERO DOF blur", dof_ok)

	await _capture("81a_cynthia_villa_dialogue.png")

	# Verify decline ("Back away slowly...") and accept ("Accept Challenge") transitions
	var declined_flag := [false]
	villa.cynthia_npc.challenge_declined.connect(func(_d: SuperbossTrainerData) -> void: declined_flag[0] = true)
	_tap(KEY_S)
	_tap(KEY_E)
	await _wait_frames(3)
	_chk("Cynthia 'Back away slowly...' emits decline cleanly", declined_flag[0])

	villa.cynthia_npc.on_villa_entered(false)
	for i in range(12):
		await _wait_frames(12)
		if villa.cynthia_npc.is_choice_box_visible():
			break
		_tap(KEY_E)
	_chk("Villa window input advances to challenge", villa.cynthia_npc.is_choice_box_visible())
	await _wait_frames(12)
	# Keep the villa's live return bookkeeping. Intercept the transition only
	# after the villa receives the challenge so this fixture stays in the tree.
	villa.cynthia_npc.perform_scene_change = true
	villa.cynthia_npc.challenge_accepted.connect(func(_ctx: Dictionary) -> void:
		villa.cynthia_npc.perform_scene_change = false
	)
	# An underlevelled party defaults to Back away. Choose Accept explicitly.
	_tap(KEY_W)
	_tap(KEY_E)
	var cyn_ctx := villa.get_last_battle_context()
	_chk("Villa window input starts Cynthia battle", str(cyn_ctx.get("trainer_id", "")) == "superboss_cynthia")
	await _wait_frames(3)
	_chk("Cynthia victory returns to the villa", not GameState.consume_overworld_return_state(villa.scene_file_path).is_empty())
	_chk("Cynthia 'Accept Challenge' requests her battle theme", AudioManager.last_requested_bgm_path == cyn_d.battle_bgm_path, "got=%s" % AudioManager.last_requested_bgm_path)
	villa.queue_free()
	await _wait_frames(4)

	# 5. Test BattleArena Mid-Battle Carved Bronze Ace Toast (non-pausing) & capture 81b_superboss_ace_toast.png
	GameState.party.clear()
	GameState.add_caught_creature(GameState.create_creature("charizard", 78), false)
	GameState.add_caught_creature(GameState.create_creature("kindlony", 76), false)
	GameState.heal_full_party(false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	GameState.set_flag("first_battle_done", true, false)
	if TrainerSettings != null:
		TrainerSettings.battle_tutorial_prompts = false

	# Build Cynthia's live final-ace battle context (Garchomp Lv.78 on field, ready to drop <35% HP!)
	var battle_ctx: Dictionary = cyn_ctx.duplicate(true)
	battle_ctx["party_roster"] = [{ "species_id": "garchomp", "level": 78 }]
	battle_ctx["trainer_roster"] = [{ "species_id": "garchomp", "level": 78 }]
	battle_ctx["arena_environment_id"] = "basalt_stadium"
	battle_ctx["habitat_id"] = "basalt_stadium"
	battle_ctx["suppress_battle_tutorial"] = true
	battle_ctx["weather"] = GameState.Weather.NONE
	GameState.pending_battle_context = battle_ctx

	var arena_ps := ResourceLoader.load("res://scenes/arena_battle.tscn") as PackedScene
	_chk("Loaded arena_battle.tscn", arena_ps != null)
	var arena := arena_ps.instantiate()
	add_child(arena)
	await _wait_frames(12)

	# Clear any opening encounter banner so Garchomp & the Ace Toast own the frame cleanly
	if arena.has_method("fade_out_encounter_banner"):
		arena.call("fade_out_encounter_banner")
	if is_instance_valid(arena.battle_tutorial_controller):
		arena.battle_tutorial_controller.queue_free()

	_chk("BattleArena entered Cynthia's battle_bgm_path", AudioManager.last_requested_bgm_path == cyn_d.battle_bgm_path, "got=%s" % AudioManager.last_requested_bgm_path)

	# Trigger Ace Toast organically via <35% HP on Cynthia's final ace (Garchomp)!
	var target_hp := maxi(1, int(floor(float(arena.enemy_battler.max_hp) * 0.28)))
	arena.enemy_battler.hp = target_hp
	arena.enemy_battler.hp_changed.emit(arena.enemy_battler.hp, arena.enemy_battler.max_hp)
	# Wait 0.45s so slide-in finishes while live real-time combat runs unpaused!
	await get_tree().create_timer(0.45).timeout

	var toast_vis: bool = bool(arena.call("is_superboss_ace_toast_visible"))
	var toast_panel: PanelContainer = arena.call("get_superboss_ace_toast_panel") as PanelContainer
	var not_paused: bool = not get_tree().paused
	var engine_active: bool = is_instance_valid(arena.pb_engine) and bool(arena.pb_engine.battle_active)
	var flat_toast: int = _count_stylebox_flat(toast_panel)
	_chk("Cynthia's final ace Garchomp spawned on field", arena.enemy_battler.species_id == "garchomp", "got=%s" % arena.enemy_battler.species_id)
	_chk("Mid-battle Ace Toast triggered automatically at <35% HP", toast_vis and toast_panel != null and toast_panel.modulate.a >= 0.95 and toast_panel.position.x < 350.0, "pos=%s alpha=%.2f" % [str(toast_panel.position) if toast_panel != null else "nil", toast_panel.modulate.a if toast_panel != null else -1.0])
	_chk("Real-time combat stayed unpaused during Ace Toast", not_paused and engine_active, "paused=%s active=%s" % [str(get_tree().paused), str(engine_active)])
	_chk("Mid-battle Ace Toast uses carved-bronze 9-slice (0 StyleBoxFlat)", flat_toast == 0, "flat=%d" % flat_toast)

	await _capture("81b_superboss_ace_toast.png")

	# Verify post-battle defeat dialogue works cleanly
	arena.queue_free()
	await _wait_frames(4)
	var cyn_post := SuperbossNPC.new()
	cyn_post.trainer_key = "cynthia"
	cyn_post.spawn_overworld_sprite = false
	add_child(cyn_post)
	await _wait_frames(2)
	cyn_post.play_defeat_dialogue(true)
	await _wait_frames(2)
	_chk("SuperbossNPC defeat dialogue opens & marks defeated", cyn_post.is_dialogue_open() and cyn_post.has_been_defeated())
	cyn_post.close_dialogue_ui()
	cyn_post.queue_free()

	print("=== SUMMARY: %d PASSED | %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
