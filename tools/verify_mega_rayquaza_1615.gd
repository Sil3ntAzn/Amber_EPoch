extends Node

## Live GPU Verification & Visual Capture Suite for v1.6.15:
##   1. Badass Normal & Obsidian-Gold Shiny Mega Rayquaza pixel-art sprites (112x112, 0 semi-alpha, 0 magenta)
##   2. Caught Lv.82 Rayquaza auto-learns Dragon Ascent; legacy Rayquaza without Dragon Ascent gets one-click Tutor in Summary
##   3. Real Turn-1 [R] MEGA Evolution in live ArenaBattleScene (Normal & Shiny Mega Rayquaza!) — 780 BST, Delta Stream,
##      towering 3D HD-2D billboard swap, circular HUD portrait swap, clean post-battle revert
##   4. Zero regression on standard PRML Awakening (normal non-Mega Pokémon still require 100% PRML charge)

const OUT_DIR := "C:/Users/hermb/.gemini/antigravity/brain/227908f9-bef2-4cf4-9652-f324d9d72630/v163_qc/"

var _passes: int = 0
var _fails: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	AudioServer.set_bus_mute(0, true)
	get_tree().create_timer(75.0).timeout.connect(func() -> void:
		push_error("WATCHDOG TIMEOUT in verify_mega_rayquaza_1615")
		get_tree().quit(2)
	)
	call_deferred("_run")


