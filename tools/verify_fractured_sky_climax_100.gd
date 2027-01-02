extends Node

## Verification 100 — Worldhearth Observatory: The Fractured Sky Climax Cutscene,
## Sky-Rift Sealing Beam, Completion Persistence & Kindle Museum Trophy Plaque
##
## Captures:
##   1. _visual_check/100a_fractured_sky_seal_beam.png
##   2. _visual_check/100b_fractured_sky_complete.png
##   3. _visual_check/100c_museum_fractured_sky_plaque.png

const OBSERVATORY_SCENE := "res://scenes/pois/WorldhearthObservatory.tscn"
const MUSEUM_SCENE := "res://scenes/pois/KindleMuseum.tscn"
const CAP_BEAM := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/100a_fractured_sky_seal_beam.png"
const CAP_DONE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/100b_fractured_sky_complete.png"
const CAP_PLAQUE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/100c_museum_fractured_sky_plaque.png"
const TMP_SAVE := "user://verify_100_fractured_sky_climax.json"

var _passed: int = 0
var _failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _count_stylebox_flats(node: Node) -> int:
	var c := 0
	if node is Control:
		var ctrl := node as Control
		for sb_name in ["panel", "normal", "hover", "pressed", "focus"]:
			if ctrl.has_theme_stylebox_override(sb_name):
				var sb := ctrl.get_theme_stylebox(sb_name)
				if sb is StyleBoxFlat:
					c += 1
	for ch in node.get_children():
		c += _count_stylebox_flats(ch)
	return c


func _save_screenshot(path: String, tag: String) -> bool:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		push_error("[%s] Empty viewport image!" % tag)
		return false
	var err := img.save_png(path)
	if err != OK:
		push_error("[%s] Failed saving %s (err=%d)" % [tag, path, err])
		return false
	print("[%s] Saved %s (%dx%d)" % [tag, path, img.get_width(), img.get_height()])
	return true


