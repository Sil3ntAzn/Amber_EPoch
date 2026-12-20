extends Node

## Section 9 Verification & Visual Capture Harness:
##   - BootValidator (0 errors)
##   - Encounter Shiny Roll math: base 1/256 (1 roll), Paleodex Shiny Charm +2 extra rolls (3 total, ~1/85),
##     soft-reset non-persistence, debug_force_shiny = true deterministic trigger
##   - Normal vs Forced Shiny 3-Stage Director Flow (Stage 1 -> Stage 2 -> Stage 3 consistency)
##   - Party & AmberBox (GameState.storage_box) capture shiny persistence + serialization round-trip
##   - Captures:
##       _visual_check/78d_legendary_shiny_sparkle.png (Target Deliverable: Stage 1 Shiny Power-Flex Star-Burst!)
##       _visual_check/78d_shiny_dialogue_check.png    (Stage 2 Carved Bronze Shiny Dialogue + Portrait + Badge)
##       _visual_check/78d_shiny_battle_check.png      (Stage 3 BattleArena Grounded Shiny Groudon + HUD Star + Burst)

const OUT_DIR := "D:/Amber Epoch/amber_epoch_bw2_godot/_visual_check/"
const GROUDON_DATA_PATH := "res://data/legendaries/groudon_worldhearth.tres"
const KYUREM_DATA_PATH := "res://data/legendaries/kyurem_frosthearth.tres"
const WORLDHEARTH_SCENE := "res://overworld/sanctuaries/shrine_worldhearth_groudon.tscn"
const BATTLE_SCENE := "res://scenes/arena_battle.tscn"

var _checks_passed: int = 0
var _checks_failed: int = 0