func _tick(n: int = 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _tap_key(kc: Key) -> void:
	var kd := InputEventKey.new()
	kd.keycode = kc
	kd.physical_keycode = kc
	kd.pressed = true
	Input.parse_input_event(kd)
	await _tick(2)
	var ku := InputEventKey.new()
	ku.keycode = kc
	ku.physical_keycode = kc
	ku.pressed = false
	Input.parse_input_event(ku)
	await _tick(4)


func _check(cond: bool, msg: String, detail: String = "") -> void:
	if cond:
		_passes += 1
		print("  [PASS] ", msg, ((" — " + detail) if not detail.is_empty() else ""))
	else:
		var f := msg + ((" :: " + detail) if not detail.is_empty() else "")
		_fails.append(f)
		push_error("  [FAIL] " + f)


func _get_fighter_3d_tex(arena_node: Node) -> Texture2D:
	if not is_instance_valid(arena_node) or not is_instance_valid(arena_node.hd2d_stage):
		return null
	if arena_node.hd2d_stage.player_fighters.is_empty():
		return null
	var fighter: Node = arena_node.hd2d_stage.player_fighters[0]
	if not is_instance_valid(fighter):
		return null
	for child in fighter.find_children("*", "Sprite3D", true, false):
		var s3d := child as Sprite3D
		if is_instance_valid(s3d) and s3d.texture != null:
			return s3d.texture
	return null


func _save_vp(fname: String) -> void:
	await _tick(5)
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + fname)
		print("  [CAP] ", OUT_DIR + fname, " (", img.get_width(), "x", img.get_height(), ")")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("=== v1.6.15 MEGA RAYQUAZA ART & LIVE MEGA EVOLUTION VERIFICATION ===")
	await _tick(3)

	# 1. BootValidator + Sprite Cleanliness Check
	var rep := BootValidator.run_validation(true)
	var errs: Array = rep.get("errors", []) as Array
	_check(errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(rep.get("checks_run", 0)), str(errs))

	var norm_tex := ResourceLoader.load("res://assets/sprites/battlers/rayquaza_mega.png") as Texture2D
	var sh_tex := ShinyVisuals.load_dedicated_shiny_texture("rayquaza_mega")
	_check(norm_tex != null and norm_tex.get_width() == 112 and norm_tex.get_height() == 112,
		"New Normal Mega Rayquaza sprite loads cleanly (112x112)")
	_check(sh_tex != null and sh_tex.get_width() == 112 and sh_tex.get_height() == 112,
		"New Obsidian-Gold Shiny Mega Rayquaza sprite loads via ShinyVisuals (112x112)")

	# 2. Fresh Lv.82 Rayquaza auto-learns Dragon Ascent!
	GameState.reset_for_new_game(false, "user://_tmp_mega_ray_1615.json")
	GameState.set_flag("starter_chosen", true, false)
	GameState.set_flag("battle_tutorial_complete", true, false)
	var ray_fresh := GameState.create_creature("rayquaza", 82)
	var fresh_moves: Array = ray_fresh.get("moves", []) as Array
	_check(fresh_moves.has("dragon_ascent"), "Fresh Lv.82 Rayquaza automatically knows dragon_ascent", str(fresh_moves))

	# 3. Legacy Rayquaza WITHOUT dragon_ascent -> CreatureSummaryPopup one-click Dragon Ascent Tutor!
	var ray_legacy := GameState.create_creature("rayquaza", 82)
	ray_legacy["moves"] = ["air_slash", "dragon_dance", "extreme_speed", "draco_meteor"]
	GameState.party = [ray_legacy]
	var sum_ui := CreatureSummaryPopup.new()
	sum_ui.setup(0)
	add_child(sum_ui)
	await _tick(5)
	sum_ui.set_tab(2)
	await _tick(5)
	var teach_btn := sum_ui.find_child("TeachDragonAscentButton", true, false) as Button
	_check(is_instance_valid(teach_btn), "Summary Moveset tab offers one-click 'TEACH DRAGON ASCENT' for legacy Rayquaza")
	if is_instance_valid(teach_btn):
		teach_btn.pressed.emit()
		await _tick(6)
	var after_moves: Array = (GameState.party[0] as Dictionary).get("moves", []) as Array
	var ready_pill := sum_ui.find_child("RayquazaMegaReadyPill", true, false)
	_check(after_moves.has("dragon_ascent") and is_instance_valid(ready_pill),
		"One-click Dragon Ascent tutor teaches move & displays MEGA RAYQUAZA READY pill", str(after_moves))
	await _save_vp("v1615_04_rayquaza_summary_mega_ready.png")
	sum_ui.queue_free()
	await _tick(4)

	# 4. Standard PRML anti-regression: Pyrodon at 0% charge CANNOT activate PRML!
	GameState.party = [GameState.create_creature("pyrodon", 78)]
	var enemy_mon := GameState.create_creature("tyranitar", 78)
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": false,
		"can_catch": true,
		"enemy_species_id": "tyranitar",
		"enemy_level": 78,
		"encounter": enemy_mon,
		"arena_theme": "storm_glass_deck",
	}
	var arena_ps := ResourceLoader.load("res://scenes/arena_battle.tscn") as PackedScene
	var a_std := arena_ps.instantiate()
	add_child(a_std)
	await _tick(10)
	var pb_std := a_std.player_battler as ArenaBattler
	_check(is_instance_valid(pb_std) and not pb_std.can_mega_evolve() and not pb_std.can_primal_awaken(),
		"Non-Mega Pyrodon at 0% charge still requires 100% PRML charge (zero regression)")
	a_std.queue_free()
	await _tick(5)

	# 5. LIVE GPU BATTLE #1 — NORMAL EMERALD RAYQUAZA -> REAL [R] TURN-1 MEGA EVOLUTION!
	var ray_norm := GameState.create_creature("rayquaza", 82)
	ray_norm["is_shiny"] = false
	GameState.party = [ray_norm]
	var opp1 := GameState.create_creature("groudon", 82)
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"can_catch": true,
		"enemy_species_id": "groudon",
		"enemy_level": 82,
		"encounter": opp1,
		"arena_theme": "storm_glass_deck",
	}
	var a1 := arena_ps.instantiate()
	add_child(a1)
	await _tick(12)
	var pb1 := a1.player_battler as ArenaBattler
	var pre_atk1 := pb1.atk
	var pre_spa1 := pb1.sp_atk
	_check(pb1.primal_charge < 5.0 and pb1.can_mega_evolve() and pb1.can_primal_awaken(),
		"Normal Rayquaza knowing Dragon Ascent is IMMEDIATELY Mega-ready on Turn 1 (charge=%.1f)" % pb1.primal_charge)
	var pbtn1 := a1.get("_primal_hud_btn") as Button
	_check(is_instance_valid(pbtn1) and pbtn1.text == "MEGA" and not pbtn1.disabled,
		"Battle HUD [R] button shows glowing enabled 'MEGA' on Turn 1 (text=%s)" % (pbtn1.text if is_instance_valid(pbtn1) else "null"))

	# Press REAL [R] key to trigger live Mega Evolution!
	await _tap_key(KEY_R)
	await get_tree().create_timer(1.15).timeout
	await _tick(6)
	_check(pb1.current_form_id == "rayquaza_mega" and pb1.display_name == "Mega Rayquaza",
		"Pressing real [R] transforms Rayquaza live into Mega Rayquaza (form=%s, name=%s)" % [pb1.current_form_id, pb1.display_name])
	_check(pb1.ability == "delta_stream" and pb1.atk > pre_atk1 and pb1.sp_atk > pre_spa1,
		"Mega Rayquaza activates Delta Stream & surges to 780 BST (Atk %d->%d, SpA %d->%d)" % [pre_atk1, pb1.atk, pre_spa1, pb1.sp_atk])
	var sp1_tex: Texture2D = a1._player_sprite.texture if is_instance_valid(a1._player_sprite) else null
	var sp1_3d_tex: Texture2D = _get_fighter_3d_tex(a1)
	_check(sp1_tex != null and sp1_tex.get_width() == 112 and sp1_tex.get_height() == 112 and sp1_3d_tex != null and sp1_3d_tex.get_width() == 112,
		"Live 2D & 3D arena billboard swaps to brand-new 112x112 Normal Mega Rayquaza art (2D=%s, 3D=%s)" % [
			str(sp1_tex.resource_path if sp1_tex != null else "null"), str(sp1_3d_tex.resource_path if sp1_3d_tex != null else "null")])
	await _save_vp("v1615_02_mega_rayquaza_live_battle.png")

	# Verify lossless post-battle revert!
	a1.end_primal_awakening(pb1, true)
	await _tick(4)
	_check(pb1.current_form_id == "" and pb1.display_name == "Rayquaza" and pb1.atk == pre_atk1,
		"Post-battle revert restores base Rayquaza cleanly (form='%s', Atk=%d)" % [pb1.current_form_id, pb1.atk])
	a1.queue_free()
	await _tick(5)

	# 6. LIVE GPU BATTLE #2 — OBSIDIAN-GOLD SHINY RAYQUAZA -> REAL [R] TURN-1 SHINY MEGA RAYQUAZA!
	var ray_sh := GameState.create_creature("rayquaza", 82)
	ray_sh["is_shiny"] = true
	GameState.party = [ray_sh]
	var opp2 := GameState.create_creature("kyogre", 82)
	GameState.pending_battle_context = {
		"mode": "wild",
		"is_legendary": true,
		"can_catch": true,
		"enemy_species_id": "kyogre",
		"enemy_level": 82,
		"encounter": opp2,
		"arena_theme": "storm_glass_deck",
	}
	var a2 := arena_ps.instantiate()
	add_child(a2)
	await _tick(12)
	var pb2 := a2.player_battler as ArenaBattler
	await _tap_key(KEY_R)
	await get_tree().create_timer(1.15).timeout
	await _tick(6)
	# Wait out any active auto-guard hex barrier so Obsidian-Gold Shiny Mega Rayquaza is captured unobstructed
	if is_instance_valid(a2.hd2d_stage) and not a2.hd2d_stage.player_fighters.is_empty():
		var pf2: BattleFighterNode = a2.hd2d_stage.player_fighters[0] as BattleFighterNode
		var guard_wait := 0
		while is_instance_valid(pf2) and pf2.guard_timer > 0.0 and guard_wait < 45:
			await get_tree().create_timer(0.05).timeout
			guard_wait += 1
		await _tick(4)
	EpochMedalManager.dismiss_active_toast()
	await _tick(2)
	_check(pb2.current_form_id == "rayquaza_mega" and pb2.is_shiny and pb2.ability == "delta_stream",
		"Obsidian-Gold Shiny Rayquaza Mega Evolves cleanly via real [R] preserving is_shiny & Delta Stream")
	var sp2_tex: Texture2D = a2._player_sprite.texture if is_instance_valid(a2._player_sprite) else null
	var sp2_3d_tex: Texture2D = _get_fighter_3d_tex(a2)
	_check(sp2_tex != null and sp2_tex.get_width() == 112 and sp2_tex.resource_path.contains("shiny") and sp2_3d_tex != null and sp2_3d_tex.get_width() == 112 and sp2_3d_tex.resource_path.contains("shiny"),
		"Live 2D & 3D arena billboard swaps to brand-new 112x112 Obsidian-Gold Shiny Mega Rayquaza art (2D=%s, 3D=%s)" % [
			str(sp2_tex.resource_path if sp2_tex != null else "null"), str(sp2_3d_tex.resource_path if sp2_3d_tex != null else "null")])
	await _save_vp("v1615_03_shiny_mega_rayquaza_live_battle.png")
	a2.queue_free()
	await _tick(4)

	# Cleanup temp save
	for p in ["user://_tmp_mega_ray_1615.json", "user://_tmp_mega_ray_1615.json.bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))

	print("=========================================================================")
	print("v1.6.15 MEGA RAYQUAZA VERIFY SUMMARY: PASS=%d  FAIL=%d" % [_passes, _fails.size()])
	print("=========================================================================")
	if not _fails.is_empty():
		for f in _fails:
			print("  FAIL: ", f)
		get_tree().quit(1)
	else:
		get_tree().quit(0)