func _ready() -> void:
	await get_tree().process_frame
	print("=== VERIFY 100: FRACTURED SKY CLIMAX & TROPHY PLAQUE ===")

	# 1. BootValidator
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_assert_ok(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks_run", 0)), str(bv_errs))

	# 2. Seed Act 3 post-Guzzlord state with a full 6-member squad & known playtime
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.main_story_act = 3
	GameState.set_flag("act3_complete", true)
	GameState.rift_capacitor_shattered = true
	GameState.side_story_progress["fractured_sky"] = 3
	GameState.relic_shards = 10
	GameState.playtime_sec = 4325.5
	var squad: Array[String] = ["kindlony", "tyrantrum", "poipole", "nihilego", "guzzlord", "rayquaza"]
	GameState.party.clear()
	for sp in squad:
		GameState.party.append(GameState.create_creature(sp, 75))

	# 3. Load WorldhearthObservatory & verify pre-climax ObservatorySkyRift is active
	var obs_ps := load(OBSERVATORY_SCENE) as PackedScene
	var obs := obs_ps.instantiate() as WorldhearthObservatory
	obs.auto_trigger_roamer_cutscene = false
	obs.auto_trigger_fractured_sky = false
	add_child(obs)
	for _i in range(6):
		await get_tree().process_frame

	_assert_ok(
		is_instance_valid(obs.observatory_sky_rift) and obs.observatory_sky_rift.is_rift_active() and obs.observatory_sky_rift.visible,
		"Pre-climax ObservatorySkyRift active above WorldhearthObservatory"
	)

	obs.open_ultra_rift_picker()
	_assert_ok(not is_instance_valid(obs._modal_layer), "Summit encounter cannot be bypassed")
	# Return from the battle scene, where rewards have already been granted.
	SideStoryManager.complete_guzzlord_summit_boss(false, false)
	obs.refresh_fractured_sky_visuals()
	await get_tree().process_frame
	_assert_ok(obs.observatory_sky_rift.is_rift_active() and obs._skylight_rift_root.visible,
		"Rift remains visible while the seal is pending")
	# 4. Run full play_fractured_sky_climax_cutscene & capture peak sealing beam + clear-sky completion banner
	var cap_state: Dictionary = { "beam": false }
	var res := await obs.play_fractured_sky_climax_cutscene({
		"fast_mode": true,
		"line_hold_sec": 0.08,
		"hold_beam_sec": 0.40,
		"pin_banner": true,
		"on_seal_beam_peak": func() -> void:
			await get_tree().process_frame
			cap_state["beam"] = await _save_screenshot(CAP_BEAM, "CAPTURE 100A"),
	})

	for _f in range(5):
		await get_tree().process_frame
	var done_cap_ok := await _save_screenshot(CAP_DONE, "CAPTURE 100B")

	var rec := GameState.get_side_story_plaque_record("fractured_sky")
	var rec_party: Array = rec.get("finishing_party_species", []) as Array
	var party_matches := rec_party.size() == squad.size()
	if party_matches:
		for si in range(squad.size()):
			if str(rec_party[si]) != squad[si]:
				party_matches = false

	_assert_ok(
		bool(res.get("ok", false))
		and int(GameState.side_story_progress.get("fractured_sky", 0)) == 4
		and GameState.relic_shards == 25
		and (not obs.observatory_sky_rift.is_rift_active())
		and (not obs.observatory_sky_rift.visible)
		and bool(cap_state["beam"]) and done_cap_ok,
		"Climax sealed sky rift, set fractured_sky=4, awarded +15 Relic Shards (10->25), & captured 100a/100b",
		"res=%s shards=%d rift_vis=%s" % [str(res), GameState.relic_shards, str(obs.observatory_sky_rift.visible)]
	)

	_assert_ok(
		bool(rec.get("cleared", false))
		and float(rec.get("completion_timestamp_playtime_sec", 0.0)) >= 4325.0
		and party_matches
		and GameState.is_side_story_plaque_mounted("plaque_side_fractured_sky"),
		"side_story_plaque_records['fractured_sky'] captured cleared=true, playtime_sec, and all 6 party species",
		"rec=%s" % str(rec)
	)

	# 5. Re-entry guard & input unlock verification
	var guard_res := await obs.play_fractured_sky_climax_cutscene({ "fast_mode": true })
	_assert_ok(
		(not bool(guard_res.get("ok", true)))
		and str(guard_res.get("reason", "")) == "already_completed"
		and GameState.relic_shards == 25
		and (not obs.is_input_locked()),
		"Step 4 re-entry guard prevented double-run/double-payout & player input unlocked cleanly",
		"guard=%s shards=%d locked=%s" % [str(guard_res), GameState.relic_shards, str(obs.is_input_locked())]
	)

	SideStoryManager.dismiss_side_story_banner()
	obs.open_ultra_rift_picker()
	await get_tree().process_frame
	var choices := obs._modal_layer.find_child("Signals", true, false) if is_instance_valid(obs._modal_layer) else null
	var available := ChronoRiftManager.get_all_ultra_beast_ids()
	var all_present := is_instance_valid(choices) and choices.get_child_count() == available.size()+1
	var venue := preload("res://scripts/hd2d/battle_venue.gd")
	var art := preload("res://scripts/world/legendary_backdrops.gd")
	var sites := {}
	for id in available:
		var battle := ChronoRiftManager.build_ultra_beast_battle_context(id, 70)
		var site := venue.choose(battle, "geyserwind_hall")
		var backdrop := str(art.for_species(id).get("file", ""))
		if site[0] == "domain_" + id and not backdrop.is_empty() and ResourceLoader.exists(venue.Trail.ART + backdrop):
			sites[backdrop] = true
		all_present = all_present and choices.get_node_or_null(id) is Button
	_assert_ok(sites.size() == 11, "All eleven targets have distinct, loadable battle backdrops")
	_assert_ok(all_present and available.size() == 11, "All eleven post-story signals and Back are selectable")
	if all_present:
		(choices.get_node("kartana") as Button).pressed.emit()
		_assert_ok(not is_instance_valid(obs._modal_layer) and obs._last_battle_context.get("enemy_species_id") == "kartana"
			and obs._last_battle_context.get("field_effect_id") == FieldEffectManager.FIELD_GRASSY,
			"Picker starts the requested encounter on the correct terrain")
	obs.queue_free()
	await get_tree().process_frame

	# 6. Save / Load persistence check
	GameState.save_game(TMP_SAVE)
	GameState.reset_for_new_game(false, TMP_SAVE)
	var reloaded := GameState.load_game(TMP_SAVE)
	var rec_reloaded := GameState.get_side_story_plaque_record("fractured_sky")
	_assert_ok(
		reloaded
		and bool(rec_reloaded.get("cleared", false))
		and float(rec_reloaded.get("completion_timestamp_playtime_sec", 0.0)) >= 4325.0
		and (rec_reloaded.get("finishing_party_species", []) as Array).size() == 6
		and GameState.relic_shards == 25,
		"Save/Load preserved side_story_plaque_records['fractured_sky'] & 6-member finishing party",
		"reloaded=%s rec=%s" % [str(reloaded), str(rec_reloaded)]
	)

	# 7. Kindle Museum Trophy Wing Commemorative Plaque verification & capture 100c
	var mus_ps := load(MUSEUM_SCENE) as PackedScene
	var mus := mus_ps.instantiate() as KindleMuseum
	add_child(mus)
	for _m in range(6):
		await get_tree().process_frame

	var insp := mus.inspect_side_story_plaque("fractured_sky")
	for _m2 in range(4):
		await get_tree().process_frame
	var plaque_panel: Node = insp.get("modal", null) as Node
	var flat_count := _count_stylebox_flats(plaque_panel) if is_instance_valid(plaque_panel) else 99
	var plaque_cap_ok := await _save_screenshot(CAP_PLAQUE, "CAPTURE 100C")
	_assert_ok(
		bool(insp.get("ok", false))
		and bool(insp.get("cleared", false))
		and flat_count == 0
		and plaque_cap_ok,
		"KindleMuseum Fractured Sky Trophy Wing plaque opened (0 StyleBoxFlat) & captured 100c",
		"insp=%s flats=%d" % [str(insp), flat_count]
	)

	mus.close_side_story_plaque_modal()
	mus.queue_free()
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== VERIFY 100 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