func _assert_ok(cond: bool, label: String, detail: String = "") -> void:
	if cond:
		_checks_passed += 1
		print("[PASS] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])
	else:
		_checks_failed += 1
		push_error("[FAIL] %s%s" % [label, (" — " + detail) if not detail.is_empty() else ""])


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null and not img.is_empty():
		var full_path := OUT_DIR + filename
		var err := img.save_png(full_path)
		_assert_ok(err == OK, "Saved capture " + filename, "%dx%d" % [img.get_width(), img.get_height()])
	else:
		_assert_ok(false, "Saved capture " + filename, "empty viewport image")


func _ready() -> void:
	await _wait_frames(2)

	# ------------------------------------------------------------------
	# 1. BootValidator (0 errors — autoload already runs on boot; re-verify cleanly!)
	# ------------------------------------------------------------------
	AudioServer.set_bus_mute(0, true)
	var rep: Dictionary = BootValidator.run_validation(true)
	var boot_errs: int = int(rep.get("error_count", 999))
	_assert_ok(boot_errs == 0, "BootValidator 0 errors", "errors=%d checks=%d" % [boot_errs, int(rep.get("checks_run", 0))])

	# ------------------------------------------------------------------
	# 2. Verify LegendaryEncounterData Shiny Fields, Roll Odds & Charm Boost
	# ------------------------------------------------------------------
	var gdata: Resource = ResourceLoader.load(GROUDON_DATA_PATH)
	var kdata: Resource = ResourceLoader.load(KYUREM_DATA_PATH)
	_assert_ok(gdata != null and kdata != null, "Loaded Groudon & Kyurem LegendaryEncounterData .tres")
	_assert_ok(int(gdata.get("shiny_odds_denominator")) == 256, "Default shiny_odds_denominator == 256")
	_assert_ok(bool(gdata.get("debug_force_shiny")) == false, "Default debug_force_shiny == false")
	_assert_ok(gdata.get("shiny_sprite_frames") != null, "Groudon shiny_sprite_frames assigned")
	_assert_ok(gdata.get("shiny_palette_shader") != null, "Groudon shiny_palette_shader assigned")
	_assert_ok(gdata.get("shiny_portrait_texture") != null, "Groudon shiny_portrait_texture assigned")
	_assert_ok(kdata.get("shiny_portrait_texture") != null, "Kyurem shiny_portrait_texture assigned")

	# Base odds (NO Shiny Charm): 1 roll at 1/256
	GameState.bag.erase("shiny_charm")
	GameState.shiny_charm_awarded = false
	_assert_ok(int(gdata.call("get_shiny_roll_count")) == 1, "Base shiny roll count == 1 (no Shiny Charm)")

	var rng_base := RandomNumberGenerator.new()
	rng_base.seed = 424242
	var base_hits := 0
	for _i in range(10000):
		var r: Dictionary = gdata.call("roll_encounter_shiny", rng_base, false) as Dictionary
		if bool(r.get("is_shiny", false)):
			base_hits += 1
	_assert_ok(base_hits >= 20 and base_hits <= 68, "Base 1/256 statistical rate over 10,000 rolls", "hits=%d (expected ~39)" % base_hits)

	# Paleodex Shiny Charm: +2 extra rolls = 3 total rolls (~1/85.6)
	GameState.bag["shiny_charm"] = 1
	_assert_ok(int(gdata.call("get_shiny_roll_count")) == 3, "Shiny Charm roll count == 3 (+2 extra rolls)")

	var rng_charm := RandomNumberGenerator.new()
	rng_charm.seed = 424242
	var charm_hits := 0
	for _i in range(10000):
		var r: Dictionary = gdata.call("roll_encounter_shiny", rng_charm, false) as Dictionary
		if bool(r.get("is_shiny", false)):
			charm_hits += 1
	_assert_ok(charm_hits >= 80 and charm_hits <= 165 and charm_hits > base_hits * 2, "Shiny Charm 3-roll rate (~1/85) over 10,000 rolls", "hits=%d vs base=%d" % [charm_hits, base_hits])

	# Soft-reset friendliness: verify unencountered legendary shiny state is NOT baked into save data!
	var leg_status := GameState.get_legendary_canonical_status("shrine_worldhearth_groudon")
	_assert_ok(not GameState.get_flag("shrine_worldhearth_groudon_shiny", false), "No pre-baked shiny flag in GameState (soft-reset friendly)", "status=" + leg_status)

	# debug_force_shiny = true deterministic check
	var test_data := gdata.duplicate()
	test_data.set("debug_force_shiny", true)
	var all_forced := true
	for _i in range(10):
		var rf: Dictionary = test_data.call("roll_encounter_shiny") as Dictionary
		if not bool(rf.get("is_shiny", false)) or not bool(rf.get("forced", false)):
			all_forced = false
	_assert_ok(all_forced, "debug_force_shiny = true rolls shiny 10/10 deterministically")

	# ------------------------------------------------------------------
	# 3. Live WorldhearthShrine: Normal vs Forced Shiny Flow + Visual Captures!
	# ------------------------------------------------------------------
	GameState.trainer_style = "scout_b"
	GameState.set_legendary_state("shrine_worldhearth_groudon", "unencountered", false)
	GameState.bag["molten_core"] = 1
	GameState.bag["master_ball"] = 5
	GameState.set_flag("battle_tutorial_completed", true)
	GameState.set_flag("battle_tutorial_complete", true)
	GameState.party.clear()
	var starter := GameState.create_creature("kindlony", 75)
	starter["hp"] = int(starter.get("max_hp", 200))
	GameState.party.append(starter)
	var buddy := GameState.create_creature("finnyx", 72)
	buddy["hp"] = int(buddy.get("max_hp", 180))
	GameState.party.append(buddy)

	var shrine_packed := ResourceLoader.load(WORLDHEARTH_SCENE) as PackedScene
	var chamber := shrine_packed.instantiate() as LegendarySanctuaryChamber
	chamber.perform_scene_change = false
	add_child(chamber)
	await _wait_frames(5)

	var dir: LegendaryEncounterDirector = chamber.get_or_create_encounter_director()
	var stage: HD2DLegendaryShrineStage = chamber.hd2d_shrine_stage

	# 3A. Normal (non-shiny) director flow verification
	var norm_data := gdata.duplicate()
	norm_data.set("debug_force_shiny", false)
	norm_data.set("shiny_odds_denominator", 1000000000) # deterministic non-shiny roll
	var norm_res: Dictionary = await dir.play_static_encounter(norm_data, {
		"chamber": chamber,
		"stage_3d": stage,
		"interactable": chamber.static_interactable,
		"player": chamber.player,
		"perform_scene_change": false,
		"auto_confirm_dialogue": true,
		"fast_mode": true,
	})
	var norm_ctx: Dictionary = norm_res.get("battle_context", {}) as Dictionary
	_assert_ok(bool(norm_res.get("ok", false)) and not bool(norm_ctx.get("is_shiny", true)), "Normal flow resolves non-shiny cleanly")
	_assert_ok(dir.get_shiny_sparkles_fired() == 0, "Normal flow fires 0 shiny starbursts")

	# 3B. debug_force_shiny = true full 5-beat director flow verification
	var forced_data := gdata.duplicate()
	forced_data.set("debug_force_shiny", true)
	var shiny_res: Dictionary = await dir.play_static_encounter(forced_data, {
		"chamber": chamber,
		"stage_3d": stage,
		"interactable": chamber.static_interactable,
		"player": chamber.player,
		"perform_scene_change": false,
		"auto_confirm_dialogue": true,
		"fast_mode": true,
	})
	var shiny_ctx: Dictionary = shiny_res.get("battle_context", {}) as Dictionary
	_assert_ok(bool(shiny_res.get("ok", false)) and dir.is_active_encounter_shiny(), "Forced Shiny flow activates shiny state in director")
	_assert_ok(dir.get_shiny_sparkles_fired() == 1, "Stage 1 Power-Flex fired Shiny Golden Star-Burst VFX + Chime")
	_assert_ok(bool(shiny_ctx.get("is_shiny", false)) and bool((shiny_ctx.get("enemy_creature", {}) as Dictionary).get("is_shiny", false)), "Stage 3 battle_context carries is_shiny = true")

	# 3C. Capture TARGET DELIVERABLE: 78d_legendary_shiny_sparkle.png (Stage 1 Shiny Golden Groudon Star-Burst!)
	dir.set_showcase_beat("shiny_power_flex", forced_data, {
		"chamber": chamber,
		"stage_3d": stage,
		"player": chamber.player,
		"force_shiny": true,
	})
	await _wait_frames(6)
	_assert_ok(stage.is_boss_shiny(), "Stage 1 shrine boss Sprite3D is in Shiny Golden form")
	await _capture("78d_legendary_shiny_sparkle.png")

	# 3D. Capture Stage 2 Shiny Carved-Bronze Dialogue check
	dir.set_showcase_beat("shiny_dialogue", forced_data, {
		"chamber": chamber,
		"stage_3d": stage,
		"player": chamber.player,
		"force_shiny": true,
	})
	await _wait_frames(5)
	var dlg_layer: CanvasLayer = dir._dialogue_layer
	var badge_node := dlg_layer.find_child("BossShinyStarBadge", true, false) if is_instance_valid(dlg_layer) else null
	var port_node := dlg_layer.find_child("BossPortraitSprite", true, false) as TextureRect if is_instance_valid(dlg_layer) else null
	_assert_ok(is_instance_valid(badge_node), "Stage 2 dialogue renders glowing cyan/gold Shiny Star badge")
	_assert_ok(is_instance_valid(port_node) and port_node.texture != null and port_node.texture.resource_path.ends_with("groudon_portrait_roar_shiny.png"), "Stage 2 dialogue uses Shiny Golden Groudon portrait")
	# Polish check 1: Zero background HUD CanvasLayers or left-edge prompt slivers visible during boss intro dialogue
	var leaked_huds: Array[String] = []
	var check_stack: Array[Node] = [get_tree().root]
	while not check_stack.is_empty():
		var cur_n: Node = check_stack.pop_back()
		if cur_n is CanvasLayer:
			var cl_n := cur_n as CanvasLayer
			if cl_n.visible:
				var cl_nm := cl_n.name.to_lower()
				if not (cl_nm.contains("shimmer") or cl_nm.contains("cinematic") or cl_nm.contains("powerflex") or cl_nm.contains("director") or cl_nm.contains("flashwipe") or cl_nm.contains("pixelfade")):
					leaked_huds.append(cl_n.name)
		elif cur_n is Control and cur_n.name == "InteractPromptPill" and (cur_n as Control).is_visible_in_tree():
			leaked_huds.append("InteractPromptPill")
		for sub_c in cur_n.get_children():
			check_stack.append(sub_c)
	_assert_ok(leaked_huds.is_empty(), "Stage 2 boss intro suppresses all background HUD CanvasLayers & prompt slivers", "leaked=%s" % [leaked_huds])
	await _capture("78d_shiny_dialogue_check.png")

	chamber.queue_free()
	await _wait_frames(3)

	# ------------------------------------------------------------------
	# 4. Stage 3 BattleArena Shiny Boss + HUD Star + Entry Burst + Capture Persistence!
	# ------------------------------------------------------------------
	# Pre-dismiss medal toast if already popped on encounter so top-right Shiny HUD bar is 100% unobstructed in capture!
	GameState.pending_battle_context = shiny_ctx.duplicate(true)
	var battle_packed := ResourceLoader.load(BATTLE_SCENE) as PackedScene
	var arena := battle_packed.instantiate()
	add_child(arena)
	await _wait_frames(8)
	# Dismiss any first-time Achievement Medal toast overlay from the capture frame so the top-right Shiny Boss HUD is unobstructed
	for root_ch in get_tree().root.get_children():
		if root_ch is CanvasLayer and root_ch.name.to_lower().contains("medal"):
			(root_ch as CanvasLayer).visible = false
		for sub_ch in root_ch.get_children():
			if sub_ch is CanvasLayer and (sub_ch.name.to_lower().contains("medal") or sub_ch.name.to_lower().contains("toast")):
				(sub_ch as CanvasLayer).visible = false
	await _wait_frames(2)

	var eb: ArenaBattler = arena.get("enemy_battler") as ArenaBattler
	_assert_ok(is_instance_valid(eb) and eb.is_shiny, "Stage 3 BattleArena enemy_battler.is_shiny == true")
	_assert_ok(int(arena.get("shiny_entrances_triggered")) >= 1, "Stage 3 BattleArena replayed Shiny entrance starburst + chime")
	# Polish check 2: Top-right enemy circular portrait reuses cutscene roar head-crop (48x48 nearest-neighbor)
	var roar_info: Dictionary = arena.call("_resolve_cutscene_roar_portrait", eb, eb.current_form_id) as Dictionary
	var circ_tex: ImageTexture = arena.call("_get_circular_portrait_texture", eb, true) as ImageTexture
	_assert_ok(
		not roar_info.is_empty()
		and str(roar_info.get("path", "")).ends_with("groudon_portrait_roar_shiny.png")
		and circ_tex != null and circ_tex.get_width() == 48 and circ_tex.get_height() == 48,
		"Stage 3 top-right circular portrait reuses zoomed Shiny Groudon roar head-crop (48x48)"
	)
	# Polish check 3: Shiny battler on warm/dark Amber Cavern ignores warm 3D shading + lifts contrast (+8%)
	var stage_b: HD2DBattleStage = arena.get("hd2d_stage") as HD2DBattleStage
	var ef0: BattleFighterNode = stage_b.enemy_fighters[0] if (is_instance_valid(stage_b) and not stage_b.enemy_fighters.is_empty()) else null
	_assert_ok(
		is_instance_valid(ef0)
		and is_instance_valid(ef0.billboard)
		and ef0.billboard.sprite != null
		and (not ef0.billboard.sprite.shaded)
		and ef0.billboard.base_modulate.is_equal_approx(BattleFighterNode.SHINY_WARM_ARENA_LIFT),
		"Stage 3 Shiny Groudon on Amber Cavern runs unshaded with 1.08 brightness contrast lift"
	)
	await _capture("78d_shiny_battle_check.png")
	# Wait for the initial starburst flash to clear and capture settled combat visibility too
	await get_tree().create_timer(1.25).timeout
	await _wait_frames(3)
	await _capture("78d_shiny_battle_settled.png")

	# 4A. Verify Capture Persistence -> GameState.party (party size < 6)
	var caught_party_mon: Dictionary = GameState.create_creature(eb.species_id, eb.level)
	caught_party_mon["is_shiny"] = eb.is_shiny
	var party_add := GameState.add_caught_creature(caught_party_mon, false)
	_assert_ok(str(party_add.get("destination", "")) == "party", "Captured Shiny Groudon routed to GameState.party when slots open")
	_assert_ok(bool(GameState.party.back().get("is_shiny", false)), "Captured Shiny Groudon persists is_shiny == true in GameState.party")

	# 4B. Verify Capture Persistence -> GameState.storage_box (AmberBox when party is full at 6)
	while GameState.party.size() < 6:
		GameState.party.append(GameState.create_creature("cycylo", 50))
	var box_before := GameState.storage_box.size()
	var caught_box_mon: Dictionary = GameState.create_creature(eb.species_id, eb.level)
	caught_box_mon["is_shiny"] = eb.is_shiny
	var box_add := GameState.add_caught_creature(caught_box_mon, false)
	var box_dest := str(box_add.get("destination", ""))
	_assert_ok(box_dest in ["storage_box", "amber_box", "box"] and GameState.storage_box.size() == box_before + 1, "Captured Shiny Groudon routed to AmberBox (storage_box) when party full", "destination=" + box_dest)
	_assert_ok(bool(GameState.storage_box.back().get("is_shiny", false)), "Captured Shiny Groudon persists is_shiny == true in GameState.storage_box")

	# 4C. Serialization Round-Trip Check (Party & AmberBox)
	var ser_party: Array = GameState._serialize_creature_array(GameState.party)
	var ser_box: Array = GameState._serialize_creature_array(GameState.storage_box)
	var norm_party_sh := GameState._normalize_creature_dict(ser_party[2] as Dictionary)
	var norm_box_sh := GameState._normalize_creature_dict(ser_box.back() as Dictionary)
	_assert_ok(bool(norm_party_sh.get("is_shiny", false)) and bool(norm_box_sh.get("is_shiny", false)), "Shiny state survives save/load serialization for both Party and AmberBox")

	arena.queue_free()
	await _wait_frames(2)

	print("============================================================")
	print("SECTION 9 SHINY LEGENDARY VERIFICATION SUMMARY: %d PASSED / %d FAILED" % [_checks_passed, _checks_failed])
	print("============================================================")
	get_tree().quit(0 if _checks_failed == 0 else 1)
