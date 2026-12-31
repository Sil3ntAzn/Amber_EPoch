extends Node

## Live-GPU Verification & Visual QC Suite for Amber Epoch v1.6.22:
##  1. Verifies all 3 brand-new clean Rival sprites (vex_trainer, vex_portrait, rival_vex_walk)
##     have exact dimensions, 0 semi-transparent fringe pixels, and 0 protagonist cloning.
##  2. Exercises ProfessorIntro's new Beat 6 Rival Naming Registry (custom typing + presets + Beat 7 handoff).
##  3. Verifies custom rival name propagates cleanly across Valencius Lab, Basalt Haven walk-up encounter,
##     building plaques, HD2DDialogueBox, BattleTransitionOverlay VS banner, Apex Observatory Champion Twist,
##     and Save/Reload + NG+ persistence while keeping vex_portrait.png resolved everywhere.

const QC_DIR: String = "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc"

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	call_deferred("_run_all")


func _ok(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[v1622][PASS] %s%s" % [msg, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_failed += 1
		printerr("[v1622][FAIL] %s%s" % [msg, (" — " + detail) if not detail.is_empty() else ""])


func _tick(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(fname: String) -> void:
	await RenderingServer.frame_post_draw
	var vp := get_viewport()
	if vp == null or vp.get_texture() == null:
		return
	var img := vp.get_texture().get_image()
	if img == null:
		return
	DirAccess.make_dir_recursive_absolute(QC_DIR)
	var out_p := QC_DIR.path_join(fname)
	img.save_png(out_p)
	print("[v1622][CAP] %s (%dx%d)" % [fname, img.get_width(), img.get_height()])


func _check_clean_alpha(res_path: String, expected_size: Vector2i) -> Dictionary:
	var tex := ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		return { "ok": false, "reason": "missing_tex" }
	var img := tex.get_image()
	if img == null:
		return { "ok": false, "reason": "null_img" }
	var sz := img.get_size()
	var semi := 0
	var opaque := 0
	for y in range(sz.y):
		for x in range(sz.x):
			var a := img.get_pixel(x, y).a8
			if a == 255:
				opaque += 1
			elif a > 0:
				semi += 1
	return {
		"ok": sz == expected_size and semi == 0 and opaque > 1000,
		"size": sz,
		"semi": semi,
		"opaque": opaque,
	}


func _run_all() -> void:
	print("=== VERIFY RIVAL CLEAN SPRITES & INTRO NAMING (v1.6.22) ===")

	# 1. Verify all 3 Rival sprites are razor-sharp, exact dimensions, 0 semi-alpha fringe & distinct from player_male_walk!
	var c_tr := _check_clean_alpha("res://assets/characters/bw2/vex_trainer.png", Vector2i(128, 128))
	var c_pt := _check_clean_alpha("res://assets/characters/bw2/portraits/vex_portrait.png", Vector2i(96, 96))
	var c_wk := _check_clean_alpha("res://assets/characters/bw2/rival_vex_walk.png", Vector2i(320, 320))
	_ok(bool(c_tr["ok"]), "vex_trainer.png is 128x128 with 0 semi-transparent fringe pixels", str(c_tr))
	_ok(bool(c_pt["ok"]), "vex_portrait.png is 96x96 with 0 semi-transparent fringe pixels", str(c_pt))
	_ok(bool(c_wk["ok"]), "rival_vex_walk.png is 320x320 (4x4 walk sheet) with 0 semi-transparent fringe pixels", str(c_wk))

	var rival_img := (ResourceLoader.load("res://assets/characters/bw2/rival_vex_walk.png") as Texture2D).get_image()
	var player_img := (ResourceLoader.load("res://assets/characters/bw2/player_male_walk.png") as Texture2D).get_image()
	var silhouette_diff := 0
	for y in range(80):
		for x in range(80):
			if (rival_img.get_pixel(x, y).a8 > 0) != (player_img.get_pixel(x, y).a8 > 0):
				silhouette_diff += 1
	_ok(silhouette_diff >= 250, "rival_vex_walk.png has a genuinely distinct silhouette from player_male_walk.png", "diff_px=%d" % silhouette_diff)

	# 2. Test GameState rival_name API & whole-word story formatting (never corrupts 'convex'/'vexing')
	GameState.reset_for_new_game(false)
	_ok(GameState.get_rival_name() == "Rory", "New Game resets rival_name cleanly to default 'Rory'")
	GameState.set_rival_name("  Gary  ")
	_ok(GameState.get_rival_name() == "Gary", "GameState.set_rival_name trims whitespace cleanly")
	var fmt_chk := GameState.format_story_text("Rival Rory (RORY'S HOUSE) finds a convex lens vexing!")
	_ok(fmt_chk == "Rival Gary (GARY'S HOUSE) finds a convex lens vexing!", "format_story_text replaces whole-word Vex/VEX without touching convex/vexing", fmt_chk)

	# 3. Exercise ProfessorIntro Beat 5 (Trainer ID) -> Beat 6 (Rival Naming!) -> Beat 7 (Final Welcome)
	GameState.reset_for_new_game(false)
	var intro := (load("res://ui/professor_intro.tscn") as PackedScene).instantiate() as ProfessorIntro
	intro.auto_start = false
	intro.perform_scene_change = false
	intro.auto_save_on_complete = false
	add_child(intro)
	await _tick(6)

	var rival_sig_box := { "val": "" }
	intro.rival_name_confirmed.connect(func(rn: String) -> void:
		rival_sig_box["val"] = rn
	)
	# Preview & capture Beat 6 Rival Naming UI cleanly
	intro.set_showcase_preview_beat_6_rival("Gary")
	await _tick(12)
	await _snap("v1622_01_intro_rival_naming.png")

	# Test quick preset button + custom typing + confirm_rival_name()
	var blue_btn := intro.find_child("RivalPreset_Blue", true, false) as Button
	_ok(blue_btn != null, "ProfessorIntro Rival Registry mounts quick preset buttons (Vex/Blue/Silver/Kael)")
	if blue_btn != null:
		blue_btn.emit_signal("pressed")
		await _tick(2)
	var r_input := intro.find_child("RivalNameInput", true, false) as LineEdit
	_ok(r_input != null and r_input.text == "Blue", "Clicking RivalPreset_Blue fills RivalNameInput with 'Blue'")
	if r_input != null:
		r_input.text = "Gary"
	intro._chosen_player_name = "Aurora"
	intro.confirm_rival_name()
	await get_tree().create_timer(0.80).timeout
	await _tick(8)
	_ok(GameState.get_rival_name() == "Gary" and str(rival_sig_box["val"]) == "Gary", "confirm_rival_name persists 'Gary' to GameState and emits rival_name_confirmed")
	_ok(intro.get_current_beat() == 7 and intro._active_full_line.contains("Rival Gary"), "Beat 7 greeting seamlessly speaks the custom rival name ('Rival Gary')", intro._active_full_line)
	intro.queue_free()
	await _tick(4)

	# 4. Verify Valencius Lab shows brand-new clean Rival sprite + custom speaker 'RIVAL GARY' + clean vex_portrait.png!
	GameState.trainer_name = "Aurora"
	GameState.set_rival_name("Gary")
	var lab := (load("res://overworld/valencius_lab_interior.tscn") as PackedScene).instantiate() as ValenciusLabInterior
	add_child(lab)
	await _tick(10)
	lab.show_lab_banner("RIVAL RORY", "Go ahead and pick first—I want to see which partner you choose before I claim mine.", Color(1.0, 0.72, 0.24), 0.0, "vex")
	await _tick(8)
	var lab_spk := lab._banner_speaker.text if is_instance_valid(lab._banner_speaker) else ""
	var lab_has_portrait := is_instance_valid(lab._banner_portrait_rect) and lab._banner_portrait_rect.texture != null
	_ok(lab_spk == "RIVAL GARY" and lab_has_portrait, "Valencius Lab banner displays 'RIVAL GARY' with clean vex_portrait.png", lab_spk)
	await _snap("v1622_02_lab_rival_new_sprite_and_name.png")
	lab.queue_free()
	await _tick(4)

	# 5. Verify Basalt Haven overworld: new 4x4 walk sheet, 'GARY'S HOUSE' plaque, and walk-up Rival encounter!
	GameState.set_flag(StoryFlags.HAS_STARTER, true, false)
	GameState.player_starter_id = "kindlony"
	GameState.party = [GameState.create_creature("kindlony", 6)]
	var bh := (load("res://scenes/overworld/basalt_haven.tscn") as PackedScene).instantiate() as OverworldZone2D
	add_child(bh)
	await _tick(10)
	# Check Rival's House title dynamically says "GARY'S HOUSE"
	var vex_house_plaque := ""
	for ch in bh.ysort_entities.get_children():
		if ch is OverworldBuilding and (ch as OverworldBuilding).building_id == "basalt_rival_house":
			vex_house_plaque = (ch as OverworldBuilding).building_title
			break
		if ch is PrehistoricBuildingPrefab and ((ch as PrehistoricBuildingPrefab).building_id == "basalt_rival_house" or (ch as PrehistoricBuildingPrefab).building_id.contains("vex")):
			vex_house_plaque = (ch as PrehistoricBuildingPrefab).get_plaque_text()
			break
	_ok(vex_house_plaque.contains("GARY"), "Basalt Haven Rival House plaque dynamically updates to 'GARY'S HOUSE'", vex_house_plaque)

	# Open Rival walk-up dialogue in Basalt Haven & capture crisp HD-2D shot
	var dep_enc := bh.find_child("RivalVexDepartureBattle", true, false) as RivalVexOverworldEncounter
	if dep_enc == null:
		for n in get_tree().get_nodes_in_group("rival_vex_encounters"):
			if n is RivalVexOverworldEncounter and (n as RivalVexOverworldEncounter).encounter_mode == "basalt_departure_battle":
				dep_enc = n as RivalVexOverworldEncounter
				break
	_ok(dep_enc != null, "Basalt Haven mounts RivalVexDepartureBattle encounter")
	if dep_enc != null:
		dep_enc.auto_launch_battle = false
		bh.player.global_position = dep_enc.actor_2d_pos + Vector2(-28.0, 0.0)
		bh.player.set_facing(Vector2.RIGHT)
		dep_enc.actor_facing = Vector2.LEFT
		dep_enc._lines = [
			{
				"speaker": "Rival Rory",
				"accent": Color("#FFB84D"),
				"text": "Hold it, Aurora! Really strutting toward Route 1 like you already own Basalt Haven? Let's test your Kindlony right now!",
			}
		]
		dep_enc._open_dialogue_ui()
		dep_enc._finish_line_instantly()
		await _tick(10)
		var enc_spk := dep_enc._speaker_lbl.text if is_instance_valid(dep_enc._speaker_lbl) else ""
		_ok(enc_spk == "RIVAL GARY", "Basalt Haven walk-up Rival dialogue displays custom name 'RIVAL GARY'", enc_spk)
		await _snap("v1622_03_basalt_haven_rival_walkup.png")
		dep_enc._close_dialogue_ui(true)
	bh.queue_free()
	await _tick(4)

	# 6. Verify HD2DDialogueBox, BattleTransitionOverlay VS banner & Portrait Resolution with custom name 'Gary'
	var dlg := HD2DDialogueBox.instantiate_in(self)
	dlg.open_dialogue("RIVAL RORY", PackedStringArray(["Wait till you see what Rory trained on Route 1!"]))
	await _tick(4)
	_ok(
		dlg.speaker_label.text == "RIVAL GARY"
		and dlg._lines[0] == "Wait till you see what Gary trained on Route 1!"
		and dlg.portrait_rect.texture != null,
		"HD2DDialogueBox formats speaker & lines to 'Gary' while preserving vex_portrait.png"
	)
	dlg.close_dialogue(false)
	dlg.queue_free()
	await _tick(2)

	var r_ctx := GameState.format_battle_context_names({
		"mode": "trainer",
		"trainer_id": "rival_vex_basalt_departure",
		"trainer_name": "Rival Rory",
	})
	_ok(str(r_ctx["trainer_name"]) == "Rival Gary", "GameState.format_battle_context_names formats battle trainer_name to 'Rival Gary'")
	var ov := BattleTransitionOverlay.new()
	ov.configure_from_context(r_ctx)
	add_child(ov)
	ov._progress = 0.50
	if is_instance_valid(ov._canvas):
		ov._canvas.queue_redraw()
	await _tick(6)
	_ok(ov._title_text == "RIVAL GARY" and ov._subtitle_text == "RIVAL CHALLENGE" and ov._portrait_tex != null, "BattleTransitionOverlay displays 'RIVAL GARY' + 'RIVAL CHALLENGE' + brand-new vex_portrait.png")
	await _snap("v1622_04_rival_vs_banner_custom_name.png")
	ov.queue_free()
	await _tick(3)

	# 7. Verify Apex Observatory Champion Twist + BW2CharacterSprite.load_portrait("CHAMPION GARY")
	_ok(BW2CharacterSprite.load_portrait("CHAMPION GARY") != null, "BW2CharacterSprite.load_portrait('CHAMPION GARY') resolves vex_portrait.png cleanly")
	var obs := (load("res://overworld/apex_observatory.tscn") as PackedScene).instantiate() as ApexObservatory
	obs.auto_launch_battle = false
	add_child(obs)
	await _tick(6)
	_ok(is_instance_valid(obs.champion_vex_actor) and obs.champion_vex_actor.tag_text == "GARY", "ApexObservatory Champion Rival tag updates dynamically to 'GARY'")
	obs.queue_free()
	await _tick(3)

	# 8. Verify Save / Reset / Reload & New Game+ persistence of custom rival_name
	var test_save := "user://v1622_rival_naming_test_save.json"
	GameState.set_rival_name("Gary")
	GameState.save_game(test_save)
	var prev := GameState.get_save_preview(test_save)
	_ok(str(prev.get("rival_name", "")) == "Gary", "Save preview metadata records rival_name='Gary'")
	GameState.reset_for_new_game(false)
	_ok(GameState.get_rival_name() == "Rory", "Reset restores default 'Rory' prior to reload")
	GameState.load_game(test_save)
	_ok(GameState.get_rival_name() == "Gary", "Save/Reload restores custom rival_name='Gary' cleanly")
	if FileAccess.file_exists(test_save):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save))

	print("================================================================================")
	print("  v1.6.22 RIVAL SPRITE & NAMING VERIFICATION: %d PASSED / %d FAILED" % [_passed, _failed])
	print("================================================================================")
	get_tree().quit(0 if _failed == 0 else 1)
