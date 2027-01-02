extends Node

## Verification 101 — Obsidian Ossuary: Echoes of the Accord Climax Cutscene,
## Chrono-Loom Stabilization Beam, Corrupted Rift Unlock & West Alcove Museum Plaque
##
## Captures:
##   1. _visual_check/101a_echoes_accord_stabilize_beam.png
##   2. _visual_check/101b_echoes_accord_complete.png
##   3. _visual_check/101c_museum_echoes_accord_plaque.png

const OSSUARY_SCENE := "res://scenes/pois/ObsidianOssuary.tscn"
const MUSEUM_SCENE := "res://scenes/pois/KindleMuseum.tscn"
const CAP_BEAM := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/101a_echoes_accord_stabilize_beam.png"
const CAP_DONE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/101b_echoes_accord_complete.png"
const CAP_PLAQUE := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/101c_museum_echoes_accord_plaque.png"
const TMP_SAVE := "user://verify_101_echoes_accord_climax.json"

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
	print("=== VERIFY 101: ECHOES OF THE ACCORD CLIMAX & WEST ALCOVE PLAQUE ===")

	# 1. BootValidator
	var bv: Dictionary = BootValidator.run_validation(false)
	var bv_errs: Array = bv.get("errors", []) as Array
	_assert_ok(bv_errs.is_empty(), "BootValidator passed (0 errors, %d checks)" % int(bv.get("checks_run", 0)), str(bv_errs))

	# 2. Seed post-Eternatus Step 3 state with a 6-member finishing squad & known playtime
	GameState.reset_for_new_game(false, TMP_SAVE)
	GameState.main_story_act = 3
	GameState.set_flag("act3_complete", true)
	GameState.side_story_progress["echoes_of_the_accord"] = 3
	GameState.side_story_meta["orin_at_ossuary"] = true
	GameState.side_story_meta["calibrated_rift_tiers"] = ["tectonic_rift", "sky_storm_rift", "sylvan_guardian_rift"]
	GameState.relic_shards = 20
	GameState.playtime_sec = 5842.0
	var squad: Array[String] = ["kindlony", "dialga", "palkia", "giratina", "rayquaza", "kyurem"]
	GameState.party.clear()
	for sp in squad:
		GameState.party.append(GameState.create_creature(sp, 82))

	# 3. Load ObsidianOssuary & confirm pre-climax state (archway unstabilized, Corrupted Rift locked)
	var oss_ps := load(OSSUARY_SCENE) as PackedScene
	var oss := oss_ps.instantiate() as ObsidianOssuary
	oss.auto_trigger_roamer_cutscene = false
	oss.fog_cleared = true
	add_child(oss)
	for _i in range(6):
		await get_tree().process_frame
	oss._apply_fog_state()
	if is_instance_valid(oss._phantom_sprite):
		oss._phantom_sprite.visible = false

	_assert_ok(
		is_instance_valid(oss.chrono_rift_archway)
		and oss.chrono_rift_archway.visible
		and (not oss.is_chrono_archway_stabilized())
		and (not SideStoryManager.is_rift_tier_unlocked("corrupted_rift")),
		"Pre-climax Chrono-Rift Archway active & unstabilized; Corrupted Rift strictly locked"
	)

	# 4. Run play_echoes_of_the_accord_climax_cutscene & capture peak stabilization pulse + completion banner
	var cap_state: Dictionary = { "beam": false }
	var res := await oss.play_echoes_of_the_accord_climax_cutscene({
		"fast_mode": true,
		"line_hold_sec": 0.08,
		"hold_beam_sec": 0.10,
		"pin_banner": true,
		"on_stabilize_beam_peak": func() -> void:
			await get_tree().process_frame
			cap_state["beam"] = await _save_screenshot(CAP_BEAM, "CAPTURE 101A"),
	})

	await get_tree().create_timer(0.55).timeout
	var done_cap_ok := await _save_screenshot(CAP_DONE, "CAPTURE 101B")

	var rec := GameState.get_side_story_plaque_record("echoes_of_the_accord")
	var rec_party: Array = rec.get("finishing_party_species", []) as Array
	var party_matches := rec_party.size() == squad.size()
	if party_matches:
		for si in range(squad.size()):
			if str(rec_party[si]) != squad[si]:
				party_matches = false

	_assert_ok(
		bool(res.get("ok", false))
		and int(GameState.side_story_progress.get("echoes_of_the_accord", 0)) == 4
		and GameState.relic_shards == 40
		and oss.is_chrono_archway_stabilized()
		and SideStoryManager.is_rift_tier_unlocked("corrupted_rift")
		and SideStoryManager.is_accord_lore_tablet_unlocked()
		and is_instance_valid(oss._accord_tablet_prop) and oss._accord_tablet_prop.visible
		and bool(cap_state["beam"]) and done_cap_ok,
		"Climax stabilized Chrono-Rift Archway, unlocked Corrupted Rift + Lore Tablet, awarded +20 Shards (20->40), & captured 101a/101b",
		"res=%s shards=%d stab=%s corrupt=%s" % [
			str(res), GameState.relic_shards, str(oss.is_chrono_archway_stabilized()),
			str(SideStoryManager.is_rift_tier_unlocked("corrupted_rift"))
		]
	)

	_assert_ok(
		bool(rec.get("cleared", false))
		and float(rec.get("completion_timestamp_playtime_sec", 0.0)) >= 5842.0
		and party_matches
		and GameState.is_side_story_plaque_mounted("plaque_side_echoes_of_the_accord"),
		"side_story_plaque_records['echoes_of_the_accord'] recorded cleared=true, playtime_sec, and all 6 party species",
		"rec=%s" % str(rec)
	)

	# 5. Re-entry guard & input unlock check
	var guard_res := await oss.play_echoes_of_the_accord_climax_cutscene({ "fast_mode": true })
	_assert_ok(
		(not bool(guard_res.get("ok", true)))
		and str(guard_res.get("reason", "")) == "already_completed"
		and GameState.relic_shards == 40
		and (not oss.is_input_locked()),
		"Step 4 re-entry guard prevented double-run/double-payout & player input unlocked cleanly",
		"guard=%s shards=%d locked=%s" % [str(guard_res), GameState.relic_shards, str(oss.is_input_locked())]
	)

	SideStoryManager.dismiss_side_story_banner()
	oss.queue_free()
	await get_tree().process_frame

	# 6. Save / Load persistence check
	GameState.save_game(TMP_SAVE)
	GameState.reset_for_new_game(false, TMP_SAVE)
	var reloaded := GameState.load_game(TMP_SAVE)
	var rec_reloaded := GameState.get_side_story_plaque_record("echoes_of_the_accord")
	_assert_ok(
		reloaded
		and int(GameState.side_story_progress.get("echoes_of_the_accord", 0)) == 4
		and SideStoryManager.is_rift_tier_unlocked("corrupted_rift")
		and bool(rec_reloaded.get("cleared", false))
		and float(rec_reloaded.get("completion_timestamp_playtime_sec", 0.0)) >= 5842.0
		and (rec_reloaded.get("finishing_party_species", []) as Array).size() == 6
		and GameState.relic_shards == 40,
		"Save/Load preserved echoes_of_the_accord=4, Corrupted Rift unlock, and West Alcove plaque snapshot",
		"reloaded=%s rec=%s" % [str(reloaded), str(rec_reloaded)]
	)

	# 7. Kindle Museum West Alcove Commemorative Plaque verification & capture 101c
	var mus_ps := load(MUSEUM_SCENE) as PackedScene
	var mus := mus_ps.instantiate() as KindleMuseum
	add_child(mus)
	for _m in range(6):
		await get_tree().process_frame

	var insp := mus.inspect_side_story_plaque("echoes_of_the_accord")
	for _m2 in range(4):
		await get_tree().process_frame
	var plaque_panel: Node = insp.get("modal", null) as Node
	var flat_count := _count_stylebox_flats(plaque_panel) if is_instance_valid(plaque_panel) else 99
	var plaque_cap_ok := await _save_screenshot(CAP_PLAQUE, "CAPTURE 101C")
	_assert_ok(
		bool(insp.get("ok", false))
		and bool(insp.get("cleared", false))
		and is_instance_valid(mus.echoes_accord_plaque_stand)
		and flat_count == 0
		and plaque_cap_ok,
		"KindleMuseum West Alcove Echoes of the Accord plaque opened (0 StyleBoxFlat) & captured 101c",
		"insp=%s flats=%d" % [str(insp), flat_count]
	)

	mus.close_side_story_plaque_modal()
	mus.queue_free()
	if FileAccess.file_exists(TMP_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE))

	print("=== VERIFY 101 SUMMARY: %d PASSED, %d FAILED ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
